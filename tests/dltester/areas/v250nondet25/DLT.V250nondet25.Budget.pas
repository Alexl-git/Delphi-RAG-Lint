unit DLT.V250nondet25.Budget;

/// <summary>2.5 NONDET25: lint-all output is a function of (engine, DB, sources, config) only -- never of how busy
/// the machine is. The same ORM3 SERVER DB gave 13513 and 13514 findings on one engine: the per-rule wall-clock
/// budget (default 2000 ms per rule per file) skipped a rule on a loaded box and swapped its findings for a
/// rule-skipped-budget note. lint-all now applies only a budget the lint config gives explicitly
/// ("rule_time_budget_ms"); `lint` (the IDE's per-file path) keeps the default.</summary>
/// <remarks>Load is simulated with the rule-sleep seam DRAGLINT_TEST_RULE_SLEEP_MS (deterministic). N1 and N2 are
/// RED on the 1b1b81e96 engine; C1 (explicit budget still skips in lint-all) and C2 (lint keeps the default budget)
/// are the positive controls. Every engine call is a spawned process (GoEnv). Category v250nondet25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>lint-all is independent of rule run time unless a budget is configured.</summary>
  [TestFixture]
  [Category('v250nondet25')]
  TDLV250Nondet25BudgetTest = class
  strict private
    FFx: TC4Fx;
    procedure IndexForm;
    function LintAll(const pExtra: array of string; const pSleep: string; out pStdErr: string): TArray<string>;
  public
    /// <summary>Makes the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>N1: lint-all with no config and the rule slowed to 2600 ms (past the old 2000 ms default) still
    /// reports its 3 findings, no rule-skipped-budget note and no "rule budget:" stderr line
    /// (1b1b81e96: 0 findings, the rule skipped).</summary>
    [Test] procedure N1_SlowRuleKeepsFindings;
    /// <summary>N2: the same lint-all, once fast and once with the rule slowed, gives byte-identical JSON
    /// (1b1b81e96: the slow run drops the findings).</summary>
    [Test] procedure N2_FastAndSlowRunIdentical;
    /// <summary>C1 (control): with "rule_time_budget_ms": 300 given in the config, lint-all still skips the rule
    /// slowed to 600 ms -- no finding, the stderr "rule budget: 1 skip(s)" line.</summary>
    [Test] procedure C1_ExplicitBudgetStillSkips;
    /// <summary>C2 (control): `lint` on the unit with no config still applies the default budget -- the rule slowed
    /// to 2600 ms is skipped with one rule-skipped-budget note.</summary>
    [Test] procedure C2_LintKeepsDefaultBudget;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s2.Common;

const
  RULE_NAME = 'dfm-default-component-name';
  RULE_NOTE = 'rule-skipped-budget';
  SEAM_VAR = 'DRAGLINT_TEST_RULE_SLEEP_MS';
  NAME_FORM = 'NameForm';
  NAME_FIXTURE = 'tests\fixtures\v154\DFM\';
  NAME_FINDINGS = 3;           // NameForm.dfm:3, :12, :18
  SLOW_PAST_DEFAULT = '=2600'; // past the 2000 ms default budget of a small unit
  SKIP_LINE = 'rule budget:';

function Count(const pRules: TArray<string>; const pRule: string): Integer;
begin
  Result:= 0;
  for var S: string in pRules do
  begin
    if SameText(S, pRule) then
    begin
      Inc(Result);
    end;
  end;
end;

function RulesOf(const pJson: string): TArray<string>;
begin
  Result:= nil;
  for var F: TTwinFind in TTwinKit.FindsOf(pJson) do
  begin
    Result:= Result + [F.Rule];
  end;
end;

{ TDLV250Nondet25BudgetTest }

procedure TDLV250Nondet25BudgetTest.Setup;
begin
  FFx:= TC4Fx.Create('v250nondet25');
end;

procedure TDLV250Nondet25BudgetTest.TearDown;
begin
  FreeAndNil(FFx);
end;

