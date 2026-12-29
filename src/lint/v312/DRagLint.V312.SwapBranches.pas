unit DRagLint.V312.SwapBranches;

{ STYLEFIX312: `if not C then A else B` written as `if C then B else A`, for the fix of negated-condition-with-else.
  Text only: whether C is a Boolean is asked in DRagLint.V312.StyleProof. What moves is a branch with the comments that
  belong to it: those between its keyword and its code, and the one behind it on its last line. A place where a comment
  could belong to either side, or where the moved text could mean something else, is refused with a reason. }

interface

uses
  System.Classes
  , TreeSitter
  ;

type
  /// <summary>Rewrites negated if statements of one file, also one inside another, as text.</summary>
  /// <remarks>Create it, ask WhyNot for each statement, Add those without a reason, then read Rows. Reads the tree of
  /// TAstParseCache; the lines must be those of the same file. Not thread-safe.</remarks>
  TBranchSwap = class
  strict private
    FPath   : string;
    FText   : string;            { the file, rows joined by LF }
    FRows   : TArray<Integer>;   { 1-based index of the first character of each row, and one past the end }
    FTargets: TArray<TTSNode>;   { in source order }
    function PosOf(const APoint: TTSPoint): Integer;
    function FirstPos(const N: TTSNode): Integer;
    function EndPos(const N: TTSNode): Integer;
    function CodeEnd(const N: TTSNode): Integer;
    function Part(AFrom, ATo: Integer): string;
    function RestOfRow(APos: Integer): string;
    function Indent(ARow: Integer): string;
    function IsTarget(const N: TTSNode): Boolean;
    function Condition(const AIf: TTSNode; AColumn: Integer; out ASwap: Boolean): string;
    function Branch(const AStmt: TTSNode; const AGap, ABefore: string): string;
    function Swapped(const AIf: TTSNode; ALimit: Integer; out AEnd: Integer): string;
    function Render(AFrom, ATo: Integer): string;
  public
    /// <summary>Starts on one file without any statement to rewrite.</summary>
    /// <param name="APath">The file; it must be in TAstParseCache or readable.</param>
    /// <param name="ALines">Its lines; only read here.</param>
    constructor Create(const APath: string; ALines: TStrings);
    /// <summary>Why the branches of AIf stay where they are.</summary>
    /// <param name="AIf">An ifElse node.</param>
    /// <returns>'' when they can change places; else one reason, worded to follow a colon.</returns>
    function WhyNot(const AIf: TTSNode): string;
    /// <summary>Takes a statement into the next Rows.</summary>
    /// <param name="AIf">An ifElse node WhyNot gave no reason for; in source order.</param>
    procedure Add(const AIf: TTSNode);
    /// <summary>The new text of whole rows.</summary>
    /// <param name="AFirst">The first row, 0-based.</param>
    /// <param name="ALast">The last row; no added statement may cross either end.</param>
    /// <returns>The rows with every added statement in them rewritten.</returns>
    function Rows(AFirst, ALast: Integer): TArray<string>;
  end;

/// <summary>The expression behind the `not`s and parentheses of a condition.</summary>
/// <param name="ACondition">The condition of an if statement.</param>
/// <param name="ANots">Out: how many `not`s were passed; 0 when the condition is no negation as a whole.</param>
/// <returns>The expression. Parentheses over several rows stay around it.</returns>
function BehindNots(const ACondition: TTSNode; out ANots: Integer): TTSNode;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Math
  , System.RegularExpressions
  , DRagLint.Core.NameRegEx
  , DRagLint.Core.Encoding
  , DRagLint.Diagnostics.ParseCache
  ;

