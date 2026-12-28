unit DRagLint.V311.SilentEvent;

{ event-never-fired: a class offers an event, somebody can assign a handler, and no line of the project ever calls it.

  PROOF. The property reads and writes a field of the class, or writes it through a setter. In the unit of the class the name of the field stands
  only in its declaration, in properties and in setters; the branches that are not compiled now are read as well. Nothing reads the property.

  SILENT when a setter hands the value on (`FEdit.OnChange := Value`), when the index has a use of the name it could not bind, and for classes the
  type library importer writes: TOleControl and TOleServer call the fields through their address. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V311.ClassMembers
  ;

const
  /// <summary>Rule id: an event no code calls.</summary>
  RULE_SILENT_EVENT = 'event-never-fired';

/// <summary>Finds events that are stored and never called.</summary>
/// <param name="AMembers">Properties and uses of the project.</param>
/// <returns>One finding per event, on its property.</returns>
function EventsNeverFired(AMembers: TClassMembers): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  , DRagLint.V270.CallPaths
  , DRagLint.Query.Flow.Scope
  ;

const
  EVENT_END = 'Event';
  EVENT_HEADS: array[0..2] of string = ('On', 'Before', 'After');
  NOTIFY = 'TNotifyEvent';
  OF_OBJECT = 'of object';
  REFERENCE_TO = 'reference to';
  IMPORTED = '_TLB';
  OLE_HEAD = 'TOle';
  FIELD_HEAD = 'F';
  MSG = 'Nothing calls %s.%s: %s and the code of a handler never runs. Call it where the event happens (if Assigned(%s) then ...), or remove the property';
  MSG_ASSIGNED = '%s, line %d assigns a handler,';
  MSG_FREE = 'a handler can be assigned,';
  SQL_EVENT_TYPES = 'SELECT DISTINCT LOWER(name) FROM symbols WHERE kind = ''type'' AND (signature LIKE ''%of object%'' OR signature LIKE ''reference to%'')';

type
  TSilentRun = class
  strict private
    FMembers: TClassMembers;
    FTypes: TDictionary<string, Boolean>;
    function IsEvent(const AProperty: TClassProperty): Boolean;
    function SetterKeeps(const AProperty: TClassProperty; const AField: string): Boolean;
    function IsFieldSilent(const AProperty: TClassProperty; const AField: string): Boolean;
    function IsPropertyRead(const AProperty: TClassProperty; out AAssigned: string): Boolean;
  public
    constructor Create(AMembers: TClassMembers);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

constructor TSilentRun.Create(AMembers: TClassMembers);
begin
  inherited Create;
  FMembers:= AMembers;
  FTypes:= TDictionary<string, Boolean>.Create;
  PathQuery(AMembers.Scope.Paths.Ctx, SQL_EVENT_TYPES, procedure(ARow: TArray<string>) begin FTypes.AddOrSetValue(ARow[0], True); end);
end;

destructor TSilentRun.Destroy;
begin
  FTypes.Free;
  inherited Destroy;
end;

{ The name says event, and the type is one: known from the project, or by the naming of the library. }
function TSilentRun.IsEvent(const AProperty: TClassProperty): Boolean;
begin
  var LType: string:= AProperty.TypeName;
  Result:= StartsText(EVENT_HEADS[0], AProperty.Name) or StartsText(EVENT_HEADS[1], AProperty.Name) or StartsText(EVENT_HEADS[2], AProperty.Name);
  if not Result then Exit;
  Result:= FTypes.ContainsKey(LowerCase(LType)) or EndsText(EVENT_END, LType) or SameText(LType, NOTIFY) or ContainsText(LType, OF_OBJECT) or
    ContainsText(LType, REFERENCE_TO);
end;

{ Every line of the setter that stores its parameter stores it in the field. }
function TSilentRun.SetterKeeps(const AProperty: TClassProperty; const AField: string): Boolean;
var
  LRoutine: TPathRoutine;
begin
  if AProperty.WritesField then Exit(True);
  var LParams: TArray<string>:= FMembers.ParamsOf(AProperty.WriteId);
  if (Length(LParams) <> 1) or not FMembers.Scope.Paths.Find(AProperty.WriteId, LRoutine) then Exit(False);
  var LParam: string:= LowerCase(LParams[0].Substring(0, LParams[0].IndexOf(':')));
  var LText: string:= LowerCase(FMembers.Scope.Text(LRoutine, FMembers.Scope.Paths.Body(LRoutine))).Replace(' ', '');
  if LText = '' then Exit(False);
  { FOnX := Value once, @FOnX <> @Value in a condition; any other use hands it on }
  LText:= LText.Replace(LowerCase(AField) + ':=' + LParam, '').Replace('@' + LParam, '').Replace('assigned(' + LParam + ')', '');
  Result:= FindWord(LText, LParam) < 0;
end;

{ In its unit the field stands only where it is declared, named by a property, or set and compared in the setter. }
function TSilentRun.IsFieldSilent(const AProperty: TClassProperty; const AField: string): Boolean;
begin
  var LName: string:= LowerCase(AField);
  var LSetter: TArray<string>:= nil;
  var LAllowed: Integer:= 1;   { the declaration }
  for var LUse: TMemberUse in FMembers.UsesOf(AProperty.ReadId, AField) do
  begin
    if not LUse.IsBound then Exit(False);
    var LIsInSetter: Boolean:= (LUse.RoutineId <> 0) and (LUse.RoutineId = AProperty.WriteId);
    if not (LUse.IsDeclaration or LUse.IsWrite or LIsInSetter) then Exit(False);
    if LUse.Path = AProperty.Path then
    begin
      { one place may carry two references }
      var LPlace: string:= Format('%d:%d', [LUse.Line, LUse.Col]);
      if MatchStr(LPlace, LSetter) then Continue;
      LSetter:= LSetter + [LPlace];
      Inc(LAllowed);
    end;
  end;
  var LCode: string:= FMembers.Code(AProperty.Path);
  var LAt: Integer:= FindWord(LCode, LName);
  while LAt >= 0 do
  begin
    Dec(LAllowed);
    LAt:= FindWord(LCode, LName, LAt + Length(LName));
  end;
  Result:= LAllowed >= 0;
end;

function TSilentRun.IsPropertyRead(const AProperty: TClassProperty; out AAssigned: string): Boolean;
begin
  AAssigned:= '';
  for var LUse: TMemberUse in FMembers.UsesOf(AProperty.Id, AProperty.Name) do
  begin
    if LUse.IsDeclaration then Continue;
    if not LUse.IsWrite then
    begin
      if LUse.IsBound then Exit(True);
      { a name of the same spelling somewhere: only a call or a test of it counts }
      var LLines: TArray<string>:= FMembers.Lines(LUse.Path);
      var LRest: string:= if LUse.Line <= Length(LLines) then LLines[LUse.Line - 1].Substring(LUse.Col - 1 + Length(AProperty.Name)).TrimLeft else '';
      if LRest.StartsWith('(') or LRest.StartsWith(')') or LRest.StartsWith(';') then Exit(True);
    end
    else if LUse.IsBound and (AAssigned = '') then AAssigned:= Format(MSG_ASSIGNED, [ExtractFileName(LUse.Path), LUse.Line]);
  end;
  if AAssigned = '' then AAssigned:= MSG_FREE;
  Result:= False;
end;

function TSilentRun.Run: TArray<TLintFinding>;
var
  LAssigned: string;
begin
  Result:= nil;
  for var LProperty: TClassProperty in FMembers.Properties do
  begin
    if not LProperty.ReadsField or (LProperty.WriteId = 0) or not StartsText(FIELD_HEAD, LProperty.ReadName) or not IsEvent(LProperty) then Continue;
    if LProperty.WritesField and (LProperty.WriteId <> LProperty.ReadId) then Continue;
    if ChangeFileExt(LProperty.Path, '').EndsWith(IMPORTED, True) or StartsText(OLE_HEAD, FMembers.Scope.OutsideOf(LProperty.ClassId)) then Continue;
    if not SetterKeeps(LProperty, LProperty.ReadName) or not IsFieldSilent(LProperty, LProperty.ReadName) or IsPropertyRead(LProperty, LAssigned) then Continue;
    var LAt: TMemberUse:= Default(TMemberUse);
    LAt.Path:= LProperty.Path;
    LAt.Line:= LProperty.Line;
    LAt.Col:= LProperty.Col;
    Result:= Result + [FMembers.Finding(RULE_SILENT_EVENT, V210_WARNING, LAt, LProperty.Name, LProperty.ClassName + '.' + LProperty.Name,
      Format(MSG, [LProperty.ClassName, LProperty.Name, LAssigned, LProperty.ReadName]))];
  end;
end;

function EventsNeverFired(AMembers: TClassMembers): TArray<TLintFinding>;
begin
  var LRun: TSilentRun:= TSilentRun.Create(AMembers);
  try
    Result:= LRun.Run;
  finally
    LRun.Free;
  end;
end;

end.
