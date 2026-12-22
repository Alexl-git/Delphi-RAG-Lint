unit DLT.V230pwdlit23.Rules;

/// <summary>2.3 PWDLIT23: credential-compared-to-literal over tests\fixtures\v230\pwdlit23\PwdLit.pas.</summary>
/// <remarks>
/// <para>A fixture line marked "// FIRE" must produce exactly one finding of the rule (positive control); every other
/// line produces none (negative control: compare with '', a hash call, a name without a credential word, PasswordChar,
/// Spin / Mapping that only contain "pin"). The rule runs by `--rules-dir` pointing at THIS tree's rules\ and is named
/// by `--enable`. Category v230pwdlit23.</para>
/// </remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>The fixture, line by line, plus the catalog and label rows of the new rule.</summary>
  [TestFixture]
  [Category('v230pwdlit23')]
  TDLTV230PwdLit23RulesTest = class
  strict private
    FWork: string;
    FRules: string;
    function FindLines: string;
  public
    /// <summary>Makes the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The rule reports exactly the // FIRE lines of its fixture and nothing on the near-miss lines.</summary>
    [Test] procedure FiresOnMarkedLinesOnly;
    /// <summary>Control: the fixture has marked AND unmarked code lines, so the test above can fail both ways.</summary>
    [Test] procedure FixtureHasBothControls;
    /// <summary>The rule is in rules --json, category security, OFF by default (controller ruling: no 20-site TP sample).</summary>
    [Test] procedure InCatalogSecurityOff;
    /// <summary>The label rows (sonar-labels.json, compliance.json) carry the rule.</summary>
    [Test] procedure HasLabelRows;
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
  FIXTURE = 'tests\fixtures\v230\pwdlit23\PwdLit.pas';
  FIRE_MARK = '// FIRE';
  RULE_ID = 'credential-compared-to-literal';

function ParseAt(const pText, pOpen: string): TJSONValue;
begin
  var B: Integer:= pText.IndexOf(pOpen);
  if B < 0 then
    Exit(nil);
  Result:= TJSONObject.ParseJSONValue(pText.Substring(B));
end;

procedure TDLTV230PwdLit23RulesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('pwdlit23');
  FRules:= TDLPaths.Repo('rules');
end;

procedure TDLTV230PwdLit23RulesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

/// <summary>The sorted start lines of the rule's findings in the fixture, comma-joined.</summary>
function TDLTV230PwdLit23RulesTest.FindLines: string;
begin
  var Lines: TList<Integer>:= TList<Integer>.Create;
  try
    var Doc: TJSONArray:= ParseAt(TDLEngine.Run(['lint', '--json', '--rules-dir', FRules, '--enable', RULE_ID,
      TDLPaths.Repo(FIXTURE)], FWork).StdOut, '[') as TJSONArray;
    try
      if Doc <> nil then
        for var F: TJSONValue in Doc do
          if (F as TJSONObject).GetValue<string>('rule') = RULE_ID then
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

// positive-control: credential-compared-to-literal
procedure TDLTV230PwdLit23RulesTest.FiresOnMarkedLinesOnly;
begin
  var Expect: string:= '';
  var Src: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE));
  for var I: Integer:= 0 to High(Src) do
    if Src[I].Contains(FIRE_MARK) then
      Expect:= Expect + IntToStr(I + 1) + ',';
  Assert.AreNotEqual('', Expect, 'fixture has FIRE lines');
  Assert.AreEqual(Expect, FindLines, RULE_ID + ': finding lines vs FIRE lines');
end;

procedure TDLTV230PwdLit23RulesTest.FixtureHasBothControls;
begin
  var Fire: Integer:= 0;
  var Quiet: Integer:= 0;
  for var S: string in TFile.ReadAllLines(TDLPaths.Repo(FIXTURE)) do
    if S.Contains(FIRE_MARK) then
      Inc(Fire)
    else if S.Trim <> '' then
      Inc(Quiet);
  Assert.IsTrue(Fire > 0, 'FIRE lines (positive control)');
  Assert.IsTrue(Quiet > Fire, 'unmarked code lines (negative control)');
end;

procedure TDLTV230PwdLit23RulesTest.InCatalogSecurityOff;
begin
  var Cat: TJSONObject:= ParseAt(TDLEngine.Run(['rules', '--json', '--rules-dir', FRules], FWork).StdOut, '{') as TJSONObject;
  try
    Assert.IsNotNull(Cat, 'rules --json parsed');
    var Hit: TJSONObject:= nil;
    for var R: TJSONValue in (Cat.GetValue('rules') as TJSONArray) do
      if (R as TJSONObject).GetValue<string>('id') = RULE_ID then
        Hit:= R as TJSONObject;
    Assert.IsNotNull(Hit, RULE_ID + ' is in rules --json');
    Assert.AreEqual('security', Hit.GetValue<string>('category'), 'category');
    Assert.IsFalse(Hit.GetValue<Boolean>('default_enabled'), 'OFF by default');
  finally
    Cat.Free;
  end;
end;

procedure TDLTV230PwdLit23RulesTest.HasLabelRows;
begin
  for var F: string in ['rules\sonar-labels.json', 'rules\compliance.json'] do
  begin
    var J: TJSONObject:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TDLPaths.Repo(F))) as TJSONObject;
    try
      Assert.IsNotNull(J, F + ' parsed');
      Assert.IsNotNull(J.GetValue(RULE_ID), RULE_ID + ' has a row in ' + F);
    finally
      J.Free;
    end;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV230PwdLit23RulesTest);

end.
