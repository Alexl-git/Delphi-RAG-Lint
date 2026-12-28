unit DLT.V312prec.Defaults;

/// <summary>A plain run reports no rule that is OFF in the catalogue, for every rule there is.</summary>
/// <remarks>Until 2.11 a rule had to be named in a second list to be silent; three were not and reported although `rules` said OFF.
/// The other half, a rule that is ON does report, is proved by the examples (area v280examples28).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The default of every rule: the catalogue and a run agree.</summary>
  [TestFixture]
  [Category('v312prec')]
  TDLTV312DefaultsTest = class
  strict private
    FWork: string;
    FOff : TArray<string>;
    function Reported(const pArgs: TArray<string>): TArray<string>;
    function OffAmong(const pIds: TArray<string>): TArray<string>;
  public
    /// <summary>Writes the wrong version of every example of the rule collection, each into a folder of its own, and indexes them.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>For every built-in rule: OFF in the catalogue = in the list of rules whose findings a run drops.</summary>
    [Test] procedure CatalogueIsTheListOfARun;
    /// <summary>`lint` over all examples reports no rule that is OFF; with these rules switched on it reports many of them.</summary>
    [Test] procedure PlainLintReportsNoRuleThatIsOff;
    /// <summary>The same for `lint-all`.</summary>
    [Test] procedure PlainLintAllReportsNoRuleThatIsOff;
    /// <summary>A rule that is OFF reports when it is named, alone or in a list.</summary>
    [Test] procedure ANamedRuleReports;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  FeatureGen.RuleExamples,
  DRagLint.CLI.Support,
  DRagLint.Lint.RuleCatalog,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  MANY_LINT     = 60;  { rules that are OFF and have an example a run without an index reports: about 200 }
  MANY_LINT_ALL = 60;
  NAMED: array[0..2] of string = ('epsilon-too-small', 'format-specifier-invalid', 'regex-class-suspicious-range');

procedure TDLTV312DefaultsTest.SetupFixture;
begin
  TDLProcess.PlainDefaults:= True;  { the subject is a run without --enable }
  FWork:= TDLWorkDir.New('v312prec');
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  for var Example: TRuleExample in LoadRuleExamples(TDLPaths.RepoRoot) do
    for var Source: TExampleSource in ExampleSources(Example, True) do
    begin
      var Target: string:= TPath.Combine(FWork, 'src\' + Example.Rule + '\' + Source.FileName);
      TDirectory.CreateDirectory(TPath.GetDirectoryName(Target));
      TFile.WriteAllText(Target, Source.Text, TEncoding.ASCII);
    end;
  FOff:= nil;
  for var Rule: TRuleInfo in TRuleCatalog.BuildCatalog(TDLPaths.Repo('rules'), '', False) do
    if not Rule.DefaultEnabled then FOff:= FOff + [Rule.Id];
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', TPath.Combine(FWork, 'm.sqlite'), '--library-db', 'none'], FWork);
end;

procedure TDLTV312DefaultsTest.TearDownFixture;
begin
  TDLProcess.PlainDefaults:= False;
  TDLWorkDir.Drop(FWork);
end;

/// <summary>The different rules that a run with an empty configuration reports.</summary>
function TDLTV312DefaultsTest.Reported(const pArgs: TArray<string>): TArray<string>;
begin
  var Found: TDLFindings:= TDLJson.Findings(TDLEngine.Run(pArgs + ['--json', '--library-db', 'none', '--config', TPath.Combine(FWork, 'empty.json'),
    '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut);
  Assert.IsTrue(Found.Parsed, pArgs[0] + ' gave no JSON');
  Result:= nil;
  for var Item: TDLFinding in Found.Items do
    if not MatchText(Item.Rule, Result) then Result:= Result + [Item.Rule];
end;

function TDLTV312DefaultsTest.OffAmong(const pIds: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var Id: string in pIds do
    if MatchText(Id, FOff) then Result:= Result + [Id];
end;

procedure TDLTV312DefaultsTest.CatalogueIsTheListOfARun;
begin
  var Wrong: string:= '';
  var Dropped: TArray<string>:= PROJECT_RULES_OFF_BY_DEFAULT + BUILTIN_RULES_OFF_BY_DEFAULT;
  for var Rule: TRuleInfo in TRuleCatalog.BuildCatalog(TDLPaths.Repo('rules'), '', False) do
    if (Rule.Source = 'builtin') and (Rule.DefaultEnabled = MatchText(Rule.Id, Dropped)) then
      Wrong:= Wrong + ' ' + Rule.Id + (if Rule.DefaultEnabled then ' (ON)' else ' (OFF)');
  Assert.AreEqual('', Wrong, 'the catalogue says otherwise than a run does');
end;

procedure TDLTV312DefaultsTest.PlainLintReportsNoRuleThatIsOff;
begin
  var Args: TArray<string>:= ['lint', TPath.Combine(FWork, 'src')];
  Assert.AreEqual('', string.Join(' ', OffAmong(Reported(Args))));
  Assert.IsTrue(Length(OffAmong(Reported(Args + ['--enable', string.Join(',', FOff)]))) > MANY_LINT, 'control: switched on, they report');
end;

procedure TDLTV312DefaultsTest.PlainLintAllReportsNoRuleThatIsOff;
begin
  var Args: TArray<string>:= ['lint-all', '--db', TPath.Combine(FWork, 'm.sqlite'), '--no-reindex'];
  Assert.AreEqual('', string.Join(' ', OffAmong(Reported(Args))));
  Assert.IsTrue(Length(OffAmong(Reported(Args + ['--enable', string.Join(',', FOff)]))) > MANY_LINT_ALL, 'control: switched on, they report');
end;

procedure TDLTV312DefaultsTest.ANamedRuleReports;
begin
  for var Whole: Boolean:= False to True do
  begin
    var Args: TArray<string>:= ['lint', TPath.Combine(FWork, 'src')];
    if Whole then Args:= ['lint-all', '--db', TPath.Combine(FWork, 'm.sqlite'), '--no-reindex'];
    for var Id: string in NAMED do
      Assert.AreEqual(Id, string.Join(' ', Reported(Args + ['--rule', Id])), Args[0]);
    Assert.AreEqual<Integer>(Length(NAMED), Length(Reported(Args + ['--rule', string.Join(',', NAMED)])), Args[0] + ' with a list');
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312DefaultsTest);

end.