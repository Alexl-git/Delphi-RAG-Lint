unit DLT.V318falsec.Rules;

/// <summary>2.18 FALSE318C: findings that were wrong or missing, on the units of tests\lint-project\falsetails and falsealone.</summary>
/// <remarks>A line marked // HIT rule must be reported by that rule (// HIT+1: the next line, where a comment would change the finding); no rule of the marks may report another line of the unit. The unmarked places are
/// the findings that were wrong, the marked ones the true findings beside them. Category v318falsec.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines of the repaired rules.</summary>
  [TestFixture]
  [Category('v318falsec')]
  TDLTV318FalseCRulesTest = class
  strict private
    FWork: string;
    FJson: string;
    FDone: string;
    function Lint(const pArgs, pRules: TArray<string>): string;
    function LintFolder(const pFolder: string): string;
  public
    /// <summary>Copies and indexes the units once and runs lint-all with every rule that a mark names.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>lint-all reports the marked lines of the unit and no other.</summary>
    /// <param name="pUnit">The unit; its head says what it holds.</param>
    /// <param name="pRule">The rule that is asked.</param>
    [Test]
    [TestCase('double-free', 'uTwice,double-free')]
    [TestCase('thread', 'uReader,thread-not-waited-for')]
    [TestCase('cast', 'uGuard,unsafe-typecast-without-is')]
    [TestCase('made', 'uMade,unsafe-typecast-without-is')]
    [TestCase('flag', 'uReads,boolean-flag-parameter')]
    [TestCase('heir', 'uSingle,speculative-generality')]
    [TestCase('empty except', 'uEmpty,empty-except')]
    [TestCase('ring', 'uRing,interface-reference-cycle')]
    [TestCase('attribute', 'uInjected,read-never-assigned')]
    [TestCase('const own class', 'uStatus,missing-const-param')]
    [TestCase('const class elsewhere', 'uStatusUser,missing-const-param')]
    procedure MarkedLinesOnly(const pUnit, pRule: string);
    /// <summary>Two programs in one index: registrations that never run together, under two names or in two containers are no duplicates.</summary>
    [Test] procedure DuplicateRegistrations;
    /// <summary>lint of one file that no index holds reports the marked lines and no other.</summary>
    /// <param name="pFile">The file, below tests\lint-project.</param>
    /// <param name="pRule">The rule that is asked.</param>
    [Test]
    [TestCase('names', 'falsealone\uAlone.pas,unsafe-typecast-without-is')]
    [TestCase('tests', 'falsetails\uGuard.pas,unsafe-typecast-without-is')]
    [TestCase('empty except', 'falsetails\uEmpty.pas,empty-except')]
    procedure FileWithoutIndex(const pFile, pRule: string);
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.JSON, System.Generics.Collections, System.RegularExpressions, System.StrUtils,
  DLT.Engine, DLT.Paths, DLT.WorkDir;

const
  AREA = 'v318falsec';
  FIXTURES = 'tests\lint-project\';
  INDEXED = 'falsetails';
  CONTAINERS = 'falsedi';
  DUPLICATE = 'di-duplicate-registration';

{ The marks of one file as `line rule`, sorted; pRule '' = of every rule. }
function MarksOf(const pFile, pRule: string): TArray<string>;
begin
  Result:= nil;
  var Text: TArray<string>:= TFile.ReadAllLines(pFile);
  var Marker: TRegEx:= TRegEx.Create('// HIT(\+1)? ([\w\-]+)$');
  for var I: Integer:= 0 to High(Text) do
  begin
    var Mark: TMatch:= Marker.Match(Text[I]);
    if not Mark.Success or ((pRule <> '') and (Mark.Groups[2].Value <> pRule)) then Continue;
    Result:= Result + [Format('%.4d %s', [I + 1 + Ord(Mark.Groups[1].Value <> ''), Mark.Groups[2].Value])];
  end;
  TArray.Sort<string>(Result);
end;

