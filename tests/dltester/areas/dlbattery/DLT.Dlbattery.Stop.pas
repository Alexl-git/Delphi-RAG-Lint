unit DLT.Dlbattery.Stop;

/// <summary>`DLBattery stop`: a running driver ends with its testers and what they started, and leaves no process and no temp folder.</summary>
/// <remarks>The runs are real ones: the category hygplant, whose tests sleep, and a scratch tree with a sleeping runner. TEMP and DLTESTER_TEMP of each
/// lie in the folder of the test, so what is left there is left by that run. Category dlbattery.</remarks>

interface

uses
  DUnitX.TestFramework,
  Winapi.Windows,
  DLB.Spawn;

type
  /// <summary>Stopped runs.</summary>
  [TestFixture]
  [Category('dlbattery')]
  TDLTDlbatteryStopTest = class
  strict private
    FDir: string;
    FRun: TDLBChild;
    FHandles: TArray<THandle>;
    procedure Start(const pArgs: TArray<string>; pSlowMs: Integer);
    class function RunPids: TArray<Cardinal>;
    procedure WaitForTester;
    procedure Hold;
    function Output: string;
    procedure CheckGone;
  public
    /// <summary>A folder per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Ends what a red test left.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Without grace a tester in the middle of a test is ended with its driver: no process of the run lives, its folders are gone, the exit code is 4.
    /// Controls: before the stop at least three processes and the folders are there; `--list` names the run; a stop for another checkout, or for a process
    /// that is no run, does not touch it.</summary>
    [Test] procedure StopEndsTheTree;
    /// <summary>With grace the tester finishes its test, ends by itself and writes the end of its results: exit code 4 there too.</summary>
    [Test] procedure TesterGetsTimeToEnd;
    /// <summary>The battery with a runner that sleeps, stopped by its checkout: the runner is gone, and so is the log folder nobody named.</summary>
    [Test] procedure BatteryWithARunnerIsStopped;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLB.Stop,
  DLT.Paths,
  DLT.Process,
  DLT.Progress,
  DLT.T4e.BuiltExes,
  DLT.Temp;

const
  LIMIT_MS = 300_000;
  LONG_MS = 600_000;
  SHORT_MS = 3_000;
  COUNT_MS = 20_000;
  SLICE_MS = 100;
  LEAST_PROCESSES = 3;
  GRACE_SEC = '120';
  EXIT_NO_RUN = 5;
  SLOW_VAR = 'DLTESTER_HYG_SLOW_MS';

procedure TDLTDlbatteryStopTest.Setup;
begin
  FDir:= TDLTemp.NewTestDir('DlbStop', 'run');
  FRun:= nil;
  FHandles:= nil;
end;

procedure TDLTDlbatteryStopTest.TearDown;
begin
  if Assigned(FRun) then FRun.KillTree;
  FreeAndNil(FRun);
  for var H: THandle in FHandles do CloseHandle(H);
end;

{ The driver with a TEMP of its own. }
procedure TDLTDlbatteryStopTest.Start(const pArgs: TArray<string>; pSlowMs: Integer);
begin
  var Exe: string:= DLBatteryExe;
  { DLTESTER_RESULTS too: this run's logger points it at a file for children, and TesterGetsTimeToEnd reads the inner run's rows }
  var Names: TArray<string>:= ['TEMP', 'TMP', 'DLTESTER_TEMP', SLOW_VAR, 'DLTESTER_RESULTS'];
  var Values: TArray<string>:= [TPath.Combine(FDir, 'tmp'), TPath.Combine(FDir, 'tmp'), TPath.Combine(FDir, 'base'), pSlowMs.ToString,
    TPath.Combine(FDir, 'base\results.tsv')];
  TDLTemp.EnsureDir(Values[0]);
  TDLTemp.EnsureDir(Values[2]);
  var Saved: TArray<string>:= nil;
  for var I: Integer:= 0 to High(Names) do
  begin
    Saved:= Saved + [GetEnvironmentVariable(Names[I])];
    SetEnvironmentVariable(PChar(Names[I]), PChar(Values[I]));
  end;
  try
    FRun:= TDLBChild.Create;
    FRun.Start(Exe, pArgs, FDir, TPath.Combine(FDir, 'out.txt'), TPath.Combine(FDir, 'err.txt'));
  finally
    for var I: Integer:= 0 to High(Names) do SetEnvironmentVariable(PChar(Names[I]), if Saved[I] = '' then nil else PChar(Saved[I]));
  end;
end;

{ The only job of this process is that of the run. }
class function TDLTDlbatteryStopTest.RunPids: TArray<Cardinal>;
begin
  Result:= TDLBChild.LivePids;
end;

function TDLTDlbatteryStopTest.Output: string;
begin
  Result:= TDLBChild.ReadLog(TPath.Combine(FDir, 'out.txt')) + TDLBChild.ReadLog(TPath.Combine(FDir, 'err.txt'));
end;

{ Until a tester of the run says that it sleeps. }
procedure TDLTDlbatteryStopTest.WaitForTester;
begin
  var Until_: UInt64:= GetTickCount64 + LIMIT_MS;
  repeat
    for var Pid: Cardinal in RunPids do
    begin
      var Answer: string;
      if WaitNamedPipe(PChar(TDLStatusClient.PipeNameOf(Pid)), 1) and TDLStatusClient.Ask(TDLStatusClient.PipeNameOf(Pid), 'status', LIMIT_MS, Answer) and
        Answer.Contains('Slow') then Exit;
    end;
    if FRun.Wait(SLICE_MS) then Assert.Fail('premise: the run ended before it was stopped; ' + Output);
  until GetTickCount64 > Until_;
  Assert.Fail('premise: no tester sleeps; ' + Output);
