unit DRagLint.V290.LibraryProof;

{ Finds out from the library index, not from a list of names, that a function of a library does nothing but return a value. The index
  holds the verdict of the purity pass for every library routine with a body; what that verdict does not cover (an exception, a
  virtual call, a pointer) is read here from the body. }

interface

uses
  TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

/// <summary>True when a call can only reach library functions whose result is all they do.</summary>
/// <param name="AUnit">The parsed unit; needs a project index and the library index, False without one.</param>
/// <param name="ACall">A call with a plain or unit-qualified name.</param>
/// <param name="AFunction">One of the functions it can reach.</param>
/// <returns>False when the project declares that name outside of a class, when an ancestor of the calling class has such a member or is not
/// known, and when one of the functions of that name in the used units is not proven: no body in the index, a write outside its own
/// variables, a var or out parameter, a pointer, a virtual call, an exception, a conditional directive in the body, or an own procedure of that name.</returns>
/// <remarks>Functions the body calls are judged in the same way, four levels deep; deeper is not proven.</remarks>
function IsProvenLibraryFunction(AUnit: TBugShapeUnit; const ACall: TTSNode; out AFunction: TSymbol): Boolean;

implementation

uses
  DRagLint.Lint.InReach,
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , DRagLint.Core.Encoding
  , DRagLint.Core.Interfaces
  , DRagLint.V270.ClassChain
  ;

const
  PROVEN = 1;
  MAX_DEPTH = 4;
  ROOT_CLASS = 'TObject';
  IMPLEMENTATION_ONLY = 'implementation';
  SYSTEM_UNIT = 'System';
  ROUTINES = [skFunction, skProcedure];
  { a parameter the routine can write through, or a result that is not a plain value }
  RE_OPEN_PARAM = '(?i)(?:^|[(;])\s*(?:var|out)\s|:\s*(?:P[A-Z]\w*|Pointer|\^\s*\w+)\s*(?:[;)=]|$)';
  RE_DIRECTIVE = '(?i)(?:\{|\(\*)\$(?:if|i\s|include)';
  RE_NOT_CODE = '(?s)\{.*?\}|\(\*.*?\*\)|//[^\n]*|''[^''\n]*''';
  { words of a body that can end in an exception, keep a state or leave Pascal }
  RE_MAY_RAISE = '(?i)\b(?:raise|asm|abort|assert|random\w*|\w*error\w*|raise\w+|check\w*|strto(?!\w*def\b)\w+|encode\w+|getmem|allocmem|\w+\.create\w*)\b';

function UnitOf(const AStore: ISymbolStore; const ASymbol: TSymbol): string;
begin
  Result:= ChangeFileExt(ExtractFileName(AStore.GetFilePath(ASymbol.FileId)), '');
end;

