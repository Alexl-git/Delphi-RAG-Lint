unit DRagLint.V270.LockOrders;

{ 2.9 -- two locks in opposite order, and callbacks that run while a lock is held; for `flow --deadlocks`.

  An order is one place that waits for lock B while it holds lock A: the take of B stands there, or in a routine that is
  called there. Two orders A-B and B-A are a deadlock when two threads run them and both mean the same two locks. That is
  proved here only when
    * a way of sure calls leads from the start of one thread to the first place, and from the start of another to the second;
    * both locks are the same variables, reached the same way from a unit variable;
    * nobody on these ways holds a third lock at both places, holds the second lock already, or asks for MainThreadID.
  Everything else with two opposite orders is possible, and the item says what is missing.

  A callback under a lock runs code nobody sees at that place. Its known handlers are looked up: the anonymous methods and
  routines the project assigns to the variable or field. When one of them takes a lock in the opposite order, or calls
  Synchronize, the item names it; when none does, the item says so. A callback that comes in as a parameter has no known
  handler. }

interface

uses
  System.Generics.Collections
  , DRagLint.V270.ThreadStarts
  , DRagLint.V270.DeadlockItems
  ;

const
  /// <summary>How many calls away a second lock, or the start of a thread, is looked for.</summary>
  LOCK_ORDER_DEPTH = 8;

/// <summary>Finds the pairs of opposite lock orders and the callbacks that run while a lock is held.</summary>
/// <param name="AStarts">Where the threads of the project begin.</param>
/// <returns>Items of the kinds dkLockOrder and dkCallback; nil when none.</returns>
/// <remarks>Read-only: reads the index and the sources.</remarks>
function LockOrderItems(AStarts: TThreadStarts): TArray<TDeadlockItem>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Math
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the node kinds this unit reads; there is one table of them
  , DRagLint.V270.CallPaths
  , DRagLint.V270.LockPlaces
  , DRagLint.Query.Flow.Scope
  ;

const
  NO_STEP = -1;
  MAX_WAYS = 40;        { ways from starts of threads that are tried for one place }
  NAME_SYNCHRONIZE = 'Synchronize';
  TAKES: array[0..6] of string = ('Enter', 'Acquire', 'BeginWrite', 'BeginRead', 'LockList', 'EnterCriticalSection', 'MonitorEnter');
  TWO_LOCKS = '%s and %s';
  SAME_VARIABLES = 'both sides name the same two variables, reached the same way';
  NOT_THREADS = 'not proved that two threads run the two places: no sure way from the starts of two different threads to both';
  NOT_OBJECT = 'not proved that both sides mean the locks of one object';
  NOT_APART = 'on the ways found a third lock, a lock held already or a question for MainThreadID can keep the two sides apart';
  CALLBACK = 'the code behind %s';
  WHY_NO_HANDLER = 'nothing is known about the code that runs here: no handler was found in the project';
  WHY_PARAMETER = 'the code that runs here comes in as a parameter';
  WHY_OPEN = 'not every assigned handler could be followed';
  WHY_LIGHT = 'the index does not hold the assignments of every file, so a handler can be missing';
  WHY_HANDLER = 'a known handler can wait for another thread; not proved that this thread needs the lock at that moment';
  WHY_CHECKED = 'on the calls the index is sure of, the known handlers take no lock in the opposite order and call no Synchronize';
  NOTE_HANDLER = 'handler: %s (assigned at %s)';
  NOTE_TAKES = '  takes %s at %s';
  NOTE_OPPOSITE = '  opposite order: %s holds %s (%s) and waits for %s at %s';
  NOTE_SYNCHRONIZE = '  calls Synchronize at %s';
  NOTE_UNKNOWN = 'not followed: %s at %s';
  WORD_NIL = 'nil';
  IN_LAMBDA = 'anonymous method in %s';

  { a call of a variable, field, property or parameter }
  SQL_CALLBACKS =
    'SELECT r.enclosing_symbol_id, r.start_line, r.start_col, s.id, s.kind, COALESCE(a.id, 0) FROM refs r ' +
    'LEFT JOIN member_accesses m ON m.ref_id = r.id AND m.accessor_kind = ''field'' ' +
    'LEFT JOIN symbols a ON a.id = m.accessor_symbol_id JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE r.kind = ''call'' AND s.kind IN (''var'', ''field'', ''property'', ''param'', ''local_var'') AND r.enclosing_symbol_id IS NOT NULL ' +
    'ORDER BY r.enclosing_symbol_id, r.start_line, r.start_col';
  { assignments are told from reads in the syntax; a name the index could not bind may be this one }
  SQL_WRITES =
    'SELECT DISTINCT r.enclosing_symbol_id, r.start_line, r.start_col, r.symbol_id IS NOT NULL FROM refs r LEFT JOIN member_accesses m ' +
    'ON m.ref_id = r.id AND m.accessor_kind = ''field'' WHERE (r.symbol_id = %0:d OR m.accessor_symbol_id = %0:d OR ' +
    'r.symbol_id IS NULL AND r.kind <> ''call'' AND lower(r.name_text) = %1:s) AND r.enclosing_symbol_id IS NOT NULL';
  SQL_FORM_EVENTS =
    'SELECT DISTINCT target_symbol_id, via_text FROM indirect_edges WHERE kind = ''dfm-event'' AND (via_text LIKE ''%%.'' || %0:s OR via_text LIKE ''%%.'' || %1:s)';
  SQL_ROUTINE_AT =
    'SELECT s.id FROM refs r JOIN symbols s ON s.id = r.symbol_id WHERE r.enclosing_symbol_id = %d AND r.start_line = %d ' +
    'AND r.start_col = %d AND s.kind IN (''procedure'', ''function'', ''method'')';

