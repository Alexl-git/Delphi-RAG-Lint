unit DRagLint.Query.Flow.Events;

{ 2.7 -- the timer and event-property links of `drag-lint flow`.

  Timer: `X.Enabled:= True` or `X.Interval:= 500` of a timer leads to its OnTimer handler. The timer is found by the class
  that declares it and its name, never by the name alone; the handler comes from the form file (text or binary, the index
  holds a text one, a binary one is read from disk) or from an assignment in code. All statements of one routine on one timer give one link: a constant interval is
  its delay, `Enabled:= False` and `Interval:= 0` start nothing. Setting only the interval of a timer that is off in the form
  file gives a low confidence.

  Event property: `X.OnTimer(Self)` or `FOnDone(Self)` runs whatever is assigned; the handlers known from form files and code
  are listed, and a line says so when there is none. }

interface

uses
  System.Generics.Collections
  , TreeSitter
  , DRagLint.V270.CallPaths
  , DRagLint.V270.ConstValue
  , DRagLint.Query.Flow.Types
  , DRagLint.Query.Flow.Scope
  , DRagLint.Query.Flow.Forms
  ;

type
  /// <summary>Gives a link the place and the condition of a node.</summary>
  TFlowBase = reference to function(AKind: TFlowKind; const ANode: TTSNode): TFlowLink;

  /// <summary>What a look for the handler of one event found.</summary>
  /// <remarks>feNone: the component is known and has no such handler. feUnknown: the component is only known at run time.</remarks>
  TFlowEventFound = (feAdded, feNone, feUnknown);

  /// <summary>A dataset field as the source names it.</summary>
  TFlowFieldRef = record
    /// <summary>The field component; null when it is named by its dataset.</summary>
    Component: TTSNode;
    /// <summary>The dataset; null for a component.</summary>
    DataSet: TTSNode;
    /// <summary>The name in `FieldByName('Name')`; '' when it is no constant.</summary>
    FieldName: string;
    /// <summary>The expression that gives the name.</summary>
    Shown: string;
  end;

  /// <summary>Finds what timers and event properties run.</summary>
  /// <remarks>Not thread-safe. Reads the index and the sources, never writes them.</remarks>
  TFlowEvents = class  // dl:ok high-response@5e3b -- REVIEWED 2026-12-25 FLOW28: one lookup with its caches; a split only moves the calls
  strict private type
    TBinding = record
      TargetId: Int64;
      TargetClass: Int64;
      RootClass: Int64;        // the form class of a form file; 0 = assigned in code
      IsForm: Boolean;
      FileId: Int64;
      Line: Integer;
      Component: string;       // as written; '' = a name without a component
      Event: string;
      IsRoot: Boolean;         // an event of the form itself
      Path: string;
    end;
    { A component as the source names it. }
    TPart = record
      Known: Boolean;
      Sure: Boolean;
      OwnerId: Int64;          // class that holds it; 0 = a local or unit variable
      Name: string;            // for an unknown one: the only name there is, or ''
      TypeName: string;
      CreatedHere: Boolean;
      Shown: string;
    end;
    { What the form file says about a timer. }
    TFormTimer = record
      Found: Boolean;
      Enabled: Boolean;
      Interval: Int64;
    end;
    TFormRow = record
      ClassId: Int64;
      Prop: string;
      Value: string;
    end;
    { A data source and the dataset its form file names. }
    TSourceRow = record
      ClassId: Int64;
      Name: string;
      DataSet: string;
    end;
    { A field component of a form file. }
    TFieldRow = record
      ClassId: Int64;
      Name: string;
      ClassName: string;
      DataSet: string;
      FieldName: string;
    end;
    { The statements of one routine on one timer, in source order. }
    TTimerUse = class
      Part: TPart;
      First: TTSNode;          // the statement that starts it; the interval when nothing does
      Starts: Boolean;
      Stops: Boolean;
      OnlyWhen: string;
      Intervals: TArray<string>;
      IntervalMs: Int64;
      Handler: Int64;
      HasInterval: Boolean;
      HasHandler: Boolean;
    end;
  strict private
    FScope: TFlowScope;
    FPaths: TCallPaths;
    FConsts: TConstReader;
    FBindings: TObjectDictionary<string, TList<TBinding>>;   // 'timer1.ontimer'
    FEvents: TObjectDictionary<string, TList<TBinding>>;     // 'ontimer', assigned in code
    FUnindexed: TArray<TFlowFormProp>;
    FForms: TDictionary<string, TArray<TFormRow>>;
    FRoots: TList<Int64>;                                    // classes whose form file is in the index
    FNames: TDictionary<string, Boolean>;                    // events with a handler: 'afterpost'
    FSources: TArray<TSourceRow>;
    FFields: TArray<TFieldRow>;
    FHasFields: Boolean;
    FStarts: TList<TBinding>;                                // every handler of a component, in the order of the index
    function FormOrigin(const ABinding: TBinding): TFlowOrigin;
    function UsesOf(ARoutine: TPathRoutine): TObjectList<TTimerUse>;
    function IsStoppedAtCreate(AClassId: Int64; const AComponent: string): Boolean;
    class procedure Put(AMap: TObjectDictionary<string, TList<TBinding>>; const AKey: string; const ABinding: TBinding); static;
    procedure LoadBindings;
    procedure LoadUnindexed;
    procedure LoadSources;
    procedure LoadFields;
    procedure AddSources(const APart: TPart; const AEvent: string; const ABase: TFlowLink; ALinks: TList<TFlowLink>);
    function HandlerOf(const ARow: TFieldRow; const AEvent: string): Int64;
    function IsFieldClass(const ATypeName: string): Boolean;
    function IsCalculating(const ADataSet: TPart; ARoutineId: Int64): Boolean;
    function HoldsRow(const APart: TPart; const ARow: TFieldRow; const AName: string): Boolean;
    function AddComponentField(ARoutine: TPathRoutine; const AField: TTSNode; const AEvents: TArray<string>; const ABase: TFlowLink;
      ALinks: TList<TFlowLink>; out ADataSet: TPart): TFlowEventFound;
    function AddNamedField(ARoutine: TPathRoutine; const AField: TFlowFieldRef; const AEvents: TArray<string>; const ABase: TFlowLink;
      ALinks: TList<TFlowLink>; out ADataSet: TPart): TFlowEventFound;
    function ValueOf(ARoutine: TPathRoutine; const ANode: TTSNode; out AValue: Int64): Boolean;
    function PartOf(ARoutine: TPathRoutine; const ANode: TTSNode; AHops: Integer): TPart;
    function PartOfName(ARoutine: TPathRoutine; const ANode: TTSNode; const AName: string; AHops: Integer): TPart;
    function FormTimer(const APart: TPart): TFormTimer;
    function Related(const APart: TPart; const ABinding: TBinding; ARoutine: TPathRoutine): Boolean;
    procedure AddHandlers(ARoutine: TPathRoutine; const APart: TPart; const AEvent: string; const ABase: TFlowLink;
      ALinks: TList<TFlowLink>);
    function AddKnown(ARoutine: TPathRoutine; const APart: TPart; const AEvent: string; const ABase: TFlowLink;
      ALinks: TList<TFlowLink>): Boolean;
    procedure AddList(const ABase: TFlowLink; const AIds: TArray<Int64>; AConfidence: TFlowConfidence; const ANote: string;
      ALinks: TList<TFlowLink>);
    function IsTimer(ARoutine: TPathRoutine; const APart: TPart): Boolean;
    function TimerAt(ARoutine: TPathRoutine; const ALeft: TTSNode; out AProperty: string; out APart: TPart): Boolean;
    procedure Take(ARoutine: TPathRoutine; AUse: TTimerUse; const AProperty: string; const AAssign: TTSNode);
    procedure AddTimer(ARoutine: TPathRoutine; AUse: TTimerUse; const ABase: TFlowBase; ALinks: TList<TFlowLink>);
    function MissingNote(const APart: TPart; const AEvent: string): string;
    function NameOf(ARoutineId: Int64): string;
  public
    /// <summary>Reads the event handlers known from form files and code.</summary>
    /// <param name="AScope">Types and names; must outlive this object.</param>
    constructor Create(AScope: TFlowScope);
    destructor Destroy; override;
    /// <summary>Adds the links of the timers a routine starts.</summary>
    /// <param name="ARoutine">The routine.</param>
    /// <param name="ABase">Fills place and condition of a link.</param>
    /// <param name="ALinks">Receives the links.</param>
    procedure AddTimers(ARoutine: TPathRoutine; const ABase: TFlowBase; ALinks: TList<TFlowLink>);
    /// <summary>Adds the timers that run as soon as a form is made, because its form file has them on.</summary>
    /// <param name="AClassId">The form class; the form files of its ancestors count too.</param>
    /// <param name="ABase">A link whose Via is the action: CreateForm.</param>
    /// <param name="ALinks">Receives the links, never of high confidence: code can switch a timer off before it runs.</param>
    procedure AddFormTimers(AClassId: Int64; const ABase: TFlowLink; ALinks: TList<TFlowLink>);
    /// <summary>The component events that run a routine.</summary>
    /// <param name="AHandlerId">Symbol id of the routine.</param>
    /// <returns>Those of form files first as the index has them; nil when nothing assigns the routine.</returns>
    function OriginsOf(AHandlerId: Int64): TArray<TFlowOrigin>;
    /// <summary>The events a name means: `tmrAuto`, `TfrmMain.tmrAuto`, `TfrmMain.tmrAuto.OnTimer`, `TfrmMain.OnShow`.</summary>
    /// <param name="AName">The name or the end of it, any case; a unit in front is allowed.</param>
    /// <returns>One row per event with a handler.</returns>
    function OriginsNamed(const AName: string): TArray<TFlowOrigin>;
    /// <summary>Adds the handlers of one event of a component.</summary>
    /// <param name="ARoutine">The routine that names the component.</param>
    /// <param name="AComponent">The expression that names it.</param>
    /// <param name="AEvent">The event: AfterPost.</param>
    /// <param name="ABase">A link with everything but the target; the confidence is not raised.</param>
    /// <param name="ALinks">Receives the links.</param>
    /// <returns>What was found; nothing is added for feNone and feUnknown.</returns>
    function AddEvent(ARoutine: TPathRoutine; const AComponent: TTSNode; const AEvent: string; const ABase: TFlowLink;
      ALinks: TList<TFlowLink>): TFlowEventFound;
    /// <summary>Adds the handler a form file gives an event of the form itself.</summary>
    /// <param name="AClassId">The form class; the form files of its ancestors count too.</param>
    /// <param name="AEvent">The event: OnShow.</param>
    /// <param name="AIsExact">The object is of this class; else the handlers of descendants are candidates.</param>
    /// <param name="ABase">A link with everything but the target.</param>
    /// <param name="ALinks">Receives the links.</param>
    /// <returns>False when the class and its ancestors have none.</returns>
    function AddFormEvent(AClassId: Int64; const AEvent: string; AIsExact: Boolean; const ABase: TFlowLink;
      ALinks: TList<TFlowLink>): Boolean;
    /// <summary>Adds the handlers of the data sources of a dataset.</summary>
    /// <param name="ARoutine">The routine that names the dataset.</param>
    /// <param name="ADataSet">The expression that names it.</param>
    /// <param name="AEvent">OnDataChange or OnStateChange.</param>
    /// <param name="ABase">A link whose Via is the action: Open.</param>
    /// <param name="ALinks">Receives the links.</param>
    procedure AddSourceEvents(ARoutine: TPathRoutine; const ADataSet: TTSNode; const AEvent: string; const ABase: TFlowLink;
      ALinks: TList<TFlowLink>);
    /// <summary>Adds the handlers of some events of a dataset field.</summary>
    /// <param name="ARoutine">The routine that names the field.</param>
    /// <param name="AField">The field.</param>
    /// <param name="AEvents">OnValidate, OnChange, OnSetText or OnGetText, in the order they run.</param>
    /// <param name="AIsWrite">True adds what the changed value runs in the dataset and its data sources.</param>
    /// <param name="ABase">A link whose Via is the action: AsFloat.</param>
    /// <param name="ALinks">Receives the links; one line for a field that is only known at run time.</param>
    /// <returns>feNone when the project gives the field none of these events.</returns>
    function AddFieldEvents(ARoutine: TPathRoutine; const AField: TFlowFieldRef; const AEvents: TArray<string>; AIsWrite: Boolean;
      const ABase: TFlowLink; ALinks: TList<TFlowLink>): TFlowEventFound;
    /// <summary>Whether any component of the project has a handler for an event.</summary>
    /// <param name="AEvent">The event, any case.</param>
    /// <returns>True when a form file or an assignment in code gives one.</returns>
    function IsUsed(const AEvent: string): Boolean;
    /// <summary>The handler a form file gives one component.</summary>
    /// <param name="ARootId">The class of the form file.</param>
    /// <param name="AName">The component, any case.</param>
    /// <param name="AEvent">The event: OnPaint.</param>
    /// <returns>Symbol id; 0 when the file gives none.</returns>
    function FormHandler(ARootId: Int64; const AName, AEvent: string): Int64;
    /// <summary>The component an expression names.</summary>
    /// <param name="ARoutine">The routine the expression stands in.</param>
    /// <param name="ANode">The expression.</param>
    /// <param name="AOwnerId">The class that holds it.</param>
    /// <param name="AName">Its name.</param>
    /// <returns>False for a parameter, a unit variable, or what is only known at run time.</returns>
    function ComponentAt(ARoutine: TPathRoutine; const ANode: TTSNode; out AOwnerId: Int64; out AName: string): Boolean;
    /// <summary>Adds the handlers of Application.OnMessage and of the TApplicationEvents components.</summary>
    /// <param name="ABase">A link whose Via is the action: ProcessMessages; its confidence and remark are kept.</param>
    /// <param name="ALinks">Receives the links.</param>
    procedure AddMessageHandlers(const ABase: TFlowLink; ALinks: TList<TFlowLink>);
    /// <summary>Adds the links of a call through an event property or a procedural variable.</summary>
    /// <param name="ARoutine">The routine that calls.</param>
    /// <param name="ACall">The call; one that is bound to a project routine is not looked at.</param>
    /// <param name="ANode">Its place in the parse tree.</param>
    /// <param name="ABase">A link with Line, Col and Condition filled.</param>
    /// <param name="ALinks">Receives the links.</param>
    /// <returns>False when the call is something else.</returns>
    function TryLinks(ARoutine: TPathRoutine; const ACall: TPathCall; const ANode: TPathNode; const ABase: TFlowLink;
      ALinks: TList<TFlowLink>): Boolean;
  end;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , DRagLint.V210.Ast
  , DRagLint.V270.LiveCode
  , DRagLint.Query.Flow.Messages
  ;

