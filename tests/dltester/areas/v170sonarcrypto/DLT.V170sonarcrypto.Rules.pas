unit DLT.V170sonarcrypto.Rules;

/// <summary>1.70 SONARCRYPTO: the Sonar crypto / web parity rules weak-hash (S4790), seeded-csprng (S4347),
/// crypto-key-too-short (S4426 beyond RSA), predictable-cipher-iv (S3329 beyond a constant IV) and
/// web-route-any-method (S3752) over the fixtures in tests\lint\sonarcrypto.</summary>
/// <remarks>
/// <para>A fixture line marked {FIRE} must produce exactly one finding of the rule (positive control); every other line
/// must produce none (negative control: each fixture carries near-miss lines -- a strong hash, a variable seed, a
/// 2048-bit / P-256 size, an IV variable instead of the key, mtGet / THorse.Get). The rule runs by `--rules-dir`
/// pointing at THIS tree's rules\ and is named by `--enable`, so an OFF-by-default rule is opted in (a single
/// `lint --rule id` does NOT opt in an OFF external rule, a comma list does -- an engine inconsistency reported by
/// the lane). Category v170sonarcrypto.</para>
/// </remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>The five SONARCRYPTO rules, fixture by fixture, plus their catalog rows.</summary>
  [TestFixture]
  [Category('v170sonarcrypto')]
  TDLTV170SonarCryptoRulesTest = class
  strict private
    FWork: string;
    FRules: string;
    FCat: TJSONObject;
    function FindLines(const pRule: string): string;
    function CatalogRow(const pRule: string): TJSONObject;
  public
    /// <summary>Reads the catalog once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the catalog and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Each rule reports exactly the {FIRE} lines of its fixture and nothing on the near-miss lines.</summary>
    /// <param name="pRule">Rule id; the fixture is tests\lint\sonarcrypto\&lt;rule&gt;.pas.</param>
    [Test]
    [TestCase('WeakHash', 'weak-hash')]
    [TestCase('SeededCsprng', 'seeded-csprng')]
    [TestCase('KeyTooShort', 'crypto-key-too-short')]
    [TestCase('PredictableIv', 'predictable-cipher-iv')]
    [TestCase('RouteAnyMethod', 'web-route-any-method')]
    procedure FiresOnMarkedLinesOnly(const pRule: string);
    /// <summary>Control: every fixture has marked AND unmarked code lines, so the test above can fail both ways.</summary>
    /// <param name="pRule">Rule id.</param>
    [Test]
    [TestCase('WeakHash', 'weak-hash')]
    [TestCase('SeededCsprng', 'seeded-csprng')]
    [TestCase('KeyTooShort', 'crypto-key-too-short')]
    [TestCase('PredictableIv', 'predictable-cipher-iv')]
    [TestCase('RouteAnyMethod', 'web-route-any-method')]
    procedure FixtureHasBothControls(const pRule: string);
    /// <summary>Each rule is in the catalog, category security, with its CWE in compliance and its default state:
    /// weak-hash OFF (a Sonar hotspot -- checksums and cache keys are legitimate), the other four ON.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pCwe">CWE id the compliance block must name.</param>
    /// <param name="pOn">'1' when the rule is ON by default, '0' when OFF.</param>
    [Test]
    [TestCase('WeakHash', 'weak-hash,CWE-328,0')]
    [TestCase('SeededCsprng', 'seeded-csprng,CWE-336,1')]
    [TestCase('KeyTooShort', 'crypto-key-too-short,CWE-326,1')]
    [TestCase('PredictableIv', 'predictable-cipher-iv,CWE-329,1')]
    [TestCase('RouteAnyMethod', 'web-route-any-method,CWE-352,1')]
    procedure InCatalogWithCweAndDefault(const pRule, pCwe, pOn: string);
    /// <summary>weak-hash leaves a secret-handling routine to weak-hash-for-secret: the fixture's CheckPassword
    /// line reports weak-hash-for-secret and NOT weak-hash (no double report).</summary>
    [Test]
    procedure WeakHashDefersToSecretRule;
    /// <summary>1.70 DFMROUTE: web-route-any-method also reads the sibling form file of a unit: every action item of the
    /// fixture webroutes.dfm named Fire* (no MethodType line, or an explicit mtAny) is reported at its `item` line; the
    /// mtGet / mtPost items, the disabled item, a TAction and a non-WebBroker collection stay silent.</summary>
    [Test]
    procedure FormFileActionItemsWithoutMethodType;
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
  FIXTURE_DIR = 'tests\lint\sonarcrypto\';
  DFM_FIXTURE = 'tests\lint\sonarcrypto\dfm\webroutes';
  RULE_ROUTE = 'web-route-any-method';
  MIN_QUIET_ITEMS = 3;
  FIRE_MARK = '{FIRE}';
  DEFER_LINE_MARK = 'THashMD5.GetHashString(pPassword)';
  RULE_WEAK_HASH = 'weak-hash';
  RULE_SCOPED_HASH = 'weak-hash-for-secret';
  ON_FLAG = '1';

