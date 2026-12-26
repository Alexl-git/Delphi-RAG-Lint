unit DLT.V290w34.Rules;

/// <summary>2.9: taint-resource-injection, the FireDAC macro and archive gaps of the taint rules, regex-created-in-loop in a pass
/// that is the last one, repeated-type-switch over fields of one name.</summary>
/// <remarks>The folder tests\lint-project\w34rules is indexed on its own (no library), then lint-all runs with an empty config. A
/// line marked HIT carries a finding of the rule, every other line of the unit carries none. Category v290w34.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines against the marks of the fixture units.</summary>
  [TestFixture]
  [Category('v290w34')]
  TDLTV290W34RulesTest = class
  strict private
    FWork: string;
    FDb  : string;
    function Lint(const pRules: string): string;
  public
    /// <summary>Indexes the fixture folder once.</summary>
    [SetupFixture]
    procedure IndexFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure DropWork;
    /// <summary>The rule reports exactly the lines that carry the mark.</summary>
    /// <param name="pUnit">Fixture unit without its extension.</param>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pMark">Text of the mark.</param>
    [Test]
    [TestCase('Resource', 'uTaintGaps,taint-resource-injection,// HIT RES')]
    [TestCase('Macro', 'uTaintGaps,taint-sql-injection,// HIT SQL')]
    [TestCase('ZipFolder', 'uTaintGaps,taint-path-traversal,// HIT PATH')]
    [TestCase('RegexLastPass', 'uLoopRegex,regex-created-in-loop,// HIT')]
    [TestCase('SwitchByType', 'uSwitchA,repeated-type-switch,// HIT')]
    [TestCase('SwitchByLabel', 'uSwitchLib,repeated-type-switch,// HIT')]
    [TestCase('OutParameterAndCache', 'uEffect,side-effect-in-short-circuit,// HIT')]
    procedure ReportsMarkedLinesOnly(const pUnit, pRule, pMark: string);
    /// <summary>The finding of taint-resource-injection names CWE-99.</summary>
    [Test]
    procedure ResourceNamesItsCwe;
    /// <summary>Without --rule taint-resource-injection reports nothing: it ships OFF.</summary>
    [Test]
    procedure ResourceIsOffByDefault;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE     = 'tests\lint-project\w34rules';
  AREA        = 'v290w34';
  RULE_RES    = 'taint-resource-injection';
  SHOWN_CHARS = 200;

/// <summary>The findings of pRule in unit pUnit of a lint-all --json answer (a bare array): line and message.</summary>
function RuleFindings(const pJson, pRule, pUnit: string): TDictionary<Integer, string>;
begin
  Result:= TDictionary<Integer, string>.Create;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, 'lint-all --json parsed: ' + pJson.Substring(0, SHOWN_CHARS));
    for var F: TJSONValue in TJSONArray(Doc) do
      if (F.GetValue<string>('rule', '') = pRule) and F.GetValue<string>('file_path', '').EndsWith('\' + pUnit + '.pas', True) then
        Result.AddOrSetValue(F.GetValue<Integer>('start_line', 0), F.GetValue<string>('message', ''));
  finally
    Doc.Free;
  end;
end;

procedure TDLTV290W34RulesTest.IndexFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  FDb:= TPath.Combine(FWork, 'm.sqlite');
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', FDb], FWork);
end;

procedure TDLTV290W34RulesTest.DropWork;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLTV290W34RulesTest.Lint(const pRules: string): string;
begin
  var Args: TArray<string>:= ['lint-all', '--db', FDb, '--library-db', 'none', '--json', '--quiet', '--config',
    TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')];
  if pRules <> '' then Args:= Args + ['--rule', pRules];
  Result:= TDLEngine.Run(Args, FWork).StdOut;
end;

// positive-control: taint-resource-injection
// positive-control: every fixture unit holds marked lines, and a unit without one fails
procedure TDLTV290W34RulesTest.ReportsMarkedLinesOnly(const pUnit, pRule, pMark: string);
begin
  var Marks: string:= '';
  var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + pUnit + '.pas'));
  for var I: Integer:= 0 to High(Text) do
    if Text[I].Contains(pMark) then Marks:= Marks + IntToStr(I + 1) + ' ';
  Assert.AreNotEqual('', Marks, 'marked lines in ' + pUnit);
  var Found: TDictionary<Integer, string>:= RuleFindings(Lint(pRule), pRule, pUnit);
  try
    var Got: string:= '';
    for var I: Integer:= 0 to High(Text) do
      if Found.ContainsKey(I + 1) then Got:= Got + IntToStr(I + 1) + ' ';
    Assert.AreEqual(Marks, Got, pRule + ': finding lines against marked lines');
  finally
    Found.Free;
  end;
end;

procedure TDLTV290W34RulesTest.ResourceNamesItsCwe;
begin
  var Found: TDictionary<Integer, string>:= RuleFindings(Lint(RULE_RES), RULE_RES, 'uTaintGaps');
  try
    Assert.IsTrue(Found.Count > 0, 'findings');
    for var Msg: string in Found.Values do Assert.Contains(Msg, 'CWE-99');
  finally
    Found.Free;
  end;
end;

procedure TDLTV290W34RulesTest.ResourceIsOffByDefault;
begin
  var Found: TDictionary<Integer, string>:= RuleFindings(Lint(''), RULE_RES, 'uTaintGaps');
  try
    Assert.AreEqual<Integer>(0, Found.Count);
  finally
    Found.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV290W34RulesTest);

end.
