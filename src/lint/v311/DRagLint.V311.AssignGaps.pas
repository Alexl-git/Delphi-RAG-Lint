unit DRagLint.V311.AssignGaps;

{ assign-misses-property: Assign, AssignTo, CopyFrom or Clone of a class copies most of its properties and leaves out one. The copy then keeps the
  value it had, which nobody sees.

  PROOF. The missing property is published, by the class or by one that inherits from it: it is set in the Object Inspector and stored with the
  form. A property that is only public is often a state another class keeps there. Some routine reads it: without that nobody sees the difference.
  Only properties count that others can read and write and that stand on a field of the class. The body copies at least ASSIGN_MIN of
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
  { a class with such a name lives on a form or belongs to somebody else: the property is a reference to it }
  REFERENCE_ENDS: array[0..12] of string = ('Control', 'Component', 'Menu', 'MenuItem', 'ImageList', 'DataSource', 'DataSet', 'Timer', 'Form', 'Frame', 'Panel', 'TObject', 'Pointer');
  PUBLISHED_PROPERTY = 'published';
  EVENT_HEAD = 'On';
  EVENT_END = 'Event';
  MSG = '%s copies %d properties of %s and leaves out %s: the copy keeps its old value. Copy it as well, or say in a comment why not';

type
  TGapRun = class
  strict private
    FMembers: TClassMembers;
    FScope: TFlowScope;
    FOfClass: TObjectDictionary<Int64, TList<TClassProperty>>;
    FPublished: TObjectDictionary<string, TList<Int64>>;  { name of a property -> the classes that publish one }
    procedure NotePublished(const AProperty: TClassProperty);
    function IsPublished(const AProperty: TClassProperty): Boolean;
    function IsSetting(const AProperty: TClassProperty): Boolean;
    function IsReference(const ATypeName: string): Boolean;
    function IsState(const AProperty: TClassProperty): Boolean;
    function IsRead(const AProperty: TClassProperty): Boolean;
    function RawText(ARoutine: TPathRoutine): string;
    function CopiedText(ARoutine: TPathRoutine; AClassId: Int64): string;
    function Look(ARoutine: TPathRoutine; const AShort: string; AClassId: Int64; out AFinding: TLintFinding): Boolean;
  public
    constructor Create(AMembers: TClassMembers);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

function ShortNameOf(ARoutine: TPathRoutine): string;
begin
  Result:= ARoutine.Name.Substring(ARoutine.Name.LastIndexOf('.') + 1);
end;

function IsCopyRoutine(ARoutine: TPathRoutine): Boolean;
begin
  Result:= MatchText(ShortNameOf(ARoutine), COPY_ROUTINES);
end;

constructor TGapRun.Create(AMembers: TClassMembers);
var
  LList: TList<TClassProperty>;
begin
  inherited Create;
  FMembers:= AMembers;
  FScope:= AMembers.Scope;
  FOfClass:= TObjectDictionary<Int64, TList<TClassProperty>>.Create([doOwnsValues]);
  FPublished:= TObjectDictionary<string, TList<Int64>>.Create([doOwnsValues]);
  for var LProperty: TClassProperty in AMembers.Properties do
  begin
    if LProperty.Visibility = PUBLISHED_PROPERTY then NotePublished(LProperty);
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
  FPublished.Free;
  FOfClass.Free;
  inherited Destroy;
end;

procedure TGapRun.NotePublished(const AProperty: TClassProperty);
var
  LClasses: TList<Int64>;
begin
  if not FPublished.TryGetValue(LowerCase(AProperty.Name), LClasses) then
  begin
    LClasses:= TList<Int64>.Create;
    FPublished.Add(LowerCase(AProperty.Name), LClasses);
  end;
  LClasses.Add(AProperty.ClassId);
end;

{ The class publishes the property, or a class that inherits from it does. }
function TGapRun.IsPublished(const AProperty: TClassProperty): Boolean;
var
  LClasses: TList<Int64>;
begin
  Result:= False;
  if FPublished.TryGetValue(LowerCase(AProperty.Name), LClasses) then
    for var LClass: Int64 in LClasses do
      if FScope.DescendsFrom(LClass, AProperty.ClassId) then Exit(True);
end;

function TGapRun.IsSetting(const AProperty: TClassProperty): Boolean;
begin
  if not AProperty.ReadsField or (AProperty.WriteId = 0) or not MatchText(AProperty.Visibility, VISIBLE) or MatchText(AProperty.Name, NO_SETTINGS) then Exit(False);
  if EndsText(EVENT_END, AProperty.TypeName) or (StartsStr(EVENT_HEAD, AProperty.Name) and CharInSet(AProperty.Name.Chars[Length(EVENT_HEAD)], ['A'..'Z'])) then Exit(False);
  { a property with an index has as many values as the index }
  var LLines: TArray<string>:= FMembers.Lines(AProperty.Path);
  if (AProperty.Line <= Length(LLines)) and
    LLines[AProperty.Line - 1].Substring(AProperty.Col - 1 + Length(AProperty.Name)).TrimLeft.StartsWith('[') then Exit(False);
  Result:= True;
end;

{ The type is an interface, or a class that by its own name or by the class it comes from is no value of the owner. }
function TGapRun.IsReference(const ATypeName: string): Boolean;
begin
  if (Length(ATypeName) > 1) and (ATypeName[1] = 'I') and CharInSet(ATypeName[2], ['A'..'Z']) and not StartsText('Int', ATypeName) then Exit(True);
  var LType: TFlowType:= FScope.TypeNamed(ATypeName, 0);
  var LOutside: string:= if LType.ClassId = 0 then '' else FScope.OutsideOf(LType.ClassId);
  for var LEnd: string in REFERENCE_ENDS do
    if EndsText(LEnd, ATypeName) or EndsText(LEnd, LOutside) then Exit(True);
  Result:= False;
end;

{ A reference to somebody else, or a value the class itself changes while it works. }
function TGapRun.IsState(const AProperty: TClassProperty): Boolean;
var
  LRoutine: TPathRoutine;
begin
  if IsReference(AProperty.TypeName) then Exit(True);
  { a write through the property from outside is the setting itself; from inside the class it is a computed value }
  var LByField: TArray<TMemberUse>:= FMembers.UsesOf(AProperty.ReadId);
  var LUses: TArray<TMemberUse>:= LByField + FMembers.UsesOf(AProperty.Id);
  for var I: Integer:= 0 to High(LUses) do
  begin
    var LUse: TMemberUse:= LUses[I];
    if not LUse.IsWrite and (LUse.Mode <> 'readwrite') and (LUse.Mode <> 'var') then Continue;
    if (LUse.RoutineId = 0) or (LUse.RoutineId = AProperty.WriteId) then Continue;
    if not FScope.Paths.Find(LUse.RoutineId, LRoutine) then
    begin
      if I <= High(LByField) then Exit(True);
      Continue;
    end;
    if (I > High(LByField)) and (LRoutine.OwnerId <> AProperty.ClassId) then Continue;
    var LName: string:= ShortNameOf(LRoutine);
    if IsCopyRoutine(LRoutine) or StartsText('Create', LName) then Continue;
    var LIsLoader: Boolean:= False;
    for var LLoader: string in LOADERS do LIsLoader:= LIsLoader or StartsText(LLoader, LName);
    if not LIsLoader then Exit(True);
  end;
  Result:= False;
end;

{ Some routine works with the value; the constructor, the setter and the copy routines do not count. }
function TGapRun.IsRead(const AProperty: TClassProperty): Boolean;
var
  LRoutine: TPathRoutine;
begin
  for var LUse: TMemberUse in FMembers.UsesOf(AProperty.ReadId) + FMembers.UsesOf(AProperty.Id) do
  begin
    if LUse.IsWrite or LUse.IsDeclaration or (LUse.RoutineId = 0) or (LUse.RoutineId = AProperty.WriteId) then Continue;
    if FScope.Paths.Find(LUse.RoutineId, LRoutine) and not IsCopyRoutine(LRoutine) and not StartsText('Create', ShortNameOf(LRoutine)) then Exit(True);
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
  var LTexts: TArray<string>:= [RawText(ARoutine)];
  for var LCall: TPathCall in ARoutine.Calls do
  begin
    if (LCall.TargetId = 0) or (LCall.TargetId = ARoutine.Id) or not FScope.Paths.Find(LCall.TargetId, LTarget) or
      not FScope.DescendsFrom(AClassId, LTarget.OwnerId) then Continue;
    if (LTarget.OwnerId = AClassId) and IsCopyRoutine(LTarget) then Exit('');
    LTexts:= LTexts + [RawText(LTarget)];
  end;
  Result:= string.Join(sLineBreak, LTexts);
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
    else if IsPublished(LProperty) and not IsState(LProperty) and IsRead(LProperty) then LMissing:= LMissing + [LProperty.Name];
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