/// Copies the NameForm pair into src\ and indexes it into the scratch DB (no library).
procedure TDLV250Nondet25BudgetTest.IndexForm;
begin
  TDirectory.CreateDirectory(FFx.P('src'));
  for var Ext: string in ['.pas', '.dfm'] do
  begin
    TFile.Copy(TDLPaths.Repo(NAME_FIXTURE + NAME_FORM + Ext), FFx.P('src\' + NAME_FORM + Ext));
  end;
  var Ix: TDLProcResult:= TT3s2.GoEnv(FFx, ['index', FFx.P('src'), '--db', FFx.Db, '--library-db', 'none'], []);
  Assert.AreEqual(0, Ix.ExitCode, 'index: ' + Ix.StdErr);
end;

/// `lint-all --db <db> --library-db none <pExtra> --rule dfm-default-component-name --json` with the seam (pSleep
/// '' = off); the raw JSON in Result[0], stderr in pStdErr.
function TDLV250Nondet25BudgetTest.LintAll(const pExtra: array of string; const pSleep: string;
  out pStdErr: string): TArray<string>;
begin
  var Args: TArray<string>:= ['lint-all', '--db', FFx.Db, '--library-db', 'none'];
  for var A: string in pExtra do
  begin
    Args:= Args + [A];
  end;
  Args:= Args + ['--rule', RULE_NAME, '--json'];
  var R: TDLProcResult:= TT3s2.GoEnv(FFx, Args, [SEAM_VAR, pSleep]);
  pStdErr:= R.StdErr;
  Result:= [R.StdOut];
end;

procedure TDLV250Nondet25BudgetTest.N1_SlowRuleKeepsFindings;
begin
  IndexForm;
  var Err: string;
  var Got: TArray<string>:= RulesOf(LintAll([], RULE_NAME + SLOW_PAST_DEFAULT, Err)[0]);
  Assert.AreEqual(NAME_FINDINGS, Count(Got, RULE_NAME), 'findings: ' + string.Join(',', Got));
  Assert.AreEqual(0, Count(Got, RULE_NOTE), 'notes: ' + string.Join(',', Got));
  Assert.IsFalse(ContainsText(Err, SKIP_LINE), 'no skip line: ' + Err);
end;

procedure TDLV250Nondet25BudgetTest.N2_FastAndSlowRunIdentical;
begin
  IndexForm;
  var Err: string;
  var Fast: string:= LintAll([], '', Err)[0];
  var Slow: string:= LintAll([], RULE_NAME + SLOW_PAST_DEFAULT, Err)[0];
  Assert.AreEqual(NAME_FINDINGS, Count(RulesOf(Fast), RULE_NAME), 'fast run findings: ' + Fast);
  Assert.AreEqual(Fast, Slow, 'fast and slow lint-all differ');
end;

procedure TDLV250Nondet25BudgetTest.C1_ExplicitBudgetStillSkips;
begin
  IndexForm;
  FFx.Put('cfg.json', '{ "rule_time_budget_ms": 300 }');
  var Err: string;
  var Got: TArray<string>:= RulesOf(LintAll(['--config', FFx.P('cfg.json')], RULE_NAME + '=600', Err)[0]);
  Assert.AreEqual(0, Count(Got, RULE_NAME), 'findings: ' + string.Join(',', Got));
  Assert.IsTrue(ContainsText(Err, SKIP_LINE + ' 1 skip(s)'), 'stderr names the skip: ' + Err);
end;

procedure TDLV250Nondet25BudgetTest.C2_LintKeepsDefaultBudget;
begin
  for var Ext: string in ['.pas', '.dfm'] do
  begin
    TFile.Copy(TDLPaths.Repo(NAME_FIXTURE + NAME_FORM + Ext), FFx.P(NAME_FORM + Ext));
  end;
  var R: TDLProcResult:= TT3s2.GoEnv(FFx, ['lint', FFx.P(NAME_FORM + '.pas'), '--enable', RULE_NAME, '--json'],
    [SEAM_VAR, RULE_NAME + SLOW_PAST_DEFAULT]);
  var Got: TArray<string>:= RulesOf(R.StdOut);
  Assert.AreEqual(0, Count(Got, RULE_NAME), 'findings: ' + string.Join(',', Got));
  Assert.AreEqual(1, Count(Got, RULE_NOTE), 'notes: ' + string.Join(',', Got));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250Nondet25BudgetTest);

end.
