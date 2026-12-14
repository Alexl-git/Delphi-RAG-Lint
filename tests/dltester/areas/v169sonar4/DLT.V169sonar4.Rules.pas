unit DLT.V169sonar4.Rules;

/// <summary>1.69 SONAR-4: the per-file Sonar parity rules of SQ-10 (web: cookie-not-secure, cookie-not-httponly,
/// cors-allow-any-origin, server-header-version) and SQ-11 (crypto: password-hash-no-salt, rsa-weak-padding, and the
/// widened built-ins rsa-key-too-short and fixed-cipher-iv) over the fixtures in tests\lint\sonar4.</summary>
/// <remarks>
/// <para>A fixture line marked {FIRE} must produce exactly one finding of the rule (positive control); every other line
/// must produce none (negative control: each fixture carries near-miss lines -- a variable value, a safe constant, the
/// same property on a non-cookie / non-response object, a salted expression, OAEP padding). The rule runs by
/// `--rules-dir` pointing at THIS tree's rules\. Category v169sonar4.</para>
/// </remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>SQ-10 web rules and SQ-11 crypto rules, fixture by fixture.</summary>
  [TestFixture]
  [Category('v169sonar4')]
  TDLTV169Sonar4RulesTest = class
  strict private
    FWork: string;
    FRules: string;
    FCat: TJSONObject;
    function FindLines(const pRule: string): string;
  public
    /// <summary>Reads the catalog once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the catalog and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Each rule reports exactly the {FIRE} lines of its fixture and nothing on the near-miss lines.</summary>
    /// <param name="pRule">Rule id; the fixture is tests\lint\sonar4\&lt;rule&gt;.pas.</param>
    [Test]
    [TestCase('CookieSecure', 'cookie-not-secure')]
    [TestCase('CookieHttpOnly', 'cookie-not-httponly')]
    [TestCase('Cors', 'cors-allow-any-origin')]
    [TestCase('ServerHeader', 'server-header-version')]
    [TestCase('HashNoSalt', 'password-hash-no-salt')]
    [TestCase('RsaPadding', 'rsa-weak-padding')]
    [TestCase('RsaKey', 'rsa-key-too-short')]
    [TestCase('FixedIv', 'fixed-cipher-iv')]
    procedure FiresOnMarkedLinesOnly(const pRule: string);
    /// <summary>Control: every fixture has marked AND unmarked code lines, so the test above can fail both ways.</summary>
    /// <param name="pRule">Rule id.</param>
    [Test]
    [TestCase('CookieSecure', 'cookie-not-secure')]
    [TestCase('CookieHttpOnly', 'cookie-not-httponly')]
    [TestCase('Cors', 'cors-allow-any-origin')]
    [TestCase('ServerHeader', 'server-header-version')]
    [TestCase('HashNoSalt', 'password-hash-no-salt')]
    [TestCase('RsaPadding', 'rsa-weak-padding')]
    [TestCase('RsaKey', 'rsa-key-too-short')]
    [TestCase('FixedIv', 'fixed-cipher-iv')]
    procedure FixtureHasBothControls(const pRule: string);
    /// <summary>The six new rules are in the catalog, category security, ON by default, with a CWE in compliance.</summary>
    /// <param name="pRule">Rule id.</param>
    [Test]
    [TestCase('CookieSecure', 'cookie-not-secure,CWE-614')]
    [TestCase('CookieHttpOnly', 'cookie-not-httponly,CWE-1004')]
    [TestCase('Cors', 'cors-allow-any-origin,CWE-942')]
    [TestCase('ServerHeader', 'server-header-version,CWE-200')]
    [TestCase('HashNoSalt', 'password-hash-no-salt,CWE-759')]
    [TestCase('RsaPadding', 'rsa-weak-padding,CWE-780')]
    procedure InCatalogOnWithCwe(const pRule, pCwe: string);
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
  FIXTURE_DIR = 'tests\lint\sonar4\';
  FIRE_MARK = '{FIRE}';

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

procedure TDLTV169Sonar4RulesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('sonar4');
  FRules:= TDLPaths.Repo('rules');
  FCat:= ParseAt(TDLEngine.Run(['rules', '--json', '--rules-dir', FRules], FWork).StdOut, '{') as TJSONObject;
end;

procedure TDLTV169Sonar4RulesTest.TearDownFixture;
begin
  FCat.Free;
  TDLWorkDir.Drop(FWork);
end;

/// <summary>The sorted start lines of one rule's findings in its fixture, comma-joined.</summary>
function TDLTV169Sonar4RulesTest.FindLines(const pRule: string): string;
begin
  var Lines: TList<Integer>:= TList<Integer>.Create;
  try
    var Doc: TJSONArray:= ParseAt(TDLEngine.Run(['lint', '--json', '--rules-dir', FRules,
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

// positive-control: cookie-not-secure
// positive-control: cookie-not-httponly
// positive-control: cors-allow-any-origin
// positive-control: server-header-version
// positive-control: password-hash-no-salt
// positive-control: rsa-weak-padding
procedure TDLTV169Sonar4RulesTest.FiresOnMarkedLinesOnly(const pRule: string);
begin
  Assert.AreEqual(FireLines(pRule), FindLines(pRule), pRule + ': finding lines vs {FIRE} lines');
end;

procedure TDLTV169Sonar4RulesTest.FixtureHasBothControls(const pRule: string);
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

procedure TDLTV169Sonar4RulesTest.InCatalogOnWithCwe(const pRule, pCwe: string);
begin
  Assert.IsNotNull(FCat, 'rules --json parsed');
  var Hit: TJSONObject:= nil;
  for var R: TJSONValue in (FCat.GetValue('rules') as TJSONArray) do
    if (R as TJSONObject).GetValue<string>('id') = pRule then
      Hit:= R as TJSONObject;
  Assert.IsNotNull(Hit, pRule + ' is in rules --json');
  Assert.AreEqual('security', Hit.GetValue<string>('category'), 'category');
  Assert.IsTrue(Hit.GetValue<Boolean>('default_enabled'), 'ON by default');
  Assert.IsTrue(Hit.GetValue('compliance').ToJSON.Contains(pCwe), 'compliance names ' + pCwe + ': ' +
    Hit.GetValue('compliance').ToJSON);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV169Sonar4RulesTest);

end.