function ParseAt(const pText, pOpen: string): TJSONValue;
begin
  var B: Integer:= pText.IndexOf(pOpen);
  if B < 0 then
    Exit(nil);
  Result:= TJSONObject.ParseJSONValue(pText.Substring(B));
end;

/// <summary>The line numbers of a fixture that carry the {FIRE} marker, comma-joined.</summary>
function FireLines(const pRule: string): string;
begin
  Result:= '';
  var Src: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE_DIR + pRule + '.pas'));
  for var I: Integer:= 0 to High(Src) do
    if Src[I].Contains(FIRE_MARK) then
      Result:= Result + IntToStr(I + 1) + ',';
end;

/// <summary>The 1-based line of the first fixture line containing pText; 0 when none.</summary>
function LineOf(const pRule, pText: string): Integer;
begin
  Result:= 0;
  var Src: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE_DIR + pRule + '.pas'));
  for var I: Integer:= 0 to High(Src) do
    if Src[I].Contains(pText) then
      Exit(I + 1);
end;

procedure TDLTV170SonarCryptoRulesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('sonarcrypto');
  FRules:= TDLPaths.Repo('rules');
  FCat:= ParseAt(TDLEngine.Run(['rules', '--json', '--rules-dir', FRules], FWork).StdOut, '{') as TJSONObject;
end;

procedure TDLTV170SonarCryptoRulesTest.TearDownFixture;
begin
  FCat.Free;
  TDLWorkDir.Drop(FWork);
end;

/// <summary>The sorted start lines of one rule's findings in its fixture, comma-joined.</summary>
function TDLTV170SonarCryptoRulesTest.FindLines(const pRule: string): string;
begin
  var Lines: TList<Integer>:= TList<Integer>.Create;
  try
    var Doc: TJSONArray:= ParseAt(TDLEngine.Run(['lint', '--json', '--rules-dir', FRules, '--enable', pRule,
      TDLPaths.Repo(FIXTURE_DIR + pRule + '.pas')], FWork).StdOut, '[') as TJSONArray;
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

/// <summary>The catalog row of a rule, nil when the catalog does not list it.</summary>
function TDLTV170SonarCryptoRulesTest.CatalogRow(const pRule: string): TJSONObject;
begin
  Result:= nil;
  if FCat = nil then
    Exit;
  for var R: TJSONValue in (FCat.GetValue('rules') as TJSONArray) do
    if (R as TJSONObject).GetValue<string>('id') = pRule then
      Exit(R as TJSONObject);
end;

// positive-control: weak-hash
// positive-control: seeded-csprng
// positive-control: crypto-key-too-short
// positive-control: predictable-cipher-iv
// positive-control: web-route-any-method
procedure TDLTV170SonarCryptoRulesTest.FiresOnMarkedLinesOnly(const pRule: string);
begin
  Assert.AreEqual(FireLines(pRule), FindLines(pRule), pRule + ': finding lines vs {FIRE} lines');
end;

procedure TDLTV170SonarCryptoRulesTest.FixtureHasBothControls(const pRule: string);
begin
  var Src: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE_DIR + pRule + '.pas'));
  var Fire: Integer:= 0;
  var Near: Integer:= 0;
  for var S: string in Src do
    if S.Contains(FIRE_MARK) then
      Inc(Fire)
    else if S.Trim.EndsWith(';') and S.Contains(':=') or S.Trim.EndsWith(');') then
      Inc(Near);
  Assert.IsTrue(Fire > 0, pRule + ': no {FIRE} line');
  Assert.IsTrue(Near > 0, pRule + ': no near-miss line');
