unit DLT.T3s3.BudgetScale;

/// <summary>Twin of run_v164_budget_scale.ps1. v164 CLI-TAILS item 4: the per-rule time budget scales with the size of the linted file (RuleBudgetScaledMs), so a rule that overruns the flat budget on a SMALL file is no longer skipped on a LARGE one: S1 small file + seam 600 ms + budget 300 ms skips the rule (one note), S2 the same fixture padded to ~800 KB keeps the finding, S3 an overrun past the 8x ceiling (6000 ms) is skipped again.</summary>
/// <remarks>Same 4 checks as the runner (S0 padded size, S1, S2, S3 -> 4 tests). Fixture tests\autotest\fixtures\v152budget\BudgetFixture.pas is padded with 800 comment lines of 1000 characters in a scratch folder; every `lint <file> --config --json` is a SPAWNED engine with DRAGLINT_TEST_RULE_SLEEP_MS set for that one call (the runner's `$env:DRAGLINT_TEST_RULE_SLEEP_MS`). Category t3s3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v164_budget_scale.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s3')]
  TDLT3s3BudgetScaleTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1BudgetScaleCheck(const pId: string);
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

/// <summary>The runner's RunLint: `lint &lt;file&gt; --config cfg.json --json` with the rule-sleep seam set for this call; returns the rule ids of the findings.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pFile">The file to lint.</param>
/// <param name="pSleep">The seam value, "rule=ms".</param>
/// <returns>The rule ids in finding order.</returns>
function RunLint(pFx: TC4Fx; const pFile, pSleep: string): TArray<string>;
begin
  Result:= nil;
  var R: TDLProcResult:= TT3s2.GoEnv(pFx, ['lint', pFile, '--config', pFx.P('cfg.json'), '--json', '--notices-in-findings'], ['DRAGLINT_TEST_RULE_SLEEP_MS', pSleep]);
  for var F: TTwinFind in TTwinKit.FindsOf(R.StdOut) do
    Result:= Result + [F.Rule];
end;

/// <summary>How many times a rule id occurs.</summary>
function CountOf(const pRules: TArray<string>; const pRule: string): Integer;
begin
  Result:= 0;
  for var S: string in pRules do
    if SameText(S, pRule) then
      Inc(Result);
end;

procedure TDLT3s3BudgetScaleTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s3budgetscale');
  try
    Fx.Put('cfg.json', '{ "rule_time_budget_ms": 300 }');
    TFile.Copy(TDLPaths.Repo('tests\autotest\fixtures\v152budget\BudgetFixture.pas'), Fx.P('BudgetFixture.pas'));
    var Text: string:= TFile.ReadAllText(Fx.P('BudgetFixture.pas'));
    var Pad: string:= '{ ' + StringOfChar('x', 1000) + ' }'#13#10;
    var Cut: Integer:= Text.IndexOf(#13#10);
    Fx.Put('BigFixture.pas', Text.Substring(0, Cut + 2) + DupeString(Pad, 800) + Text.Substring(Cut + 2));  // dl:ok large-magic-number@316a, magic-literal@316a -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    var Size: Int64:= TFile.GetSize(Fx.P('BigFixture.pas'));
    FRec.Add('S0 control: the padded fixture is about 800 KB', Size > 700000, 'size=' + IntToStr(Size));  // dl:ok large-magic-number@4ec5, magic-literal@4ec5 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    var S1: TArray<string>:= RunLint(Fx, Fx.P('BudgetFixture.pas'), 'writeln-in-gui-app=600');
    FRec.Add('S1 small file: the overrunning rule is skipped (one note)', (CountOf(S1, 'rule-skipped-budget') = 1) and (CountOf(S1, 'writeln-in-gui-app') = 0), 'rules=' + string.Join(',', S1));
    var S2: TArray<string>:= RunLint(Fx, Fx.P('BigFixture.pas'), 'writeln-in-gui-app=600');
    FRec.Add('S2 large file: the same overrun is within the scaled budget', (CountOf(S2, 'rule-skipped-budget') = 0) and (CountOf(S2, 'writeln-in-gui-app') > 0), 'rules=' + string.Join(',', S2));
    var S3: TArray<string>:= RunLint(Fx, Fx.P('BigFixture.pas'), 'writeln-in-gui-app=6000');
    FRec.Add('S3 large file: an overrun past the 8x ceiling is still skipped', CountOf(S3, 'rule-skipped-budget') = 1, 'rules=' + string.Join(',', S3));
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s3BudgetScaleTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s3BudgetScaleTest.T1BudgetScaleCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1BudgetScaleCheck', ['S0 control: the padded fixture is about 800 KB', 'S1 small file: the overrunning rule is skipped (one note)',
    'S2 large file: the same overrun is within the scaled budget', 'S3 large file: an overrun past the 8x ceiling is still skipped']);
  TDUnitX.RegisterTestFixture(TDLT3s3BudgetScaleTest);

end.