const
  DOT = '.';
  VALUE_MARK = 'i:';
  MAX_HOPS = 4;
  DEFAULT_INTERVAL = 1000;         // TTimer.Interval
  P_ENABLED = 'Enabled';
  P_INTERVAL = 'Interval';
  P_ONTIMER = 'OnTimer';
  P_DATASET = 'DataSet';
  TIMER_PROPS: array[0..2] of string = (P_ENABLED, P_INTERVAL, P_ONTIMER);
  EVENT_PREFIX = 'On';
  FIELD_PREFIX = 'f';
  TIMER_SUFFIX = 'Timer';
  FIND_COMPONENT = 'FindComponent';
  WORD_CREATE = '.create';
  WORD_SELF = 'Self';
  WORD_NIL = 'nil';
  WORD_APPLICATION = 'Application';
  E_MESSAGE = 'OnMessage';
  APPLICATION_EVENTS: array[0..2] of string = ('TApplicationEvents', 'TJvAppEvents', 'TAppEvents');
  WORD_FALSE = 'False';
  QUOTE = '''';
  KIND_FORM = 'dfm-event';
  KEY_ROOT = '.';                  // '.onresize': an event of the form itself
  OP_AS = 'kAs';
  F_OPERATOR = 'operator';
  CALLABLE_KINDS: array[0..1] of string = ('field', 'property');
  SQL_BINDINGS =
    'SELECT e.kind, e.via_text, e.target_symbol_id, COALESCE(t.parent_id, 0), e.bind_file_id, e.bind_line, ' +
    'COALESCE((SELECT o.class_name FROM dfm_objects o WHERE o.file_id = e.bind_file_id ORDER BY o.ordinal LIMIT 1), ''''), ' +
    'COALESCE((SELECT o.name FROM dfm_objects o WHERE o.file_id = e.bind_file_id ORDER BY o.ordinal LIMIT 1), '''') ' +
    ', COALESCE((SELECT f.path FROM files f WHERE f.id = e.bind_file_id), '''') ' +
    'FROM indirect_edges e JOIN symbols t ON t.id = e.target_symbol_id WHERE e.via_text <> '''' ORDER BY e.id';
  SQL_SOURCES =
    'SELECT (SELECT r.class_name FROM dfm_objects r WHERE r.file_id = o.file_id ORDER BY r.ordinal LIMIT 1), o.name, p.value_text ' +
    'FROM dfm_properties p JOIN dfm_objects o ON o.file_id = p.file_id AND o.ordinal = p.object_ordinal WHERE p.name = ''DataSet''';
  FIELD_CLASS_END = 'Field';
  FIELD_CLASS = 'TField';
  P_FIELD_NAME = 'FieldName';
  E_DATA_CHANGE = 'OnDataChange';
  E_CALC_FIELDS = 'OnCalcFields';
  NOTE_AUTO_CALC = 'when AutoCalcFields is on';
  NOTE_FIELD = 'the field is only known at run time: %s';
  NOTE_DATASET = 'the dataset is only known at run time: %s';
  SQL_FIELDS =
    'SELECT (SELECT r.class_name FROM dfm_objects r WHERE r.file_id = o.file_id ORDER BY r.ordinal LIMIT 1), o.name, o.parent_name, p.value_text, o.class_name ' +
    'FROM dfm_properties p JOIN dfm_objects o ON o.file_id = p.file_id AND o.ordinal = p.object_ordinal ' +
    'WHERE p.name = ''FieldName'' AND o.class_name LIKE ''%Field''';
  SQL_ROOTS = 'SELECT class_name FROM dfm_objects WHERE ordinal = 0';
  SQL_FORM_TIMER =
    'SELECT (SELECT r.class_name FROM dfm_objects r WHERE r.file_id = o.file_id ORDER BY r.ordinal LIMIT 1), ' +
    'COALESCE(p.name, ''''), COALESCE(p.value_text, '''') FROM dfm_objects o LEFT JOIN dfm_properties p ON p.file_id = o.file_id AND ' +
    'p.object_ordinal = o.ordinal AND p.name IN (''Enabled'', ''Interval'') WHERE o.name = ''%s'' COLLATE NOCASE';

  NOTE_TIMER = 'the timer is only known at run time: %s';
  NOTE_NO_HANDLER = 'no %s handler in a form file or in code';
  NOTE_NO_FORM = 'the form file of %s is not in the index, and no %s handler in code';
  FORM_ENDS: array[0..2] of string = ('Form', 'Frame', 'DataModule');
  NOTE_FORM_ON = 'on in the form file: runs unless code switches it off';
  NOTE_FORM_STOPPED = 'on in the form file, but the form switches it off when it is made';
  E_CREATE = 'OnCreate';
  M_CREATE = 'Create';
  NOTE_ON = 'on in the form file';
  NOTE_FORM_OFF = 'off in the form file';
  NOTE_IN_CODE = 'assigned in code';
  VIA_FORM_TIMER = '%s / %s';
  NOTE_BY_NAME = 'candidate: a timer of this name';
  NOTE_BELOW = 'candidate: only in a form that descends from this one';
  NOTE_OFF = 'sets only the interval; the timer is off in the form file';
  NOTE_RESTART = 'sets only the interval: a running timer starts again';
  NOTE_WHEN = 'when %s';
  NOTE_INTERVAL = 'interval: %s';
  NOTE_STOPPED = 'the routine also switches it off';
  NOTE_ASSIGNED = 'candidate: assigned to %s in code';
  NOTE_SEVERAL = 'one of %d handlers assigned to it';
  NOTE_MORE = '%d more handlers';
  VIA_SOURCE = '%s / %s.%s';
  VIA_EVENT = '%s / %s';
  { the events of a dataset that do not begin with On }
  DATA_EVENTS: array[0..19] of string = ('BeforeOpen', 'AfterOpen', 'BeforeClose', 'AfterClose', 'BeforeInsert', 'AfterInsert', 'BeforeEdit',
    'AfterEdit', 'BeforePost', 'AfterPost', 'BeforeCancel', 'AfterCancel', 'BeforeDelete', 'AfterDelete', 'BeforeScroll', 'AfterScroll',
    'BeforeRefresh', 'AfterRefresh', 'BeforeExecute', 'AfterExecute');

