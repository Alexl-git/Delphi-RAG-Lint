unit DLT.V320rules.Findings;

/// <summary>2.20 RULES320: findings that were wrong, on the units of tests\lint-project\casts320 and resolve320.</summary>
/// <remarks>A line marked // HIT rule must be reported by that rule, and no rule of the marks may report another line. The unmarked places are
/// the findings that were wrong, the marked ones the true findings beside them. Category v320rules.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines of the repaired rules.</summary>
  [TestFixture]
  [Category('v320rules')]
  TDLTV320RulesTest = class
  strict private
    FWork: string;
    function Lint(const pFolder, pRule: string): string;
  public
    /// <summary>Makes the work folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>lint-all reports the marked lines of every unit of a folder and no other.</summary>
    /// <param name="pFolder">The folder below tests\lint-project; it is copied and indexed.</param>
    /// <param name="pRule">The rule that is asked.</param>
    [Test]
    [TestCase('casts', 'casts320,unsafe-typecast-without-is')]
    [TestCase('resolve', 'resolve320,di-resolve-unregistered')]
    [TestCase('filled', 'filled320,read-never-assigned')]
    [TestCase('loops', 'loops320,cyclomatic-complexity')]
    procedure MarkedLinesOnly(const pFolder, pRule: string);
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.JSON, System.Generics.Collections, System.RegularExpressions, System.StrUtils,
  DLT.Engine, DLT.Paths, DLT.WorkDir;

const
  AREA = 'v320rules';
  FIXTURES = 'tests\lint-project\';

{ The places `file:line` of a folder whose line ends with the mark of pRule. }
function Marked(const pFolder, pRule: string): TArray<string>;
begin
  Result:= nil;
  for var Path: string in TDirectory.GetFiles(pFolder) do
  begin
    var Text: TArray<string>:= TFile.ReadAllLines(Path);
    for var I: Integer:= 0 to High(Text) do
      if MatchStr(TPath.GetExtension(Path), ['.pas', '.dpr']) and Text[I].EndsWith('// HIT ' + pRule) then
        Result:= Result + [Format('%s:%.4d', [TPath.GetFileName(Path), I + 1])];
  end;
  TArray.Sort<string>(Result);
end;

{ The places of pRule's findings in a --json answer, each once. }
function Reported(const pJson, pRule: string): TArray<string>;
begin
  Result:= nil;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson);
    for var Finding: TJSONValue in TJSONArray(Doc) do
    begin
      var Place: string:= Format('%s:%.4d', [TPath.GetFileName(Finding.GetValue<string>('file_path', '')), Finding.GetValue<Integer>('start_line', 0)]);
      if (Finding.GetValue<string>('rule', '') = pRule) and not MatchStr(Place, Result) then Result:= Result + [Place];
    end;
  finally
    Doc.Free;
  end;
  TArray.Sort<string>(Result);
end;

procedure TDLTV320RulesTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
end;

procedure TDLTV320RulesTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

{ Copies and indexes a folder of tests\lint-project and runs lint-all with one rule. }
function TDLTV320RulesTest.Lint(const pFolder, pRule: string): string;
begin
  TDirectory.Copy(TDLPaths.Repo(FIXTURES + pFolder), TPath.Combine(FWork, pFolder));
  var Db: string:= TPath.Combine(FWork, pFolder + '.sqlite');
  TDLEngine.Run(['index', TPath.Combine(FWork, pFolder), '--db', Db], FWork);
  Result:= TDLEngine.Run(['lint-all', '--quiet', '--db', Db, '--json', '--library-db', 'none', '--config', TPath.Combine(FWork, 'empty.json'), '--enable', pRule], FWork).StdOut;
end;

// positive-control: every folder has marked lines, true findings of the same rule
procedure TDLTV320RulesTest.MarkedLinesOnly(const pFolder, pRule: string);
begin
  var Marks: TArray<string>:= Marked(TDLPaths.Repo(FIXTURES + pFolder), pRule);
  Assert.IsTrue(Marks <> nil, 'the folder has marks');
  Assert.AreEqual(string.Join(sLineBreak, Marks), string.Join(sLineBreak, Reported(Lint(pFolder, pRule), pRule)));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV320RulesTest);

end.
