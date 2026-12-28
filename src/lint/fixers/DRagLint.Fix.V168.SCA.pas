unit DRagLint.Fix.V168.SCA;

{ Wave v168 lane SCAGAPS -- the coded fixer of param-name-mismatch (DRagLint.V168.SCA).

  param-name-mismatch: renames the implementation parameter to the declared name, in the header and at every use in
    the routine body (an identifier token of that name that is not a member access X.Name). Returns TEXT EDITS only;
    ApplyEditsGated hands them to the compile gate. DECLINED, from the parse tree of the file: the finding does not
    sit on a parameter of an implementation header; the message does not carry the two names; the declared name
    already occurs as an identifier anywhere in the routine (a field, property, local or global it would shadow); the
    routine holds a with statement (the old name may bind to a member of the with subject), an asm block, or a nested
    routine that names the old name (it may declare its own). Not risky: the old name binds only to the parameter
    inside the routine, and the new name binds to nothing there before the rename.
  Idempotent: the renamed header raises no finding of the same rule.

  Self-registering from the initialization section; nothing uses this unit. }

interface

implementation

uses
  System.SysUtils
  , System.Classes
  , System.RegularExpressions, DRagLint.Core.DelphiName
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.Refactor.TextEdit
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Lint.Autofix
  , DRagLint.V151.CMP.Support
  , DRagLint.V168.SCA  // dl:unit DRagLint.V168.SCA accepted -- the fixer shares the rule id and the parameter reader with its rule unit
  ;

const
  RX_NAMES = '^Parameter (\w+) is named (\w+) in the declaration';

{ The parameter identifier of a defProc header at the finding position, or a null node. }
function ParamAt(const AFile: string; const ADef: TTSNode; ALine, ACol: Integer): TTSNode;
begin
  Result:= Default(TTSNode);
  var LHeader: TTSNode:= ADef.ChildByField('header');
  if LHeader.IsNull then Exit;
  for var P: TTSNode in ScaParamNames(LHeader.ChildByField('args')) do
    if (Integer(P.StartPoint.Row) + 1 = ALine) and (TAstParseCache.CharCol(AFile, P.StartPoint) = ACol) then Exit(P);
end;

{ Notes an identifier named ALowOld that is not a member access (X.Old) in AUses; False when it is named ALowNew. }
function NoteIdentifier(const ASrc: TBytes; const ANode: TTSNode; const ALowOld, ALowNew: string;
  AUses: TList<TTSNode>): Boolean;
begin
  var LLow: string:= LowerCase(CmpText(ASrc, ANode));
  Result:= LLow <> ALowNew;
  if LLow = ALowOld then
  begin
    var LUp: TTSNode:= ANode.Parent;
    if LUp.IsNull or (LUp.NodeType <> 'exprDot') or not (LUp.ChildByField('rhs') = ANode) then AUses.Add(ANode);  // dl:ok nonminimal-bool@063d -- REVIEWED 2026-12-09 v168 SCAGAPS: TTSNode has an Equal operator and no NotEqual, so <> does not compile
  end;
end;

{ Walks the children of a routine (a nested routine is only searched for the old name) and fills AUses; returns
  False when the routine must decline (see the unit comment). }
function Scan(const ASrc: TBytes; const ANode: TTSNode; const ALowOld, ALowNew: string; AUses: TList<TTSNode>): Boolean;
begin
  Result:= True;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= ANode.NamedChild(I);
    var LKind: string:= LChild.NodeType;
    if (LKind = 'with') or (LKind = 'asm') then Result:= False
    else if LKind = 'defProc' then Result:= not TNameRegEx.IsMatch(CmpText(ASrc, LChild), '\b' + ALowOld + '\b', [roIgnoreCase])
    else if LKind = 'identifier' then Result:= NoteIdentifier(ASrc, LChild, ALowOld, ALowNew, AUses)
    else Result:= Scan(ASrc, LChild, ALowOld, ALowNew, AUses);
    if not Result then Exit;
  end;
end;

function FixParamNameMismatch(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
begin
  Result:= nil;
  var LNames: TMatch:= TNameRegEx.Match(AFinding.Message, RX_NAMES);
  if not LNames.Success then Exit;
  var LOld: string:= LNames.Groups[1].Value;
  var LNew: string:= LNames.Groups[2].Value;
  var LParsed: TParsedFile:= TAstParseCache.Get(AFinding.FilePath);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  var LDefs: TList<TTSNode>:= TList<TTSNode>.Create;
  var LUses: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    CmpCollect(LParsed.Tree.RootNode, 'defProc', LDefs);
    var LDef: TTSNode:= Default(TTSNode);
    for var D: TTSNode in LDefs do
      if not ParamAt(AFinding.FilePath, D, AFinding.StartLine, AFinding.StartCol).IsNull then
      begin
        LDef:= D;
        Break;
      end;
    if LDef.IsNull then Exit;
    if not Scan(LParsed.Src, LDef, LowerCase(LOld), LowerCase(LNew), LUses) then Exit;
    for var U: TTSNode in LUses do
    begin
      var E: TTextEdit:= Default(TTextEdit);
      E.FilePath  := AFinding.FilePath;
      E.Kind      := tekReplaceInLine;
      E.Line      := Integer(U.StartPoint.Row) + 1;
      E.Col       := TAstParseCache.CharCol(AFinding.FilePath, U.StartPoint);
      E.EndCol    := E.Col + Length(LOld);
      E.ExpectText:= CmpText(LParsed.Src, U);
      E.Text      := LNew;
      Result:= Result + [E];
    end;
  finally
    LUses.Free;
    LDefs.Free;
  end;
end;

initialization
  RegisterFixer(RULE_PARAM_NAME_MISMATCH, FixParamNameMismatch);

end.