constructor TFlowEvents.Create(AScope: TFlowScope);
begin
  inherited Create;
  FScope:= AScope;
  FPaths:= AScope.Paths;
  FConsts:= TConstReader.Create(FPaths.Ctx.Store, FPaths.Ctx.LibStore);
  FBindings:= TObjectDictionary<string, TList<TBinding>>.Create([doOwnsValues]);
  FEvents:= TObjectDictionary<string, TList<TBinding>>.Create([doOwnsValues]);
  FForms:= TDictionary<string, TArray<TFormRow>>.Create;
  FRoots:= TList<Int64>.Create;
  FNames:= TDictionary<string, Boolean>.Create;
  FStarts:= TList<TBinding>.Create;
  PathQuery(FPaths.Ctx, SQL_ROOTS,
    procedure(ARow: TArray<string>)
    begin
      FRoots.Add(FScope.TypeNamed(ARow[0], 0).ClassId);
    end);
  if FPaths.Ctx.Store.HasIndirectEdges then LoadBindings;
  LoadUnindexed;
  LoadSources;
end;

destructor TFlowEvents.Destroy;
begin
  FStarts.Free;
  FNames.Free;
  FRoots.Free;
  FForms.Free;
  FEvents.Free;
  FBindings.Free;
  FConsts.Free;
  inherited Destroy;
end;

class procedure TFlowEvents.Put(AMap: TObjectDictionary<string, TList<TBinding>>; const AKey: string; const ABinding: TBinding);
var
  LList: TList<TBinding>;
begin
  if not AMap.TryGetValue(AKey, LList) then
  begin
    LList:= TList<TBinding>.Create;
    AMap.Add(AKey, LList);
  end;
  LList.Add(ABinding);
end;

{ OnClick, AfterPost }
function IsEventName(const AName: string): Boolean;
begin
  Result:= StartsStr(EVENT_PREFIX, AName) or MatchText(AName, DATA_EVENTS);
end;

procedure TFlowEvents.LoadBindings;
begin
  PathQuery(FPaths.Ctx, SQL_BINDINGS,
    procedure(ARow: TArray<string>)
    var
      LBinding: TBinding;
    begin
      var LParts: TArray<string>:= LowerCase(ARow[1]).Split([DOT]);
      LBinding.IsForm:= ARow[0] = KIND_FORM;
      LBinding.TargetId:= StrToInt64(ARow[2]);
      LBinding.TargetClass:= StrToInt64(ARow[3]);
      LBinding.FileId:= StrToInt64(ARow[4]);
      LBinding.Line:= StrToInt(ARow[5]);
      LBinding.RootClass:= if LBinding.IsForm then FScope.TypeNamed(ARow[6], 0).ClassId else 0;
      FNames.AddOrSetValue(LParts[High(LParts)], True);
      var LWritten: TArray<string>:= ARow[1].Split([DOT]);
      LBinding.Event:= LWritten[High(LWritten)];
      LBinding.Component:= if Length(LWritten) > 1 then LWritten[High(LWritten) - 1] else '';
      LBinding.IsRoot:= LBinding.IsForm and SameText(LBinding.Component, ARow[7]);
      LBinding.Path:= ARow[8];
      if LBinding.IsForm or (LBinding.Component <> '') and IsEventName(LBinding.Event) then FStarts.Add(LBinding);
      if Length(LParts) > 1 then Put(FBindings, LParts[High(LParts) - 1] + DOT + LParts[High(LParts)], LBinding);
      if LBinding.IsForm and (Length(LParts) > 1) and SameText(LParts[High(LParts) - 1], ARow[7]) then Put(FBindings, KEY_ROOT + LParts[High(LParts)], LBinding);
      if not LBinding.IsForm then Put(FEvents, LParts[High(LParts)], LBinding);
    end);
end;

{ Forms without rows in the index: the handler is a method of the form class. }
procedure TFlowEvents.LoadUnindexed;
var
  LRoots: TArray<string>;
  LMember: TFlowMember;
  LBinding: TBinding;
begin
  FUnindexed:= ReadUnindexedForms(FPaths.Ctx, LRoots);
  for var LRoot: string in LRoots do FRoots.Add(FScope.TypeNamed(LRoot, 0).ClassId);
  for var LProp: TFlowFormProp in FUnindexed do
  begin
    LBinding:= Default(TBinding);
    LBinding.IsForm:= True;
    LBinding.RootClass:= FScope.TypeNamed(LProp.RootClass, 0).ClassId;
    if not IsEventName(LProp.Name) or
      not FScope.FindMember(LBinding.RootClass, LProp.Value, LMember) then Continue;
    FNames.AddOrSetValue(LowerCase(LProp.Name), True);
    LBinding.TargetId:= LMember.Id;
    LBinding.TargetClass:= LMember.ClassId;
    LBinding.Component:= LProp.ObjectName;
    LBinding.Event:= LProp.Name;
    LBinding.IsRoot:= SameText(LProp.ObjectName, LProp.RootName);
    FStarts.Add(LBinding);
    Put(FBindings, LowerCase(LProp.ObjectName + DOT + LProp.Name), LBinding);
    if SameText(LProp.ObjectName, LProp.RootName) then Put(FBindings, KEY_ROOT + LowerCase(LProp.Name), LBinding);
  end;
end;

procedure TFlowEvents.LoadSources;
var
  LRow: TSourceRow;