{ The code of the body without comments and literals; '' when the source is not there or depends on conditional symbols. }
function BodyCode(const AStore: ISymbolStore; const ASymbol: TSymbol): string;
begin
  Result:= '';
  var LPath: string:= AStore.GetFilePath(if ASymbol.ImplFileId > 0 then ASymbol.ImplFileId else ASymbol.FileId);
  if (ASymbol.ImplStartLine <= 0) or not FileExists(LPath) then Exit;
  var LLines: TArray<string>:= ReadSourceFileLines(LPath);
  if ASymbol.ImplEndLine > Length(LLines) then Exit;
  Result:= string.Join(#10, Copy(LLines, ASymbol.ImplStartLine - 1, ASymbol.ImplEndLine - ASymbol.ImplStartLine + 1));
  { the index read one branch of $IFDEF only: another build may do more }
  Result:= if TRegEx.IsMatch(Result, RE_DIRECTIVE) then '' else TRegEx.Replace(Result, RE_NOT_CODE, ' ');
end;

{ True when ASymbol only returns a value: the stored verdict, and what the verdict leaves out. }
function OnlyReturns(const AStore: ISymbolStore; const ASymbol: TSymbol; ADepth: Integer): Boolean;
begin
  Result:= False;
  if (ADepth > MAX_DEPTH) or ASymbol.IsVirtual or (AStore.GetSymbolFacts(ASymbol.Id).EffectFree <> PROVEN) then Exit;
  if TRegEx.IsMatch(ASymbol.Signature, RE_OPEN_PARAM) then Exit;
  var LCode: string:= BodyCode(AStore, ASymbol);
  if (LCode = '') or not ContainsText(LCode, ASymbol.Name) or TRegEx.IsMatch(LCode, RE_MAY_RAISE) then Exit;
  for var LEdge: TCallEdge in AStore.GetCallEdgesFromSymbol(ASymbol.Id) do
    if (LEdge.TargetSymbolId > 0) and (LEdge.TargetSymbolId <> ASymbol.Id)
      and not OnlyReturns(AStore, AStore.GetSymbolById(LEdge.TargetSymbolId), ADepth + 1) then Exit;
  Result:= True;
end;

{ True when the call may mean a member of the calling class: an ancestor declares the name, or the ancestors are not all known. }
function MayBeInherited(AUnit: TBugShapeUnit; const ACall: TTSNode; const AName: string): Boolean;
begin
  var LRoutine: TTSNode:= TBugShapeUnit.OuterRoutine(ACall);
  if LRoutine.IsNull then Exit(False);
  var LHeader: string:= AUnit.Text(LRoutine.ChildByField('header').ChildByField('name'));
  var LDot: Integer:= LastDelimiter('.', LHeader);
  if LDot = 0 then Exit(False);
  var LChain: TArray<TChainClass>:= TClassChain.Make(AUnit.Ctx.Store, AUnit.Ctx.LibStore).Classes(Copy(LHeader, 1, LDot - 1), AUnit.Ctx.FileId);
  if LChain = nil then Exit(True);
  { a record has no ancestors, and a class without a heritage only TObject }
  var LLast: TSymbol:= LChain[High(LChain)].Symbol;
  if (LChain[0].Symbol.Kind = skClass) and (LLast.Heritage.Trim <> '') and not SameText(LLast.Name, ROOT_CLASS) then Exit(True);
  for var LClass: TChainClass in LChain do
    if TClassChain.Member(LClass, AName).Id > 0 then Exit(True);
  Result:= False;
end;

{ True when the project declares AName outside of a class and the file AFileId sees it: the bare name may mean that. A member counts in MayBeInherited. }
function IsProjectName(const AStore: ISymbolStore; AFileId: Int64; const AName: string): Boolean;
begin
  Result:= False;
  for var LSymbol: TSymbol in InReach(AStore, AFileId, AStore.FindSymbolsByNameAnyCase(AName)) do
    if (LSymbol.ParentId <= 0) or (AStore.GetSymbolById(LSymbol.ParentId).Kind not in [skClass, skRecord, skInterface]) then Exit(True);
end;

function IsProvenLibraryFunction(AUnit: TBugShapeUnit; const ACall: TTSNode; out AFunction: TSymbol): Boolean;

  { True when the calling unit sees the unit of ASymbol, the one named before the call or a used one. }
  function InScope(const AUses: TArray<string>; const ASymbol: TSymbol): Boolean;
  begin
    var LUnit: string:= UnitOf(AUnit.Ctx.LibStore, ASymbol);
    Result:= False;
    for var LUse: string in AUses do
      if SameText(LUse, LUnit) or EndsText('.' + LUse, LUnit) then Exit(True);
  end;

begin
  AFunction:= Default(TSymbol);
  Result:= False;
  if (AUnit.Ctx.Store = nil) or (AUnit.Ctx.LibStore = nil) or (AUnit.Ctx.FileId <= 0) then Exit;
  var LEntity: TTSNode:= ACall.ChildByField('entity');
  if LEntity.IsNull or not MatchStr(LEntity.NodeType, ['identifier', 'exprDot']) then Exit;
  var LUses: TArray<string>:= [SYSTEM_UNIT];
  for var LUse: TUnitUse in AUnit.Ctx.Store.GetUnitUsesForFile(AUnit.Ctx.FileId) do LUses:= LUses + [LUse.UnitName];
  var LName: TTSNode:= LEntity;
  if LEntity.NodeType = 'exprDot' then
  begin
    var LUnit: TTSNode:= LEntity.ChildByField('lhs');
    if AUnit.IsLocalName(LUnit) or not MatchText(AUnit.Key(LUnit), LUses) then Exit;
    LUses:= [AUnit.Key(LUnit)];
    LName:= LEntity.ChildByField('rhs');
  end
  else if AUnit.IsLocalName(LName) or IsProjectName(AUnit.Ctx.Store, AUnit.Ctx.FileId, AUnit.Text(LName)) then Exit;
  for var LSymbol: TSymbol in AUnit.Ctx.LibStore.FindSymbolsByNameOfKinds(AUnit.Text(LName), ROUTINES) do
  begin
    if SameText(LSymbol.Section, IMPLEMENTATION_ONLY) or not InScope(LUses, LSymbol) then Continue;
    if (LSymbol.Kind <> skFunction) or not OnlyReturns(AUnit.Ctx.LibStore, LSymbol, 1) then Exit(False);
    AFunction:= LSymbol;
  end;
  Result:= (AFunction.Id > 0) and ((LEntity.NodeType = 'exprDot') or not MayBeInherited(AUnit, ACall, AUnit.Text(LName)));
end;

end.