type
  { A lock that is waited for, seen from the routine a search began in. }
  TTake = record
    Place: TLockPlace;
    IsShared: Boolean;
    At: TCodePlace;
    Way: string;                // ' > A > B', '' = in the routine itself
    Kept: TArray<THeldLock>;    // of the locks held at the start of the search, those still held here
  end;

  TOrder = record
    Routine: TPathRoutine;
    Node: TPathNode;            // the take of the second lock, or the call that leads to it
    First: THeldLock;
    Second: TTake;
    Others: TArray<Int64>;      // further locks held at the place
  end;

  TStep = record
    Routine: TPathRoutine;
    Lambda: TTSNode;
    From: Integer;
    Via: TPathNode;
    Held: TArray<THeldLock>;
  end;

  { A way from the start of a thread to a routine. }
  TThreadWay = record
    IsMain: Boolean;
    Start: Integer;
    Steps: TArray<TStep>;       // the start first
    function Shown(const AStartShown: string): string;
  end;

  TCallback = record
    Routine: TPathRoutine;
    Node: TPathNode;
    DeclId: Int64;
    IsParam: Boolean;
    Held: TArray<THeldLock>;
  end;

  { What is known about the handlers of one callback. }
  THandlers = record
    Held: TArray<THeldLock>;    // at the callback
    Count: Integer;
    IsOpen: Boolean;            // an assignment whose code is not known
    CanWait: Boolean;           // for a thread that needs one of the held locks
    Notes: TArray<string>;
    procedure Add(const AShown, AAt: string);
  end;

  TLockOrderRun = class
  strict private
    FStarts: TThreadStarts;
    FScope: TFlowScope;
    FPaths: TCallPaths;
    FLocks: TLockPlaces;
    FNear: TDictionary<Int64, Integer>;
    FOrders: TList<TOrder>;
    FItems: TList<TDeadlockItem>;
    FHasLight: Boolean;
    FWays: TObjectDictionary<Int64, TList<TThreadWay>>;
    function TakesFrom(ARoutine: TPathRoutine; const ALambda: TTSNode; const AHeld: TArray<THeldLock>; out ASynchronize: TCodePlace): TArray<TTake>;
    procedure AddOrder(ARoutine: TPathRoutine; const ANode: TPathNode; const AHeld: TArray<THeldLock>; const ATake: TTake);
    procedure FindOrders;
    procedure WalkStart(AIsMain: Boolean; AStart: Integer);
    procedure FindWays;
    function PlaceFromStart(const AWay: TThreadWay; const APlace: TLockPlace): TLockPlace;
    function ProvenSide(const AOrder: TOrder; const AWay: TThreadWay; out ASide: TDeadlockSide; out ALocks: TArray<string>; out AHeld: TArray<Int64>): Boolean;
    function Judge(const ALeft, ARight: TOrder): TDeadlockItem;
    procedure FindPairs;
    function CallbacksUnderLock: TArray<TCallback>;
    procedure JudgeHandler(var AState: THandlers; ARoutine: TPathRoutine; const ALambda: TTSNode);
    procedure AddAssigned(var AState: THandlers; AWriter: TPathRoutine; ALine, ACol: Integer; ASure: Boolean);
    procedure AddHandlers(const ACallback: TCallback; const AName: string; var AItem: TDeadlockItem);
    function HasLightFiles: Boolean;
    procedure FindCallbacks;
  public
    constructor Create(AStarts: TThreadStarts);
    destructor Destroy; override;
    function Run: TArray<TDeadlockItem>;
  end;

{ The part of a way after its start. }
function TThreadWay.Shown(const AStartShown: string): string;
begin
  var LNames: TArray<string>:= [AStartShown];
  for var I: Integer:= 1 to High(Steps) do LNames:= LNames + [Steps[I].Routine.ShortName];
  Result:= string.Join(WAY_SEP, LNames);