begin
  PathQuery(FPaths.Ctx, SQL_SOURCES,
    procedure(ARow: TArray<string>)
    begin
      LRow.ClassId:= FScope.TypeNamed(ARow[0], 0).ClassId;
      LRow.Name:= ARow[1];
      LRow.DataSet:= ARow[2];
      FSources:= FSources + [LRow];
    end);
  for var LProp: TFlowFormProp in FUnindexed do
    if SameText(LProp.Name, P_DATASET) then
    begin
      LRow.ClassId:= FScope.TypeNamed(LProp.RootClass, 0).ClassId;
      LRow.Name:= LProp.ObjectName;
      LRow.DataSet:= LProp.Value;
      FSources:= FSources + [LRow];
    end;
end;

function TFlowEvents.NameOf(ARoutineId: Int64): string;
var
  LRoutine: TPathRoutine;
begin
  Result:= if FPaths.Find(ARoutineId, LRoutine) then LRoutine.Name else FPaths.Ctx.Store.GetSymbolById(ARoutineId).QualifiedName;
end;

function TFlowEvents.ValueOf(ARoutine: TPathRoutine; const ANode: TTSNode; out AValue: Int64): Boolean;
var
  LText: string;
begin
  AValue:= 0;
  Result:= FConsts.TryValue(FScope.Text(ARoutine, ANode), FScope.FileIdOf(ARoutine), '', LText) and LText.StartsWith(VALUE_MARK) and
    TryStrToInt64(LText.Substring(Length(VALUE_MARK)), AValue);
end;

function TFlowEvents.PartOfName(ARoutine: TPathRoutine; const ANode: TTSNode; const AName: string; AHops: Integer): TPart;
var
  LLocal: TFlowLocal;
  LMember: TFlowMember;
  LValue: TTSNode;
begin
  Result:= Default(TPart);
  Result.Shown:= AName;
  Result.Name:= AName;
  Result.Sure:= True;
  for var LEntity: TTSNode in FScope.WithsAround(ARoutine, ANode) do
  begin
    var LType: TFlowType:= FScope.TypeOf(ARoutine, LEntity);
    if not FScope.FindMember(LType.ClassId, AName, LMember) then Continue;
    Result.Known:= True;
    Result.OwnerId:= LType.ClassId;
    Result.TypeName:= LMember.TypeName;
    Exit;
  end;
  if FScope.FindLocal(ARoutine, AName, LLocal) then
  begin
    Result.TypeName:= LLocal.TypeName;
    Result.Name:= '';
    if LLocal.IsParam or (LLocal.RoutineId <> ARoutine.Id) or not FScope.OnlyValue(ARoutine, AName, LValue) then Exit;
    if LowerCase(FScope.Text(ARoutine, LValue)).Contains(WORD_CREATE) then
    begin
      Result.Known:= True;
      Result.Name:= AName;
      Result.CreatedHere:= True;
      Exit;
    end;
    var LType: string:= LLocal.TypeName;
    Result:= PartOf(ARoutine, LValue, AHops + 1);
    Result.Sure:= False;
    Result.Shown:= AName;
    if Result.TypeName = '' then Result.TypeName:= LType;
    Exit;
  end;
  var LSelf: Int64:= FScope.ClassOf(ARoutine.Id);
  Result.Known:= FScope.FindMember(LSelf, AName, LMember);
  if Result.Known then
  begin
    Result.OwnerId:= LSelf;
    Result.TypeName:= LMember.TypeName;
    Result.CreatedHere:= FScope.OnlyValue(ARoutine, AName, LValue) and LowerCase(FScope.Text(ARoutine, LValue)).Contains(WORD_CREATE);
  end
  else if FScope.IsGlobal(AName) then
  begin
    Result.Known:= True;
    Result.TypeName:= FScope.TypeOf(ARoutine, ANode).Name;
  end;
end;

{ The component an expression names. An unknown one keeps its name when the text has one: FindComponent('Timer1'). }
function TFlowEvents.PartOf(ARoutine: TPathRoutine; const ANode: TTSNode; AHops: Integer): TPart;  // dl:ok too-many-exit-points@a8b2 -- REVIEWED 2026-12-25 FLOW28: each exit is one case of the lookup
var
  LMember: TFlowMember;
begin
  Result:= Default(TPart);
  var LNode: TTSNode:= V210Unwrap(ANode);
  if LNode.IsNull or (AHops > MAX_HOPS) then Exit;
  Result.Shown:= FScope.Text(ARoutine, LNode);
  Result.Sure:= True;
  var LKind: string:= LNode.NodeType;
  if LKind = V210_IDENT then Exit(PartOfName(ARoutine, LNode, Result.Shown, AHops));
  if LKind = V210_DOT then
  begin
    var LLeft: TTSNode:= LNode.ChildByField(V210_F_LHS);
    Result.Name:= FScope.Text(ARoutine, LNode.ChildByField(V210_F_RHS));
    var LType: TFlowType:= FScope.TypeOf(ARoutine, LLeft);
    if FScope.FindMember(LType.ClassId, Result.Name, LMember) then
    begin
      Result.Known:= True;
      Result.OwnerId:= LType.ClassId;
      Result.TypeName:= LMember.TypeName;
    end
    else if FScope.TypeOf(ARoutine, LNode).Known then
    begin
      { Unit1.Timer }
      Result.Known:= True;
      Result.TypeName:= FScope.TypeOf(ARoutine, LNode).Name;
    end;
    Exit;
  end;
  var LInner: TTSNode:= Default(TTSNode);
  var LCast: string:= '';
  if LKind = V210_CALL then
  begin
    LCast:= FScope.Text(ARoutine, LNode.ChildByField(V210_F_ENTITY));
    var LArgs: TArray<TTSNode>:= V210Args(LNode);
    if Length(LArgs) <> 1 then Exit;
    LInner:= LArgs[0];
    if SameText(LCast, FIND_COMPONENT) or EndsText(DOT + FIND_COMPONENT, LCast) then
    begin
      var LText: string:= FScope.Text(ARoutine, LInner);
      if LText.StartsWith(QUOTE) then Result.Name:= LText.DeQuotedString;
      Exit;
    end;
  end
  else if (LKind = V210_BINARY) and (LNode.ChildByField(F_OPERATOR).NodeType = OP_AS) then
  begin
    LCast:= FScope.Text(ARoutine, LNode.ChildByField(V210_F_RHS));
    LInner:= LNode.ChildByField(V210_F_LHS);
  end;
  if LInner.IsNull then Exit;
  var LShown: string:= Result.Shown;
  Result:= PartOf(ARoutine, LInner, AHops + 1);
  Result.Shown:= LShown;
  Result.TypeName:= LCast;
end;

function TFlowEvents.FormTimer(const APart: TPart): TFormTimer;
var
  LRows: TArray<TFormRow>;
  LHasEnabled, LHasInterval: Boolean;
begin
  Result.Found:= False;
  Result.Enabled:= True;
  Result.Interval:= DEFAULT_INTERVAL;
  if APart.OwnerId = 0 then Exit;
  var LKey: string:= LowerCase(APart.Name);
  if not FForms.TryGetValue(LKey, LRows) then
  begin
    PathQuery(FPaths.Ctx, Format(SQL_FORM_TIMER, [LKey]),
      procedure(ARow: TArray<string>)
      var
        LRow: TFormRow;
      begin
        LRow.ClassId:= FScope.TypeNamed(ARow[0], 0).ClassId;
        LRow.Prop:= ARow[1];
        LRow.Value:= ARow[2];
        LRows:= LRows + [LRow];
      end);
    for var LProp: TFlowFormProp in FUnindexed do
      if SameText(LProp.ObjectName, LKey) then
      begin
        var LRow: TFormRow;
        LRow.ClassId:= FScope.TypeNamed(LProp.RootClass, 0).ClassId;
        LRow.Prop:= LProp.Name;
        LRow.Value:= LProp.Value;
        LRows:= LRows + [LRow];
      end;
    FForms.Add(LKey, LRows);
  end;
  LHasEnabled:= False;
  LHasInterval:= False;
  { an inherited form file only holds what differs }
  for var LClass: Int64 in FScope.ChainOf(APart.OwnerId) do
    for var LRow: TFormRow in LRows do
    begin
      if LRow.ClassId <> LClass then Continue;
      Result.Found:= True;
      if SameText(LRow.Prop, P_ENABLED) and not LHasEnabled then
      begin
        LHasEnabled:= True;
        Result.Enabled:= not SameText(LRow.Value, WORD_FALSE);
      end
      else if SameText(LRow.Prop, P_INTERVAL) and not LHasInterval then
      begin
        LHasInterval:= True;
        Result.Interval:= StrToInt64Def(LRow.Value, DEFAULT_INTERVAL);
      end;
    end;
end;