const
  KIND_IF_ELSE = 'ifElse';
  KIND_BLOCK   = 'block';
  KIND_COMMENT = 'comment';
  LINE_COMMENT = '//';
  { a statement whose further rows follow the column of its first word, not the margin }
  FLOWING_KINDS: array[0..3] of string = ('statement', 'assignment', 'raise', 'inherited');
  { a loop or a with: its last part is its body }
  BODY_KINDS: array[0..3] of string = ('for', 'foreach', 'while', 'with');
  LIST_KINDS: array[0..2] of string = ('block', 'statements', 'caseCase');
  RX_DIRECTIVE = '\{\$|\(\*\$';
  { one comment to the end of the row, and nothing else }
  RX_LAST_COMMENT = '^\s*(?://.*|\{(?!\$)[^}]*\}|\(\*(?!\$)(?:(?!\*\)).)*\*\))\s*$';
  RX_NAMES_BRANCH = '\b(?:else|then|not)\b';

function BehindNots(const ACondition: TTSNode; out ANots: Integer): TTSNode;
begin
  ANots := 0;
  Result:= ACondition;
  while not Result.IsNull do
    if (Result.NodeType = 'exprUnary') and (Result.ChildByField('operator').NodeType = 'kNot') then
    begin
      Inc(ANots);
      Result:= Result.ChildByField('operand');
    end
    else if (ANots > 0) and (Result.NodeType = 'exprParens') and (Result.NamedChildCount = 1) and (Result.StartPoint.Row = Result.EndPoint.Row) then
      Result:= Result.NamedChild(0)
    else Break;
end;

function IsNameChar(C: Char): Boolean;
begin
  Result:= (C = '&') or DRagLint.Core.Encoding.IsNameChar(C);
end;

{ AText and ANext with a blank between them where they would become one word }
function Joined(const AText, ANext: string): string;
begin
  Result:= if (AText <> '') and (ANext <> '') and IsNameChar(AText[Length(AText)]) and IsNameChar(ANext[1]) then AText + ' ' + ANext else AText + ANext;
end;

