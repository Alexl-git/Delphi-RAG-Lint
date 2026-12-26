unit DLT.Lint.StyleDefaults25;

/// <summary>STYLEDEFAULTS25 (2.5, owner ruling 2026-12-23): property-accessor-name and method-could-be-static ship
/// default OFF (opt-in; a house profile or --enable turns them on).</summary>
/// <remarks>Black-box: `rules --json` reports default_enabled=false and a default_reason that names the release (since 2.5) for both, the
/// catalogue and BUILTIN_RULES_OFF_BY_DEFAULT agree, a plain `lint` with an empty config is silent, and `--rule` /
/// a config "enabled" entry fires on the same fixture (positive control). Control: boolean-flag-parameter is
/// unchanged by this lane. Category lint.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The 2.5 style-rule defaults (STYLEDEFAULTS25).</summary>
  [TestFixture]
  [Category('lint')]
  TDLLintStyleDefaults25Test = class
  strict private
    FWork: string;
  public
    /// <summary>A fresh scratch folder per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>`rules --json` reports default_enabled=false and a STYLEDEFAULTS25 reason for both rules.</summary>
    [Test] procedure RulesJsonReportsOff;
    /// <summary>The catalogue and the run's off-by-default list agree for both rules.</summary>
    [Test] procedure CatalogueAndRunListAgree;
    /// <summary>Plain lint (empty config) is silent for both rules; --rule fires on the same fixture (control).</summary>
    [Test] procedure PlainLintSilentRuleFlagFires;
    /// <summary>A config "enabled" entry (the house-profile route) fires both rules as before.</summary>
    [Test] procedure ConfigEnableFires;
    /// <summary>Control: boolean-flag-parameter is not touched by this change (no STYLEDEFAULTS25 reason).</summary>
    [Test] procedure UnchangedControl;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  DRagLint.Lint.RuleCatalog,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

const
  STYLE_RULES: TArray<string> = ['property-accessor-name', 'method-could-be-static'];
  REASON_TAG = 'since 2.5';
  LINT_DIR   = 'tests\lint\';

/// <summary>Line numbers of ARule findings in one `lint` run of AUnit with config ACfg plus AExtra args.</summary>
function FiredLines(const AUnit, ACfg, ARule: string; const AExtra: TArray<string>): string;
var
  Args: TArray<string>;
begin
  Result:= '';
  Args:= ['lint', AUnit, '--config', ACfg, '--json'] + AExtra;
  for var F: TDLFinding in TDLJson.Findings(TDLEngine.Run(Args, ExtractFilePath(AUnit)).StdOut).Items do
    if SameText(F.Rule, ARule) then Result:= Result + IfThen(Result <> '', ',') + IntToStr(F.StartLine);
end;

/// <summary>The catalogue row of AId; fails the test when the id is not catalogued.</summary>
function RowOf(const AId: string): TRuleInfo;
begin
  Result:= Default(TRuleInfo);
  for var R: TRuleInfo in TRuleCatalog.BuildCatalog(TDLPaths.Repo('rules'), '', False) do
    if SameText(R.Id, AId) then Exit(R);
  Assert.Fail('rule not catalogued: ' + AId);
end;

procedure TDLLintStyleDefaults25Test.Setup;
begin
  FWork:= TDLWorkDir.New('styledef25');
end;

procedure TDLLintStyleDefaults25Test.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLLintStyleDefaults25Test.RulesJsonReportsOff;
begin
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(TDLEngine.Run(['rules', '--json'], FWork).StdOut);
  try
    var Rules: TJSONArray:= TJSONObject(Root).GetValue('rules') as TJSONArray;
    for var Id: string in STYLE_RULES do
    begin
      var Found: TJSONObject:= nil;
      for var V: TJSONValue in Rules do
        if SameText(TJSONObject(V).GetValue<string>('id'), Id) then Found:= TJSONObject(V);
      Assert.IsNotNull(Found, 'rules --json lists ' + Id);
      Assert.IsFalse(Found.GetValue<Boolean>('default_enabled'), Id + ' default_enabled must be false');
      var Why: string:= '';
      Assert.IsTrue(Found.TryGetValue<string>('default_reason', Why) and Why.Contains(REASON_TAG),
        Id + ': default_reason must name ' + REASON_TAG);
    end;
  finally
    Root.Free;
  end;
end;

procedure TDLLintStyleDefaults25Test.CatalogueAndRunListAgree;
begin
  for var Id: string in STYLE_RULES do
  begin
    Assert.IsFalse(RowOf(Id).DefaultEnabled, Id + ': catalogue default must be OFF');
    Assert.IsTrue(MatchText(Id, BUILTIN_RULES_OFF_BY_DEFAULT), Id + ': must be in BUILTIN_RULES_OFF_BY_DEFAULT');
  end;
end;

procedure TDLLintStyleDefaults25Test.PlainLintSilentRuleFlagFires;
begin
  var Cfg: string:= IncludeTrailingPathDelimiter(FWork) + 'empty.json';
  TDLWorkDir.WriteAsciiCrlf(Cfg, '{}');
  for var Id: string in STYLE_RULES do
  begin
    var LUnit: string:= TDLWorkDir.CopyInto(TDLPaths.Repo(LINT_DIR + Id + '.pas'), FWork);
    Assert.AreNotEqual('', FiredLines(LUnit, Cfg, Id, ['--rule', Id]), Id + ': --rule fires (control)');
    Assert.AreEqual('', FiredLines(LUnit, Cfg, Id, []), Id + ': plain lint must be silent (OFF by default)');
  end;
end;

procedure TDLLintStyleDefaults25Test.ConfigEnableFires;
begin
  var Cfg: string:= IncludeTrailingPathDelimiter(FWork) + 'enable.json';
  TDLWorkDir.WriteAsciiCrlf(Cfg, '{ "enabled": ["property-accessor-name", "method-could-be-static"] }');
  for var Id: string in STYLE_RULES do
  begin
    var LUnit: string:= TDLWorkDir.CopyInto(TDLPaths.Repo(LINT_DIR + Id + '.pas'), FWork);
    Assert.AreNotEqual('', FiredLines(LUnit, Cfg, Id, []), Id + ': a config "enabled" entry fires the rule');
  end;
end;

procedure TDLLintStyleDefaults25Test.UnchangedControl;
begin
  Assert.IsFalse(RowOf('boolean-flag-parameter').DefaultReason.Contains(REASON_TAG), 'boolean-flag-parameter is not part of ' + REASON_TAG);
  Assert.IsTrue(RowOf('uses-global-census').DefaultEnabled, 'uses-global-census stays ON');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLLintStyleDefaults25Test);

end.