{ The findings of pRule in the unit pName of a --json answer, in the form of MarksOf, each once. }
function FindingsIn(const pJson, pName, pRule: string): TArray<string>;
begin
  Result:= nil;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson);
    for var Finding: TJSONValue in TJSONArray(Doc) do
    begin
      if (Finding.GetValue<string>('rule', '') <> pRule) or not SameText(TPath.GetFileName(Finding.GetValue<string>('file_path', '')), pName) then Continue;
      var Line: string:= Format('%.4d %s', [Finding.GetValue<Integer>('start_line', 0), pRule]);
      if not MatchStr(Line, Result) then Result:= Result + [Line];
    end;
  finally
    Doc.Free;
  end;
  TArray.Sort<string>(Result);
end;

function TDLTV318FalseCRulesTest.Lint(const pArgs, pRules: TArray<string>): string;
begin
  Result:= TDLEngine.Run(pArgs + ['--json', '--library-db', 'none', '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules'),
    '--enable', string.Join(',', pRules)], FWork).StdOut;
end;

{ Copies and indexes a folder of tests\lint-project and runs lint-all with every rule that a mark in it names. }
function TDLTV318FalseCRulesTest.LintFolder(const pFolder: string): string;
begin
  var Source: string:= TDLPaths.Repo(FIXTURES + pFolder);
  TDirectory.Copy(Source, TPath.Combine(FWork, pFolder));
  var Db: string:= TPath.Combine(FWork, pFolder + '.sqlite');
  FDone:= TDLEngine.Run(['index', TPath.Combine(FWork, pFolder), '--db', Db], FWork).StdOut;
  var Rules: TArray<string>:= nil;
  for var Path: string in TDirectory.GetFiles(Source, '*.pas') do
    for var Mark: string in MarksOf(Path, '') do
      if not MatchStr(Mark.Split([' '])[1], Rules) then Rules:= Rules + [Mark.Split([' '])[1]];
  Result:= Lint(['lint-all', '--quiet', '--db', Db], Rules);
end;

procedure TDLTV318FalseCRulesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  FJson:= LintFolder(INDEXED);
end;
procedure TDLTV318FalseCRulesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

// positive-control: every unit has marked lines, true findings of the same rule
procedure TDLTV318FalseCRulesTest.MarkedLinesOnly(const pUnit, pRule: string);
begin
  var Marks: TArray<string>:= MarksOf(TDLPaths.Repo(FIXTURES + INDEXED + '\' + pUnit + '.pas'), pRule);
  Assert.IsTrue(Marks <> nil, 'the unit has marks');
  Assert.AreEqual(string.Join(sLineBreak, Marks), string.Join(sLineBreak, FindingsIn(FJson, pUnit + '.pas', pRule)), FDone);
end;

// positive-control: uNames and uThird have a marked line each
procedure TDLTV318FalseCRulesTest.DuplicateRegistrations;
begin
  var Json: string:= LintFolder(CONTAINERS);
  for var Path: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURES + CONTAINERS), '*.pas') do
    Assert.AreEqual(string.Join(sLineBreak, MarksOf(Path, DUPLICATE)), string.Join(sLineBreak, FindingsIn(Json, TPath.GetFileName(Path), DUPLICATE)), Path);
end;

// positive-control: every file has marked lines
procedure TDLTV318FalseCRulesTest.FileWithoutIndex(const pFile, pRule: string);
begin
  var Folder: string:= TPath.Combine(FWork, 'alone');
  TDirectory.CreateDirectory(Folder);
  var Path: string:= TPath.Combine(Folder, TPath.GetFileName(pFile));
  TFile.Copy(TDLPaths.Repo(FIXTURES + pFile), Path, True);
  var Marks: TArray<string>:= MarksOf(Path, pRule);
  Assert.IsTrue(Marks <> nil, 'the file has marks');
  Assert.AreEqual(string.Join(sLineBreak, Marks), string.Join(sLineBreak, FindingsIn(Lint(['lint', Path], [pRule]), TPath.GetFileName(Path), pRule)));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV318FalseCRulesTest);

end.