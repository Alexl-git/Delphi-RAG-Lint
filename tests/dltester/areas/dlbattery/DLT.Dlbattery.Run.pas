unit DLT.Dlbattery.Run;

/// <summary>DLBattery.exe on a scratch tree whose runners pass, fail, skip, hang, need the engine and must run alone: result rows, summary, exit code.</summary>
/// <remarks>Until 2.6 these answers were compared with tests\run_battery.ps1, row by row; the expected rows below are those of the last comparison.
/// The runners are PowerShell files because that is what the battery runs. Category dlbattery.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process;

type
  /// <summary>Whole runs of the driver.</summary>
  [TestFixture]
  [Category('dlbattery')]
  TDLTDlbatteryRunTest = class
  strict private
    FTree: string;
    function Run(const pLogs: string; const pArgs: array of string): TDLProcResult;
  public
    /// <summary>Plants the tree.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>One runner at a time: each gets its state and exit code, the hanging one is a TIMEOUT, the run is red.</summary>
    [Test] procedure SerialRunRows;
    /// <summary>--jobs 3: the same rows in the same order, twice the budget, and the runner with a dl:serial mark is named as quarantined.</summary>
    [Test] procedure ParallelRunRows;
    /// <summary>A run in which the only runner skips exits 77 and says that nothing was checked, never "ALL GREEN".</summary>
    [Test] procedure SkippedRunIsNoPass;
    /// <summary>A missing optional input is listed; with --strict-inputs the run is red. Control: without it a passing run is not red for it.</summary>
    [Test] procedure MissingInputAndStrict;
    /// <summary>A missing prerequisite stops the run before any runner starts, exit 2.</summary>
    [Test] procedure MissingPrerequisiteRefuses;
    /// <summary>A runner is started without error boxes, so a program that lacks a DLL ends with an exit code and does not wait for a click.</summary>
    [Test] procedure RunnersHaveNoErrorBoxes;
    /// <summary>A battery that runs inside another one (DRAGLINT_BATTERY_PREPARED is set) does not prepare again.</summary>
    [Test] procedure NestedBatteryDoesNotPrepare;
    /// <summary>A pattern that selects no runner is refused, exit 5.</summary>
    [Test] procedure EmptySelectionRefuses;
    /// <summary>One wrong name beside a good one is refused with exit 5 and named, and no runner starts.</summary>
    /// <param name="pOption">The option that carries the names.</param>
    /// <param name="pNames">The names, comma separated.</param>
    /// <param name="pWrong">The name that matches nothing.</param>
    [Test]
    [TestCase('Include', '--include|run_pass,no_such_runner|no_such_runner', '|')]
    [TestCase('Exclude', '--exclude|run_slow,no_such_runner|no_such_runner', '|')]
    [TestCase('Categories', '--categories|nosucharea|nosucharea', '|')]
    procedure OneWrongNameRefuses(const pOption, pNames, pWrong: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DLT.T4e.BuiltExes,
  DLT.Temp;

const
  LIMIT_MS = 300_000;
  { pwsh alone took more than 4 s to start on a loaded machine }
  BUDGET_SEC = '30';
  EXIT_RED = 1;
  EXIT_REFUSED = 2;
  EXIT_NO_MATCH = 5;
  EXIT_NOTHING = 77;
  GROWTH = 'TEMP GROWTH GUARD: FAIL';
  { runner, state, exit code, in the order of results.csv }
  ROWS: array[0..6] of string = ('tests/alpha/run_fail.ps1 FAIL 3', 'tests/alpha/run_pass.ps1 PASS 0', 'tests/beta/deep/run_slow.ps1 TIMEOUT ',
    'tests/beta/run_skip.ps1 SKIP 77', 'tests/gamma/run_needs_exe.ps1 PASS 0', 'tests/gamma/run_serial.ps1 PASS 0', 'tests/run_rootlevel.ps1 PASS 0');
  SUMMARY = '4 pass / 1 skip / 1 fail / 1 timeout out of 7 executed  (of 7 found)';
  INPUTS = 'prereq'#9'the tool'#9'-'#9'tool.exe'#9'make it'#9'-'#9'run_needs_exe'#13#10'input'#9'the data'#9'DL_DLBATTERY_NONE'#9'C:\no\such\data'#9'the owner'#9'-'#9'run_pass'#13#10;

procedure TDLTDlbatteryRunTest.SetupFixture;

  procedure Put(const pRel, pText: string);
  begin
    var F: string:= TPath.Combine(FTree, pRel);
    TDLTemp.EnsureDir(ExtractFileDir(F));
    TFile.WriteAllText(F, pText.Replace('|', #13#10) + #13#10, TEncoding.ASCII);
  end;

begin
  FTree:= TPath.Combine(TDLTemp.NewTestDir('Dlbattery', 'tree'), 'repo');
  Put('tests\alpha\run_pass.ps1', 'Write-Output ''all good''|exit 0');
  Put('tests\alpha\run_fail.ps1', 'Write-Output ''failing on purpose''|exit 3');
  Put('tests\beta\run_skip.ps1', 'Write-Output ''SKIP: no oracle here''|exit 77');
  Put('tests\beta\deep\run_slow.ps1', 'Start-Sleep -Seconds 300|exit 0');
  Put('tests\run_rootlevel.ps1', 'exit 0');
  Put('tests\gamma\run_needs_exe.ps1', 'param([Parameter(Mandatory)][string]$Exe)|if ($Exe -like ''*\src\cli\Win64\Debug\drag-lint.exe'') { exit 0 } else { exit 5 }');
  Put('tests\gamma\run_serial.ps1', '# dl:serial: shares a fixture sentinel|exit 0');
  Put('tests\gamma\helper.ps1', 'exit 9'); { not a runner: not called run_*.ps1 }
end;

function TDLTDlbatteryRunTest.Run(const pLogs: string; const pArgs: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['--repo', FTree, '--tier', 'all', '--skip-prepare', '--heartbeat-min', '0', '--timeout-sec', BUDGET_SEC,
    '--log-dir', TPath.Combine(ExtractFileDir(FTree), pLogs)];
  for var S: string in pArgs do A:= A + [S];
  Result:= RunDLBattery(A, FTree, LIMIT_MS);
end;

{ Runner, state and exit code of every row of results.csv. }
function CsvRows(const pFile: string): string;
begin
  var Lines: TArray<string>:= TFile.ReadAllLines(pFile);
  for var I: Integer:= 1 to High(Lines) do
  begin
    var C: TArray<string>:= Lines[I].Replace('"', '').Split([',']);
    Lines[I]:= string.Join(' ', Copy(C, 0, 3));
  end;
  Result:= string.Join(#10, Copy(Lines, 1, High(Lines))) + #10;
end;

function Expected: string;
begin
  Result:= string.Join(#10, ROWS) + #10;
end;

procedure TDLTDlbatteryRunTest.SerialRunRows;
begin
  var R: TDLProcResult:= Run('serial', []);
  Assert.AreEqual(Expected, CsvRows(TPath.Combine(ExtractFileDir(FTree), 'serial\results.csv')), R.Both);
  Assert.AreEqual(EXIT_RED, R.ExitCode, 'a failure and a timeout; ' + R.Both);
  Assert.Contains(R.StdOut, SUMMARY);
  Assert.Contains(R.StdOut, 'SKIP: no oracle here', 'the reason of the skip');
  Assert.Contains(R.StdOut, '(budget 30s)');
end;

procedure TDLTDlbatteryRunTest.ParallelRunRows;
begin
  var R: TDLProcResult:= Run('par', ['--jobs', '3']);
  Assert.AreEqual(Expected, CsvRows(TPath.Combine(ExtractFileDir(FTree), 'par\results.csv')), R.Both);
  Assert.AreEqual(EXIT_RED, R.ExitCode, R.Both);
  Assert.Contains(R.StdOut, SUMMARY);
  Assert.Contains(R.StdOut, '(budget 60s)', 'twice the budget when runners share the machine');
  Assert.IsMatch('serial: tests/gamma/run_serial\.ps1\s+shares a fixture sentinel', R.StdOut);
end;

procedure TDLTDlbatteryRunTest.SkippedRunIsNoPass;
begin
  var R: TDLProcResult:= Run('skip', ['--include', 'run_skip']);
  Assert.DoesNotContain(R.StdOut, 'ALL GREEN');
  if R.StdOut.Contains(GROWTH) then
    Assert.AreEqual(EXIT_RED, R.ExitCode, 'another program left a folder in TEMP meanwhile; ' + R.Both)
  else
  begin
    Assert.AreEqual(EXIT_NOTHING, R.ExitCode, R.Both);
    Assert.Contains(R.StdOut, 'NOTHING WAS CHECKED, 1 SKIPPED');
  end;
end;

procedure TDLTDlbatteryRunTest.MissingInputAndStrict;
begin
  var F: string:= TPath.Combine(FTree, 'tests\dltester\battery\battery-inputs.tsv');
  TDLTemp.EnsureDir(ExtractFileDir(F));
  TFile.WriteAllText(F, INPUTS, TEncoding.ASCII);
  var Lax, Strict: TDLProcResult;
  try
    Lax:= Run('lax', ['--include', 'run_pass']);
    Strict:= Run('strict', ['--include', 'run_pass', '--strict-inputs']);
  finally
    TFile.Delete(F);
  end;
  Assert.Contains(Strict.StdOut, 'input absent : the data');
  Assert.AreEqual(EXIT_RED, Strict.ExitCode, Strict.Both);
  Assert.Contains(Lax.StdOut, 'input absent : the data', 'control: it is reported without the switch too');
  if not Lax.StdOut.Contains(GROWTH) then
  begin
    Assert.AreEqual(0, Lax.ExitCode, 'control: not red for it; ' + Lax.Both);
    Assert.Contains(Lax.StdOut, 'GREEN BUT INCOMPLETE');
  end;
end;

procedure TDLTDlbatteryRunTest.MissingPrerequisiteRefuses;
begin
  var F: string:= TPath.Combine(FTree, 'tests\dltester\battery\battery-inputs.tsv');
  TDLTemp.EnsureDir(ExtractFileDir(F));
  TFile.WriteAllText(F, INPUTS, TEncoding.ASCII);
  var R: TDLProcResult;
  try
    R:= Run('prereq', ['--include', 'run_needs_exe']);
  finally
    TFile.Delete(F);
  end;
  Assert.AreEqual(EXIT_REFUSED, R.ExitCode, R.Both);
  Assert.Contains(R.StdOut, 'the tool');
  Assert.DoesNotContain(R.StdOut, 'BATTERY STARTED');
end;

procedure TDLTDlbatteryRunTest.RunnersHaveNoErrorBoxes;
const
  NO_BOXES = SEM_NOGPFAULTERRORBOX or SEM_NOOPENFILEERRORBOX; { pwsh sets SEM_FAILCRITICALERRORS itself, so that one proves nothing }
begin
  var F: string:= TPath.Combine(FTree, 'tests\gamma\run_errormode.ps1');
  TFile.WriteAllText(F, 'Add-Type -Namespace T -Name M -MemberDefinition ''[DllImport("kernel32.dll")] public static extern uint GetErrorMode();'''#13#10 +
    'exit ([T.M]::GetErrorMode() -band ' + NO_BOXES.ToString + ')'#13#10, TEncoding.ASCII);
  var Before: UINT:= SetErrorMode(0); { a child inherits the mode; this process has its own from the battery that started it }
  try
    Run('errormode', ['--include', 'run_errormode']);
  finally
    SetErrorMode(Before);
    TFile.Delete(F);
  end;
  Assert.AreEqual(Format('tests/gamma/run_errormode.ps1 FAIL %d'#10, [NO_BOXES]), CsvRows(TPath.Combine(ExtractFileDir(FTree), 'errormode\results.csv')), 'the runner exits with the two bits it has');
end;

procedure TDLTDlbatteryRunTest.NestedBatteryDoesNotPrepare;
const
  PREPARED = 'DRAGLINT_BATTERY_PREPARED';
begin
  var Before: string:= GetEnvironmentVariable(PREPARED);
  SetEnvironmentVariable(PREPARED, '1');
  try
    var R: TDLProcResult:= RunDLBattery(['--repo', FTree, '--tier', 'all', '--heartbeat-min', '0', '--log-dir', TPath.Combine(ExtractFileDir(FTree), 'nested'),
      '--include', 'run_rootlevel'], FTree, LIMIT_MS);
    Assert.Contains(R.StdOut, '1 pass / 0 skip', 'control: the runner ran');
    Assert.DoesNotContain(R.StdOut, '[prepare]');
  finally
    SetEnvironmentVariable(PREPARED, if Before = '' then nil else PChar(Before));
  end;
end;

procedure TDLTDlbatteryRunTest.EmptySelectionRefuses;
begin
  var R: TDLProcResult:= Run('none', ['--include', 'no_such_runner']);
  Assert.AreEqual(EXIT_NO_MATCH, R.ExitCode, R.Both);
  Assert.Contains(R.StdOut, 'no_such_runner');
end;

procedure TDLTDlbatteryRunTest.OneWrongNameRefuses(const pOption, pNames, pWrong: string);
begin
  var R: TDLProcResult:= Run('wrong', [pOption, pNames]);
  Assert.AreEqual(EXIT_NO_MATCH, R.ExitCode, R.Both);
  Assert.IsMatch(pOption + ' matches nothing: ' + pWrong + '\b', R.StdOut);
  Assert.IsFalse(TFile.Exists(TPath.Combine(ExtractFileDir(FTree), 'wrong\results.csv')), 'no runner starts; ' + R.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTDlbatteryRunTest);

end.
