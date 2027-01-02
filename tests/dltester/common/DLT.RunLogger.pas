unit DLT.RunLogger;

/// <summary>The DUnitX logger that ties the hygiene plan together for one tester run:
/// temp scopes (DLT.Temp), the shared results file (DLT.Results) and progress on request
/// (DLT.Progress).</summary>
/// <remarks>Per test: OnBeginTest opens the temp test scope, marks the current test and snapshots the
/// DLT.Process spawn and DLT.Engine in-process counters (DTEST-PARITY P4: the line carries their deltas; every test of a fixture also carries those of its [SetupFixture], BookedCount);
/// OnEndTest writes the results line, then -- in a finally -- closes the temp scope
/// (folders deleted on PASS and on FAIL) and rewrites progress.json. Per fixture the
/// same for [SetupFixture] folders. A `stop` request is honoured after the test in
/// flight: RUN-END is written, temp is cleaned up and the process ends with
/// DLT_EXIT_STOPPED. Single-threaded DUnitX runs only (the default).</remarks>

interface

uses
  System.SysUtils,
  System.Diagnostics,
  DUnitX.TestFramework,
  DUnitX.Loggers.Null,
  DLT.Results,
  DLT.Progress;

type
  /// <summary>ITestLogger implementation (the events it does not need stay TDUnitXNullLogger's no-ops); add it to the runner before Execute.</summary>
  TDLRunLogger = class(TDUnitXNullLogger)
  private
    FResults: TDLResultsWriter;
    FProgress: TDLProgress;
    FServer: TDLStatusServer;
    FProgressPath: string;
    FRunWatch: TStopwatch;
    FTestWatch: TStopwatch;
    FTestSpawns0: Int64;
    FTestInProc0: Int64;
    FFixSpawns0: Int64;
    FFixInProc0: Int64;
    FFirstInFixture: Boolean;
    FTestIsFirst: Boolean;
    FSetupSpawns: Int64;
    FSetupInProc: Int64;
    FPass: Integer;
    FFail: Integer;
    FSkip: Integer;
    procedure WriteProgress;
    procedure StopNow;
  public
    /// <summary>Constructor: begins the DLT.Temp run (if not yet begun) and opens the results writer.</summary>
    constructor Create;
    /// <summary>Stops the status pipe and frees the writer and counters.</summary>
    destructor Destroy; override;
    /// <summary>The area column for a test: its first category, else its fixture's, else '-'.</summary>
    /// <param name="pTest">The test.</param>
    /// <returns>The area text.</returns>
    class function AreaOf(const pTest: ITestInfo): string;
    /// <summary>The message column of a test's results line: the DUnitX message, then the folders
    /// the test could not delete (DLT.Temp NoteUndeleted), so a leak names the test that made it.</summary>
    /// <param name="pMessage">The DUnitX message ('' for most passes).</param>
    /// <param name="pUndeleted">The notes taken for this test (TDLTempRun.TakeUndeleted).</param>
    /// <returns>pMessage unchanged when pUndeleted is empty; else pMessage, ` | ` when it is not
    /// empty, then `undeleted: ` and the notes joined by `; `.</returns>
    class function WithUndeleted(const pMessage: string; const pUndeleted: TArray<string>): string;
    /// <summary>The engine_spawns / engine_inproc figure of a results line: the test's own delta plus, for every test after the first of its fixture, what the fixture's [SetupFixture] did.</summary>
    /// <param name="pOwn">The counter delta since the test began (for the first test it already includes the setup's).</param>
    /// <param name="pSetup">The counter delta of the fixture's [SetupFixture].</param>
    /// <param name="pFirst">True for the first test of the fixture.</param>
    /// <returns>pOwn for the first test; pOwn + pSetup for any later one (a test reads what the setup produced, so P4 sees the engine use).</returns>
    class function BookedCount(pOwn, pSetup: Int64; pFirst: Boolean): Int64;
    /// <summary>The stderr line that announces a skipped test: DLT_SKIP_PREFIX, the name as the NUnit XML readers build it, a tab, the reason.</summary>
    /// <param name="pFixture">Fixture name.</param>
    /// <param name="pTest">Test (case) name, with or without the fixture in front.</param>
    /// <param name="pMessage">The Assert.Pass text.</param>
    /// <returns>One line.</returns>
    class function SkipLine(const pFixture, pTest, pMessage: string): string;
    /// <summary>RUN-START, progress.json and the status pipe.</summary>
    /// <param name="pThreadId">DUnitX thread id (unused: single-threaded runs).</param>
    /// <param name="pTestCount">Tests registered.</param>
    /// <param name="pTestActiveCount">Tests the run will execute (the progress total).</param>
    procedure OnTestingStarts(const pThreadId: TThreadID; pTestCount, pTestActiveCount: Cardinal); override;
    /// <summary>Opens the fixture temp scope.</summary>
    /// <param name="pThreadId">DUnitX thread id (unused: single-threaded runs).</param>
    /// <param name="pFixture">The fixture.</param>
    procedure OnStartTestFixture(const pThreadId: TThreadID; const pFixture: ITestFixtureInfo); override;
    /// <summary>Opens the test temp scope; marks the current test; discards undeleted notes made
    /// outside a test (fixture setup / teardown: on ErrOutput already, and not this test's).</summary>
    /// <param name="pThreadId">DUnitX thread id (unused: single-threaded runs).</param>
    /// <param name="pTest">The test.</param>
    procedure OnBeginTest(const pThreadId: TThreadID; const pTest: ITestInfo); override;
    /// <summary>Results line (its message carries the folders the test could not delete, see
    /// WithUndeleted); then (finally) closes the test temp scope, rewrites progress.json and honours `stop`.
    /// A pass WITH a message is a SKIP: DUnitX has no Assert.Ignore, so Assert.Pass(text) is how a test says it did not
    /// check anything. It is booked as SKIP and announced on stderr (SkipLine), because the NUnit XML drops the text.</summary>
    /// <param name="pThreadId">DUnitX thread id (unused: single-threaded runs).</param>
    /// <param name="pTest">The test.</param>
    procedure OnEndTest(const pThreadId: TThreadID; const pTest: ITestResult); override;
    /// <summary>Closes the fixture temp scope (its folders stay when a test of it failed) and sets the system style again when a test left another
    /// VCL style behind: under a style a form gets no menu from Windows and other borders, so the sizes a later test measures would be wrong.</summary>
    /// <param name="pThreadId">DUnitX thread id (unused: single-threaded runs).</param>
    /// <param name="pResults">The fixture results (failure + error counts).</param>
    procedure OnEndTestFixture(const pThreadId: TThreadID; const pResults: IFixtureResult); override;
    /// <summary>RUN-END; progress state done; the status pipe stops.</summary>
    /// <param name="pRunResults">The run results.</param>
    procedure OnTestingEnds(const pRunResults: IRunResults); override;
  end;