function TFlowEvents.FormOrigin(const ABinding: TBinding): TFlowOrigin;
begin
  Result:= Default(TFlowOrigin);
  Result.Kind:= if SameText(ABinding.Event, P_ONTIMER) then fkTimer else fkEvent;
  var LClass: string:= FScope.ClassName(if ABinding.IsForm then ABinding.RootClass else ABinding.TargetClass);
  Result.Name:= (if LClass = '' then '' else LClass + DOT) + (if ABinding.IsRoot then '' else ABinding.Component + DOT) + ABinding.Event;
  Result.HandlerId:= ABinding.TargetId;
  Result.Path:= ABinding.Path;
  Result.Line:= ABinding.Line;
  Result.DelayMs:= FLOW_NO_DELAY;
  if not ABinding.IsForm then Result.Note:= NOTE_IN_CODE;
  if not ABinding.IsForm or (Result.Kind <> fkTimer) then Exit;
  var LPart: TPart:= Default(TPart);
  LPart.OwnerId:= ABinding.RootClass;
  LPart.Name:= ABinding.Component;
  var LTimer: TFormTimer:= FormTimer(LPart);
  if not LTimer.Found then Exit;
  Result.DelayMs:= LTimer.Interval;
  Result.Note:= if LTimer.Enabled and (LTimer.Interval > 0) then NOTE_ON else NOTE_FORM_OFF;
end;

{ The constructor of the form or its OnCreate handler switches the timer off and not on again. }
function TFlowEvents.IsStoppedAtCreate(AClassId: Int64; const AComponent: string): Boolean;
var
  LMember: TFlowMember;
  LRoutine: TPathRoutine;
  LList: TList<TBinding>;
begin
  Result:= False;
  var LIds: TArray<Int64>:= nil;
  if FScope.FindMember(AClassId, M_CREATE, LMember) then LIds:= [LMember.Id];
  if FBindings.TryGetValue(KEY_ROOT + LowerCase(E_CREATE), LList) then
    for var LBinding: TBinding in LList do
      if FScope.DescendsFrom(AClassId, LBinding.RootClass) then LIds:= LIds + [LBinding.TargetId];
  for var LId: Int64 in LIds do
  begin
    if not FPaths.Find(LId, LRoutine) then Continue;
    var LUses: TObjectList<TTimerUse>:= UsesOf(LRoutine);
    try
      for var LUse: TTimerUse in LUses do
        if SameText(LUse.Part.Name, AComponent) then
        begin
          if LUse.Starts then Exit(False);
          Result:= Result or LUse.Stops;
        end;
    finally
      LUses.Free;
    end;
  end;
end;

procedure TFlowEvents.AddFormTimers(AClassId: Int64; const ABase: TFlowLink; ALinks: TList<TFlowLink>);
begin
  var LSeen: TArray<string>:= nil;
  { an inherited form file only holds what differs: the nearest class wins }
  for var LClass: Int64 in FScope.ChainOf(AClassId) do
    for var LBinding: TBinding in FStarts do
    begin
      if not LBinding.IsForm or (LBinding.RootClass <> LClass) or not SameText(LBinding.Event, P_ONTIMER) or MatchText(LBinding.Component, LSeen) then Continue;
      LSeen:= LSeen + [LBinding.Component];
      var LPart: TPart:= Default(TPart);
      LPart.OwnerId:= AClassId;
      LPart.Name:= LBinding.Component;
      var LTimer: TFormTimer:= FormTimer(LPart);
      if not LTimer.Found or not LTimer.Enabled or (LTimer.Interval <= 0) then Continue;
      var LLink: TFlowLink:= ABase;
      LLink.Kind:= fkTimer;
      LLink.Time:= ftDelayed;
      LLink.Via:= Format(VIA_FORM_TIMER, [ABase.Via, LBinding.Component]);
      LLink.DelayMs:= LTimer.Interval;
      if IsStoppedAtCreate(AClassId, LBinding.Component) then AddList(LLink, [LBinding.TargetId], fcLow, NOTE_FORM_STOPPED, ALinks)
      else AddList(LLink, [LBinding.TargetId], fcMedium, NOTE_FORM_ON, ALinks);
    end;
end;

function TFlowEvents.OriginsOf(AHandlerId: Int64): TArray<TFlowOrigin>;
begin
  Result:= nil;
  for var LBinding: TBinding in FStarts do
    if LBinding.TargetId = AHandlerId then Result:= Result + [FormOrigin(LBinding)];
end;

function TFlowEvents.OriginsNamed(const AName: string): TArray<TFlowOrigin>;
begin
  Result:= nil;
  for var LBinding: TBinding in FStarts do
  begin
    var LClassId: Int64:= if LBinding.IsForm then LBinding.RootClass else LBinding.TargetClass;
    var LClass: string:= if LClassId = 0 then '' else FPaths.Ctx.Store.GetSymbolById(LClassId).QualifiedName + DOT;
    var LComponent: string:= DOT + LClass + LBinding.Component;
    var LIsNamed: Boolean:= EndsText(DOT + AName, LComponent) or EndsText(DOT + AName, LComponent + DOT + LBinding.Event) or
      LBinding.IsRoot and EndsText(DOT + AName, DOT + LClass + LBinding.Event);
    { an event alone names nothing }
    if LIsNamed and not SameText(AName, LBinding.Event) then Result:= Result + [FormOrigin(LBinding)];
  end;
end;

{ Whether an assignment in code is about this component. }
function TFlowEvents.Related(const APart: TPart; const ABinding: TBinding; ARoutine: TPathRoutine): Boolean;
begin
  if ABinding.IsForm then Exit(False);
  if APart.OwnerId <> 0 then
    Exit(FScope.DescendsFrom(ABinding.TargetClass, APart.OwnerId) or FScope.DescendsFrom(APart.OwnerId, ABinding.TargetClass));
  if not APart.CreatedHere then Exit(True);
  var LBody: TTSNode:= FPaths.Body(ARoutine);
  Result:= (ABinding.FileId = FScope.FileIdOf(ARoutine)) and (ABinding.Line > Integer(LBody.StartPoint.Row)) and
    (ABinding.Line <= Integer(LBody.EndPoint.Row) + 1);
end;

procedure TFlowEvents.AddList(const ABase: TFlowLink; const AIds: TArray<Int64>; AConfidence: TFlowConfidence; const ANote: string;
  ALinks: TList<TFlowLink>);
begin
  var LLink: TFlowLink:= ABase;
  LLink.Confidence:= AConfidence;
  if ANote <> '' then LLink.Note:= ANote;
  for var I: Integer:= 0 to High(AIds) do
  begin
    LLink.TargetId:= AIds[I];
    LLink.Target:= NameOf(AIds[I]);
    if I = FLOW_MAX_CANDIDATES then
    begin
      LLink.TargetId:= 0;
      LLink.Target:= '';
      LLink.Confidence:= fcUnknown;
      LLink.IsRest:= True;
      LLink.Note:= Format(NOTE_MORE, [Length(AIds) - FLOW_MAX_CANDIDATES]);
    end;
    ALinks.Add(LLink);
    if LLink.TargetId = 0 then Exit;
  end;
end;

{ "There is no handler" is only true when the form file was read. }
function TFlowEvents.MissingNote(const APart: TPart; const AEvent: string): string;
begin
  Result:= Format(NOTE_NO_HANDLER, [AEvent]);
  var LChain: TArray<Int64>:= FScope.ChainOf(APart.OwnerId);
  if LChain = nil then Exit;
  for var LClass: Int64 in LChain do
    if FRoots.Contains(LClass) then Exit;
  for var LEnd: string in FORM_ENDS do
    if EndsText(LEnd, FScope.OutsideOf(APart.OwnerId)) then Result:= Format(NOTE_NO_FORM, [FScope.ClassName(APart.OwnerId), AEvent]);
end;

function TFlowEvents.AddKnown(ARoutine: TPathRoutine; const APart: TPart; const AEvent: string; const ABase: TFlowLink;
  ALinks: TList<TFlowLink>): Boolean;
var
  LList: TList<TBinding>;
begin
  var LMain, LBelow: TArray<Int64>;
  LMain:= nil;
  LBelow:= nil;
  if (APart.Name <> '') and FBindings.TryGetValue(LowerCase(APart.Name + DOT + AEvent), LList) then
  begin
    { the form file of the class itself, else of the nearest ancestor }
    for var LClass: Int64 in FScope.ChainOf(APart.OwnerId) do
    begin
      if LMain = nil then
        for var LBinding: TBinding in LList do
          if LBinding.IsForm and (LBinding.RootClass = LClass) then LMain:= [LBinding.TargetId];
    end;
    for var LBinding: TBinding in LList do
      if Related(APart, LBinding, ARoutine) then
      begin
        if not TArray.Contains<Int64>(LMain, LBinding.TargetId) then LMain:= LMain + [LBinding.TargetId];
      end
      else if LBinding.IsForm and (APart.OwnerId <> 0) and (LBinding.RootClass <> APart.OwnerId) and
        FScope.DescendsFrom(LBinding.RootClass, APart.OwnerId) and not TArray.Contains<Int64>(LBelow, LBinding.TargetId) then
        LBelow:= LBelow + [LBinding.TargetId];
  end;
  if Length(LMain) = 1 then
    AddList(ABase, LMain, if APart.Sure and (ABase.Confidence = fcHigh) then fcHigh else if ABase.Confidence = fcLow then fcLow else fcMedium, '', ALinks)
  else AddList(ABase, LMain, if ABase.Confidence = fcLow then fcLow else fcMedium, Format(NOTE_SEVERAL, [Length(LMain)]), ALinks);
  AddList(ABase, LBelow, fcLow, NOTE_BELOW, ALinks);
  Result:= (LMain <> nil) or (LBelow <> nil);
