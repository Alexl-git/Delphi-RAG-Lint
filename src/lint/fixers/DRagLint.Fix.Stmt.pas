unit DRagLint.Fix.Stmt;

{ Lane A3 -- statement / block fixers (17 ids) of the autofix wave
  (docs\superpowers\plans\2026-10-27-autofix-wave-plan.md, section 3 "A3").

  Every fixer here re-reads the finding's file through TAstParseCache, finds the
  statement the finding points at, and rewrites WHOLE LINES (tekReplaceLines /
  tekDeleteLines) or one guarded in-line span. A fixer DECLINES (returns no
  edits) whenever it cannot prove the rewrite keeps the code compiling and
  behaving as before: a statement that shares its line with other code, a
  conditional directive or a non-ASCII character in the touched lines, a
  dropped condition that may call something, a dangling else, a label in dead
  code ... -- tests\autofix\declines\ pins those shapes, tests\autofix\fixtures\
  the rewrites.

  The unit registers itself from its OWN initialization; DRagLint.Lint.Autofix
  never uses a fixer unit, so no unit cycle forms. }

interface

uses
  System.Classes
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.Refactor.TextEdit
  ;

/// <summary>Is ANode an expression a fixer may drop or duplicate without
/// changing behaviour: identifiers, literals, field paths, subscripts,
/// operators and parentheses -- no call, no inherited, no anonymous method.</summary>
/// <param name="ANode">The expression node (an if condition, an assignment rhs).</param>
/// <returns>True when every node of the expression is on the allow-list; False
/// for a null node.</returns>
/// <remarks>
/// A bare identifier (or a field path's last name) can be a
/// parameterless FUNCTION in Delphi; the AST cannot tell, so it counts as
/// side-effect free -- the same trade the autofix plan states for
/// identical-then-else. Shared with G9's block-shaped identical-then-else.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Fix.Stmt.FixCaseFewBranches (DRagLint.Fix.Stmt.pas), DRagLint.Fix.Stmt.IsSideEffectFree (DRagLint.Fix.Stmt.pas)</para>
/// <para>Calls: DRagLint.Fix.Stmt.IsKeywordType, DRagLint.Fix.Stmt.IsSideEffectFree, System.StrUtils.MatchStr, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
/// <para>Returns: True</para>
/// <para>Recursive</para>
/// <seealso cref="DRagLint.Fix.Stmt.IsKeywordType"/>
/// <seealso cref="System.StrUtils.MatchStr"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.NamedChildCount"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsSideEffectFree(const ANode: TTSNode): Boolean;  // dl:ok unused-public-symbol@28a4 -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)

/// <summary>The identical-then-else fix for the SINGLE-STATEMENT shape the
/// DeadCodeChecks finding reports (`if C then X := 1 else X := 1`): the if
/// becomes its then branch.</summary>
/// <param name="AFinding">An identical-then-else finding; its start is the if.</param>
/// <param name="ALines">The finding's file as the edit builder read it (borrowed).</param>
/// <returns>One edit, or none when the condition may have a side effect (see
/// IsSideEffectFree), the if is not a statement-list member spanning its own
/// lines, or the touched lines are not plain 7-bit text.</returns>
/// <remarks>
/// NOT registered here: lane G9 owns the one registered
/// identical-then-else fixer (ParityExtChecks, block and call shapes) and
/// delegates the shape it declines to this function, so exactly one fixer per
/// rule id is registered.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Diagnostics.ParityExtChecks.FixIdenticalBranches (DRagLint.Diagnostics.ParityExtChecks.pas)</para>
/// <para>Calls: DRagLint.Fix.Stmt.AncestorAt, DRagLint.Fix.Stmt.BlockInner, DRagLint.Fix.Stmt.DeclaresInline, DRagLint.Fix.Stmt.EnsureSemi, DRagLint.Fix.Stmt.ERow, DRagLint.Fix.Stmt.IsList, DRagLint.Fix.Stmt.ListMember, DRagLint.Fix.Stmt.NodeLines, DRagLint.Fix.Stmt.OpenFx, DRagLint.Fix.Stmt.ReplaceRows (+19 more)</para>
/// <para>Returns: nil; [ReplaceSpan(Fx, N, StripSemi(Fx.Txt(ThenN)) + TrailSemi(Fx, N))]; [ReplaceRows(Fx, Row(N), ERow(ElseN), Part)]</para>
/// <para>Complexity: 18 (cyclomatic, outer body), 39 lines (full implementation)</para>
/// <seealso cref="DRagLint.Fix.Stmt.AncestorAt"/>
/// <seealso cref="DRagLint.Fix.Stmt.BlockInner"/>
/// <seealso cref="DRagLint.Fix.Stmt.DeclaresInline"/>
/// <seealso cref="DRagLint.Fix.Stmt.EnsureSemi"/>
/// <seealso cref="DRagLint.Fix.Stmt.ERow"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FixIdenticalAssignmentBranches(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;

implementation

uses
  System.SysUtils
  , System.IOUtils
  , System.Math
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.DelphiName
  , DRagLint.Lint.Autofix
  , DRagLint.Lint.FixProof
  , DRagLint.Lint.TargetCompiler { INLINE_VAR_SINCE -- the 10.3 gate on the inline-var fixers }
  , DRagLint.Analysis.StructWalk
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Diagnostics.AstChecks
  , DRagLint.Core.Encoding { 1.52 BK-COLS2: EnsureUtf8Bytes -- lines decoded as the parser decodes them }
  ;

const
  { one indent level of the rewritten code }
  STEP = '  ';
  { the last 7-bit character: AST columns are byte columns, Lines are chars }
  MAX_ASCII = 127;
  { what makes a comment more than a word about the statement below it }
  NO_PROSE = 'dl:|\b(nosonar|nolint|noinspection|fi|suppress|pragma|todo|fixme|hack|xxx|bug|note|region|endregion)\b|:=|[:;][ \t\r]*$|[-=*#~_]{3}';

type
  { What follows a statement on its last line. }
  TTailKind = (tkNone, tkSemi, tkSemiComment, tkComment, tkOther);

  { One parsed file as a fixer sees it: the tree, the parsed bytes and the
    lines the edit builder read. Lines is borrowed, never freed here. }
  TFx = record
    Path : string     ;
    Src  : TBytes     ;
    Root : TTSNode    ;
    Lines: TStrings   ;
    function Txt(const N: TTSNode): string;
    function Line(ARow: Integer): string;
    function Indent(ARow: Integer): string;
    function Before(const N: TTSNode): string;
    function After(const N: TTSNode): string;
    function Tail(const N: TTSNode): TTailKind;
    function Clean(AFirstRow, ALastRow: Integer): Boolean;
    function NodeAt(ALine, ACol: Integer): TTSNode;
    function StmtAt(ALine, ACol: Integer): TTSNode;
  end;

{ ---- node geometry (0-based rows / columns) ---- }