{ the column, 0-based, behind the last character of AText, which starts in column AColumn }
function ColumnAfter(const AText: string; AColumn: Integer): Integer;
begin
  var Break: Integer:= AText.LastIndexOf(#10);
  Result:= if Break < 0 then AColumn + Length(AText) else Length(AText) - Break - 1;
end;

{ AText with its rows after the first moved by ADelta columns; as it is when a row has no room, is no deeper than AMargin, or when blanks count in it }
function Moved(const AText: string; ADelta, AMargin: Integer): string;
begin
  Result:= AText;
  if (ADelta = 0) or not AText.Contains(#10) or AText.Contains('''''''') or AText.Contains('{') or AText.Contains('(*') then Exit;
  var Lines: TArray<string>:= AText.Split([#10]);
  for var I: Integer:= 1 to High(Lines) do
  begin
    var Lead: Integer:= Length(Lines[I]) - Length(TrimLeft(Lines[I]));
    if Lead = Length(Lines[I]) then Continue;
    if (Lead <= AMargin) or (Lead + ADelta < 0) or Copy(Lines[I], 1, Lead).Contains(#9) then Exit;
    Lines[I]:= if ADelta > 0 then StringOfChar(' ', ADelta) + Lines[I] else Copy(Lines[I], 1 - ADelta, MaxInt);
  end;
  Result:= string.Join(#10, Lines);
end;

{ Would an `else` behind AStmt belong to an if at its end? }
function EndsInOpenIf(const AStmt: TTSNode): Boolean;
begin
  if AStmt.IsNull then Exit(False);
  if AStmt.NodeType = 'if' then Exit(True);
  if AStmt.NodeType = KIND_IF_ELSE then Exit(EndsInOpenIf(AStmt.ChildByField('else')));
  Result:= MatchStr(AStmt.NodeType, BODY_KINDS) and EndsInOpenIf(AStmt.ChildByField('body'));
end;

{ the keyword AKind of AIf }
function Keyword(const AIf: TTSNode; const AKind: string): TTSNode;
begin
  Result:= Default(TTSNode);
  for var I: Integer:= 0 to AIf.ChildCount - 1 do
    if AIf.Child(I).NodeType = AKind then Exit(AIf.Child(I));
end;

{ ---- TBranchSwap ---- }

constructor TBranchSwap.Create(const APath: string; ALines: TStrings);
begin
  inherited Create;
  FPath:= APath;
  FText:= string.Join(#10, ALines.ToStringArray);
  SetLength(FRows, ALines.Count + 1);
  var At: Integer:= 1;
  for var I: Integer:= 0 to ALines.Count - 1 do
  begin
    FRows[I]:= At;
    Inc(At, Length(ALines[I]) + 1);
  end;
  FRows[ALines.Count]:= At;
end;

function TBranchSwap.PosOf(const APoint: TTSPoint): Integer;
begin
  Result:= FRows[Min(Integer(APoint.Row), High(FRows))] + TAstParseCache.CharCol(FPath, APoint) - 1;
end;

function TBranchSwap.FirstPos(const N: TTSNode): Integer;
begin
  Result:= PosOf(N.StartPoint);
end;

function TBranchSwap.EndPos(const N: TTSNode): Integer;
begin
  Result:= PosOf(N.EndPoint);
end;

{ behind the last token of N that is neither a comment nor its closing semicolon }
function TBranchSwap.CodeEnd(const N: TTSNode): Integer;
begin
  for var I: Integer:= Integer(N.ChildCount) - 1 downto 0 do
    if not MatchStr(N.Child(I).NodeType, [KIND_COMMENT, 'pp', ';']) then Exit(CodeEnd(N.Child(I)));
  Result:= EndPos(N);
end;

function TBranchSwap.Part(AFrom, ATo: Integer): string;
begin
  Result:= Copy(FText, AFrom, ATo - AFrom);
end;

function TBranchSwap.RestOfRow(APos: Integer): string;
begin
  var Break: Integer:= Pos(#10, FText, APos);
  Result:= Part(APos, if Break = 0 then Length(FText) + 1 else Break);
end;

function TBranchSwap.Indent(ARow: Integer): string;
begin
  var Line: string:= Part(FRows[ARow], FRows[ARow + 1] - 1);
  Result:= Copy(Line, 1, Length(Line) - Length(TrimLeft(Line)));
end;

function TBranchSwap.IsTarget(const N: TTSNode): Boolean;
begin
  Result:= False;
  for var One: TTSNode in FTargets do
    if (One.StartByte = N.StartByte) and (N.NodeType = KIND_IF_ELSE) then Exit(True);
end;

procedure TBranchSwap.Add(const AIf: TTSNode);
begin
  FTargets:= FTargets + [AIf];
end;

function TBranchSwap.WhyNot(const AIf: TTSNode): string;  // dl:ok too-many-exit-points@9822 -- REVIEWED 2026-12-28 STYLEFIX312: one guard per shape that stays
var
  Nots: Integer;
begin
  var Cond: TTSNode:= AIf.ChildByField('condition');
  var Bare: TTSNode:= BehindNots(Cond, Nots);
  { the tree has `not P^` as `(not P)^`: the operand has no node of its own }
  if (Nots = 0) and (Cond.NodeType <> 'exprBinary') then Exit('the `not` stands before a pointer access: write `not (P^)` first');
  if Nots = 0 then Exit('the `not` belongs to the left operand only, not to the whole condition');
  if TRegEx.IsMatch(Part(FirstPos(AIf), EndPos(AIf)), RX_DIRECTIVE) then Exit('a compiler directive stands in the statement');
  if TRegEx.IsMatch(Part(FirstPos(Cond), FirstPos(Bare)) + Part(EndPos(Bare), EndPos(Cond)), '//|\{|\(\*') then
    Exit('a comment stands between the `not` and its operand');
  if not Odd(Nots) then Exit('');  { only the condition changes }

  var ThenPart: TTSNode:= AIf.ChildByField('then');
  var ElsePart: TTSNode:= AIf.ChildByField('else');
  if ThenPart.IsNull or (ThenPart.NodeType = ';') then Exit('the then branch is empty');
  if ElsePart.IsNull or (ElsePart.NodeType = ';') then Exit('the else branch is empty');
  if (ThenPart.NodeType = 'label') or (ElsePart.NodeType = 'label') then Exit('a branch starts with a label');
  if EndsInOpenIf(ElsePart) then Exit('the else would belong to the if at the end of the moved branch');
  if IsTarget(AIf.Parent) and (AIf.Parent.ChildByField('then').StartByte = AIf.StartByte) then
    Exit('the fix of the if around it makes it an else if');

  var ThenEnd: Integer:= CodeEnd(ThenPart);
  var Between: string:= Part(ThenEnd, FirstPos(Keyword(AIf, 'kElse')));
  var Comment: Boolean:= Trim(Between) <> '';
  if Comment and ((ThenPart.NodeType = KIND_BLOCK) or not TRegEx.IsMatch(Between.Split([#10])[0], RX_LAST_COMMENT)
    or (Between.Contains(#10) and (Trim(Between.Substring(Between.IndexOf(#10))) <> ''))) then Exit('a comment before the else may belong to either branch');
  if Trim(Part(CodeEnd(ElsePart), EndPos(AIf))).Trim([';']) <> '' then Exit('a comment stands before the semicolon');
  var Rest: string:= RestOfRow(EndPos(AIf));
  var Last: Boolean:= TRegEx.IsMatch(Rest, RX_LAST_COMMENT);
  if Comment and (not MatchStr(AIf.Parent.NodeType, LIST_KINDS) or not (Last or (Trim(Rest) = ''))) then
    Exit('a comment behind the then branch has no place behind the statement');
  if Last and (ElsePart.NodeType = KIND_BLOCK) and TRegEx.IsMatch(Rest, RX_NAMES_BRANCH, [roIgnoreCase]) then
    Exit('the comment behind the last end speaks of the branch');
  Result:= '';
end;

{ The new condition of AIf, whose text starts in column AColumn. ASwap: the branches change places. }
function TBranchSwap.Condition(const AIf: TTSNode; AColumn: Integer; out ASwap: Boolean): string;
var
  Nots: Integer;
begin
  var Bare: TTSNode:= BehindNots(AIf.ChildByField('condition'), Nots);
  ASwap:= Odd(Nots);
  Result:= Moved(Part(FirstPos(Bare), EndPos(Bare)), AColumn - (FirstPos(Bare) - FRows[Bare.StartPoint.Row]), Length(Indent(AIf.StartPoint.Row)));
end;

{ A branch with the gap before it, as it goes behind ABefore; its rows keep their place under its first word. }
function TBranchSwap.Branch(const AStmt: TTSNode; const AGap, ABefore: string): string;
begin
  var Text: string:= Render(FirstPos(AStmt), CodeEnd(AStmt));
  if MatchStr(AStmt.NodeType, FLOWING_KINDS) then
    Text:= Moved(Text, ColumnAfter(ABefore + AGap, 0) - (FirstPos(AStmt) - FRows[AStmt.StartPoint.Row]), Length(Indent(AStmt.StartPoint.Row)));
  Result:= AGap + Text;
end;

{ AIf rewritten. AEnd: the text up to there is in the result; never behind ALimit. }
function TBranchSwap.Swapped(const AIf: TTSNode; ALimit: Integer; out AEnd: Integer): string;
var
  Swap: Boolean;
begin
  var Cond: TTSNode:= AIf.ChildByField('condition');
  var Margin: string:= Indent(AIf.StartPoint.Row);
  var Lead: Integer:= FirstPos(AIf) - FRows[AIf.StartPoint.Row];
  Result:= Part(FirstPos(AIf), FirstPos(Cond));
  Result:= Joined(Result, Condition(AIf, ColumnAfter(Result, Lead), Swap));
  AEnd:= EndPos(Cond);
  if not Swap then
  begin
    if IsNameChar(Result[Length(Result)]) and (AEnd <= Length(FText)) and IsNameChar(FText[AEnd]) then Result:= Result + ' ';
    Exit;
  end;

  var ThenPart: TTSNode:= AIf.ChildByField('then');
  var ElsePart: TTSNode:= AIf.ChildByField('else');
  var ThenWord: TTSNode:= Keyword(AIf, 'kThen');
  var ElseWord: TTSNode:= Keyword(AIf, 'kElse');
  var ThenGap: string:= Part(EndPos(ThenWord), FirstPos(ThenPart));
  var ElseGap: string:= Part(EndPos(ElseWord), FirstPos(ElsePart));
  var Between: string:= Part(CodeEnd(ThenPart), FirstPos(ElseWord));
  { the comments behind the branches, each on the last row of its own }
  var ThenNote: string:= '';
  if Trim(Between) <> '' then
  begin
    ThenNote:= TrimRight(Between.Split([#10])[0]);
    Between:= Copy(Between, Length(ThenNote) + 1, MaxInt);
  end;
  AEnd:= Min(EndPos(AIf), ALimit);
  var Semi: string:= if FText[AEnd - 1] = ';' then ';' else '';
  var ElseNote: string:= '';
  var Rest: string:= RestOfRow(AEnd);
  if (ElsePart.NodeType <> KIND_BLOCK) and (ElseWord.StartPoint.Row > ThenWord.StartPoint.Row) and TRegEx.IsMatch(Rest, RX_LAST_COMMENT)
    and (AEnd + Length(Rest) <= ALimit) then
  begin
    ElseNote:= TrimRight(Rest);
    Inc(AEnd, Length(ElseNote));
  end
  else if (ThenNote <> '') and (Trim(Rest) <> '') then
  begin
    { the last comment speaks of the whole statement and stays behind the one that moves }
    ThenNote:= ThenNote + Rest;
    Inc(AEnd, Length(Rest));
  end;

  Result:= Joined(Result + Part(EndPos(Cond), FirstPos(ThenWord)), Part(FirstPos(ThenWord), EndPos(ThenWord)));
  var Prefix: string:= StringOfChar(' ', Lead);
  Result:= Joined(Result, Branch(ElsePart, ElseGap, Prefix + Result)) + ElseNote;
  { an else stays on the row of an `end`; behind a statement on a row of its own it gets a new one }
  if not Between.Contains(#10) and (ElseNote.TrimLeft.StartsWith(LINE_COMMENT) or ((ElsePart.NodeType <> KIND_BLOCK) and ElseGap.Contains(#10))) then
    Between:= #10 + Margin;
  Result:= Joined(Result + Between, Part(FirstPos(ElseWord), EndPos(ElseWord)));
  Result:= Joined(Result, Branch(ThenPart, ThenGap, Prefix + Result)) + Semi + ThenNote;
end;

{ the text from AFrom to ATo with the added statements in it rewritten }
function TBranchSwap.Render(AFrom, ATo: Integer): string;
begin
  var Parts: TArray<string>:= nil;
  var At: Integer:= AFrom;
  for var One: TTSNode in FTargets do
  begin
    var First: Integer:= FirstPos(One);
    if (First < At) or (First >= ATo) then Continue;
    var Stop: Integer;
    var Text: string:= Swapped(One, ATo, Stop);
    Parts:= Parts + [Part(At, First), Text];
    At:= Stop;
  end;
  Result:= string.Join('', Parts) + Part(At, ATo);
end;

function TBranchSwap.Rows(AFirst, ALast: Integer): TArray<string>;
begin
  Result:= Render(FRows[AFirst], FRows[ALast + 1] - 1).Split([#10]);
end;

end.
