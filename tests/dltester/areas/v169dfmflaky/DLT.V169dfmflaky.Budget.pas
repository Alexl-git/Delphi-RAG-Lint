unit DLT.V169dfmflaky.Budget;

/// <summary>1.69 DFMFLAKY: dfm-default-component-name gives ONE count on one index. On M2022 it gave 568 or 756 on
/// the same DB (the 188 findings of VARINSP.dfm came and went): the rule re-read the whole 914 KB unit for every
/// default-named component (~8 s) and the per-rule time budget (2000 ms, scaled by the UNIT size only: 8000 ms) cut it
/// on the slower runs, silently -- `--rule ... --json` hid both the per-file note and the run summary.</summary>
/// <remarks>Three fixes, one test each, every test RED on the 1.68.3 engine:
/// B1 the budget is scaled by the unit PLUS its form file (forced with the rule-sleep seam, so deterministic);
/// B2 the rule reads the unit once (TCodeUseIndex): 1000 default-named components over a 10000-line unit stay far
/// inside a 1000 ms budget (the old cost is ~10x that); S1 a machine-readable lint-all names a budget skip on stderr.
/// C0 is the positive control of the seam. Every engine call is a spawned process (GoEnv). Category v169dfmflaky.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Budget scaling, rule cost and skip visibility of dfm-default-component-name.</summary>
  [TestFixture]
  [Category('v169dfmflaky')]
  TDLV169DfmFlakyBudgetTest = class
  strict private
    FFx: TC4Fx;
    function LintRules(const pFile, pCfg, pSleep: string): TArray<string>;
  public
    /// <summary>Makes the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>C0 (positive control): on the small NameForm pair a 600 ms seam overruns a 300 ms budget -- the rule
    /// is skipped (no finding, one rule-skipped-budget note).</summary>
    [Test] procedure C0_SeamSkipsOnSmallForm;
    /// <summary>B1: the same unit beside a form file padded past 512 KB gets a 900 ms budget -- the 600 ms overrun is
    /// inside it and the 3 findings stay (1.68.3: budget from the 683-byte unit alone, rule skipped).</summary>
    [Test] procedure B1_FormSizeScalesBudget;
    /// <summary>B2: 1000 default-named components, each used once in a 10000-line unit, under a 1000 ms budget and no
    /// seam: all 1000 found, no skip note (1.68.3: ~10 s of per-name re-reads, rule skipped).</summary>
    [Test] procedure B2_ManyNamesInsideBudget;
    /// <summary>S1: lint-all --rule dfm-default-component-name --json, with the rule forced past the default budget,
    /// prints the run's "rule budget: 1 skip(s)" line on stderr (1.68.3: nothing anywhere) and the skip row in the document (2.8).</summary>
    [Test] procedure S1_JsonRunNamesSkipOnStderr;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.Classes,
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
  NAME_FINDINGS = 3;        // NameForm.dfm:3, :12, :18 (tests\dltester\areas\t2i1\DLT.T2i1.Dfm.pas)
  PAD_OBJECTS = 18000;      // ~30 bytes each: the form file passes 512 KB -> 3x the base budget
  PAD_MIN_BYTES = 524288;
  GEN_NAMES = 1000;
  GEN_FILLER = 8000;
  CRLF = #13#10;

function Count(const pRules: TArray<string>; const pRule: string): Integer;
begin
  Result:= 0;
  for var S: string in pRules do
    if SameText(S, pRule) then Inc(Result);
end;

{ TDLV169DfmFlakyBudgetTest }

procedure TDLV169DfmFlakyBudgetTest.Setup;
begin
  FFx:= TC4Fx.Create('v169dfmflaky');
end;

procedure TDLV169DfmFlakyBudgetTest.TearDown;
begin
  FreeAndNil(FFx);
end;

/// `lint <file> --config <cfg> --enable dfm-default-component-name --json` with the seam set (pSleep '' = off); the rule
/// ids found, a rule-skipped-budget note only when it names dfm-default-component-name (on the padded form
/// onchange-assigns-own-control overruns too, ~2 s, and is not this test's subject).
function TDLV169DfmFlakyBudgetTest.LintRules(const pFile, pCfg, pSleep: string): TArray<string>;
begin
  Result:= nil;
  var R: TDLProcResult:= TT3s2.GoEnv(FFx, ['lint', pFile, '--config', pCfg, '--enable', RULE_NAME, '--json', '--notices-in-findings'], [SEAM_VAR, pSleep]);
  for var F: TTwinFind in TTwinKit.FindsOf(R.StdOut) do
    if not SameText(F.Rule, RULE_NOTE) or ContainsText(F.Msg, RULE_NAME + ' (') then  // a note about another rule is not this test's
      Result:= Result + [F.Rule];
end;

procedure TDLV169DfmFlakyBudgetTest.C0_SeamSkipsOnSmallForm;
begin
  for var Ext: string in ['.pas', '.dfm'] do
    TFile.Copy(TDLPaths.Repo(NAME_FIXTURE + NAME_FORM + Ext), FFx.P(NAME_FORM + Ext));
  FFx.Put('cfg.json', '{ "rule_time_budget_ms": 300 }');
  var Got: TArray<string>:= LintRules(FFx.P(NAME_FORM + '.pas'), FFx.P('cfg.json'), RULE_NAME + '=600');
  Assert.AreEqual(0, Count(Got, RULE_NAME), 'findings: ' + string.Join(',', Got));
  Assert.AreEqual(1, Count(Got, RULE_NOTE), 'notes: ' + string.Join(',', Got));
end;

