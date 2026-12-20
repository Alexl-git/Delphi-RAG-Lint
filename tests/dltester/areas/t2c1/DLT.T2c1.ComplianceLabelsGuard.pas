unit DLT.T2c1.ComplianceLabelsGuard;

/// <summary>Guard for the compliance labels (rules\compliance.json): every catalog rule has an entry and
/// every entry names a rule, keys sorted ordinally, id formats and no duplicates, `weak` a subset,
/// the labels read back through `rules --json`, a bogus id makes `rules --json` exit non-zero,
/// `lint --json` findings carry compliance.cwe, SARIF carries the CWE tag / taxonomy / relationship,
/// and `--profile cwe` keeps only the labelled rules.</summary>
/// <remarks>Twin of tests\autotest\run_compliance_labels_guard.ps1 (every Assert -> one test; same
/// expectations). Every call passes --rules-dir pointing at THIS tree's rules\. Category t2c1.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>run_compliance_labels_guard.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@b7aa -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2c1')]
  TDLT2cComplianceLabelsTest = class
  strict private
    FWork: string;
    FRules: string;
    FRulesExit: Integer;
    FCat: TJSONObject;
    FLabels: TJSONObject;
    function RuleOf(const pId: string): TJSONObject;
    function Cat: TJSONObject;
    function ListOf(const pObj: TJSONObject; const pKey: string): TArray<string>;
    function LintJson(const pExtra: array of string; const pFile: string): TJSONArray;
    function SarifText: string;
    function BogusExit(out pChanged: Boolean): Integer;
  public
    /// <summary>Reads the catalog and the label file once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the parsed JSON and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>1. rules --json exits 0.</summary>
    [Test] procedure RulesJsonExitsZero;
    /// <summary>2. compliance.json exists and parses.</summary>
    [Test] procedure ComplianceFileExists;
    /// <summary>3. Every catalog rule has a compliance.json entry.</summary>
    [Test] procedure EveryRuleHasAnEntry;
    /// <summary>4. Every compliance.json entry names an existing rule.</summary>
    [Test] procedure EveryEntryNamesARule;
    /// <summary>5. compliance.json keys are sorted (ordinal).</summary>
    [Test] procedure KeysSortedOrdinal;
    /// <summary>6. All ids match their format (CWE / CERT / MISRA).</summary>
    [Test] procedure IdsMatchFormat;
    /// <summary>7. No duplicate id inside a list.</summary>
    [Test] procedure NoDuplicateIds;
    /// <summary>8. weak is a subset of the entry's own ids.</summary>
    [Test] procedure WeakIsSubset;
    /// <summary>9. rules --json: every rule has a compliance object.</summary>
    [Test] procedure EveryRuleHasComplianceObject;
    /// <summary>10. hardcoded-credential carries CWE-798.</summary>
    [Test] procedure HardcodedCredentialCarriesCwe798;
    /// <summary>11. used-before-assignment carries EXP33-C.</summary>
    [Test] procedure UsedBeforeAssignmentCarriesExp33;
    /// <summary>12. type-name-prefix carries nothing.</summary>
    [Test] procedure TypeNamePrefixCarriesNothing;
    /// <summary>13. The negative-control mutation changed the copied compliance.json.</summary>
    [Test] procedure NegativeControlMutationChangedFile;
    /// <summary>14. A bogus id in a copied compliance.json makes rules --json exit non-zero.</summary>
    [Test] procedure BogusIdMakesRulesJsonFail;
    /// <summary>15. Same exe, real compliance.json: rules --json exits 0 (the control is not vacuous).</summary>
    [Test] procedure RealLabelsExitZeroControl;
    /// <summary>16. lint --json: a hardcoded-credential finding exists.</summary>
    [Test] procedure LintJsonFindingExists;
    /// <summary>17. lint --json: the hardcoded-credential finding carries compliance.cwe CWE-798.</summary>
    [Test] procedure LintJsonFindingCarriesCwe;
    /// <summary>18. lint --json: a type-name-prefix finding exists.</summary>
    [Test] procedure LintJsonUnlabelledFindingExists;
    /// <summary>19. lint --json: the type-name-prefix finding has no compliance key.</summary>
    [Test] procedure LintJsonUnlabelledHasNoComplianceKey;
    /// <summary>20. SARIF parses.</summary>
    [Test] procedure SarifParses;
    /// <summary>21. SARIF tags contain external/cwe/cwe-798.</summary>
    [Test] procedure SarifCarriesCweTag;
    /// <summary>22. SARIF taxonomies hold exactly one entry named CWE.</summary>
    [Test] procedure SarifCarriesCweTaxonomy;
    /// <summary>23. SARIF: hardcoded-credential has a relationship targeting 798.</summary>
    [Test] procedure SarifCarriesCweRelationship;
    /// <summary>24. --profile cwe on type-name-prefix.pas: 0 findings.</summary>
    [Test] procedure ProfileCweDropsUnlabelledRule;
    /// <summary>25. --profile cwe on hardcoded-credential.pas: at least one finding at warning or above.</summary>
    [Test] procedure ProfileCweKeepsLabelledRule;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  RE_CWE = '^CWE-\d+$';
  RE_CERT = '^[A-Z]{3}\d{2}-(C|CPP|J)$';
  RE_MISRA = '^MISRA-(C-2012-(R\d+\.\d+|D\d+\.\d+)|CPP-2008-\d+-\d+-\d+|CPP-2023-\d+\.\d+\.\d+)$';
  STD_KEYS: array[0..2] of string = ('cwe', 'cert', 'misra');

