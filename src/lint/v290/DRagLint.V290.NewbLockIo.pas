unit DRagLint.V290.NewbLockIo;

{ lock-held-over-io: a lock is held while a file, a database or the network is read or written, and another routine takes the same
  lock for work in memory. That routine waits for the disk or the server although it needs neither.

  The second half is the proof that the lock is not there for the file or the connection itself: a lock that is taken for input or output
  more often than for memory protects just that, and the call cannot leave it.

  SILENT when the input or output works on a field or unit variable (a stream, a connection or a query that several threads share is what
  the lock protects), when both places take a read lock, and in constructors and destructors. Which lock a call takes is read by
  DRagLint.V270.LockPlaces. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V290.NewbIo
  , DRagLint.V270.LockPlaces
  ;

const
  /// <summary>Rule id: a lock is held while a file, a database or the network is used.</summary>
  RULE_LOCK_IO = 'lock-held-over-io';

/// <summary>Finds input and output under a lock that other routines take for work in memory.</summary>
/// <param name="AIo">The input and output of the project.</param>
/// <param name="ALocks">The locks of the project.</param>
/// <returns>One finding per routine and lock, on the call under the lock.</returns>
function IoUnderLock(AIo: TIoReader; ALocks: TLockPlaces): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.V270.CallPaths
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

const
  { how many routines below the lock the input or output may stand }
  IO_DEPTH = 4;
  { a routine that only takes a lock is one or two calls away from the region }
  LOCK_DEPTH = 2;
  { the shared reader of locks adds up what every call takes and gives back; above this many entries the rule stays silent }
  MAX_ENTRIES = 2000;
  LOCK_WORDS: array[0..8] of string = ('Enter', 'Acquire', 'BeginWrite', 'BeginRead', 'LockList', 'MonitorEnter', 'EnterCriticalSection', 'Lock', 'TryEnter');
  SQL_SPECIAL = 'SELECT id FROM symbols WHERE kind IN (''constructor'', ''destructor'')';
  MSG = '%0:s holds %1:s while it uses %2:s: %3:s. %4:s (%5:s:%6:d) takes %1:s for work in memory and waits until that is done. ' +
    'Do the slow part before the lock is taken, or on a copy after it is released';

type
  { A place where a lock is taken for work in memory. }
  TQuietPlace = record
    Routine: TPathRoutine;
    Line: Integer;
    IsShared: Boolean;
  end;

  { luOpen: the routine does not give the lock back, its callers use it; luUnclear: a call under the lock may be input or output. }
  TLockUse = (luOpen, luMemory, luUnclear, luIo);

  TFoundLock = record
    Finding: TLintFinding;
    Steps: Integer;
  end;

  TLockIoRun = class
  strict private
    FIo: TIoReader;
    FLocks: TLockPlaces;
    FPaths: TCallPaths;
    FQuiet: TObjectDictionary<Int64, TList<TQuietPlace>>;  // lock -> the places without input or output
    FLoud: TDictionary<Int64, Integer>;                    // lock -> how many places have it
    FSpecial: TDictionary<Int64, Boolean>;                 // constructors and destructors
    FFound: TDictionary<string, TFoundLock>;               // lock | place of the input or output -> the nearest routine
    FOrder: TList<string>;                                 // the keys of FFound as they came
    FEntries: TDictionary<Int64, Integer>;                 // routine -> how many entries its calls add up to
    function EntriesOf(ARoutine: TPathRoutine): Integer;
    function HeldAt(ARoutine: TPathRoutine; const ANode: TPathNode; var AHeld: TArray<THeldLock>; out ACount: Integer): Boolean;
    procedure ReadQuiet(ARoutine: TPathRoutine);
    function UseOf(ARoutine: TPathRoutine; const ATake: TPathNode; ADeclId: Int64): TLockUse;
    function StaysHeld(const APath: TIoPath; const ALock: THeldLock): Boolean;
    function WorksOnShared(const APath: TIoPath): Boolean;
    function QuietPlace(const ALock: THeldLock; ABut: TPathRoutine; out APlace: TQuietPlace): Boolean;
    procedure Report(const APath: TIoPath; const ALock: THeldLock);
    procedure ReadRoutine(ARoutine: TPathRoutine);
  public
    constructor Create(AIo: TIoReader; ALocks: TLockPlaces);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

function IsLockWord(const ACall: TPathCall): Boolean;
begin
  Result:= MatchText(ACall.Name, LOCK_WORDS);
end;

constructor TLockIoRun.Create(AIo: TIoReader; ALocks: TLockPlaces);
begin
  inherited Create;
  FIo:= AIo;
  FLocks:= ALocks;
  FPaths:= ALocks.Scope.Paths;
  FQuiet:= TObjectDictionary<Int64, TList<TQuietPlace>>.Create([doOwnsValues]);
  FLoud:= TDictionary<Int64, Integer>.Create;
  FSpecial:= TDictionary<Int64, Boolean>.Create;
  FEntries:= TDictionary<Int64, Integer>.Create;
  FFound:= TDictionary<string, TFoundLock>.Create;
  FOrder:= TList<string>.Create;
  PathQuery(FPaths.Ctx, SQL_SPECIAL, procedure(ARow: TArray<string>) begin FSpecial.AddOrSetValue(StrToInt64(ARow[0]), True); end);
end;

destructor TLockIoRun.Destroy;
begin
  FOrder.Free;
  FFound.Free;
  FEntries.Free;
  FSpecial.Free;
  FLoud.Free;
  FQuiet.Free;
  inherited Destroy;
end;

{ Takes and releases of the routine and of all it calls, a routine that is called twice counted twice. Never above MAX_ENTRIES + 1. }
function TLockIoRun.EntriesOf(ARoutine: TPathRoutine): Integer;
var
  LPlace: TLockPlace;
  LTarget: TPathRoutine;
begin
  if FEntries.TryGetValue(ARoutine.Id, Result) then Exit;
  Result:= 0;
  FEntries.Add(ARoutine.Id, Result);  // a routine that calls itself
  for var LNode: TPathNode in FPaths.NodesOf(ARoutine) do
  begin
    if FLocks.ActAt(ARoutine, LNode, LPlace) <> laNone then Inc(Result)
    else if FPaths.Find(ARoutine.Calls[LNode.Call].TargetId, LTarget) then Inc(Result, EntriesOf(LTarget));
    if Result > MAX_ENTRIES then
    begin
      Result:= MAX_ENTRIES + 1;
      Break;
    end;
  end;
  FEntries.AddOrSetValue(ARoutine.Id, Result);
end;

{ ACount: how many of the first locks are still held. False: too many entries, nothing is known. }
function TLockIoRun.HeldAt(ARoutine: TPathRoutine; const ANode: TPathNode; var AHeld: TArray<THeldLock>; out ACount: Integer): Boolean;
begin
  ACount:= 0;
  Result:= EntriesOf(ARoutine) <= MAX_ENTRIES;
  if Result then ACount:= FLocks.HeldAt(ARoutine, ANode, AHeld);
end;

{ luMemory: no call between the take and the release can reach input or output. }
function TLockIoRun.UseOf(ARoutine: TPathRoutine; const ATake: TPathNode; ADeclId: Int64): TLockUse;
var
  LCount: Integer;
  LPlace: TLockPlace;
begin
  Result:= luOpen;
  for var LNode: TPathNode in FPaths.NodesOf(ARoutine) do
  begin
    if LNode.Node.StartByte <= ATake.Node.StartByte then Continue;
    if (Result = luOpen) and (FLocks.ActAt(ARoutine, LNode, LPlace) = laGive) and (LPlace.DeclId = ADeclId) then Result:= luMemory;
    var LCall: TPathCall:= ARoutine.Calls[LNode.Call];
    if not FIo.MayTouch(LCall) then Continue;
    var LHeld: TArray<THeldLock>:= nil;
    if not HeldAt(ARoutine, LNode, LHeld, LCount) then Exit(luUnclear);
    for var LLock: THeldLock in LHeld do
      if LLock.Place.DeclId = ADeclId then
      begin
        if FIo.IsIo(ARoutine, LNode) or FIo.MayReach(LCall.TargetId) then Exit(luIo);
        Result:= luUnclear;
      end;
  end;
end;

{ Notes the locks this routine takes for work in memory, and counts the other uses. }
procedure TLockIoRun.ReadQuiet(ARoutine: TPathRoutine);
var
  LPlace: TLockPlace;
  LList: TList<TQuietPlace>;
  LQuiet: TQuietPlace;
  LCount: Integer;
begin
  for var LNode: TPathNode in FPaths.NodesOf(ARoutine) do
  begin
    if not IsLockWord(ARoutine.Calls[LNode.Call]) then Continue;
    var LAct: TLockAct:= FLocks.ActAt(ARoutine, LNode, LPlace);
    if LAct not in [laTake, laShare] then Continue;
    var LUse: TLockUse:= UseOf(ARoutine, LNode, LPlace.DeclId);
    if LUse = luIo then
    begin
      if not FLoud.TryGetValue(LPlace.DeclId, LCount) then LCount:= 0;
      FLoud.AddOrSetValue(LPlace.DeclId, LCount + 1);
    end;
    if LUse <> luMemory then Continue;
    if not FQuiet.TryGetValue(LPlace.DeclId, LList) then
    begin
      LList:= TList<TQuietPlace>.Create;
      FQuiet.Add(LPlace.DeclId, LList);
    end;
    LQuiet.Routine:= ARoutine;
    LQuiet.Line:= ARoutine.Calls[LNode.Call].Line;
    LQuiet.IsShared:= LAct = laShare;
    LList.Add(LQuiet);
  end;
end;

{ No routine on the way gives the lock back before the input or output. }
function TLockIoRun.StaysHeld(const APath: TIoPath; const ALock: THeldLock): Boolean;
var
  LCount: Integer;
begin
  var LHeld: TArray<THeldLock>:= [ALock];
  for var I: Integer:= 1 to High(APath) do
  begin
    if not HeldAt(APath[I].Routine, APath[I].Node, LHeld, LCount) or (LCount = 0) then Exit(False);
    SetLength(LHeld, 1);
  end;
  Result:= True;
end;

{ The input or output works on an object other threads can see: a field or a unit variable. }
function TLockIoRun.WorksOnShared(const APath: TIoPath): Boolean;
var
  LPlace: TLockPlace;
begin
  var LLast: TIoStep:= APath[High(APath)];
  var LUp: TTSNode:= LLast.Node.Node.Parent;
  Result:= not LUp.IsNull and (LUp.NodeType = V210_DOT) and FLocks.PlaceOf(LLast.Routine, LUp.ChildByField(V210_F_LHS), LPlace);
end;

function TLockIoRun.QuietPlace(const ALock: THeldLock; ABut: TPathRoutine; out APlace: TQuietPlace): Boolean;
var
  LList: TList<TQuietPlace>;
  LLoud: Integer;
begin
  APlace:= Default(TQuietPlace);
  Result:= False;
  if not FQuiet.TryGetValue(ALock.Place.DeclId, LList) or FLoud.TryGetValue(ALock.Place.DeclId, LLoud) and (LLoud > LList.Count) then Exit;
  for var LQuiet: TQuietPlace in LList do
    if (LQuiet.Routine <> ABut) and not (LQuiet.IsShared and ALock.IsShared) then
    begin
      APlace:= LQuiet;
      Exit(True);
    end;
end;

procedure TLockIoRun.Report(const APath: TIoPath; const ALock: THeldLock);
var
  LQuiet: TQuietPlace;
  LFound: TFoundLock;
begin
  var LRoutine: TPathRoutine:= APath[0].Routine;
  if WorksOnShared(APath) or not StaysHeld(APath, ALock) or not QuietPlace(ALock, LRoutine, LQuiet) then Exit;
  var LLast: TIoStep:= APath[High(APath)];
  var LKey: string:= Format('%d|%s|%d|%d', [ALock.Place.DeclId, LowerCase(LLast.Routine.Path), LLast.Call.Line, LLast.Call.Col]);
  if FFound.TryGetValue(LKey, LFound) then
  begin
    if LFound.Steps <= Length(APath) then Exit;
  end
  else FOrder.Add(LKey);
  var LCall: TPathCall:= APath[0].Call;
  LFound.Steps:= Length(APath);
  LFound.Finding:= Default(TLintFinding);
  LFound.Finding.RuleId:= RULE_LOCK_IO;
  LFound.Finding.Severity:= FPaths.Ctx.Cfg.ApplySeverity(RULE_LOCK_IO, V210_WARNING);
  LFound.Finding.FilePath:= LRoutine.Path;
  LFound.Finding.StartLine:= LCall.Line;
  LFound.Finding.StartCol:= LCall.Col;
  LFound.Finding.EndLine:= LCall.Line;
  LFound.Finding.EndCol:= LCall.Col + Length(LCall.Name);
  LFound.Finding.SymbolName:= LRoutine.Name;
  LFound.Finding.Message:= Format(MSG, [LRoutine.ShortName, ALock.Place.Shown, IoWord(LLast.Call), IoWayText(APath), LQuiet.Routine.ShortName,
    ExtractFileName(LQuiet.Routine.Path), LQuiet.Line]);
  FFound.AddOrSetValue(LKey, LFound);
end;

procedure TLockIoRun.ReadRoutine(ARoutine: TPathRoutine);
var
  LCount: Integer;
begin
  for var LNode: TPathNode in FPaths.NodesOf(ARoutine) do
  begin
    var LCall: TPathCall:= ARoutine.Calls[LNode.Call];
    if not FIo.IsIo(ARoutine, LNode) and not FIo.MayReach(LCall.TargetId) then Continue;
    var LHeld: TArray<THeldLock>:= nil;
    if not HeldAt(ARoutine, LNode, LHeld, LCount) or (LHeld = nil) then Continue;
    for var LPath: TIoPath in FIo.WaysFrom(ARoutine, LNode, IO_DEPTH) do
      for var LLock: THeldLock in LHeld do Report(LPath, LLock);
  end;
end;

function TLockIoRun.Run: TArray<TLintFinding>;
begin
  Result:= nil;
  var LNear: TDictionary<Int64, Integer>:= FPaths.Distances(IsLockWord, LOCK_DEPTH);
  var LSeen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    var LAll: TArray<TPathRoutine>:= nil;
    for var LRoutine: TPathRoutine in FPaths.Routines do
      if LNear.ContainsKey(LRoutine.Id) and not FSpecial.ContainsKey(LRoutine.Id) then LAll:= LAll + [LRoutine];
    for var LRoutine: TPathRoutine in LAll do
      if LNear[LRoutine.Id] = 0 then ReadQuiet(LRoutine);
    if FQuiet.Count = 0 then Exit;
    for var LRoutine: TPathRoutine in LAll do
      if FIo.MayReach(LRoutine.Id) then ReadRoutine(LRoutine);
    { one finding per routine and lock: the first of several files is enough }
    for var LKey: string in FOrder do
    begin
      var LFinding: TLintFinding:= FFound[LKey].Finding;
      if LSeen.TryAdd(Format('%s|%s', [LFinding.SymbolName, LKey.Split(['|'])[0]]), True) then Result:= Result + [LFinding];
    end;
  finally
    LSeen.Free;
    LNear.Free;
  end;
end;

function IoUnderLock(AIo: TIoReader; ALocks: TLockPlaces): TArray<TLintFinding>;
begin
  var LRun: TLockIoRun:= TLockIoRun.Create(AIo, ALocks);
  try
    Result:= LRun.Run;
  finally
    LRun.Free;
  end;
end;

end.