end;

procedure TFlowEvents.AddHandlers(ARoutine: TPathRoutine; const APart: TPart; const AEvent: string; const ABase: TFlowLink;
  ALinks: TList<TFlowLink>);
begin
  if AddKnown(ARoutine, APart, AEvent, ABase, ALinks) then Exit;
  var LLink: TFlowLink:= ABase;
  LLink.Confidence:= fcUnknown;
  LLink.Note:= MissingNote(APart, AEvent);
  ALinks.Add(LLink);
end;

function TFlowEvents.IsUsed(const AEvent: string): Boolean;
begin
  Result:= FNames.ContainsKey(LowerCase(AEvent));
end;

function TFlowEvents.AddEvent(ARoutine: TPathRoutine; const AComponent: TTSNode; const AEvent: string; const ABase: TFlowLink;
  ALinks: TList<TFlowLink>): TFlowEventFound;
begin
  var LPart: TPart:= PartOf(ARoutine, AComponent, 0);
  if not LPart.Known then Exit(feUnknown);
  Result:= if AddKnown(ARoutine, LPart, AEvent, ABase, ALinks) then feAdded else feNone;
end;

function TFlowEvents.AddFormEvent(AClassId: Int64; const AEvent: string; AIsExact: Boolean; const ABase: TFlowLink;
  ALinks: TList<TFlowLink>): Boolean;
var
  LList: TList<TBinding>;
begin
  Result:= False;
  if not FBindings.TryGetValue(KEY_ROOT + LowerCase(AEvent), LList) then Exit;
  { an inherited form file only holds what differs: the nearest class wins }
  for var LClass: Int64 in FScope.ChainOf(AClassId) do
    for var LBinding: TBinding in LList do
      if not Result and (LBinding.RootClass = LClass) then
      begin
        AddList(ABase, [LBinding.TargetId], ABase.Confidence, '', ALinks);
        Result:= True;
      end;
  if AIsExact then Exit;
  var LBelow: TArray<Int64>:= nil;
  for var LBinding: TBinding in LList do
    if (LBinding.RootClass <> AClassId) and FScope.DescendsFrom(LBinding.RootClass, AClassId) and not TArray.Contains<Int64>(LBelow, LBinding.TargetId) then
      LBelow:= LBelow + [LBinding.TargetId];
  AddList(ABase, LBelow, fcLow, NOTE_BELOW, ALinks);
end;

{ `DataSet = qryOrders` in the form file of the dataset, `DataSet = dmData.qryOrders` in another one. }
procedure TFlowEvents.AddSourceEvents(ARoutine: TPathRoutine; const ADataSet: TTSNode; const AEvent: string; const ABase: TFlowLink;
  ALinks: TList<TFlowLink>);
begin
  AddSources(PartOf(ARoutine, ADataSet, 0), AEvent, ABase, ALinks);
end;

procedure TFlowEvents.AddSources(const APart: TPart; const AEvent: string; const ABase: TFlowLink; ALinks: TList<TFlowLink>);
var
  LList: TList<TBinding>;
begin
  if not APart.Known or (APart.OwnerId = 0) then Exit;
  for var LSource: TSourceRow in FSources do
  begin
    var LDot: Integer:= LSource.DataSet.LastIndexOf(DOT);
    if not SameText(LSource.DataSet.Substring(LDot + 1), APart.Name) then Continue;
    var LOwner: Int64:= if LDot < 0 then LSource.ClassId else FScope.GlobalClass(LSource.DataSet.Substring(0, LDot));
    if not (FScope.DescendsFrom(APart.OwnerId, LOwner) or FScope.DescendsFrom(LOwner, APart.OwnerId)) then Continue;
    if not FBindings.TryGetValue(LowerCase(LSource.Name + DOT + AEvent), LList) then Continue;
    var LLink: TFlowLink:= ABase;
    LLink.Via:= Format(VIA_SOURCE, [ABase.Via, LSource.Name, AEvent]);
    for var LBinding: TBinding in LList do
      if LBinding.RootClass = LSource.ClassId then AddList(LLink, [LBinding.TargetId], LLink.Confidence, '', ALinks);
  end;
end;

procedure TFlowEvents.LoadFields;
var
  LRow: TFieldRow;
begin
  if FHasFields then Exit;
  FHasFields:= True;
  PathQuery(FPaths.Ctx, SQL_FIELDS,
    procedure(ARow: TArray<string>)
    begin
      LRow.ClassId:= FScope.TypeNamed(ARow[0], 0).ClassId;
      LRow.Name:= ARow[1];
      LRow.DataSet:= ARow[2];
      LRow.FieldName:= ARow[3];
      LRow.ClassName:= ARow[4];
      FFields:= FFields + [LRow];
    end);
  for var LProp: TFlowFormProp in FUnindexed do
    if SameText(LProp.Name, P_FIELD_NAME) and EndsText(FIELD_CLASS_END, LProp.ClassName) then
    begin
      LRow.ClassId:= FScope.TypeNamed(LProp.RootClass, 0).ClassId;
      LRow.Name:= LProp.ObjectName;
      LRow.DataSet:= LProp.ParentName;
      LRow.FieldName:= LProp.Value;
      LRow.ClassName:= LProp.ClassName;
      FFields:= FFields + [LRow];
    end;
end;

{ The handler the form file gives a field; 0 = none. }
function TFlowEvents.HandlerOf(const ARow: TFieldRow; const AEvent: string): Int64;
var
  LList: TList<TBinding>;
begin
  Result:= 0;
  if not FBindings.TryGetValue(LowerCase(ARow.Name + DOT + AEvent), LList) then Exit;
  for var LBinding: TBinding in LList do
    if LBinding.IsForm and (LBinding.RootClass = ARow.ClassId) then Exit(LBinding.TargetId);
end;

function TFlowEvents.FormHandler(ARootId: Int64; const AName, AEvent: string): Int64;
var
  LRow: TFieldRow;
begin
  LRow.ClassId:= ARootId;
  LRow.Name:= AName;
  Result:= HandlerOf(LRow, AEvent);
end;

function TFlowEvents.ComponentAt(ARoutine: TPathRoutine; const ANode: TTSNode; out AOwnerId: Int64; out AName: string): Boolean;
begin
  var LPart: TPart:= PartOf(ARoutine, ANode, 0);
  AOwnerId:= LPart.OwnerId;
  AName:= LPart.Name;
  Result:= LPart.Known and (AOwnerId <> 0) and (AName <> '');
end;

{ Other components have an OnMessage too (sockets, queues): only the application and TApplicationEvents count. }
procedure TFlowEvents.AddMessageHandlers(const ABase: TFlowLink; ALinks: TList<TFlowLink>);
var
  LMember: TFlowMember;
begin
  if not IsUsed(E_MESSAGE) then Exit;
  var LKeys: TArray<string>:= nil;
  for var LKey: string in FBindings.Keys do
    if LKey.EndsWith(DOT + LowerCase(E_MESSAGE)) then LKeys:= LKeys + [LKey];
  TArray.Sort<string>(LKeys);
  for var LKey: string in LKeys do
  begin
    var LName: string:= LKey.Substring(0, LKey.IndexOf(DOT));
    var LIds: TArray<Int64>:= nil;
    for var LBinding: TBinding in FBindings[LKey] do
    begin
      var LIsApplication: Boolean:= not LBinding.IsForm and SameText(LName, WORD_APPLICATION);
      if not LIsApplication and not (FScope.FindMember(if LBinding.IsForm then LBinding.RootClass else LBinding.TargetClass, LName, LMember) and
        MatchText(LMember.TypeName, APPLICATION_EVENTS)) then Continue;
      { the keys are in lower case }
      LName:= if LIsApplication then WORD_APPLICATION else LMember.Name;
      if not TArray.Contains<Int64>(LIds, LBinding.TargetId) then LIds:= LIds + [LBinding.TargetId];
    end;
    var LLink: TFlowLink:= ABase;
    LLink.Via:= Format(VIA_SOURCE, [ABase.Via, LName, E_MESSAGE]);
    AddList(LLink, LIds, ABase.Confidence, '', ALinks);
  end;
end;

{ TOvcSimpleField ends with Field as well, but is an edit control: a class counts when a form file has a field of it. }
function TFlowEvents.IsFieldClass(const ATypeName: string): Boolean;
begin
  Result:= SameText(ATypeName, FIELD_CLASS);
  for var LRow: TFieldRow in FFields do
    if SameText(LRow.ClassName, ATypeName) then Exit(True);