const
  /// <summary>Start of the stderr line that names a skipped test (read by DLBattery.exe).</summary>
  DLT_SKIP_PREFIX = 'DLT.Skip: ';
  /// <summary>Exit code of a run ended by a `stop` request.</summary>
  DLT_EXIT_STOPPED = 4;

implementation

uses
  DLT.Beeps,
  DLT.CrashKeep,
  DLT.FbTurn,
  Vcl.Themes,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Temp,
  DLT.Process,
  DLT.Engine;

const
  EXIT_FAILED = 1;

constructor TDLRunLogger.Create;
begin
  inherited Create;
  var Run: TDLTempRun:= TDLTemp.BeginRun;
  var Exe: string:= ExtractFileName(ParamStr(0));
  FResults:= TDLResultsWriter.Create(TDLResultsWriter.TakePath(Run.Base, TPath.Combine(Run.Root, 'children.tsv')), Run.RunId, Exe);
  FProgress:= TDLProgress.Create(Run.RunId, Exe);
  FProgressPath:= TPath.Combine(Run.Root, 'progress.json');
  FRunWatch:= TStopwatch.StartNew;
end;

destructor TDLRunLogger.Destroy;
begin
  FreeAndNil(FServer);
  FProgress.Free;
  FResults.Free;
  inherited;