end;

function HasDecl(const AIds: TArray<Int64>; AId: Int64): Boolean;
begin
  Result:= False;
  for var LId: Int64 in AIds do Result:= Result or (LId = AId);
end;

{ One lock, whatever object it belongs to. }
function IsSameDecl(const ALeft, ARight: TLockPlace): Boolean;
begin
  Result:= (ALeft.DeclId = ARight.DeclId) and (ALeft.IsMonitor = ARight.IsMonitor);
end;

{ The key of a lock that is the same object for every thread; '' = the object is not known. }
function GlobalKey(const APlace: TLockPlace): string;
begin
  Result:= if APlace.Root = lrGlobal then APlace.Trail else '';
end;

constructor TLockOrderRun.Create(AStarts: TThreadStarts);
begin
  inherited Create;
  FStarts:= AStarts;
  FScope:= AStarts.Scope;
  FPaths:= FScope.Paths;
  FLocks:= TLockPlaces.Create(FScope);
  FOrders:= TList<TOrder>.Create;
  FItems:= TList<TDeadlockItem>.Create;
  FWays:= TObjectDictionary<Int64, TList<TThreadWay>>.Create([doOwnsValues]);
end;

destructor TLockOrderRun.Destroy;
begin
  FWays.Free;
  FItems.Free;
  FOrders.Free;
  FNear.Free;
  FLocks.Free;
  inherited Destroy;
end;

{ ---------- orders ---------- }

{ The locks a routine (or one anonymous method in it) waits for, itself and through sure calls, each lock once by the
  shortest way. A lock of AHeld that is given back on the way is no longer in Kept. }
function TLockOrderRun.TakesFrom(ARoutine: TPathRoutine; const ALambda: TTSNode; const AHeld: TArray<THeldLock>;
  out ASynchronize: TCodePlace): TArray<TTake>;
var
  LTarget: TPathRoutine;
  LStep, LNext: TStep;
  LTake: TTake;
begin
  Result:= nil;
  ASynchronize:= Default(TCodePlace);
  var LSeen: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
  var LTaken: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var LSteps: TList<TStep>:= TList<TStep>.Create;
  try
    LStep:= Default(TStep);
    LStep.Routine:= ARoutine;
    LStep.Lambda:= ALambda;
    LStep.From:= NO_STEP;
    LStep.Held:= AHeld;
    LSteps.Add(LStep);
    if ALambda.IsNull then LSeen.Add(ARoutine.Id, True);
    var LAt: Integer:= 0;
    var LDepthEnd: Integer:= 1;   // index after the last step of this depth
    var LDepth: Integer:= 0;
    while LAt < LSteps.Count do
    begin
      if LAt = LDepthEnd then
      begin
        LDepthEnd:= LSteps.Count;
        Inc(LDepth);
      end;
      LStep:= LSteps[LAt];
      for var LNode: TPathNode in FPaths.NodesOf(LStep.Routine) do
      begin
        if not IsSameLambda(LambdaAround(LNode.Node), LStep.Lambda) then Continue;
        var LCall: TPathCall:= LStep.Routine.Calls[LNode.Call];
        if SameText(LCall.Name, NAME_SYNCHRONIZE) and (ASynchronize.Path = '') then ASynchronize:= TCodePlace.OfCall(LStep.Routine, LNode);
        LTake:= Default(TTake);
        var LAct: TLockAct:= FLocks.ActAt(LStep.Routine, LNode, LTake.Place);
        var LIsTake: Boolean:= LAct in [laTake, laShare];
        var LIsCall: Boolean:= not LIsTake and (LDepth < LOCK_ORDER_DEPTH) and FPaths.Find(LCall.TargetId, LTarget) and
          FNear.ContainsKey(LTarget.Id) and not LSeen.ContainsKey(LTarget.Id);
        if not (LIsTake or LIsCall) then Continue;
        LTake.Kept:= LStep.Held;
        var LCount: Integer:= FLocks.HeldAt(LStep.Routine, LNode, LTake.Kept);
        SetLength(LTake.Kept, LCount);
        if LIsCall then
        begin
          LSeen.Add(LTarget.Id, True);
          LNext:= Default(TStep);
          LNext.Routine:= LTarget;
          LNext.From:= LAt;
          LNext.Via:= LNode;
          LNext.Held:= LTake.Kept;
          LSteps.Add(LNext);
          Continue;
        end;
        LTake.IsShared:= LAct = laShare;
        LTake.At:= TCodePlace.OfCall(LStep.Routine, LNode);
        var LBack: Integer:= LAt;
        while LSteps[LBack].From <> NO_STEP do
        begin
          LTake.Way:= WAY_SEP + LSteps[LBack].Routine.ShortName + LTake.Way;
          LTake.Place:= FLocks.FromCaller(LSteps[LSteps[LBack].From].Routine, LSteps[LBack].Via, LTake.Place);
          LBack:= LSteps[LBack].From;
        end;
        if LTaken.TryAdd(Format('%s%d', [LTake.Place.Trail, Ord(LTake.IsShared)]), True) then Result:= Result + [LTake];
      end;
      Inc(LAt);
    end;
  finally
    LSteps.Free;
    LTaken.Free;
    LSeen.Free;
  end;