procedure TDLV169DfmFlakyBudgetTest.B1_FormSizeScalesBudget;
begin
  TFile.Copy(TDLPaths.Repo(NAME_FIXTURE + NAME_FORM + '.pas'), FFx.P(NAME_FORM + '.pas'));
  var Form: string:= TFile.ReadAllText(TDLPaths.Repo(NAME_FIXTURE + NAME_FORM + '.dfm'));
  var Cut: Integer:= Form.TrimRight.LastIndexOf(CRLF + 'end');  // the root's own end: padding goes before it, lines 3/12/18 stay
  var Pad: TStringBuilder:= TStringBuilder.Create;
  try
    for var I: Integer:= 1 to PAD_OBJECTS do
      Pad.Append('  object Pad' + IntToStr(I) + ': TShape' + CRLF + '  end' + CRLF);
    FFx.Put(NAME_FORM + '.dfm', Form.Substring(0, Cut + 2) + Pad.ToString + Form.Substring(Cut + 2));
  finally
    Pad.Free;
  end;
  Assert.IsTrue(TFile.GetSize(FFx.P(NAME_FORM + '.dfm')) > PAD_MIN_BYTES, 'padded form size');
  FFx.Put('cfg.json', '{ "rule_time_budget_ms": 300 }');
  var Got: TArray<string>:= LintRules(FFx.P(NAME_FORM + '.pas'), FFx.P('cfg.json'), RULE_NAME + '=600');
  Assert.AreEqual(NAME_FINDINGS, Count(Got, RULE_NAME), 'findings: ' + string.Join(',', Got));
  Assert.AreEqual(0, Count(Got, RULE_NOTE), 'notes: ' + string.Join(',', Got));
end;

procedure TDLV169DfmFlakyBudgetTest.B2_ManyNamesInsideBudget;
begin
  var Src: TStringBuilder:= TStringBuilder.Create;
  var Dfm: TStringBuilder:= TStringBuilder.Create;
  try
    Src.Append('unit GenForm;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'uses Vcl.Forms, Vcl.ExtCtrls;' + CRLF + CRLF +
      'type' + CRLF + '  TGenForm = class(TForm)' + CRLF);
    Dfm.Append('object GenForm: TGenForm' + CRLF);
    for var I: Integer:= 1 to GEN_NAMES do
    begin
      Src.Append('    Panel' + IntToStr(I) + ': TPanel;' + CRLF);
      Dfm.Append('  object Panel' + IntToStr(I) + ': TPanel' + CRLF + '  end' + CRLF);
    end;
    Dfm.Append('end' + CRLF);
    Src.Append('    procedure Go;' + CRLF + '  end;' + CRLF + CRLF + 'implementation' + CRLF + CRLF + '{$R *.dfm}' + CRLF + CRLF +
      'procedure TGenForm.Go;' + CRLF + 'var' + CRLF + '  X: Integer;' + CRLF + 'begin' + CRLF + '  X:= 0;' + CRLF);
    for var I: Integer:= 1 to GEN_NAMES do
      Src.Append('  Panel' + IntToStr(I) + '.Tag:= X;' + CRLF);
    for var I: Integer:= 1 to GEN_FILLER do
      Src.Append('  X:= X + 1;' + CRLF);
    Src.Append('end;' + CRLF + CRLF + 'end.' + CRLF);
    FFx.Put('GenForm.pas', Src.ToString);
    FFx.Put('GenForm.dfm', Dfm.ToString);
  finally
    Dfm.Free;
    Src.Free;
  end;
  FFx.Put('cfg.json', '{ "rule_time_budget_ms": 1000 }');
  var Got: TArray<string>:= LintRules(FFx.P('GenForm.pas'), FFx.P('cfg.json'), '');
  Assert.AreEqual(0, Count(Got, RULE_NOTE), 'skip notes');
  Assert.AreEqual(GEN_NAMES, Count(Got, RULE_NAME), 'findings');
end;

procedure TDLV169DfmFlakyBudgetTest.S1_JsonRunNamesSkipOnStderr;
begin
  TDirectory.CreateDirectory(FFx.P('src'));
  for var Ext: string in ['.pas', '.dfm'] do
    TFile.Copy(TDLPaths.Repo(NAME_FIXTURE + NAME_FORM + Ext), FFx.P('src\' + NAME_FORM + Ext));
  var Ix: TDLProcResult:= TT3s2.GoEnv(FFx, ['index', FFx.P('src'), '--db', FFx.Db, '--library-db', 'none'], []);
  Assert.AreEqual(0, Ix.ExitCode, 'index: ' + Ix.StdErr);
  FFx.Put('cfg.json', '{ "rule_time_budget_ms": 2000 }');  // 2.5 NONDET25: lint-all applies only an explicit budget
  var R: TDLProcResult:= TT3s2.GoEnv(FFx, ['lint-all', '--db', FFx.Db, '--library-db', 'none', '--config', FFx.P('cfg.json'),
    '--rule', RULE_NAME, '--json', '--notices-in-findings'], [SEAM_VAR, RULE_NAME + '=2600']);  // past the 2000 ms budget of a small unit
  var Rules: TArray<string>:= nil;
  for var F: TTwinFind in TTwinKit.FindsOf(R.StdOut) do Rules:= Rules + [F.Rule];
  Assert.AreEqual(0, Count(Rules, RULE_NAME), 'the skipped rule reports nothing: ' + R.StdOut);
  Assert.AreEqual(1, Count(Rules, RULE_NOTE), '2.8: the document names the skip, also with --rule: ' + R.StdOut);
  Assert.IsTrue(ContainsText(R.StdErr, 'rule budget: 1 skip(s)'), 'stderr names the skip: ' + R.StdErr);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169DfmFlakyBudgetTest);

end.