end;

class function TDLRunLogger.AreaOf(const pTest: ITestInfo): string;
begin
  Result:= '-';
  var Cats: TList<string>:= pTest.GetCategories;
  if (Cats <> nil) and (Cats.Count > 0) then Exit(Cats.Items[0]);
  if pTest.Fixture = nil then Exit;
  Cats:= pTest.Fixture.GetCategories;
  if (Cats <> nil) and (Cats.Count > 0) then Result:= Cats.Items[0];
end;

class function TDLRunLogger.BookedCount(pOwn, pSetup: Int64; pFirst: Boolean): Int64;
begin
  Result:= if pFirst then pOwn else pOwn + pSetup;
end;

class function TDLRunLogger.WithUndeleted(const pMessage: string; const pUndeleted: TArray<string>): string;
begin
  Result:= pMessage;
  if Length(pUndeleted) = 0 then Exit;
  if Result <> '' then Result:= Result + ' | ';
  Result:= Result + 'undeleted: ' + string.Join('; ', pUndeleted);
end;

class function TDLRunLogger.SkipLine(const pFixture, pTest, pMessage: string): string;
begin
  var Name: string:= if pTest.StartsWith(pFixture + '.') then pTest else pFixture + '.' + pTest;
  Result:= DLT_SKIP_PREFIX + Name + #9 + TDLResultsWriter.OneLine(pMessage);
end;

procedure TDLRunLogger.WriteProgress;
begin
  try
    if TDirectory.Exists(ExtractFileDir(FProgressPath)) then FProgress.WriteAtomic(FProgressPath);
  except
    on E: Exception do System.Writeln(ErrOutput, 'DLT.RunLogger: progress.json not written -- ', E.Message);
  end;
end;

procedure TDLRunLogger.StopNow;
begin
  FProgress.SetState('stopped');
  FResults.RunEnd(FProgress.Done, FPass, FFail, FSkip, FRunWatch.ElapsedMilliseconds, DLT_EXIT_STOPPED);
  FreeAndNil(FServer);
  TDLTemp.EndRun;
  System.Writeln(ErrOutput, 'DLTester: stopped on request after ', FProgress.Done, ' test(s)');
  Halt(DLT_EXIT_STOPPED);  // dl:ok halt-in-library@7689 -- REVIEWED 2026-12-03 DTEST-HYG: the plan's `stop` contract ends the tester after the test in flight; DUnitX offers no abort, and RUN-END + temp cleanup ran just above
end;

procedure TDLRunLogger.OnTestingStarts(const pThreadId: TThreadID; pTestCount, pTestActiveCount: Cardinal);
begin
  TDLBeeps.Start;
  FProgress.SetTotal(pTestActiveCount);
  FResults.RunStart(pTestActiveCount, TDLEngine.ModeText);
  WriteProgress;
  FServer:= TDLStatusServer.Create(FProgress);
end;

procedure TDLRunLogger.OnStartTestFixture(const pThreadId: TThreadID; const pFixture: ITestFixtureInfo);
begin
  TDLTemp.Run.EnterFixture;
  { Engine work of [SetupFixture] (shared by every case of a provider test) belongs to the first test of the fixture. }
  FFixSpawns0:= TDLProcess.SpawnCount;
  FFixInProc0:= TDLEngine.InProcCount;
  FFirstInFixture:= True;
end;

