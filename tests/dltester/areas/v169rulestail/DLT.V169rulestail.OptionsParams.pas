unit DLT.V169rulestail.OptionsParams;

/// <summary>OPTIONS-PARAMS (1.69): param_prefixes, param_prefix and exception_class, edited on the IDE lint options
/// page, are saved to drag-lint-lint.json and come back as entered. Before, the page showed the catalogue default for
/// param_prefixes and exception_class and threw the text away on Save, and a saved param_prefix was overridden on
/// reload by the old param_prefixes list.</summary>
/// <remarks>White-box on DRagLint.Lint.ConfigWriter / DRagLint.Lint.Config, the units the options page calls; the
/// page itself needs an IDE. Category v169rulestail.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TryParamText / SetParamText / ParamTextError / SaveToFile / Load round trip.</summary>
  [TestFixture]
  [Category('v169rulestail')]
  TDLTV169RulestailOptionsParamsTest = class
  strict private
    FFile: string;
    procedure Put(const pJson: string);
    procedure EditAndSave(const pName, pText: string);
    function FileText: string;
  public
    /// <summary>A scratch config path per test.</summary>
    [Setup] procedure Setup;
    /// <summary>An edited accepted list is reloaded exactly as entered, preferred prefix or not.</summary>
    [Test] procedure PrefixListRoundTripsAsEntered;
    /// <summary>A new preferred prefix is preferred after reload and goes first in the accepted list.</summary>
    [Test] procedure PreferredPrefixJoinsTheList;
    /// <summary>Control: a preferred prefix already accepted leaves the list as it is.</summary>
    [Test] procedure PreferredPrefixAlreadyAcceptedKeepsTheList;
    /// <summary>An empty param_prefix keeps its meaning: param-name-prefix is off (no accepted prefix).</summary>
    [Test] procedure EmptyPreferredPrefixDisablesTheRule;
    /// <summary>exception_class is written under params.index-possibly-out-of-range and read back.</summary>
    [Test] procedure ExceptionClassRoundTrips;
    /// <summary>Other keys of params, and of the index rule's entry, survive; clearing removes only exception_class.</summary>
    [Test] procedure ExceptionClassKeepsOtherParams;
    /// <summary>A name that is not a class name is reported, not stored.</summary>
    [Test] procedure InvalidExceptionClassIsRefused;
    /// <summary>The catalogue default shown for "not configured" is not written back.</summary>
    [Test] procedure ShownDefaultExceptionClassIsNotStored;
    /// <summary>Settings the edit did not touch, and keys the page does not know, stay in the file.</summary>
    [Test] procedure UneditedSettingsStay;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Lint.Config,
  DRagLint.Lint.ConfigWriter,
  DLT.Temp;

const
  EXC = 'exception_class';
  PREFIX = 'param_prefix';
  PREFIXES = 'param_prefixes';
  LEGACY = '{"naming": {"param_prefix": "p", "param_prefixes": ["p", "A"], "param_exempt": ["Value"]}, "exclude_paths": ["gen"]}';
  OTHER_PARAMS = '{"params": {"other-rule": {"x": 1}, "index-possibly-out-of-range": {"exception_class": "EOld", "keep": 2}}}';

procedure TDLTV169RulestailOptionsParamsTest.Setup;
begin
  FFile:= TPath.Combine(TDLTemp.NewTestDir('v169rulestail', 'OptionsParams'), 'drag-lint-lint.json');
end;

procedure TDLTV169RulestailOptionsParamsTest.Put(const pJson: string);
begin
  TFile.WriteAllText(FFile, pJson, TEncoding.ASCII);
end;

function TDLTV169RulestailOptionsParamsTest.FileText: string;
begin
  Result:= TFile.ReadAllText(FFile);
end;

procedure TDLTV169RulestailOptionsParamsTest.EditAndSave(const pName, pText: string);
begin
  var Config: TLintConfig:= TLintConfig.Load(FFile, '');
  Assert.IsTrue(TLintConfigWriter.SetParamText(Config, pName, pText), pName + ' not stored: ' + pText);
  TLintConfigWriter.SaveToFile(FFile, Config);
end;

procedure TDLTV169RulestailOptionsParamsTest.PrefixListRoundTripsAsEntered;
begin
  Put(LEGACY);
  EditAndSave(PREFIXES, 'q,, A ,x');
  var Config: TLintConfig:= TLintConfig.Load(FFile, '');
  var Text: string;
  Assert.IsTrue(TLintConfigWriter.TryParamText(Config, PREFIXES, Text));
  Assert.AreEqual('q, A, x', Text);
  Assert.AreEqual('p', Config.Naming.ParamPrefix, 'the preferred prefix is not part of this edit');
end;

