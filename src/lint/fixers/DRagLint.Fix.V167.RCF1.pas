unit DRagLint.Fix.V167.RCF1;

{ Wave v167 lane RC-F1 -- the three CODED fixers of PLAN-RULES-167 P1.1 (F1.3, F1.4, F1.5). The JSON fixes of
  contains-before-remove, empty-argument-list and use-last-element are "fix" entries in their rules\<id>.json.

  Each fixer returns TEXT EDITS only; ApplyEditsGated (DRagLint.CLI) hands them to the compile gate (ApplyGated, GATE-A
  CONTRACT section 5), so no fixer writes a file the gate did not prove. The refusal cases are decided HERE, before
  the gate, from the lines of the file alone (a fixer cannot see the index); a declined finding returns no edit.

    explicit-tobject-inheritance  F1.3: `class(TObject)` / `class(System.TObject)` on the finding line -> `class`.
                           DECLINED: the match is not exactly once on the finding line or does not start at the
                           finding column; `;` follows it (`class(TObject);` would become the FORWARD declaration
                           `class;`); the file declares a type named TObject of its own (`class` would then mean
                           System.TObject, a different parent). Not risky.
    free-then-nil-to-freeandnil   F1.4: `X.Free;` + `X := nil;` on the same line or on the next line ->
                           `FreeAndNil(X);`. RISKY: FreeAndNil sets X to nil BEFORE the destructor runs (a destructor
                           that reads the owner's field X sees nil now). DECLINED: other code or a comment shares
                           either line; the two are not on the same or adjacent lines; no uses clause of the file names
                           SysUtils / System.SysUtils (no uses entry is ever added); the receiver is not PROVEN a variable
                           (a local / parameter / inline / unit variable in scope, or a field the method's own class declares
                           in this file) or sits in a with body. A PROPERTY must decline: FreeAndNil(Prop) compiles (the
                           const [ref] argument is a temporary) and frees the object without running the setter, so the field
                           keeps a dangling reference -- the compile gate cannot see that.
    pascal-style-result    F1.5: the function-name token on the left of `:=` -> `Result`. DECLINED: the token at the
                           finding column is not the name followed by `:=`; the unit switches extended syntax off
                           anywhere (the X- / EXTENDEDSYNTAX OFF switch); no header of a function with that name is found
                           above the line; a declaration of Result (or an inline `var Result`) sits between that
                           header and the line. Not risky.
  Idempotent: the fixed text raises no finding of the same rule.

  Self-registering from the initialization section; nothing uses this unit. }

interface

implementation

uses
  DRagLint.Core.Encoding,
  System.SysUtils
  , System.Classes
  , System.RegularExpressions, DRagLint.Core.DelphiName
  , System.Math
  , DRagLint.Core.Model
  , DRagLint.Refactor.TextEdit
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Lint.Autofix
  , DRagLint.Lint.QueryRules
  , DRagLint.V167.RCF1  // dl:unit DRagLint.V167.RCF1 accepted -- the fixer shares the rule id and the X- switch test with its rule unit
  ;

const
  RULE_EXPLICIT_TOBJECT = 'explicit-tobject-inheritance';
  RULE_FREE_THEN_NIL    = 'free-then-nil-to-freeandnil';
  RX_TOBJECT_PARENT = '\bclass\s*\(\s*(?:System\s*\.\s*)?TObject\s*\)';
  RX_OWN_TOBJECT    = '\bTObject\s*=';
  RX_FREE_STMT      = '^(\w+)\s*\.\s*Free\s*;$';
  RX_SYSUTILS_USES  = '\buses\b[^;]*\b(?:System\s*\.\s*)?SysUtils\b';
  RX_ASSIGN_AHEAD   = '^\s*:=';
  RX_RESULT_DECL    = '(?:^|[\s;(,])Result\s*(?:,|:(?!=))|\bvar\s+Result\b';
  HEADER_SCAN_LIMIT = 5000;  { lines walked up to the function header }

function HasComment(const S: string): Boolean;
begin
  Result:= S.Contains('//') or S.Contains('{') or S.Contains('(*');
end;

function LeadingBlanks(const S: string): string;
var
  N: Integer;
begin
  N:= 0;
  while (N < Length(S)) and CharInSet(S[N + 1], [' ', #9]) do Inc(N);
  Result:= Copy(S, 1, N);
end;

function IsWordChar(C: Char): Boolean;
begin
  Result:= IsNameChar(C);
end;

function NewEdit(const AFinding: TLintFinding; AKind: TTextEditKind; ALine: Integer): TTextEdit;
begin
  Result:= Default(TTextEdit);
  Result.FilePath:= AFinding.FilePath;
  Result.Kind    := AKind;
  Result.Line    := ALine;
end;

{ ---- F1.3 explicit-tobject-inheritance ---- }

function FixExplicitTObject(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  LLine, LAfter, LText: string;
  LMatches: TMatchCollection;
  M: TMatch;
  LEnd: Integer;
  E: TTextEdit;
begin
  Result:= nil;
  if not InRange(AFinding.StartLine, 1, ALines.Count) then Exit;
  if TNameRegEx.IsMatch(ALines.Text, RX_OWN_TOBJECT, [roIgnoreCase]) then Exit;  { a TObject of the unit's own }
  LLine:= ALines[AFinding.StartLine - 1];
  LMatches:= TNameRegEx.Matches(LLine, RX_TOBJECT_PARENT, [roIgnoreCase]);
  if LMatches.Count <> 1 then Exit;
  M:= LMatches[0];
  if M.Index <> AFinding.StartCol then Exit;
  LEnd:= M.Index + M.Length;
  LAfter:= Copy(LLine, LEnd, MaxInt);
  if TrimLeft(LAfter).StartsWith(';') then Exit;  { class(TObject); -> class; would be a forward declaration }
  LText:= 'class';
  if (LAfter <> '') and IsWordChar(LAfter[1]) then LText:= LText + ' ';
  E:= NewEdit(AFinding, tekReplaceInLine, AFinding.StartLine);
  E.Col       := M.Index;
  E.EndCol    := LEnd;
  E.ExpectText:= M.Value;
  E.Text      := LText;
  Result:= [E];
end;

{ ---- F1.4 free-then-nil-to-freeandnil ---- }

{ The innermost named node of ARoot that holds the point (ARow, AByteCol), both 0-based. }
function NodeAtPoint(const ARoot: TTSNode; ARow, AByteCol: Integer): TTSNode;
const
  ROW_SHIFT = 32;  { a point as one ordered Int64: row in the high half, column in the low half }
var
  Found: Boolean;
  P: Int64;
begin
  P:= (Int64(ARow) shl ROW_SHIFT) or Cardinal(AByteCol);
  Result:= ARoot;
  repeat
    Found:= False;
    for var I: Integer:= 0 to Result.NamedChildCount - 1 do
    begin
      var Ch: TTSNode:= Result.NamedChild(I);
      if (((Int64(Ch.StartPoint.Row) shl ROW_SHIFT) or Ch.StartPoint.Column) <= P)
        and (((Int64(Ch.EndPoint.Row) shl ROW_SHIFT) or Ch.EndPoint.Column) > P) then
      begin
        Result:= Ch;
        Found:= True;
        Break;
      end;
    end;
  until not Found;
end;
function NodeTextOf(const ASrc: TBytes; const ANode: TTSNode): string;
begin
  Result:= TEncoding.UTF8.GetString(ASrc, Integer(ANode.StartByte), Integer(ANode.EndByte - ANode.StartByte));
end;

{ True when ADecl (a declType) is the class named AClass and declares a field named AField in its own body. }
function ClassDeclaresField(const ASrc: TBytes; const ADecl: TTSNode; const AClass, AField: string): Boolean;
var
  LName, LType, LClass: TTSNode;
begin
  Result:= False;
  LName:= ADecl.ChildByField('name');
  if LName.IsNull or not SameText(NodeTextOf(ASrc, LName), AClass) then Exit;
  LType:= ADecl.ChildByField('type');
  if LType.IsNull or (LType.NamedChildCount = 0) then Exit;
  LClass:= LType.NamedChild(0);
  if LClass.NodeType <> 'declClass' then Exit;
  for var I: Integer:= 0 to LClass.NamedChildCount - 1 do
  begin
    var LSec: TTSNode:= LClass.NamedChild(I);
    { members sit in a declSection (visibility keyword) or directly in the class }
    var LMembers: TArray<TTSNode>:= [LSec];
    if LSec.NodeType = 'declSection' then
    begin
      LMembers:= nil;
      for var J: Integer:= 0 to LSec.NamedChildCount - 1 do LMembers:= LMembers + [LSec.NamedChild(J)];
    end;
    for var M: TTSNode in LMembers do
      if M.NodeType = 'declField' then
        for var K: Integer:= 0 to M.NamedChildCount - 1 do
          if (M.NamedChild(K).NodeType = 'identifier') and SameText(NodeTextOf(ASrc, M.NamedChild(K)), AField) then Exit(True);
  end;
end;

{ True when some declType below ANode declares class AClass with field AField. }
function FileClassDeclaresField(const ASrc: TBytes; const ANode: TTSNode; const AClass, AField: string): Boolean;
begin
  if ANode.IsNull then Exit(False);
  if (ANode.NodeType = 'declType') and ClassDeclaresField(ASrc, ANode, AClass, AField) then Exit(True);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if FileClassDeclaresField(ASrc, ANode.NamedChild(I), AClass, AField) then Exit(True);
  Result:= False;
end;

{ Static proof that the receiver of the Free statement at the finding is a VARIABLE FreeAndNil can take: a local,
  parameter, inline or unit variable visible at that point (DeclaredTypeAt), or a field the method's own class
  declares in this file. False for anything else -- a property (FreeAndNil(Prop) COMPILES and frees the object
  but never runs the setter, so the field keeps a dangling reference), an inherited member, a name inside a
  `with` body (it may bind to a member of the with subject). }
function ReceiverIsVariable(const AFinding: TLintFinding; const AName: string): Boolean;  // dl:ok too-many-exit-points@ad8c -- REVIEWED 2026-12-05 v167 RC-F1: each Exit is one unproven case of the static proof; a single predicate would hide which one declined
var
  PF: TParsedFile;
  N, LDef, LHeader, LMethod: TTSNode;
  LType: string;
begin
  Result:= False;
  PF:= TAstParseCache.Get(AFinding.FilePath);
  if (PF.Tree = nil) or (PF.Src = nil) then Exit;
  N:= NodeAtPoint(PF.Tree.RootNode, AFinding.StartLine - 1,
    TAstParseCache.ByteCol(AFinding.FilePath, AFinding.StartLine, AFinding.StartCol) - 1);
  if (N.NodeType <> 'identifier') or not SameText(NodeTextOf(PF.Src, N), AName) then Exit;
  LDef:= N.Parent;
  while (not LDef.IsNull) and (LDef.NodeType <> 'defProc') do
  begin
    if LDef.NodeType = 'with' then Exit;
    LDef:= LDef.Parent;
  end;
  if DeclaredTypeAt(PF.Tree.RootNode, PF.Src, N.StartByte, AName, LType) then Exit(True);
  { a field of the method's own class, declared in this file }
  if LDef.IsNull then Exit;
  LHeader:= LDef.ChildByField('header');
  if LHeader.IsNull then Exit;
  LMethod:= LHeader.ChildByField('name');
  if LMethod.IsNull or (LMethod.NodeType <> 'genericDot') then Exit;
  LMethod:= LMethod.ChildByField('lhs');
  if (not LMethod.IsNull) and (LMethod.NodeType = 'genericDot') then LMethod:= LMethod.ChildByField('rhs');
  if LMethod.IsNull or (LMethod.NodeType <> 'identifier') then Exit;
  Result:= FileClassDeclaresField(PF.Src, PF.Tree.RootNode, NodeTextOf(PF.Src, LMethod), AName);
end;

function FixFreeThenNil(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;  // dl:ok too-many-exit-points@a8f6 -- REVIEWED 2026-12-05 v167 RC-F1: every Exit is one named decline condition of the spec (F1.4); merging them into one predicate hides which case declined
var
  LAt: Integer;
  LLine, LStmt, LName, LRest, LNext, LNilRx: string;
  M: TMatch;
  E: TTextEdit;
begin
  Result:= nil;
  LAt:= AFinding.StartLine;
  if (AFinding.EndLine <> LAt) or not InRange(LAt, 1, ALines.Count) then Exit;
  LLine:= ALines[LAt - 1];
  if HasComment(LLine) then Exit;
  if Trim(Copy(LLine, 1, AFinding.StartCol - 1)) <> '' then Exit;  { other code before the Free }
  LStmt:= Copy(LLine, AFinding.StartCol, AFinding.EndCol - AFinding.StartCol);
  M:= TNameRegEx.Match(LStmt, RX_FREE_STMT, [roIgnoreCase]);
  if not M.Success then Exit;
  LName:= M.Groups[1].Value;
  if not TNameRegEx.IsMatch(ALines.Text, RX_SYSUTILS_USES, [roIgnoreCase]) then Exit;  { FreeAndNil not reachable }
  if not ReceiverIsVariable(AFinding, LName) then Exit;  { a property / inherited member / with-bound name }
  LNilRx:= '^\s*' + TNameRegEx.Escape(LName) + '\s*:=\s*nil\s*(;?)\s*$';
  LRest:= Copy(LLine, AFinding.EndCol, MaxInt);
  if Trim(LRest) <> '' then
  begin
    { same line: `X.Free; X := nil;` and nothing after it }
    M:= TNameRegEx.Match(LRest, LNilRx, [roIgnoreCase]);
    if not M.Success then Exit;
    E:= NewEdit(AFinding, tekReplaceInLine, LAt);
    E.Col       := AFinding.StartCol;
    E.EndCol    := Length(TrimRight(LLine)) + 1;
    E.ExpectText:= Copy(LLine, E.Col, E.EndCol - E.Col);
    E.Text      := 'FreeAndNil(' + LName + ')' + M.Groups[1].Value;
    Result:= [E];
    Exit;
  end;
  { next line: `X := nil;` alone on it }
  if LAt >= ALines.Count then Exit;
  LNext:= ALines[LAt];
  if HasComment(LNext) then Exit;
  M:= TNameRegEx.Match(LNext, LNilRx, [roIgnoreCase]);
  if not M.Success then Exit;
  E:= NewEdit(AFinding, tekReplaceLines, LAt);
  E.EndLine   := LAt + 1;
  E.ExpectText:= LLine;
  E.Text      := LeadingBlanks(LLine) + 'FreeAndNil(' + LName + ')' + M.Groups[1].Value;
  Result:= [E];
end;

{ ---- F1.5 pascal-style-result ---- }

function FixPascalStyleResult(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;  // dl:ok too-many-exit-points@9970 -- REVIEWED 2026-12-05 v167 RC-F1: every Exit is one named decline condition of the spec (F1.5); merging them into one predicate hides which case declined
var
  LAt, LHeader, I: Integer;
  LLine, LName, LHeaderRx: string;
  E: TTextEdit;
begin
  Result:= nil;
  LAt:= AFinding.StartLine;
  if (AFinding.EndLine <> LAt) or not InRange(LAt, 1, ALines.Count) then Exit;
  LLine:= ALines[LAt - 1];
  LName:= Copy(LLine, AFinding.StartCol, AFinding.EndCol - AFinding.StartCol);
  if (LName = '') or not TNameRegEx.IsMatch(LName, '^\w+$') then Exit;
  if (AFinding.StartCol > 1) and IsWordChar(LLine[AFinding.StartCol - 1]) then Exit;
  if not TNameRegEx.IsMatch(Copy(LLine, AFinding.EndCol, MaxInt), RX_ASSIGN_AHEAD) then Exit;
  if ExtendedSyntaxSwitchedOff(ALines.Text) then Exit;  { Result does not exist under $X- }
  { the nearest header of a function with this name above the line }
  LHeaderRx:= '^\s*(?:class\s+)?function\s+(?:[\w<>,\s]+\.)*' + TNameRegEx.Escape(LName) + '\b';
  LHeader:= 0;
  for I:= LAt - 1 downto Max(1, LAt - HEADER_SCAN_LIMIT) do
    if TNameRegEx.IsMatch(ALines[I - 1], LHeaderRx, [roIgnoreCase]) then
    begin
      LHeader:= I;
      Break;
    end;
  if LHeader = 0 then Exit;
  for I:= LHeader to LAt - 1 do
    if TNameRegEx.IsMatch(ALines[I - 1], RX_RESULT_DECL, [roIgnoreCase]) then Exit;  { a Result of the routine's own }
  E:= NewEdit(AFinding, tekReplaceInLine, LAt);
  E.Col       := AFinding.StartCol;
  E.EndCol    := AFinding.EndCol;
  E.ExpectText:= LName;
  E.Text      := 'Result';
  Result:= [E];
end;

initialization
  RegisterFixer(RULE_EXPLICIT_TOBJECT, FixExplicitTObject);
  RegisterFixer(RULE_FREE_THEN_NIL, FixFreeThenNil, True);
  RegisterFixer(RULE_PASCAL_STYLE_RESULT, FixPascalStyleResult);

end.
