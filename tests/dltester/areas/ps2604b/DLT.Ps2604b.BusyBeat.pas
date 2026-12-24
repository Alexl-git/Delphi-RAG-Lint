unit DLT.Ps2604b.BusyBeat;

/// <summary>Twin of run_busy_beat_guard.ps1 (1.41 SQLITE-BUSY-BEAT, owner ruling 2026-11-01): a writer that meets SQLITE_BUSY waits as long as the HOLDER's heartbeat seq advances and gives up once it stalls; a holder without a heartbeat keeps the fixed writer timeout (DRAGLINT_BUSY_TIMEOUT_MS, here 3 s). The holder is found through the heartbeat pipes: an engine answers status TAB beat TAB writing with the databases it writes.</summary>
/// <remarks>6 runner checks -> 6 tests, 1:1 (ids = the runner's Check names). Two processes meet on one scratch DB: this tester holds one write transaction (TT4fSqliteHold) for 15 s and a thread of it serves a heartbeat pipe under the tester's own process id (TBeatServer); the victim is a real spawned `index --resolve-only`. BB5 and BB6 ask a real spawned `index` over its own pipe. The runner always slept the 15 s out; here the lock goes as soon as the victim has ended, which no check reads. Spawned engines only: an in-process engine opens no heartbeat pipe. Category ps2604b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_busy_beat_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2604b')]
  TDLPs2604bBusyBeatTest = class
  strict private
    FRec: TC4Rec;
    procedure CheckVictim(pFx: TC4Fx);
    procedure CheckPublisher(pFx: TC4Fx);  // dl:ok feature-envy@7767 -- REVIEWED 2026-12-24 PS26-04B: test arrangement by design: the check drives the child process helper and records two verdicts
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1BusyBeatCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.StrUtils,
  System.Classes,
  System.IOUtils,
  System.Diagnostics,
  DLT.Paths,
  DLT.Process,
  DLT.T4ds1b.Common,
  DLT.T4fs1.Sqlite,
  DRagLint.Core.ControlChannel;

const
  ID_BB1 = 'BB1 advancing beat naming the DB: the victim waits the hold out (exit 0, no lock error)';
  ID_BB2 = 'BB2 frozen beat: the victim gives up before the hold ends';
  ID_BB3 = 'BB3 no heartbeat: fixed timeout kept (gives up early)';
  ID_BB4 = 'BB4 advancing beat on ANOTHER db is not a holder: gives up';
  ID_BB5 = 'BB5 a real index publishes writing=<its db> when asked';
  ID_BB6 = 'BB6 without the writing argument the reply has no writing= field';
  LOCKED_TEXT = 'database is locked';
  WRITING_FIELD = 'writing=';
  ENV_TIMEOUT = 'DRAGLINT_BUSY_TIMEOUT_MS';
  ENV_DELAY = 'DRAGLINT_TEST_INDEX_FILE_DELAY_MS';
  BUSY_TIMEOUT_TEXT = '3000';
  FILE_DELAY_TEXT = '1500';
  UNIT_COUNT = 3;
  HOLD_MS = 15000;
  MIN_WAITED_MS = HOLD_MS - 4000;
  MAX_GAVE_UP_MS = HOLD_MS - 3000;
  RUN_LIMIT_MS = 120000;
  PUBLISH_LIMIT_MS = 30000;
  PUBLISH_END_MS = 60000;
  ASK_MS = 500;
  ASK_GAP_MS = 200;
  WAKE_MS = 300;
  PIPE_BUFFER = 4096;
  REQUEST_MAX = 1024;
  BEAT_STEP_MS = 300;
  FROZEN_SEQ = 7;