end;

procedure TLockOrderRun.AddOrder(ARoutine: TPathRoutine; const ANode: TPathNode; const AHeld: TArray<THeldLock>; const ATake: TTake);
var
  LOrder: TOrder;
begin
  for var LLock: THeldLock in AHeld do
    if IsSameDecl(LLock.Place, ATake.Place) then Exit;   { held already: it does not wait }
  LOrder.Routine:= ARoutine;
  LOrder.Node:= ANode;
  LOrder.Second:= ATake;
  for var LLock: THeldLock in AHeld do
  begin
    LOrder.First:= LLock;
    LOrder.Others:= nil;
    for var LOther: THeldLock in AHeld do
      if LOther.Place.DeclId <> LLock.Place.DeclId then LOrder.Others:= LOrder.Others + [LOther.Place.DeclId];
    FOrders.Add(LOrder);
  end;
end;

procedure TLockOrderRun.FindOrders;
var
  LTarget: TPathRoutine;
  LTake: TTake;
  LIgnored: TCodePlace;
begin
  for var LRoutine: TPathRoutine in FPaths.Routines do
  begin
    if not FNear.ContainsKey(LRoutine.Id) or not FLocks.CanHold(LRoutine) then Continue;
    for var LNode: TPathNode in FPaths.NodesOf(LRoutine) do
    begin
      LTake:= Default(TTake);
      var LAct: TLockAct:= FLocks.ActAt(LRoutine, LNode, LTake.Place);
      var LIsTake: Boolean:= LAct in [laTake, laShare];
      if not LIsTake and not (FPaths.Find(LRoutine.Calls[LNode.Call].TargetId, LTarget) and FNear.ContainsKey(LTarget.Id)) then Continue;
      var LHeld: TArray<THeldLock>:= nil;
      FLocks.HeldAt(LRoutine, LNode, LHeld);
      if LHeld = nil then Continue;
      if LIsTake then
      begin
        LTake.IsShared:= LAct = laShare;
        LTake.At:= TCodePlace.OfCall(LRoutine, LNode);
        AddOrder(LRoutine, LNode, LHeld, LTake);
        Continue;
      end;
      for LTake in TakesFrom(LTarget, Default(TTSNode), LHeld, LIgnored) do
      begin
        var LSeen: TTake:= LTake;
        LSeen.Place:= FLocks.FromCaller(LRoutine, LNode, LTake.Place);
        LSeen.Way:= WAY_SEP + LTarget.ShortName + LTake.Way;
        AddOrder(LRoutine, LNode, LSeen.Kept, LSeen);
      end;
    end;
  end;
end;

{ ---------- threads ---------- }

{ Breadth first from one start; keeps the way to every routine of FWays, one per start. }
procedure TLockOrderRun.WalkStart(AIsMain: Boolean; AStart: Integer);
var
  LTarget: TPathRoutine;
  LStep, LNext: TStep;
  LWay: TThreadWay;
  LWays: TList<TThreadWay>;
begin
  var LStart: TThreadStart:= if AIsMain then FStarts.Mains[AStart] else FStarts.Workers[AStart];
  if not FNear.ContainsKey(LStart.Routine.Id) or FStarts.KnowsItsThread(LStart.Routine) then Exit;
  var LSeen: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
  var LSteps: TList<TStep>:= TList<TStep>.Create;
  try
    LStep:= Default(TStep);
    LStep.Routine:= LStart.Routine;
    LStep.Lambda:= LStart.Lambda;
    LStep.From:= NO_STEP;
    LSteps.Add(LStep);
    if LStart.Lambda.IsNull then LSeen.Add(LStart.Routine.Id, True);
    var LAt: Integer:= 0;
    while LAt < LSteps.Count do
    begin
      LStep:= LSteps[LAt];
      var LSteppedBack: TArray<TStep>:= nil;
      var LBack: Integer:= LAt;
      while LBack <> NO_STEP do
      begin
        LSteppedBack:= [LSteps[LBack]] + LSteppedBack;
        LBack:= LSteps[LBack].From;
      end;
      if FWays.TryGetValue(LStep.Routine.Id, LWays) and (LWays.Count < MAX_WAYS) then
      begin
        LWay.IsMain:= AIsMain;
        LWay.Start:= AStart;
        LWay.Steps:= LSteppedBack;
        LWays.Add(LWay);
      end;
      Inc(LAt);
      if Length(LSteppedBack) > LOCK_ORDER_DEPTH then Continue;
      for var LNode: TPathNode in FPaths.NodesOf(LStep.Routine) do
      begin
        if not FPaths.Find(LStep.Routine.Calls[LNode.Call].TargetId, LTarget) or not FNear.ContainsKey(LTarget.Id) or
          LSeen.ContainsKey(LTarget.Id) or not IsSameLambda(LambdaAround(LNode.Node), LStep.Lambda) or FStarts.KnowsItsThread(LTarget) then Continue;
        LSeen.Add(LTarget.Id, True);
        LNext:= Default(TStep);
        LNext.Routine:= LTarget;
        LNext.From:= LAt - 1;
        LNext.Via:= LNode;
        LNext.Held:= LStep.Held;
        FLocks.HeldAt(LStep.Routine, LNode, LNext.Held);
        LSteps.Add(LNext);
      end;
    end;
  finally
    LSteps.Free;
    LSeen.Free;
  end;