{ 1.52 BK-COLS2: the file the open TFx parsed (OpenFx sets it; one fix runs at a time). Col / ECol / NodeAt
  count CHARACTER columns on it -- the unit a finding reports and Lines[] indexes -- not tree-sitter's bytes. }
var
  GFxPath: string;

function Row(const N: TTSNode): Integer;
begin
  Result:= Integer(N.StartPoint.Row);
end;

function ERow(const N: TTSNode): Integer;
begin
  Result:= Integer(N.EndPoint.Row);
end;

function Col(const N: TTSNode): Integer;
begin
  Result:= TAstParseCache.CharCol(GFxPath, N.StartPoint) - 1;
end;

function ECol(const N: TTSNode): Integer;
begin
  Result:= TAstParseCache.CharCol(GFxPath, N.EndPoint) - 1;
end;

function SameNode(const A, B: TTSNode): Boolean;
begin
  Result:= (not A.IsNull) and (not B.IsNull) and (A.StartByte = B.StartByte) and (A.EndByte = B.EndByte)
    and (A.NodeType = B.NodeType);
end;

function StartsAt(const N: TTSNode; ALine, ACol: Integer): Boolean;
begin
  Result:= (not N.IsNull) and (Row(N) = ALine - 1) and (Col(N) = ACol - 1);
end;

function IsTrivia(const N: TTSNode): Boolean;
var
  T: string;
begin
  T:= N.NodeType;
  Result:= (T = 'comment') or (T = 'pp') or ((Length(T) > 1) and (T[1] = 'k') and CharInSet(T[2], ['A'..'Z']));
end;

{ a begin..end block or a try / repeat / case-else statement list }
function IsList(const N: TTSNode): Boolean;
begin
  Result:= (not N.IsNull) and ((N.NodeType = 'block') or (N.NodeType = 'statements'));
end;

function ListStmts(const AList: TTSNode): TArray<TTSNode>;
var
  I: Integer;
begin
  Result:= nil;
  for I:= 0 to AList.NamedChildCount - 1 do
    if not IsTrivia(AList.NamedChild(I)) then Result:= Result + [AList.NamedChild(I)];
end;

function IndexIn(const AStmts: TArray<TTSNode>; const N: TTSNode): Integer;
var
  I: Integer;
begin
  Result:= -1;
  for I:= 0 to High(AStmts) do
    if SameNode(AStmts[I], N) then Exit(I);
end;

function Ancestor(const N: TTSNode; const AType: string): TTSNode;
begin
  Result:= N;
  while (not Result.IsNull) and (Result.NodeType <> AType) do Result:= Result.Parent;
end;

{ the nearest ancestor-or-self of type AType that starts at (ALine, ACol) }
function AncestorAt(const N: TTSNode; const AType: string; ALine, ACol: Integer): TTSNode;
begin
  Result:= Ancestor(N, AType);
  if not StartsAt(Result, ALine, ACol) then Result:= Default(TTSNode);
end;

function HasDescendant(const N: TTSNode; const AType: string): Boolean;
var
  I: Integer;
begin
  Result:= False;
  if N.IsNull then Exit;
  for I:= 0 to N.NamedChildCount - 1 do
    if (N.NamedChild(I).NodeType = AType) or HasDescendant(N.NamedChild(I), AType) then Exit(True);
end;

function ChildOfType(const N: TTSNode; const AType: string): TTSNode;
var
  I: Integer;
begin
  Result:= Default(TTSNode);
  for I:= 0 to N.NamedChildCount - 1 do
    if N.NamedChild(I).NodeType = AType then Exit(N.NamedChild(I));
end;

{ the assignment a statement-list member is, or a null node }
function AssignOf(const S: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  if S.NodeType = 'assignment' then Result:= S
  else if (S.NodeType = 'statement') and (S.NamedChildCount = 1) and (S.NamedChild(0).NodeType = 'assignment') then
    Result:= S.NamedChild(0);
end;

{ the statement-list member that holds node N: N itself, or its 'statement' wrapper }
function ListMember(const N: TTSNode): TTSNode;
begin
  Result:= N;
  if (not Result.IsNull) and (Result.Parent.NodeType = 'statement') then Result:= Result.Parent;
end;

{ S is exactly one comment opened by AOpen and closed by AClose -- not a directive }
function IsOneComment(const S, AOpen, AClose: string): Boolean;
begin
  Result:= S.StartsWith(AOpen) and (not S.StartsWith(AOpen + '$')) and S.EndsWith(AClose)
    and (Pos(AClose, S) = Length(S) - Length(AClose) + 1);
end;

function IsCommentText(const S: string): Boolean;
begin
  Result:= S.StartsWith('//') or IsOneComment(S, '{', '}') or IsOneComment(S, '(*', '*)');
end;

{ a statement's text, lower-cased, without blanks, a trailing ';' or a trailing '()' }
function NormStmt(const S: string): string;
begin
  Result:= LowerCase(TNameRegEx.Replace(S, '\s+', ''));
  while Result.EndsWith(';') do Result:= Copy(Result, 1, Length(Result) - 1);
  if Result.EndsWith('()') then Result:= Copy(Result, 1, Length(Result) - 2);
end;

{ whitespace collapsed, trailing ';' dropped: "token-identical" for two bodies }
function NormBody(const S: string): string;
begin
  Result:= Trim(TNameRegEx.Replace(S, '\s+', ' '));
  while Result.EndsWith(';') do Result:= TrimRight(Copy(Result, 1, Length(Result) - 1));
end;

function StripSemi(const S: string): string;
begin
  Result:= TrimRight(S);
  while Result.EndsWith(';') do Result:= TrimRight(Copy(Result, 1, Length(Result) - 1));
end;

function IsSimplePath(const S: string): Boolean;
begin
  Result:= TNameRegEx.IsMatch(S, '^[A-Za-z_]\w*(\.[A-Za-z_]\w*)*$');
end;

function WordIn(const AText, AWord: string): Boolean;
begin
  Result:= TNameRegEx.IsMatch(AText, '(?<![\w])' + TNameRegEx.Escape(AWord) + '(?![\w])', [roIgnoreCase]);
end;

{ S with ACount leading blanks removed (fewer when it has fewer), or -ACount added }
function ShiftLeft(const S: string; ACount: Integer): string;
var
  Lead: Integer;
begin
  if ACount < 0 then Exit(StringOfChar(' ', -ACount) + S);
  Lead:= 0;
  while (Lead < ACount) and (Lead < Length(S)) and (S[Lead + 1] = ' ') do Inc(Lead);
  Result:= Copy(S, Lead + 1, MaxInt);
end;

function IsKeywordType(const T: string): Boolean;
begin
  Result:= (Length(T) > 1) and (T[1] = 'k') and CharInSet(T[2], ['A'..'Z']);
end;

function IsSideEffectFree(const ANode: TTSNode): Boolean;
var
  T: string ;
  I: Integer;
begin
  if ANode.IsNull then Exit(False);
  T:= ANode.NodeType;
  if not (MatchStr(T, ['identifier', 'literalNumber', 'literalString', 'literalChar', 'exprBinary', 'exprUnary',
                       'exprParens', 'exprDot', 'exprSubscript', 'exprBrackets', 'exprArgs', 'range'])
          or IsKeywordType(T)) then Exit(False);
  for I:= 0 to ANode.NamedChildCount - 1 do
    if not IsSideEffectFree(ANode.NamedChild(I)) then Exit(False);
  Result:= True;
end;

{ ---- TFx ---- }

{ the parsed view of APath; False when it does not parse or ALines is nil }
function OpenFx(const APath: string; ALines: TStrings; out AFx: TFx): Boolean;
var
  PF: TParsedFile;
begin
  AFx:= Default(TFx);
  AFx.Path := APath;
  AFx.Lines:= ALines;
  GFxPath  := APath;
  PF:= TAstParseCache.Get(APath);
  Result:= (PF.Tree <> nil) and (ALines <> nil);
  if not Result then Exit;
  AFx.Src := PF.Src;
  AFx.Root:= PF.Tree.RootNode;
end;

function TFx.Txt(const N: TTSNode): string;
var
  S, E: Integer;
begin
  Result:= '';
  if N.IsNull then Exit;
  S:= Integer(N.StartByte);
  E:= Integer(N.EndByte);
  if (E <= S) or (S < 0) or (E > Length(Src)) then Exit;
  Result:= TEncoding.UTF8.GetString(Src, S, E - S);
end;

function TFx.Line(ARow: Integer): string;
begin
  Result:= if (ARow >= 0) and (ARow < Lines.Count) then Lines[ARow] else '';
end;

function TFx.Indent(ARow: Integer): string;
var
  S: string ;
  I: Integer;
begin
  S:= Line(ARow);
  I:= 0;
  while (I < Length(S)) and CharInSet(S[I + 1], [' ', #9]) do Inc(I);
  Result:= Copy(S, 1, I);
end;

function TFx.Before(const N: TTSNode): string;
begin
  Result:= Copy(Line(Row(N)), 1, Col(N));
end;

function TFx.After(const N: TTSNode): string;
begin
  Result:= Copy(Line(ERow(N)), ECol(N) + 1, MaxInt);
end;

function TFx.Tail(const N: TTSNode): TTailKind;
var
  S: string;
begin
  S:= Trim(After(N));
  if S = '' then Exit(tkNone);
  if S[1] = ';' then
  begin
    S:= Trim(Copy(S, 2, MaxInt));
    if S = '' then Exit(tkSemi);
    if IsCommentText(S) then Exit(tkSemiComment);
    Exit(tkOther);
  end;
  Result:= if IsCommentText(S) then tkComment else tkOther;
end;

{ rows a fixer may rebuild from Lines: 7-bit text (AST columns are byte
  columns) and no conditional directive (the parse saw the active branch only) }
function TFx.Clean(AFirstRow, ALastRow: Integer): Boolean;
var
  R: Integer;
  S: string ;
  C: Char   ;
begin
  Result:= (AFirstRow >= 0) and (ALastRow >= AFirstRow) and (ALastRow < Lines.Count);
  if not Result then Exit;
  for R:= AFirstRow to ALastRow do
  begin
    S:= Lines[R];
    if S.Contains('{$') or S.Contains('(*$') then Exit(False);
    for C in S do
      if Ord(C) > MAX_ASCII then Exit(False);
  end;
end;

{ the deepest named node holding the 1-based point (ALine, ACol) }
function TFx.NodeAt(ALine, ACol: Integer): TTSNode;
var
  R, C : Integer;
  I    : Integer;
  Ch   : TTSNode;
  Found: Boolean;

  function StartsBy(const P: TTSPoint): Boolean;
  begin
    Result:= (Integer(P.Row) < R) or ((Integer(P.Row) = R) and (TAstParseCache.CharCol(GFxPath, P) - 1 <= C));
  end;

  function EndsAfter(const P: TTSPoint): Boolean;
  begin
    Result:= (Integer(P.Row) > R) or ((Integer(P.Row) = R) and (TAstParseCache.CharCol(GFxPath, P) - 1 > C));
  end;

begin
  R:= ALine - 1;
  C:= ACol - 1;
  Result:= Root;
  repeat
    Found:= False;
    for I:= 0 to Result.NamedChildCount - 1 do
    begin
      Ch:= Result.NamedChild(I);
      if StartsBy(Ch.StartPoint) and EndsAfter(Ch.EndPoint) then
      begin
        Result:= Ch;
        Found := True;
        Break;
      end;
    end;
  until not Found;
end;

{ the statement-list member that STARTS at (ALine, ACol), or a null node }
function TFx.StmtAt(ALine, ACol: Integer): TTSNode;
begin
  Result:= NodeAt(ALine, ACol);
  while (not Result.IsNull) and (not IsList(Result.Parent)) do Result:= Result.Parent;
  if not StartsAt(Result, ALine, ACol) then Result:= Default(TTSNode);
end;

{ ---- edits ---- }

function ReplaceRows(const AFx: TFx; AFirstRow, ALastRow: Integer; const ANew: TArray<string>): TTextEdit;
begin
  Result:= Default(TTextEdit);
  Result.FilePath  := AFx.Path;
  if Length(ANew) = 0 then
  begin
    Result.Kind   := tekDeleteLines;
    Result.Line   := AFirstRow + 1;
    Result.EndLine:= ALastRow + 1;
    Exit;
  end;
  Result.Kind      := tekReplaceLines;
  Result.Line      := AFirstRow + 1;
  Result.EndLine   := ALastRow + 1;
  Result.Text      := string.Join(sLineBreak, ANew);
  Result.ExpectText:= AFx.Line(AFirstRow);
end;

function ReplaceSpan(const AFx: TFx; const N: TTSNode; const AText: string): TTextEdit;
begin
  Result:= Default(TTextEdit);
  Result.FilePath  := AFx.Path;
  Result.Kind      := tekReplaceInLine;
  Result.Line      := Row(N) + 1;
  Result.Col       := Col(N) + 1;
  Result.EndCol    := ECol(N) + 1;
  Result.Text      := AText;
  Result.ExpectText:= Copy(AFx.Line(Row(N)), Col(N) + 1, ECol(N) - Col(N));
end;

{ deletes statement N when it owns its lines; a trailing comment survives on
  its own line at the statement's indent }
function DropStmt(const AFx: TFx; const N: TTSNode; out AEdit: TTextEdit): Boolean;
var
  S: string;
begin
  AEdit:= Default(TTextEdit);
  Result:= (Trim(AFx.Before(N)) = '') and AFx.Clean(Row(N), ERow(N));
  if not Result then Exit;
  case AFx.Tail(N) of
    tkNone, tkSemi: AEdit:= ReplaceRows(AFx, Row(N), ERow(N), nil);
    tkComment, tkSemiComment:
      begin
        S:= Trim(AFx.After(N));
        if S[1] = ';' then S:= Trim(Copy(S, 2, MaxInt));
        AEdit:= ReplaceRows(AFx, Row(N), ERow(N), [AFx.Indent(Row(N)) + S]);
      end;
  else
    Result:= False;
  end;
end;

{ rows AFirstRow..ALastRow with the smallest indent of their non-blank rows
  replaced by AIndent }
function Reindent(const AFx: TFx; AFirstRow, ALastRow: Integer; const AIndent: string): TArray<string>;
var
  R, MinI: Integer;
  S      : string ;
begin
  Result:= nil;
  MinI:= MaxInt;
  for R:= AFirstRow to ALastRow do
    if Trim(AFx.Line(R)) <> '' then MinI:= Min(MinI, Length(AFx.Indent(R)));
  for R:= AFirstRow to ALastRow do
  begin
    S:= AFx.Line(R);
    Result:= Result + [if Trim(S) = '' then '' else AIndent + Copy(S, MinI + 1, MaxInt)];
  end;
end;

{ node N's text as lines at AIndent: the first row cut at N's start, the last
  at its end, the rows between shifted left as far as the first one moved. Behind other text (`else if A then begin`, `1: begin`)
  the rows below count from the row of N, or a STEP deeper when none of them is at that indent. }
function NodeLines(const AFx: TFx; const N: TTSNode; const AIndent: string): TArray<string>;
var
  R, Delta: Integer;
  S       : string ;
begin
  if Row(N) = ERow(N) then
  begin
    Result:= [AIndent + Copy(AFx.Line(Row(N)), Col(N) + 1, ECol(N) - Col(N))];
    Exit;
  end;
  Result:= [AIndent + Copy(AFx.Line(Row(N)), Col(N) + 1, MaxInt)];
  Delta:= if Trim(AFx.Before(N)) = '' then Col(N) else Length(AFx.Indent(Row(N))) + Length(STEP);
  if Trim(AFx.Before(N)) <> '' then
    for R:= Row(N) + 1 to ERow(N) do
      if Trim(AFx.Line(R)) <> '' then Delta:= Max(Length(AFx.Indent(Row(N))), Min(Delta, Length(AFx.Indent(R))));
  Dec(Delta, Length(AIndent));
  for R:= Row(N) + 1 to ERow(N) do
  begin
    S:= AFx.Line(R);
    if R = ERow(N) then S:= Copy(S, 1, ECol(N));
    Result:= Result + [if Trim(S) = '' then '' else ShiftLeft(S, Delta)];
  end;
end;

{ the statements of a begin..end block re-indented to AIndent; False unless
  begin ends its line and end starts its line }
function BlockInner(const AFx: TFx; const ABlock: TTSNode; const AIndent: string; out AOut: TArray<string>): Boolean;
var
  KB, KE: TTSNode;
begin
  AOut:= nil;
  Result:= False;
  if (ABlock.NodeType <> 'block') or (ABlock.NamedChildCount < 2) then Exit;
  KB:= ABlock.NamedChild(0);
  KE:= ABlock.NamedChild(ABlock.NamedChildCount - 1);
  if (KB.NodeType <> 'kBegin') or (KE.NodeType <> 'kEnd') then Exit;
  if (Trim(AFx.After(KB)) <> '') or (Trim(AFx.Before(KE)) <> '') then Exit;
  if not AFx.Clean(Row(KB), ERow(KE)) then Exit;
  if Row(KE) > Row(KB) + 1 then AOut:= Reindent(AFx, Row(KB) + 1, Row(KE) - 1, AIndent);
  Result:= True;
end;

{ ends the last non-blank line of AOut with ';' when ASemi; False when that
  line ends in a comment the ';' cannot follow }
function EnsureSemi(var AOut: TArray<string>; ASemi: Boolean): Boolean;
var
  I: Integer;
  S: string ;
begin
  Result:= True;
  if not ASemi then Exit;
  for I:= High(AOut) downto 0 do
  begin
    S:= TrimRight(AOut[I]);
    if S = '' then Continue;
    if S.EndsWith(';') then Exit;
    if S.Contains('//') or S.Contains('}') or S.Contains('*)') then Exit(False);
    AOut[I]:= S + ';';
    Exit;
  end;
end;

procedure StripLastSemi(var AOut: TArray<string>);
begin
  if Length(AOut) > 0 then AOut[High(AOut)]:= StripSemi(AOut[High(AOut)]);
end;

{ the text after N up to and including a ';' that directly follows it }
function SemiFollows(const AFx: TFx; const N: TTSNode): Boolean;
begin
  Result:= Trim(AFx.After(N)).StartsWith(';');
end;

{ ';' when node N's own span ends in one (an if / case statement node holds
  its terminator, an assignment does not), else '' }
function TrailSemi(const AFx: TFx; const N: TTSNode): string;
begin
  Result:= if TrimRight(AFx.Txt(N)).EndsWith(';') then ';' else '';
end;

{ True when N is the LABEL of an Automation named argument Foo(Name := Value)
  (grammar v1.4.9 node exprArgNamed): the label names a dispatch parameter and
  is no use of a same-named local (GRL-F2 part 3, wave v151). The value is a
  real read and is never a label. }
function IsNamedArgLabel(const N: TTSNode): Boolean;
var
  P: TTSNode;
begin
  P:= N.Parent;
  Result:= (not P.IsNull) and (P.NodeType = 'exprArgNamed') and not SameNode(P.ChildByField('value'), N);
end;

{ is AName (case-insensitive) an identifier anywhere under N? A named-argument
  label is not a mention. }
function MentionsIdent(const AFx: TFx; const N: TTSNode; const AName: string): Boolean;
var
  I: Integer;
begin
  if N.IsNull or IsNamedArgLabel(N) then Exit(False);
  if (N.NodeType = 'identifier') and SameText(AFx.Txt(N), AName) then Exit(True);
  for I:= 0 to N.NamedChildCount - 1 do
    if MentionsIdent(AFx, N.NamedChild(I), AName) then Exit(True);
  Result:= False;
end;

procedure CollectIdents(const AFx: TFx; const N: TTSNode; const AName: string; var AOut: TArray<TTSNode>);
var
  I: Integer;
begin
  if N.IsNull or IsNamedArgLabel(N) then Exit;  { a named-argument label is no occurrence }
  if (N.NodeType = 'identifier') and SameText(AFx.Txt(N), AName) then AOut:= AOut + [N];
  for I:= 0 to N.NamedChildCount - 1 do CollectIdents(AFx, N.NamedChild(I), AName, AOut);
end;

{ the declVar name node of a local AName declared in ADefProc's own var
  sections, or a null node }
function LocalDecl(const AFx: TFx; const ADefProc: TTSNode; const AName: string): TTSNode;
var
  I, J, K: Integer;
  DV, V  : TTSNode;
begin
  Result:= Default(TTSNode);
  if ADefProc.IsNull then Exit;
  for I:= 0 to ADefProc.NamedChildCount - 1 do
  begin
    DV:= ADefProc.NamedChild(I);
    if DV.NodeType <> 'declVars' then Continue;
    for J:= 0 to DV.NamedChildCount - 1 do
    begin
      V:= DV.NamedChild(J);
      if V.NodeType <> 'declVar' then Continue;
      for K:= 0 to V.NamedChildCount - 1 do
        if (V.NamedChild(K).NodeType = 'identifier') and SameText(AFx.Txt(V.NamedChild(K)), AName) then
          Exit(V.NamedChild(K));
    end;
  end;
end;

{ a synthetic unused-local finding on a declaration name, for the unused-local
  fixer that owns how a shared `var A, B: T;` line is spliced }
function UnusedLocalAt(const AFx: TFx; const ADeclName: TTSNode): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.RuleId   := 'unused-local';
  Result.FilePath := AFx.Path;
  Result.StartLine:= Row(ADeclName) + 1;
  Result.StartCol := Col(ADeclName) + 1;
  Result.EndLine  := ERow(ADeclName) + 1;
  Result.EndCol   := ECol(ADeclName) + 1;
end;

{ one try / finally around the statements strictly after AOpen up to ABodyLast;
  a non-null AClose (a release statement after ABodyLast) is consumed -- its
  line becomes the finally, whose body is AFinally }
function WrapBetween(const AFx: TFx; const AOpen, ABodyFirst, ABodyLast, AClose: TTSNode;  // dl:ok too-many-exit-points@a6b4 -- REVIEWED 2026-10-27: a guard-clause ladder; every Exit declines a shape the fix must not rewrite
  const AFinally: string; out AEdit: TTextEdit): Boolean;
var
  LastRow: Integer;
  BodyEnd: Integer;
  R      : Integer;
  Consume: Boolean;
begin
  AEdit:= Default(TTextEdit);
  Result:= False;
  Consume:= not AClose.IsNull;
  if Row(ABodyFirst) <= ERow(AOpen) then Exit;                     { the body starts on a line of its own }
  if Trim(AFx.Before(ABodyFirst)) <> '' then Exit;
  if AFx.Tail(ABodyLast) = tkOther then Exit;
  LastRow:= ERow(ABodyLast);
  if Consume then
  begin
    if (Row(AClose) <= ERow(ABodyLast)) or (Trim(AFx.Before(AClose)) <> '') then Exit;
    if AFx.Tail(AClose) not in [tkNone, tkSemi] then Exit;
    LastRow:= ERow(AClose);
  end;
  if not AFx.Clean(Row(AOpen), LastRow) then Exit;
  BodyEnd:= if Consume then Row(AClose) else ERow(ABodyLast) + 1;
  if not WrapInTryFinally(AFx.Path, AFx.Lines, ERow(AOpen) + 2, BodyEnd, AFinally, AFx.Indent(Row(AOpen)), AEdit) then Exit;
  { the block starts at the opening statement (kept verbatim), so it covers the
    line a finding anchored on the open reports }
  for R:= ERow(AOpen) downto Row(AOpen) do AEdit.Text:= AFx.Line(R) + sLineBreak + AEdit.Text;
  AEdit.Line      := Row(AOpen) + 1;
  AEdit.ExpectText:= AFx.Line(Row(AOpen));
  AEdit.EndLine   := LastRow + 1;
  Result:= True;
end;

function WithSemi(const S: string): string;
begin
  Result:= StripSemi(Trim(S)) + ';';
end;

{ ==== the fixers ==== }

{ code-after-exit: an unconditional Exit / raise / Break / Continue / Halt
  mirrors TAstChecker's IsTerminator }
function IsTerminator(const AFx: TFx; const S: TTSNode): Boolean;
var
  Inner, Ent: TTSNode;
  Nm        : string ;
begin
  Result:= False;
  if S.NodeType = 'raise' then Exit(True);
  if (S.NodeType <> 'statement') or (S.NamedChildCount = 0) then Exit;
  Inner:= S.NamedChild(0);
  if Inner.NodeType = 'identifier' then
  begin
    Nm:= LowerCase(AFx.Txt(Inner));
    Result:= MatchStr(Nm, ['exit', 'break', 'continue', 'halt']);
  end
  else if Inner.NodeType = 'exprCall' then
  begin
    Ent:= Inner.ChildByField('entity');
    Result:= (not Ent.IsNull) and (Ent.NodeType = 'identifier') and MatchStr(LowerCase(AFx.Txt(Ent)), ['exit', 'halt']);
  end;
end;

{ Does a comment that starts on the rows AFirstRow..ALastRow stand in the subtree of N? }
function HasComment(const AFx: TFx; const N: TTSNode; AFirstRow, ALastRow: Integer): Boolean;
var
  I: Integer;
begin
  Result:= (N.NodeType = 'comment') and (Row(N) >= AFirstRow) and (Row(N) <= ALastRow);
  for I:= 0 to N.NamedChildCount - 1 do
    if not Result then Result:= HasComment(AFx, N.NamedChild(I), AFirstRow, ALastRow);
end;

{ code-after-exit: delete everything after the terminator to the end of the
  list. Only the FIRST finding of a list acts (it covers the later ones); a
  list whose dead part holds a goto label is reachable and left alone, and so
  is one with a comment in it: the note is somebody's text, not dead code. }
function FixCodeAfterExit(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;  // dl:ok too-many-exit-points@9b60 -- REVIEWED 2026-10-27: a guard-clause ladder; every Exit declines a shape the fix must not rewrite
var
  Fx  : TFx            ;
  N   : TTSNode        ;
  Kids: TArray<TTSNode>;
  Idx : Integer        ;
  I   : Integer        ;
  Last: TTSNode        ;
begin
  Result:= nil;
  if not OpenFx(AFinding.FilePath, ALines, Fx) then Exit;
  N:= Fx.StmtAt(AFinding.StartLine, AFinding.StartCol);
  if N.IsNull then Exit;
  Kids:= ListStmts(N.Parent);
  Idx:= IndexIn(Kids, N);
  if (Idx < 1) or (not IsTerminator(Fx, Kids[Idx - 1])) then Exit;
  for I:= 0 to Idx - 2 do
    if IsTerminator(Fx, Kids[I]) then Exit;
  for I:= Idx to High(Kids) do
    if (Kids[I].NodeType = 'label') or HasDescendant(Kids[I], 'label') then Exit;
  Last:= Kids[High(Kids)];
  if (Trim(Fx.Before(N)) <> '') or (Fx.Tail(Last) = tkOther) then Exit;
  { from the terminator on: a directive there means that another build runs past it }
  if not Fx.Clean(Row(Kids[Idx - 1]), ERow(Last)) then
  begin
    NoteFixRefused(AFinding, 'a conditional directive or a non-ASCII character stands in or before it');
    Exit;
  end;
  if (Fx.Tail(Last) in [tkComment, tkSemiComment]) or HasComment(Fx, N.Parent, Row(N), ERow(Last)) then
  begin
    NoteFixRefused(AFinding, 'the dead code holds a comment, which would vanish with it');
    Exit;
  end;
  Result:= [ReplaceRows(Fx, Row(N), ERow(Last), nil)];
end;

{ redundant-continue-exit: delete the trailing Continue / Exit -- only from a
  statement list, never the lone body of a `for .. do Continue;` }
function FixRedundantContinueExit(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  Fx: TFx      ;
  N : TTSNode  ;
  E : TTextEdit;
begin
  Result:= nil;
  if not OpenFx(AFinding.FilePath, ALines, Fx) then Exit;
  N:= Fx.StmtAt(AFinding.StartLine, AFinding.StartCol);
  if (not N.IsNull) and DropStmt(Fx, N, E) then Result:= [E];
end;

{ the text between two nodes (end of A to start of B), joined over rows }
function Between(const AFx: TFx; const A, B: TTSNode): string;
var
  R: Integer;
begin
  if ERow(A) = Row(B) then Exit(Copy(AFx.Line(Row(B)), ECol(A) + 1, Col(B) - ECol(A)));
  Result:= AFx.After(A);
  for R:= ERow(A) + 1 to Row(B) - 1 do Result:= Result + ' ' + AFx.Line(R);
  Result:= Result + ' ' + AFx.Before(B);
end;

{ True when N (a begin..end block) declares an inline variable or constant
  (`var X := ..`, `var X: T;`, `const C = ..`, `for var I ..`) outside a nested
  routine. Unwrapping such a block moves the declaration into the enclosing
  block: a managed variable is then finalized at the end of THAT block (later:
  a guard / lock interface outlives its statements), and a same-named inline
  declaration further down no longer compiles. }
function DeclaresInline(const N: TTSNode): Boolean;
var
  I: Integer;
  T: string;
begin
  Result:= False;
  if N.IsNull then Exit;
  for I:= 0 to N.NamedChildCount - 1 do
  begin
    T:= N.NamedChild(I).NodeType;
    if (T = 'defProc') or (T = 'lambda') then Continue;
    if (T = 'varDef') or (T = 'varAssignDef') or (T = 'constInline') or (T = 'declVars')
       or DeclaresInline(N.NamedChild(I)) then Exit(True);
  end;
end;

{ else-after-exit: `if C then Exit else S` -> `if C then Exit; S`, S moved out
  of the else (a begin..end is unwrapped). The if must be a member of a
  statement list -- inside another if's branch the split would change which
  statements the outer if guards (an else-if chain ARM is declined: its earlier
  arm may fall through). A begin..end else that declares an inline variable or
  constant is declined (v167): unwrapping it widens the declaration's scope and
  lifetime. }
function FixElseAfterExit(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;  // dl:ok too-many-exit-points@e2c6 -- REVIEWED 2026-12-04 v167 AUTOFIX-FIX: a guard-clause ladder; every Exit declines a shape the fix must not rewrite (v167 adds the inline-declaration decline)
var
  Fx           : TFx            ;
  K, N         : TTSNode        ;
  ThenN, ElseN : TTSNode        ;
  Ind          : string         ;
  Outp, Part   : TArray<string> ;
  R            : Integer        ;
begin
  Result:= nil;
  if not OpenFx(AFinding.FilePath, ALines, Fx) then Exit;
  K:= Fx.NodeAt(AFinding.StartLine, AFinding.StartCol);
  if K.NodeType <> 'kElse' then Exit;
  N:= K.Parent;
  if (N.NodeType <> 'ifElse') or (not IsList(N.Parent)) then Exit;
  ThenN:= N.ChildByField('then');
  ElseN:= N.ChildByField('else');
  if ThenN.IsNull or ElseN.IsNull then Exit;
  if (Trim(Fx.Before(N)) <> '') or (not Fx.Clean(Row(N), ERow(N))) then Exit;
  if not SameText(Trim(Between(Fx, ThenN, ElseN)), 'else') then Exit;   { a comment there would be lost }
  if Fx.Tail(ElseN) = tkOther then Exit;
  Ind:= Fx.Indent(Row(N));
  Outp:= nil;
  for R:= Row(N) to ERow(ThenN) - 1 do Outp:= Outp + [Fx.Line(R)];
  Outp:= Outp + [TrimRight(Copy(Fx.Line(ERow(ThenN)), 1, ECol(ThenN))) + ';'];
  if ElseN.NodeType = 'block' then
  begin
    if Fx.Tail(ElseN) not in [tkNone, tkSemi] then Exit;
    if DeclaresInline(ElseN) then Exit;
    if not BlockInner(Fx, ElseN, Ind, Part) then Exit;
    if not EnsureSemi(Part, SemiFollows(Fx, ElseN) or (TrailSemi(Fx, N) <> '')) then Exit;
  end
  else
  begin
    Part:= NodeLines(Fx, ElseN, Ind);
    Part[High(Part)]:= Part[High(Part)] + Fx.After(ElseN);
  end;
  Result:= [ReplaceRows(Fx, Row(N), ERow(ElseN), Outp + Part)];
end;

{ identical-then-else: `if C then S else S` -> `S` when C has no call (the
  condition is dropped). A block branch is unwrapped -- unless it declares an
  inline variable or constant (v167): unwrapped, a managed one would outlive
  its block (the block-keeping fixer in ParityExtChecks handles the usual
  layout first). }
function FixIdenticalAssignmentBranches(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;  // dl:ok too-many-exit-points@a1a9 -- REVIEWED 2026-12-04 v167 AUTOFIX-FIX: a guard-clause ladder; every Exit declines a shape the fix must not rewrite (v167 adds the inline-declaration decline)
var
  Fx          : TFx           ;
  N           : TTSNode       ;
  ThenN, ElseN: TTSNode       ;
  Part        : TArray<string>;
begin
  Result:= nil;
  if not OpenFx(AFinding.FilePath, ALines, Fx) then Exit;
  N:= AncestorAt(Fx.NodeAt(AFinding.StartLine, AFinding.StartCol), 'ifElse', AFinding.StartLine, AFinding.StartCol);
  if N.IsNull then Exit;
  var Why: string;
  if not RunsNoCode(Fx.Path, Fx.Src, N.ChildByField('condition'), Why) then
  begin
    NoteFixRefused(AFinding, Why);
    Exit;
  end;
  ThenN:= N.ChildByField('then');
  ElseN:= N.ChildByField('else');
  if ThenN.IsNull or ElseN.IsNull or (not Fx.Clean(Row(N), ERow(N))) then Exit;
  if (Row(N) = ERow(N)) and (ThenN.NodeType <> 'block') then
  begin
    Result:= [ReplaceSpan(Fx, N, StripSemi(Fx.Txt(ThenN)) + TrailSemi(Fx, N))];
    Exit;
  end;
  if (Trim(Fx.Before(N)) <> '') or (not IsList(ListMember(N).Parent)) or (Fx.Tail(ElseN) = tkOther) then Exit;
  if ThenN.NodeType = 'block' then
  begin
    if Fx.Tail(ElseN) not in [tkNone, tkSemi] then Exit;
    if DeclaresInline(ThenN) then Exit;
    if not BlockInner(Fx, ThenN, Fx.Indent(Row(N)), Part) then Exit;
    if not EnsureSemi(Part, SemiFollows(Fx, ElseN) or (TrailSemi(Fx, N) <> '')) then Exit;
  end
  else
  begin
    Part:= NodeLines(Fx, ThenN, Fx.Indent(Row(N)));
    Part[High(Part)]:= Part[High(Part)] + Fx.After(ElseN);
  end;
  Result:= [ReplaceRows(Fx, Row(N), ERow(ElseN), Part)];
end;

{ True when N is, or holds, an if that the grammar gave the else of a case. }
function HoldsElseOfCase(const AFx: TFx; const N: TTSNode): Boolean;
begin
  Result:= IsElseOfCase(N, AFx.Src);
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
    if Result then Break
    else Result:= HoldsElseOfCase(AFx, N.NamedChild(I));
end;

{ case-with-too-few-branches: one arm with ONE plain label -> an if. Ranges,
  label lists, comments inside the case, and an arm that holds an if while
  the case has an else part (dangling else) stay. }
function FixCaseFewBranches(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;  // dl:ok too-many-exit-points@b661, cyclomatic-complexity@19b1 -- REVIEWED 2026-10-27: a guard-clause ladder; every Exit declines a shape the fix must not rewrite
var
  Fx          : TFx            ;
  N, C, Sel   : TTSNode        ;
  Lbl, Body, V: TTSNode        ;
  Arms, Els   : TArray<TTSNode>;
  InElse      : Boolean        ;
  I           : Integer        ;
  SelTxt, Cond: string         ;
  Ind, S      : string         ;
  Outp, Part  : TArray<string> ;
begin
  Result:= nil;
  if not OpenFx(AFinding.FilePath, ALines, Fx) then Exit;
  N:= AncestorAt(Fx.NodeAt(AFinding.StartLine, AFinding.StartCol), 'case', AFinding.StartLine, AFinding.StartCol);
  if N.IsNull or HasDescendant(N, 'comment') or (not Fx.Clean(Row(N), ERow(N))) then Exit;
  Sel:= Default(TTSNode);
  Arms:= nil;
  Els := nil;
  InElse:= False;
  for I:= 0 to N.NamedChildCount - 1 do
  begin
    C:= N.NamedChild(I);
    if C.NodeType = 'kElse' then InElse:= True
    else if C.NodeType = 'caseCase' then Arms:= Arms + [C]
    else if IsTrivia(C) then Continue
    else if InElse then Els:= Els + [C]
    else if Sel.IsNull then Sel:= C;
  end;
  if (Length(Arms) <> 1) or Sel.IsNull or (Row(Sel) <> ERow(Sel)) then Exit;
  Lbl := Arms[0].ChildByField('label');
  Body:= Arms[0].ChildByField('body');
  if Lbl.IsNull or Body.IsNull or (Lbl.NamedChildCount <> 1) then Exit;
  V:= Lbl.NamedChild(0);
  if not (MatchStr(V.NodeType, ['literalNumber', 'literalString', 'literalChar', 'identifier', 'exprDot'])
          or ((V.NodeType = 'exprUnary') and IsSideEffectFree(V))) then Exit;
  if (Length(Els) > 0) and ((Body.NodeType = 'if') or HasDescendant(Body, 'if')) then Exit;
  if StripSemi(Fx.Txt(Body)) = '' then Exit;
  if HoldsElseOfCase(Fx, Body) then
  begin
    NoteFixRefused(AFinding, 'the else part of the case would belong to the if in its branch');
    Exit;
  end;
  if (Length(Els) = 0) and ElseFollows(ALines, ERow(N) + 1, TAstParseCache.CharCol(Fx.Path, N.EndPoint)) then
  begin
    NoteFixRefused(AFinding, 'the else behind the case would belong to the new if');
    Exit;
  end;
  SelTxt:= Fx.Txt(Sel);
  if not MatchStr(Sel.NodeType, ['identifier', 'exprDot', 'exprCall', 'exprSubscript']) then SelTxt:= '(' + SelTxt + ')';
  Cond:= SelTxt + ' = ' + Fx.Txt(V);
  if Row(N) = ERow(N) then
  begin
    if Length(Els) > 1 then Exit;
    S:= 'if ' + Cond + ' then ' + StripSemi(Fx.Txt(Body));
    if Length(Els) = 1 then S:= S + ' else ' + StripSemi(Fx.Txt(Els[0]));
    Result:= [ReplaceSpan(Fx, N, S + TrailSemi(Fx, N))];
    Exit;
  end;
  if (Trim(Fx.Before(N)) <> '') or (Fx.Tail(N) = tkOther) then Exit;
  Ind:= Fx.Indent(Row(N));
  Outp:= [Ind + 'if ' + Cond + ' then'];
  Part:= NodeLines(Fx, Body, Ind + STEP);
  StripLastSemi(Part);
  Outp:= Outp + Part;
  if Length(Els) = 1 then
  begin
    Part:= NodeLines(Fx, Els[0], Ind + STEP);
    StripLastSemi(Part);
    Outp:= Outp + [Ind + 'else'] + Part;
  end
  else if Length(Els) > 1 then
  begin
    Outp:= Outp + [Ind + 'else', Ind + 'begin'];
    for var Item in Els do
    begin
      Part:= NodeLines(Fx, Item, Ind + STEP);
      if not EnsureSemi(Part, True) then Exit;
      Insert(Part, Outp, Length(Outp));   { append }
    end;
    Outp:= Outp + [Ind + 'end'];
  end;
  Outp[High(Outp)]:= Outp[High(Outp)] + TrailSemi(Fx, N) + Fx.After(N);
  Result:= [ReplaceRows(Fx, Row(N), ERow(N), Outp)];
end;

{ the assignment whose lhs starts at (ALine, ACol), when it is a plain `:=`
  which runs no code and which is a member of a statement list. A store that
  may run code is refused with the reason, noted for AFinding. }
function DeadAssignment(const AFx: TFx; const AFinding: TLintFinding; ALine, ACol: Integer; out AStmt: TTSNode): Boolean;
var
  A  : TTSNode;
  Why: string ;
begin
  AStmt:= Default(TTSNode);
  A:= Ancestor(AFx.NodeAt(ALine, ACol), 'assignment');
  { `var X: T := V` is an assignment whose lhs is the declaration: dropping it drops X itself }
  Result:= (not A.IsNull) and StartsAt(A.ChildByField('lhs'), ALine, ACol)
    and (A.ChildByField('lhs').NodeType <> 'varAssignDef')
    and (A.ChildByField('operator').NodeType = 'kAssign');
  if not Result then Exit;
  if not StoreRunsNoCode(AFx.Path, AFx.Src, A, Why) then
  begin
    NoteFixRefused(AFinding, Why);
    Exit(False);
  end;
  AStmt:= ListMember(A);
  Result:= IsList(AStmt.Parent);
end;

{ A comment about what a statement does, and nothing else: no review or tool marker, no note to do something, no heading,
  no ruler, no old code, no doc comment. }
function IsProse(const AFx: TFx; const AComment: TTSNode): Boolean;
const
  BRACE     = '{';
  OLD_BRACE = '(*';
  SLASHES   = '//';
var
  S: string;
begin
  S:= AFx.Txt(AComment);
  S:= Trim(if S.StartsWith(BRACE) then Copy(S, Length(BRACE) + 1, Length(S) - 2 * Length(BRACE))
    else if S.StartsWith(OLD_BRACE) then Copy(S, Length(OLD_BRACE) + 1, Length(S) - 2 * Length(OLD_BRACE))
    else Copy(S, Length(SLASHES) + 1, MaxInt));
  Result:= (S <> '') and ((Ord(S[1]) > MAX_ASCII) or CharInSet(S[1], ['A'..'Z', 'a'..'z', '0'..'9'])) and not TNameRegEx.IsMatch(S, NO_PROSE, [roIgnoreCase, roMultiLine]);
end;

{ A comment that has its rows to itself. What follows it is read from the parsed bytes: Lines may hold text outside ASCII in
  another decoding, so a column behind such text does not fit there. }
function OwnsRows(const AFx: TFx; const AComment: TTSNode): Boolean;
var
  At: Integer;
begin
  Result:= (AComment.NodeType = 'comment') and (Trim(AFx.Before(AComment)) = '');
  At:= Integer(AComment.EndByte);
  while Result and (At < Length(AFx.Src)) and (AFx.Src[At] <> Ord(#10)) and (AFx.Src[At] <> Ord(#13)) do
  begin
    Result:= AFx.Src[At] in [Ord(' '), Ord(#9)];
    Inc(At);
  end;
end;

{ The first row of the comment directly above statement N, when that comment speaks of N alone; else the row of N.
  N alone: the comment has the indent of N, and the text goes on after N with a blank row, the next comment or the end of
  the list. The first comment of a list may speak of the whole list, so there only the next comment counts. }
function RowWithComment(const AFx: TFx; const N: TTSNode): Integer;  // dl:ok too-many-exit-points@c7a4 -- REVIEWED 2026-12-26 W42: a guard-clause ladder; every Exit keeps a comment that may speak of more than the statement
var
  L, C       : TTSNode;
  At, I, Top : Integer;
  R          : Integer;
  HasNextText: Boolean;
begin
  Result:= Row(N);
  L:= N.Parent;
  At:= 0;
  while (At < L.NamedChildCount) and not SameNode(L.NamedChild(At), N) do Inc(At);
  if At = L.NamedChildCount then Exit;
  Top:= Row(N);
  I:= At - 1;
  while (I >= 0) and (ERow(L.NamedChild(I)) = Top - 1) and (L.NamedChild(I).NodeType = 'comment') and
    (Trim(AFx.Before(L.NamedChild(I))) = '') do
  begin
    C:= L.NamedChild(I);
    if (Col(C) <> Col(N)) or not OwnsRows(AFx, C) or not IsProse(AFx, C) then Exit;
    Top:= Row(C);
    Dec(I);
  end;
  if Top = Row(N) then Exit;
  R:= Top - 1;
  while (R > 0) and (Trim(AFx.Line(R)) = '') do Dec(R);
  if AFx.Line(R).Contains('{$') or AFx.Line(R).Contains('(*$') then Exit;
  R:= ERow(N) + 1;
  HasNextText:= False;
  if At + 1 < L.NamedChildCount then
  begin
    C:= L.NamedChild(At + 1);
    HasNextText:= (Row(C) = R) and OwnsRows(AFx, C) and IsProse(AFx, C);
  end;
  if not HasNextText then
  begin
    var LStmts: TArray<TTSNode>:= ListStmts(L);
    var LIndex: Integer:= IndexIn(LStmts, N);
    if LIndex <= 0 then Exit;
    if (Trim(AFx.Line(R)) <> '') and ((LIndex < High(LStmts)) or (Row(L.NamedChild(L.NamedChildCount - 1)) <> R) or
      (L.NamedChild(L.NamedChildCount - 1).NodeType <> 'kEnd')) then Exit;
  end;
  Result:= Top;
end;
{ overwrite-before-read: delete the first (dead) store when its rhs has no call, and the comment that speaks of it alone }
function FixOverwriteBeforeRead(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  Fx: TFx      ;
  S : TTSNode  ;
  E : TTextEdit;
begin
  Result:= nil;
  if not OpenFx(AFinding.FilePath, ALines, Fx) then Exit;
  if not DeadAssignment(Fx, AFinding, AFinding.StartLine, AFinding.StartCol, S) or not DropStmt(Fx, S, E) then Exit;
  if E.Kind = tekDeleteLines then E.Line:= RowWithComment(Fx, S) + 1;
  Result:= [E];
end;

{ write-only-local, one finding: the deletions of every store to the local;
  False (nothing) unless EVERY mention of the name in the routine is the lhs
  of a call-free `:=` that can be deleted }
function WriteOnlyEdits(const AFx: TFx; const AFinding: TLintFinding; out AEdits: TArray<TTextEdit>): Boolean;  // dl:ok too-many-exit-points@cd3b -- REVIEWED 2026-10-27: a guard-clause ladder; every Exit declines a shape the fix must not rewrite
var
  NameN, DefProc: TTSNode        ;
  Occ           : TArray<TTSNode>;
  O, S          : TTSNode        ;
  E             : TTextEdit      ;
  Nm            : string         ;
begin
  AEdits:= nil;
  Result:= False;
  NameN:= AFx.NodeAt(AFinding.StartLine, AFinding.StartCol);
  if (NameN.NodeType <> 'identifier') or (not StartsAt(NameN, AFinding.StartLine, AFinding.StartCol)) then Exit;
  if Ancestor(NameN, 'declVars').IsNull then Exit;           { an inline var: no section to splice }
  DefProc:= Ancestor(NameN, 'defProc');
  if DefProc.IsNull then Exit;
  Nm:= AFx.Txt(NameN);
  Occ:= nil;
  CollectIdents(AFx, DefProc, Nm, Occ);
  for O in Occ do
  begin
    if SameNode(O, NameN) then Continue;
    if not Ancestor(O, 'declVars').IsNull then Exit;         { a nested routine re-declares the name }
    if not DeadAssignment(AFx, AFinding, Row(O) + 1, Col(O) + 1, S) then Exit;
    if not DropStmt(AFx, S, E) then Exit;
    if E.Kind = tekDeleteLines then E.Line:= RowWithComment(AFx, S) + 1;
    AEdits:= AEdits + [E];
  end;
  Result:= True;
end;

{ write-only-local (per FILE): delete the stores, then the declarations
  through the unused-local fixer, which splices a shared `var A, B: T;` line }
function FixWriteOnlyLocals(const APath: string; const AFindings: TArray<TLintFinding>; out AFixed: Integer): TArray<TTextEdit>;
var
  SL       : TStringList        ;
  Fx       : TFx                ;
  F        : TLintFinding       ;
  Own      : TArray<TTextEdit>  ;
  Edits    : TArray<TTextEdit>  ;
  Decl     : TArray<TTextEdit>  ;
  Synth    : TArray<TLintFinding>;
  DeclFixed: Integer            ;
begin
  Result:= nil;
  AFixed:= 0;
  if not TFile.Exists(APath) then Exit;
  SL:= TStringList.Create;
  try
    SL.Text:= TEncoding.UTF8.GetString(EnsureUtf8Bytes(TSourceFile.ReadAllBytes(APath), APath)); { 1.52 BK-COLS2: character columns need the parser's decoding }
    if not OpenFx(APath, SL, Fx) then Exit;
    Edits:= nil;
    Synth:= nil;
    for F in AFindings do
    begin
      if not (SameText(F.RuleId, 'write-only-local') and SameText(F.FilePath, APath)) then Continue;
      if not WriteOnlyEdits(Fx, F, Own) then Continue;
      Insert(Own, Edits, Length(Edits));   { append }
      Synth:= Synth + [UnusedLocalAt(Fx, Fx.NodeAt(F.StartLine, F.StartCol))];
    end;
    if Length(Synth) = 0 then Exit;
    DeclFixed:= 0;
    Decl:= TAstChecker.BuildUnusedLocalFixEdits(APath, Synth, DeclFixed);
    if DeclFixed = 0 then Exit;                                 { no declaration to remove: leave it all }
    Result:= Edits + Decl;
    AFixed:= Length(Synth);
  finally
    SL.Free;
  end;
end;

{ swap-without-temp: `A := B; B := A;` -> `var LSwap := A; A := B; B := LSwap;` }
function FixSwapWithoutTemp(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;  // dl:ok too-many-exit-points@f7fa -- REVIEWED 2026-10-27: a guard-clause ladder; every Exit declines a shape the fix must not rewrite
var
  Fx            : TFx            ;
  A1, A2, S1, S2: TTSNode        ;
  Kids          : TArray<TTSNode>;
  Idx           : Integer        ;
  Rhs2          : TTSNode        ;
  L2            : string         ;
begin
  Result:= nil;
  if not OpenFx(AFinding.FilePath, ALines, Fx) then Exit;
  A2:= AncestorAt(Fx.NodeAt(AFinding.StartLine, AFinding.StartCol), 'assignment', AFinding.StartLine, AFinding.StartCol);
  if A2.IsNull then Exit;
  S2:= ListMember(A2);
  if not IsList(S2.Parent) then Exit;
  Kids:= ListStmts(S2.Parent);
  Idx:= IndexIn(Kids, S2);
  if Idx < 1 then Exit;
  S1:= Kids[Idx - 1];
  A1:= AssignOf(S1);
  if A1.IsNull then Exit;
  if not (SameText(Fx.Txt(A1.ChildByField('lhs')), Fx.Txt(A2.ChildByField('rhs')))
          and SameText(Fx.Txt(A1.ChildByField('rhs')), Fx.Txt(A2.ChildByField('lhs')))) then Exit;
  if WordIn(Fx.Txt(Ancestor(S2, 'defProc')), 'LSwap') then Exit;
  if (Row(S1) <> ERow(S1)) or (Row(S2) <> ERow(S2)) or (Row(S2) <> Row(S1) + 1) then Exit;
  if (Trim(Fx.Before(S1)) <> '') or (Trim(Fx.Before(S2)) <> '') then Exit;
  if (Fx.Tail(S1) = tkOther) or (Fx.Tail(S2) = tkOther) or (not Fx.Clean(Row(S1), Row(S2))) then Exit;
  Rhs2:= A2.ChildByField('rhs');
  L2:= Fx.Line(Row(S2));
  Result:= [ReplaceRows(Fx, Row(S1), Row(S2),
    [Fx.Indent(Row(S1)) + 'var LSwap := ' + Fx.Txt(A1.ChildByField('lhs')) + ';',
     Fx.Line(Row(S1)),
     Copy(L2, 1, Col(Rhs2)) + 'LSwap' + Copy(L2, ECol(Rhs2) + 1, MaxInt)])];
end;

{ exception-constructed-but-not-raised: prefix `raise ` to the statement }
function FixExceptionNotRaised(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  Fx: TFx      ;
  S : TTSNode  ;
  E : TTextEdit;
begin
  Result:= nil;
  if not OpenFx(AFinding.FilePath, ALines, Fx) then Exit;
  S:= AncestorAt(Fx.NodeAt(AFinding.StartLine, AFinding.StartCol), 'statement', AFinding.StartLine, AFinding.StartCol);
  if S.IsNull or (not Fx.Clean(Row(S), Row(S))) then Exit;
  E:= Default(TTextEdit);
  E.FilePath:= Fx.Path;
  E.Kind    := tekInsertInLine;
  E.Line    := AFinding.StartLine;
  E.Col     := AFinding.StartCol;
  E.Text    := 'raise ';
  Result:= [E];
end;

{ is System.SysUtils (or SysUtils) in a uses clause of the file? }
function UsesSysUtils(const AFx: TFx): Boolean;
begin
  Result:= TNameRegEx.IsMatch(AFx.Lines.Text, '\buses\b[^;]*\bSysUtils\b', [roIgnoreCase]);
end;

{ bare-except: `except S end` -> `except on E: Exception do begin S end; end`.
  Risky: a raised non-Exception object is no longer caught. Declines when the
  body already names an E (the handler variable would shadow it) or the unit
  does not use SysUtils (Exception would not resolve). }
function FixBareExcept(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;  // dl:ok too-many-exit-points@9c76 -- REVIEWED 2026-10-27: a guard-clause ladder; every Exit declines a shape the fix must not rewrite
var
  Fx           : TFx           ;
  K, T, Body   : TTSNode       ;
  KE           : TTSNode       ;
  R, R1, R2    : Integer       ;
  BI           : string        ;
  Outp         : TArray<string>;
begin
  Result:= nil;
  if not OpenFx(AFinding.FilePath, ALines, Fx) then Exit;
  K:= Fx.NodeAt(AFinding.StartLine, AFinding.StartCol);
  if K.NodeType <> 'kExcept' then Exit;
  T:= K.Parent;
  Body:= K.NextNamedSibling;
  if (T.NodeType <> 'try') or Body.IsNull or (Body.NodeType <> 'statements') then Exit(RefuseFix(AFinding, 'the except part holds no plain statements'));
  KE:= T.NamedChild(T.NamedChildCount - 1);
  if (KE.NodeType <> 'kEnd') or (Fx.Tail(K) not in [tkNone, tkComment]) or (Row(Body) <= Row(K)) or (Trim(Fx.Before(Body)) <> '')
    or (Trim(Fx.Before(KE)) <> '') then Exit(RefuseFix(AFinding, 'except, its statements and end do not stand on lines of their own'));
  if MentionsIdent(Fx, Body, 'E') then Exit(RefuseFix(AFinding, 'the handler already uses the name E'));
  if not UsesSysUtils(Fx) then Exit(RefuseFix(AFinding, 'the unit does not use System.SysUtils, which declares Exception'));
  R1:= Row(K) + 1;
  R2:= Row(KE) - 1;
  if not Fx.Clean(Row(K), R2) then Exit(RefuseFix(AFinding, 'a directive or a non-ASCII character stands in the handler'));
  BI:= Fx.Indent(Row(Body));
  Outp:= [Fx.Line(Row(K)), BI + 'on E: Exception do', BI + 'begin'];
  for R:= R1 to R2 do
    Outp:= Outp + [if Trim(Fx.Line(R)) = '' then '' else STEP + Fx.Line(R)];
  Outp:= Outp + [BI + 'end;'];
  Result:= [ReplaceRows(Fx, Row(K), R2, Outp)];
end;

{ duplicate-exception-handler: delete the shadowed `on E: X do ...` when its
  body is token-identical to the first handler for X (removal is then exactly
  what the code already does); differing bodies stay -- the author may have
  meant a different ORDER }
function FixDuplicateHandler(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  Fx      : TFx      ;
  N, T, H : TTSNode  ;
  First   : TTSNode  ;
  I       : Integer  ;
  E       : TTextEdit;
begin
  Result:= nil;
  if not OpenFx(AFinding.FilePath, ALines, Fx) then Exit;
  N:= AncestorAt(Fx.NodeAt(AFinding.StartLine, AFinding.StartCol), 'exceptionHandler', AFinding.StartLine, AFinding.StartCol);
  if N.IsNull then Exit;
  T:= N.Parent;
  First:= Default(TTSNode);
  for I:= 0 to T.NamedChildCount - 1 do
  begin
    H:= T.NamedChild(I);
    if SameNode(H, N) then Break;
    if (H.NodeType = 'exceptionHandler')
       and SameText(NormStmt(Fx.Txt(H.ChildByField('exception'))), NormStmt(Fx.Txt(N.ChildByField('exception')))) then
    begin
      First:= H;
      Break;
    end;
  end;
  if First.IsNull then Exit;
  if NormBody(Fx.Txt(First.ChildByField('body'))) <> NormBody(Fx.Txt(N.ChildByField('body'))) then Exit;
  if DropStmt(Fx, N, E) then Result:= [E];
end;

{ criticalsection-not-released: `Enter; S; Leave` in one list ->
  `Enter; try S finally Leave end`. A release inside S (an early Leave) or
  one in another routine stays. }
function FixCriticalSection(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;  // dl:ok too-many-exit-points@9b4d -- REVIEWED 2026-10-27: a guard-clause ladder; every Exit declines a shape the fix must not rewrite
var
  Fx       : TFx            ;
  S        : TTSNode        ;
  Kids     : TArray<TTSNode>;
  Idx, J, K: Integer        ;
  Key, Rel : string         ;
  M        : TMatch         ;
  E        : TTextEdit      ;
begin
  Result:= nil;
  if not OpenFx(AFinding.FilePath, ALines, Fx) then Exit;
  S:= Fx.StmtAt(AFinding.StartLine, AFinding.StartCol);
  if S.IsNull then Exit;
  Key:= NormStmt(Fx.Txt(S));
  Rel:= '';
  M:= TNameRegEx.Match(Key, '^(.+)\.enter$');
  if M.Success then Rel:= M.Groups[1].Value + '.leave';
  M:= TNameRegEx.Match(Key, '^(.+)\.acquire$');
  if M.Success then Rel:= M.Groups[1].Value + '.release';
  M:= TNameRegEx.Match(Key, '^tmonitor\.enter\((.+)\)$');
  if M.Success then Rel:= 'tmonitor.exit(' + M.Groups[1].Value + ')';
  M:= TNameRegEx.Match(Key, '^entercriticalsection\((.+)\)$');
  if M.Success then Rel:= 'leavecriticalsection(' + M.Groups[1].Value + ')';
  if Rel = '' then Exit;
  Kids:= ListStmts(S.Parent);
  Idx:= IndexIn(Kids, S);
  for J:= Idx + 1 to High(Kids) do
    if NormStmt(Fx.Txt(Kids[J])) = Rel then
    begin
      if J = Idx + 1 then Exit(RefuseFix(AFinding, 'nothing stands between the two calls'));
      for K:= Idx + 1 to J - 1 do
        if NormStmt(Fx.Txt(Kids[K])).Contains(Rel) then Exit(RefuseFix(AFinding, 'the lock is also released between the two calls'));
      if WrapBetween(Fx, S, Kids[Idx + 1], Kids[J - 1], Kids[J], WithSemi(Fx.Txt(Kids[J])), E) then Result:= [E]
      else NoteFixRefused(AFinding, 'the statements share a line with other code, or a directive stands between them');
      Exit;
    end;
  Result:= RefuseFix(AFinding, 'the call that releases the lock is not in the same block');
end;

{ is AStmt a release of AName: Free / DisposeOf / Destroy / FreeAndNil? }
function IsFreeOf(const AStmt, AName: string): Boolean;
var
  X: string;
begin
  X:= LowerCase(AName);
  Result:= MatchStr(AStmt, [X + '.free', X + '.disposeof', X + '.destroy', 'freeandnil(' + X + ')']);
end;

function MentionsFreeOf(const AStmt, AName: string): Boolean;
var
  X: string;
begin
  X:= LowerCase(AName);
  Result:= AStmt.Contains(X + '.free') or AStmt.Contains(X + '.disposeof') or AStmt.Contains(X + '.destroy')
    or AStmt.Contains('freeandnil(' + X) or AStmt.Contains(X + ':=');
end;

{ dataset-open-without-close: `Q.Open; S` -> `Q.Open; try S finally Q.Close end`
  for a LOCAL Q only (a shared field dataset is someone else's). The wrap ends
  before a statement that frees Q; an explicit Q.Close later in the list moves
  into the finally. }
function FixDatasetOpen(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;  // dl:ok too-many-exit-points@b7a2 -- REVIEWED 2026-10-27: a guard-clause ladder; every Exit declines a shape the fix must not rewrite
var
  Fx      : TFx            ;
  S, CloseN: TTSNode       ;
  Kids    : TArray<TTSNode>;
  Idx, J  : Integer        ;
  Last    : Integer        ;
  Q, K    : string         ;
  M       : TMatch         ;
  E       : TTextEdit      ;
begin
  Result:= nil;
  if not OpenFx(AFinding.FilePath, ALines, Fx) then Exit;
  S:= Fx.StmtAt(AFinding.StartLine, AFinding.StartCol);
  if S.IsNull then Exit;
  M:= TNameRegEx.Match(StripSemi(Trim(Fx.Txt(S))), '^([A-Za-z_]\w*)\s*\.\s*Open\s*(\(\s*\))?$', [roIgnoreCase]);
  if not M.Success then Exit;
  Q:= M.Groups[1].Value;
  if LocalDecl(Fx, Ancestor(S, 'defProc'), Q).IsNull then Exit;
  Kids:= ListStmts(S.Parent);
  Idx:= IndexIn(Kids, S);
  CloseN:= Default(TTSNode);
  Last:= High(Kids);
  for J:= Idx + 1 to High(Kids) do
  begin
    K:= NormStmt(Fx.Txt(Kids[J]));
    if K = LowerCase(Q) + '.close' then
    begin
      CloseN:= Kids[J];
      Last:= J - 1;
      Break;
    end;
    if IsFreeOf(K, Q) then
    begin
      Last:= J - 1;
      Break;
    end;
    if MentionsFreeOf(K, Q) or K.Contains(LowerCase(Q) + '.close') then Exit;
  end;
  if Last <= Idx then Exit;
  if WrapBetween(Fx, S, Kids[Idx + 1], Kids[Last], CloseN, Q + '.Close;', E) then Result:= [E];
end;

{ unprotected-object-free: `X := T.Create; S; X.Free` in one list ->
  `X := T.Create; try S finally X.Free end` }
function FixUnprotectedFree(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  Fx      : TFx            ;
  S, A    : TTSNode        ;
  Kids    : TArray<TTSNode>;
  Idx, J  : Integer        ;
  Open, K : Integer        ;
  X, Key  : string         ;
  M       : TMatch         ;
  E       : TTextEdit      ;
begin
  Result:= nil;
  if not OpenFx(AFinding.FilePath, ALines, Fx) then Exit;
  S:= Fx.StmtAt(AFinding.StartLine, AFinding.StartCol);
  if S.IsNull then Exit;
  Key:= NormStmt(Fx.Txt(S));
  M:= TNameRegEx.Match(Key, '^(.+)\.(free|disposeof)$');
  if M.Success then X:= M.Groups[1].Value
  else
  begin
    M:= TNameRegEx.Match(Key, '^freeandnil\((.+)\)$');
    if not M.Success then Exit;
    X:= M.Groups[1].Value;
  end;
  Kids:= ListStmts(S.Parent);
  Idx:= IndexIn(Kids, S);
  Open:= -1;
  for J:= Idx - 1 downto 0 do
  begin
    A:= AssignOf(Kids[J]);
    if (not A.IsNull) and (NormStmt(Fx.Txt(A.ChildByField('lhs'))) = X) then
    begin
      if TNameRegEx.IsMatch(Fx.Txt(A.ChildByField('rhs')), '\.\s*Create\b', [roIgnoreCase]) then Open:= J;
      Break;
    end;
  end;
  if (Open < 0) or (Open = Idx - 1) then Exit;
  for K:= Open + 1 to Idx - 1 do
    if MentionsFreeOf(NormStmt(Fx.Txt(Kids[K])), X) then Exit;
  if WrapBetween(Fx, Kids[Open], Kids[Open + 1], Kids[Idx - 1], S, WithSemi(Fx.Txt(S)), E) then Result:= [E];
end;

{ create-inside-try: move `X := T.Create(..)`, the first statement of a try
  whose finally ONLY frees X, above the try. A finally that frees more stays:
  a failed Create would then leak what the finally also releases. }
function FixCreateInsideTry(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;  // dl:ok too-many-exit-points@6242 -- REVIEWED 2026-10-27: a guard-clause ladder; every Exit declines a shape the fix must not rewrite
var
  Fx              : TFx            ;
  A, S, Sts, T    : TTSNode        ;
  KF, FinSts      : TTSNode        ;
  Kids, Fin       : TArray<TTSNode>;
begin
  Result:= nil;
  if not OpenFx(AFinding.FilePath, ALines, Fx) then Exit;
  A:= AncestorAt(Fx.NodeAt(AFinding.StartLine, AFinding.StartCol), 'assignment', AFinding.StartLine, AFinding.StartCol);
  if A.IsNull then Exit;
  S:= ListMember(A);
  Sts:= S.Parent;
  T:= Sts.Parent;
  if (Sts.NodeType <> 'statements') or (T.NodeType <> 'try') or (not SameNode(T.ChildByField('try'), Sts)) then Exit;
  Kids:= ListStmts(Sts);
  if (Length(Kids) = 0) or (not SameNode(Kids[0], S)) then Exit;
  KF:= ChildOfType(T, 'kFinally');
  if KF.IsNull then Exit;
  FinSts:= KF.NextNamedSibling;
  if FinSts.IsNull or (FinSts.NodeType <> 'statements') then Exit;
  Fin:= ListStmts(FinSts);
  if (Length(Fin) <> 1) or (not IsFreeOf(NormStmt(Fx.Txt(Fin[0])), NormStmt(Fx.Txt(A.ChildByField('lhs'))))) then Exit;
  if (not SameText(Trim(Fx.Line(Row(T))), 'try')) or (Row(S) <> Row(T) + 1) then Exit;
  if (Trim(Fx.Before(S)) <> '') or (Fx.Tail(S) not in [tkNone, tkSemi, tkSemiComment]) then Exit;
  if not Fx.Clean(Row(T), ERow(S)) then Exit;
  Result:= [ReplaceRows(Fx, Row(T), ERow(S), Reindent(Fx, Row(S), ERow(S), Fx.Indent(Row(T))) + [Fx.Line(Row(T))])];
end;

{ the FieldByName('lit') call shape the rule counts (DRagLint.Lint.Linter) }
function IsFieldByNameCall(const AFx: TFx; const N: TTSNode): Boolean;
var
  Ent: TTSNode;
begin
  Result:= False;
  if N.NodeType <> 'exprCall' then Exit;
  Ent:= N.ChildByField('entity');
  Result:= (not Ent.IsNull) and (Ent.NodeType = 'exprDot') and SameText(AFx.Txt(Ent.ChildByField('rhs')), 'FieldByName');
end;

procedure CollectFieldByName(const AFx: TFx; const N: TTSNode; var AOut: TArray<TTSNode>);
var
  I: Integer;
begin
  if N.IsNull then Exit;
  if IsFieldByNameCall(AFx, N) then AOut:= AOut + [N];
  for I:= 0 to N.NamedChildCount - 1 do CollectFieldByName(AFx, N.NamedChild(I), AOut);
end;

{ `L<Name>Field` for a field name, free in the routine and among the names
  already taken }
function FieldVarName(const AField, ARoutine: string; ATaken: TStrings): string;
var
  Base: string ;
  K   : Integer;
begin
  Base:= TNameRegEx.Replace(AField, '[^A-Za-z0-9_]', '');
  Base:= if (Base = '') or CharInSet(Base[1], ['0'..'9']) then 'LField'
    else 'L' + UpperCase(Base[1]) + Copy(Base, 2, MaxInt) + 'Field';
  Result:= Base;
  K:= 1;
  while (ATaken.IndexOf(Result) >= 0) or WordIn(ARoutine, Result) do
  begin
    Inc(K);
    Result:= Base + IntToStr(K);
  end;
  ATaken.Add(Result);
end;

{ the outermost while / for / repeat loops of a routine body, in source order; a nested routine or
  lambda is its own scope and is not entered }
procedure CollectOuterLoops(const N: TTSNode; var AOut: TArray<TTSNode>);
var
  I: Integer;
begin
  for I:= 0 to N.NamedChildCount - 1 do
    if MatchStr(N.NamedChild(I).NodeType, ['while', 'for', 'repeat']) then AOut:= AOut + [N.NamedChild(I)]
    else if not MatchStr(N.NamedChild(I).NodeType, ['defProc', 'lambda']) then CollectOuterLoops(N.NamedChild(I), AOut);
end;

{ N31 F6: every finding of one pass is fixed from the same text, so two loops of one routine over the
  same field both named their cache `LIdField` (E2004). The names the loops ABOVE ALoop take, in source
  order, are put in ATaken first; ALoop then numbers on from them (`LIdField2`). Deterministic: each
  loop's names depend only on the loops above it. }
procedure ReserveEarlierLoopNames(const AFx: TFx; const ADefProc, ALoop: TTSNode; ATaken: TStrings);
var
  Loops, Calls: TArray<TTSNode>;
  L, C, Args  : TTSNode        ;
  Seen        : TStringList    ;
  Key         : string         ;
begin
  Loops:= nil;
  CollectOuterLoops(ADefProc, Loops);
  Seen:= TStringList.Create;
  try
    for L in Loops do
    begin
      if L.StartByte >= ALoop.StartByte then Break;
      Seen.Clear;
      Calls:= nil;
      CollectFieldByName(AFx, L, Calls);
      for C in Calls do
      begin
        Args:= C.ChildByField('args');
        if Args.IsNull or (Args.NamedChildCount <> 1) or (Args.NamedChild(0).NodeType <> 'literalString') then Continue;
        Key:= LowerCase(AFx.Txt(C.ChildByField('entity').ChildByField('lhs')) + '|' + AFx.Txt(Args.NamedChild(0)));
        if Seen.IndexOf(Key) >= 0 then Continue;
        Seen.Add(Key);
        Key:= AFx.Txt(Args.NamedChild(0));
        FieldVarName(Copy(Key, 2, Length(Key) - 2), AFx.Txt(ADefProc), ATaken);
      end;
    end;
  finally
    Seen.Free;
  end;
end;

{ field-by-name-in-loop: hoist every `Q.FieldByName('x')` of the loop the rule
  reports (the OUTERMOST while / for / repeat) into `var LXField := ...;`
  above it. All or nothing: the rule reports the loop once, so a partial
  hoist would leave the finding. Declines when a dataset is reopened, closed,
  freed or reassigned in the loop (its TField objects may be recreated), or
  probed with FindField in the loop (a column that may be absent). }
function FixFieldByNameInLoop(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;  // dl:ok too-many-exit-points@ef62 -- REVIEWED 2026-10-27: a guard-clause ladder; every Exit declines a shape the fix must not rewrite
var
  Fx         : TFx            ;
  N, Loop, P : TTSNode        ;
  DefProc    : TTSNode        ;
  Calls      : TArray<TTSNode>;
  C, Args    : TTSNode        ;
  Keys, Taken: TStringList    ;
  Decls, Rows: TArray<string> ;
  I, R       : Integer        ;
  QT, Lit    : string         ;
  Key, Nm    : string         ;
  Body, Rx   : string         ;
  NameOf     : TArray<string> ;
  KeyName    : TArray<string> ;
begin
  Result:= nil;
  if not OpenFx(AFinding.FilePath, ALines, Fx) then Exit;
  N:= Fx.NodeAt(AFinding.StartLine, AFinding.StartCol);
  Loop:= Default(TTSNode);
  P:= N;
  while (not P.IsNull) and (P.NodeType <> 'defProc') and (P.NodeType <> 'lambda') do
  begin
    if MatchStr(P.NodeType, ['while', 'for', 'repeat']) then Loop:= P;
    P:= P.Parent;
  end;
  DefProc:= P;
  if Loop.IsNull or DefProc.IsNull or (not IsList(ListMember(Loop).Parent)) then Exit;
  if (Trim(Fx.Before(Loop)) <> '') or (not Fx.Clean(Row(Loop), ERow(Loop))) then Exit;
  Calls:= nil;
  CollectFieldByName(Fx, Loop, Calls);
  if Length(Calls) = 0 then Exit;
  Body:= Fx.Txt(Loop);
  Keys := TStringList.Create;
  Taken:= TStringList.Create;
  try
    Taken.CaseSensitive:= False;
    ReserveEarlierLoopNames(Fx, DefProc, Loop, Taken);
    Decls := nil;
    NameOf:= nil;
    KeyName:= nil;
    for C in Calls do
    begin
      QT:= Fx.Txt(C.ChildByField('entity').ChildByField('lhs'));
      Args:= C.ChildByField('args');
      if (Row(C) <> ERow(C)) or (not IsSimplePath(QT)) then Exit;
      if Args.IsNull or (Args.NamedChildCount <> 1) or (Args.NamedChild(0).NodeType <> 'literalString') then Exit;
      Rx:= '(?<![\w.])' + TNameRegEx.Escape(QT);
      { HOSTFIX-167: FindField on the same dataset in the loop = an optional column (schema- or
        flag-dependent SELECT); a hoisted FieldByName would raise where the guarded read did not. }
      if TNameRegEx.IsMatch(Body, Rx + '\s*:=', [roIgnoreCase])
         or TNameRegEx.IsMatch(Body, Rx + '\s*\.\s*(Open|Close|Active|Free|DisposeOf|Destroy|Refresh|Requery|SQL|Fields|FieldDefs|FindField)\b', [roIgnoreCase])
         or TNameRegEx.IsMatch(Body, 'FreeAndNil\s*\(\s*' + TNameRegEx.Escape(QT) + '\s*\)', [roIgnoreCase]) then Exit;
      Lit:= Fx.Txt(Args.NamedChild(0));
      Key:= LowerCase(QT + '|' + Lit);
      I:= Keys.IndexOf(Key);
      if I < 0 then
      begin
        Nm:= FieldVarName(Copy(Lit, 2, Length(Lit) - 2), Fx.Txt(DefProc), Taken);
        Keys.Add(Key);
        KeyName:= KeyName + [Nm];
        Decls:= Decls + [Fx.Indent(Row(Loop)) + 'var ' + Nm + ' := ' + Fx.Txt(C) + ';'];
      end
      else Nm:= KeyName[I];
      NameOf:= NameOf + [Nm];
    end;
    Rows:= nil;
    for R:= Row(Loop) to ERow(Loop) do Rows:= Rows + [Fx.Line(R)];
    for I:= High(Calls) downto 0 do
    begin
      C:= Calls[I];
      R:= Row(C) - Row(Loop);
      Rows[R]:= Copy(Rows[R], 1, Col(C)) + NameOf[I] + Copy(Rows[R], ECol(C) + 1, MaxInt);
    end;
  finally
    Keys.Free;
    Taken.Free;
  end;
  Result:= [ReplaceRows(Fx, Row(Loop), ERow(Loop), Decls + Rows)];
end;

{ is AName a `const` parameter of ADefProc? }
function IsConstParam(const AFx: TFx; const ADefProc: TTSNode; const AName: string): Boolean;
var
  Args, A: TTSNode;
  I      : Integer;
begin
  Result:= False;
  Args:= ADefProc.ChildByField('header').ChildByField('args');
  if Args.IsNull then Exit;
  for I:= 0 to Args.NamedChildCount - 1 do
  begin
    A:= Args.NamedChild(I);
    if (A.NodeType = 'declArg') and (not ChildOfType(A, 'kConst').IsNull)
       and SameText(AFx.Txt(A.ChildByField('name')), AName) then Exit(True);
  end;
end;

{ index-loop-to-for-in, the header: `for I := 0 to High(A) | Length(A) - 1 |
  L.Count - 1 do` (not downto). AArrForm is False for the Count form. }
function IndexLoopHeader(const AFx: TFx; const N: TTSNode; out AVar: TTSNode; out AInline: Boolean;
  out AColl: string; out AArrForm: Boolean): Boolean;
var
  St, EndN, L: TTSNode;
begin
  AColl   := '';
  AArrForm:= True;
  St      := N.ChildByField('start');
  EndN    := N.ChildByField('end');
  AVar    := St.ChildByField('lhs');
  AInline := AVar.NodeType = 'varAssignDef';
  if AInline then AVar:= ChildOfType(AVar, 'identifier');
  Result:= ChildOfType(N, 'kDownto').IsNull and (not EndN.IsNull) and (AFx.Txt(St.ChildByField('rhs')) = '0')
    and (not AVar.IsNull) and (AVar.NodeType = 'identifier');
  if not Result then Exit;
  if (EndN.NodeType = 'exprCall') and SameText(AFx.Txt(EndN.ChildByField('entity')), 'High') then
    AColl:= AFx.Txt(EndN.ChildByField('args')).Trim(['(', ')', ' '])
  else if (EndN.NodeType = 'exprBinary') and (EndN.ChildByField('operator').NodeType = 'kSub')
          and (AFx.Txt(EndN.ChildByField('rhs')) = '1') then
  begin
    L:= EndN.ChildByField('lhs');
    if (L.NodeType = 'exprCall') and SameText(AFx.Txt(L.ChildByField('entity')), 'Length') then
      AColl:= AFx.Txt(L.ChildByField('args')).Trim(['(', ')', ' '])
    else if (L.NodeType = 'exprDot') and SameText(AFx.Txt(L.ChildByField('rhs')), 'Count') then
    begin
      AColl   := AFx.Txt(L.ChildByField('lhs'));
      AArrForm:= False;
    end;
  end;
  Result:= IsSimplePath(AColl);
end;

{ index-loop-to-for-in, one mention O of the loop variable: the `C[I]` /
  `C.Items[I]` read it sits in, or False when it is anything else or a read
  that may be a write (an assignment target, an element field, @, or -- when
  not AAllowArg -- a call argument that may be a var parameter) }
function ElementRead(const AFx: TFx; const O: TTSNode; const AColl: string; AAllowArg: Boolean; out ASub: TTSNode): Boolean;
var
  PA, Ent, P: TTSNode;
begin
  PA  := O.Parent;
  ASub:= PA.Parent;
  Result:= (PA.NodeType = 'exprArgs') and (PA.NamedChildCount = 1) and (ASub.NodeType = 'exprSubscript')
    and SameNode(ASub.ChildByField('args'), PA) and (Row(ASub) = ERow(ASub));
  if not Result then Exit;
  Ent:= ASub.ChildByField('entity');
  Result:= SameText(AFx.Txt(Ent), AColl)
    or ((Ent.NodeType = 'exprDot') and SameText(AFx.Txt(Ent.ChildByField('lhs')), AColl)
        and SameText(AFx.Txt(Ent.ChildByField('rhs')), 'Items'));
  if not Result then Exit;
  P:= ASub.Parent;
  Result:= not ((((P.NodeType = 'assignment') or (P.NodeType = 'exprDot')) and SameNode(P.ChildByField('lhs'), ASub))  // dl:ok boolean-expression-complexity@27f9 -- REVIEWED 2026-10-27: the four may-be-a-write shapes of ONE element read, kept as one test
                or (P.NodeType = 'exprUnary')
                or (((P.NodeType = 'exprArgs') and (P.Parent.NodeType = 'exprCall') or (P.NodeType = 'exprArgNamed')) and not AAllowArg));
end;

{ index-loop-to-for-in: every element read of the body, or False when the
  loop variable or the collection is used any other way }
function ElementReads(const AFx: TFx; const ABody, AVar: TTSNode; const AColl: string; AAllowArg: Boolean;
  out ASubs: TArray<TTSNode>): Boolean;
var
  Occ    : TArray<TTSNode>;
  O, Sub : TTSNode        ;
begin
  ASubs:= nil;
  Occ  := nil;
  CollectIdents(AFx, ABody, AFx.Txt(AVar), Occ);
  for O in Occ do
  begin
    if not ElementRead(AFx, O, AColl, AAllowArg, Sub) then Exit(False);
    ASubs:= ASubs + [Sub];
  end;
  Result:= (Length(ASubs) > 0)
    and (TNameRegEx.Matches(AFx.Txt(ABody), '(?<![\w.])' + TNameRegEx.Escape(AColl) + '(?![\w])', [roIgnoreCase]).Count = Length(ASubs));
end;

{ index-loop-to-for-in: the edits that drop a routine-local loop variable the
  rewritten loop ALoop was the only user of }
{ index-loop-to-for-in (v210 N30, F5): the statement-level inline
  `var AName: T;` of ADefProc's own body (a nested routine or anonymous method
  is not searched) that declares AName alone, or a null node }
function InlineVarDecl(const AFx: TFx; const N: TTSNode; const AName: string): TTSNode;
var
  I       : Integer;
  C, Ty   : TTSNode;
  Ids     : Integer;
  Hit     : Boolean;
begin
  Result:= Default(TTSNode);
  if N.IsNull then Exit;
  if N.NodeType = 'varDef' then
  begin
    Ty:= N.ChildByField('type');
    if Ty.IsNull then Exit;
    Ids:= 0;
    Hit:= False;
    for I:= 0 to N.NamedChildCount - 1 do
    begin
      C:= N.NamedChild(I);
      if (C.NodeType <> 'identifier') or (C.StartByte >= Ty.StartByte) then Continue;
      Inc(Ids);
      if SameText(AFx.Txt(C), AName) then Hit:= True;
    end;
    if Hit and (Ids = 1) then Result:= N;
    Exit;
  end;
  for I:= 0 to N.NamedChildCount - 1 do
  begin
    C:= N.NamedChild(I);
    if (C.NodeType = 'defProc') or (C.NodeType = 'lambda') then Continue;
    Result:= InlineVarDecl(AFx, C, AName);
    if not Result.IsNull then Exit;
  end;
end;

{ index-loop-to-for-in (v210 N30, F5): the edit that deletes the inline
  declaration ADecl of AVarName when the rewritten loop ALoop was its only
  user and the declaration is alone on its row, else none }
function InlineVarDeclEdits(const AFx: TFx; const ADefProc, ADecl, ALoop: TTSNode; const AVarName: string): TArray<TTextEdit>;
var
  O   : TTSNode        ;
  Occ : TArray<TTSNode>;
  Rest: string         ;
  E   : TTextEdit      ;
begin
  Result:= nil;
  if Row(ADecl) <> ERow(ADecl) then Exit;
  Occ:= nil;
  CollectIdents(AFx, ADefProc, AVarName, Occ);
  for O in Occ do
    if ((O.StartByte < ADecl.StartByte) or (O.EndByte > ADecl.EndByte))
       and ((O.StartByte < ALoop.StartByte) or (O.EndByte > ALoop.EndByte)) then Exit;
  { the row holds the declaration and its ';' only }
  Rest:= Trim(AFx.Line(Row(ADecl)));
  if not SameText(Rest, Trim(AFx.Txt(ADecl))) and not SameText(Rest, Trim(AFx.Txt(ADecl)) + ';') then Exit;
  E:= Default(TTextEdit);
  E.FilePath:= AFx.Path;
  E.Kind    := tekDeleteLines;
  E.Line    := Row(ADecl) + 1;
  E.EndLine := Row(ADecl) + 1;
  Result:= [E];
end;

function LoopVarDeclEdits(const AFx: TFx; const ADefProc, ALoop: TTSNode; const AVarName: string): TArray<TTextEdit>;
var
  Decl, O: TTSNode        ;
  Occ    : TArray<TTSNode>;
  Fixed  : Integer        ;
begin
  Result:= nil;
  Decl:= LocalDecl(AFx, ADefProc, AVarName);
  if Decl.IsNull then
  begin
    Decl:= InlineVarDecl(AFx, ADefProc, AVarName);
    if not Decl.IsNull then Result:= InlineVarDeclEdits(AFx, ADefProc, Decl, ALoop, AVarName);
    Exit;
  end;
  Occ:= nil;
  CollectIdents(AFx, ADefProc, AVarName, Occ);
  for O in Occ do
    if (not SameNode(O, Decl)) and ((O.StartByte < ALoop.StartByte) or (O.EndByte > ALoop.EndByte)) then Exit;
  Fixed:= 0;
  Result:= TAstChecker.BuildUnusedLocalFixEdits(AFx.Path, [UnusedLocalAt(AFx, Decl)], Fixed);
end;

const
  { TCollection descendants of the RTL / VCL / DB / FireDAC: their for-in enumerator (TCollectionEnumerator) yields
    TCollectionItem, not the default Items[] property's type, so `P:= LItem` or `Use(LItem)` no longer compiles }
  COLLECTION_TYPES: array[0..14] of string = ('tcollection', 'townedcollection', 'tfdparams', 'tparams', 'tparameters',
    'tfdmacros', 'tfielddefs', 'tindexdefs', 'tstatuspanels', 'tlistcolumns', 'theadersections', 'tfdindexes',
    'tfdaggregates', 'tcoolbands', 'tdbgridcolumns');
  { the members that hold one of those collections (TFDQuery.Params, TDataSet.FieldDefs, TListView.Columns, ...) }
  COLLECTION_MEMBERS: array[0..10] of string = ('params', 'parameters', 'macros', 'fielddefs', 'indexdefs', 'panels',
    'columns', 'sections', 'bands', 'aggregates', 'indexes');

{ index-loop-to-for-in (v210 N30, F3): is the Count-form collection AColl a
  TCollection descendant -- by its declared type when the name is a local /
  parameter / field this file declares, else by the member name a dotted path
  ends in? A type named *Collection counts too. }
function IsCollectionTyped(const AFx: TFx; const AFor: TTSNode; const AColl: string): Boolean;
var
  Ty, Last: string ;
  Dot     : Integer;
begin
  Ty:= LowerCase(Trim(DeclTypeOf(AFx.Path, Row(AFor) + 1, AColl)));
  if (Ty <> '') and (MatchStr(Ty, COLLECTION_TYPES) or Ty.EndsWith('collection')) then Exit(True);
  Dot:= AColl.LastDelimiter('.');
  if Dot < 0 then Exit(False);
  Last:= LowerCase(Copy(AColl, Dot + 2, MaxInt));
  Result:= MatchStr(Last, COLLECTION_MEMBERS);
end;

{ index-loop-to-for-in (v210 N30B, D2): is the loop variable name LItem unusable for the loop ALoop of ADefProc? Any
  mention of LItem is a clash EXCEPT one inside an earlier `for var LItem in` loop that does not enclose ALoop: sibling
  loops each scope their own inline variable, so a routine whose first loop was already rewritten (the fix pass that
  follows a deferred edit) still gets its second loop rewritten }
function ItemNameTaken(const AFx: TFx; const ADefProc, ALoop: TTSNode): Boolean;
var
  Occ: TArray<TTSNode>;
  O  : TTSNode        ;
  F  : TTSNode        ;
  Re : TNameRegEx         ;
begin
  Result:= False;
  Occ:= nil;
  Re:= TNameRegEx.Create('^for\s+var\s+LItem\b', [roIgnoreCase]);
  CollectIdents(AFx, ADefProc, 'LItem', Occ);
  for O in Occ do
  begin
    F:= Ancestor(O, 'foreach');
    if F.IsNull or (not Re.IsMatch(AFx.Txt(F)))
       or ((F.StartByte <= ALoop.StartByte) and (ALoop.EndByte <= F.EndByte)) then Exit(True);
  end;
end;

{ index-loop-to-for-in: `for I := 0 to High(A) | Length(A) - 1 | L.Count - 1 do`
  whose body reads I ONLY as `A[I]` / `L.Items[I]` -> `for var LItem in A do`
  with every such read replaced by LItem. A read that may be a write declines
  (see ElementRead; a call argument is allowed for a class collection and a
  const array parameter only), as do a string (1-based) or unknown-typed
  array, nested loops and a routine that already uses LItem other than as the variable of an earlier sibling
  for-in loop (v210 N30B, D2). A
  routine-local I used nowhere else is removed through the unused-local fixer. }
function FixIndexLoopToForIn(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;  // dl:ok too-many-exit-points@42fa -- REVIEWED 2026-10-27: a guard-clause ladder; every Exit declines a shape the fix must not rewrite; REVIEWED 2026-12-23 DLSELFFIX24: re-read after the routine/line changed, the reasoning above still holds
var
  Fx              : TFx            ;
  N, Body, V      : TTSNode        ;
  DefProc, KF, KD : TTSNode        ;
  Subs            : TArray<TTSNode>;
  Coll            : string         ;
  ArrForm, IsInl  : Boolean        ;
  AllowArg        : Boolean        ;
  Rows            : TArray<string> ;
  I, R            : Integer        ;
begin
  Result:= nil;
  if not OpenFx(AFinding.FilePath, ALines, Fx) then Exit;
  N:= AncestorAt(Fx.NodeAt(AFinding.StartLine, AFinding.StartCol), 'for', AFinding.StartLine, AFinding.StartCol);
  if N.IsNull or (not IndexLoopHeader(Fx, N, V, IsInl, Coll, ArrForm)) then
    Exit(RefuseFix(AFinding, 'the loop does not run from 0 to High, Length - 1 or Count - 1 of a plain name'));
  Body   := N.ChildByField('body');
  DefProc:= Ancestor(N, 'defProc');
  if Body.IsNull or DefProc.IsNull then Exit(RefuseFix(AFinding, 'the loop has no body or stands outside of a routine'));
  if ItemNameTaken(Fx, DefProc, N) then Exit(RefuseFix(AFinding, 'the routine already uses the name LItem'));
  if HasDescendant(Body, 'for') or HasDescendant(Body, 'foreach') then Exit(RefuseFix(AFinding, 'another for loop stands inside'));
  AllowArg:= not ArrForm;
  if (not ArrForm) and IsCollectionTyped(Fx, N, Coll) then
    Exit(RefuseFix(AFinding, Format('for-in over the collection %s gives a TCollectionItem', [Coll])));
  if ArrForm then
  begin
    if not LowerCase(DeclTypeOf(Fx.Path, Row(N) + 1, Coll)).Contains('array') then
      Exit(RefuseFix(AFinding, Format('this file does not declare %s as an array', [Coll])));
    AllowArg:= IsConstParam(Fx, DefProc, Coll);
  end;
  if not ElementReads(Fx, Body, V, Coll, AllowArg, Subs) then
    Exit(RefuseFix(AFinding, Format('the loop uses %s for more than reading an element, or may write or hand out an element of %s', [Fx.Txt(V), Coll])));
  KF:= ChildOfType(N, 'kFor');
  KD:= ChildOfType(N, 'kDo');
  if KF.IsNull or KD.IsNull or (Row(KF) <> Row(KD)) or (not Fx.Clean(Row(N), ERow(N))) then
    Exit(RefuseFix(AFinding, 'the loop head spans lines, or a directive or a non-ASCII character stands in the loop'));
  Rows:= nil;
  for R:= Row(N) to ERow(N) do Rows:= Rows + [Fx.Line(R)];
  for I:= High(Subs) downto 0 do
  begin
    R:= Row(Subs[I]) - Row(N);
    Rows[R]:= Copy(Rows[R], 1, Col(Subs[I])) + 'LItem' + Copy(Rows[R], ECol(Subs[I]) + 1, MaxInt);
  end;
  Rows[0]:= Copy(Rows[0], 1, Col(KF)) + 'for var LItem in ' + Coll + ' do' + Copy(Rows[0], ECol(KD) + 1, MaxInt);
  Result:= [ReplaceRows(Fx, Row(N), ERow(N), Rows)];
  if not IsInl then Result:= Result + LoopVarDeclEdits(Fx, DefProc, N, Fx.Txt(V));
end;

{ ==== wave v151 lane FIX-OLD: fixes for rules that shipped without one ==== }

const
  { built-in value types: reading one runs no code (no getter, no class
    operator) and none is managed, so a store to one can go unnoticed }
  UNMANAGED_TYPES: array[0..22] of string = ('integer', 'cardinal', 'int64', 'uint64', 'byte', 'word',
    'shortint', 'smallint', 'longint', 'longword', 'nativeint', 'nativeuint', 'boolean', 'bytebool',
    'wordbool', 'longbool', 'char', 'ansichar', 'widechar', 'double', 'single', 'extended', 'currency');
  { the string types a pure condition may also read (compared by the RTL, no user code) }
  STRING_TYPES: array[0..2] of string = ('string', 'unicodestring', 'ansistring');

{ the declared type text (lower case) of AName when ADefProc declares it as one
  of its OWN parameters or local variables, else '' }
function OwnDeclType(const AFx: TFx; const ADefProc: TTSNode; const AName: string): string;
var
  Hdr, Args, D, Sec, Ty, C: TTSNode;
  I, J                    : Integer;
  Decls                   : TArray<TTSNode>;
begin
  Result:= '';
  Decls:= nil;
  Hdr:= ADefProc.ChildByField('header');
  Args:= if Hdr.IsNull then Default(TTSNode) else Hdr.ChildByField('args');
  if not Args.IsNull then
    for I:= 0 to Args.NamedChildCount - 1 do
      if Args.NamedChild(I).NodeType = 'declArg' then Decls:= Decls + [Args.NamedChild(I)];
  for I:= 0 to ADefProc.NamedChildCount - 1 do
  begin
    Sec:= ADefProc.NamedChild(I);
    if Sec.NodeType <> 'declVars' then Continue;
    for J:= 0 to Sec.NamedChildCount - 1 do
      if Sec.NamedChild(J).NodeType = 'declVar' then Decls:= Decls + [Sec.NamedChild(J)];
  end;
  for D in Decls do
  begin
    Ty:= D.ChildByField('type');
    if Ty.IsNull then Continue;
    for I:= 0 to D.NamedChildCount - 1 do
    begin
      C:= D.NamedChild(I);
      if C.StartByte >= Ty.StartByte then Break;
      if (C.NodeType = 'identifier') and SameText(AFx.Txt(C), AName) then Exit(LowerCase(Trim(AFx.Txt(Ty))));
    end;
  end;
end;

{ repeated-else-if-condition: is N a condition that runs no code and reads only
  literals and ADefProc's own parameters / locals of a built-in value or string
  type? Such a condition gives the same answer every time it is evaluated
  while nothing in between writes those names. }
function PureCond(const AFx: TFx; const ADefProc, N: TTSNode): Boolean;
var
  I: Integer;
  T: string ;
begin
  if N.IsNull then Exit(False);
  T:= N.NodeType;
  if T = 'identifier' then
  begin
    T:= OwnDeclType(AFx, ADefProc, AFx.Txt(N));
    Exit(MatchStr(T, UNMANAGED_TYPES) or MatchStr(T, STRING_TYPES));
  end;
  if MatchStr(T, ['literalNumber', 'literalString', 'literalChar']) or IsKeywordType(T) then Exit(True);
  if not MatchStr(T, ['exprBinary', 'exprUnary', 'exprParens']) then Exit(False);
  for I:= 0 to N.NamedChildCount - 1 do
    if not PureCond(AFx, ADefProc, N.NamedChild(I)) then Exit(False);
  Result:= True;
end;

{ S without any whitespace, lower case: the comparable form of a condition }
function Squash(const S: string): string;
begin
  Result:= LowerCase(TNameRegEx.Replace(S, '[\x00-\x20]', ''));
end;

{ the source text between (AStartRow, AStartCol) and (AEndRow, AEndCol), 0-based byte columns on 7-bit rows }
function SpanText(const AFx: TFx; AStartRow, AStartCol, AEndRow, AEndCol: Integer): string;
var
  R: Integer;
begin
  if AStartRow = AEndRow then Exit(Copy(AFx.Line(AStartRow), AStartCol + 1, AEndCol - AStartCol));
  Result:= Copy(AFx.Line(AStartRow), AStartCol + 1, MaxInt);
  for R:= AStartRow + 1 to AEndRow - 1 do Result:= Result + sLineBreak + AFx.Line(R);
  Result:= Result + sLineBreak + Copy(AFx.Line(AEndRow), 1, AEndCol);
end;

{ the one-row replacement of rows AStartRow..AEndRow that cuts the span out }
function CutSpan(const AFx: TFx; AStartRow, AStartCol, AEndRow, AEndCol: Integer): TTextEdit;
var
  Head, Tail: string;
begin
  Head:= Copy(AFx.Line(AStartRow), 1, AStartCol);
  Tail:= Copy(AFx.Line(AEndRow), AEndCol + 1, MaxInt);
  Result:= ReplaceRows(AFx, AStartRow, AEndRow, [if Trim(Tail) = '' then TrimRight(Head) else Head + Tail]);
end;

{ repeated-else-if-condition: drop the unreachable branch.
  PROOF: the finding's condition repeats an earlier condition of the same
  if / else-if chain. When every condition from the top of the chain down to
  the repeat is PureCond (no call, no getter, no class operator; only the
  routine's own value-typed locals and parameters, none under a with), no code
  runs between the two evaluations, so the repeat is False whenever it is
  reached and its branch never runs. Deleting `if C then S else ` (the rest of
  the chain stays the else) or ` else if C then S` (the chain's end) therefore
  changes nothing. Declines on a comment, a directive or non-ASCII text in the
  cut, or any other shape. }
function FixRepeatedElseIf(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;  // dl:ok too-many-exit-points@62c9 -- REVIEWED 2026-11-14: a fixer declines (Exit) on every source shape it was not written for; guard clauses by design
var
  Fx                                : TFx    ;
  C, IfN, G, Top, Cur, DefProc, Els : TTSNode;
  SR, SC, ER, EC                    : Integer;
  Seen                              : Boolean;
  Cut                               : string ;
begin
  Result:= nil;
  if not OpenFx(AFinding.FilePath, ALines, Fx) then Exit;
  C:= Fx.NodeAt(AFinding.StartLine, AFinding.StartCol);
  while (not C.IsNull) and (not C.Parent.IsNull)
        and not (MatchStr(C.Parent.NodeType, ['if', 'ifElse']) and SameNode(C.Parent.ChildByField('condition'), C)) do
    C:= C.Parent;
  if C.IsNull or C.Parent.IsNull or not StartsAt(C, AFinding.StartLine, AFinding.StartCol) then Exit;
  IfN:= C.Parent;
  G:= IfN.Parent;
  if (G.NodeType <> 'ifElse') or not SameNode(G.ChildByField('else'), IfN) or IsElseOfCase(G, Fx.Src) then Exit;
  if HoldsElseOfCase(Fx, IfN) then
  begin
    NoteFixRefused(AFinding, 'the else behind the branch is the one of the case');
    Exit;
  end;
  DefProc:= Ancestor(IfN, 'defProc');
  if DefProc.IsNull or not Ancestor(IfN, 'with').IsNull then Exit;
  Top:= IfN;
  while (Top.Parent.NodeType = 'ifElse') and SameNode(Top.Parent.ChildByField('else'), Top) and not IsElseOfCase(Top.Parent, Fx.Src) do Top:= Top.Parent;
  Seen:= False;
  Cur:= Top;
  while not SameNode(Cur, IfN) do
  begin
    if not PureCond(Fx, DefProc, Cur.ChildByField('condition')) then Exit;
    Seen:= Seen or (Squash(Fx.Txt(Cur.ChildByField('condition'))) = Squash(Fx.Txt(C)));
    Cur:= Cur.ChildByField('else');
    if Cur.IsNull then Exit;
  end;
  if (not Seen) or not PureCond(Fx, DefProc, C) then Exit;
  if IfN.NodeType = 'ifElse' then
  begin
    Els:= IfN.ChildByField('else');
    if Els.IsNull then Exit;
    SR:= Row(IfN);
    SC:= Col(IfN);
    ER:= Row(Els);
    EC:= Col(Els);
  end
  else
  begin
    Els:= G.ChildByField('then');
    if Els.IsNull then Exit;
    SR:= ERow(Els);
    SC:= ECol(Els);
    ER:= ERow(IfN);
    EC:= ECol(IfN);
  end;
  if not Fx.Clean(SR, ER) then Exit;
  Cut:= SpanText(Fx, SR, SC, ER, EC);
  { the chain's end: the grammar ends the if node AFTER its ';', which separates it from the next statement }
  if Cut.EndsWith(';') and (IfN.NodeType = 'if') then
  begin
    Dec(EC);
    Cut:= SpanText(Fx, SR, SC, ER, EC);
  end;
  if Cut.Contains('{') or Cut.Contains('(*') or Cut.Contains('//') then Exit;
  Result:= [CutSpan(Fx, SR, SC, ER, EC)];
end;

{ is-always-true: `X is T` where X's declared class already descends from T.
  PROOF: for a class reference `is` answers (X <> nil) and X.InheritsFrom(T);
  the second operand is True for every valid X of the declared type, so the
  test equals Assigned(X), which evaluates X exactly once as `is` does.
  Assigned(...) is a primary expression, so no operator around it rebinds.
  Assigned takes no function (E2036): there the comparison is written, in brackets. }
function FixIsAlwaysTrue(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  Fx  : TFx    ;
  B, L: TTSNode;
begin
  Result:= nil;
  if not OpenFx(AFinding.FilePath, ALines, Fx) then Exit;
  B:= AncestorAt(Fx.NodeAt(AFinding.StartLine, AFinding.StartCol), 'exprBinary', AFinding.StartLine, AFinding.StartCol);
  if B.IsNull or (B.ChildByField('operator').NodeType <> 'kIs') or (Row(B) <> ERow(B)) then Exit;
  L:= B.ChildByField('lhs');
  if L.IsNull or not Fx.Clean(Row(B), Row(B)) then Exit;
  var Text: string:= Fx.Txt(L);
  Result:= [ReplaceSpan(Fx, B, if EndsInCall(Fx.Path, Row(L) + 1, Col(L) + 1, Text) then '(' + Text + ' <> nil)' else 'Assigned(' + Text + ')')];
end;

{ The uses of the name reported at N that are spelled the same way. The rule reports a name once per routine or file; the fix takes
  them all, or it would need a run for each. A local: the body of its routine, without a `with`, an anonymous method, a nested
  routine and members. Else: what the index binds to the same declaration. }
function SameSpelledUses(const AFx: TFx; const N: TTSNode): TArray<TTSNode>;
const
  NO_USES_IN: array[0..6] of string = ('defProc', 'lambda', 'with', 'asm', 'typeref', 'type', 'declVar');
var
  Def : TTSNode        ;
  Hits: TArray<TTSNode>;

  procedure Visit(const X: TTSNode);
  begin
    if X.IsNull or MatchStr(X.NodeType, NO_USES_IN) then Exit;
    if X.NodeType = 'exprDot' then
    begin
      Visit(X.ChildByField('lhs'));
      if (not X.ChildByField('rhs').IsNull) and (X.ChildByField('rhs').NodeType <> 'identifier') then Visit(X.ChildByField('rhs'));
      Exit;
    end;
    if (X.NodeType = 'identifier') and (AFx.Txt(X) = AFx.Txt(N)) then Hits:= Hits + [X];
    for var I: Integer:= 0 to X.NamedChildCount - 1 do Visit(X.NamedChild(I));
  end;

begin
  Result:= [N];
  Hits:= nil;
  Def:= Ancestor(N, 'defProc');
  if (not Def.IsNull) and (OwnDeclType(AFx, Def, AFx.Txt(N)) <> '') then
  begin
    Visit(Def.ChildByField('body'));
    for var H: TTSNode in Hits do
      if SameNode(H, N) then Exit(Hits);
    Exit;
  end;
  if AutofixStore = nil then Exit;
  var Own: TArray<TSymbol>:= AutofixStore.FindSymbolsByFile(AFx.Path);
  if Length(Own) = 0 then Exit;
  var Target: Int64:= AutofixStore.FindReferenceAt(Own[0].FileId, Row(N) + 1, Col(N) + 1).SymbolId;
  if Target <= 0 then Exit;
  for var R: TReference in AutofixStore.GetReferencesFromFile(Own[0].FileId) do
  begin
    if (R.SymbolId <> Target) or (R.NameText <> AFx.Txt(N)) or ((R.StartLine = Row(N) + 1) and (R.StartCol = Col(N) + 1)) then Continue;
    var X: TTSNode:= AFx.NodeAt(R.StartLine, R.StartCol);
    if (X.NodeType = 'identifier') and StartsAt(X, R.StartLine, R.StartCol) and (AFx.Txt(X) = R.NameText) then Result:= Result + [X];
  end;
end;

{ identifier-case-mismatch: respell the reported token, and the uses of the same name spelled the same way, as declared.
  PROOF: Delphi identifiers are case-insensitive; only this use site changes,
  never a declaration, so binding, RTTI and streamed names are untouched. }
function FixIdentifierCase(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  Fx       : TFx   ;
  N        : TTSNode;
  M        : TMatch ;
  Used, Dcl: string ;
begin
  Result:= nil;
  M:= TNameRegEx.Match(AFinding.Message, '^(\w+) is declared as (\w+) -- ');
  if not M.Success then Exit;
  Used:= M.Groups[1].Value;
  Dcl := M.Groups[2].Value;
  if (Used = Dcl) or not SameText(Used, Dcl) then Exit;
  if not OpenFx(AFinding.FilePath, ALines, Fx) then Exit;
  N:= Fx.NodeAt(AFinding.StartLine, AFinding.StartCol);
  if (N.NodeType <> 'identifier') or not StartsAt(N, AFinding.StartLine, AFinding.StartCol) then Exit;
  if (Fx.Txt(N) <> Used) or not Fx.Clean(Row(N), Row(N)) then Exit;
  for var U: TTSNode in SameSpelledUses(Fx, N) do
    if Fx.Clean(Row(U), Row(U)) then Result:= Result + [ReplaceSpan(Fx, U, Dcl)];
end;

{ unused-global: delete an implementation-section const, or var of a built-in
  value type, that nothing names.
  PROOF: an implementation-section name is visible in this unit only; the
  fixer re-proves the rule's index answer from the text -- the name occurs
  exactly once in the whole file (comments and strings included) and the unit
  includes no file -- so no code reads it. A var of a built-in value type has
  no finalization, a const runs no code: deleting the declaration (or its
  name from a `A, B: T` list, or the section it leaves empty) changes nothing.
  Declines on interface-section names (other units may name them), types,
  managed or unknown var types, and shared lines. }
function FixUnusedGlobal(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;  // dl:ok too-many-exit-points@77b2 -- REVIEWED 2026-11-14: a fixer declines (Exit) on every source shape it was not written for; guard clauses by design
var
  Fx              : TFx            ;
  N, D, Sec, Ty, T: TTSNode        ;
  Names           : TArray<TTSNode>;
  I, K            : Integer        ;
  Nm              : string         ;
begin
  Result:= nil;
  if AFinding.Message.Contains('kept whole') then Exit; { 2.18: one finding for a table; a person decides what is left over }
  if not OpenFx(AFinding.FilePath, ALines, Fx) then Exit;
  N:= Fx.NodeAt(AFinding.StartLine, AFinding.StartCol);
  if (N.NodeType <> 'identifier') or not StartsAt(N, AFinding.StartLine, AFinding.StartCol) then Exit;
  D:= N.Parent;
  Sec:= D.Parent;
  if not (((D.NodeType = 'declConst') and (Sec.NodeType = 'declConsts'))
          or ((D.NodeType = 'declVar') and (Sec.NodeType = 'declVars'))) then Exit;
  if Sec.Parent.NodeType <> 'implementation' then Exit;
  Nm:= Fx.Txt(N);
  if TNameRegEx.IsMatch(ALines.Text, '[{(]\*?\$I(NCLUDE)?\s', [roIgnoreCase]) then Exit;
  if TNameRegEx.Matches(ALines.Text, '(?<![\w&])' + TNameRegEx.Escape(Nm) + '(?!\w)', [roIgnoreCase]).Count <> 1 then Exit;
  Ty:= D.ChildByField('type');
  if (D.NodeType = 'declVar') and (Ty.IsNull or not MatchStr(LowerCase(Trim(Fx.Txt(Ty))), UNMANAGED_TYPES)) then Exit;
  Names:= nil;
  for I:= 0 to D.NamedChildCount - 1 do
    if (D.NamedChild(I).NodeType = 'identifier') and (Ty.IsNull or (D.NamedChild(I).StartByte < Ty.StartByte)) then
      Names:= Names + [D.NamedChild(I)];
  K:= IndexIn(Names, N);
  if K < 0 then Exit;
  if Length(Names) > 1 then
  begin
    { `A, B: T`: cut the name with the comma that joins it to its neighbour }
    T:= if K = 0 then Names[1] else Names[K - 1];
    if (Row(T) <> Row(N)) or not Fx.Clean(Row(N), Row(N)) then Exit;
    Result:= [if K = 0 then CutSpan(Fx, Row(N), Col(N), Row(T), Col(T)) else CutSpan(Fx, Row(T), ECol(T), Row(N), ECol(N))];
    Exit;
  end;
  { the only declaration of its section takes the section keyword with it }
  T:= if Sec.NamedChildCount = 2 then Sec else D;
  if (Trim(Fx.Before(T)) <> '') or (Fx.Tail(T) <> tkNone) or not Fx.Clean(Row(T), ERow(T)) then Exit;
  Result:= [ReplaceRows(Fx, Row(T), ERow(T), [])];
end;


initialization
  RegisterFixer('code-after-exit', FixCodeAfterExit);
  RegisterFixer('redundant-continue-exit', FixRedundantContinueExit);
  RegisterFixer('else-after-exit', FixElseAfterExit);
  { identical-then-else: registered by lane G9 (DRagLint.Diagnostics.ParityExtChecks),
    which hands its declined single-statement shape to FixIdenticalAssignmentBranches }
  RegisterFixer('case-with-too-few-branches', FixCaseFewBranches);
  RegisterFixer('overwrite-before-read', FixOverwriteBeforeRead);
  RegisterFileFixer('write-only-local', FixWriteOnlyLocals);
  RegisterFixer('criticalsection-not-released', FixCriticalSection);
  RegisterFixer('dataset-open-without-close', FixDatasetOpen);
  RegisterFixer('unprotected-object-free', FixUnprotectedFree);
  RegisterFixer('create-inside-try', FixCreateInsideTry);
  RegisterFixer('index-loop-to-for-in', FixIndexLoopToForIn, False, INLINE_VAR_SINCE);  { emits for var X in }
  { wave v151 lane FIX-OLD }
  RegisterFixer('dead-store-before-out-arg', FixOverwriteBeforeRead);  { same proof: a call-free store no read reaches }
  RegisterFixer('repeated-else-if-condition', FixRepeatedElseIf);
  RegisterFixer('is-always-true', FixIsAlwaysTrue);
  RegisterFixer('identifier-case-mismatch', FixIdentifierCase);
  RegisterFixer('unused-global', FixUnusedGlobal);
  { risky: behaviour-CHANGING fixes, applied and tagged risky:true }
  RegisterFixer('bare-except', FixBareExcept, True);
  RegisterFixer('duplicate-exception-handler', FixDuplicateHandler, True);
  RegisterFixer('exception-constructed-but-not-raised', FixExceptionNotRaised, True);
  RegisterFixer('field-by-name-in-loop', FixFieldByNameInLoop, True, INLINE_VAR_SINCE);  { emits an inline var }
  RegisterFixer('swap-without-temp', FixSwapWithoutTemp, True, INLINE_VAR_SINCE);  { emits an inline var }

end.
