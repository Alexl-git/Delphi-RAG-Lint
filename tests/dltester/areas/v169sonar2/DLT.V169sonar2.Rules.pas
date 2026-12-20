unit DLT.V169sonar2.Rules;

/// <summary>1.69 SONAR-2: the three SQ-12 rules over the fixtures in tests\lint\sonar2, and the guard that every
/// catalog rule carries a Sonar-style label in rules\sonar-labels.json.</summary>
/// <remarks>
/// <para>Rule fixtures: a fixture line marked {FIRE} must produce exactly one finding of the rule; every other line
/// must produce none. The rule runs by `--rules-dir` pointing at THIS tree's rules\.</para>
/// <para>Label guard: every rule of `rules --json` has an entry whose type is security, reliability or
/// maintainability; a security entry names at least one OWASP Top 10 2021 category (A01:2021 .. A10:2021); every
/// entry names a catalog rule; keys are sorted ordinally. Category v169sonar2.</para>
/// </remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>SQ-12 rules and SQ-8 labels.</summary>
  [TestFixture]
  [Category('v169sonar2')]
  TDLTV169Sonar2Test = class
  strict private
    FWork: string;
    FRules: string;
    FCat: TJSONObject;
    FLabels: TJSONObject;
    function FindLines(const pRule, pFixture: string): string;
  public
    /// <summary>Reads the catalog and the label file once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the parsed JSON and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>empty-db-password reports exactly the marked lines.</summary>
    [Test] procedure EmptyDbPasswordFiresOnMarkedLines;
    /// <summary>process-bare-exe-name reports exactly the marked lines.</summary>
    [Test] procedure ProcessBareExeNameFiresOnMarkedLines;
    /// <summary>cleartext-protocol reports exactly the marked lines.</summary>
    [Test] procedure CleartextProtocolFiresOnMarkedLines;
    /// <summary>Control: the fixtures do contain marked lines, so the three tests above cannot pass vacuously.</summary>
    [Test] procedure FixturesHaveMarkedLines;
    /// <summary>Every catalog rule has a label with a valid type.</summary>
    [Test] procedure EveryRuleHasASonarLabel;
    /// <summary>Every security label names an OWASP 2021 category.</summary>
    [Test] procedure EverySecurityLabelHasOwasp;
    /// <summary>Every label entry names a catalog rule; keys are sorted ordinally.</summary>
    [Test] procedure LabelEntriesAreRulesAndSorted;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

function ParseAt(const pText, pOpen: string): TJSONValue;
begin
  var B: Integer:= pText.IndexOf(pOpen);
  if B < 0 then
    Exit(nil);
  Result:= TJSONObject.ParseJSONValue(pText.Substring(B));
end;

function CatalogHas(pCat: TJSONObject; const pId: string): Boolean;
begin
  Result:= False;
  Assert.IsNotNull(pCat, 'rules --json printed no JSON object');
  for var R: TJSONValue in (pCat.GetValue('rules') as TJSONArray) do
    if (R as TJSONObject).GetValue<string>('id') = pId then
      Exit(True);
end;

procedure TDLTV169Sonar2Test.SetupFixture;
begin
  FWork:= TDLWorkDir.New('sonar2');
  FRules:= TDLPaths.Repo('rules');
  FCat:= ParseAt(TDLEngine.Run(['rules', '--json', '--rules-dir', FRules], FWork).StdOut, '{') as TJSONObject;
  FLabels:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TPath.Combine(FRules, 'sonar-labels.json'))) as TJSONObject;
end;

procedure TDLTV169Sonar2Test.TearDownFixture;
begin
  FCat.Free;
  FLabels.Free;
  TDLWorkDir.Drop(FWork);
end;

