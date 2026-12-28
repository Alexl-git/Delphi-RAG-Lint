unit DRagLint.V311.OwnedProperty;

{ property-replaces-owned-object: a class creates an object in its constructor and frees it in its destructor, and a property lets others put
  another object into the same field. `Panel.Options := Other.Options` then loses the first object, and the second one is freed by both.

  PROOF. The field gets a `T.Create` in a constructor of the class, on every way, and its destructor frees it, on every way. The property writes
  the field itself, or its setter stores its parameter there.

  SILENT when the setter frees something or calls Assign, and when a condition decides about the creation or the release
  (`if FOwnsList then`). A condition on the field itself (`if Assigned(FList) then`) does not count. Silent also for a setter that
  field-object-overwritten reports in the same run: one place, one finding. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V311.ClassMembers
  ;

const
  /// <summary>Rule id: a property replaces an object its class created and will free.</summary>
  RULE_OWNED_PROPERTY = 'property-replaces-owned-object';

/// <summary>Finds properties that store a foreign object where the class keeps its own.</summary>
/// <param name="AMembers">Properties and uses of the project.</param>
/// <returns>One finding per property: on its declaration, or on the assignment in its setter.</returns>
function PropertiesThatReplaceOwned(AMembers: TClassMembers): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  , DRagLint.V151.Api
  , DRagLint.V171.RuleRes  // dl:unit DRagLint.V171.RuleRes accepted -- asks field-object-overwritten, by its id, what it reports in a file
  , DRagLint.V270.CallPaths
  , DRagLint.Query.Flow.Scope
  ;

const
  KIND_CONSTRUCTOR = 'constructor';
  KIND_DESTRUCTOR = 'destructor';
  DOT_CREATE = '.create';
  RELEASES: array[0..2] of string = ('free', 'destroy', 'disposeof');
  FREE_AND_NIL = 'freeandnil';
  WORDS_THAT_RELEASE: array[0..4] of string = ('free', 'destroy', 'disposeof', 'freeandnil', 'assign');
  MSG = '%s.%s puts the given object into %s, but the class created the one that is there (%s) and frees whatever it finds at the end (%s): the first object is ' +
    'lost, and the given one is freed twice. Copy the content with Assign, or make the property read-only';

type
  TOwnedRun = class
  strict private
    FMembers: TClassMembers;
    FScope: TFlowScope;
    FOlder: TDictionary<string, TArray<TLintFinding>>;  { file -> what field-object-overwritten reports }
    function IsReported(const ASetter: TMemberUse; ASetterId: Int64): Boolean;
    function KindOf(AClassId, ARoutineId: Int64; out AName: string): string;
    function RoutineAt(const AUse: TMemberUse; out ARoutine: TPathRoutine; out ANode: TTSNode): Boolean;
    function IsCreate(ARoutine: TPathRoutine; const ANode: TTSNode): Boolean;
    function IsRelease(ARoutine: TPathRoutine; const ANode: TTSNode): Boolean;
    function IsOwned(const AProperty: TClassProperty; AFieldId: Int64; const AField: string; out ACreator, AReleaser: string): Boolean;
    function SetterField(const AProperty: TClassProperty; out AField: TFlowMember; out AAt: TMemberUse): Boolean;
  public
    constructor Create(AMembers: TClassMembers);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

constructor TOwnedRun.Create(AMembers: TClassMembers);
begin
  inherited Create;
  FMembers:= AMembers;
  FScope:= AMembers.Scope;
  FOlder:= TDictionary<string, TArray<TLintFinding>>.Create;
end;

destructor TOwnedRun.Destroy;
begin
  FOlder.Free;
  inherited;
end;

{ field-object-overwritten is on in this run and reports the assignment in the setter. }
function TOwnedRun.IsReported(const ASetter: TMemberUse; ASetterId: Int64): Boolean;
var
  LRoutine: TPathRoutine;
  LFound: TArray<TLintFinding>;
begin
  Result:= False;
  var LRun: TV151ProjectCtx:= FScope.Paths.Ctx;
  if not LRun.Wants(RULE_FIELD_OVERWRITTEN) or not FScope.Paths.Find(ASetterId, LRoutine) then Exit;
  if not FOlder.TryGetValue(ASetter.Path, LFound) then
  begin
    LFound:= TV171RuleResRules.CheckFile(TV151FileCtx.Make(ASetter.Path, LRun.Cfg, LRun.Store, FScope.FileIdOf(LRoutine), LRun.LibStore, RULE_FIELD_OVERWRITTEN));
    FOlder.Add(ASetter.Path, LFound);
  end;
  for var LFinding: TLintFinding in LFound do
    if LFinding.StartLine = ASetter.Line then Exit(True);
end;

{ constructor, destructor ... when the routine belongs to the class itself; '' for any other. }
function TOwnedRun.KindOf(AClassId, ARoutineId: Int64; out AName: string): string;
begin
  Result:= '';
  AName:= '';
  for var LRoutine: TClassRoutine in FMembers.RoutinesOf(AClassId) do
    if LRoutine.Id = ARoutineId then
    begin
      AName:= LRoutine.Name;
      Exit(LRoutine.Kind);
    end;
end;

function TOwnedRun.RoutineAt(const AUse: TMemberUse; out ARoutine: TPathRoutine; out ANode: TTSNode): Boolean;
begin
  Result:= FScope.Paths.Find(AUse.RoutineId, ARoutine);
  if not Result then Exit;
  ANode:= FScope.Paths.NodeAt(ARoutine, AUse.Line, AUse.Col);
  Result:= not ANode.IsNull;
end;

{ ANode is the field in `FList := TList.Create(...)`. }
function TOwnedRun.IsCreate(ARoutine: TPathRoutine; const ANode: TTSNode): Boolean;
begin
  var LUp: TTSNode:= ANode.Parent;
  if (LUp.NodeType = V210_DOT) and V210Same(LUp.ChildByField(V210_F_RHS), ANode) then LUp:= LUp.Parent;
  if LUp.NodeType <> V210_ASSIGN then Exit(False);
  var LValue: string:= LowerCase(FScope.Text(ARoutine, LUp.ChildByField(V210_F_RHS)));
  var LOpen: Integer:= LValue.IndexOf('(');
  if LOpen >= 0 then LValue:= LValue.Substring(0, LOpen);
  LValue:= LValue.Trim;
  Result:= LValue.StartsWith('t') and LValue.Contains(DOT_CREATE);
end;

{ ANode is the field in `FList.Free` or `FreeAndNil(FList)`. }
function TOwnedRun.IsRelease(ARoutine: TPathRoutine; const ANode: TTSNode): Boolean;
begin
  var LUp: TTSNode:= ANode.Parent;
  if (LUp.NodeType = V210_DOT) and V210Same(LUp.ChildByField(V210_F_LHS), ANode) then
    Exit(MatchText(FScope.Text(ARoutine, LUp.ChildByField(V210_F_RHS)), RELEASES));
  while not LUp.IsNull and (LUp.NodeType <> V210_CALL) and (LUp.NodeType <> V210_STATEMENT) do LUp:= LUp.Parent;
  Result:= not LUp.IsNull and (LUp.NodeType = V210_CALL) and SameText(FScope.Text(ARoutine, LUp.ChildByField(V210_F_ENTITY)), FREE_AND_NIL);
end;

{ A constructor creates the object and the destructor frees it, both on every way. }
function TOwnedRun.IsOwned(const AProperty: TClassProperty; AFieldId: Int64; const AField: string; out ACreator, AReleaser: string): Boolean;
var
  LRoutine: TPathRoutine;
  LNode: TTSNode;
  LName: string;
begin
  ACreator:= '';
  AReleaser:= '';
  for var LUse: TMemberUse in FMembers.UsesOf(AFieldId) do
  begin
    var LKind: string:= KindOf(AProperty.ClassId, LUse.RoutineId, LName);
    if (LKind = '') or not RoutineAt(LUse, LRoutine, LNode) then Continue;
    if (LKind = KIND_CONSTRUCTOR) and (ACreator = '') and IsCreate(LRoutine, LNode) and not IsConditional(FScope, LRoutine, LNode, AField) then ACreator:= LName
    else if (LKind = KIND_DESTRUCTOR) and (AReleaser = '') and IsRelease(LRoutine, LNode) and not IsConditional(FScope, LRoutine, LNode, AField) then AReleaser:= LName;
  end;
  Result:= (ACreator <> '') and (AReleaser <> '');
end;

{ The field the setter stores its parameter in, when it does nothing about the object that is there. }
function TOwnedRun.SetterField(const AProperty: TClassProperty; out AField: TFlowMember; out AAt: TMemberUse): Boolean;
var
  LRoutine: TPathRoutine;
begin
  Result:= False;
  var LParams: TArray<string>:= FMembers.ParamsOf(AProperty.WriteId);
  if (Length(LParams) <> 1) or not FScope.Paths.Find(AProperty.WriteId, LRoutine) then Exit;
  var LBody: TTSNode:= FScope.Paths.Body(LRoutine);
  if LBody.IsNull then Exit;
  var LText: string:= LowerCase(FScope.Text(LRoutine, LBody));
  for var LWord: string in WORDS_THAT_RELEASE do
    if FindWord(LText, LWord) >= 0 then Exit;
  var LParam: string:= LParams[0].Substring(0, LParams[0].IndexOf(':'));
  var LList: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(LBody, V210_ASSIGN, LList);
    for var LNode: TTSNode in LList do
    begin
      if not SameText(FScope.Text(LRoutine, LNode.ChildByField(V210_F_RHS)), LParam) then Continue;
      var LLeft: TTSNode:= V210Leaf(LNode.ChildByField(V210_F_LHS));
      if not FScope.FindMember(AProperty.ClassId, FScope.Text(LRoutine, LLeft), AField) or (AField.ClassId <> AProperty.ClassId) or
        (AField.Kind <> 'field') then Continue;
      AAt:= Default(TMemberUse);
      AAt.Path:= LRoutine.Path;
      AAt.Line:= Integer(LLeft.StartPoint.Row) + 1;
      AAt.Col:= Integer(LLeft.StartPoint.Column) + 1;
      Exit(True);
    end;
  finally
    LList.Free;
  end;
end;

function TOwnedRun.Run: TArray<TLintFinding>;
var
  LField: TFlowMember;
  LAt: TMemberUse;
  LCreator, LReleaser: string;
begin
  Result:= nil;
  for var LProperty: TClassProperty in FMembers.Properties do
  begin
    if LProperty.WriteId = 0 then Continue;
    if LProperty.WritesField then
    begin
      LField.Id:= LProperty.WriteId;
      LField.Name:= LProperty.WriteName;
      LAt:= Default(TMemberUse);
      LAt.Path:= LProperty.Path;
      LAt.Line:= LProperty.Line;
      LAt.Col:= LProperty.Col;
    end
    else if not SetterField(LProperty, LField, LAt) then Continue;
    if not IsOwned(LProperty, LField.Id, LField.Name, LCreator, LReleaser) then Continue;
    if not LProperty.WritesField and IsReported(LAt, LProperty.WriteId) then Continue;
    Result:= Result + [FMembers.Finding(RULE_OWNED_PROPERTY, V210_WARNING, LAt, if LProperty.WritesField then LProperty.Name else LField.Name,
      LProperty.ClassName + '.' + LProperty.Name, Format(MSG, [LProperty.ClassName, LProperty.Name, LField.Name, LCreator, LReleaser]))];
  end;
end;

function PropertiesThatReplaceOwned(AMembers: TClassMembers): TArray<TLintFinding>;
begin
  var LRun: TOwnedRun:= TOwnedRun.Create(AMembers);
  try
    Result:= LRun.Run;
  finally
    LRun.Free;
  end;
end;

end.
