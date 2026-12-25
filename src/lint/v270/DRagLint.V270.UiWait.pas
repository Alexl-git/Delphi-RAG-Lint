unit DRagLint.V270.UiWait;

{ ui-handler-reaches-blocking-wait (2.7): an event of a form or frame reaches Sleep, WaitFor or a similar wait through
  other routines, so the window stands still while the wait lasts.

  The search starts at the handler and follows the calls the index resolved, UI_WAIT_DEPTH calls deep, by the shortest
  way. A wait written in the handler itself is not this rule's: blocking-call-in-main-thread and sleep-in-vcl look at
  the call. The finding stands on the call in the handler, never on the wait. One finding per wait: the first event that
  reaches it, with the number of the events that reach it.

  Not followed or not a wait:
    * a call in an anonymous method (it is usually given to a thread), and a routine only named as an argument;
    * a wait of a known time under MIN_WAIT_MS, zero included; the time may be a constant, or an argument of the call
      that leads there;
    * a wait in a loop that also runs the message loop, unless one wait is longer than MAX_PUMPED_MS;
    * a routine that asks for MainThreadID: it knows which thread it is on;
    * OnClose and OnDestroy: the window goes away, and a thread has to be waited for there;
    * TMonitor.Wait: it gives the lock away and lasts only while another thread holds the resource;
    * taking a lock: a wait in a routine named Lock, Enter, Acquire, BeginRead, BeginWrite or Busy, or on something named
      after a mutex, lock or semaphore, lasts only while another thread holds it;
    * events of components that call their handlers on a thread of their own (Indy servers and the like). }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V270.CallPaths
  ;

const
  /// <summary>Rule id.</summary>
  RULE_UI_WAIT = 'ui-handler-reaches-blocking-wait';
  /// <summary>How many calls away from the event handler a wait is looked for.</summary>
  UI_WAIT_DEPTH = 6;
  /// <summary>A wait of a known shorter time (milliseconds) is not reported.</summary>
  MIN_WAIT_MS = 50;
  /// <summary>Longest wait (milliseconds) that is silent in a loop that runs the message loop as well.</summary>
  MAX_PUMPED_MS = 250;

/// <summary>Finds the form events that reach a blocking wait through other routines.</summary>
/// <param name="APaths">The project's calls.</param>
/// <returns>One finding per wait, on the call in the first handler that leads to it, in source order; nil when none.</returns>
/// <remarks>Read-only. Silent for an index without the event links (written before 1.56).</remarks>
function UiHandlersThatWait(APaths: TCallPaths): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Storage.SQLite
  , DRagLint.V151.CMP.Support
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

const
  SEVERITY = 'warning';
  UNKNOWN_MS = -1;
  NO_ROUTE = -1;
  WORD_INFINITE = 'infinite';
  WORD_MAIN_THREAD = 'mainthreadid';
  EVENT_IN_CODE = 'event';
  LOOPS: array[0..3] of string = ('while', 'repeat', 'for', 'foreach');
  LOCK_ROUTINES: array[0..5] of string = ('lock', 'enter', 'acquire', 'beginread', 'beginwrite', 'busy');
  LOCK_WORDS: array[0..3] of string = ('mutex', 'lock', 'semaphore', 'mtx');
  PUMPS: array[0..1] of string = ('ProcessMessages', 'HandleMessage');   // the name is enough to stay silent

type
  { One waiting routine and the number of the argument that holds its time. }
  TWaitKind = record
    Name: string;
    TimeArg: Integer;
  end;

