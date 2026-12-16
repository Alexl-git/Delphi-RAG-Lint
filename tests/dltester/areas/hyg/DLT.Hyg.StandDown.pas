unit DLT.Hyg.StandDown;

/// <summary>Pins that a maintenance stand-down (`stop-now` / `shutdown` through the control channel)
/// cannot end a DLTester: the in-process engine opens no control channel (DLT.Engine calls
/// DRagLint.Core.ControlChannel.SetInProcessHost), while a SPAWNED engine still takes the stand-down.</summary>
/// <remarks>1.66 TAILS166-D. Before: an in-process `index` listened on a pipe named by the TESTER's pid,
/// build\stage-engine.ps1 sends `stop-now` to every engine of the user on each deploy, and the index
/// stand-down gate ended the run with Halt(4) -- the whole tester died without a RUN-END line
/// (a full DLTester1 run stopped silently at 7531 tests). The request is sent only to the control pipe
/// whose status lists this test's own database, so no other engine is ever asked. Category hyg.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Control-channel stand-down vs the in-process engine.</summary>
  [TestFixture]
  [Category('hyg')]
  THygStandDownTests = class
  public
    /// <summary>A stand-down aimed at the database an IN-PROCESS index is writing finds no channel:
    /// the index finishes (exit 0) and the tester lives on.</summary>
    [Test] procedure InProcessIndexIgnoresStandDown;
    /// <summary>Positive control: the same sender stops a SPAWNED engine's index of its database
    /// (exit CONTROL_EXIT_STOOD_DOWN), so "found no channel" above is not a sender that never works.</summary>
    [Test] procedure SpawnedIndexTakesStandDown;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  DRagLint.Core.ControlChannel,
  DLT.Engine,
  DLT.Process,
  DLT.Paths,
  DLT.WorkDir;

const
  DELAY_VAR = 'DRAGLINT_TEST_INDEX_FILE_DELAY_MS';
  FILE_DELAY_MS = '700';  { per file: 4 files keep the walk open ~3 s, long enough for the sender }
  UNIT_COUNT = 4;
  CONNECT_MS = 200;
  POLL_MS = 50;
  STAND_DOWN_WAIT = #9'1000';  { the shutdown request's graceful deadline argument, ms }
  SPAWN_TIMEOUT_MS = 120000;
  CR = #13#10;

type
  /// <summary>Until stopped: finds the control pipe whose status lists the database and asks it to stand down.</summary>
  TStandDownSender = class(TThread)
  private
    FDb: string;
    FSent: Boolean;
  protected
    procedure Execute; override;
  public
    constructor Create(const pDb: string);
    /// <summary>True once a holder of the database was found and asked.</summary>
    property Sent: Boolean read FSent;
  end;

constructor TStandDownSender.Create(const pDb: string);
begin
  inherited Create(False);
  FDb:= pDb;
end;

procedure TStandDownSender.Execute;
begin
  try
    while not Terminated and not FSent do
    begin
      for var Pipe: string in ListControlPipesForThisUser do
      begin
        var Reply, Err: string;
        if ControlRequest(Pipe, CONTROL_MSG_STATUS, CONNECT_MS, Reply, Err) and ContainsText(Reply, FDb) then
        begin
          FSent:= ControlRequest(Pipe, CONTROL_MSG_SHUTDOWN + STAND_DOWN_WAIT, CONNECT_MS, Reply, Err);
          Break;
        end;
      end;
      if not FSent then Sleep(POLL_MS);
    end;
  except
    on E: Exception do System.Writeln(ErrOutput, 'DLT.Hyg.StandDown sender: ', E.Message);
  end;
end;

/// <summary>Writes UNIT_COUNT one-routine units into pSrc.</summary>
procedure PutUnits(const pSrc: string);
begin
  TDirectory.CreateDirectory(pSrc);
  for var I: Integer:= 1 to UNIT_COUNT do
  begin
    var N: string:= 'uSd' + IntToStr(I);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(pSrc, N + '.pas'), 'unit ' + N + ';' + CR + 'interface' + CR +
      'procedure P' + N + ';' + CR + 'implementation' + CR + 'procedure P' + N + ';' + CR + 'begin' + CR + 'end;' + CR +
      'end.' + CR);
  end;
end;

procedure THygStandDownTests.InProcessIndexIgnoresStandDown;
begin
  var Work: string:= TDLWorkDir.New('hyg-standdown-inproc');
  try
    var Src: string:= TPath.Combine(Work, 'src');
    PutUnits(Src);
    var Db: string:= TPath.Combine(Work, 'sd.sqlite');
    SetEnvironmentVariable(DELAY_VAR, FILE_DELAY_MS);
    var Sender: TStandDownSender:= TStandDownSender.Create(Db);
    try
      var R: TDLRunResult:= TDLEngine.RunInProc(['index', Src, '--db', Db], Work);
      Sender.Terminate;
      Sender.WaitFor;
      { Before the fix this line is never reached: the stand-down Halt(4) ends the tester. }
      Assert.AreEqual(0, R.ExitCode, 'the in-process index finished: ' + R.Both);
      Assert.IsFalse(Sender.Sent, 'no control channel of the in-process engine held the database');
    finally
      Sender.Free;
      SetEnvironmentVariable(DELAY_VAR, nil);
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure THygStandDownTests.SpawnedIndexTakesStandDown;
begin
  var Exe: string:= TDLPaths.EngineExe;
  Assert.IsTrue(Exe <> '', 'engine exe not found (set DLTESTER_ENGINE_EXE)');
  var Work: string:= TDLWorkDir.New('hyg-standdown-spawn');
  try
    var Src: string:= TPath.Combine(Work, 'src');
    PutUnits(Src);
    var Db: string:= TPath.Combine(Work, 'sd.sqlite');
    SetEnvironmentVariable(DELAY_VAR, FILE_DELAY_MS);  { inherited by the child }
    var Sender: TStandDownSender:= TStandDownSender.Create(Db);
    try
      var R: TDLProcResult:= TDLProcess.Run(Exe, ['index', Src, '--db', Db], Work, SPAWN_TIMEOUT_MS);
      Sender.Terminate;
      Sender.WaitFor;
      Assert.IsTrue(Sender.Sent, 'the sender found the spawned engine''s channel and asked it');
      Assert.AreEqual(CONTROL_EXIT_STOOD_DOWN, R.ExitCode, 'the spawned index stood down: ' + R.StdOut + R.StdErr);
    finally
      Sender.Free;
      SetEnvironmentVariable(DELAY_VAR, nil);
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(THygStandDownTests);

end.
