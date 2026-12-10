unit DLT.T4fs19.V1511ScmRules;

/// <summary>Twin of run_v1511_SCM_rules.ps1 (guard for the v1511 lane SCM rule fixes, 1.51.1-alpha): B13 division-by-zero-literal (no div/mod 0 = dcc E2098; float message), Y1/R6 large-magic-number (case labels, enum ordinals, dispid), R3 inherited-bare (Destroy / Assign / AssignTo, then/else fallback). The runner reuses tests\lint\run_lint_tests.ps1 with a filter per fixture; the (+)/(-) expectations are the .expected files next to the fixtures.</summary>
/// <remarks>Twin of run_v1511_SCM_rules.ps1, check for check, natively: the wrapped run_lint_tests.ps1 is ported (not spawned) as it runs for each of the seven fixtures division-by-zero-literal, large-magic-number-v1511, large-magic-number-v1511b, inherited-bare-v1511, inherited_bare, large-magic-number-v151, large-magic-number-exempt: the repo rules\*.scm / *.json are staged in a scratch folder, `lint &lt;fixture&gt; [--config &lt;fixture&gt;.config.json] --rules-dir &lt;stage&gt; --json` is SPAWNED on the private engine, and the .expected directives (`rule line` must fire, `!rule` / `!rule line` must not, `none` = no finding at all) are checked. Per fixture two checks: the PASS line and the "lint-tests: 1 pass / 0 fail / 1 total" summary (printed 7 times by the runner, once per filter). Then the float message check and ALL PASS (no failure anywhere). Category T4fs19.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_SCM_rules.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs19')]
  TDLT4fs19V1511ScmRulesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per printed label of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S19ScmRulesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  Filters: array[0..6] of string = ('division-by-zero-literal', 'large-magic-number-v1511', 'large-magic-number-v1511b', 'inherited-bare-v1511', 'inherited_bare',
    'large-magic-number-v151', 'large-magic-number-exempt');
  SummaryLabel = 'lint-tests: 1 pass / 0 fail / 1 total';

type
  /// <summary>The outcome of run_lint_tests.ps1 for one filter.</summary>
  TFilterRun = record
    /// <summary>Fixtures that ran (those with an .expected sibling).</summary>
    Total: Integer;
    /// <summary>Fixtures without a problem.</summary>
    Pass: Integer;
  end;

/// <summary>The "rule:line" pairs of the findings.</summary>
function Pairs(const pFinds: TArray<TTwinFind>): TList<string>;
begin
  Result:= TList<string>.Create;
  for var F: TTwinFind in pFinds do
    Result.Add(F.Rule + ':' + IntToStr(F.Line));
end;

/// <summary>Whether a finding of a rule exists.</summary>
function HasRule(const pFinds: TArray<TTwinFind>; const pRule: string): Boolean;
begin
  Result:= False;
  for var F: TTwinFind in pFinds do
    if F.Rule = pRule then
      Exit(True);
end;