const
  NO_TIME = 99;
  WAITS: array[0..18] of TWaitKind = (
    (Name: 'windows.sleep'; TimeArg: 0),
    (Name: 'windows.sleepex'; TimeArg: 0),
    (Name: 'sysutils.sleep'; TimeArg: 0),
    (Name: 'classes.tthread.sleep'; TimeArg: 0),
    (Name: 'windows.waitforsingleobject'; TimeArg: 1),
    (Name: 'windows.waitforsingleobjectex'; TimeArg: 1),
    (Name: 'windows.waitformultipleobjects'; TimeArg: 3),
    (Name: 'windows.waitformultipleobjectsex'; TimeArg: 3),
    (Name: 'windows.signalobjectandwait'; TimeArg: 2),
    (Name: 'classes.tthread.waitfor'; TimeArg: NO_TIME),
    (Name: 'syncobjs.thandleobject.waitfor'; TimeArg: 0),
    (Name: 'syncobjs.tsynchroobject.waitfor'; TimeArg: 0),
    (Name: 'syncobjs.tevent.waitfor'; TimeArg: 0),
    (Name: 'syncobjs.tcountdownevent.waitfor'; TimeArg: 0),
    (Name: 'syncobjs.tlightweightevent.waitfor'; TimeArg: 0),
    (Name: 'threading.itask.wait'; TimeArg: 0),
    (Name: 'threading.ttask.wait'; TimeArg: 0),
    (Name: 'threading.ttask.waitforall'; TimeArg: 1),
    (Name: 'threading.ttask.waitforany'; TimeArg: 1));

  { events set in code: the class of the sender is not known there, so only names that belong to the window }
  WINDOW_EVENTS: array[0..28] of string = ('onclick', 'ondblclick', 'onchange', 'onshow', 'onhide', 'oncreate', 'onactivate',
    'ondeactivate', 'onclosequery', 'onkeydown', 'onkeyup', 'onkeypress', 'onmousedown', 'onmouseup',
    'onmousemove', 'onmouseenter', 'onmouseleave', 'onenter', 'onexit', 'onresize', 'onpaint', 'ontimer', 'onselect',
    'onpopup', 'oneditvaluechanged', 'onvalidate', 'onbuttonclick', 'ondragdrop', 'onscroll');
  CLOSING_EVENTS: array[0..1] of string = ('onclose', 'ondestroy');
  { classes that call their handlers on their own thread }
  THREAD_SENDERS: array[0..3] of string = ('server', 'thread', 'worker', 'service');
  WINDOW_CLASSES: array[0..3] of string = ('TCustomForm', 'TCommonCustomForm', 'TCustomFrame', 'TFrame');

  SQL_HANDLERS =
    'SELECT e.target_symbol_id, e.kind, e.via_text, COALESCE((SELECT o.class_name FROM dfm_objects o ' +
    'WHERE o.file_id = e.bind_file_id AND o.name = substr(e.via_text, 1, instr(e.via_text, ''.'') - 1) LIMIT 1), '''') ' +
    'FROM indirect_edges e WHERE e.kind IN (''event'', ''dfm-event'') AND e.confidence = ''resolved'' ORDER BY e.id';
  SQL_ANCESTORS =
    'SELECT symbol_id, ancestor_name, COALESCE(ancestor_symbol_id, 0) FROM type_ancestors WHERE COALESCE(ancestor_kind, '''') <> ''interface''';
  SQL_PARAMS = 'SELECT name FROM symbols WHERE kind = ''param'' AND parent_id = %d ORDER BY start_line, start_col';

  MSG = '%s (%s) reaches %s through %s';
  MSG_MORE = ' (events that reach this wait: %d)';
  MSG_ADVICE = ' -- the window does not paint or answer until it returns; wait in a worker thread ' +
    'and report back with TThread.Queue, or use a timer';

