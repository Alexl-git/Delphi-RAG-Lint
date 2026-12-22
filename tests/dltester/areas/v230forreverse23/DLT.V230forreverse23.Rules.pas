unit DLT.V230forreverse23.Rules;

/// <summary>2.3 FORREVERSE23: for-reversed-bounds (OFF by default) over tests\fixtures\v230\forreverse23.</summary>
/// <remarks>
/// <para>A fixture line marked "// FIRE" must produce exactly one finding of the rule (positive control); every other
/// line produces none (negative control: downto loops, 0 to Count - 1, variable bounds, equal literals). The rule runs by
/// `--rules-dir` pointing at THIS tree's rules\ and is named by `--enable`. Category v230forreverse23.</para>
/// </remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>for-reversed-bounds, fixture line by line, plus its catalog row.</summary>
  [TestFixture]
  [Category('v230forreverse23')]
  TDLTV230ForReverse23RulesTest = class
  strict private
    FWork: string;
    FRules: string;
    FCat: TJSONObject;
    function FindLines: string;
  public
    /// <summary>Reads the catalog once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the catalog and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The rule reports exactly the // FIRE lines of its fixture and nothing on the near-miss lines.</summary>
    [Test] procedure FiresOnMarkedLinesOnly;
    /// <summary>Control: the fixture has marked AND unmarked code lines, so the test above can fail both ways.</summary>
    [Test] procedure FixtureHasBothControls;
    /// <summary>for-reversed-bounds is in the catalog, category bug-patterns, OFF by default.</summary>
    [Test] procedure InCatalogOff;
    /// <summary>The rule has a row in rules\sonar-labels.json.</summary>
    [Test] procedure HasSonarLabel;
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
  FIXTURE = 'tests\fixtures\v230\forreverse23\ForReversed.pas';
  FIRE_MARK = '// FIRE';
  RULE_ID = 'for-reversed-bounds';

function ParseAt(const pText, pOpen: string): TJSONValue;
begin
  var B: Integer:= pText.IndexOf(pOpen);
  if B < 0 then
    Exit(nil);
  Result:= TJSONObject.ParseJSONValue(pText.Substring(B));
end;

/// <summary>The line numbers of the fixture that carry the FIRE marker, comma-joined.</summary>
function FireLines: string;
begin
  Result:= '';
  var Src: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE));
  for var I: Integer:= 0 to High(Src) do
    if Src[I].Contains(FIRE_MARK) then
      Result:= Result + IntToStr(I + 1) + ',';
end;

procedure TDLTV230ForReverse23RulesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('forreverse23');
  FRules:= TDLPaths.Repo('rules');
  FCat:= ParseAt(TDLEngine.Run(['rules', '--json', '--rules-dir', FRules], FWork).StdOut, '{') as TJSONObject;
end;

procedure TDLTV230ForReverse23RulesTest.TearDownFixture;
begin
  FCat.Free;
  TDLWorkDir.Drop(FWork);
end;

/// <summary>The sorted start lines of the rule's findings in the fixture, comma-joined.</summary>
function TDLTV230ForReverse23RulesTest.FindLines: string;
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

// positive-control: for-reversed-bounds
procedure TDLTV230ForReverse23RulesTest.FiresOnMarkedLinesOnly;
begin
  Assert.AreEqual(FireLines, FindLines, RULE_ID + ': finding lines vs FIRE lines');
end;

procedure TDLTV230ForReverse23RulesTest.FixtureHasBothControls;
begin
  var Src: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE));
  var Fire: Integer:= 0;
  var Quiet: Integer:= 0;
  for var S: string in Src do
    if S.Contains(FIRE_MARK) then
      Inc(Fire)
    else if S.Trim <> '' then
      Inc(Quiet);
  Assert.IsTrue(Fire >= 4, 'fixture carries the four bad shapes (positive control)');
  Assert.IsTrue(Quiet > Fire, 'fixture carries unmarked code lines (negative control)');
end;

procedure TDLTV230ForReverse23RulesTest.InCatalogOff;
begin
  Assert.IsNotNull(FCat, 'rules --json parsed');
  var Hit: TJSONObject:= nil;
  for var R: TJSONValue in (FCat.GetValue('rules') as TJSONArray) do
    if (R as TJSONObject).GetValue<string>('id') = RULE_ID then
      Hit := R as TJSONObject;
  Assert.IsNotNull(Hit, RULE_ID + ' is in rules --json');
  Assert.AreEqual('bug-patterns', Hit.GetValue<string>('category'), 'category');
  Assert.IsFalse(Hit.GetValue<Boolean>('default_enabled'), 'OFF by default');
end;

procedure TDLTV230ForReverse23RulesTest.HasSonarLabel;
begin
  var Labels: TJSONObject:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TDLPaths.Repo('rules\sonar-labels.json'))) as TJSONObject;
  try
    Assert.IsNotNull(Labels, 'sonar-labels.json parsed');
    Assert.IsNotNull(Labels.GetValue(RULE_ID), RULE_ID + ' has a sonar-labels row');
  finally
    Labels.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV230ForReverse23RulesTest);

end.