procedure TDLRunLogger.OnBeginTest(const pThreadId: TThreadID; const pTest: ITestInfo);
begin
  if FFirstInFixture then TDLBeeps.Report(pTest.Fixture.FullName + ' (set-up)');
  TDLTemp.Run.EnterTest;
  TDLTemp.Run.TakeUndeleted; { a fixture setup / teardown's notes: already on ErrOutput, not this test's }
  FProgress.BeginTest(pTest.FullName);
  TDLCrashKeep.CurrentTest:= pTest.FullName;
  WriteProgress;
  if FFirstInFixture then
  begin
    FTestSpawns0:= FFixSpawns0;
    FTestInProc0:= FFixInProc0;
    FSetupSpawns:= TDLProcess.SpawnCount - FFixSpawns0;
    FSetupInProc:= TDLEngine.InProcCount - FFixInProc0;
    FTestIsFirst:= True;
    FFirstInFixture:= False;
  end
  else
  begin
    FTestSpawns0:= TDLProcess.SpawnCount;
    FTestInProc0:= TDLEngine.InProcCount;
    FTestIsFirst:= False;
  end;
  FTestWatch:= TStopwatch.StartNew;
end;

procedure TDLRunLogger.OnEndTest(const pThreadId: TThreadID; const pTest: ITestResult);
begin
  TDLBeeps.Report(pTest.Test.FullName);
  var Ms: Int64:= FTestWatch.ElapsedMilliseconds;
  var Outcome: TDLOutcome;
  case pTest.ResultType of
    TTestResultType.Pass: Outcome:= if pTest.Message.Trim = '' then doPass else doSkip;
    TTestResultType.Warning: Outcome:= doPass;
    TTestResultType.Ignored: Outcome:= doSkip;
  else
    Outcome:= doFail;
  end;
  { first the folders: what could not be deleted stands in the result line of this test }
  try
    TDLTemp.Run.LeaveTest(Outcome = doFail);
  except
    on E: Exception do System.Writeln(ErrOutput, 'DLT.RunLogger: work folders of ', pTest.Test.FullName, ' -- ', E.Message);  // a failed clean-up is no failed test
  end;
  try
    case Outcome of
      doPass: Inc(FPass);
      doFail: Inc(FFail);
      doSkip: Inc(FSkip);
    end;
    if (Outcome = doSkip) and (pTest.ResultType = TTestResultType.Pass) then
      System.Writeln(ErrOutput, SkipLine(pTest.Test.Fixture.Name, pTest.Test.Name, pTest.Message));
    FResults.TestLine(AreaOf(pTest.Test), pTest.Test.FullName, Outcome, Ms,
      WithUndeleted(pTest.Message, TDLTemp.Run.TakeUndeleted),
      BookedCount(TDLProcess.SpawnCount - FTestSpawns0, FSetupSpawns, FTestIsFirst),
      BookedCount(TDLEngine.InProcCount - FTestInProc0, FSetupInProc, FTestIsFirst));
  finally
    FProgress.EndTest(Ord(Outcome), Ms);
    WriteProgress;
  end;
  if FProgress.StopRequested then StopNow;
end;

procedure TDLRunLogger.OnEndTestFixture(const pThreadId: TThreadID; const pResults: IFixtureResult);
begin
  TDLFbTurn.Release(pResults.Fixture.FullName);
  TDLTemp.Run.LeaveFixture((pResults.FailureCount + pResults.ErrorCount) > 0);
  if TStyleManager.IsCustomStyleActive then TStyleManager.TrySetStyle(TStyleManager.SystemStyleName, False);
end;

procedure TDLRunLogger.OnTestingEnds(const pRunResults: IRunResults);
begin
  var ExitCode: Integer:= if pRunResults.AllPassed then 0 else EXIT_FAILED;
  FProgress.SetState('done');
  FResults.RunEnd(FPass + FFail + FSkip, FPass, FFail, FSkip, FRunWatch.ElapsedMilliseconds, ExitCode);
  FreeAndNil(FServer);
end;

end.
