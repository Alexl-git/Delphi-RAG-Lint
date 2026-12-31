unit DLT.V316cli.StopNow;

/// <summary>`stop-now --wait 0` asks once and does not wait.</summary>
/// <remarks>Category v316cli. Until 2.16 the 0 meant the default of 5 seconds, in silence.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>What stop-now does with its --wait.</summary>
  [TestFixture]
  [Category('v316cli')]
  TDLTV316StopNowTest = class
  strict private
    FWork: string;
  public
    /// <summary>Writes and indexes a program of one unit.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>An index run between two files is busy: exit 1 at once, and the run goes on to its end. With 5 seconds it stopped at the next file.</summary>
    [Test] procedure WaitZero_BusyRun_GoesOn;
    /// <summary>An idle language server closes its index and ends; exit 0, also when its end is not seen yet.</summary>
    [Test] procedure WaitZero_IdleEngine_IsNotWaitedFor;
    /// <summary>A --wait that is no whole number of seconds is refused with exit 3; it used to mean 5.</summary>
    /// <param name="pValue">The text after --wait.</param>
    [Test]
    [TestCase('a word', 'soon')]
    [TestCase('negative', '-1')]
    procedure WaitThatIsNoNumber_IsRefused(const pValue: string);
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.SysUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs6.Common,
  DLT.V316cli.Sample,
  DLT.WorkDir;

const
  DELAY_VAR = 'DRAGLINT_TEST_INDEX_FILE_DELAY_MS';
  FILE_DELAY = '4000'; { shorter than the old 5 s: with them the run would stop at the next file }
  END_MS = 120000;
  POLL_MS = 100;
  TRIES = 100;
  EXIT_USAGE = 3;

procedure TDLTV316StopNowTest.SetupFixture;
begin
  FWork:= TSmallProgram.Make('v316clistop');
end;

procedure TDLTV316StopNowTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV316StopNowTest.WaitZero_BusyRun_GoesOn;
begin
  var Db: string:= TPath.Combine(FWork, 'busy.sqlite');
  SetEnvironmentVariable(DELAY_VAR, FILE_DELAY);
  var Index: TS6Live;
  try
    Index:= TS6Live.Create(TDLPaths.EngineExe, ['index', '--project', TSmallProgram.PROJECT, '--db', Db, '--library-db', 'none'], FWork);
  finally
    SetEnvironmentVariable(DELAY_VAR, nil);
  end;
  try
    var Seen: TDLProcResult;
    for var I: Integer:= 1 to TRIES do
    begin
      Seen:= TDLProcess.Run(TDLPaths.EngineExe, ['stop-now', '--db', Db, '--dry-run'], FWork);
      if Seen.StdOut.Contains('  pid ') then Break;
      Sleep(POLL_MS);
    end;
    Assert.Contains(Seen.StdOut, '  pid ', 'the run is reachable');
    var Asked:= TDLProcess.Run(TDLPaths.EngineExe, ['stop-now', '--db', Db, '--wait', '0'], FWork);
    Assert.AreEqual(1, Asked.ExitCode, Asked.Both);
    Assert.Contains(Asked.StdOut, 'BUSY');
    Assert.IsTrue(Index.WaitExit(END_MS), 'the run ends');
    Assert.AreEqual(0, Integer(Index.ExitCode), 'and was not stopped');
  finally
    Index.Free;
  end;
end;

procedure TDLTV316StopNowTest.WaitZero_IdleEngine_IsNotWaitedFor;
begin
  var Db: string:= TPath.Combine(FWork, TSmallProgram.INDEX);
  var Server: TS6Live:= TS6Live.Create(TDLPaths.EngineExe, ['lsp', '--db', Db], FWork);
  try
    Server.Send(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}'));
    Assert.IsTrue(Server.WaitId(1, END_MS) >= 0, 'the server answers');
    var Asked: TDLProcResult;
    for var I: Integer:= 1 to TRIES do { BUSY as long as it still works on its start }
    begin
      Asked:= TDLProcess.Run(TDLPaths.EngineExe, ['stop-now', '--db', Db, '--wait', '0'], FWork);
      if not Asked.StdOut.Contains('BUSY') then Break;
      Sleep(POLL_MS);
    end;
    Assert.AreEqual(0, Asked.ExitCode, Asked.Both);
    Assert.Contains(Asked.StdOut, 'exiting (stores closed)'); { "not waited for", or it had gone already }
    Assert.IsTrue(Server.WaitExit(END_MS), 'the server ends');
  finally
    Server.Free;
  end;
end;

procedure TDLTV316StopNowTest.WaitThatIsNoNumber_IsRefused(const pValue: string);
begin
  var Run:= TDLProcess.Run(TDLPaths.EngineExe, ['stop-now', '--db', TPath.Combine(FWork, 'nobody.sqlite'), '--wait', pValue], FWork);
  Assert.AreEqual(EXIT_USAGE, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdErr, '--wait');
  Assert.Contains(Run.StdErr, pValue);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV316StopNowTest);

end.
