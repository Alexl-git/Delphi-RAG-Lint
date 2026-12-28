unit DLT.T3s6.V152Budget;

/// <summary>Twin of run_v152_BUDGET.ps1 (1.52 D9): the per-rule runtime budget of the lint frame (B1 baseline, B2 overrunning rule skipped with ONE note and the other rule kept, B3 budget 0, B4 DRAGLINT_NO_BUDGET, B5 under budget, B6 the catalog row, B7 --no-budget, B8 lint-all summary line), the TScan fixture findings pinned from the pre-change engine (T1) and the near-parse-limit warning of the index walker (P1-P3).</summary>
/// <remarks>24 runner checks -> 24 tests, 1:1 (the runner prints the id of a check as free text with a count in it for B2 "exactly one note"; the twin keeps the id and puts the count in the failure detail). The test seam DRAGLINT_TEST_RULE_WORK_MS and DRAGLINT_NO_BUDGET are set in this process around ONE spawned engine call and cleared in a finally (an empty value is "unset", as the runner's $env: assignment). The 1900 / 1000 / 2100 KB units of P1-P3 are written into the scratch folder. Category t3s6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_BUDGET.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s6')]
  TDLT3s6V152BudgetTest = class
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
    procedure T1V152BudgetCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  INDEX_TIMEOUT_MS = 900000; // 15 min: the near/over-limit index run took 485 s in the runner under load

/// <summary>Spawns the engine with the budget seam set for that one call; returns the whole result.</summary>
function RunSeam(pFx: TC4Fx; const pArgs: array of string; const pSleep, pNoBudget: string): TDLProcResult;
begin
  if pSleep <> '' then
    SetEnvironmentVariable('DRAGLINT_TEST_RULE_WORK_MS', PChar(pSleep));
  if pNoBudget <> '' then
    SetEnvironmentVariable('DRAGLINT_NO_BUDGET', PChar(pNoBudget));
  try
    Result:= TT3.Go(pFx, pArgs);
  finally
    SetEnvironmentVariable('DRAGLINT_TEST_RULE_WORK_MS', nil);
    SetEnvironmentVariable('DRAGLINT_NO_BUDGET', nil);
  end;
end;

/// <summary>Writes the config text and lints the fixture with the seam set for that one call.</summary>
function LintSeam(pFx: TC4Fx; const pFixture, pCfg, pCfgJson, pSleep, pNoBudget: string): TArray<TTwinFind>;
begin
  TFile.WriteAllText(pCfg, pCfgJson, TEncoding.ASCII);
  Result:= TTwinKit.FindsOf(RunSeam(pFx, ['lint', pFixture, '--config', pCfg, '--json', '--notices-in-findings'], pSleep, pNoBudget).StdOut);
end;

/// <summary>The rule ids of findings.</summary>
function RulesOf(const pAll: TArray<TTwinFind>): TArray<string>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    Result:= Result + [F.Rule];
end;