end;

procedure TDLTDlbatteryStopTest.Hold;
begin
  for var Pid: Cardinal in RunPids do
  begin
    var H: THandle:= OpenProcess(SYNCHRONIZE, False, Pid);
    if H <> 0 then FHandles:= FHandles + [H];
  end;
end;

procedure TDLTDlbatteryStopTest.CheckGone;
begin
  Assert.IsTrue(FRun.Wait(LIMIT_MS), 'the run has ended; ' + Output);
  Assert.AreEqual(DLB_EXIT_STOPPED, FRun.ExitCode, Output);
  { Windows counts a process for a moment after its end }
  var Until_: UInt64:= GetTickCount64 + COUNT_MS;
  while (FRun.ActiveProcesses > 0) and (GetTickCount64 < Until_) do Sleep(SLICE_MS);
  Assert.AreEqual(0, FRun.ActiveProcesses, 'processes in its job; ' + Output);
  for var H: THandle in FHandles do Assert.AreEqual(Cardinal(WAIT_OBJECT_0), WaitForSingleObject(H, 0), 'a process of the run lives; ' + Output);
  for var D: string in ['tmp', 'base'] do
    Assert.AreEqual('', string.Join(', ', TDirectory.GetDirectories(TPath.Combine(FDir, D))), 'folders left; ' + Output);
  Assert.Contains(Output, 'STOPPED: no process and no temp folder is left');
end;

function PlantRun: TArray<string>;
begin
  Result:= ['run', '--repo', TDLPaths.RepoRoot, '--no-build', '--tester', TPath.GetFileNameWithoutExtension(ParamStr(0)), '--exe', TDLPaths.EngineExe,
    '--categories', 'hygplant', '--own-station', 'all'];
end;

procedure TDLTDlbatteryStopTest.StopEndsTheTree;
begin
  Start(PlantRun, LONG_MS);
  WaitForTester;
  Hold;
  Assert.IsTrue(Length(FHandles) >= LEAST_PROCESSES, 'control: driver, starting and working tester; ' + Length(FHandles).ToString);
  Assert.AreEqual(1, Integer(Length(TDirectory.GetDirectories(TPath.Combine(FDir, 'tmp'), 'dltester-run-*'))), 'control: the folder of the run');
  Assert.IsTrue(Length(TDirectory.GetDirectories(TPath.Combine(FDir, 'base'))) >= 1, 'control: the folder of the tester');
  var R: TDLProcResult:= RunDLBattery(['stop', '--list'], '', LIMIT_MS);
  Assert.Contains(R.StdOut, Format('%d'#9'%s'#9'run ', [FRun.Pid, TDLPaths.RepoRoot]));
  R:= RunDLBattery(['stop', '--repo', FDir], '', LIMIT_MS);
  Assert.AreEqual(0, R.ExitCode, 'nothing of that checkout runs; ' + R.Both);
  Assert.Contains(R.StdOut, 'no DLBattery run of ' + FDir);
  Assert.AreEqual(EXIT_NO_RUN, RunDLBattery(['stop', '--pid', GetCurrentProcessId.ToString], '', LIMIT_MS).ExitCode, 'a tester is no run');
  Assert.IsFalse(FRun.Wait(0), 'control: it still runs');
  R:= RunDLBattery(['stop', '--pid', FRun.Pid.ToString, '--grace-sec', '0'], '', LIMIT_MS);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.Contains(R.StdOut, 'nothing is left');
  CheckGone;
end;

procedure TDLTDlbatteryStopTest.TesterGetsTimeToEnd;
begin
  Start(PlantRun, SHORT_MS);
  WaitForTester;
  Hold;
  var R: TDLProcResult:= RunDLBattery(['stop', '--pid', FRun.Pid.ToString, '--grace-sec', GRACE_SEC], '', LIMIT_MS);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  CheckGone;
  var Ends: Integer:= 0;
  for var L: string in TFile.ReadAllLines(TPath.Combine(FDir, 'base\results.tsv')) do
    if L.Contains('RUN-END') and L.Contains('exit=' + DLB_EXIT_STOPPED.ToString) then Inc(Ends);
  Assert.AreEqual(1, Ends, 'the tester ended by itself; ' + TFile.ReadAllText(TPath.Combine(FDir, 'base\results.tsv')));
end;

procedure TDLTDlbatteryStopTest.BatteryWithARunnerIsStopped;
begin
  var Tree: string:= TPath.Combine(FDir, 'tree');
  var Mark: string:= TPath.Combine(FDir, 'started');
  TDLTemp.EnsureDir(TPath.Combine(Tree, 'tests\slow'));
  TFile.WriteAllText(TPath.Combine(Tree, 'tests\slow\run_slow.ps1'), Format('[IO.File]::WriteAllText(''%s'', ''x'')'#13#10'Start-Sleep -Seconds 600'#13#10, [Mark]), TEncoding.ASCII);
  Start(['--repo', Tree, '--tier', 'all', '--skip-prepare', '--heartbeat-min', '0'], 0);
  var Until_: UInt64:= GetTickCount64 + LIMIT_MS;
  while not TFile.Exists(Mark) and (GetTickCount64 < Until_) and not FRun.Wait(SLICE_MS) do;
  Assert.IsTrue(TFile.Exists(Mark), 'premise: the runner started; ' + Output);
  Hold;
  Assert.AreEqual(1, Integer(Length(TDirectory.GetDirectories(TPath.Combine(FDir, 'tmp'), 'draglint_battery_*'))), 'control: the log folder');
  var R: TDLProcResult:= RunDLBattery(['stop', '--repo', Tree, '--grace-sec', '0'], '', LIMIT_MS);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  CheckGone;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTDlbatteryStopTest);

end.