end;

procedure TLockOrderRun.FindWays;
begin
  for var I: Integer:= 0 to FStarts.Workers.Count - 1 do WalkStart(False, I);
  for var I: Integer:= 0 to FStarts.Mains.Count - 1 do WalkStart(True, I);
end;

function TLockOrderRun.PlaceFromStart(const AWay: TThreadWay; const APlace: TLockPlace): TLockPlace;
begin
  Result:= APlace;
  for var I: Integer:= High(AWay.Steps) downto 1 do
    Result:= FLocks.FromCaller(AWay.Steps[I - 1].Routine, AWay.Steps[I].Via, Result);
end;

{ One order on one way of a thread. ALocks: the keys of both locks, nil when an object is not known. AHeld: every other lock
  held at the place. False when the second lock is held already, or the place is in an anonymous method the way does not run. }
function TLockOrderRun.ProvenSide(const AOrder: TOrder; const AWay: TThreadWay; out ASide: TDeadlockSide; out ALocks: TArray<string>;
  out AHeld: TArray<Int64>): Boolean;
begin
  ALocks:= nil;
  AHeld:= AOrder.Others;
  ASide:= Default(TDeadlockSide);
  var LLast: TStep:= AWay.Steps[High(AWay.Steps)];
  if not IsSameLambda(LambdaAround(AOrder.Node.Node), LLast.Lambda) then Exit(False);
  for var LLock: THeldLock in LLast.Held do
  begin
    if IsSameDecl(LLock.Place, AOrder.Second.Place) then Exit(False);
    if not IsSameDecl(LLock.Place, AOrder.First.Place) then AHeld:= AHeld + [LLock.Place.DeclId];
  end;
  Result:= True;
  var LFirst: string:= GlobalKey(PlaceFromStart(AWay, AOrder.First.Place));
  var LSecond: string:= GlobalKey(PlaceFromStart(AWay, AOrder.Second.Place));
  if (LFirst <> '') and (LSecond <> '') then ALocks:= [LFirst, LSecond];
  ASide.Thread:= if AWay.IsMain then THREAD_MAIN else THREAD_WORKER;
  ASide.Way:= AWay.Shown((if AWay.IsMain then FStarts.Mains[AWay.Start] else FStarts.Workers[AWay.Start]).Shown) + AOrder.Second.Way;
end;

{ ---------- pairs ---------- }

procedure FillSide(const AOrder: TOrder; var ASide: TDeadlockSide);
begin
  if ASide.Way = '' then ASide.Way:= AOrder.Routine.ShortName + AOrder.Second.Way;
  ASide.Holds:= AOrder.First.Place.Shown;
  ASide.HeldAt:= TCodePlace.Make(AOrder.First.Path, AOrder.First.Line);
  ASide.WaitsFor:= AOrder.Second.Place.Shown;
  ASide.WaitAt:= AOrder.Second.At;
end;

{ All code of the main thread is one thread; two starts of workers are two. }
function IsOneThread(const ALeft, ARight: TThreadWay): Boolean;
begin
  Result:= if ALeft.IsMain then ARight.IsMain else not ARight.IsMain and (ALeft.Start = ARight.Start);
end;

function TLockOrderRun.Judge(const ALeft, ARight: TOrder): TDeadlockItem;
var
  LLeft, LRight: TDeadlockSide;
  LLeftLocks, LRightLocks: TArray<string>;
  LLeftHeld, LRightHeld: TArray<Int64>;
