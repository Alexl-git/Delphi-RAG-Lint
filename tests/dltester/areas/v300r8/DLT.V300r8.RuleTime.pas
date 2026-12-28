unit DLT.V300r8.RuleTime;

/// <summary>2.10 R8: the time budget of a rule counts processor time, so a busy machine gives the same findings as an idle one; a rule
/// that never comes back is ended, and the report names the rule and the file.</summary>
/// <remarks>DRAGLINT_TEST_RULE_SLEEP_MS makes a rule wait without processor time (the machine is busy with something else),
/// DRAGLINT_TEST_RULE_WORK_MS makes it work. Category v300r8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>Runs of one unit with a rule that waits, works or never ends.</summary>
  [TestFixture]
  [Category('v300r8')]
  TDLTV300r8RuleTimeTest = class
  strict private
    FFx: TC4Fx;
    function Run(const pSeam, pValue: string; const pArgs: TArray<string>): TDLProcResult;
    function Lint(const pSeam, pValue: string): TDLProcResult;
    function LintAll(const pSeam, pValue: string; const pMore: TArray<string>): TDLProcResult;
  public
    /// <summary>Two units, their index, and a config with a budget of 300 ms.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A rule that takes 900 ms of wall time and hardly any processor time gives its findings: lint and lint-all.</summary>
    [Test] procedure BusyMachine_SameFindings;
    /// <summary>CONTROL: 900 ms of processor time are over the budget; the rule and the file are named in text, --json and on stderr.</summary>
    [Test] procedure SlowRule_IsNamedWithItsFile;
    /// <summary>A rule that works for ever is ended; the other rules report.</summary>
    [Test] procedure RuleThatWorksForEver_IsEnded;
    /// <summary>A rule outside the budget frame that waits for ever is ended too.</summary>
    [Test] procedure RuleThatWaitsForEver_IsEnded;
    /// <summary>The same in a scan process of lint-all --jobs 2.</summary>
    [Test] procedure ScanProcess_RuleThatWaitsForEver_IsEnded;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T3s2.Common;

const
  WAITS      = 'DRAGLINT_TEST_RULE_SLEEP_MS';
  WORKS      = 'DRAGLINT_TEST_RULE_WORK_MS';
  STANDSTILL = 'DRAGLINT_TEST_RULE_STANDSTILL_MS';
  LIMIT_MS   = '15000'; { long enough for every rule that is not held up, on a full machine too }
  RULE       = 'writeln-in-gui-app'; { under the budget }
  GATE_RULE  = 'unused-local';       { outside the frame }
  OTHER_RULE = 'weak-cipher';
  SLOW       = '=900';               { three times the budget of the config }
  FOR_EVER   = '=1000000000';
  UNIT_NAME  = 'BudgetFixture.pas';
  BOTH_FILES = '2 files: ' + UNIT_NAME + ', uOther.pas'; { the rule is held up on every file }
  EXIT_FINDINGS = 1;

