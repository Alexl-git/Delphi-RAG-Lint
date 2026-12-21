unit DLT.V210sonar16.Rules;

/// <summary>2.1 SONAR16: nested-try-except (Sonar S1141, OFF by default) and the check that S1065 (unused label) is
/// already reported by unused-label, over the fixtures in tests\fixtures\v210\sonar16.</summary>
/// <remarks>
/// <para>A fixture line marked "// FIRE" must produce exactly one finding of the rule (positive control); every other
/// line produces none (negative control: a try..finally around or inside a try..except, sequential try..except, a label
/// that a goto uses). The rule runs by `--rules-dir` pointing at THIS tree's rules\ and is named by `--enable`.
/// Category v210sonar16.</para>
/// </remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>The two Sonar rows, fixture by fixture, plus the catalog row of the new rule.</summary>
  [TestFixture]
  [Category('v210sonar16')]
  TDLTV210Sonar16RulesTest = class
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
    /// <param name="pFixture">Fixture file name (without .pas) in tests\fixtures\v210\sonar16.</param>
    [Test]
    [TestCase('NestedTry', 'nested-try-except,NestedTry')]
    [TestCase('UnusedLabel', 'unused-label,UnusedLabel')]
    procedure FiresOnMarkedLinesOnly(const pRule, pFixture: string);
    /// <summary>Control: each fixture has marked AND unmarked code lines, so the test above can fail both ways.</summary>
    /// <param name="pFixture">Fixture file name (without .pas).</param>
    [Test]
    [TestCase('NestedTry', 'NestedTry')]
    [TestCase('UnusedLabel', 'UnusedLabel')]
    procedure FixtureHasBothControls(const pFixture: string);
    /// <summary>nested-try-except is in the catalog, category complexity, OFF by default.</summary>
    [Test]
    procedure NestedTryInCatalogOff;
    /// <summary>The Sonar type label row of nested-try-except is in rules\sonar-labels.json.</summary>
    [Test]
    procedure NestedTryHasSonarLabel;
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
  FIXTURE_DIR = 'tests\fixtures\v210\sonar16\';
  FIRE_MARK = '// FIRE';
  RULE_NESTED = 'nested-try-except';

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

procedure TDLTV210Sonar16RulesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('sonar16');
  FRules:= TDLPaths.Repo('rules');
  FCat:= ParseAt(TDLEngine.Run(['rules', '--json', '--rules-dir', FRules], FWork).StdOut, '{') as TJSONObject;
end;

procedure TDLTV210Sonar16RulesTest.TearDownFixture;
begin
  FCat.Free;
  TDLWorkDir.Drop(FWork);
end;

/// <summary>The sorted start lines of one rule's findings in its fixture, comma-joined.</summary>
function TDLTV210Sonar16RulesTest.FindLines(const pRule, pFixture: string): string;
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

// positive-control: nested-try-except
// positive-control: unused-label
procedure TDLTV210Sonar16RulesTest.FiresOnMarkedLinesOnly(const pRule, pFixture: string);
begin
  Assert.AreEqual(FireLines(pFixture), FindLines(pRule, pFixture), pRule + ': finding lines vs FIRE lines');
end;

procedure TDLTV210Sonar16RulesTest.FixtureHasBothControls(const pFixture: string);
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

procedure TDLTV210Sonar16RulesTest.NestedTryInCatalogOff;
begin
  Assert.IsNotNull(FCat, 'rules --json parsed');
  var Hit: TJSONObject:= nil;
  for var R: TJSONValue in (FCat.GetValue('rules') as TJSONArray) do
    if (R as TJSONObject).GetValue<string>('id') = RULE_NESTED then
      Hit := R as TJSONObject;
  Assert.IsNotNull(Hit, RULE_NESTED + ' is in rules --json');
  Assert.AreEqual('complexity', Hit.GetValue<string>('category'), 'category');
  Assert.IsFalse(Hit.GetValue<Boolean>('default_enabled'), 'OFF by default');
end;

procedure TDLTV210Sonar16RulesTest.NestedTryHasSonarLabel;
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
  TDUnitX.RegisterTestFixture(TDLTV210Sonar16RulesTest);

end.
