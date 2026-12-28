unit DRagLint.Fix.V166.AFB;

{ Wave v166 lane AUTOFIX-B -- `lint --fix` for existing rules (PLAN-RULES-166 section 7, F5 F6 F8 F9 F10), the coded
  pos-arguments-swapped fixer (replaces AUTOFIX-A's json "fix") and the fixer of RC-E's stream-position-not-reset.

  Each fixer returns TEXT EDITS only; ApplyEditsGated (DRagLint.CLI) hands them to the compile gate (ApplyGated, GATE-A
  CONTRACT section 5), so no fixer writes a file the gate did not prove. Refusal cases are decided HERE, before the
  gate, from the lines (and, for the two loop fixers, the parse tree) of the file; a declined finding returns no edit.

    unneeded-forward-declaration  F5: `TFoo = class;` alone on its line -> the line goes (and one blank line left under a
                                  bare `type` / blank line). DECLINED: anything else on the line.
    missing-inherited-call        F6: `inherited;` as the first statement after the override's `begin`. Registered RISKY
                                  (the ancestor's work now runs). DECLINED: a function, an asm body, a `begin` that does
                                  not stand alone, a nested routine before the `begin`.
    missing-begin-update          F8: the loop that adds to R.Items / R.Lines is wrapped in R.BeginUpdate; try .. finally
                                  R.EndUpdate; end. SUGGESTION ONLY (manual-only: runs when --fix-rule names it).
                                  DECLINED: receiver not .Items/.Lines, loop not alone on its lines, several receivers.
    trivial-accessor              F9: `read GetX` -> `read FX` / `write SetX` -> `write FX`; the accessor's declaration and
                                  implementation go. SUGGESTION ONLY, risky. DECLINED unless the accessor name occurs
                                  exactly 3 times, is not virtual/override/dynamic, and the interface section never
                                  mentions it.
    loop-off-by-one               F10: `High(X) + 1` -> `High(X)`, `Length(X) + 1` / `X.Count + 1` -> `... - 1`,
                                  `Low(X) to Length(X)` -> `to High(X)`, `Length(X)` / `X.Count downto 0` ->
                                  `... - 1 downto 0`. SUGGESTION ONLY, risky. DECLINED when the loop body never indexes
                                  with the loop variable, and (REVFIX-166) a Length(X) shape unless the file declares X
                                  as a 0-based dynamic array only (a string is 1-based: S[0] would stay read).
    pos-arguments-swapped         the two arguments swap places -- ONLY a call of exactly 2 arguments (PosEx(S, ';', 2)
                                  has a third argument that would be lost). Risky (changes the result).
    stream-position-not-reset     `S.Position := 0;` before the read statement (indent of the read line). SUGGESTION ONLY,
                                  risky. DECLINED when the read is not at the start of its own line or is the
                                  single-statement body of an if / else / do.
  Idempotent: the fixed text raises no finding. Self-registering from the initialization section; nothing uses this
  unit. }

interface

implementation

uses
  System.SysUtils
  , System.Classes
  , System.Math
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.DelphiName
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.Refactor.TextEdit
  , DRagLint.Lint.Autofix
  , DRagLint.Diagnostics.ParseCache
  ;

const
  RULE_FORWARD     = 'unneeded-forward-declaration';
  RULE_INHERITED   = 'missing-inherited-call';
  RULE_BEGIN_UPD   = 'missing-begin-update';
  RULE_ACCESSOR    = 'trivial-accessor';
  RULE_LOOP_OFF    = 'loop-off-by-one';
  RULE_POS_SWAPPED = 'pos-arguments-swapped';
  RULE_STREAM_POS  = 'stream-position-not-reset';
  STEP             = '  ';
  CRLF             = #13#10;
  SCAN_LIMIT       = 80;   { lines scanned from a header to its `begin` }
  ACC_LINES        = 4;    { an accessor's implementation: header, begin, one statement, end; }
  ACC_NAME_COUNT   = 3;    { its name occurs in the class declaration, the property and the implementation header }
  { a type forward alone on its line }
  RX_FORWARD   = '^\s*\w+(?:<[^>]*>)?\s*=\s*(?:class|interface|dispinterface)\s*;\s*$';
  RX_TYPE_LINE = '^\s*type\s*$';
  RX_NESTED    = '^\s*(?:procedure|function|constructor|destructor)\b';
  RX_FUNCTION  = '^\s*(?:class\s+)?function\b';
  RX_ADD_CALL  = '([\w.]+\.(?:Items|Lines))\.(?:Add|AddObject|Append|Insert)\b';
  RX_FOR_VAR   = '^\s*for\s+(?:var\s+)?(\w+)\s*(?::\s*[\w.]+\s*)?:=';
  RX_BOUND_PLUS = '^(?:(High)\s*\(\s*([\w.]+)\s*\)|(Length)\s*\(\s*([\w.]+)\s*\)|([A-Za-z_][\w.]*\.Count))\s*\+\s*1$';
  RX_BOUND_LEN  = '^Length\s*\(\s*([\w.]+)\s*\)$';
  RX_DOWNTO     = '(:=\s*)(Length\s*\(\s*[\w.]+\s*\)|[A-Za-z_][\w.]*\.Count)(\s+downto\s+0\b)';
  { a declaration of a name: `Name: Type`, `A, Name: Type` (a parameter, field, variable or property); group 1 = the type }
  RX_DECL_TAIL  = '\b(?:\s*,\s*\w+)*\s*:(?!=)\s*([^;)=]+)';
  { a 0-based dynamic array (an open array parameter included); a static array may start anywhere, a string at 1 }
  RX_DYN_ARRAY  = '^(?:array\s+of\b|TArray\s*<|TBytes\b|T\w*DynArray\b)';
  RX_ACC_HEAD   = '^\s*(function|procedure)\s+(\w+)\.(\w+)\b(.*)$';
  RX_DECL_NOT   = '\b(?:virtual|override|dynamic|message|abstract)\b';
  RX_STREAM_MSG = '^(\w+) is read here';
  RX_STMT_START = '^[A-Za-z_][\w.]*\s*(?:\(|:=|\.)';
  RX_KEYWORD    = '^(?:if|while|for|else|begin|try|case|with|repeat|until|except|finally|end|on)\b';

function LeadingBlanks(const S: string): string;
var
  N: Integer;
begin
  N:= 0;
  while (N < Length(S)) and CharInSet(S[N + 1], [' ', #9]) do Inc(N);
  Result:= Copy(S, 1, N);
end;

function NewEdit(const AFinding: TLintFinding; AKind: TTextEditKind; ALine: Integer): TTextEdit;
begin
  Result:= Default(TTextEdit);
  Result.FilePath:= AFinding.FilePath;
  Result.Kind    := AKind;
  Result.Line    := ALine;
end;

function DeleteEdit(const AFinding: TLintFinding; AFirst, ALast: Integer): TTextEdit;
begin
  Result:= NewEdit(AFinding, tekDeleteLines, AFirst);
  Result.EndLine:= ALast;
end;

function ReplaceSpanEdit(const AFinding: TLintFinding; ALine, ACol, AEndCol: Integer; const AOld, ANew: string): TTextEdit;
begin
  Result:= NewEdit(AFinding, tekReplaceInLine, ALine);
  Result.Col       := ACol;
  Result.EndCol    := AEndCol;
  Result.Text      := ANew;
  Result.ExpectText:= AOld;
end;

function IsBlank(const S: string): Boolean;
begin
  Result:= Trim(S) = '';
end;

function CountWord(ALines: TStringList; const AWord: string): Integer;
var
  Rx: string;
begin
  Rx:= '\b' + TNameRegEx.Escape(AWord) + '\b';
  Result:= 0;
  for var I: Integer:= 0 to ALines.Count - 1 do
    Inc(Result, TNameRegEx.Matches(ALines[I], Rx, [roIgnoreCase]).Count);
end;

{ ---- parse-tree helpers for the two loop fixers (the same walk Fix.Stmt's TFx.NodeAt does; that one is private) ---- }

function DeepestAt(const APath: string; ALine, ACol: Integer): TTSNode;
var
  LRow, LCol: Integer;
  LFound    : Boolean;
  LChild    : TTSNode;

  function StartsBy(const P: TTSPoint): Boolean;
  begin
    Result:= (Integer(P.Row) < LRow) or ((Integer(P.Row) = LRow) and (TAstParseCache.CharCol(APath, P) - 1 <= LCol));
  end;

  function EndsAfter(const P: TTSPoint): Boolean;
  begin
    Result:= (Integer(P.Row) > LRow) or ((Integer(P.Row) = LRow) and (TAstParseCache.CharCol(APath, P) - 1 > LCol));
  end;

begin
  Result:= Default(TTSNode);
  var LParsed: TParsedFile:= TAstParseCache.Get(APath);
  if LParsed.Tree = nil then Exit;
  LRow  := ALine - 1;
  LCol  := ACol - 1;
  Result:= LParsed.Tree.RootNode;
  repeat
    LFound:= False;
    for var I: Integer:= 0 to Result.NamedChildCount - 1 do
    begin
      LChild:= Result.NamedChild(I);
      if StartsBy(LChild.StartPoint) and EndsAfter(LChild.EndPoint) then
      begin
        Result:= LChild;
        LFound:= True;
        Break;
      end;
    end;
  until not LFound;
end;

{ the nearest for / while / repeat statement around (ALine, ACol); a null node when there is none }
function LoopAround(const APath: string; ALine, ACol: Integer): TTSNode;
begin
  Result:= DeepestAt(APath, ALine, ACol);
  while (not Result.IsNull) and not MatchStr(Result.NodeType, ['for', 'while', 'repeat']) do Result:= Result.Parent;
end;

function IsListNode(const N: TTSNode): Boolean;
begin
  Result:= (not N.IsNull) and ((N.NodeType = 'block') or (N.NodeType = 'statements'));
end;

{ the parent of the statement-list member that holds ALoop (a loop may sit inside a `statement` wrapper node) }
function MemberParent(const ALoop: TTSNode): TTSNode;
begin
  Result:= ALoop.Parent;
  if (not Result.IsNull) and (Result.NodeType = 'statement') then Result:= Result.Parent;
end;

{ ---- F5 unneeded-forward-declaration ---- }

function FixUnneededForward(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  LAt, LLast: Integer;
begin
  Result:= nil;
  LAt:= AFinding.StartLine;
  if not InRange(LAt, 1, ALines.Count) then Exit;
  if not TNameRegEx.IsMatch(ALines[LAt - 1], RX_FORWARD, [roIgnoreCase]) then Exit;
  LLast:= LAt;
  { a bare `type` line (or a blank line) above leaves no gap behind: take one blank line below along }
  if (LAt < ALines.Count) and IsBlank(ALines[LAt])
     and ((LAt = 1) or IsBlank(ALines[LAt - 2]) or TNameRegEx.IsMatch(ALines[LAt - 2], RX_TYPE_LINE, [roIgnoreCase])) then
    LLast:= LAt + 1;
  Result:= [DeleteEdit(AFinding, LAt, LLast)];
end;

{ ---- F6 missing-inherited-call ---- }

function FixMissingInherited(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  LHead, LBegin: Integer;
  LText, LIndent, LNext: string;
  E: TTextEdit;
begin
  Result:= nil;
  LHead:= AFinding.StartLine - 1;
  if not InRange(LHead, 0, ALines.Count - 1) then Exit;
  if TNameRegEx.IsMatch(ALines[LHead], RX_FUNCTION, [roIgnoreCase]) then Exit;
  LBegin:= -1;
  for var J: Integer:= LHead + 1 to Min(ALines.Count - 1, LHead + SCAN_LIMIT) do
  begin
    LText:= LowerCase(Trim(ALines[J]));
    if LText = 'begin' then
    begin
      LBegin:= J;
      Break;
    end;
    if StartsText('begin', LText) or StartsText('asm', LText) or TNameRegEx.IsMatch(LText, RX_NESTED) then Exit;
  end;
  if LBegin < 0 then Exit;
  LIndent:= LeadingBlanks(ALines[LBegin]) + STEP;
  if LBegin + 1 < ALines.Count then
  begin
    LNext:= ALines[LBegin + 1];
    if (not IsBlank(LNext)) and (Length(LeadingBlanks(LNext)) > Length(LeadingBlanks(ALines[LBegin]))) then
      LIndent:= LeadingBlanks(LNext);
  end;
  E:= NewEdit(AFinding, tekInsertLines, LBegin + 1);
  E.Text:= LIndent + 'inherited;';
  Result:= [E];
end;

{ ---- F8 missing-begin-update ---- }

{ true when the first list-adding call in the loop lines is the finding's own and no other receiver adds in the loop }
function OnlyReceiverHere(ALines: TStringList; AFirstRow, ALastRow, AFindRow, AFindCol: Integer; const AReceiver: string): Boolean;
var
  LFirst: Boolean;
begin
  Result:= True;
  LFirst:= True;
  for var Row: Integer:= AFirstRow to ALastRow do
    for var M: TMatch in TNameRegEx.Matches(ALines[Row], RX_ADD_CALL, [roIgnoreCase]) do
    begin
      if not SameText(M.Groups[1].Value, AReceiver) then Exit(False);
      if LFirst and ((Row <> AFindRow) or (M.Index <> AFindCol)) then Exit(False);
      LFirst:= False;
    end;
end;

function FixMissingBeginUpdate(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;  // dl:ok too-many-exit-points@f50c -- REVIEWED 2026-12-03 AUTOFIX-B: every Exit is one named decline condition of the spec; merging them into one predicate hides which case declined
var
  LLoop: TTSNode;
  LFirst, LLast: Integer;
  LRecv, LIndent, LTail: string;
  LBody: TStringList;
  M: TMatch;
  E: TTextEdit;
begin
  Result:= nil;
  if not InRange(AFinding.StartLine, 1, ALines.Count) then Exit;
  M:= TNameRegEx.Match(Copy(ALines[AFinding.StartLine - 1], AFinding.StartCol, MaxInt), '^' + RX_ADD_CALL, [roIgnoreCase]);
  if not M.Success then Exit;
  LRecv:= M.Groups[1].Value;
  LLoop:= LoopAround(AFinding.FilePath, AFinding.StartLine, AFinding.StartCol);
  if LLoop.IsNull or not IsListNode(MemberParent(LLoop)) then Exit;
  LFirst:= Integer(LLoop.StartPoint.Row);
  LLast := Integer(LLoop.EndPoint.Row);
  if not InRange(LLast, LFirst, ALines.Count - 1) then Exit;
  { the loop owns its lines: nothing before it on the first, nothing but its `;` after it on the last }
  if TAstParseCache.CharCol(AFinding.FilePath, LLoop.StartPoint) - 1 <> Length(LeadingBlanks(ALines[LFirst])) then Exit;
  LTail:= Trim(Copy(ALines[LLast], TAstParseCache.CharCol(AFinding.FilePath, LLoop.EndPoint), MaxInt));
  if (LTail <> '') and (LTail <> ';') then Exit;
  if not OnlyReceiverHere(ALines, LFirst, LLast, AFinding.StartLine - 1, AFinding.StartCol, LRecv) then Exit;
  LIndent:= LeadingBlanks(ALines[LFirst]);
  LBody:= TStringList.Create;
  try
    LBody.Add(LIndent + LRecv + '.BeginUpdate;');
    LBody.Add(LIndent + 'try');
    for var I: Integer:= LFirst to LLast do
    begin
      if ALines[I].Contains('''''''') then Exit;  { a multi-line string literal would change under re-indenting }
      if IsBlank(ALines[I]) then LBody.Add('') else LBody.Add(STEP + ALines[I]);
    end;
    LBody.Add(LIndent + 'finally');
    LBody.Add(LIndent + STEP + LRecv + '.EndUpdate;');
    LBody.Add(LIndent + 'end;');
    E:= NewEdit(AFinding, tekReplaceLines, LFirst + 1);
    E.EndLine   := LLast + 1;
    E.ExpectText:= ALines[LFirst];
    E.Text      := LBody.Text.TrimRight([#13, #10]).Replace(sLineBreak, CRLF);
  finally
    LBody.Free;
  end;
  Result:= [E];
end;

{ ---- F9 trivial-accessor ---- }

type
  TAccessor = record
    Head, ImplLine, ClassLine: Integer;
    Method, Field: string;
    IsGetter: Boolean;
  end;

{ the accessor's header at AHead and its 3-line body `begin / one statement / end;`; Field is the field it forwards to }
function ParseAccessor(ALines: TStringList; AHead: Integer; out AAcc: TAccessor): Boolean;  // dl:ok too-many-exit-points@126b -- REVIEWED 2026-12-03 AUTOFIX-B: every Exit is one named decline condition of the spec; merging them into one predicate hides which case declined
var
  M, B: TMatch;
  LParam, LStmt: string;
begin
  Result:= False;
  AAcc:= Default(TAccessor);
  if not InRange(AHead, 0, ALines.Count - ACC_LINES) then Exit;
  M:= TNameRegEx.Match(ALines[AHead], RX_ACC_HEAD, [roIgnoreCase]);
  if not M.Success then Exit;
  AAcc.Head    := AHead;
  AAcc.Method  := M.Groups[3].Value;
  AAcc.IsGetter:= SameText(M.Groups[1].Value, 'function');
  if not Trim(M.Groups[4].Value).EndsWith(';') then Exit;
  if not SameText(Trim(ALines[AHead + 1]), 'begin') or not SameText(Trim(ALines[AHead + 3]), 'end;') then Exit;
  LStmt:= Trim(ALines[AHead + 2]);
  if AAcc.IsGetter then
  begin
    if M.Groups[4].Value.Contains('(') then Exit;
    B:= TNameRegEx.Match(LStmt, '^Result\s*:=\s*(\w+)\s*;$', [roIgnoreCase]);
    if not B.Success then Exit;
    AAcc.Field:= B.Groups[1].Value;
  end
  else
  begin
    B:= TNameRegEx.Match(M.Groups[4].Value, '^\s*\(\s*(?:const\s+)?(\w+)\s*:[^;)]+\)\s*;\s*$', [roIgnoreCase]);
    if not B.Success then Exit;
    LParam:= B.Groups[1].Value;
    B:= TNameRegEx.Match(LStmt, '^(\w+)\s*:=\s*(\w+)\s*;$', [roIgnoreCase]);
    if (not B.Success) or not SameText(B.Groups[2].Value, LParam) then Exit;
    AAcc.Field:= B.Groups[1].Value;
  end;
  Result:= True;
end;

{ the line of `ACls = class` after the implementation keyword, -1 when the class is not declared there }
function ClassLineAfter(ALines: TStringList; AFrom: Integer; const ACls: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= AFrom to ALines.Count - 1 do
    if TNameRegEx.IsMatch(ALines[I], '^\s*' + TNameRegEx.Escape(ACls) + '(?:<[^>]*>)?\s*=\s*class\b', [roIgnoreCase]) then Exit(I);
end;

function FixTrivialAccessor(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;  // dl:ok too-many-exit-points@28ba -- REVIEWED 2026-12-03 AUTOFIX-B: every Exit is one named decline condition of the spec; merging them into one predicate hides which case declined
var
  A: TAccessor;
  LImpl, LEnd, LDecl, LProp, LDeclCount, LPropCount, LLastDel: Integer;
  LPropMatch: TMatch;
  LCls: string;
  E: TTextEdit;
begin
  Result:= nil;
  if not ParseAccessor(ALines, AFinding.StartLine - 1, A) then Exit;
  LCls:= TNameRegEx.Match(ALines[A.Head], RX_ACC_HEAD, [roIgnoreCase]).Groups[2].Value;
  { the unit's interface section must never mention the accessor: it is the declaration, the property and this header }
  LImpl:= -1;
  for var I: Integer:= 0 to ALines.Count - 1 do
    if SameText(Trim(ALines[I]), 'implementation') then
    begin
      LImpl:= I;
      Break;
    end;
  if (LImpl < 0) or (A.Head < LImpl) or (CountWord(ALines, A.Method) <> ACC_NAME_COUNT) then Exit;
  A.ClassLine:= ClassLineAfter(ALines, LImpl, LCls);
  if (A.ClassLine < 0) or (A.ClassLine > A.Head) then Exit;
  LEnd:= -1;
  for var I: Integer:= A.ClassLine + 1 to A.Head - 1 do
    if TNameRegEx.IsMatch(ALines[I], '^\s*end\s*;', [roIgnoreCase]) then
    begin
      LEnd:= I;
      Break;
    end;
  if LEnd < 0 then Exit;
  LDecl:= -1;
  LProp:= -1;
  LDeclCount:= 0;
  LPropCount:= 0;
  for var I: Integer:= A.ClassLine + 1 to LEnd - 1 do
  begin
    if TNameRegEx.IsMatch(ALines[I], '\b' + TNameRegEx.Escape(A.Method) + '\b', [roIgnoreCase]) then
    begin
      if TNameRegEx.IsMatch(ALines[I], '^\s*(?:function|procedure)\s+' + TNameRegEx.Escape(A.Method) + '\b[^;]*;\s*$', [roIgnoreCase])
         and not TNameRegEx.IsMatch(ALines[I], RX_DECL_NOT, [roIgnoreCase]) then
      begin
        LDecl:= I;
        Inc(LDeclCount);
      end
      else
      begin
        LProp:= I;
        Inc(LPropCount);
      end;
    end;
  end;
  if (LDeclCount <> 1) or (LPropCount <> 1) then Exit;
  LPropMatch:= TNameRegEx.Match(ALines[LProp], '\b(' + IfThen(A.IsGetter, 'read', 'write') + ')\s+(' + TNameRegEx.Escape(A.Method) + ')\b', [roIgnoreCase]);
  if not LPropMatch.Success then Exit;
  { the field must be declared in this very class }
  var LField: Boolean:= False;
  for var I: Integer:= A.ClassLine + 1 to LEnd - 1 do
    if TNameRegEx.IsMatch(ALines[I], '^\s*' + TNameRegEx.Escape(A.Field) + '\s*[,:]', [roIgnoreCase]) then LField:= True;
  if not LField then Exit;
  LLastDel:= A.Head + ACC_LINES;
  if (LLastDel < ALines.Count) and IsBlank(ALines[LLastDel]) and (A.Head > 0) and IsBlank(ALines[A.Head - 1]) then Inc(LLastDel);
  E:= ReplaceSpanEdit(AFinding, LProp + 1, LPropMatch.Groups[2].Index,
    LPropMatch.Groups[2].Index + LPropMatch.Groups[2].Length, A.Method, A.Field);
  Result:= [E, DeleteEdit(AFinding, LDecl + 1, LDecl + 1), DeleteEdit(AFinding, A.Head + 1, LLastDel)];
end;

{ ---- F10 loop-off-by-one ---- }

{ REVFIX-166 (REV-166 should-fix 2): True only when the file declares the last name of AExpr and every declaration of it
  has a 0-based dynamic-array type. `Length(X) - 1` is the fix for such an array only: a string is 1-based (S[0] stays
  read, the last character is skipped), a static array may start anywhere, and a name the file never declares is
  unknown -- each of those is declined. }
function DeclaredDynArray(ALines: TStringList; const AExpr: string): Boolean;
var
  LName: string;
  LFound: Boolean;
begin
  LName:= AExpr.Substring(AExpr.LastIndexOf('.') + 1);
  LFound:= False;
  for var I: Integer:= 0 to ALines.Count - 1 do
    for var M: TMatch in TNameRegEx.Matches(ALines[I], '\b' + TNameRegEx.Escape(LName) + RX_DECL_TAIL, [roIgnoreCase]) do
    begin
      if not TNameRegEx.IsMatch(Trim(M.Groups[1].Value), RX_DYN_ARRAY, [roIgnoreCase]) then Exit(False);
      LFound:= True;
    end;
  Result:= LFound;
end;

function FixLoopOffByOne(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;  // dl:ok too-many-exit-points@7b35 -- REVIEWED 2026-12-03 AUTOFIX-B: every Exit is one named decline condition of the spec; merging them into one predicate hides which case declined
var
  LLoop: TTSNode;
  LHead, LSpan, LText, LVar: string;
  M, B: TMatch;
  LNew: string;
begin
  Result:= nil;
  if not InRange(AFinding.StartLine, 1, ALines.Count) then Exit;
  LLoop:= LoopAround(AFinding.FilePath, AFinding.StartLine, AFinding.StartCol);
  if LLoop.IsNull or (Integer(LLoop.StartPoint.Row) > AFinding.StartLine - 1) then Exit;
  LHead:= ALines[Integer(LLoop.StartPoint.Row)];
  B:= TNameRegEx.Match(LHead, RX_FOR_VAR, [roIgnoreCase]);
  if not B.Success then Exit;
  LVar:= B.Groups[1].Value;
  { the body must index with the loop variable: the other loops are plain counters, a different (unknown) fix }
  LText:= '';
  for var I: Integer:= Integer(LLoop.StartPoint.Row) to Integer(LLoop.EndPoint.Row) do LText:= LText + ALines[I] + CRLF;
  if not TNameRegEx.IsMatch(Copy(LText, Pos(' do', LowerCase(LText)), MaxInt), '\[\s*' + TNameRegEx.Escape(LVar) + '\s*\]', [roIgnoreCase]) then Exit;
  { shape 1/2: the finding is the bound expression, on one line }
  if (AFinding.StartLine = AFinding.EndLine) and (AFinding.EndCol > AFinding.StartCol) then
  begin
    LSpan:= Copy(ALines[AFinding.StartLine - 1], AFinding.StartCol, AFinding.EndCol - AFinding.StartCol);
    M:= TNameRegEx.Match(LSpan, RX_BOUND_PLUS, [roIgnoreCase]);
    if M.Success then
    begin
      { REVFIX-166: Length(X) + 1 -> Length(X) - 1 only for a 0-based dynamic array (LNew '' = declined) }
      if M.Groups[1].Success then LNew:= 'High(' + M.Groups[2].Value + ')'
      else if M.Groups[3].Success then LNew:= if DeclaredDynArray(ALines, M.Groups[4].Value) then 'Length(' + M.Groups[4].Value + ') - 1' else ''
      else LNew:= M.Groups[5].Value + ' - 1';
      if LNew <> '' then
        Result:= [ReplaceSpanEdit(AFinding, AFinding.StartLine, AFinding.StartCol, AFinding.EndCol, LSpan, LNew)];
      Exit;
    end;
    M:= TNameRegEx.Match(LSpan, RX_BOUND_LEN, [roIgnoreCase]);
    if M.Success and TNameRegEx.IsMatch(Copy(ALines[AFinding.StartLine - 1], 1, AFinding.StartCol - 1), ':=\s*Low\s*\([^)]*\)\s+to\s+$', [roIgnoreCase]) then
      begin
        Result:= [ReplaceSpanEdit(AFinding, AFinding.StartLine, AFinding.StartCol, AFinding.EndCol, LSpan, 'High(' + M.Groups[1].Value + ')')];
        Exit;
      end;
  end;
  { shape 3/4: counting down FROM the count, the finding is the whole for statement }
  M:= TNameRegEx.Match(ALines[AFinding.StartLine - 1], RX_DOWNTO, [roIgnoreCase]);
  if M.Success then
  begin
    { REVFIX-166: X.Count is 0-based; Length(X) only for a 0-based dynamic array (a string would still read S[0]) }
    B:= TNameRegEx.Match(M.Groups[2].Value, RX_BOUND_LEN, [roIgnoreCase]);
    if (not B.Success) or DeclaredDynArray(ALines, B.Groups[1].Value) then
      Result:= [ReplaceSpanEdit(AFinding, AFinding.StartLine, M.Groups[2].Index, M.Groups[2].Index + M.Groups[2].Length,
        M.Groups[2].Value, M.Groups[2].Value + ' - 1')];
  end;
end;

{ ---- pos-arguments-swapped ---- }

{ the top-level comma-separated arguments of AText (the text between a call's parentheses) }
function SplitArgs(const AText: string): TArray<string>;
var
  LDepth, LStart: Integer;
  LInStr: Boolean;
begin
  Result:= nil;
  LDepth:= 0;
  LStart:= 1;
  LInStr:= False;
  for var I: Integer:= 1 to Length(AText) do
    case AText[I] of
      '''': LInStr:= not LInStr;
      '(', '[': if not LInStr then Inc(LDepth);
      ')', ']': if not LInStr then Dec(LDepth);
      ',': if (not LInStr) and (LDepth = 0) then
           begin
             Result:= Result + [Trim(Copy(AText, LStart, I - LStart))];
             LStart:= I + 1;
           end;
    end;
  Result:= Result + [Trim(Copy(AText, LStart, MaxInt))];
end;

function FixPosArgumentsSwapped(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  LSpan: string;
  M: TMatch;
  LArgs: TArray<string>;
begin
  Result:= nil;
  if (AFinding.StartLine <> AFinding.EndLine) or not InRange(AFinding.StartLine, 1, ALines.Count) then Exit;
  LSpan:= Copy(ALines[AFinding.StartLine - 1], AFinding.StartCol, AFinding.EndCol - AFinding.StartCol);
  M:= TNameRegEx.Match(LSpan, '^(\w+)\s*\((.*)\)$');
  if not M.Success then Exit;
  LArgs:= SplitArgs(M.Groups[2].Value);
  { exactly two: PosEx(S, ';', 2) would lose its offset and still compile }
  if Length(LArgs) <> 2 then Exit;
  Result:= [ReplaceSpanEdit(AFinding, AFinding.StartLine, AFinding.StartCol, AFinding.EndCol, LSpan,
    M.Groups[1].Value + '(' + LArgs[1] + ', ' + LArgs[0] + ')')];
end;

{ ---- stream-position-not-reset ---- }

function FixStreamPosition(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  M: TMatch;
  LLine, LPrev: string;
  E: TTextEdit;
begin
  Result:= nil;
  if not InRange(AFinding.StartLine, 2, ALines.Count) then Exit;
  M:= TNameRegEx.Match(AFinding.Message, RX_STREAM_MSG);
  if not M.Success then Exit;
  LLine:= Trim(ALines[AFinding.StartLine - 1]);
  if (not TNameRegEx.IsMatch(LLine, RX_STMT_START)) or TNameRegEx.IsMatch(LLine, RX_KEYWORD, [roIgnoreCase]) then Exit;
  LPrev:= LowerCase(Trim(ALines[AFinding.StartLine - 2]));
  { the read is the single-statement body of the line above: a new line would unguard it }
  if LPrev.EndsWith('then') or LPrev.EndsWith('else') or LPrev.EndsWith(' do') or LPrev.EndsWith(':') then Exit;
  E:= NewEdit(AFinding, tekInsertLines, AFinding.StartLine - 1);
  E.Text:= LeadingBlanks(ALines[AFinding.StartLine - 1]) + M.Groups[1].Value + '.Position := 0;';
  Result:= [E];
end;

initialization
  RegisterFixer(RULE_FORWARD, FixUnneededForward);
  RegisterFixer(RULE_INHERITED, FixMissingInherited, True);
  RegisterFixer(RULE_BEGIN_UPD, FixMissingBeginUpdate);
  MarkFixManualOnly(RULE_BEGIN_UPD);
  RegisterFixer(RULE_ACCESSOR, FixTrivialAccessor, True);
  MarkFixManualOnly(RULE_ACCESSOR);
  RegisterFixer(RULE_LOOP_OFF, FixLoopOffByOne, True);
  MarkFixManualOnly(RULE_LOOP_OFF);
  RegisterFixer(RULE_POS_SWAPPED, FixPosArgumentsSwapped, True);
  RegisterFixer(RULE_STREAM_POS, FixStreamPosition, True);
  MarkFixManualOnly(RULE_STREAM_POS);

end.