type
  /// <summary>What the served heartbeat does.</summary>
  TBeatMode = (bmNone, bmAdvancing, bmFrozen);

  /// <summary>A heartbeat pipe served on a thread in the lock holder's place: every request is answered with a status line whose seq grows with time (advancing) or stands still (frozen) and whose writing= field names one database.</summary>
  /// <remarks>The pipe exists when Create returns. Destroy wakes the thread out of its wait and joins it.</remarks>
  TBeatServer = class(TThread)
  strict private
    FLeaf: string;
    FMode: TBeatMode;
    FDbField: string;
    FPipe: THandle;
    FServed: Integer;
    FClock: TStopwatch;
    function CreateInstance: THandle;
    function CurrentSeq: Int64;
    procedure Answer(pPipe: THandle);
  protected
    /// <summary>Serves one client after the other until the thread is terminated.</summary>
    procedure Execute; override;
    /// <summary>Terminate also wakes the thread out of ConnectNamedPipe with a throwaway client.</summary>
    procedure TerminatedSet; override;
  public
    /// <summary>Creates the pipe and starts to serve it.</summary>
    /// <param name="pLeaf">Pipe name after \\.\pipe\.</param>
    /// <param name="pMode">bmAdvancing or bmFrozen.</param>
    /// <param name="pDbField">The value of the writing= field.</param>
    /// <exception cref="EOSError">The pipe cannot be created.</exception>
    constructor Create(const pLeaf: string; pMode: TBeatMode; const pDbField: string);
    /// <summary>Requests answered so far.</summary>
    property Served: Integer read FServed;
  end;

  /// <summary>One victim run beside a held lock.</summary>
  TVictimRun = record
    /// <summary>The engine's result.</summary>
    Res: TDLProcResult;
    /// <summary>Requests the heartbeat server answered.</summary>
    Served: Integer;
    /// <summary>The victim ended with the lock error before the hold ended.</summary>
    /// <returns>True when it gave up early.</returns>
    function GaveUp: Boolean;
    /// <summary>The victim waited the hold out and then succeeded.</summary>
    /// <returns>True when it did.</returns>
    function WaitedOut: Boolean;
    /// <summary>The runner's detail text.</summary>
    /// <returns>Exit code, seconds, requests served, end of the output.</returns>
    function Detail: string;
  end;

/// <summary>The heartbeat pipe name of a process, spelled out here on purpose: the name is a contract between engine processes.</summary>
function BeatLeaf(pPid: Cardinal): string;
begin
  Result:= Format('drag-lint-beat-%s-s%d-p%d', [CurrentUserSidString, CurrentSessionId, pPid]);
end;

constructor TBeatServer.Create(const pLeaf: string; pMode: TBeatMode; const pDbField: string);
begin
  FLeaf:= pLeaf;
  FMode:= pMode;
  FDbField:= pDbField;
  FClock:= TStopwatch.StartNew;
  FPipe:= CreateInstance;
  if FPipe = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  inherited Create(False);
end;

