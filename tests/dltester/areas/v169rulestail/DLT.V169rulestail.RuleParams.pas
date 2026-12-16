unit DLT.V169rulestail.RuleParams;

/// <summary>P1026-E15: the rule parameters the IDE lint options page edits through TLintConfigWriter reach
/// drag-lint-lint.json and come back. platform_divergent_allow had an edit box (the page builds one per catalogue
/// parameter) that showed nothing and whose text was thrown away on Save.</summary>
/// <remarks>White-box on DRagLint.Lint.ConfigWriter, the unit the options page calls; the page itself needs an IDE.
/// Category v169rulestail.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TryParamText / SetParamText / SaveToFile round trip.</summary>
  [TestFixture]
  [Category('v169rulestail')]
  TDLTV169RulestailRuleParamsTest = class
  strict private
    FFile: string;
    procedure Put(const pJson: string);
    function Reload(const pName: string): string;
    procedure EditAndSave(const pName, pText: string);
  public
    /// <summary>A scratch config path per test.</summary>
    [Setup] procedure Setup;
    /// <summary>The list in the file is what the editor shows.</summary>
    [Test] procedure AllowListIsShown;
    /// <summary>An edited list is written and read back, blanks dropped.</summary>
    [Test] procedure EditedAllowListIsSaved;
    /// <summary>A cleared list removes the key; a key this writer does not own stays.</summary>
    [Test] procedure ClearedAllowListRemovesTheKey;
    /// <summary>Control: a save that touches another parameter keeps the list.</summary>
    [Test] procedure UntouchedAllowListSurvivesASave;
    /// <summary>The other routed parameters round-trip too.</summary>
    /// <param name="pName">Catalogue parameter name.</param>
    /// <param name="pText">Text typed into the editor.</param>
    [Test]
    [TestCase('ifdef_allow', 'ifdef_allow;ONE, TWO', ';')]
    [TestCase('param_exempt', 'param_exempt;Value, Index', ';')]
    [TestCase('param_hungarian', 'param_hungarian;off', ';')]
    procedure OtherParametersRoundTrip(const pName, pText: string);
    /// <summary>Control: a parameter routed elsewhere is refused and changes nothing.</summary>
    [Test] procedure UnroutedParameterIsRefused;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Lint.Config,
  DRagLint.Lint.ConfigWriter,
  DLT.Temp;

const
  ALLOW = 'platform_divergent_allow';
  TWO_SYMBOLS = '{"platform_divergent_allow": ["FOO", "BAR"], "exclude_paths": ["gen"]}';

procedure TDLTV169RulestailRuleParamsTest.Setup;
begin
  FFile:= TPath.Combine(TDLTemp.NewTestDir('v169rulestail', 'RuleParams'), 'drag-lint-lint.json');
end;

procedure TDLTV169RulestailRuleParamsTest.Put(const pJson: string);
begin
  TFile.WriteAllText(FFile, pJson, TEncoding.ASCII);
end;

function TDLTV169RulestailRuleParamsTest.Reload(const pName: string): string;
begin
  Assert.IsTrue(TLintConfigWriter.TryParamText(TLintConfig.Load(FFile, ''), pName, Result), pName + ' is not routed');
end;

procedure TDLTV169RulestailRuleParamsTest.EditAndSave(const pName, pText: string);
begin
  var Config: TLintConfig:= TLintConfig.Load(FFile, '');
  Assert.IsTrue(TLintConfigWriter.SetParamText(Config, pName, pText), pName + ' is not routed');
  TLintConfigWriter.SaveToFile(FFile, Config);
end;

procedure TDLTV169RulestailRuleParamsTest.AllowListIsShown;
begin
  Put(TWO_SYMBOLS);
  Assert.AreEqual('FOO, BAR', Reload(ALLOW));
end;

procedure TDLTV169RulestailRuleParamsTest.EditedAllowListIsSaved;
begin
  Put(TWO_SYMBOLS);
  EditAndSave(ALLOW, 'FOO,, BAZ ');
  Assert.AreEqual('FOO, BAZ', Reload(ALLOW));
end;

procedure TDLTV169RulestailRuleParamsTest.ClearedAllowListRemovesTheKey;
begin
  Put(TWO_SYMBOLS);
  EditAndSave(ALLOW, '');
  var Text: string:= TFile.ReadAllText(FFile);
  Assert.IsFalse(Text.Contains(ALLOW), Text);
  Assert.IsTrue(Text.Contains('exclude_paths'), Text);
end;

procedure TDLTV169RulestailRuleParamsTest.UntouchedAllowListSurvivesASave;
begin
  Put(TWO_SYMBOLS);
  EditAndSave('ifdef_allow', 'ONE');
  Assert.AreEqual('FOO, BAR', Reload(ALLOW));
end;

procedure TDLTV169RulestailRuleParamsTest.OtherParametersRoundTrip(const pName, pText: string);
begin
  Put('{}');
  EditAndSave(pName, pText);
  Assert.AreEqual(pText, Reload(pName));
end;

procedure TDLTV169RulestailRuleParamsTest.UnroutedParameterIsRefused;
begin
  var Config: TLintConfig:= TLintConfig.Load('', '');
  var Before: string:= TLintConfigWriter.ToJson(Config);
  Assert.IsFalse(TLintConfigWriter.SetParamText(Config, 'min_identifier_len', '3'));
  Assert.AreEqual(Before, TLintConfigWriter.ToJson(Config));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV169RulestailRuleParamsTest);

end.