begin
  Result:= Default(TDeadlockItem);
  Result.Kind:= dkLockOrder;
  Result.Certainty:= dcPossible;
  Result.About:= Format(TWO_LOCKS, [ALeft.First.Place.Shown, ALeft.Second.Place.Shown]);
  Result.Reason:= NOT_THREADS;
  Result.Sides:= [Default(TDeadlockSide), Default(TDeadlockSide)];
  for var LFirst: TThreadWay in FWays[ALeft.Routine.Id] do
    for var LSecond: TThreadWay in FWays[ARight.Routine.Id] do
    begin
      if (Result.Certainty = dcProved) or IsOneThread(LFirst, LSecond) then Continue;
      if Result.Reason = NOT_THREADS then Result.Reason:= NOT_APART;
      if not ProvenSide(ALeft, LFirst, LLeft, LLeftLocks, LLeftHeld) or not ProvenSide(ARight, LSecond, LRight, LRightLocks, LRightHeld) then Continue;
      var LHasGate: Boolean:= False;
      for var LId: Int64 in LLeftHeld do LHasGate:= LHasGate or HasDecl(LRightHeld, LId);
      if LHasGate then Continue;
      Result.Reason:= NOT_OBJECT;
      Result.Sides:= [LLeft, LRight];
      if (LLeftLocks = nil) or (LRightLocks = nil) or (LLeftLocks[0] <> LRightLocks[1]) or (LLeftLocks[1] <> LRightLocks[0]) then Continue;
      Result.Certainty:= dcProved;
      Result.Reason:= SAME_VARIABLES;
    end;
  FillSide(ALeft, Result.Sides[0]);
  FillSide(ARight, Result.Sides[1]);
end;

{ Two threads can wait for each other at these places: opposite order, no lock shared on both sides, no third lock that both
  routines hold themselves. }
function CanMeet(const ALeft, ARight: TOrder): Boolean;
begin
  Result:= IsSameDecl(ALeft.First.Place, ARight.Second.Place) and IsSameDecl(ALeft.Second.Place, ARight.First.Place);
  if (ALeft.First.IsShared and ARight.Second.IsShared) or (ALeft.Second.IsShared and ARight.First.IsShared) then Exit(False);
  if Result then
    for var LId: Int64 in ALeft.Others do Result:= Result and not HasDecl(ARight.Others, LId);
end;

{ One item per two locks: the first pair of places that is proved, else the first one. }
procedure TLockOrderRun.FindPairs;
var
  LKnown: Integer;
begin
  var LPairs: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var LMeeting: TList<TPair<Integer, Integer>>:= TList<TPair<Integer, Integer>>.Create;
  try
    for var I: Integer:= 0 to FOrders.Count - 1 do
      for var J: Integer:= I + 1 to FOrders.Count - 1 do
        if CanMeet(FOrders[I], FOrders[J]) then
        begin
          LMeeting.Add(TPair<Integer, Integer>.Create(I, J));
          for var LId: Int64 in [FOrders[I].Routine.Id, FOrders[J].Routine.Id] do
            if not FWays.ContainsKey(LId) then FWays.Add(LId, TList<TThreadWay>.Create);
        end;
    if LMeeting.Count = 0 then Exit;
    FindWays;
    for var LPair: TPair<Integer, Integer> in LMeeting do
    begin
      var LFirstId: Int64:= FOrders[LPair.Key].First.Place.DeclId;
      var LSecondId: Int64:= FOrders[LPair.Key].Second.Place.DeclId;
      var LKey: string:= Format('%d %d', [Min(LFirstId, LSecondId), Max(LFirstId, LSecondId)]);
      var LIsKnown: Boolean:= LPairs.TryGetValue(LKey, LKnown);
      if LIsKnown and (FItems[LKnown].Certainty = dcProved) then Continue;
      var LItem: TDeadlockItem:= Judge(FOrders[LPair.Key], FOrders[LPair.Value]);
      if not LIsKnown then
      begin
        LPairs.Add(LKey, FItems.Count);
        FItems.Add(LItem);
      end
      else if LItem.Certainty = dcProved then FItems[LKnown]:= LItem;
    end;
  finally
    LMeeting.Free;
    LPairs.Free;
  end;
end;

{ ---------- callbacks ---------- }

{ The calls of a variable, field, property or parameter of a procedural type in a routine that holds a lock there. }
function TLockOrderRun.CallbacksUnderLock: TArray<TCallback>;
var
  LFound: TArray<TCallback>;