function HasStr(const pArr: TArray<string>; const pS: string): Boolean;
begin
  Result:= False;
  for var X: string in pArr do
    if X = pS then
      Exit(True);
end;

function IsWarnOrError(const pSev: string): Boolean;
begin
  Result:= (pSev = 'warning') or (pSev = 'error');
end;

function ParseAt(const pText, pOpen: string): TJSONValue;
begin
  var B: Integer:= pText.IndexOf(pOpen);
  if B < 0 then
    Exit(nil);
  Result:= TJSONObject.ParseJSONValue(pText.Substring(B));
end;

function TDLT2cComplianceLabelsTest.ListOf(const pObj: TJSONObject; const pKey: string): TArray<string>;
begin
  Result:= nil;
  var V: TJSONValue:= nil;
  if pObj <> nil then
    V:= pObj.GetValue(pKey);
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      Result:= Result + [E.Value];
end;

function TDLT2cComplianceLabelsTest.Cat: TJSONObject;
begin
  Assert.IsNotNull(FCat, 'rules --json printed no JSON object (exit ' + IntToStr(FRulesExit) + ')');
  Result:= FCat;
end;

function TDLT2cComplianceLabelsTest.RuleOf(const pId: string): TJSONObject;
begin
  Result:= nil;
  for var R: TJSONValue in (Cat.GetValue('rules') as TJSONArray) do
    if (R as TJSONObject).GetValue<string>('id') = pId then
      Exit(R as TJSONObject);
end;