{ The document without the line breaks and blanks between its parts. }
function Tight(const pJson: string): string;
begin
  Result:= pJson.Replace(#13, '').Replace(#10, '').Replace(' ', '');
end;

procedure TDLTV300r8RuleTimeTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v300r8time');
  TDirectory.CreateDirectory(FFx.P('src'));
  TFile.Copy(TDLPaths.Repo('tests\autotest\fixtures\v152budget\' + UNIT_NAME), FFx.P('src\' + UNIT_NAME));
  FFx.Put('src\uOther.pas', 'unit uOther;'#10'interface'#10'implementation'#10'end.'#10);
  FFx.Put('cfg.json', '{ "rule_time_budget_ms": 300 }');
  Assert.AreEqual(0, Run('', '', ['index', FFx.P('src'), '--db', FFx.Db, '--library-db', 'none']).ExitCode, 'index');
end;

procedure TDLTV300r8RuleTimeTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLTV300r8RuleTimeTest.Run(const pSeam, pValue: string; const pArgs: TArray<string>): TDLProcResult;
begin
  if pSeam = '' then Exit(TT3s2.GoEnv(FFx, pArgs, []));
  Result:= TT3s2.GoEnv(FFx, pArgs, [pSeam, pValue, STANDSTILL, LIMIT_MS]);
end;

function TDLTV300r8RuleTimeTest.Lint(const pSeam, pValue: string): TDLProcResult;
begin
  Result:= Run(pSeam, pValue, ['lint', FFx.P('src\' + UNIT_NAME), '--config', FFx.P('cfg.json'), '--json']);
end;

function TDLTV300r8RuleTimeTest.LintAll(const pSeam, pValue: string; const pMore: TArray<string>): TDLProcResult;
begin
  Result:= Run(pSeam, pValue, TArray<string>.Create('lint-all', '--db', FFx.Db, '--library-db', 'none', '--config', FFx.P('cfg.json'), '--no-reindex') + pMore);
end;

procedure TDLTV300r8RuleTimeTest.BusyMachine_SameFindings;
begin
  var Idle: TDLProcResult:= Lint('', '');
  Assert.Contains(Idle.StdOut, '"' + RULE + '"');
  Assert.AreEqual(Idle.StdOut, Lint(WAITS, RULE + SLOW).StdOut, 'lint');
  Idle:= LintAll('', '', ['--json']);
  Assert.Contains(Idle.StdOut, '"' + RULE + '"');
  Assert.AreEqual(Idle.StdOut, LintAll(WAITS, RULE + SLOW, ['--json']).StdOut, 'lint-all');
end;

procedure TDLTV300r8RuleTimeTest.SlowRule_IsNamedWithItsFile;
begin
  var Json: TDLProcResult:= Lint(WORKS, RULE + SLOW);
  Assert.Contains(Tight(Json.StdOut), '"skipped_rules":["' + RULE + '"]');
  Assert.Contains(Json.StdErr, RULE + ' (1 file: ' + UNIT_NAME + ')');
  var Text: TDLProcResult:= LintAll(WORKS, RULE + SLOW, []);
  Assert.Contains(Text.StdOut, 'not finished in time on 2 file(s): ' + RULE + ' (' + UNIT_NAME + ', uOther.pas)');
  Assert.Contains(Text.StdErr, RULE + ' (' + BOTH_FILES + ')');
end;

{ The report of a run that ended a rule: complete but for this rule, which is named with its file. }
procedure CheckStopped(const pRun: TDLProcResult; const pRule: string; const pFiles: string = '1 file: ' + UNIT_NAME);
begin
  Assert.Contains(pRun.StdErr, 'rule ' + pRule + ' did not end on ', pRun.Both);
  Assert.Contains(pRun.StdOut, '"' + OTHER_RULE + '"', pRun.Both);
  Assert.DoesNotContain(Tight(pRun.StdOut), '"rule":"' + pRule + '"');
  Assert.Contains(Tight(pRun.StdOut), '"skipped_rules":["' + pRule + '"]', pRun.Both);
  Assert.Contains(pRun.StdOut, pRule + ' did not end on this file: ended after ', pRun.Both);
  Assert.Contains(pRun.StdErr, pRule + ' (' + pFiles + ')', pRun.Both);
  Assert.AreEqual(EXIT_FINDINGS, pRun.ExitCode, pRun.Both);
end;

procedure TDLTV300r8RuleTimeTest.RuleThatWorksForEver_IsEnded;
begin
  CheckStopped(Lint(WORKS, RULE + FOR_EVER), RULE);
end;

procedure TDLTV300r8RuleTimeTest.RuleThatWaitsForEver_IsEnded;
begin
  { the seam holds the rule up on every file, so one file only }
  CheckStopped(Lint(WAITS, GATE_RULE + FOR_EVER), GATE_RULE);
end;

procedure TDLTV300r8RuleTimeTest.ScanProcess_RuleThatWaitsForEver_IsEnded;
begin
  CheckStopped(LintAll(WAITS, RULE + FOR_EVER, ['--json', '--jobs', '2']), RULE, BOTH_FILES);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV300r8RuleTimeTest);

end.