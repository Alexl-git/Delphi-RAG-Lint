unit DRagLint.V311.AssignGaps;

{ assign-misses-property: Assign, AssignTo, CopyFrom or Clone of a class copies most of its properties and leaves out one. The copy then keeps the
  value it had, which nobody sees.

  PROOF. Only properties count that others can read and write and that stand on a field of the class. The body copies at least ASSIGN_MIN of
  them and more than it leaves out. A property counts as copied when the body, a comment in it, or a method of the class that the body calls has its
  name or the name of its field, and when the setter of a copied property writes its field.

  SILENT for events, for Tag, Owner, Parent, Dirty and Modified, for references to components and interfaces, and for a field that other methods of the class
  write: that is a state, no setting. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V311.ClassMembers
  ;

const
  /// <summary>Rule id: a copy routine leaves out a property.</summary>
  RULE_ASSIGN_GAP = 'assign-misses-property';
  /// <summary>How many properties the routine must copy before a missing one counts.</summary>
  ASSIGN_MIN = 3;

/// <summary>Finds copy routines that leave out a property.</summary>
/// <param name="AMembers">Properties and uses of the project.</param>
/// <returns>One finding per routine.</returns>
function AssignsThatMissProperty(AMembers: TClassMembers): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  , DRagLint.V270.CallPaths
  , DRagLint.Query.Flow.Scope
  ;

const
  COPY_ROUTINES: array[0..3] of string = ('Assign', 'AssignTo', 'CopyFrom', 'Clone');
  NO_SETTINGS: array[0..7] of string = ('Tag', 'Owner', 'Parent', 'Name', 'Data', 'Dirty', 'Modified', 'Changed');
  { routines that set a start value or read it back: they do not make a field a state }
  LOADERS: array[0..5] of string = ('Load', 'Read', 'Reset', 'Clear', 'Init', 'Default');
  VISIBLE: array[0..1] of string = ('public', 'published');
  FROM_COMPONENT: array[0..5] of string = ('TComponent', 'TControl', 'TWinControl', 'TCustomControl', 'TGraphicControl', 'TDataSet');
  EVENT_HEAD = 'On';
  EVENT_END = 'Event';
  MSG = '%s copies %d properties of %s and leaves out %s: the copy keeps its old value. Copy it as well, or say in a comment why not';

type
  TGapRun = class
  strict private
    FMembers: TClassMembers;
    FScope: TFlowScope;
    FOfClass: TObjectDictionary<Int64, TList<TClassProperty>>;
    function IsCopyRoutine(ARoutine: TPathRoutine): Boolean;
    function IsSetting(const AProperty: TClassProperty): Boolean;
    function IsState(const AProperty: TClassProperty): Boolean;
    function RawText(ARoutine: TPathRoutine): string;
    function CopiedText(ARoutine: TPathRoutine; AClassId: Int64): string;
    function Look(ARoutine: TPathRoutine; const AShort: string; AClassId: Int64; out AFinding: TLintFinding): Boolean;
  public
    constructor Create(AMembers: TClassMembers);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

constructor TGapRun.Create(AMembers: TClassMembers);
var
  LList: TList<TClassProperty>;
begin
  inherited Create;
  FMembers:= AMembers;
  FScope:= AMembers.Scope;
  FOfClass:= TObjectDictionary<Int64, TList<TClassProperty>>.Create([doOwnsValues]);
  for var LProperty: TClassProperty in AMembers.Properties do
  begin
    if not IsSetting(LProperty) then Continue;
    if not FOfClass.TryGetValue(LProperty.ClassId, LList) then
    begin
      LList:= TList<TClassProperty>.Create;
      FOfClass.Add(LProperty.ClassId, LList);
    end;
    LList.Add(LProperty);
  end;
end;

destructor TGapRun.Destroy;
begin
  FOfClass.Free;
  inherited Destroy;
end;

function ShortNameOf(ARoutine: TPathRoutine): string;
begin
  Result:= ARoutine.Name.Substring(ARoutine.Name.LastIndexOf('.') + 1);
end;

function TGapRun.IsCopyRoutine(ARoutine: TPathRoutine): Boolean;
begin
  Result:= MatchText(ShortNameOf(ARoutine), COPY_ROUTINES);
end;

function TGapRun.IsSetting(const AProperty: TClassProperty): Boolean;
begin
  if not AProperty.ReadsField or (AProperty.WriteId = 0) or not MatchText(AProperty.Visibility, VISIBLE) or MatchText(AProperty.Name, NO_SETTINGS) then Exit(False);
  if StartsStr(EVENT_HEAD, AProperty.Name) and EndsText(EVENT_END, AProperty.TypeName) then Exit(False);
  { a property with an index has as many values as the index }
  var LLines: TArray<string>:= FMembers.Lines(AProperty.Path);
  if (AProperty.Line <= Length(LLines)) and
    LLines[AProperty.Line - 1].Substring(AProperty.Col - 1 + Length(AProperty.Name)).TrimLeft.StartsWith('[') then Exit(False);
  Result:= True;
end;

{ A reference to somebody else, or a value the class itself changes while it works. }
function TGapRun.IsState(const AProperty: TClassProperty): Boolean;
var
  LRoutine: TPathRoutine;
begin
  var LType: TFlowType:= FScope.TypeNamed(AProperty.TypeName, 0);
  if LType.ClassId <> 0 then
  begin
    var LOutside: string:= FScope.OutsideOf(LType.ClassId);
    if MatchText(LOutside, FROM_COMPONENT) or StartsText('TCustom', LOutside) then Exit(True);
  end;
  if MatchText(AProperty.TypeName, FROM_COMPONENT) or ((Length(AProperty.TypeName) > 1) and (AProperty.TypeName[1] = 'I') and
    CharInSet(AProperty.TypeName[2], ['A'..'Z']) and not StartsText('Int', AProperty.TypeName)) then Exit(True);
  for var LUse: TMemberUse in FMembers.UsesOf(AProperty.ReadId) do
  begin
    if not LUse.IsWrite and (LUse.Mode <> 'readwrite') and (LUse.Mode <> 'var') then Continue;
    if (LUse.RoutineId = 0) or (LUse.RoutineId = AProperty.WriteId) then Continue;
    if not FScope.Paths.Find(LUse.RoutineId, LRoutine) then Exit(True);
    var LName: string:= ShortNameOf(LRoutine);
    if IsCopyRoutine(LRoutine) or StartsText('Create', LName) then Continue;
    var LIsLoader: Boolean:= False;
    for var LLoader: string in LOADERS do LIsLoader:= LIsLoader or StartsText(LLoader, LName);
    if not LIsLoader then Exit(True);
  end;
  Result:= False;
end;

{ The body as written, with its comments. }
function TGapRun.RawText(ARoutine: TPathRoutine): string;
begin
  var LBody: TTSNode:= FScope.Paths.Body(ARoutine);
  Result:= if LBody.IsNull then '' else LowerCase(FScope.Text(ARoutine, LBody));
end;

{ The body, and the bodies of the methods of the class it calls directly or by setting a property.
  '' when one of them is a copy routine of the same class: that one is looked at itself. }
function TGapRun.CopiedText(ARoutine: TPathRoutine; AClassId: Int64): string;
var
  LTarget: TPathRoutine;
begin
  Result:= RawText(ARoutine);
  for var LCall: TPathCall in ARoutine.Calls do
  begin
    if (LCall.TargetId = 0) or (LCall.TargetId = ARoutine.Id) or not FScope.Paths.Find(LCall.TargetId, LTarget) or
      not FScope.DescendsFrom(AClassId, LTarget.OwnerId) then Continue;
    if (LTarget.OwnerId = AClassId) and IsCopyRoutine(LTarget) then Exit('');
    Result:= Result + sLineBreak + RawText(LTarget);
  end;
end;

function TGapRun.Look(ARoutine: TPathRoutine; const AShort: string; AClassId: Int64; out AFinding: TLintFinding): Boolean;
var
  LList: TList<TClassProperty>;
begin
  Result:= False;
  if not FOfClass.TryGetValue(AClassId, LList) or (LList.Count <= ASSIGN_MIN) then Exit;
  var LText: string:= CopiedText(ARoutine, AClassId);
  if LText = '' then Exit;
  var LMissing: TArray<string>:= nil;
  var LCopied: Integer:= 0;
  for var LProperty: TClassProperty in LList do
    if (FindWord(LText, LowerCase(LProperty.Name)) >= 0) or (FindWord(LText, LowerCase(LProperty.ReadName)) >= 0) then Inc(LCopied)
    else if not IsState(LProperty) then LMissing:= LMissing + [LProperty.Name];
  if (LMissing = nil) or (LCopied < ASSIGN_MIN) or (LCopied <= Length(LMissing)) then Exit;
  var LAt: TMemberUse:= Default(TMemberUse);
  LAt.Path:= ARoutine.Path;
  LAt.Line:= ARoutine.Line;
  LAt.Col:= 1;
  AFinding:= FMembers.Finding(RULE_ASSIGN_GAP, V210_WARNING, LAt, AShort, ARoutine.Name,
    Format(MSG, [ARoutine.ShortName, LCopied, FScope.ClassName(AClassId), string.Join(', ', LMissing)]));
  Result:= True;
end;

function TGapRun.Run: TArray<TLintFinding>;
var
  LFinding: TLintFinding;
begin
  Result:= nil;
  for var LRoutine: TPathRoutine in FScope.Paths.Routines do
    if IsCopyRoutine(LRoutine) and Look(LRoutine, ShortNameOf(LRoutine), LRoutine.OwnerId, LFinding) then Result:= Result + [LFinding];
end;

function AssignsThatMissProperty(AMembers: TClassMembers): TArray<TLintFinding>;
begin
  var LRun: TGapRun:= TGapRun.Create(AMembers);
  try
    Result:= LRun.Run;
  finally
    LRun.Free;
  end;
end;

end.