function TBeatServer.CreateInstance: THandle;
begin
  Result:= CreateNamedPipe(PChar('\\.\pipe\' + FLeaf), PIPE_ACCESS_DUPLEX, PIPE_TYPE_BYTE or PIPE_WAIT, PIPE_UNLIMITED_INSTANCES, PIPE_BUFFER, PIPE_BUFFER, 0, nil);
end;

procedure TBeatServer.TerminatedSet;
begin
  inherited;
  TBeatKit.SendPipe(FLeaf, 'wake', WAKE_MS);
end;

function TBeatServer.CurrentSeq: Int64;
begin
  Result:= if FMode = bmAdvancing then 1 + FClock.ElapsedMilliseconds div BEAT_STEP_MS else FROZEN_SEQ;
end;

procedure TBeatServer.Answer(pPipe: THandle);
begin
  var Req: array[0..REQUEST_MAX - 1] of Byte;
  var N: DWORD;
  if not ReadFile(pPipe, Req[0], REQUEST_MAX, N, nil) then
    Exit;
  var Line: TBytes:= TEncoding.UTF8.GetBytes(Format('status'#9'4242'#9'1.41.0'#9'x'#9'beat=%d|index|resolve calls|%0:d|0|0'#9'writing=%s'#10, [CurrentSeq, FDbField]));
  if WriteFile(pPipe, Line[0], Length(Line), N, nil) then
  begin
    FlushFileBuffers(pPipe);
    Inc(FServed);
  end;
end;

procedure TBeatServer.Execute;  // dl:ok exception-escapes-thread@4044 -- REVIEWED 2026-12-24 PS26-04B: Win32 pipe calls only, each returns a code and raises nothing
begin
  while not Terminated and (FPipe <> INVALID_HANDLE_VALUE) do
  begin
    var Cur: THandle:= FPipe;
    var Connected: Boolean:= ConnectNamedPipe(Cur, nil) or (GetLastError = ERROR_PIPE_CONNECTED);
    // the next instance exists before this client is served, so no client ever finds the name gone
    FPipe:= CreateInstance;
    if Connected then
      Answer(Cur);
    DisconnectNamedPipe(Cur);
    CloseHandle(Cur);
  end;
  if FPipe <> INVALID_HANDLE_VALUE then
    CloseHandle(FPipe);
end;

function TVictimRun.GaveUp: Boolean;
begin
  Result:= (Res.ExitCode <> 0) and Res.Both.Contains(LOCKED_TEXT) and (Res.ElapsedMs < MAX_GAVE_UP_MS);
end;

function TVictimRun.WaitedOut: Boolean;
begin
  Result:= (Res.ExitCode = 0) and not Res.Both.Contains(LOCKED_TEXT) and (Res.ElapsedMs >= MIN_WAITED_MS);
end;

function TVictimRun.Detail: string;
begin
  Result:= Format('exit=%d %d ms served=%d: %s', [Res.ExitCode, Res.ElapsedMs, Served, Res.Both.Trim]);
end;

/// <summary>Starts the engine with one extra environment variable; the tester's own value is put back at once.</summary>
function StartEngine(pFx: TC4Fx; const pArgs: array of string; const pEnv, pValue: string): TDLAsyncProcess;
begin
  var Old: string:= GetEnvironmentVariable(pEnv);
  SetEnvironmentVariable(PChar(pEnv), PChar(pValue));
  try
    Result:= TDLAsyncProcess.Start(TDLPaths.EngineExe, pArgs, pFx.Work);
  finally
    SetEnvironmentVariable(PChar(pEnv), if Old = '' then nil else PChar(Old));
  end;
end;

/// <summary>One scenario: this process holds the write lock of pDb, optionally with a heartbeat, while the victim reindexes.</summary>
function RunVictim(pFx: TC4Fx; const pDb: string; pMode: TBeatMode; const pDbField: string): TVictimRun;
begin
  Result.Served:= 0;
  var Beat: TBeatServer:= nil;
  var Victim: TDLAsyncProcess:= nil;
  var Hold: TT4fSqliteHold:= TT4fSqliteHold.Create(pDb);
  try
    var Held: TStopwatch:= TStopwatch.StartNew;
    if pMode <> bmNone then
      Beat:= TBeatServer.Create(BeatLeaf(GetCurrentProcessId), pMode, pDbField);
    Victim:= StartEngine(pFx, ['index', pFx.P('src'), '--db', pDb, '--resolve-only'], ENV_TIMEOUT, BUSY_TIMEOUT_TEXT);
    Victim.WaitFor(HOLD_MS - Held.ElapsedMilliseconds);
    FreeAndNil(Hold);
    Victim.WaitOrKill(RUN_LIMIT_MS);
    Result.Res:= Victim.Outcome;
    if Assigned(Beat) then
      Result.Served:= Beat.Served;
  finally
    Hold.Free;
    Victim.Free;
    Beat.Free;
  end;
end;

/// <summary>True when the writing= field of a status reply lists pKey.</summary>
function NamesDb(const pReply, pKey: string): Boolean;
begin
  Result:= False;
  for var F: string in pReply.Split([#9]) do
    if F.StartsWith(WRITING_FIELD) and MatchStr(pKey, F.Substring(Length(WRITING_FIELD)).Split(['|'])) then
      Exit(True);
end;

procedure TDLPs2604bBusyBeatTest.CheckVictim(pFx: TC4Fx);
begin
  var Db: string:= pFx.P('busy.sqlite');
  var First: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', pFx.P('src'), '--db', Db], pFx.Work, RUN_LIMIT_MS);
  if First.ExitCode <> 0 then
  begin
    for var Id: string in [ID_BB1, ID_BB2, ID_BB3, ID_BB4] do
      FRec.Add(Id, False, Format('setup index failed: exit=%d %s', [First.ExitCode, First.Both.Trim]));  // Both names the loader status of an engine that never started
    Exit;
  end;
  var Key: string:= LowerCase(TPath.GetFullPath(Db));
  var R: TVictimRun:= RunVictim(pFx, Db, bmAdvancing, Key);
  FRec.Add(ID_BB1, R.WaitedOut, R.Detail);
  R:= RunVictim(pFx, Db, bmFrozen, Key);
  FRec.Add(ID_BB2, R.GaveUp, R.Detail);
  R:= RunVictim(pFx, Db, bmNone, '');
  FRec.Add(ID_BB3, R.GaveUp, R.Detail);
  R:= RunVictim(pFx, Db, bmAdvancing, Key + '.other');
  FRec.Add(ID_BB4, R.GaveUp, R.Detail);
end;

procedure TDLPs2604bBusyBeatTest.CheckPublisher(pFx: TC4Fx);
begin
  var Db: string:= pFx.P('busy2.sqlite');
  var Key: string:= LowerCase(TPath.GetFullPath(Db));
  var WithField: string:= '';
  var Without: string:= '';
  var Named: Boolean:= False;
  var Run: TDLAsyncProcess:= StartEngine(pFx, ['index', pFx.P('src'), '--db', Db], ENV_DELAY, FILE_DELAY_TEXT);
  try
    var Leaf: string:= BeatLeaf(Run.ProcessId);
    // The pipe opens before the store does: ask until the writer field names the DB (or the run ends).
    while not Named and Run.Running and (Run.ElapsedMs < PUBLISH_LIMIT_MS) do  // dl:ok side-effect-in-short-circuit@17f1 -- REVIEWED 2026-12-24 PS26-04B: Running and ElapsedMs only refresh the cached end state of the child, a skipped call changes nothing
    begin
      var Reply: string:= TBeatKit.SendPipe(Leaf, 'status'#9'beat'#9'writing', ASK_MS);
      if Reply <> '' then
        WithField:= Reply;
      Named:= NamesDb(Reply, Key);
      if Named then
        Without:= TBeatKit.SendPipe(Leaf, 'status'#9'beat', ASK_MS)
      else
        Sleep(ASK_GAP_MS);
    end;
    Run.WaitOrKill(PUBLISH_END_MS);
  finally
    Run.Free;
  end;
  FRec.Add(ID_BB5, Named, 'reply=' + WithField);
  FRec.Add(ID_BB6, Without.StartsWith('status') and not Without.Contains(WRITING_FIELD), 'reply=' + Without);
end;

procedure TDLPs2604bBusyBeatTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('ps2604bbeat');
  try
    for var I: Integer:= 1 to UNIT_COUNT do
      Fx.Put(Format('src\BusyUnit%d.pas', [I]), Format('unit BusyUnit%d;'#13#10#13#10'interface'#13#10#13#10'procedure Work%0:d(A: Integer);'#13#10#13#10 +
        'implementation'#13#10#13#10'procedure Work%0:d(A: Integer);'#13#10'begin'#13#10'  if A > 0 then Work%0:d(A - 1);'#13#10'end;'#13#10#13#10'end.'#13#10, [I]));
    CheckVictim(Fx);
    CheckPublisher(Fx);
  finally
    Fx.Free;
  end;
end;

procedure TDLPs2604bBusyBeatTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2604bBusyBeatTest.T1BusyBeatCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1BusyBeatCheck', [ID_BB1, ID_BB2, ID_BB3, ID_BB4, ID_BB5, ID_BB6]);
  TDUnitX.RegisterTestFixture(TDLPs2604bBusyBeatTest);

end.