type
  TAncestor = record
    Name: string;
    Id: Int64;
  end;

  { One step of the search: how a routine was reached. }
  TRoute = record
    Routine: TPathRoutine;
    From: Integer;      // index of the step before; NO_ROUTE for the handler
    Via: TPathNode;     // the call in the step before
  end;

  { One wait: the finding of the first event that reaches it, and how many events do. }
  TFoundWait = record
    Finding: TLintFinding;
    Events: Integer;
  end;

  TUiWaitRun = class  // dl:ok high-response@67ad -- REVIEWED 2026-12-24 one walk with its helpers, a split only moves the calls
  strict private
    FPaths: TCallPaths;
    FNear: TDictionary<Int64, Integer>;
    FEvents: TDictionary<Int64, string>;            // handler -> `btnGo.OnClick`
    FAncestors: TDictionary<Int64, TArray<TAncestor>>;
    FAware: TDictionary<Int64, Boolean>;
    procedure LoadAncestors;
    procedure LoadHandlers;
    function IsWindowClass(AId: Int64): Boolean;
    function KnowsItsThread(ARoutine: TPathRoutine): Boolean;
    function ConstantOf(const AName: string): Int64;
    function TimeOf(ARoutine: TPathRoutine; const AArg: TTSNode; ACaller: TPathRoutine; const AVia: TPathNode): Int64;
    function TakesLock(ARoutine: TPathRoutine; const AWait: TPathNode): Boolean;
    function IsPumped(ARoutine: TPathRoutine; const AWait: TTSNode): Boolean;
    function WaitIn(ARoutine, ACaller: TPathRoutine; const AVia: TPathNode; out AShown: string): Boolean;
    function Search(AHandler: TPathRoutine; out AFinding: TLintFinding; out AWait: string): Boolean;
  public
    constructor Create(APaths: TCallPaths);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

function WaitKindOf(const ACall: TPathCall): Integer;
begin
  Result:= -1;
  if ACall.TargetName = '' then Exit;
  for var I: Integer:= 0 to High(WAITS) do
    if PathNameIs(ACall.TargetName, [WAITS[I].Name]) then Exit(I);
end;

function IsWait(const ACall: TPathCall): Boolean;
begin
  Result:= WaitKindOf(ACall) >= 0;
end;

constructor TUiWaitRun.Create(APaths: TCallPaths);
begin
  inherited Create;
  FPaths:= APaths;
  FEvents:= TDictionary<Int64, string>.Create;
  FAncestors:= TDictionary<Int64, TArray<TAncestor>>.Create;
  FAware:= TDictionary<Int64, Boolean>.Create;
  FNear:= APaths.Distances(IsWait, UI_WAIT_DEPTH);
end;

destructor TUiWaitRun.Destroy;
begin
  FNear.Free;
  FAware.Free;
  FAncestors.Free;
  FEvents.Free;
  inherited Destroy;
end;

procedure TUiWaitRun.LoadAncestors;
begin
  PathQuery(FPaths.Ctx, SQL_ANCESTORS,
    procedure(ARow: TArray<string>)
    var
      LList: TArray<TAncestor>;
      LAncestor: TAncestor;
    begin
      LAncestor.Name:= ARow[1];
      LAncestor.Id:= StrToInt64(ARow[2]);
      if not FAncestors.TryGetValue(StrToInt64(ARow[0]), LList) then LList:= nil;
      FAncestors.AddOrSetValue(StrToInt64(ARow[0]), LList + [LAncestor]);
    end);
end;

