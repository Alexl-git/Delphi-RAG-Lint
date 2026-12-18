unit DLT.V170rules.RuleFlag;

/// <summary>Tests that `--rule &lt;id&gt;` RUNS the named rule even when it is OFF by default, on `lint` and `lint-all`, for an external (.scm) and a built-in rule, OFF and ON.</summary>
/// <remarks>RULEFLAG 2026-12-18 (found by lane SONARCRYPTO): `lint &lt;file&gt; --rule grouped-declaration` (an external rule whose JSON says
/// "enabled": false) gave 0 findings while `--enable`, a comma list and `lint-all --rule` reported it -- `lint` handed the .scm
/// default-OFF ids to the report filter without taking the --rule id out, as lint-all already did (ExceptRuleId). The documented
/// meaning (--help: "the OFF opt-in ones run only under --rule") is that naming a rule opts it in. Category v170rules.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>`--rule &lt;id&gt;` opts an OFF-by-default rule in, on both lint verbs.</summary>
  [TestFixture]
  [Category('v170rules')]
  TDLV170RuleFlagTest = class
  strict private
    FDir: string;
    FUnit: string;
    FDb: string;
    FCfg: string;
  public
    /// <summary>Writes one unit that every rule under test fires on, and indexes it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch directory.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>`lint &lt;file&gt; --rule &lt;id&gt;` reports the rule at least once.</summary>
    /// <param name="pRule">The rule id: external OFF by its JSON, external ON, external OFF by the built-in OFF list, built-in OFF, built-in ON.</param>
    [Test]
    [TestCase('ExternalOff', 'grouped-declaration')]
    [TestCase('ExternalOn', 'empty-except')]
    [TestCase('ExternalOffBuiltinList', 'nil-comparison')]
    [TestCase('ExternalOn2', 'with-statement')]
    [TestCase('BuiltinOff', 'absolute-overlay')]
    [TestCase('BuiltinOn', 'unused-local')]
    procedure LintSingleRuleReports(const pRule: string);
    /// <summary>`lint-all --db --rule &lt;id&gt;` reports the rule at least once.</summary>
    /// <param name="pRule">The rule id: external OFF by its JSON, external ON, external OFF by the built-in OFF list, built-in OFF, built-in ON.</param>
    [Test]
    [TestCase('ExternalOff', 'grouped-declaration')]
    [TestCase('ExternalOn', 'empty-except')]
    [TestCase('ExternalOffBuiltinList', 'nil-comparison')]
    [TestCase('ExternalOn2', 'with-statement')]
    [TestCase('BuiltinOff', 'absolute-overlay')]
    [TestCase('BuiltinOn', 'unused-local')]
    procedure LintAllSingleRuleReports(const pRule: string);
    /// <summary>Control: without --rule or --enable the external OFF rule stays silent on `lint`.</summary>
    [Test] procedure ExternalOffSilentByDefault;
  end;

implementation

uses
  DLT.WorkDir,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine;

const
  EXTERNAL_OFF = 'grouped-declaration';
  UNIT_TEXT = 'unit uRuleFlag;'#13#10'interface'#13#10'var'#13#10'  GA, GB: Integer;'#13#10 +
    'procedure Foo(P: Pointer);'#13#10'implementation'#13#10'procedure Foo(P: Pointer);'#13#10'var'#13#10 +
    '  LUnused: Integer;'#13#10'  LBase: Cardinal;'#13#10'  LOver: Integer absolute LBase;'#13#10'begin'#13#10 +
    '  LBase:= 1;'#13#10'  if LOver = 1 then'#13#10'    Exit;'#13#10 +
    '  if P = nil then'#13#10'    Exit;'#13#10'  with TObject.Create do Free;'#13#10 +
    '  try'#13#10'    Foo(nil);'#13#10'  except'#13#10'  end;'#13#10'end;'#13#10'end.'#13#10;

procedure TDLV170RuleFlagTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v170ruleflag');
  var LSrc: string:= TPath.Combine(FDir, 'src');
  TDirectory.CreateDirectory(LSrc);
  FUnit:= TPath.Combine(LSrc, 'uRuleFlag.pas');
  TFile.WriteAllText(FUnit, UNIT_TEXT, TEncoding.ASCII);
  FCfg:= TPath.Combine(FDir, 'empty.json');
  TFile.WriteAllText(FCfg, '{}', TEncoding.ASCII);
  FDb:= TPath.Combine(FDir, 'ruleflag.sqlite');
  TDLEngine.Run(['index', LSrc, '--db', FDb], FDir);
end;

procedure TDLV170RuleFlagTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

{ Number of findings of pRule in a lint / lint-all --json array. }
function CountOf(const pJson, pRule: string): Integer;
begin
  Result:= 0;
  var LStart: Integer:= pJson.IndexOf('[');
  Assert.IsTrue(LStart >= 0, 'no JSON array: ' + pJson);
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(pJson.Substring(LStart));
  try
    Assert.IsTrue(LRoot is TJSONArray, 'no JSON array: ' + pJson);
    for var LItem: TJSONValue in TJSONArray(LRoot) do
      if LItem.GetValue<string>('rule', '') = pRule then Inc(Result);
  finally
    LRoot.Free;
  end;
end;

procedure TDLV170RuleFlagTest.LintSingleRuleReports(const pRule: string);
begin
  var LOut: string:= TDLEngine.Run(['lint', FUnit, '--rule', pRule, '--json', '--config', FCfg], FDir).StdOut;
  Assert.IsTrue(CountOf(LOut, pRule) > 0, pRule + ': ' + LOut);
end;

procedure TDLV170RuleFlagTest.LintAllSingleRuleReports(const pRule: string);
begin
  var LOut: string:= TDLEngine.Run(['lint-all', '--db', FDb, '--library-db', 'none', '--rule', pRule, '--json', '--quiet',
    '--config', FCfg], FDir).StdOut;
  Assert.IsTrue(CountOf(LOut, pRule) > 0, pRule + ': ' + LOut);
end;

procedure TDLV170RuleFlagTest.ExternalOffSilentByDefault;
begin
  var LOut: string:= TDLEngine.Run(['lint', FUnit, '--json', '--config', FCfg], FDir).StdOut;
  Assert.AreEqual(0, CountOf(LOut, EXTERNAL_OFF), LOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170RuleFlagTest);

end.