begin
  LFound:= nil;
  PathQuery(FPaths.Ctx, SQL_CALLBACKS,
    procedure(ARow: TArray<string>)
    var
      LEntry: TCallback;
    begin
      LEntry:= Default(TCallback);
      if not FPaths.Find(StrToInt64(ARow[0]), LEntry.Routine) or not FNear.ContainsKey(LEntry.Routine.Id) or
        not FLocks.CanHold(LEntry.Routine) then Exit;
      LEntry.DeclId:= StrToInt64(ARow[3]);
      if ARow[5] <> '0' then LEntry.DeclId:= StrToInt64(ARow[5]);
      LEntry.IsParam:= ARow[4] = 'param';
      for var LNode: TPathNode in FPaths.NodesOf(LEntry.Routine) do
      begin
        var LCall: TPathCall:= LEntry.Routine.Calls[LNode.Call];
        if (LCall.Line <> StrToInt(ARow[1])) or (LCall.Col <> StrToInt(ARow[2])) or (LCall.TargetId <> 0) then Continue;
        LEntry.Node:= LNode;
        FLocks.HeldAt(LEntry.Routine, LNode, LEntry.Held);
        if LEntry.Held <> nil then LFound:= LFound + [LEntry];
      end;
    end);
  Result:= LFound;
end;

procedure THandlers.Add(const AShown, AAt: string);
begin
  Inc(Count);
  Notes:= Notes + [Format(NOTE_HANDLER, [AShown, AAt])];
end;

{ What one handler does about the locks held at the callback: whether it can wait for a thread that needs one of them. }
procedure TLockOrderRun.JudgeHandler(var AState: THandlers; ARoutine: TPathRoutine; const ALambda: TTSNode);
var
  LSynchronize: TCodePlace;
begin
  for var LTake: TTake in TakesFrom(ARoutine, ALambda, nil, LSynchronize) do
  begin
    AState.Notes:= AState.Notes + [Format(NOTE_TAKES, [LTake.Place.Shown, LTake.At.Shown])];
    for var LOrder: TOrder in FOrders do
      for var LHeld: THeldLock in AState.Held do
        if IsSameDecl(LOrder.First.Place, LTake.Place) and IsSameDecl(LOrder.Second.Place, LHeld.Place) then
        begin
          AState.CanWait:= True;
          AState.Notes:= AState.Notes + [Format(NOTE_OPPOSITE, [LOrder.Routine.ShortName, LOrder.First.Place.Shown,
            TCodePlace.Make(LOrder.First.Path, LOrder.First.Line).Shown, LOrder.Second.Place.Shown, LOrder.Second.At.Shown])];
        end;
  end;
  if LSynchronize.Path = '' then Exit;
  AState.CanWait:= True;
  AState.Notes:= AState.Notes + [Format(NOTE_SYNCHRONIZE, [LSynchronize.Shown])];
end;

{ One assignment to the variable or field of a callback, at a name in AWriter. ASure: the index knows that the name is this one. }
procedure TLockOrderRun.AddAssigned(var AState: THandlers; AWriter: TPathRoutine; ALine, ACol: Integer; ASure: Boolean);  // dl:ok boolean-flag-parameter@dd32 -- REVIEWED 2026-12-26 DEADLOCK29: a fact of the row that is read
var
  LHandler: TPathRoutine;