{ A form or frame class. Where the chain leaves the project, the ancestor's name decides (TForm, TdxRibbonForm). }
function TUiWaitRun.IsWindowClass(AId: Int64): Boolean;
var
  LList: TArray<TAncestor>;
begin
  Result:= False;
  if not FAncestors.TryGetValue(AId, LList) then Exit;
  for var LAncestor: TAncestor in LList do
  begin
    if MatchText(LAncestor.Name, WINDOW_CLASSES) then Exit(True);
    if (LAncestor.Id = 0) and StartsText('T', LAncestor.Name) and
      (EndsText('Form', LAncestor.Name) or EndsText('Frame', LAncestor.Name)) then Exit(True);
    if (LAncestor.Id <> 0) and (LAncestor.Id <> AId) and IsWindowClass(LAncestor.Id) then Exit(True);
  end;
end;

{ The event handlers of forms and frames that have a wait within reach. }
procedure TUiWaitRun.LoadHandlers;
begin
  PathQuery(FPaths.Ctx, SQL_HANDLERS,
    procedure(ARow: TArray<string>)
    var
      LRoutine: TPathRoutine;
    begin
      var LId: Int64:= StrToInt64(ARow[0]);
      if FEvents.ContainsKey(LId) or not FNear.ContainsKey(LId) or not FPaths.Find(LId, LRoutine) then Exit;
      if not IsWindowClass(LRoutine.OwnerId) then Exit;
      var LEvent: string:= LowerCase(Copy(ARow[2], LastDelimiter('.', ARow[2]) + 1, MaxInt));
      if MatchStr(LEvent, CLOSING_EVENTS) then Exit;
      if (ARow[1] = EVENT_IN_CODE) and not MatchStr(LEvent, WINDOW_EVENTS) then Exit;
      for var LWord: string in THREAD_SENDERS do
        if ContainsText(ARow[3], LWord) then Exit;
      FEvents.Add(LId, ARow[2]);
    end);
end;

function TUiWaitRun.KnowsItsThread(ARoutine: TPathRoutine): Boolean;
begin
  if FAware.TryGetValue(ARoutine.Id, Result) then Exit;
  Result:= ContainsText(CmpText(FPaths.SourceOf(ARoutine), FPaths.Body(ARoutine)), WORD_MAIN_THREAD);
  FAware.Add(ARoutine.Id, Result);
end;

{ The value of a constant of the project; UNKNOWN_MS when there is none, or two with different values. }
function TUiWaitRun.ConstantOf(const AName: string): Int64;
var
  LValue: Int64;
begin
  Result:= UNKNOWN_MS;
  for var LSymbol: TSymbol in FPaths.Ctx.Store.FindSymbolsByNameOfKinds(AName, [skConstDecl]) do
  begin
    if not CmpIntLiteral(Copy(LSymbol.Signature, Pos('=', LSymbol.Signature) + 1, MaxInt), LValue) then Exit(UNKNOWN_MS);
    if (Result <> UNKNOWN_MS) and (Result <> LValue) then Exit(UNKNOWN_MS);
    Result:= LValue;
  end;
end;

{ The time an argument stands for. A parameter of the routine takes the value the calling routine passes. }
function TUiWaitRun.TimeOf(ARoutine: TPathRoutine; const AArg: TTSNode; ACaller: TPathRoutine; const AVia: TPathNode): Int64;
var
  LAt, LFound: Integer;
begin
  var LText: string:= Trim(CmpText(FPaths.SourceOf(ARoutine), AArg));
  if CmpIntLiteral(LText, Result) then Exit;
  Result:= UNKNOWN_MS;
  if (AArg.NodeType <> V210_IDENT) or SameText(LText, WORD_INFINITE) then Exit;
  if ACaller <> nil then
  begin
    LAt:= 0;
    LFound:= -1;
    PathQuery(FPaths.Ctx, Format(SQL_PARAMS, [ARoutine.Id]),
      procedure(ARow: TArray<string>)
      begin
        if SameText(ARow[0], LText) then LFound:= LAt;
        Inc(LAt);
      end);
    if LFound >= 0 then
    begin
      var LArgs: TArray<TTSNode>:= PathArgsOf(AVia.Node);
      if LFound > High(LArgs) then Exit;
      Exit(TimeOf(ACaller, LArgs[LFound], nil, AVia));
    end;
  end;
  Result:= ConstantOf(LText);
end;

{ The wait takes a lock: it ends as soon as the other thread lets go. }
function TUiWaitRun.TakesLock(ARoutine: TPathRoutine; const AWait: TPathNode): Boolean;
begin
  Result:= MatchText(ARoutine.ShortName.Substring(ARoutine.ShortName.LastIndexOf('.') + 1), LOCK_ROUTINES);
  if Result then Exit;
  { the object waited for: the text before the name, or the first argument }
  var LText: string:= ARoutine.Calls[AWait.Call].Shown;
  var LArgs: TArray<TTSNode>:= PathArgsOf(AWait.Node);
  if LArgs <> nil then LText:= LText + ' ' + CmpText(FPaths.SourceOf(ARoutine), LArgs[0]);
  for var LWord: string in LOCK_WORDS do
    if ContainsText(LText, LWord) then Exit(True);
end;

{ The wait stands in a loop that also runs the message loop. }
function TUiWaitRun.IsPumped(ARoutine: TPathRoutine; const AWait: TTSNode): Boolean;
begin
  Result:= False;
  var LLoop: TTSNode:= AWait.Parent;
  while not LLoop.IsNull do
  begin
    if MatchStr(LLoop.NodeType, LOOPS) then
      for var LNode: TPathNode in FPaths.NodesOf(ARoutine) do
        if (LNode.Node.StartByte >= LLoop.StartByte) and (LNode.Node.EndByte <= LLoop.EndByte) and
          MatchText(ARoutine.Calls[LNode.Call].Name, PUMPS) then Exit(True);
    LLoop:= LLoop.Parent;
  end;
end;

{ The first wait written in ARoutine that lasts long enough when ACaller calls it at AVia. }
function TUiWaitRun.WaitIn(ARoutine, ACaller: TPathRoutine; const AVia: TPathNode; out AShown: string): Boolean;
begin
  Result:= False;
  AShown:= '';
  for var LNode: TPathNode in FPaths.NodesOf(ARoutine) do
  begin
    if LNode.InLambda then Continue;
    var LKind: Integer:= WaitKindOf(ARoutine.Calls[LNode.Call]);
    if LKind < 0 then Continue;
    var LArgs: TArray<TTSNode>:= PathArgsOf(LNode.Node);
    var LAt: Integer:= WAITS[LKind].TimeArg;
    var LTime: Int64:= UNKNOWN_MS;
    if LAt <= High(LArgs) then LTime:= TimeOf(ARoutine, LArgs[LAt], ACaller, AVia);
    if (LTime >= 0) and (LTime < MIN_WAIT_MS) then Continue;
    if TakesLock(ARoutine, LNode) then Continue;
    if (LTime <= MAX_PUMPED_MS) and IsPumped(ARoutine, LNode.Node) then Continue;
    AShown:= ARoutine.Calls[LNode.Call].Shown + (if LTime >= 0 then Format('(%d)', [LTime]) else '') +
      Format(' at %s:%d', [ExtractFileName(ARoutine.Path), ARoutine.Calls[LNode.Call].Line]);
    Exit(True);
  end;
end;

{ The shortest way from a handler to a wait in another routine; AWait names the place of the wait. }
function TUiWaitRun.Search(AHandler: TPathRoutine; out AFinding: TLintFinding; out AWait: string): Boolean;
var
  LSteps: TList<TRoute>;
  LTarget: TPathRoutine;
  LNear: Integer;

  { the routines between the handler and the wait, and the call in the handler }
  function Describe(const ALast: TRoute; out AFirst: TPathNode): string;
  begin
    Result:= ALast.Routine.ShortName;
    AFirst:= ALast.Via;
    var LAt: Integer:= ALast.From;
    while LSteps[LAt].From <> NO_ROUTE do
    begin
      Result:= LSteps[LAt].Routine.ShortName + ' > ' + Result;
      AFirst:= LSteps[LAt].Via;
      LAt:= LSteps[LAt].From;
    end;
  end;

begin
  Result:= False;
  AFinding:= Default(TLintFinding);
  var LSeen: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
  LSteps:= TList<TRoute>.Create;
  try
    var LStep: TRoute:= Default(TRoute);
    LStep.Routine:= AHandler;
    LStep.From:= NO_ROUTE;
    LSteps.Add(LStep);
    LSeen.Add(AHandler.Id, True);
    var LAt: Integer:= 0;
    var LLevelEnd: Integer:= 0;
    var LDepth: Integer:= 1;
    while (LAt < LSteps.Count) and (LDepth <= UI_WAIT_DEPTH) do
    begin
      var LFrom: TPathRoutine:= LSteps[LAt].Routine;
      for var LNode: TPathNode in FPaths.NodesOf(LFrom) do
      begin
        if LNode.InLambda or not FPaths.Find(LFrom.Calls[LNode.Call].TargetId, LTarget) then Continue;
        if not FNear.TryGetValue(LTarget.Id, LNear) or (LDepth + LNear > UI_WAIT_DEPTH) then Continue;
        { the target is a wait by itself: TThread.WaitFor of an indexed RTL }
        if IsWait(LFrom.Calls[LNode.Call]) or KnowsItsThread(LTarget) then Continue;
        LStep.Routine:= LTarget;
        LStep.From:= LAt;
        LStep.Via:= LNode;
        if WaitIn(LTarget, LFrom, LNode, AWait) then
        begin
          var LFirst: TPathNode;
          var LThrough: string:= Describe(LStep, LFirst);
          var LCall: TPathCall:= AHandler.Calls[LFirst.Call];
          AFinding.RuleId:= RULE_UI_WAIT;
          AFinding.Severity:= FPaths.Ctx.Cfg.ApplySeverity(RULE_UI_WAIT, SEVERITY);
          AFinding.FilePath:= AHandler.Path;
          AFinding.StartLine:= LCall.Line;
          AFinding.StartCol:= LCall.Col;
          AFinding.EndLine:= LCall.Line;
          AFinding.EndCol:= LCall.Col + Length(LCall.Name);
          AFinding.Message:= Format(MSG, [AHandler.ShortName, FEvents[AHandler.Id], AWait, LThrough]);
          Exit(True);
        end;
        if LSeen.TryAdd(LTarget.Id, True) then LSteps.Add(LStep);
      end;
      if LAt = LLevelEnd then
      begin
        LLevelEnd:= LSteps.Count - 1;
        Inc(LDepth);
      end;
      Inc(LAt);
    end;
  finally
    LSteps.Free;
    LSeen.Free;
  end;
end;

function TUiWaitRun.Run: TArray<TLintFinding>;
var
  LFound: TFoundWait;
  LFounds: TArray<TFoundWait>;
  LWait: string;
  LAt: Integer;
begin
  Result:= nil;
  if not (FPaths.Ctx.Store as TSQLiteSymbolStore).HasIndirectEdges then Exit;
  LoadAncestors;
  LoadHandlers;
  LFounds:= nil;
  LFound.Events:= 1;
  var LWaits: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var LRoutine: TPathRoutine in FPaths.Routines do
      if FEvents.ContainsKey(LRoutine.Id) and not KnowsItsThread(LRoutine) and Search(LRoutine, LFound.Finding, LWait) then
        if LWaits.TryGetValue(LWait, LAt) then Inc(LFounds[LAt].Events)
        else
        begin
          LWaits.Add(LWait, Length(LFounds));
          LFounds:= LFounds + [LFound];
        end;
  finally
    LWaits.Free;
  end;
  for LFound in LFounds do
  begin
    var LFinding: TLintFinding:= LFound.Finding;
    LFinding.Message:= LFinding.Message + (if LFound.Events > 1 then Format(MSG_MORE, [LFound.Events]) else '') + MSG_ADVICE;
    Result:= Result + [LFinding];
  end;
end;

function UiHandlersThatWait(APaths: TCallPaths): TArray<TLintFinding>;
begin
  var LRun: TUiWaitRun:= TUiWaitRun.Create(APaths);
  try
    Result:= LRun.Run;
  finally
    LRun.Free;
  end;
end;

end.