end;

{ The routine is OnCalcFields of the dataset: in that state a field value raises no event. }
function TFlowEvents.IsCalculating(const ADataSet: TPart; ARoutineId: Int64): Boolean;
var
  LList: TList<TBinding>;
begin
  Result:= False;
  if not FBindings.TryGetValue(LowerCase(ADataSet.Name + DOT + E_CALC_FIELDS), LList) then Exit;
  for var LBinding: TBinding in LList do
    if LBinding.TargetId = ARoutineId then Exit(True);
end;

{ Whether a component named AName in the form of a field row is this one. }
function TFlowEvents.HoldsRow(const APart: TPart; const ARow: TFieldRow; const AName: string): Boolean;
begin
  Result:= SameText(APart.Name, AName) and (FScope.DescendsFrom(APart.OwnerId, ARow.ClassId) or FScope.DescendsFrom(ARow.ClassId, APart.OwnerId));
end;

{ qryItemsAmount.AsFloat }
function TFlowEvents.AddComponentField(ARoutine: TPathRoutine; const AField: TTSNode; const AEvents: TArray<string>; const ABase: TFlowLink;
  ALinks: TList<TFlowLink>; out ADataSet: TPart): TFlowEventFound;
begin
  ADataSet:= Default(TPart);
  Result:= feNone;
  var LPart: TPart:= PartOf(ARoutine, AField, 0);
  if not IsFieldClass(LPart.TypeName) then Exit;
  if LPart.Known then
  begin
    for var LEvent: string in AEvents do
    begin
      var LLink: TFlowLink:= ABase;
      LLink.Via:= Format(VIA_EVENT, [ABase.Via, LEvent]);
      if AddKnown(ARoutine, LPart, LEvent, LLink, ALinks) then Result:= feAdded;
    end;
    for var LRow: TFieldRow in FFields do
      if HoldsRow(LPart, LRow, LRow.Name) then
      begin
        ADataSet:= LPart;
        ADataSet.Name:= LRow.DataSet;
        Exit;
      end;
    Exit;
  end;
  for var LRow: TFieldRow in FFields do
    for var LEvent: string in AEvents do
      if HandlerOf(LRow, LEvent) <> 0 then
      begin
        var LLink: TFlowLink:= ABase;
        LLink.Confidence:= fcUnknown;
        LLink.Note:= Format(NOTE_FIELD, [LPart.Shown]);
        ALinks.Add(LLink);
        Exit(feUnknown);
      end;
end;

{ qryItems.FieldByName('Amount') }
function TFlowEvents.AddNamedField(ARoutine: TPathRoutine; const AField: TFlowFieldRef; const AEvents: TArray<string>; const ABase: TFlowLink;
  ALinks: TList<TFlowLink>; out ADataSet: TPart): TFlowEventFound;
begin
  ADataSet:= PartOf(ARoutine, AField.DataSet, 0);
  Result:= feNone;
  for var LEvent: string in AEvents do
    for var LRow: TFieldRow in FFields do
    begin
      if ADataSet.Known and not HoldsRow(ADataSet, LRow, LRow.DataSet) or
        (AField.FieldName <> '') and not SameText(LRow.FieldName, AField.FieldName) then Continue;
      var LHandler: Int64:= HandlerOf(LRow, LEvent);
      if LHandler = 0 then Continue;
      var LLink: TFlowLink:= ABase;
      if ADataSet.Known and (AField.FieldName <> '') then
      begin
        LLink.Via:= Format(VIA_EVENT, [ABase.Via, LEvent]);
        AddList(LLink, [LHandler], if ADataSet.Sure then ABase.Confidence else fcMedium, ABase.Note, ALinks);
        Result:= feAdded;
        Break;
      end;
      LLink.Confidence:= fcUnknown;
      LLink.Note:= if ADataSet.Known then Format(NOTE_FIELD, [AField.Shown]) else Format(NOTE_DATASET, [ADataSet.Shown]);
      ALinks.Add(LLink);
      Exit(feUnknown);
    end;
end;

function TFlowEvents.AddFieldEvents(ARoutine: TPathRoutine; const AField: TFlowFieldRef; const AEvents: TArray<string>; AIsWrite: Boolean;
  const ABase: TFlowLink; ALinks: TList<TFlowLink>): TFlowEventFound;
var
  LDataSet: TPart;
begin
  LoadFields;
  var LCount: Integer:= ALinks.Count;
  Result:= if AField.DataSet.IsNull then AddComponentField(ARoutine, AField.Component, AEvents, ABase, ALinks, LDataSet)
    else AddNamedField(ARoutine, AField, AEvents, ABase, ALinks, LDataSet);
  if not AIsWrite or not LDataSet.Known then Exit;
  if IsCalculating(LDataSet, ARoutine.Id) then
  begin
    ALinks.DeleteRange(LCount, ALinks.Count - LCount);
    Exit(feNone);
  end;
  var LLink: TFlowLink:= ABase;
  LLink.Via:= Format(VIA_EVENT, [ABase.Via, E_CALC_FIELDS]);
  LLink.Confidence:= fcMedium;
  LLink.Note:= NOTE_AUTO_CALC;
  AddKnown(ARoutine, LDataSet, E_CALC_FIELDS, LLink, ALinks);
  AddSources(LDataSet, E_DATA_CHANGE, ABase, ALinks);
end;

function TFlowEvents.IsTimer(ARoutine: TPathRoutine; const APart: TPart): Boolean;
var
  LList: TList<TBinding>;
begin
  var LType: TFlowType:= FScope.TypeNamed(APart.TypeName, FScope.FileIdOf(ARoutine));
  Result:= EndsText(TIMER_SUFFIX, LType.Name) or (LType.ClassId <> 0) and EndsText(TIMER_SUFFIX, FScope.OutsideOf(LType.ClassId));
  if Result or not FBindings.TryGetValue(LowerCase(APart.Name + DOT + P_ONTIMER), LList) then Exit;
  { TRxClock and the like, or an object of unknown type with a name that only timers have }
  if not APart.Known then Exit(True);
  for var LBinding: TBinding in LList do
    if LBinding.IsForm and (FScope.DescendsFrom(APart.OwnerId, LBinding.RootClass) or FScope.DescendsFrom(LBinding.RootClass, APart.OwnerId)) then
      Exit(True);
end;

{ The timer an assignment is about. }
function TFlowEvents.TimerAt(ARoutine: TPathRoutine; const ALeft: TTSNode; out AProperty: string; out APart: TPart): Boolean;  // dl:ok too-many-exit-points@2728 -- REVIEWED 2026-12-25 FLOW28: each exit is one case of the lookup
begin
  APart:= Default(TPart);
  AProperty:= '';
  Result:= False;
  var LLeft: TTSNode:= V210Unwrap(ALeft);
  if LLeft.IsNull then Exit;
  if LLeft.NodeType = V210_DOT then
  begin
    AProperty:= FScope.Text(ARoutine, LLeft.ChildByField(V210_F_RHS));
    if not MatchText(AProperty, TIMER_PROPS) then Exit;
    APart:= PartOf(ARoutine, LLeft.ChildByField(V210_F_LHS), 0);
    Exit(IsTimer(ARoutine, APart));
  end;
  if LLeft.NodeType <> V210_IDENT then Exit;
  AProperty:= FScope.Text(ARoutine, LLeft);
  if not MatchText(AProperty, TIMER_PROPS) then Exit;
  { `with Timer1 do Enabled:= True`: the innermost object that is a timer; a control inside it takes Enabled first }
  for var LEntity: TTSNode in FScope.WithsAround(ARoutine, LLeft) do
  begin
    APart:= PartOf(ARoutine, LEntity, 0);
    if IsTimer(ARoutine, APart) then Exit(True);
    if SameText(AProperty, P_ENABLED) then Exit;
  end;
end;

procedure TFlowEvents.Take(ARoutine: TPathRoutine; AUse: TTimerUse; const AProperty: string; const AAssign: TTSNode);
var
  LMs: Int64;
  LMember: TFlowMember;
