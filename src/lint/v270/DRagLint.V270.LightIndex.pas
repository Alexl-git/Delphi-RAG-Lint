unit DRagLint.V270.LightIndex;

{ 2.9 -- names in a file that the index knows only lightly.

  A platform library, and every file indexed with --shallow, has its declarations and calls in the index, but not where a
  variable or a field is used. A lock is known by the variable it stands in (DRagLint.V270.LockPlaces), so in such a file no
  lock was found at all: `flow --deadlocks` answered 0 / 0 / 0 for the library. Here the name is looked up from the source by
  the scope of Delphi: local names, the members of the own class, the own unit, the units used. A name inside a `with`, one
  that could mean two things, and a property name nothing. }

interface

uses
  TreeSitter
  , DRagLint.V270.CallPaths
  , DRagLint.Query.Flow.Scope
  ;

/// <summary>The field or unit variable an expression names, read from the source.</summary>
/// <param name="AScope">Types and names of the project.</param>
/// <param name="ARoutine">The routine the expression stands in.</param>
/// <param name="ANode">A name, or a name behind a dot.</param>
/// <param name="AId">Symbol id of the declaration.</param>
/// <param name="AOwnerId">The class that declares a field; 0 for a unit variable.</param>
/// <returns>False when the name is anything else, is a threadvar, or could mean two things.</returns>
/// <remarks>For files of which TCallPaths.IsLight is true; elsewhere the index has the answer of the resolver.</remarks>
function FindLightName(AScope: TFlowScope; ARoutine: TPathRoutine; const ANode: TTSNode; out AId, AOwnerId: Int64): Boolean;

implementation

uses
  System.SysUtils
  , DRagLint.Core.Interfaces
  , DRagLint.Core.Model  // dl:unit DRagLint.Core.Model accepted -- the symbol record and its threadvar mark belong together
  , DRagLint.Lint.InReach
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the node kinds this unit reads; there is one table of them
  ;

const
  KIND_FIELD = 'field';
  { what a plain name cannot mean outside its class or routine; members and locals are asked before }
  INNER_KINDS = [skMethod, skConstructor, skDestructor, skField, skProperty, skComponent, skParam, skLocalVar];

{ The unit variable of a name. AUnit: the unit written in front, '' for none. The own unit wins over the used ones. }
function FindUnitVariable(AScope: TFlowScope; AFileId: Int64; const AName, AUnit: string; out AId: Int64): Boolean;
var
  LOwn, LUsed: TArray<TSymbol>;
begin
  AId:= 0;
  LOwn:= nil;
  LUsed:= nil;
  var LStore: ISymbolStore:= AScope.Paths.Ctx.Store;
  for var LSymbol: TSymbol in NamedInReach(LStore, AFileId, AName) do
  begin
    if LSymbol.Kind in INNER_KINDS then Continue;
    if (AUnit <> '') and not SameText(ChangeFileExt(ExtractFileName(LStore.GetFilePath(LSymbol.FileId)), ''), AUnit) then Continue;
    if LSymbol.FileId = AFileId then LOwn:= LOwn + [LSymbol] else LUsed:= LUsed + [LSymbol];
  end;
  var LFound: TArray<TSymbol>:= if LOwn <> nil then LOwn else LUsed;
  Result:= (Length(LFound) = 1) and (LFound[0].Kind = skVarDecl) and not SameText(LFound[0].Directives, VAR_DIRECTIVE_THREADVAR);
  if Result then AId:= LFound[0].Id;
end;

function FindLightName(AScope: TFlowScope; ARoutine: TPathRoutine; const ANode: TTSNode; out AId, AOwnerId: Int64): Boolean;
var
  LMember: TFlowMember;
  LLocal: TFlowLocal;

  function IsField: Boolean;
  begin
    Result:= LMember.Kind = KIND_FIELD;
    if not Result then Exit;
    AId:= LMember.Id;
    AOwnerId:= LMember.ClassId;
  end;

begin
  AId:= 0;
  AOwnerId:= 0;
  var LFile: Int64:= AScope.FileIdOf(ARoutine);
  if LFile = 0 then Exit(False);
  if ANode.NodeType = V210_DOT then
  begin
    var LLeft: TTSNode:= ANode.ChildByField(V210_F_LHS);
    var LName: string:= AScope.Text(ARoutine, ANode.ChildByField(V210_F_RHS));
    var LType: TFlowType:= AScope.TypeOf(ARoutine, LLeft);
    if LType.Known then Exit(AScope.FindMember(LType.ClassId, LName, LMember) and IsField);
    Exit(FindUnitVariable(AScope, LFile, LName, AScope.Text(ARoutine, LLeft), AId));
  end;
  var LName: string:= AScope.Text(ARoutine, ANode);
  if (AScope.WithsAround(ARoutine, ANode) <> nil) or AScope.FindLocal(ARoutine, LName, LLocal) then Exit(False);
  if AScope.FindMember(AScope.ClassOf(ARoutine.Id), LName, LMember) then Exit(IsField);
  Result:= FindUnitVariable(AScope, LFile, LName, '', AId);
end;

end.