/// <summary>The sorted start lines of one rule's findings in one fixture, comma-joined.</summary>
function TDLTV169Sonar2Test.FindLines(const pRule, pFixture: string): string;
begin
  var Lines: TList<Integer>:= TList<Integer>.Create;
  try
    var Raw: string:= TDLEngine.Run(['lint', '--json', '--rules-dir', FRules,
      TDLPaths.Repo('tests\lint\sonar2\' + pFixture + '.pas')], FWork).StdOut;
    var Doc: TJSONArray:= TDLJson.RequireArray(Raw.Substring(Max(0, Raw.IndexOf('['))), 'lint --json ' + pFixture);
    try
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

/// <summary>The line numbers of a fixture that carry the {FIRE} marker, comma-joined.</summary>
function FireLines(const pFixture: string): string;
begin
  Result:= '';
  var Src: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo('tests\lint\sonar2\' + pFixture + '.pas'));
  for var I: Integer:= 0 to High(Src) do
    if Src[I].Contains('{FIRE}') then
      Result:= Result + IntToStr(I + 1) + ',';
end;

// positive-control: empty-db-password
// positive-control: process-bare-exe-name
// positive-control: cleartext-protocol
procedure TDLTV169Sonar2Test.EmptyDbPasswordFiresOnMarkedLines;
begin
  Assert.AreEqual(FireLines('empty-db-password'), FindLines('empty-db-password', 'empty-db-password'));
end;

procedure TDLTV169Sonar2Test.ProcessBareExeNameFiresOnMarkedLines;
begin
  Assert.AreEqual(FireLines('process-bare-exe-name'), FindLines('process-bare-exe-name', 'process-bare-exe-name'));
end;

procedure TDLTV169Sonar2Test.CleartextProtocolFiresOnMarkedLines;
begin
  Assert.AreEqual(FireLines('cleartext-protocol'), FindLines('cleartext-protocol', 'cleartext-protocol'));
end;

procedure TDLTV169Sonar2Test.FixturesHaveMarkedLines;
begin
  Assert.AreNotEqual('', FireLines('empty-db-password'), 'empty-db-password fixture');
  Assert.AreNotEqual('', FireLines('process-bare-exe-name'), 'process-bare-exe-name fixture');
  Assert.AreNotEqual('', FireLines('cleartext-protocol'), 'cleartext-protocol fixture');
end;

procedure TDLTV169Sonar2Test.EveryRuleHasASonarLabel;
begin
  Assert.IsNotNull(FCat, 'rules --json parsed');
  Assert.IsNotNull(FLabels, 'sonar-labels.json parsed');
  var Bad: string:= '';
  for var R: TJSONValue in (FCat.GetValue('rules') as TJSONArray) do
  begin
    var Id: string:= (R as TJSONObject).GetValue<string>('id');
    var E: TJSONObject:= FLabels.GetValue(Id) as TJSONObject;
    if (E = nil) or (E.GetValue('type') = nil) or
       not TRegEx.IsMatch(E.GetValue('type').Value, '^(security|reliability|maintainability)$') then
      Bad:= Bad + ' ' + Id;
  end;
  Assert.AreEqual('', Bad, 'rules without a valid sonar-labels.json type:');
end;

procedure TDLTV169Sonar2Test.EverySecurityLabelHasOwasp;
begin
  var Bad: string:= '';
  var Secs: Integer:= 0;
  for var P: TJSONPair in FLabels do
  begin
    var E: TJSONObject:= P.JsonValue as TJSONObject;
    if E.GetValue<string>('type') <> 'security' then
      Continue;
    Inc(Secs);
    var O: TJSONArray:= E.GetValue('owasp') as TJSONArray;
    var Ok: Boolean:= (O <> nil) and (O.Count > 0);
    if Ok then
      for var V: TJSONValue in O do
        Ok:= Ok and TRegEx.IsMatch(V.Value, '^A(0[1-9]|10):2021$');
    if not Ok then
      Bad:= Bad + ' ' + P.JsonString.Value;
  end;
  Assert.IsTrue(Secs > 0, 'the label file has security entries');
  Assert.AreEqual('', Bad, 'security labels without a valid OWASP 2021 category:');
end;

procedure TDLTV169Sonar2Test.LabelEntriesAreRulesAndSorted;
begin
  var Extra: string:= '';
  var Prev: string:= '';
  var Sorted: Boolean:= True;
  for var P: TJSONPair in FLabels do
  begin
    var K: string:= P.JsonString.Value;
    if not CatalogHas(FCat, K) then
      Extra:= Extra + ' ' + K;
    if (Prev <> '') and (CompareStr(Prev, K) >= 0) then
      Sorted:= False;
    Prev:= K;
  end;
  Assert.AreEqual('', Extra, 'label entries that name no catalog rule:');
  Assert.IsTrue(Sorted, 'keys of sonar-labels.json are sorted ordinally and unique');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV169Sonar2Test);

end.