function TDLT2cComplianceLabelsTest.LintJson(const pExtra: array of string; const pFile: string): TJSONArray;
begin
  var Args: TArray<string>:= ['lint', '--json', '--rules-dir', FRules];
  for var A: string in pExtra do
    Args:= Args + [A];
  Args:= Args + [TDLPaths.Repo('tests\lint\' + pFile)];
  Result:= ParseAt(TDLEngine.Run(Args, FWork).StdOut, '[') as TJSONArray;
end;

procedure TDLT2cComplianceLabelsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('complabels');
  FRules:= TDLPaths.Repo('rules');
  var R: TDLRunResult:= TDLEngine.Run(['rules', '--json', '--rules-dir', FRules], FWork);
  FRulesExit:= R.ExitCode;
  FCat:= ParseAt(R.StdOut, '{') as TJSONObject;
  var Path: string:= TPath.Combine(FRules, 'compliance.json');
  if TFile.Exists(Path) then
    FLabels:= TJSONObject.ParseJSONValue(TFile.ReadAllText(Path)) as TJSONObject;
end;

procedure TDLT2cComplianceLabelsTest.TearDownFixture;
begin
  FCat.Free;
  FLabels.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2cComplianceLabelsTest.RulesJsonExitsZero;
begin
  Assert.AreEqual(0, FRulesExit, 'rules --json exit code');
end;

procedure TDLT2cComplianceLabelsTest.ComplianceFileExists;
begin
  Assert.IsTrue(TFile.Exists(TPath.Combine(FRules, 'compliance.json')), 'compliance.json exists');
  Assert.IsNotNull(FLabels, 'compliance.json parses as a JSON object');
end;

procedure TDLT2cComplianceLabelsTest.EveryRuleHasAnEntry;
begin
  Assert.IsNotNull(FLabels, 'compliance.json parsed');
  Assert.IsNotNull(FCat, 'rules --json parsed');
  var Missing: string:= '';
  var Count: Integer:= 0;
  for var R: TJSONValue in (Cat.GetValue('rules') as TJSONArray) do
  begin
    var Id: string:= (R as TJSONObject).GetValue<string>('id');
    if FLabels.GetValue(Id) = nil then
    begin
      Inc(Count);
      Missing:= Missing + ' ' + Id;
    end;
  end;
  Assert.AreEqual(0, Count, 'catalog rules without a compliance.json entry:' + Missing);
end;

procedure TDLT2cComplianceLabelsTest.EveryEntryNamesARule;
begin
  Assert.IsNotNull(FLabels, 'compliance.json parsed');
  var Extra: string:= '';
  var Count: Integer:= 0;
  for var P: TJSONPair in FLabels do
    if RuleOf(P.JsonString.Value) = nil then
    begin
      Inc(Count);
      Extra:= Extra + ' ' + P.JsonString.Value;
    end;
  Assert.AreEqual(0, Count, 'compliance.json entries naming no rule:' + Extra);
end;

procedure TDLT2cComplianceLabelsTest.KeysSortedOrdinal;
begin
  Assert.IsNotNull(FLabels, 'compliance.json parsed');
  Assert.IsTrue(FLabels.Count > 0, 'compliance.json has keys');
  var Keys: TArray<string>:= nil;
  for var P: TJSONPair in FLabels do
    Keys:= Keys + [P.JsonString.Value];
  var Sorted: TArray<string>:= Copy(Keys);
  TArray.Sort<string>(Sorted, TComparer<string>.Construct(
    function(const pA, pB: string): Integer
    begin
      Result:= CompareStr(pA, pB);
    end));
  for var I: Integer:= 0 to High(Keys) do
    Assert.AreEqual(Sorted[I], Keys[I], 'key order at position ' + IntToStr(I));
end;

procedure TDLT2cComplianceLabelsTest.IdsMatchFormat;
begin
  Assert.IsNotNull(FLabels, 'compliance.json parsed');
  var Bad: Integer:= 0;
  var Res: array[0..2] of string;
  Res[0]:= RE_CWE;
  Res[1]:= RE_CERT;
  Res[2]:= RE_MISRA;
  for var P: TJSONPair in FLabels do
    for var K: Integer:= 0 to 2 do
      for var X: string in ListOf(P.JsonValue as TJSONObject, STD_KEYS[K]) do
        if not TRegEx.IsMatch(X, Res[K]) then
          Inc(Bad);
  Assert.AreEqual(0, Bad, 'ids not matching their format');
end;

procedure TDLT2cComplianceLabelsTest.NoDuplicateIds;
begin
  Assert.IsNotNull(FLabels, 'compliance.json parsed');
  var Dup: Integer:= 0;
  for var P: TJSONPair in FLabels do
    for var K: Integer:= 0 to 2 do
    begin
      var L: TArray<string>:= ListOf(P.JsonValue as TJSONObject, STD_KEYS[K]);
      var Seen: TList<string>:= TList<string>.Create;
      try
        for var X: string in L do
          if Seen.Contains(X) then
            Inc(Dup)
          else
            Seen.Add(X);
      finally
        Seen.Free;
      end;
    end;
  Assert.AreEqual(0, Dup, 'lists holding a duplicate id');
end;

procedure TDLT2cComplianceLabelsTest.WeakIsSubset;
begin
  Assert.IsNotNull(FLabels, 'compliance.json parsed');
  var Bad: Integer:= 0;
  for var P: TJSONPair in FLabels do
  begin
    var Own: TArray<string>:= nil;
    for var K: Integer:= 0 to 2 do
      Own:= Own + ListOf(P.JsonValue as TJSONObject, STD_KEYS[K]);
    for var W: string in ListOf(P.JsonValue as TJSONObject, 'weak') do
      if not HasStr(Own, W) then
        Inc(Bad);
  end;
  Assert.AreEqual(0, Bad, 'weak ids that are not the entry''s own ids');
end;

procedure TDLT2cComplianceLabelsTest.EveryRuleHasComplianceObject;
begin
  Assert.IsNotNull(FCat, 'rules --json parsed');
  var Count: Integer:= 0;
  for var R: TJSONValue in (Cat.GetValue('rules') as TJSONArray) do
    if (R as TJSONObject).GetValue('compliance') = nil then
      Inc(Count);
  Assert.AreEqual(0, Count, 'rules without a compliance object');
end;

procedure TDLT2cComplianceLabelsTest.HardcodedCredentialCarriesCwe798;
begin
  var R: TJSONObject:= RuleOf('hardcoded-credential');
  Assert.IsNotNull(R, 'rule exists');
  Assert.IsTrue(HasStr(ListOf(R.GetValue('compliance') as TJSONObject, 'cwe'), 'CWE-798'), 'carries CWE-798');
end;

procedure TDLT2cComplianceLabelsTest.UsedBeforeAssignmentCarriesExp33;
begin
  var R: TJSONObject:= RuleOf('used-before-assignment');
  Assert.IsNotNull(R, 'rule exists');
  Assert.IsTrue(HasStr(ListOf(R.GetValue('compliance') as TJSONObject, 'cert'), 'EXP33-C'), 'carries EXP33-C');
end;

procedure TDLT2cComplianceLabelsTest.TypeNamePrefixCarriesNothing;
begin
  var R: TJSONObject:= RuleOf('type-name-prefix');
  Assert.IsNotNull(R, 'rule exists');
  var C: TJSONObject:= R.GetValue('compliance') as TJSONObject;
  Assert.IsNotNull(C, 'has a compliance object');
  Assert.AreEqual(0, Integer(Length(ListOf(C, 'cwe')) + Length(ListOf(C, 'cert')) + Length(ListOf(C, 'misra'))), 'labels carried');
end;

function TDLT2cComplianceLabelsTest.BogusExit(out pChanged: Boolean): Integer;
begin
  var Tmp: string:= TPath.Combine(FWork, 'rules-copy');
  if TDirectory.Exists(Tmp) then
    TDirectory.Delete(Tmp, True);
  TDirectory.Copy(FRules, Tmp);
  var Orig: string:= TFile.ReadAllText(TPath.Combine(FRules, 'compliance.json'));
  var Bad: string:= Orig.Replace('"hardcoded-credential": {"cwe": [', '"hardcoded-credential": {"cwe": ["NOT-AN-ID", ');
  pChanged:= Orig <> Bad;
  TFile.WriteAllText(TPath.Combine(Tmp, 'compliance.json'), Bad);
  Result:= TDLEngine.Run(['rules', '--json', '--rules-dir', Tmp], FWork).ExitCode;
end;

function FindFinding(const pArr: TJSONArray; const pRule: string): TJSONObject;
begin
  Result:= nil;
  if pArr <> nil then
    for var F: TJSONValue in pArr do
      if (F as TJSONObject).GetValue<string>('rule') = pRule then
        Exit(F as TJSONObject);
end;

function TDLT2cComplianceLabelsTest.SarifText: string;
begin
  Result:= TDLEngine.Run(['lint', '--format', 'sarif', '--rules-dir', FRules,
    TDLPaths.Repo('tests\lint\hardcoded-credential.pas')], FWork).StdOut;
end;

function SarifRunZero(const pJson: TJSONObject): TJSONObject;
begin
  Result:= (pJson.GetValue('runs') as TJSONArray).Items[0] as TJSONObject;
end;

procedure TDLT2cComplianceLabelsTest.NegativeControlMutationChangedFile;
begin
  var Changed: Boolean;
  BogusExit(Changed);
  Assert.IsTrue(Changed, 'negative control mutation changed the file');
end;

procedure TDLT2cComplianceLabelsTest.BogusIdMakesRulesJsonFail;
begin
  var Changed: Boolean;
  Assert.AreNotEqual(0, BogusExit(Changed), 'bogus id in compliance.json makes rules --json exit non-zero');
end;

procedure TDLT2cComplianceLabelsTest.RealLabelsExitZeroControl;
begin
  Assert.AreEqual(0, TDLEngine.Run(['rules', '--json', '--rules-dir', FRules], FWork).ExitCode,
    'same exe, real compliance.json: exit 0 (control is not vacuous)');
end;

procedure TDLT2cComplianceLabelsTest.LintJsonFindingExists;
begin
  var A: TJSONArray:= LintJson([], 'hardcoded-credential.pas');
  try
    Assert.IsNotNull(FindFinding(A, 'hardcoded-credential'), 'hardcoded-credential finding exists');
  finally
    A.Free;
  end;
end;

procedure TDLT2cComplianceLabelsTest.LintJsonFindingCarriesCwe;
begin
  var A: TJSONArray:= LintJson([], 'hardcoded-credential.pas');
  try
    var Hit: TJSONObject:= FindFinding(A, 'hardcoded-credential');
    Assert.IsNotNull(Hit, 'hardcoded-credential finding exists');
    Assert.IsTrue(HasStr(ListOf(Hit.GetValue('compliance') as TJSONObject, 'cwe'), 'CWE-798'),
      'finding has compliance.cwe containing CWE-798');
  finally
    A.Free;
  end;
end;

procedure TDLT2cComplianceLabelsTest.LintJsonUnlabelledFindingExists;
begin
  var A: TJSONArray:= LintJson([], 'type-name-prefix.pas');
  try
    Assert.IsNotNull(FindFinding(A, 'type-name-prefix'), 'type-name-prefix finding exists');
  finally
    A.Free;
  end;
end;

procedure TDLT2cComplianceLabelsTest.LintJsonUnlabelledHasNoComplianceKey;
begin
  var A: TJSONArray:= LintJson([], 'type-name-prefix.pas');
  try
    var Hit: TJSONObject:= FindFinding(A, 'type-name-prefix');
    Assert.IsNotNull(Hit, 'type-name-prefix finding exists');
    Assert.IsNull(Hit.GetValue('compliance'), 'finding has no compliance key');
  finally
    A.Free;
  end;
end;

procedure TDLT2cComplianceLabelsTest.SarifParses;
begin
  var J: TJSONObject:= ParseAt(SarifText, '{') as TJSONObject;
  try
    Assert.IsNotNull(J, 'sarif parses');
  finally
    J.Free;
  end;
end;

procedure TDLT2cComplianceLabelsTest.SarifCarriesCweTag;
begin
  Assert.IsTrue(SarifText.Contains('"external/cwe/cwe-798"'), 'tags contain external/cwe/cwe-798');
end;

procedure TDLT2cComplianceLabelsTest.SarifCarriesCweTaxonomy;
begin
  var J: TJSONObject:= ParseAt(SarifText, '{') as TJSONObject;
  try
    Assert.IsNotNull(J, 'sarif parses');
    var Tax: TJSONArray:= SarifRunZero(J).GetValue('taxonomies') as TJSONArray;
    Assert.IsNotNull(Tax, 'taxonomies array');
    var CweCount: Integer:= 0;
    for var T: TJSONValue in Tax do
      if (T as TJSONObject).GetValue<string>('name') = 'CWE' then
        Inc(CweCount);
    Assert.AreEqual(1, CweCount, 'taxonomies entries named CWE');
  finally
    J.Free;
  end;
end;

procedure TDLT2cComplianceLabelsTest.SarifCarriesCweRelationship;
begin
  var J: TJSONObject:= ParseAt(SarifText, '{') as TJSONObject;
  try
    Assert.IsNotNull(J, 'sarif parses');
    var Rel: Integer:= 0;
    for var R: TJSONValue in ((SarifRunZero(J).GetValue('tool') as TJSONObject).GetValue('driver') as TJSONObject).GetValue('rules') as TJSONArray do
      if (R as TJSONObject).GetValue<string>('id') = 'hardcoded-credential' then
      begin
        var Rels: TJSONArray:= (R as TJSONObject).GetValue('relationships') as TJSONArray;
        if Rels <> nil then
          for var X: TJSONValue in Rels do
          begin
            var Tg: TJSONObject:= (X as TJSONObject).GetValue('target') as TJSONObject;
            if (Tg.GetValue<string>('id') = '798') and ((Tg.GetValue('toolComponent') as TJSONObject).GetValue<string>('name') = 'CWE') then
              Inc(Rel);
          end;
      end;
    Assert.IsTrue(Rel >= 1, 'hardcoded-credential has a relationship targeting 798');
  finally
    J.Free;
  end;
end;
procedure TDLT2cComplianceLabelsTest.ProfileCweDropsUnlabelledRule;
begin
  var A: TJSONArray:= LintJson(['--profile', 'cwe'], 'type-name-prefix.pas');
  try
    Assert.IsNotNull(A, 'lint --json parses');
    Assert.AreEqual(0, A.Count, '--profile cwe on type-name-prefix.pas findings');
  finally
    A.Free;
  end;
end;

procedure TDLT2cComplianceLabelsTest.ProfileCweKeepsLabelledRule;
begin
  var A: TJSONArray:= LintJson(['--profile', 'cwe'], 'hardcoded-credential.pas');
  try
    Assert.IsNotNull(A, 'lint --json parses');
    var N: Integer:= 0;
    for var F: TJSONValue in A do
      if ((F as TJSONObject).GetValue<string>('rule') = 'hardcoded-credential')
        and (IsWarnOrError((F as TJSONObject).GetValue<string>('severity'))) then
        Inc(N);
    Assert.IsTrue(N >= 1, '--profile cwe on hardcoded-credential.pas: findings at >= warning: ' + IntToStr(N));
  finally
    A.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2cComplianceLabelsTest);

end.