end;

procedure TDLTV170SonarCryptoRulesTest.InCatalogWithCweAndDefault(const pRule, pCwe, pOn: string);
begin
  Assert.IsNotNull(FCat, 'rules --json parsed');
  var Hit: TJSONObject:= CatalogRow(pRule);
  Assert.IsNotNull(Hit, pRule + ' is in rules --json');
  Assert.AreEqual('security', Hit.GetValue<string>('category'), 'category');
  Assert.AreEqual(pOn = ON_FLAG, Hit.GetValue<Boolean>('default_enabled'), pRule + ' default state');
  Assert.IsTrue(Hit.GetValue('compliance').ToJSON.Contains(pCwe), 'compliance names ' + pCwe + ': ' +
    Hit.GetValue('compliance').ToJSON);
end;

procedure TDLTV170SonarCryptoRulesTest.WeakHashDefersToSecretRule;
begin
  var Line: Integer:= LineOf(RULE_WEAK_HASH, DEFER_LINE_MARK);
  Assert.IsTrue(Line > 0, 'fixture carries the secret-routine line');
  var Doc: TJSONArray:= ParseAt(TDLEngine.Run(['lint', '--json', '--rules-dir', FRules, '--rule',
    RULE_WEAK_HASH + ',' + RULE_SCOPED_HASH, TDLPaths.Repo(FIXTURE_DIR + RULE_WEAK_HASH + '.pas')], FWork).StdOut,
    '[') as TJSONArray;
  try
    Assert.IsNotNull(Doc, 'lint --json parsed');
    var Secret: Integer:= 0;
    var Weak: Integer:= 0;
    for var F: TJSONValue in Doc do
      if (F as TJSONObject).GetValue<Integer>('start_line') = Line then
        if (F as TJSONObject).GetValue<string>('rule') = RULE_SCOPED_HASH then
          Inc(Secret)
        else if (F as TJSONObject).GetValue<string>('rule') = RULE_WEAK_HASH then
          Inc(Weak);
    Assert.AreEqual(1, Secret, 'weak-hash-for-secret reports the secret routine (positive control)');
    Assert.AreEqual(0, Weak, 'weak-hash stays silent there');
  finally
    Doc.Free;
  end;
end;

// positive-control: web-route-any-method
procedure TDLTV170SonarCryptoRulesTest.FormFileActionItemsWithoutMethodType;
begin
  var Want: string:= '';
  var Quiet: Integer:= 0;
  var Fire: Integer:= 0;
  var Dfm: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(DFM_FIXTURE + '.dfm'));
  for var I: Integer:= 0 to High(Dfm) do
    if Dfm[I].Trim = 'item' then
      if Dfm[I + 2].Contains('Name = ''Fire') then
      begin
        Want:= Want + IntToStr(I + 1) + ',';
        Inc(Fire);
      end
      else
        Inc(Quiet);
  Assert.AreEqual(2, Fire, 'fixture carries two Fire* items (positive control)');
  Assert.IsTrue(Quiet >= MIN_QUIET_ITEMS, 'fixture carries quiet items (negative control)');
  var Got: string:= '';
  var Doc: TJSONArray:= ParseAt(TDLEngine.Run(['lint', '--json', '--rules-dir', FRules, '--enable', RULE_ROUTE,
    TDLPaths.Repo(DFM_FIXTURE + '.pas')], FWork).StdOut, '[') as TJSONArray;
  try
    if Doc <> nil then
      for var F: TJSONValue in Doc do
        if (F as TJSONObject).GetValue<string>('rule') = RULE_ROUTE then
          Got:= Got + IntToStr((F as TJSONObject).GetValue<Integer>('start_line')) + ',';
  finally
    Doc.Free;
  end;
  Assert.AreEqual(Want, Got, RULE_ROUTE + ': form-file finding lines vs Fire* item lines');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV170SonarCryptoRulesTest);

end.
