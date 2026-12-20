unit DLT.V172owasp.Labels;

/// <summary>1.72 OWASP: the OWASP 2021 label of rules\sonar-labels.json is read by the engine.</summary>
/// <remarks>
/// <para>`rules --json` gains compliance.owasp (always an array); the SARIF rule tags gain external/owasp/&lt;id&gt;.
/// The lists tests print every offender: a label entry that names no catalog rule, a security rule (category
/// security) with no OWASP label, and any disagreement between the file and `rules --json`.</para>
/// <para>Positive controls: bidi-control carries A04:2021; a maintainability rule carries none. Category v172owasp.</para>
/// </remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>OWASP label surface tests.</summary>
  [TestFixture]
  [Category('v172owasp')]
  TDLTV172OwaspTest = class
  strict private
    FWork: string;
    FRules: string;
    FCat: TJSONObject;
    FLabels: TJSONObject;
    function RuleOf(const pId: string): TJSONObject;
    function OwaspOf(const pRule: TJSONObject): string;
  public
    /// <summary>Reads the catalog and the label file once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the parsed JSON and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>rules --json: a labelled security rule shows its OWASP category.</summary>
    [Test] procedure RulesJsonShowsOwasp;
    /// <summary>Control: an unlabelled rule shows an empty owasp array, so the test above is not vacuous.</summary>
    [Test] procedure RulesJsonOwaspEmptyWhenUnlabelled;
    /// <summary>The file and rules --json agree for every rule.</summary>
    [Test] procedure FileAndCatalogAgree;
    /// <summary>Lists label entries that name no catalog rule.</summary>
    [Test] procedure NoLabelWithoutRule;
    /// <summary>Lists security-category rules that have no OWASP label.</summary>
    [Test] procedure NoSecurityRuleWithoutLabel;
    /// <summary>SARIF: the rule carries the external/owasp tag.</summary>
    [Test] procedure SarifRuleTagsCarryOwasp;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

function ParseAt(const pText, pOpen: string): TJSONValue;
begin
  var B: Integer:= pText.IndexOf(pOpen);
  if B < 0 then
    Exit(nil);
  Result:= TJSONObject.ParseJSONValue(pText.Substring(B));
end;

function JoinArr(pArr: TJSONArray): string;
begin
  Result:= '';
  if pArr = nil then
    Exit;
  for var V: TJSONValue in pArr do
    Result:= Result + V.Value + ',';
end;

procedure TDLTV172OwaspTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v172owasp');
  FRules:= TDLPaths.Repo('rules');
  FCat:= ParseAt(TDLEngine.Run(['rules', '--json', '--rules-dir', FRules], FWork).StdOut, '{') as TJSONObject;
  FLabels:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TPath.Combine(FRules, 'sonar-labels.json'))) as TJSONObject;
end;

procedure TDLTV172OwaspTest.TearDownFixture;
begin
  FCat.Free;
  FLabels.Free;
  TDLWorkDir.Drop(FWork);
end;

function TDLTV172OwaspTest.RuleOf(const pId: string): TJSONObject;
begin
  Result:= nil;
  for var R: TJSONValue in (FCat.GetValue('rules') as TJSONArray) do
    if (R as TJSONObject).GetValue<string>('id') = pId then
      Exit(R as TJSONObject);
end;

/// <summary>The comma-joined compliance.owasp of one rules --json entry; 'MISSING' when the key is absent.</summary>
function TDLTV172OwaspTest.OwaspOf(const pRule: TJSONObject): string;
begin
  var C: TJSONObject:= pRule.GetValue('compliance') as TJSONObject;
  if (C = nil) or (C.GetValue('owasp') = nil) then
    Exit('MISSING');
  Result:= JoinArr(C.GetValue('owasp') as TJSONArray);
end;

// positive-control: RulesJsonOwaspEmptyWhenUnlabelled
procedure TDLTV172OwaspTest.RulesJsonShowsOwasp;
begin
  Assert.IsNotNull(FCat, 'rules --json parsed');
  Assert.IsNotNull(RuleOf('bidi-control'), 'bidi-control is in the catalog');
  Assert.AreEqual('A04:2021,', OwaspOf(RuleOf('bidi-control')));
end;

procedure TDLTV172OwaspTest.RulesJsonOwaspEmptyWhenUnlabelled;
begin
  Assert.IsNotNull(RuleOf('bare-except'), 'bare-except is in the catalog');
  Assert.AreEqual('', OwaspOf(RuleOf('bare-except')));
end;

procedure TDLTV172OwaspTest.FileAndCatalogAgree;
begin
  var Bad: string:= '';
  for var R: TJSONValue in (FCat.GetValue('rules') as TJSONArray) do
  begin
    var Id: string:= (R as TJSONObject).GetValue<string>('id');
    var E: TJSONObject:= FLabels.GetValue(Id) as TJSONObject;
    var Want: string:= '';
    if E <> nil then
      Want:= JoinArr(E.GetValue('owasp') as TJSONArray);
    if OwaspOf(R as TJSONObject) <> Want then
      Bad:= Bad + ' ' + Id;
  end;
  Assert.AreEqual('', Bad, 'rules whose rules --json compliance.owasp differs from sonar-labels.json:');
end;

procedure TDLTV172OwaspTest.NoLabelWithoutRule;
begin
  var Extra: string:= '';
  for var P: TJSONPair in FLabels do
    if RuleOf(P.JsonString.Value) = nil then
      Extra:= Extra + ' ' + P.JsonString.Value;
  Assert.AreEqual('', Extra, 'sonar-labels.json entries that name no catalog rule:');
end;

procedure TDLTV172OwaspTest.NoSecurityRuleWithoutLabel;
begin
  var Bad: string:= '';
  var Secs: Integer:= 0;
  for var R: TJSONValue in (FCat.GetValue('rules') as TJSONArray) do
    if (R as TJSONObject).GetValue<string>('category') = 'security' then
    begin
      Inc(Secs);
      if (OwaspOf(R as TJSONObject) = '') or (OwaspOf(R as TJSONObject) = 'MISSING') then
        Bad:= Bad + ' ' + (R as TJSONObject).GetValue<string>('id');
    end;
  Assert.IsTrue(Secs > 0, 'the catalog has security-category rules');
  Assert.AreEqual('', Bad, 'security-category rules without an OWASP label:');
end;

procedure TDLTV172OwaspTest.SarifRuleTagsCarryOwasp;
begin
  var Doc: TJSONObject:= ParseAt(TDLEngine.Run(['lint', '--format', 'sarif', '--rules-dir', FRules,
    TDLPaths.Repo('tests\lint\sonar2\cleartext-protocol.pas')], FWork).StdOut, '{') as TJSONObject;
  try
    Assert.IsNotNull(Doc, 'SARIF parsed');
    var Run: TJSONObject:= (Doc.GetValue('runs') as TJSONArray).Items[0] as TJSONObject;
    var Driver: TJSONObject:= (Run.GetValue('tool') as TJSONObject).GetValue('driver') as TJSONObject;
    var Rules: TJSONArray:= Driver.GetValue('rules') as TJSONArray;
    var Tags: string:= '';
    for var R: TJSONValue in Rules do
      if (R as TJSONObject).GetValue<string>('id') = 'cleartext-protocol' then
        Tags:= JoinArr(((R as TJSONObject).GetValue('properties') as TJSONObject).GetValue('tags') as TJSONArray);
    Assert.IsTrue(Tags.Contains('external/owasp/a02:2021'), 'cleartext-protocol tags: ' + Tags);
  finally
    Doc.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV172OwaspTest);

end.