begin
  var LValue: TTSNode:= AAssign.ChildByField(V210_F_RHS);
  var LText: string:= FScope.Text(ARoutine, LValue);
  if SameText(AProperty, P_ENABLED) then
    case FPaths.Live.Truth(ARoutine.Path, FPaths.SourceOf(ARoutine), LValue) of
      ptNever: AUse.Stops:= True;
      ptAlways:
      begin
        if not AUse.Starts or (AUse.OnlyWhen <> '') then AUse.First:= AAssign;
        AUse.Starts:= True;
        AUse.OnlyWhen:= '';
      end;
    else
      if not AUse.Starts then
      begin
        AUse.First:= AAssign;
        AUse.OnlyWhen:= LText;
      end;
      AUse.Starts:= True;
    end
  else if SameText(AProperty, P_INTERVAL) then
  begin
    if AUse.First.IsNull then AUse.First:= AAssign;
    AUse.HasInterval:= True;
    AUse.IntervalMs:= FLOW_NO_DELAY;
    if ValueOf(ARoutine, LValue, LMs) then AUse.IntervalMs:= LMs;
    if not MatchText(LText, AUse.Intervals) then AUse.Intervals:= AUse.Intervals + [LText];
  end
  else
  begin
    if AUse.First.IsNull then AUse.First:= AAssign;
    AUse.HasHandler:= not SameText(LText, WORD_NIL);
    AUse.Handler:= 0;
    var LName: TTSNode:= V210Leaf(LValue);
    if LName.IsNull then Exit;
    var LOwner: Int64:= FScope.ClassOf(ARoutine.Id);
    if V210Unwrap(LValue).NodeType = V210_DOT then
      LOwner:= FScope.TypeOf(ARoutine, V210Unwrap(LValue).ChildByField(V210_F_LHS)).ClassId;
    if FScope.FindMember(LOwner, FScope.Text(ARoutine, LName), LMember) then AUse.Handler:= LMember.Id;
  end;
end;

procedure TFlowEvents.AddTimer(ARoutine: TPathRoutine; AUse: TTimerUse; const ABase: TFlowBase; ALinks: TList<TFlowLink>);
var
  LList: TList<TBinding>;
begin
  var LForm: TFormTimer:= FormTimer(AUse.Part);
  { an interval of 0 switches a timer off; without a start only an interval or a handler of a timer that is on does something }
  if AUse.HasInterval and (AUse.IntervalMs = 0) then Exit;
  if not AUse.Starts and (AUse.Stops or not (AUse.HasInterval or AUse.HasHandler and AUse.Part.CreatedHere)) then Exit;
  var LLink: TFlowLink:= ABase(fkTimer, AUse.First);
  LLink.Time:= ftDelayed;
  LLink.Via:= AUse.Part.Shown;
  if Length(AUse.Intervals) > 1 then LLink.Note:= Format(NOTE_INTERVAL, [string.Join(' / ', AUse.Intervals)])
  else if AUse.HasInterval then
  begin
    LLink.DelayMs:= AUse.IntervalMs;
    if AUse.IntervalMs = FLOW_NO_DELAY then LLink.Note:= Format(NOTE_INTERVAL, [AUse.Intervals[0]]);
  end
  else if LForm.Found or AUse.Part.CreatedHere then LLink.DelayMs:= LForm.Interval;
  if AUse.Starts then
  begin
    if AUse.OnlyWhen <> '' then
    begin
      LLink.Confidence:= fcMedium;
      LLink.Note:= Format(NOTE_WHEN, [AUse.OnlyWhen]);
    end
    else if AUse.Stops and (LLink.Note = '') then LLink.Note:= NOTE_STOPPED;
  end
  else if not AUse.Part.CreatedHere then
  begin
    LLink.Confidence:= if LForm.Enabled then fcMedium else fcLow;
    LLink.Note:= if LForm.Enabled then NOTE_RESTART else NOTE_OFF;
  end;
  if AUse.HasHandler and (AUse.Handler <> 0) then
  begin
    AddList(LLink, [AUse.Handler], LLink.Confidence, '', ALinks);
    Exit;
  end;
  if AUse.Part.Known then
  begin
    AddHandlers(ARoutine, AUse.Part, P_ONTIMER, LLink, ALinks);
    Exit;
  end;
  LLink.Confidence:= fcUnknown;
  LLink.Note:= Format(NOTE_TIMER, [AUse.Part.Shown]);
  ALinks.Add(LLink);
  if (AUse.Part.Name = '') or not FBindings.TryGetValue(LowerCase(AUse.Part.Name + DOT + P_ONTIMER), LList) then Exit;
  var LIds: TArray<Int64>:= nil;
  for var LBinding: TBinding in LList do
    if not TArray.Contains<Int64>(LIds, LBinding.TargetId) then LIds:= LIds + [LBinding.TargetId];
  AddList(LLink, LIds, fcLow, NOTE_BY_NAME, ALinks);
end;

{ What a routine does with each timer. The caller frees the list. }
function TFlowEvents.UsesOf(ARoutine: TPathRoutine): TObjectList<TTimerUse>;
var
  LProperty: string;
  LPart: TPart;
begin
  Result:= TObjectList<TTimerUse>.Create(True);
  var LNodes: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(FPaths.Body(ARoutine), V210_ASSIGN, LNodes);
    for var LNode: TTSNode in LNodes do
    begin
      if not TimerAt(ARoutine, LNode.ChildByField(V210_F_LHS), LProperty, LPart) or FPaths.IsDead(ARoutine, LNode) then Continue;
      var LUse: TTimerUse:= nil;
      for var LOld: TTimerUse in Result do
        if (LOld.Part.Known = LPart.Known) and (LOld.Part.OwnerId = LPart.OwnerId) and
          SameText(if LPart.Known then LOld.Part.Name else LOld.Part.Shown, if LPart.Known then LPart.Name else LPart.Shown) then LUse:= LOld;
      if LUse = nil then
      begin
        LUse:= TTimerUse.Create;
        LUse.Part:= LPart;
        Result.Add(LUse);
      end;
      Take(ARoutine, LUse, LProperty, LNode);
    end;
  finally
    LNodes.Free;
  end;
end;

procedure TFlowEvents.AddTimers(ARoutine: TPathRoutine; const ABase: TFlowBase; ALinks: TList<TFlowLink>);
begin
  var LUses: TObjectList<TTimerUse>:= UsesOf(ARoutine);
  try
    for var LUse: TTimerUse in LUses do AddTimer(ARoutine, LUse, ABase, ALinks);
  finally
    LUses.Free;
  end;
end;

function TFlowEvents.TryLinks(ARoutine: TPathRoutine; const ACall: TPathCall; const ANode: TPathNode; const ABase: TFlowLink;  // dl:ok too-many-exit-points@2e65 -- REVIEWED 2026-12-25 FLOW28: each exit is one case of the lookup
  ALinks: TList<TFlowLink>): Boolean;
var
  LLocal: TFlowLocal;
  LMember: TFlowMember;
  LList: TList<TBinding>;
begin
  Result:= False;
  if (ACall.TargetId <> 0) or (ACall.TargetName <> '') then Exit;
  var LLink: TFlowLink:= ABase;
  LLink.Kind:= fkEvent;
  LLink.Via:= ACall.Shown;
  var LIsEvent: Boolean:= (Length(ACall.Name) > Length(EVENT_PREFIX)) and ACall.Name.StartsWith(EVENT_PREFIX) and
    CharInSet(ACall.Name[Length(EVENT_PREFIX) + 1], ['A'..'Z']);
  if (ACall.Receiver <> '') and not SameText(ACall.Receiver, WORD_SELF) then
  begin
    if not LIsEvent then Exit;
    var LPart: TPart:= PartOf(ARoutine, ANode.Node.Parent.ChildByField(V210_F_LHS), 0);
    AddHandlers(ARoutine, LPart, ACall.Name, LLink, ALinks);
    Exit(True);
  end;
  { FOnDone(Self), OnDone(Self), a procedural parameter }
  var LIsLocal: Boolean:= (ACall.Receiver = '') and FScope.FindLocal(ARoutine, ACall.Name, LLocal);
  if not (LIsLocal or LIsEvent or FScope.FindMember(FScope.ClassOf(ARoutine.Id), ACall.Name, LMember) and
    MatchStr(LMember.Kind, CALLABLE_KINDS)) then Exit;
  Result:= True;
  if not LIsLocal and FBindings.TryGetValue(KEY_ROOT + LowerCase(ACall.Name), LList) then
    for var LClass: Int64 in FScope.ChainOf(FScope.ClassOf(ARoutine.Id)) do
      for var LBinding: TBinding in LList do
        if LBinding.RootClass = LClass then
        begin
          AddList(LLink, [LBinding.TargetId], fcHigh, '', ALinks);
          Exit;
        end;
  LLink.Confidence:= fcUnknown;
  LLink.Note:= 'runs what is assigned to it at run time';
  ALinks.Add(LLink);
  if LIsLocal then Exit;
  var LIds: TArray<Int64>:= nil;
  var LName: string:= LowerCase(ACall.Name);
  for var LKey: string in TArray<string>.Create(LName, FIELD_PREFIX + LName, if LName.StartsWith(FIELD_PREFIX) then LName.Substring(1) else '') do
    if (LKey <> '') and FEvents.TryGetValue(LKey, LList) then
      for var LBinding: TBinding in LList do
        if not TArray.Contains<Int64>(LIds, LBinding.TargetId) then LIds:= LIds + [LBinding.TargetId];
  AddList(LLink, LIds, fcLow, Format(NOTE_ASSIGNED, [ACall.Name]), ALinks);
end;

end.