procedure TDLTV169RulestailOptionsParamsTest.PreferredPrefixJoinsTheList;
begin
  Put(LEGACY);
  EditAndSave(PREFIX, 'm');
  var Config: TLintConfig:= TLintConfig.Load(FFile, '');
  Assert.AreEqual('m', Config.Naming.ParamPrefix);
  Assert.AreEqual('m,p,A', string.Join(',', Config.Naming.ParamPrefixes), 'preferred first, the others stay');
end;

procedure TDLTV169RulestailOptionsParamsTest.PreferredPrefixAlreadyAcceptedKeepsTheList;
begin
  Put(LEGACY);
  EditAndSave(PREFIX, 'A');
  var Config: TLintConfig:= TLintConfig.Load(FFile, '');
  Assert.AreEqual('A', Config.Naming.ParamPrefix);
  Assert.AreEqual('p,A', string.Join(',', Config.Naming.ParamPrefixes));
end;

procedure TDLTV169RulestailOptionsParamsTest.EmptyPreferredPrefixDisablesTheRule;
begin
  Put(LEGACY);
  EditAndSave(PREFIX, '');
  var Config: TLintConfig:= TLintConfig.Load(FFile, '');
  Assert.AreEqual('', Config.Naming.ParamPrefix);
  Assert.AreEqual('', string.Join(',', Config.Naming.ParamPrefixes));
end;

procedure TDLTV169RulestailOptionsParamsTest.ExceptionClassRoundTrips;
begin
  Put('{}');
  EditAndSave(EXC, ' EMyIndexError ');
  var Config: TLintConfig:= TLintConfig.Load(FFile, '');
  Assert.AreEqual('EMyIndexError', Config.IndexGuardExceptionClass);
  var Text: string;
  Assert.IsTrue(TLintConfigWriter.TryParamText(Config, EXC, Text));
  Assert.AreEqual('EMyIndexError', Text);
  Assert.IsTrue(FileText.Contains('index-possibly-out-of-range'), FileText);
end;

procedure TDLTV169RulestailOptionsParamsTest.ExceptionClassKeepsOtherParams;
begin
  Put(OTHER_PARAMS);
  EditAndSave(EXC, 'ENew');
  var Text: string:= FileText;
  Assert.IsTrue(Text.Contains('ENew') and not Text.Contains('EOld'), Text);
  Assert.IsTrue(Text.Contains('other-rule') and Text.Contains('"keep"'), Text);
  EditAndSave(EXC, '');
  Text:= FileText;
  Assert.IsFalse(Text.Contains('exception_class'), Text);
  Assert.IsTrue(Text.Contains('other-rule') and Text.Contains('"keep"'), Text);
  Assert.AreEqual('', TLintConfig.Load(FFile, '').IndexGuardExceptionClass);
end;

procedure TDLTV169RulestailOptionsParamsTest.InvalidExceptionClassIsRefused;
begin
  Put(OTHER_PARAMS);
  var Config: TLintConfig:= TLintConfig.Load(FFile, '');
  Assert.AreEqual('', TLintConfigWriter.ParamTextError(EXC, 'EGood'), 'control: a valid name has no error');
  Assert.AreEqual('', TLintConfigWriter.ParamTextError(EXC, ''), 'control: empty clears, no error');
  Assert.AreEqual('', TLintConfigWriter.ParamTextError(PREFIX, '1 bad'), 'control: only exception_class is validated');
  Assert.IsTrue(TLintConfigWriter.ParamTextError(EXC, 'not a class!').Contains('exception_class'));
  Assert.IsFalse(TLintConfigWriter.SetParamText(Config, EXC, '9Bad'));
  Assert.AreEqual('EOld', Config.IndexGuardExceptionClass, 'a refused text changes nothing');
end;

procedure TDLTV169RulestailOptionsParamsTest.ShownDefaultExceptionClassIsNotStored;
begin
  Put('{}');
  EditAndSave(EXC, 'EArgumentOutOfRangeException');
  Assert.AreEqual('', TLintConfig.Load(FFile, '').IndexGuardExceptionClass);
  Assert.IsFalse(FileText.Contains('index-possibly-out-of-range'), FileText);
end;

procedure TDLTV169RulestailOptionsParamsTest.UneditedSettingsStay;
begin
  Put(LEGACY);
  EditAndSave(EXC, 'ENew');
  var Config: TLintConfig:= TLintConfig.Load(FFile, '');
  Assert.AreEqual('p,A', string.Join(',', Config.Naming.ParamPrefixes));
  Assert.AreEqual('Value', string.Join(',', Config.Naming.ParamExempt));
  Assert.IsTrue(FileText.Contains('exclude_paths'), FileText);
  EditAndSave(PREFIXES, 'p, A');
  Assert.AreEqual('ENew', TLintConfig.Load(FFile, '').IndexGuardExceptionClass, 'a list edit keeps the class');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV169RulestailOptionsParamsTest);

end.