/// <summary>The lines of a text.</summary>
function LinesOfText(const pText: string): TArray<string>;
begin
  Result:= pText.Replace(#13#10, #10).Split([#10]);
end;

/// <summary>Writes a unit of about pKB kilobytes: header, filler comment lines of 101 bytes, end.</summary>
procedure MakeUnit(const pDir, pName: string; pKB: Integer);
begin
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    Sb.Append('unit ' + pName + ';'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10);
    var Line: string:= '// ' + StringOfChar('x', 96) + #13#10;  // dl:ok large-magic-number@6ff7 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    while Sb.Length < pKB * 1024 do  // dl:ok magic-literal@3be1 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
      Sb.Append(Line);
    Sb.Append(#13#10'end.'#13#10);
    TFile.WriteAllText(TPath.Combine(pDir, pName + '.pas'), Sb.ToString, TEncoding.ASCII);
  finally
    Sb.Free;
  end;
end;

procedure TDLT3s6V152BudgetTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s6v152budget');
  try
    var Fixture: string:= TDLPaths.Repo('tests\autotest\fixtures\v152budget\BudgetFixture.pas');
    var Cfg: string:= Fx.P('cfg.json');
    var B1: TArray<string>:= RulesOf(LintSeam(Fx, Fixture, Cfg, '{}', '', ''));
    FRec.Add('B1 baseline has weak-cipher', TTwinKit.Has(B1, 'weak-cipher'), 'rules: ' + TTwinKit.Join(B1));
    FRec.Add('B1 baseline has writeln-in-gui-app', TTwinKit.Has(B1, 'writeln-in-gui-app'), 'rules: ' + TTwinKit.Join(B1));
    FRec.Add('B1 baseline has no rule-skipped-budget note', not TTwinKit.Has(B1, 'rule-skipped-budget'));

    // B2
    var B2: TArray<TTwinFind>:= LintSeam(Fx, Fixture, Cfg, '{ "rule_time_budget_ms": 300 }', 'writeln-in-gui-app=900', '');
    var Notes: TArray<TTwinFind>:= nil;
    for var F: TTwinFind in B2 do
      if F.Rule = 'rule-skipped-budget' then
        Notes:= Notes + [F];
    FRec.Add('B2 exactly one rule-skipped-budget note', Length(Notes) = 1, 'got ' + IntToStr(Length(Notes)));
    FRec.Add('B2 note names the rule and the budget', (Length(Notes) >= 1) and C4Rx(Notes[0].Msg, 'writeln-in-gui-app') and C4Rx(Notes[0].Msg, '300 ms'));
    FRec.Add('B2 note severity is info', (Length(Notes) >= 1) and (Notes[0].Severity = 'info'));
    FRec.Add('B2 overrunning rule is skipped for the file', not TTwinKit.Has(RulesOf(B2), 'writeln-in-gui-app'));
    FRec.Add('B2 positive control: the other rule of the same lane still reports', TTwinKit.Has(RulesOf(B2), 'weak-cipher'));

    // B3
    var B3: TArray<string>:= RulesOf(LintSeam(Fx, Fixture, Cfg, '{ "rule_time_budget_ms": 0 }', 'writeln-in-gui-app=900', ''));
    FRec.Add('B3 budget 0 = off: writeln-in-gui-app reported', TTwinKit.Has(B3, 'writeln-in-gui-app'));
    FRec.Add('B3 budget 0 = off: no note', not TTwinKit.Has(B3, 'rule-skipped-budget'));

    // B4
    var B4: TArray<string>:= RulesOf(LintSeam(Fx, Fixture, Cfg, '{ "rule_time_budget_ms": 300 }', 'writeln-in-gui-app=900', '1'));
    FRec.Add('B4 DRAGLINT_NO_BUDGET=1: writeln-in-gui-app reported', TTwinKit.Has(B4, 'writeln-in-gui-app'));
    FRec.Add('B4 DRAGLINT_NO_BUDGET=1: no note', not TTwinKit.Has(B4, 'rule-skipped-budget'));

    // B5
    var B5: TArray<string>:= RulesOf(LintSeam(Fx, Fixture, Cfg, '{}', 'writeln-in-gui-app=100', ''));
    FRec.Add('B5 under the default budget: writeln-in-gui-app reported', TTwinKit.Has(B5, 'writeln-in-gui-app'));
    FRec.Add('B5 under the default budget: no note', not TTwinKit.Has(B5, 'rule-skipped-budget'));

    // B7: the CLI switch --no-budget (same effect as DRAGLINT_NO_BUDGET)
    var Cfg7: string:= Fx.P('cfg7.json');
    TFile.WriteAllText(Cfg7, '{ "rule_time_budget_ms": 300 }', TEncoding.ASCII);
    var B7: TArray<string>:= RulesOf(TTwinKit.FindsOf(RunSeam(Fx, ['lint', Fixture, '--config', Cfg7, '--no-budget', '--json', '--notices-in-findings'], 'writeln-in-gui-app=900', '').StdOut));
    FRec.Add('B7 --no-budget: writeln-in-gui-app reported', TTwinKit.Has(B7, 'writeln-in-gui-app'));
    FRec.Add('B7 --no-budget: no note', not TTwinKit.Has(B7, 'rule-skipped-budget'));

    // B8: lint-all names the skipped rules once in its summary (stderr note line); 2.5 NONDET25: lint-all applies
    // only an EXPLICIT budget, so the config gives the old 2000 ms default
    var Fdir: string:= Fx.P('fx');
    TDirectory.CreateDirectory(Fdir);
    TFile.Copy(Fixture, TPath.Combine(Fdir, 'BudgetFixture.pas'), True);
    var Fdb: string:= Fx.P('fx.sqlite');
    TT3.Go(Fx, ['index', Fdir, '--db', Fdb]);
    var Cfg8: string:= Fx.P('cfg8.json');
    TFile.WriteAllText(Cfg8, '{ "rule_time_budget_ms": 2000 }', TEncoding.ASCII);
    var B8: TArray<string>:= LinesOfText(RunSeam(Fx, ['lint-all', '--db', Fdb, '--config', Cfg8, '--notices-in-findings'], 'writeln-in-gui-app=2600', '').Both);
    var Sum: TArray<string>:= nil;
    var PerFile: Integer:= 0;
    for var L: string in B8 do
    begin
      if C4Rx(L, 'rule budget:') then
        Sum:= Sum + [L];
      if C4Rx(L, 'rule-skipped-budget') and C4Rx(L, 'BudgetFixture') then
        Inc(PerFile);
    end;
    FRec.Add('B8 lint-all summary names the skipped rule once', (Length(Sum) = 1) and C4Rx(Sum[0], '1 skip\(s\) on 1 file\(s\): writeln-in-gui-app \(1 file: BudgetFixture\.pas\)'), 'summary: ' + TTwinKit.Join(Sum));
    FRec.Add('B8 lint-all also reports the per-file note', PerFile >= 1);

    // B6
    var Rules: TDLProcResult:= TT3.Go(Fx, ['rules', '--json']);
    var RowCount: Integer:= 0;
    var RowOk: Boolean:= False;
    var J: TJSONValue:= TJSONObject.ParseJSONValue(Rules.StdOut.Substring(System.Math.Max(0, Rules.StdOut.IndexOf('{'))));
    try
      var Arr: TJSONValue:= (if J = nil then nil else J.FindValue('rules'));
      if Arr is TJSONArray then
        for var V: TJSONValue in TJSONArray(Arr) do
          if C4Str(V, 'id') = 'rule-skipped-budget' then
          begin
            Inc(RowCount);
            RowOk:= (C4Str(V, 'default_severity') = 'info') and (C4Str(V, 'category') = 'other') and C4IsTrue(V, 'default_enabled');
          end;
    finally
      J.Free;
    end;
    FRec.Add('B6 rules --json lists rule-skipped-budget', RowCount = 1, 'rows ' + IntToStr(RowCount));
    FRec.Add('B6 rule-skipped-budget is info / other / on', (RowCount = 1) and RowOk);

    // T1: TScan runs its alias / creation / declaration patterns anchored on their literal; the findings were captured with the 1.52 INT engine before the change
    var Cfg0: string:= Fx.P('cfg0.json');
    TFile.WriteAllText(Cfg0, '{}', TEncoding.ASCII);
    var Tout: TArray<TTwinFind>:= TTwinKit.FindsOf(TT3.Go(Fx, ['lint', TDLPaths.Repo('tests\autotest\fixtures\v152budget\TScanFixture.pas'), '--config', Cfg0, '--json', '--notices-in-findings']).StdOut);
    var Got: string:= '';
    for var F: TTwinFind in Tout do
      if C4Rx(F.Rule, '^(stringlist-|dictionary-get)') then
        Got:= Got + (if Got = '' then '' else ',') + F.Rule + '@' + IntToStr(F.Line);
    FRec.Add('T1 TScan fixture findings unchanged (4, pinned from the pre-change engine)', Got = 'stringlist-objects-leak@40,stringlist-unsorted@41,stringlist-unsorted@53,stringlist-unsorted@54', 'got ' + Got);

    // P1-P3: near-parse-limit warning at index time (the engine needs 2-8 min for the three ~5 MB comment units under load; the default 3-min timeout cut the SKIP line off, so P3 saw 0)
    var Dir: string:= Fx.P('big');
    TDirectory.CreateDirectory(Dir);
    MakeUnit(Dir, 'NearLimit', 1900);  // dl:ok large-magic-number@e360 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    MakeUnit(Dir, 'FarBelow', 1000);
    MakeUnit(Dir, 'OverLimit', 2100);  // dl:ok large-magic-number@e2cc -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    var Log: TArray<string>:= LinesOfText(TT3.Go(Fx, ['index', Dir, '--db', Fx.P('idx.sqlite')], False, INDEX_TIMEOUT_MS).Both);
    var Near, Far, Skip: Integer;
    Near:= 0;
    Far:= 0;
    Skip:= 0;
    for var L: string in Log do
    begin
      if C4Rx(L, 'WARN') and C4Rx(L, 'parse limit') then
      begin
        if C4Rx(L, 'NearLimit\.pas') and C4Rx(L, '2048 KB') then
          Inc(Near);
        if C4Rx(L, 'FarBelow\.pas') then
          Inc(Far);
      end;
      if C4Rx(L, 'SKIP') and C4Rx(L, 'OverLimit\.pas') then
        Inc(Skip);
    end;
    FRec.Add('P1 1900 KB unit gets one near-limit WARN line', Near = 1, 'near ' + IntToStr(Near));
    FRec.Add('P2 1000 KB unit gets no WARN line', Far = 0, 'far ' + IntToStr(Far));
    FRec.Add('P3 positive control: 2100 KB unit gets the SKIP line', Skip = 1, 'skip ' + IntToStr(Skip));
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s6V152BudgetTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s6V152BudgetTest.T1V152BudgetCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// positive-control: rule-skipped-budget

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1V152BudgetCheck', [
    'B1 baseline has weak-cipher', 'B1 baseline has writeln-in-gui-app', 'B1 baseline has no rule-skipped-budget note',
    'B2 exactly one rule-skipped-budget note', 'B2 note names the rule and the budget', 'B2 note severity is info',
    'B2 overrunning rule is skipped for the file', 'B2 positive control: the other rule of the same lane still reports',
    'B3 budget 0 = off: writeln-in-gui-app reported', 'B3 budget 0 = off: no note', 'B4 DRAGLINT_NO_BUDGET=1: writeln-in-gui-app reported',
    'B4 DRAGLINT_NO_BUDGET=1: no note', 'B5 under the default budget: writeln-in-gui-app reported', 'B5 under the default budget: no note',
    'B7 --no-budget: writeln-in-gui-app reported', 'B7 --no-budget: no note', 'B8 lint-all summary names the skipped rule once',
    'B8 lint-all also reports the per-file note', 'B6 rules --json lists rule-skipped-budget', 'B6 rule-skipped-budget is info / other / on',
    'T1 TScan fixture findings unchanged (4, pinned from the pre-change engine)', 'P1 1900 KB unit gets one near-limit WARN line',
    'P2 1000 KB unit gets no WARN line', 'P3 positive control: 2100 KB unit gets the SKIP line']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT3s6V152BudgetTest);

end.