begin
  var LSide: TTSNode:= FPaths.NodeAt(AWriter, ALine, ACol);
  if LSide.IsNull then Exit;
  while not LSide.Parent.IsNull and (LSide.Parent.NodeType = V210_DOT) do LSide:= LSide.Parent;
  var LAssign: TTSNode:= LSide.Parent;
  if LAssign.IsNull or (LAssign.NodeType <> V210_ASSIGN) or not V210Same(LAssign.ChildByField(V210_F_LHS), LSide) or
    FPaths.IsDead(AWriter, LAssign) then Exit;
  var LValue: TTSNode:= V210Unwrap(LAssign.ChildByField(V210_F_RHS));
  var LText: string:= FScope.Text(AWriter, LValue);
  if SameText(LText, WORD_NIL) then Exit;
  var LAt: string:= TCodePlace.Make(AWriter.Path, ALine).Shown;
  if ASure and (LValue.NodeType = V210_LAMBDA) then
  begin
    AState.Add(Format(IN_LAMBDA, [AWriter.ShortName]), LAt);
    JudgeHandler(AState, AWriter, LValue);
    Exit;
  end;
  var LName: TTSNode:= if LValue.NodeType = V210_DOT then LValue.ChildByField(V210_F_RHS) else LValue;
  LHandler:= nil;
  if ASure and (LName.NodeType = V210_IDENT) then
    PathQuery(FPaths.Ctx, Format(SQL_ROUTINE_AT, [AWriter.Id, Integer(LName.StartPoint.Row) + 1, TAstParseCache.CharCol(AWriter.Path, LName.StartPoint)]),
      procedure(ARow: TArray<string>)
      begin
        if not FPaths.Find(StrToInt64(ARow[0]), LHandler) then LHandler:= nil;
      end);
  if LHandler <> nil then
  begin
    AState.Add(LHandler.ShortName, LAt);
    JudgeHandler(AState, LHandler, Default(TTSNode));
    Exit;
  end;
  AState.IsOpen:= True;
  AState.Notes:= AState.Notes + [Format(NOTE_UNKNOWN, [FScope.Text(AWriter, LAssign).Split([#13, #10])[0], LAt])];
end;

{ Looks up the handlers of a callback, in code and in form files, and what they do. }
procedure TLockOrderRun.AddHandlers(const ACallback: TCallback; const AName: string; var AItem: TDeadlockItem);
var
  LRows: TArray<TArray<string>>;
  LRoutine: TPathRoutine;
  LState: THandlers;

  procedure ReadRows(const ASql: string);
  begin
    LRows:= nil;
    PathQuery(FPaths.Ctx, ASql,
      procedure(ARow: TArray<string>)
      begin
        LRows:= LRows + [ARow];
      end);
  end;

begin
  LState:= Default(THandlers);
  LState.Held:= ACallback.Held;
  ReadRows(Format(SQL_WRITES, [ACallback.DeclId, QuotedStr(AName.ToLower)]));
  for var LRow: TArray<string> in LRows do
    if FPaths.Find(StrToInt64(LRow[0]), LRoutine) then AddAssigned(LState, LRoutine, StrToInt(LRow[1]), StrToInt(LRow[2]), LRow[3] = '1');
  { FOnDone is the field of OnDone }
  ReadRows(Format(SQL_FORM_EVENTS, [QuotedStr(AName), QuotedStr(if StartsText('F', AName) then AName.Substring(1) else AName)]));
  for var LRow: TArray<string> in LRows do
    if FPaths.Find(StrToInt64(LRow[0]), LRoutine) then
    begin
      LState.Add(LRoutine.ShortName, LRow[1]);
      JudgeHandler(LState, LRoutine, Default(TTSNode));
    end
    else LState.IsOpen:= True;
  AItem.Notes:= LState.Notes;
  if LState.CanWait then AItem.Reason:= WHY_HANDLER
  else if LState.IsOpen then AItem.Reason:= WHY_OPEN
  else if FHasLight then AItem.Reason:= WHY_LIGHT
  else if LState.Count > 0 then
  begin
    AItem.Certainty:= dcChecked;
    AItem.Reason:= WHY_CHECKED;
  end;
end;

function TLockOrderRun.HasLightFiles: Boolean;
begin
  Result:= False;
  for var LRoutine: TPathRoutine in FPaths.Routines do
    if (LRoutine.Calls <> nil) and FPaths.IsLight(LRoutine.Path) then Exit(True);
end;

procedure TLockOrderRun.FindCallbacks;
begin
  FHasLight:= HasLightFiles;
  for var LCallback: TCallback in CallbacksUnderLock do
  begin
    var LName: string:= LCallback.Routine.Calls[LCallback.Node.Call].Shown;
    var LItem: TDeadlockItem:= Default(TDeadlockItem);
    LItem.Kind:= dkCallback;
    LItem.Certainty:= dcPossible;
    LItem.Reason:= if LCallback.IsParam then WHY_PARAMETER else WHY_NO_HANDLER;
    LItem.Sides:= [Default(TDeadlockSide)];
    LItem.Sides[0].Way:= LCallback.Routine.ShortName;
    LItem.Sides[0].WaitsFor:= Format(CALLBACK, [LName]);
    LItem.Sides[0].WaitAt:= TCodePlace.OfCall(LCallback.Routine, LCallback.Node);
    for var LHeld: THeldLock in LCallback.Held do
    begin
      LItem.Sides[0].Holds:= LItem.Sides[0].Holds + (if LItem.Sides[0].Holds = '' then '' else ', ') + LHeld.Place.Shown;
      LItem.Sides[0].HeldAt:= TCodePlace.Make(LHeld.Path, LHeld.Line);
    end;
    LItem.About:= LItem.Sides[0].Holds;
    if not LCallback.IsParam then AddHandlers(LCallback, LCallback.Routine.Calls[LCallback.Node.Call].Name, LItem);
    FItems.Add(LItem);
  end;
end;

function TLockOrderRun.Run: TArray<TDeadlockItem>;
begin
  FNear:= FPaths.Distances(
    function(const ACall: TPathCall): Boolean
    begin
      Result:= MatchText(ACall.Name, TAKES) or SameText(ACall.Name, NAME_SYNCHRONIZE);
    end, LOCK_ORDER_DEPTH);
  FindOrders;
  FindPairs;
  FindCallbacks;
  Result:= FItems.ToArray;
end;

function LockOrderItems(AStarts: TThreadStarts): TArray<TDeadlockItem>;
begin
  var LRun: TLockOrderRun:= TLockOrderRun.Create(AStarts);
  try
    Result:= LRun.Run;
  finally
    LRun.Free;
  end;
end;

end.