unit DRagLint.V270.MainDeadlock;

{ main-thread-deadlock (2.8) and waitfor-synchronize-deadlock (1.65, rewritten in 2.8).

  Two facts make the deadlock, and both are shown with their place and the calls that lead there:
    A. code of the main thread waits without a time limit for a lock, or with WaitForSingleObject for the end of a thread;
    B. a worker thread needs the main thread (Synchronize, or SendMessage to a window of a form) before it gives that lock
       back, or before it ends.
  Whether the two meet is a matter of time; when they do, neither goes on.

  main-thread-deadlock reports A on the wait of the main thread. waitfor-synchronize-deadlock reports the same waits for the
  end of a thread when it runs without the other rule, and one more case: a worker thread that holds a lock the main thread
  waits for, and calls TThread.WaitFor for a second thread that needs the main thread. TThread.WaitFor on the main thread is
  no deadlock: the RTL serves Synchronize and sent messages while it waits there.

  The main thread is proven by an event of a form or frame, its constructor or destructor, a message method, or a routine
  handed to Synchronize or Queue; a worker by Execute of a thread class the project creates, or by an anonymous method given
  to TThread.CreateAnonymousThread, TTask or TParallel.For. Only calls the index is sure of are followed.

  Two places name the same lock when they name the same unit variable, or the same field of the same object: the way from a
  unit variable is the same, the project creates one object of the class, or the worker locks a field of its own object and
  the main thread the same field of an object of that class. Everything else is silent. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V270.CallPaths
  ;

const
  /// <summary>Rule id: the main thread waits for something a worker keeps while it needs the main thread.</summary>
  RULE_MAIN_DEADLOCK = 'main-thread-deadlock';
  /// <summary>Rule id: a wait for a thread that needs the main thread, where nothing serves it.</summary>
  RULE_WAITFOR_SYNCHRONIZE = 'waitfor-synchronize-deadlock';
  /// <summary>How many calls away from its start a wait or a Synchronize is looked for.</summary>
  DEADLOCK_DEPTH = 8;

/// <summary>Finds the proven deadlocks between the main thread and a worker thread.</summary>
/// <param name="APaths">The project's calls.</param>
/// <param name="AWantMain">Report main-thread-deadlock.</param>
/// <param name="AWantWaitFor">Report waitfor-synchronize-deadlock.</param>
/// <returns>One finding per place where a worker takes such a lock, and one per wait for the end of a thread; sorted by file and
/// line, nil when none.</returns>
/// <remarks>Read-only. Silent for an index without the event links (written before 1.56).</remarks>
function MainThreadDeadlocks(APaths: TCallPaths; AWantMain, AWantWaitFor: Boolean): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , System.Generics.Defaults
  , TreeSitter
  , DRagLint.Storage.SQLite
  , DRagLint.V151.CMP.Support
  , DRagLint.V151.THRB.Support
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the node kinds this unit reads; there is one table of them
  , DRagLint.V270.UiStarts
  , DRagLint.V270.LockPlaces
  , DRagLint.Query.Flow.Scope
  , DRagLint.Query.Flow.LifeCycle
  ;

const
  SEVERITY = 'warning';
  THREAD_CLASS = 'TThread';
  EXECUTE = 'Execute';
  STEP_SEP = ' > ';
  NO_STEP = -1;
  WORD_MAIN_THREAD = 'mainthreadid';
  WORD_HANDLE = 'Handle';
  WORD_INFINITE = 'INFINITE';
  NAME_SYNCHRONIZE = 'Synchronize';
  NAME_WAITFOR = 'WaitFor';
  INFINITE_VALUES: array[0..1] of Int64 = (-1, $FFFFFFFF);
  SENDS: array[0..2] of string = ('SendMessage', 'SendMessageA', 'SendMessageW');
  HANDLE_WAITS: array[0..1] of string = ('WaitForSingleObject', 'WaitForSingleObjectEx');
  TAKES: array[0..6] of string = ('Enter', 'Acquire', 'BeginWrite', 'BeginRead', 'LockList', 'EnterCriticalSection', 'MonitorEnter');
  TO_THREAD: array[0..5] of string = ('CreateAnonymousThread', 'Run', 'Create', 'Future', 'For', '&For');
  TO_MAIN: array[0..2] of string = (NAME_SYNCHRONIZE, 'Queue', 'ForceQueue');
  MSG_LOCK = 'Deadlock with the main thread: %s waits here for %s; %s took it at %s and needs the main thread before it gives it back: %s at %s';
  MSG_THREAD = 'Deadlock with the main thread: %s waits here for the end of %s, which needs the main thread first: %s at %s';
  MSG_WAITFOR = 'Deadlock: %s holds %s (taken at %s) and waits here for %s, which needs the main thread: %s at %s; the main thread can wait for the same lock at %s (%s)';
  MSG_MORE = ' (places where the main thread waits for it: %d)';
  MSG_MORE_NEEDS = ' (places where the worker needs the main thread under this lock: %d)';
  MSG_ADVICE = ' -- give it back before, or use Queue';
  MSG_ADVICE_THREAD = ' -- use TThread.WaitFor, which serves Synchronize on the main thread, or Queue';
  IN_LAMBDA = 'anonymous method in %s';

  SQL_CALLBACKS = 'SELECT DISTINCT target_symbol_id FROM indirect_edges WHERE kind = ''callback-arg'' AND confidence = ''resolved'' ' +
    'AND lower(via_text) IN (''synchronize'', ''queue'', ''forcequeue'')';
  SQL_WINDOW_ROUTINES = 'SELECT id, kind, lower(COALESCE(directives, '''')) FROM symbols WHERE kind IN (''constructor'', ''destructor'') ' +
    'OR lower(COALESCE(directives, '''')) LIKE ''%message%''';
  SQL_CREATED = 'SELECT DISTINCT r.receiver_text, r.file_id, r.start_line, r.start_col FROM refs r LEFT JOIN call_edges ce ON ce.ref_id = r.id ' +
    'LEFT JOIN symbols s ON s.id = ce.target_symbol_id WHERE r.kind IN (''call'', ''member-access'') AND COALESCE(r.receiver_text, '''') <> '''' ' +
    'AND (lower(r.name_text) LIKE ''create%'' OR s.kind = ''constructor'')';
  SQL_CREATED_FORMS = 'SELECT a.name_text, a.file_id FROM refs r JOIN refs a ON a.file_id = r.file_id AND a.start_line = r.start_line ' +
    'AND a.start_col > r.start_col AND a.kind <> ''call'' WHERE r.kind = ''call'' AND lower(r.name_text) = ''createform''';

type
  { Where a thread of execution begins. }
  TStart = record
    Routine: TPathRoutine;
    Lambda: TTSNode;        // null = the whole routine
    Shown: string;
  end;

  { One step of a way from a start. }
  TStep = record
    Routine: TPathRoutine;
    From: Integer;          // index of the step before; NO_STEP for the start
    Via: TPathNode;         // the call in the step before
    Start: Integer;
  end;

  { A worker that needs the main thread. }
  TNeed = record
    Start: Integer;         // index into FWorkers
    Routine: TPathRoutine;
    Node: TPathNode;
    Way: string;
    Held: TArray<THeldLock>;
    WaitsFor: Int64;        // the class of the thread a WaitFor waits for; 0 = Synchronize or SendMessage
    function Shown: string;
    function At: string;
  end;

  { A place where the main thread waits. }
  TWait = record
    Routine: TPathRoutine;
    Node: TPathNode;
    Way: string;
    Place: TLockPlace;
    IsShared: Boolean;
    ThreadClass: Int64;     // of the thread whose handle is waited for; 0 = a lock
    ThreadShown: string;
  end;

  TDeadlockRun = class  // dl:ok high-response@8dec -- REVIEWED 2026-12-25 DEAD28: one run of one rule: workers, main starts and waits share the lists it is built from
  strict private
    FPaths: TCallPaths;
    FScope: TFlowScope;
    FLife: TFlowLifeCycle;
    FLocks: TLockPlaces;
    FUi: TUiStarts;
    FThreads: TDictionary<string, Boolean>;
    FCreated: TDictionary<Int64, Integer>;      // class -> places that create an object
    FNear: TDictionary<Int64, Integer>;
    FWorkers: TList<TStart>;
    FMains: TList<TStart>;
    FNeeds: TList<TNeed>;
    FWaits: TList<TWait>;
    FStack: TList<TPathNode>;
    FCallers: TList<TPathRoutine>;
    FSeen: TDictionary<string, Boolean>;
    procedure AddCreated(const AName: string; AFileId: Int64);
    procedure LoadCreated;
    procedure LoadLambdas;
    procedure LoadWorkers;
    procedure LoadMains;
    function IsThread(AClassId: Int64): Boolean;
    function ExecuteOf(AClassId: Int64): Int64;
    function IsFormWindow(ARoutine: TPathRoutine; const AWindow: TTSNode): Boolean;
    function ThreadAt(ARoutine: TPathRoutine; const ANode: TTSNode): Int64;
    function NeedsMain(ARoutine: TPathRoutine; const ANode: TPathNode; out AWaitsFor: Int64): Boolean;
    procedure Follow(AStart: Integer; ARoutine: TPathRoutine; const ALambda: TTSNode; const AHeld: TArray<THeldLock>);
    function KnowsItsThread(ARoutine: TPathRoutine): Boolean;
    procedure AddWaits(ASteps: TList<TStep>; AAt: Integer);
    procedure FindWaits;
    function IsSameLock(const AWait: TWait; const AHeld: THeldLock; AStart: Integer): Boolean;
    function EndNeeds(AClassId: Int64; out ANeed: TNeed): Boolean;
    function LockWaits(const ANeed: TNeed; const AHeld: THeldLock): TArray<TWait>;
    function NeedsUnder(const AHeld: THeldLock): Integer;
    function Finding(const ARule: string; ARoutine: TPathRoutine; const ANode: TPathNode; const AMessage: string): TLintFinding;
  public
    constructor Create(APaths: TCallPaths);
    destructor Destroy; override;
    function Run(AWantMain, AWantWaitFor: Boolean): TArray<TLintFinding>;
  end;

function PlaceText(const APath: string; ALine: Integer): string;
begin
  Result:= Format('%s:%d', [ExtractFileName(APath), ALine]);
end;

function TNeed.Shown: string;
begin
  Result:= Routine.Calls[Node.Call].Shown;
end;

function TNeed.At: string;
begin
  Result:= PlaceText(Routine.Path, Routine.Calls[Node.Call].Line);
end;

constructor TDeadlockRun.Create(APaths: TCallPaths);
begin
  inherited Create;
  FPaths:= APaths;
  FScope:= TFlowScope.Create(APaths);
  FLife:= TFlowLifeCycle.Create(FScope, nil);   // only Handover is asked, it needs no events
  FLocks:= TLockPlaces.Create(FScope);
  FUi:= TUiStarts.Create(APaths);
  FThreads:= TDictionary<string, Boolean>.Create;
  FCreated:= TDictionary<Int64, Integer>.Create;
  FWorkers:= TList<TStart>.Create;
  FMains:= TList<TStart>.Create;
  FNeeds:= TList<TNeed>.Create;
  FWaits:= TList<TWait>.Create;
  FStack:= TList<TPathNode>.Create;
  FCallers:= TList<TPathRoutine>.Create;
  FSeen:= TDictionary<string, Boolean>.Create;
end;

destructor TDeadlockRun.Destroy;
begin
  FSeen.Free;
  FCallers.Free;
  FStack.Free;
  FWaits.Free;
  FNeeds.Free;
  FMains.Free;
  FWorkers.Free;
  FNear.Free;
  FCreated.Free;
  FThreads.Free;
  FUi.Free;
  FLocks.Free;
  FLife.Free;
  FScope.Free;
  inherited Destroy;
end;

{ ---------- where threads begin ---------- }

procedure TDeadlockRun.AddCreated(const AName: string; AFileId: Int64);
var
  LCount: Integer;
begin
  var LClass: Int64:= FScope.TypeNamed(AName, AFileId).ClassId;
  if LClass = 0 then Exit;
  if not FCreated.TryGetValue(LClass, LCount) then LCount:= 0;
  FCreated.AddOrSetValue(LClass, LCount + 1);
end;

procedure TDeadlockRun.LoadCreated;
begin
  for var LSql: string in TArray<string>.Create(SQL_CREATED, SQL_CREATED_FORMS) do
    PathQuery(FPaths.Ctx, LSql,
      procedure(ARow: TArray<string>)
      begin
        AddCreated(ARow[0], StrToInt64(ARow[1]));
      end);
end;

function TDeadlockRun.IsThread(AClassId: Int64): Boolean;
begin
  Result:= FThreads.ContainsKey(LowerCase(FScope.OutsideOf(AClassId)));
  for var LId: Int64 in FScope.ChainOf(AClassId) do Result:= Result or FThreads.ContainsKey(LowerCase(FScope.ClassName(LId)));
end;

{ The Execute with a body that runs for an object of a thread class; 0 = none, or no thread class. }
function TDeadlockRun.ExecuteOf(AClassId: Int64): Int64;
var
  LMember: TFlowMember;
  LRoutine: TPathRoutine;
begin
  Result:= 0;
  if (AClassId <> 0) and IsThread(AClassId) and FScope.FindMember(AClassId, EXECUTE, LMember) and FPaths.Find(LMember.Id, LRoutine) then
    Result:= LMember.Id;
end;

{ The anonymous methods that are handed to a new thread, or to the main thread. }
procedure TDeadlockRun.LoadLambdas;
var
  LCall: TTSNode;
  LStart: TStart;
begin
  for var LRoutine: TPathRoutine in FPaths.Routines do
  begin
    var LIsWanted: Boolean:= False;
    for var LPathCall: TPathCall in LRoutine.Calls do
    begin
      var LIsStarter: Boolean:= StartsText('TTask', LPathCall.Receiver) or StartsText('TParallel', LPathCall.Receiver) or
        StartsText(THREAD_CLASS, LPathCall.Receiver);
      LIsWanted:= LIsWanted or MatchText(LPathCall.Name, TO_MAIN) or LIsStarter and MatchText(LPathCall.Name, TO_THREAD);
    end;
    if not LIsWanted then Continue;
    var LFile: TThrbFile:= nil;
    var LLambdas: TList<TTSNode>:= TList<TTSNode>.Create;
    try
      V210Collect(FPaths.Body(LRoutine), V210_LAMBDA, LLambdas);
      if LLambdas.Count > 0 then LFile:= TThrbFile.Create(LRoutine.Path, nil, 0, nil);
      for var LLambda: TTSNode in LLambdas do
      begin
        LStart.Routine:= LRoutine;
        LStart.Lambda:= LLambda;
        LStart.Shown:= Format(IN_LAMBDA, [LRoutine.ShortName]);
        case ThrbLambdaKind(LFile, LLambda, LCall) of
          tlkTask, tlkTaskInLoop, tlkParallelFor: FWorkers.Add(LStart);
          tlkMainThread: FMains.Add(LStart);
        else
          { a bare Synchronize or Queue in a thread class }
          if not LCall.IsNull and (FLife.Handover(LRoutine, LCall) in [fhWait, fhLater]) then FMains.Add(LStart);
        end;
      end;
    finally
      LLambdas.Free;
      LFile.Free;
    end;
  end;
end;

procedure TDeadlockRun.LoadWorkers;
var
  LStart: TStart;
begin
  FThreads.Add(LowerCase(THREAD_CLASS), True);
  for var LName: string in FPaths.Ctx.Store.FindDescendantNames(THREAD_CLASS) do FThreads.AddOrSetValue(LowerCase(LName), True);
  LoadCreated;
  var LSeen: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
  try
    for var LClass: Int64 in FCreated.Keys do LSeen.TryAdd(ExecuteOf(LClass), True);
    LStart:= Default(TStart);
    for var LRoutine: TPathRoutine in FPaths.Routines do
      if LSeen.ContainsKey(LRoutine.Id) then
      begin
        LStart.Routine:= LRoutine;
        LStart.Shown:= LRoutine.ShortName;
        FWorkers.Add(LStart);
      end;
  finally
    LSeen.Free;
  end;
end;

procedure TDeadlockRun.LoadMains;
var
  LSeen: TDictionary<Int64, Boolean>;
  LEvent: string;

  procedure Add(ARoutine: TPathRoutine; const AShown: string);
  begin
    if not LSeen.TryAdd(ARoutine.Id, True) then Exit;
    var LStart: TStart:= Default(TStart);
    LStart.Routine:= ARoutine;
    LStart.Shown:= AShown;
    FMains.Add(LStart);
  end;

  procedure AddRows(const ASql: string; AIsWindow: Boolean);
  var
    LFound: TArray<TPathRoutine>;
  begin
    LFound:= nil;
    PathQuery(FPaths.Ctx, ASql,
      procedure(ARow: TArray<string>)
      var
        LRoutine: TPathRoutine;
      begin
        if FPaths.Find(StrToInt64(ARow[0]), LRoutine) and (not AIsWindow or FUi.IsWindowClass(LRoutine.OwnerId)) then
          LFound:= LFound + [LRoutine];
      end);
    for var LEntry: TPathRoutine in LFound do Add(LEntry, LEntry.ShortName);
  end;

begin
  LSeen:= TDictionary<Int64, Boolean>.Create;
  var LHandlers: TDictionary<Int64, string>:= FUi.Handlers(True);
  try
    for var LRoutine: TPathRoutine in FPaths.Routines do
      if LHandlers.TryGetValue(LRoutine.Id, LEvent) then Add(LRoutine, Format('%s (%s)', [LRoutine.ShortName, LEvent]));
    AddRows(SQL_WINDOW_ROUTINES, True);
    AddRows(SQL_CALLBACKS, False);
  finally
    LHandlers.Free;
    LSeen.Free;
  end;
end;

{ ---------- the worker ---------- }

{ `frmMain.Handle`, `frmMain.Memo1.Handle`: a window of a form of the project. }
function TDeadlockRun.IsFormWindow(ARoutine: TPathRoutine; const AWindow: TTSNode): Boolean;
begin
  Result:= False;
  var LNode: TTSNode:= V210Unwrap(AWindow);
  if (LNode.NodeType <> V210_DOT) or not SameText(FScope.Text(ARoutine, LNode.ChildByField(V210_F_RHS)), WORD_HANDLE) then Exit;
  LNode:= LNode.ChildByField(V210_F_LHS);
  while not LNode.IsNull do
  begin
    if FUi.IsWindowClass(FScope.TypeOf(ARoutine, LNode).ClassId) then Exit(True);
    if LNode.NodeType <> V210_DOT then Exit;
    LNode:= LNode.ChildByField(V210_F_LHS);
  end;
end;

{ The class of the thread an expression names; 0 = no thread of the project. }
function TDeadlockRun.ThreadAt(ARoutine: TPathRoutine; const ANode: TTSNode): Int64;
begin
  Result:= if ANode.IsNull then 0 else FScope.TypeOf(ARoutine, ANode).ClassId;
  if ExecuteOf(Result) = 0 then Result:= 0;
end;

function TDeadlockRun.NeedsMain(ARoutine: TPathRoutine; const ANode: TPathNode; out AWaitsFor: Int64): Boolean;
begin
  AWaitsFor:= 0;
  Result:= False;
  var LCall: TPathCall:= ARoutine.Calls[ANode.Call];
  var LUp: TTSNode:= ANode.Node.Parent;
  if SameText(LCall.Name, NAME_SYNCHRONIZE) then
  begin
    if LCall.TargetName <> '' then Exit(PathNameIs(LCall.TargetName, ['classes.tthread.synchronize']));
    if LUp.NodeType = V210_DOT then LUp:= LUp.Parent;
    Result:= not LUp.IsNull and (LUp.NodeType = V210_CALL) and (FLife.Handover(ARoutine, LUp) = fhWait);
  end
  else if MatchText(LCall.Name, SENDS) then
  begin
    var LArgs: TArray<TTSNode>:= PathArgsOf(ANode.Node);
    Result:= (LCall.TargetId = 0) and (LArgs <> nil) and IsFormWindow(ARoutine, LArgs[0]);
  end
  else if SameText(LCall.Name, NAME_WAITFOR) and (LUp.NodeType = V210_DOT) then
  begin
    AWaitsFor:= ThreadAt(ARoutine, LUp.ChildByField(V210_F_LHS));
    Result:= AWaitsFor <> 0;
  end;
end;

{ Walks the calls of a worker. AHeld: the locks held when ARoutine starts, seen from the start of the worker. }
procedure TDeadlockRun.Follow(AStart: Integer; ARoutine: TPathRoutine; const ALambda: TTSNode; const AHeld: TArray<THeldLock>);
var
  LNeed: TNeed;
  LTarget: TPathRoutine;
begin
  var LTrails: TArray<string>:= nil;
  for var LLock: THeldLock in AHeld do LTrails:= LTrails + [LLock.Place.Trail];
  if not FSeen.TryAdd(Format('%d:%d%s', [AStart, ARoutine.Id, string.Join(',', LTrails)]), True) then Exit;
  for var LNode: TPathNode in FPaths.NodesOf(ARoutine) do
  begin
    if not IsSameLambda(LambdaAround(LNode.Node), ALambda) then Continue;
    var LIsNeed: Boolean:= NeedsMain(ARoutine, LNode, LNeed.WaitsFor);
    var LIsCall: Boolean:= not LIsNeed and (FStack.Count < DEADLOCK_DEPTH) and
      FNear.ContainsKey(ARoutine.Calls[LNode.Call].TargetId) and FPaths.Find(ARoutine.Calls[LNode.Call].TargetId, LTarget);
    if not (LIsNeed or LIsCall) then Continue;
    var LHeld: TArray<THeldLock>:= AHeld;
    var LOwn: Integer:= FLocks.HeldAt(ARoutine, LNode, LHeld);
    for var I: Integer:= LOwn to High(LHeld) do
      for var LStep: Integer:= FStack.Count - 1 downto 0 do
        LHeld[I].Place:= FLocks.FromCaller(FCallers[LStep], FStack[LStep], LHeld[I].Place);
    if LIsNeed then
    begin
      LNeed.Start:= AStart;
      LNeed.Routine:= ARoutine;
      LNeed.Node:= LNode;
      LNeed.Held:= LHeld;
      LNeed.Way:= FWorkers[AStart].Shown;
      for var I: Integer:= 1 to FCallers.Count - 1 do LNeed.Way:= LNeed.Way + STEP_SEP + FCallers[I].ShortName;
      if FCallers.Count > 0 then LNeed.Way:= LNeed.Way + STEP_SEP + ARoutine.ShortName;
      FNeeds.Add(LNeed);
    end
    else
    begin
      FStack.Add(LNode);
      FCallers.Add(ARoutine);
      Follow(AStart, LTarget, Default(TTSNode), LHeld);
      FCallers.Delete(FCallers.Count - 1);
      FStack.Delete(FStack.Count - 1);
    end;
  end;
end;

{ ---------- the main thread ---------- }

function TDeadlockRun.KnowsItsThread(ARoutine: TPathRoutine): Boolean;
begin
  Result:= ContainsText(CmpText(FPaths.SourceOf(ARoutine), FPaths.Body(ARoutine)), WORD_MAIN_THREAD);
end;

{ The waits written in the routine of one step. }
procedure TDeadlockRun.AddWaits(ASteps: TList<TStep>; AAt: Integer);
var
  LWait: TWait;
  LValue: Int64;
  LHandle: TTSNode;

  { T.Handle }
  function NamesHandle: Boolean;
  begin
    Result:= (LHandle.NodeType = V210_DOT) and SameText(FScope.Text(LWait.Routine, LHandle.ChildByField(V210_F_RHS)), WORD_HANDLE);
  end;

begin
  var LStep: TStep:= ASteps[AAt];
  var LLambda: TTSNode:= if LStep.From = NO_STEP then FMains[LStep.Start].Lambda else Default(TTSNode);
  for var LNode: TPathNode in FPaths.NodesOf(LStep.Routine) do
  begin
    if not IsSameLambda(LambdaAround(LNode.Node), LLambda) then Continue;
    LWait:= Default(TWait);
    LWait.Routine:= LStep.Routine;
    LWait.Node:= LNode;
    var LCall: TPathCall:= LStep.Routine.Calls[LNode.Call];
    if MatchText(LCall.Name, HANDLE_WAITS) then
    begin
      var LArgs: TArray<TTSNode>:= PathArgsOf(LNode.Node);
      if (LCall.TargetId <> 0) or (Length(LArgs) < 2) then Continue;
      var LTime: string:= Trim(CmpText(FPaths.SourceOf(LStep.Routine), LArgs[1]));
      var LForEver: Boolean:= SameText(CmpLeaf(LTime), WORD_INFINITE);
      if CmpIntLiteral(LTime, LValue) then LForEver:= (LValue = INFINITE_VALUES[0]) or (LValue = INFINITE_VALUES[1]);
      LHandle:= V210Unwrap(LArgs[0]);
      { H:= T.Handle }
      if (LHandle.NodeType = V210_IDENT) and not FScope.OnlyValue(LStep.Routine, FScope.Text(LStep.Routine, LHandle), LHandle) then Continue;
      if not (LForEver and NamesHandle) then Continue;
      LWait.ThreadClass:= ThreadAt(LStep.Routine, LHandle.ChildByField(V210_F_LHS));
      LWait.ThreadShown:= FScope.Text(LStep.Routine, LHandle.ChildByField(V210_F_LHS));
      if LWait.ThreadClass = 0 then Continue;
    end
    else
    begin
      var LAct: TLockAct:= FLocks.ActAt(LStep.Routine, LNode, LWait.Place);
      if LAct not in [laTake, laShare] then Continue;
      LWait.IsShared:= LAct = laShare;
    end;
    var LAt: Integer:= AAt;
    LWait.Way:= '';
    while ASteps[LAt].From <> NO_STEP do
    begin
      LWait.Way:= STEP_SEP + ASteps[LAt].Routine.ShortName + LWait.Way;
      LWait.Place:= FLocks.FromCaller(ASteps[ASteps[LAt].From].Routine, ASteps[LAt].Via, LWait.Place);
      LAt:= ASteps[LAt].From;
    end;
    LWait.Way:= FMains[LStep.Start].Shown + LWait.Way;
    FWaits.Add(LWait);
  end;
end;

{ Breadth first from every start of the main thread: each routine once, by the shortest way. }
procedure TDeadlockRun.FindWaits;
var
  LTarget: TPathRoutine;
  LStep: TStep;
begin
  var LNear: TDictionary<Int64, Integer>:= FPaths.Distances(
    function(const ACall: TPathCall): Boolean
    begin
      Result:= MatchText(ACall.Name, TAKES) or MatchText(ACall.Name, HANDLE_WAITS);
    end, DEADLOCK_DEPTH);
  var LSeen: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
  var LSteps: TList<TStep>:= TList<TStep>.Create;
  try
    LStep:= Default(TStep);
    LStep.From:= NO_STEP;
    for var I: Integer:= 0 to FMains.Count - 1 do
    begin
      LStep.Start:= I;
      LStep.Routine:= FMains[I].Routine;
      if not LNear.ContainsKey(LStep.Routine.Id) or KnowsItsThread(LStep.Routine) then Continue;
      if FMains[I].Lambda.IsNull then LSeen.TryAdd(LStep.Routine.Id, True);
      LSteps.Add(LStep);
    end;
    var LAt: Integer:= 0;
    while LAt < LSteps.Count do
    begin
      AddWaits(LSteps, LAt);
      var LFrom: TStep:= LSteps[LAt];
      var LLambda: TTSNode:= if LFrom.From = NO_STEP then FMains[LFrom.Start].Lambda else Default(TTSNode);
      for var LNode: TPathNode in FPaths.NodesOf(LFrom.Routine) do
      begin
        if not IsSameLambda(LambdaAround(LNode.Node), LLambda) or not FPaths.Find(LFrom.Routine.Calls[LNode.Call].TargetId, LTarget) then Continue;
        if not LNear.ContainsKey(LTarget.Id) or not LSeen.TryAdd(LTarget.Id, True) or KnowsItsThread(LTarget) then Continue;
        LStep.Routine:= LTarget;
        LStep.From:= LAt;
        LStep.Via:= LNode;
        LStep.Start:= LFrom.Start;
        LSteps.Add(LStep);
      end;
      Inc(LAt);
    end;
  finally
    LSteps.Free;
    LSeen.Free;
    LNear.Free;
  end;
end;

{ ---------- both together ---------- }

function TDeadlockRun.IsSameLock(const AWait: TWait; const AHeld: THeldLock; AStart: Integer): Boolean;
begin
  var LMain: TLockPlace:= AWait.Place;
  var LWorker: TLockPlace:= AHeld.Place;
  Result:= False;
  if (AWait.ThreadClass <> 0) or (LMain.DeclId <> LWorker.DeclId) or (LMain.IsMonitor <> LWorker.IsMonitor) or
    AWait.IsShared and AHeld.IsShared then Exit;
  if (LMain.OwnerId = 0) or (LMain.Root = lrGlobal) and (LWorker.Root = lrGlobal) and (LMain.Trail = LWorker.Trail) then Exit(True);
  { the worker's own object: every object of the class has a worker that locks its own field }
  var LIsOwn: Boolean:= (LWorker.Root = lrSelf) and LMain.Trail.EndsWith(LWorker.Trail);
  var LObjects: Integer:= 0;
  for var LClass: TPair<Int64, Integer> in FCreated do
  begin
    if FScope.DescendsFrom(LClass.Key, LMain.OwnerId) then Inc(LObjects, LClass.Value);
    if LIsOwn and FScope.DescendsFrom(LClass.Key, LWorker.FirstOwnerId) and
      not FScope.DescendsFrom(LClass.Key, FWorkers[AStart].Routine.OwnerId) then LIsOwn:= False;
  end;
  Result:= LIsOwn or (LObjects = 1);
end;

{ The first place where a thread of a class needs the main thread. }
function TDeadlockRun.EndNeeds(AClassId: Int64; out ANeed: TNeed): Boolean;
begin
  Result:= False;
  var LExecute: Int64:= ExecuteOf(AClassId);
  for var LNeed: TNeed in FNeeds do
  begin
    ANeed:= LNeed;
    if (LNeed.WaitsFor = 0) and (FWorkers[LNeed.Start].Routine.Id = LExecute) and FWorkers[LNeed.Start].Lambda.IsNull then Exit(True);
  end;
end;

function TDeadlockRun.LockWaits(const ANeed: TNeed; const AHeld: THeldLock): TArray<TWait>;
begin
  Result:= nil;
  for var LWait: TWait in FWaits do
    if IsSameLock(LWait, AHeld, ANeed.Start) then Result:= Result + [LWait];
end;

{ The places that need the main thread while a lock taken at one place is held. }
function TDeadlockRun.NeedsUnder(const AHeld: THeldLock): Integer;
begin
  var LPlaces: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var LNeed: TNeed in FNeeds do
      for var LHeld: THeldLock in LNeed.Held do
        if (LNeed.WaitsFor = 0) and (LHeld.Place.DeclId = AHeld.Place.DeclId) and (LHeld.Line = AHeld.Line) and (LHeld.Path = AHeld.Path) then
          LPlaces.AddOrSetValue(LNeed.At, True);
    Result:= LPlaces.Count;
  finally
    LPlaces.Free;
  end;
end;

function TDeadlockRun.Finding(const ARule: string; ARoutine: TPathRoutine; const ANode: TPathNode; const AMessage: string): TLintFinding;
begin
  var LCall: TPathCall:= ARoutine.Calls[ANode.Call];
  Result:= Default(TLintFinding);
  Result.RuleId:= ARule;
  Result.Severity:= FPaths.Ctx.Cfg.ApplySeverity(ARule, SEVERITY);
  Result.FilePath:= ARoutine.Path;
  Result.StartLine:= LCall.Line;
  Result.StartCol:= LCall.Col;
  Result.EndLine:= LCall.Line;
  Result.EndCol:= LCall.Col + Length(LCall.Name);
  Result.Message:= AMessage;
end;

function TDeadlockRun.Run(AWantMain, AWantWaitFor: Boolean): TArray<TLintFinding>;
var
  LEnd: TNeed;
begin
  Result:= nil;
  if not (FPaths.Ctx.Store as TSQLiteSymbolStore).HasIndirectEdges then Exit;
  FNear:= FPaths.Distances(
    function(const ACall: TPathCall): Boolean
    begin
      Result:= MatchText(ACall.Name, SENDS) or MatchText(ACall.Name, [NAME_SYNCHRONIZE, NAME_WAITFOR]);
    end, DEADLOCK_DEPTH);
  LoadWorkers;
  LoadLambdas;
  for var I: Integer:= 0 to FWorkers.Count - 1 do
    if FNear.ContainsKey(FWorkers[I].Routine.Id) then Follow(I, FWorkers[I].Routine, FWorkers[I].Lambda, nil);
  if FNeeds.Count = 0 then Exit;
  LoadMains;
  FindWaits;
  FSeen.Clear;
  for var LNeed: TNeed in FNeeds do
    for var LHeld: THeldLock in LNeed.Held do
    begin
      var LWaits: TArray<TWait>:= LockWaits(LNeed, LHeld);
      var LTaken: string:= PlaceText(LHeld.Path, LHeld.Line);
      if (LWaits = nil) or not FSeen.TryAdd(Format('%s %d %d', [LTaken, LHeld.Place.DeclId, LNeed.WaitsFor]), True) then Continue;
      var LFirst: TWait:= LWaits[0];
      if LNeed.WaitsFor = 0 then
      begin
        if not AWantMain then Continue;
        var LMessage: string:= Format(MSG_LOCK, [LFirst.Way, LFirst.Place.Shown, LNeed.Way, LTaken, LNeed.Shown, LNeed.At]);
        if Length(LWaits) > 1 then LMessage:= LMessage + Format(MSG_MORE, [Length(LWaits)]);
        var LNeeds: Integer:= NeedsUnder(LHeld);
        if LNeeds > 1 then LMessage:= LMessage + Format(MSG_MORE_NEEDS, [LNeeds]);
        Result:= Result + [Finding(RULE_MAIN_DEADLOCK, LFirst.Routine, LFirst.Node, LMessage + MSG_ADVICE)];
      end
      else if AWantWaitFor and EndNeeds(LNeed.WaitsFor, LEnd) then
        Result:= Result + [Finding(RULE_WAITFOR_SYNCHRONIZE, LNeed.Routine, LNeed.Node, Format(MSG_WAITFOR, [LNeed.Way, LHeld.Place.Shown, LTaken,
          FScope.ClassName(LNeed.WaitsFor), LEnd.Shown, LEnd.At, PlaceText(LFirst.Routine.Path, LFirst.Routine.Calls[LFirst.Node.Call].Line), LFirst.Way]))];
    end;
  var LRule: string:= if AWantMain then RULE_MAIN_DEADLOCK else RULE_WAITFOR_SYNCHRONIZE;
  for var LWait: TWait in FWaits do
    if (LWait.ThreadClass <> 0) and EndNeeds(LWait.ThreadClass, LEnd) then
      Result:= Result + [Finding(LRule, LWait.Routine, LWait.Node,
        Format(MSG_THREAD, [LWait.Way, LWait.ThreadShown, LEnd.Shown, LEnd.At]) + MSG_ADVICE_THREAD)];
  TArray.Sort<TLintFinding>(Result, TComparer<TLintFinding>.Construct(
    function(const ALeft, ARight: TLintFinding): Integer
    begin
      Result:= CompareText(ALeft.FilePath, ARight.FilePath);
      if Result = 0 then Result:= ALeft.StartLine - ARight.StartLine;
      if Result = 0 then Result:= CompareText(ALeft.Message, ARight.Message);
    end));
end;

function MainThreadDeadlocks(APaths: TCallPaths; AWantMain, AWantWaitFor: Boolean): TArray<TLintFinding>;
begin
  var LRun: TDeadlockRun:= TDeadlockRun.Create(APaths);
  try
    Result:= LRun.Run(AWantMain, AWantWaitFor);
  finally
    LRun.Free;
  end;
end;

end.
