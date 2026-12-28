unit DRagLint.V290.NewbUiIo;

{ io-in-frequent-ui-event: an event that runs many times a second or with every key reaches a file, the database or the network. The
  window stands still for each of these calls.

  FOUR GROUPS of events, each with its own question:
    * paint and move (OnPaint, OnCustomDrawCell, OnGetText, OnCalcFields, OnMouseMove, OnUpdate ..): any input or output;
    * typing (OnChange of an edit or memo in the form file): any input or output;
    * a timer of the form file with an interval up to MAX_INTERVAL_MS: any input or output;
    * another row (AfterScroll, OnFocusedRecordChanged, OnDataChange): only a write. To load what belongs to the row is what these
      events are for.

  SILENT for key events (one key is one command there), for OnChange of a list, a page control or a combo box (they load what was
  chosen), for a timer that its handler switches off (it runs once, a delay), for a value that is read once and kept, in an anonymous
  method, and after an error. "Once" is seen where a routine on the way sets a name its own condition reads, or asks whether the dataset is open. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V290.NewbIo
  , DRagLint.Query.Flow.Scope
  ;

const
  /// <summary>Rule id: an event that runs often reads or writes a file, a database or the network.</summary>
  RULE_UI_IO = 'io-in-frequent-ui-event';
  /// <summary>Longest interval (milliseconds) of a timer that counts as frequent.</summary>
  MAX_INTERVAL_MS = 10000;

/// <summary>Finds events of forms and data modules that run often and reach input or output.</summary>
/// <param name="AIo">The input and output of the project.</param>
/// <param name="AScope">Types and names of the project.</param>
/// <returns>One finding per event handler, on the call in the handler.</returns>
function IoInFrequentEvents(AIo: TIoReader; AScope: TFlowScope): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.V270.CallPaths
  , DRagLint.V270.UiStarts
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

type
  TEventGroup = (egNone, egPaint, egTyping, egTimer, egRow);

const
  IO_DEPTH = 5;
  IFS: array[0..1] of string = ('if', 'ifElse');
  WORD_EXIT = 'exit';
  STATE_ACTIVE = '.Active';
  STATE_CONNECTED = '.Connected';
  DEFAULT_INTERVAL = 1000;  { TTimer }
  FROM_FORM_FILE = 'dfm-event';
  DATA_MODULE = 'TDataModule';
  PAINT_EVENTS: array[0..26] of string = ('OnPaint', 'OnDrawItem', 'OnDrawCell', 'OnDrawColumnCell', 'OnDrawDataCell', 'OnDrawTab', 'OnMeasureItem',
    'OnAdvancedDrawItem', 'OnCustomDraw', 'OnCustomDrawItem', 'OnCustomDrawSubItem', 'OnCustomDrawCell', 'OnCustomDrawIndicatorCell',
    'OnCustomDrawColumnHeader', 'OnCustomDrawGroupCell', 'OnGetDisplayText', 'OnGetText', 'OnGetContentStyle', 'OnGetImageIndex', 'OnGetCellParams',
    'OnCalcFields', 'OnFilterRecord', 'OnCompare', 'OnMouseMove', 'OnIdle', 'OnUpdate', 'OnResize');
  ROW_EVENTS: array[0..4] of string = ('AfterScroll', 'BeforeScroll', 'OnDataChange', 'OnFocusedRecordChanged', 'OnFocusedNodeChanged');
  TIMER_EVENT = 'OnTimer';
  CHANGE_EVENT = 'OnChange';
  { what a data module has of these: events of its datasets and fields }
  DATA_EVENTS: array[0..4] of string = ('OnCalcFields', 'OnGetText', 'OnFilterRecord', 'AfterScroll', 'BeforeScroll');
  TYPING_CLASSES: array[0..2] of string = ('Edit', 'Memo', 'SearchBox');
  CHOICE_CLASSES: array[0..9] of string = ('Combo', 'Spin', 'Date', 'Time', 'Check', 'Track', 'Radio', 'Color', 'Lookup', 'List');

  { handler, event as written, where it is set, class of the component, interval of the timer }
  SQL_EVENTS =
    'SELECT e.target_symbol_id, e.via_text, e.kind, COALESCE(o.class_name, ''''), COALESCE((SELECT p.value_text FROM dfm_properties p ' +
    'WHERE p.file_id = o.file_id AND p.object_ordinal = o.ordinal AND p.name = ''Interval'' LIMIT 1), '''') FROM indirect_edges e ' +
    'LEFT JOIN dfm_objects o ON o.file_id = e.bind_file_id AND o.name = substr(e.via_text, 1, instr(e.via_text, ''.'') - 1) ' +
    'WHERE e.kind IN (''event'', ''dfm-event'') AND e.confidence = ''resolved'' ORDER BY e.id';

  GROUP_WORDS: array[TEventGroup] of string = ('', 'runs again and again while the window is drawn or the mouse moves', 'runs with every key the user types',
    'runs every %d ms', 'runs for every row the user passes');
  MSG = '%s (%s) %s and uses %s: %s. The window stands still for each of these calls';

type
  TFrequent = record
    Event: string;
    Group: TEventGroup;
    Interval: Integer;
  end;

  TUiIoRun = class
  strict private
    FIo: TIoReader;
    FScope: TFlowScope;
    FStarts: TUiStarts;
    FEvents: TDictionary<Int64, TFrequent>;
    function IsOneShot(ARoutine: TPathRoutine): Boolean;
    function SetsOwnCondition(const AStep: TIoStep): Boolean;
    procedure AddEvent(const ARow: TArray<string>);
    function Look(ARoutine: TPathRoutine; const AEvent: TFrequent; out AFinding: TLintFinding): Boolean;
  public
    constructor Create(AIo: TIoReader; AScope: TFlowScope);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

function HasWord(const AText: string; const AWords: array of string): Boolean;
begin
  for var LWord: string in AWords do
    if ContainsText(AText, LWord) then Exit(True);
  Result:= False;
end;

{ AIsFormFile: the class of the component is known only there. }
function GroupOf(const AEvent, AClass: string; AIsFormFile: Boolean): TEventGroup;
begin
  if MatchText(AEvent, PAINT_EVENTS) then Exit(egPaint);
  if MatchText(AEvent, ROW_EVENTS) then Exit(egRow);
  if not AIsFormFile then Exit(egNone);
  if SameText(AEvent, TIMER_EVENT) then Exit(egTimer);
  Result:= if SameText(AEvent, CHANGE_EVENT) and HasWord(AClass, TYPING_CLASSES) and not HasWord(AClass, CHOICE_CLASSES) then egTyping else egNone;
end;

constructor TUiIoRun.Create(AIo: TIoReader; AScope: TFlowScope);
begin
  inherited Create;
  FIo:= AIo;
  FScope:= AScope;
  FStarts:= TUiStarts.Create(AScope.Paths);
  FEvents:= TDictionary<Int64, TFrequent>.Create;
end;

destructor TUiIoRun.Destroy;
begin
  FEvents.Free;
  FStarts.Free;
  inherited Destroy;
end;

{ The handler switches its timer off and not on again. }
function TUiIoRun.IsOneShot(ARoutine: TPathRoutine): Boolean;
begin
  var LText: string:= FScope.Text(ARoutine, FScope.Paths.Body(ARoutine)).Replace(' ', '');
  Result:= ContainsText(LText, '.Enabled:=False') and not ContainsText(LText, '.Enabled:=True');
end;

{ `if not FRead then begin FRead := True; Load; end`, `if FItems = nil then FItems := Load`, `if FRead then Exit; FRead := True; Load`,
  and `if not Query.Active then Query.Open`. }
function TUiIoRun.SetsOwnCondition(const AStep: TIoStep): Boolean;
var
  LText: string;

  function IsSetHere(const ACondition: TTSNode): Boolean;
  begin
    if ACondition.IsNull then Exit(False);
    var LCondition: string:= FScope.Text(AStep.Routine, ACondition);
    var LObject: string:= AStep.Call.Receiver;
    if (LObject <> '') and (ContainsText(LCondition, LObject + STATE_ACTIVE) or ContainsText(LCondition, LObject + STATE_CONNECTED)) then Exit(True);
    for var LMatch: TMatch in TRegEx.Matches(LCondition, '[A-Za-z_]\w*') do
      if TRegEx.IsMatch(LText, '\b' + LMatch.Value + ' ?:=', [roIgnoreCase]) then Exit(True);
    Result:= False;
  end;

  { an `if .. then Exit` that stands before the call in the same list }
  function HasEarlyExit(const AList, ABefore: TTSNode): Boolean;
  begin
    for var I: Integer:= 0 to Integer(AList.NamedChildCount) - 1 do
    begin
      var LChild: TTSNode:= AList.NamedChild(I);
      if LChild.StartByte >= ABefore.StartByte then Break;
      if MatchStr(LChild.NodeType, IFS) and ContainsText(FScope.Text(AStep.Routine, LChild), WORD_EXIT) and
        IsSetHere(LChild.ChildByField(V210_F_CONDITION)) then Exit(True);
    end;
    Result:= False;
  end;

begin
  var LBody: TTSNode:= FScope.Paths.Body(AStep.Routine);
  LText:= FScope.Text(AStep.Routine, LBody);
  var LNode: TTSNode:= AStep.Node.Node;
  while not (LNode.IsNull or V210Same(LNode, LBody)) do
  begin
    var LUp: TTSNode:= LNode.Parent;
    if LUp.IsNull then Break;
    if MatchStr(LUp.NodeType, IFS) and IsSetHere(LUp.ChildByField(V210_F_CONDITION)) then Exit(True);
    if HasEarlyExit(LUp, LNode) then Exit(True);
    LNode:= LUp;
  end;
  Result:= False;
end;

procedure TUiIoRun.AddEvent(const ARow: TArray<string>);
var
  LRoutine: TPathRoutine;
  LEvent: TFrequent;
begin
  var LId: Int64:= StrToInt64(ARow[0]);
  if FEvents.ContainsKey(LId) or not FScope.Paths.Find(LId, LRoutine) or not FIo.MayReach(LId) then Exit;
  var LName: string:= ARow[1].Substring(ARow[1].LastIndexOf('.') + 1);
  LEvent.Event:= ARow[1];
  LEvent.Group:= GroupOf(LName, ARow[3], ARow[2] = FROM_FORM_FILE);
  LEvent.Interval:= StrToIntDef(ARow[4], DEFAULT_INTERVAL);
  if LEvent.Group = egNone then Exit;
  if (LEvent.Group = egTimer) and ((LEvent.Interval > MAX_INTERVAL_MS) or IsOneShot(LRoutine)) then Exit;
  if not FStarts.IsWindowClass(LRoutine.OwnerId) and not (MatchText(LName, DATA_EVENTS) and SameText(FScope.OutsideOf(LRoutine.OwnerId), DATA_MODULE)) then Exit;
  FEvents.Add(LId, LEvent);
end;

function TUiIoRun.Look(ARoutine: TPathRoutine; const AEvent: TFrequent; out AFinding: TLintFinding): Boolean;
begin
  Result:= False;
  AFinding:= Default(TLintFinding);
  for var LNode: TPathNode in FScope.Paths.NodesOf(ARoutine) do
  begin
    if LNode.InLambda then Continue;
    for var LPath: TIoPath in FIo.WaysFrom(ARoutine, LNode, IO_DEPTH) do
    begin
      var LLast: TPathCall:= LPath[High(LPath)].Call;
      if (AEvent.Group = egRow) and not IsIoWrite(LLast) then Continue;
      var LIsKept: Boolean:= False;
      for var LStep: TIoStep in LPath do LIsKept:= LIsKept or SetsOwnCondition(LStep);
      if LIsKept then Continue;
      var LCall: TPathCall:= ARoutine.Calls[LNode.Call];
      AFinding.RuleId:= RULE_UI_IO;
      AFinding.Severity:= FScope.Paths.Ctx.Cfg.ApplySeverity(RULE_UI_IO, V210_WARNING);
      AFinding.FilePath:= ARoutine.Path;
      AFinding.StartLine:= LCall.Line;
      AFinding.StartCol:= LCall.Col;
      AFinding.EndLine:= LCall.Line;
      AFinding.EndCol:= LCall.Col + Length(LCall.Name);
      AFinding.SymbolName:= ARoutine.Name;
      var LWhen: string:= GROUP_WORDS[AEvent.Group];
      if AEvent.Group = egTimer then LWhen:= Format(LWhen, [AEvent.Interval]);
      AFinding.Message:= Format(MSG, [ARoutine.ShortName, AEvent.Event, LWhen, IoWord(LLast), IoWayText(LPath)]);
      Exit(True);
    end;
  end;
end;

function TUiIoRun.Run: TArray<TLintFinding>;
var
  LEvent: TFrequent;
  LFinding: TLintFinding;
begin
  Result:= nil;
  PathQuery(FScope.Paths.Ctx, SQL_EVENTS, procedure(ARow: TArray<string>) begin AddEvent(ARow); end);
  for var LRoutine: TPathRoutine in FScope.Paths.Routines do
    if FEvents.TryGetValue(LRoutine.Id, LEvent) and Look(LRoutine, LEvent, LFinding) then Result:= Result + [LFinding];
end;

function IoInFrequentEvents(AIo: TIoReader; AScope: TFlowScope): TArray<TLintFinding>;
begin
  var LRun: TUiIoRun:= TUiIoRun.Create(AIo, AScope);
  try
    Result:= LRun.Run;
  finally
    LRun.Free;
  end;
end;

end.
