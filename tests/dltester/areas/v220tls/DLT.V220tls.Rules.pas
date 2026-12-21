unit DLT.V220tls.Rules;

/// <summary>2.2 TLSRULE: tls-verification-disabled (CWE-295) over the fixture in tests\fixtures\v220\tlsrule.</summary>
/// <remarks>
/// <para>A fixture line marked "// FIRE" must produce exactly one finding of the rule (positive control); every other
/// line produces none (negative control: a checked handler, a modern protocol set, VERIFYPEER on, an unrelated flag);
/// the rule runs by `--rules-dir` pointing at THIS tree's rules\ and is named by `--enable`.
/// Category v220tls.</para>
/// </remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>The rule, fixture line by fixture line, plus its catalog row.</summary>
  [TestFixture]
  [Category('v220tls')]
  TDLTV220TlsRulesTest = class
  strict private
    FWork: string;
    FRules: string;
    FCat: TJSONObject;
    function FindLines(const pRule, pFixture: string): string;
  public
    /// <summary>Reads the catalog once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the catalog and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Each rule reports exactly the // FIRE lines of its fixture and nothing on the near-miss lines.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pFixture">Fixture file name (without .pas) in tests\fixtures\v220\tlsrule.</param>
    [Test]
    [TestCase('TlsOff', 'tls-verification-disabled,TlsOff')]
    procedure FiresOnMarkedLinesOnly(const pRule, pFixture: string);
    /// <summary>Control: each fixture has marked AND unmarked code lines, so the test above can fail both ways.</summary>
    /// <param name="pFixture">Fixture file name (without .pas).</param>
    [Test]
    [TestCase('TlsOff', 'TlsOff')]
    procedure FixtureHasBothControls(const pFixture: string);
    /// <summary>tls-verification-disabled is in the catalog, category security, ON by default.</summary>
    [Test]
    procedure TlsRuleInCatalogOn;
    /// <summary>The Sonar type label row of tls-verification-disabled is in rules\sonar-labels.json.</summary>
    [Test]
    procedure TlsRuleHasSonarLabel;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE_DIR = 'tests\fixtures\v220\tlsrule\';
  FIRE_MARK = '// FIRE';
  RULE_NESTED = 'tls-verification-disabled';

function ParseAt(const pText, pOpen: string): TJSONValue;
begin
  var B: Integer:= pText.IndexOf(pOpen);
  if B < 0 then
    Exit(nil);
  Result:= TJSONObject.ParseJSONValue(pText.Substring(B));
end;

/// <summary>The line numbers of a fixture that carry the FIRE marker, comma-joined.</summary>
function FireLines(const pFixture: string): string;
begin
  Result:= '';
  var Src: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE_DIR + pFixture + '.pas'));
  for var I: Integer:= 0 to High(Src) do
    if Src[I].Contains(FIRE_MARK) then
      Result:= Result + IntToStr(I + 1) + ',';
end;

procedure TDLTV220TlsRulesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('tlsrule');
  FRules:= TDLPaths.Repo('rules');
  FCat:= ParseAt(TDLEngine.Run(['rules', '--json', '--rules-dir', FRules], FWork).StdOut, '{') as TJSONObject;
end;

procedure TDLTV220TlsRulesTest.TearDownFixture;
begin
  FCat.Free;
  TDLWorkDir.Drop(FWork);
end;

/// <summary>The sorted start lines of one rule's findings in its fixture, comma-joined.</summary>
function TDLTV220TlsRulesTest.FindLines(const pRule, pFixture: string): string;
begin
  var Lines: TList<Integer>:= TList<Integer>.Create;
  try
    var Doc: TJSONArray:= ParseAt(TDLEngine.Run(['lint', '--json', '--rules-dir', FRules, '--enable', pRule,
      TDLPaths.Repo(FIXTURE_DIR + pFixture + '.pas')], FWork).StdOut, '[') as TJSONArray;
    try
      if Doc <> nil then
        for var F: TJSONValue in Doc do
          if (F as TJSONObject).GetValue<string>('rule') = pRule then
            Lines.Add((F as TJSONObject).GetValue<Integer>('start_line'));
    finally
      Doc.Free;
    end;
    Lines.Sort;
    Result:= '';
    for var L: Integer in Lines do
      Result:= Result + IntToStr(L) + ',';
  finally
    Lines.Free;
  end;
end;

// positive-control: tls-verification-disabled
procedure TDLTV220TlsRulesTest.FiresOnMarkedLinesOnly(const pRule, pFixture: string);
begin
  Assert.AreEqual(FireLines(pFixture), FindLines(pRule, pFixture), pRule + ': finding lines vs FIRE lines');
end;

procedure TDLTV220TlsRulesTest.FixtureHasBothControls(const pFixture: string);
begin
  var Src: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE_DIR + pFixture + '.pas'));
  var Fire: Integer:= 0;
  var Quiet: Integer:= 0;
  for var S: string in Src do
    if S.Contains(FIRE_MARK) then
      Inc(Fire)
    else if S.Trim <> '' then
      Inc(Quiet);
  Assert.IsTrue(Fire > 0, pFixture + ' carries FIRE lines (positive control)');
  Assert.IsTrue(Quiet > Fire, pFixture + ' carries unmarked code lines (negative control)');
end;

procedure TDLTV220TlsRulesTest.TlsRuleInCatalogOn;
begin
  Assert.IsNotNull(FCat, 'rules --json parsed');
  var Hit: TJSONObject:= nil;
  for var R: TJSONValue in (FCat.GetValue('rules') as TJSONArray) do
    if (R as TJSONObject).GetValue<string>('id') = RULE_NESTED then
      Hit := R as TJSONObject;
  Assert.IsNotNull(Hit, RULE_NESTED + ' is in rules --json');
  Assert.AreEqual('security', Hit.GetValue<string>('category'), 'category');
  Assert.IsTrue(Hit.GetValue<Boolean>('default_enabled'), 'ON by default (shipped ON in 1.51; the 2.2 extension keeps it ON)');
end;

procedure TDLTV220TlsRulesTest.TlsRuleHasSonarLabel;
begin
  var Labels: TJSONObject:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TDLPaths.Repo('rules\sonar-labels.json'))) as TJSONObject;
  try
    Assert.IsNotNull(Labels, 'sonar-labels.json parsed');
    Assert.IsNotNull(Labels.GetValue(RULE_NESTED), RULE_NESTED + ' has a sonar-labels row');
  finally
    Labels.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV220TlsRulesTest);

end.