/// <summary>Whether the .expected directives of one fixture hold (run_lint_tests.ps1's per-fixture problem list is empty).</summary>
function ExpectedHolds(const pExpected: string; const pFinds: TArray<TTwinFind>): Boolean;
begin
  Result:= True;
  var Actual: TList<string>:= Pairs(pFinds);
  try
    for var Raw: string in TFile.ReadAllLines(pExpected) do
    begin
      var T: string:= Raw.Trim;
      if (T = '') or T.StartsWith('#') then
        Continue;
      if T = 'none' then
      begin
        if Length(pFinds) > 0 then
          Result:= False;
      end
      else if T.StartsWith('!') then
      begin
        var Parts: TArray<string>:= T.Substring(1).Trim.Split([' ', #9], TStringSplitOptions.ExcludeEmpty);
        if (Length(Parts) >= 2) and Actual.Contains(Parts[0] + ':' + Parts[1]) then
          Result:= False
        else if (Length(Parts) < 2) and HasRule(pFinds, T.Substring(1).Trim) then
          Result:= False;
      end
      else
      begin
        var Parts: TArray<string>:= T.Split([' ', #9], TStringSplitOptions.ExcludeEmpty);
        if (Length(Parts) < 2) or not Actual.Contains(Parts[0] + ':' + Parts[1]) then
          Result:= False;
      end;
    end;
  finally
    Actual.Free;
  end;
end;

/// <summary>run_lint_tests.ps1 -Filter pFilter (the filters are literal names: BaseName -like).</summary>
function RunFilter(pFx: TC4Fx; const pFilter, pStage: string): TFilterRun;
begin
  Result.Total:= 0;
  Result.Pass:= 0;
  var Dir: string:= TDLPaths.Repo('tests\lint');
  var Files: TArray<string>:= TDirectory.GetFiles(Dir, '*.pas') + TDirectory.GetFiles(Dir, '*.dfm');
  for var F: string in Files do
  begin
    if not SameText(TPath.GetFileNameWithoutExtension(F), pFilter) then
      Continue;
    var Exp: string:= F + '.expected';
    if not TFile.Exists(Exp) then
      Exp:= TPath.ChangeExtension(F, '.expected');
    if not TFile.Exists(Exp) then
      Continue;
    var Cfg: string:= TPath.ChangeExtension(F, '.config.json');
    var Finds: TArray<TTwinFind>:= (if TFile.Exists(Cfg) then TT3.Finds(pFx, ['lint', F, '--config', Cfg, '--rules-dir', pStage])
      else TT3.Finds(pFx, ['lint', F, '--rules-dir', pStage]));
    Inc(Result.Total);
    if ExpectedHolds(Exp, Finds) then
      Inc(Result.Pass);
  end;
end;

procedure TDLT4fs19V1511ScmRulesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs19scmrules');
  try
    var Stage: string:= Fx.P('stage\rules');
    TDirectory.CreateDirectory(Stage);
    var RulesSrc: string:= TDLPaths.Repo('rules');
    for var F: string in TDirectory.GetFiles(RulesSrc, '*.scm') + TDirectory.GetFiles(RulesSrc, '*.json') do
      TFile.Copy(F, Stage + '\' + ExtractFileName(F), True);
    var Fails: Integer:= 0;
    for var Name: string in Filters do
    begin
      var Run: TFilterRun:= RunFilter(Fx, Name, Stage);
      FRec.Add('PASS  ' + Name + '.pas', (Run.Total = 1) and (Run.Pass = 1), 'fixtures run ' + IntToStr(Run.Total) + ', passed ' + IntToStr(Run.Pass));
      FRec.Add(SummaryLabel + ' [' + Name + ']', (Run.Total = 1) and (Run.Pass = 1), 'fixtures run ' + IntToStr(Run.Total) + ', passed ' + IntToStr(Run.Pass));
      if Run.Total - Run.Pass > 0 then
        Inc(Fails);
    end;
    // division-by-zero-literal message must not claim an integer div/mod is covered.
    var Msg: string:= '';
    var Finds: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', TDLPaths.Repo('tests\lint\division-by-zero-literal.pas'), '--rule', 'division-by-zero-literal']);
    if Length(Finds) > 0 then
      Msg:= Finds[0].Msg;
    FRec.Add('PASS  message names the float / division form', Msg.ToLower.Contains('float'), 'message: ' + Msg);
    if not Msg.ToLower.Contains('float') then
      Inc(Fails);
    FRec.Add('ALL PASS', Fails = 0, 'FAILED: ' + IntToStr(Fails));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs19V1511ScmRulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs19V1511ScmRulesTest.T1S19ScmRulesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  var Ids: TArray<string>:= nil;
  for var Name: string in Filters do
    Ids:= Ids + ['PASS  ' + Name + '.pas', SummaryLabel + ' [' + Name + ']'];
  Ids:= Ids + ['PASS  message names the float / division form', 'ALL PASS'];
  TC4Registry.Add('T1S19ScmRulesCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4fs19V1511ScmRulesTest);

end.
