unit DLT.V312tails.LockWait;

/// <summary>An index run that waits for the write lock of its index says so, and an engine that stands still does not hold it for ever.</summary>
/// <remarks>This tester holds the write lock and owns a heartbeat pipe that takes a request and never answers. Real spawned engines
/// only. Category v312tails.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One index run beside a held lock.</summary>
  [TestFixture]
  [Category('v312tails')]
  TDLTV312tailsLockWaitTest = class
  strict private
    FWork: string;
    FDb: string;
    FSaid: string;
    FElapsed: Int64;
    procedure RunBesideLock(pWithStandingEngine, pInsideAStage: Boolean);
  public
    /// <summary>Makes an index of one unit.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The run gives up after its time limit although an engine that stands still takes its question.</summary>
    [Test] procedure StandingEngine_RunEnds;
    /// <summary>The line of the stage names the wait.</summary>
    [Test] procedure StageLine_NamesTheWait;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.SysUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.T4fs1.Sqlite,
  DLT.WorkDir,
  DRagLint.Core.ControlChannel;

const
  HOLD_MS = 20000;
  GIVEN_UP_MS = 15000;
  END_MS = 120000;
  PIPE_BUFFER = 4096;
  LOCK_LIMIT = 'DRAGLINT_BUSY_TIMEOUT_MS';
  LOCK_LIMIT_MS = '5000';
  LINE_EVERY = 'DRAGLINT_STAGE_HEARTBEAT_MS';
  LINE_EVERY_MS = '500';
  GATE = 'DRAGLINT_TEST_GATE_calls';
  LOOK_MS = 50;

procedure TDLTV312tailsLockWaitTest.Setup;
begin
  FWork:= TDLWorkDir.New('v312tails');
  FDb:= TPath.Combine(FWork, 'lock.sqlite');
  TDirectory.CreateDirectory(TPath.Combine(FWork, 'src'));
  TFile.WriteAllText(TPath.Combine(FWork, 'src\uLock.pas'), 'unit uLock;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10, TEncoding.ASCII);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', FDb, '--library-db', 'none'], FWork);
end;

procedure TDLTV312tailsLockWaitTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV312tailsLockWaitTest.RunBesideLock(pWithStandingEngine, pInsideAStage: Boolean);  // dl:ok boolean-flag-parameter@cf87 -- the two circumstances of one run
begin
  var Reached:= TPath.Combine(FWork, 'calls.reached');
  var Pipe: THandle:= INVALID_HANDLE_VALUE;
  var Victim: TDLAsyncProcess:= nil;
  var Hold: TT4fSqliteHold:= nil;
  try
    if not pInsideAStage then
      Hold:= TT4fSqliteHold.Create(FDb);
    if pWithStandingEngine then
    begin
      Pipe:= CreateNamedPipe(PChar(Format('\\.\pipe\drag-lint-beat-%s-s%d-p%d', [CurrentUserSidString, CurrentSessionId, GetCurrentProcessId])),
        PIPE_ACCESS_DUPLEX, PIPE_TYPE_BYTE or PIPE_WAIT, PIPE_UNLIMITED_INSTANCES, PIPE_BUFFER, PIPE_BUFFER, 0, nil);
      Assert.AreNotEqual(INVALID_HANDLE_VALUE, Pipe, 'no pipe');
    end;
    SetEnvironmentVariable(LOCK_LIMIT, LOCK_LIMIT_MS);
    SetEnvironmentVariable(LINE_EVERY, LINE_EVERY_MS);
    if pInsideAStage then
      SetEnvironmentVariable(GATE, PChar(FWork));
    try
      Victim:= TDLAsyncProcess.Start(TDLPaths.EngineExe, ['index', TPath.Combine(FWork, 'src'), '--db', FDb, '--library-db', 'none', '--resolve-only'], FWork);
    finally
      SetEnvironmentVariable(LOCK_LIMIT, nil);
      SetEnvironmentVariable(LINE_EVERY, nil);
      SetEnvironmentVariable(GATE, nil);
    end;
    if pInsideAStage then
    begin
      while Victim.Running and not TFile.Exists(Reached) do  // dl:ok side-effect-in-short-circuit -- Running only refreshes the end state of the child
        Sleep(LOOK_MS);
      Hold:= TT4fSqliteHold.Create(FDb);
      TFile.WriteAllText(TPath.Combine(FWork, 'calls.go'), '');
    end;
    Victim.WaitFor(HOLD_MS);
    FElapsed:= Victim.ElapsedMs;
    FreeAndNil(Hold);
    if Pipe <> INVALID_HANDLE_VALUE then
      CloseHandle(Pipe);  // a run that still waits for the answer goes on now
    Victim.WaitOrKill(END_MS);
    FSaid:= Victim.Outcome.Both;
  finally
    Hold.Free;
    Victim.Free;
  end;
end;

procedure TDLTV312tailsLockWaitTest.StandingEngine_RunEnds;
begin
  RunBesideLock(True, False);
  Assert.IsTrue(FSaid.Contains('database is locked'), FSaid);
  Assert.IsTrue(FElapsed < GIVEN_UP_MS, Format('%d ms: %s', [FElapsed, FSaid]));
end;

procedure TDLTV312tailsLockWaitTest.StageLine_NamesTheWait;
begin
  RunBesideLock(False, True);
  Assert.IsTrue(FSaid.Contains('for the write lock (no engine names itself as the holder)'), FSaid);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312tailsLockWaitTest);

end.
