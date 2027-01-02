unit DLT.V320false.Rules;

/// <summary>2.20 FALSE320: findings of default rules that were wrong, on the units of tests\lint-project\false320 and false320app.</summary>
/// <remarks>A line marked // HIT rule must be reported by that rule (// HIT+2: the line two below, where a comment would change the finding); the rule may report no other line of the file.
/// The unmarked places are the findings that were wrong, the marked ones the true findings beside them. Category v320false.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines of the repaired rules.</summary>
  [TestFixture]
  [Category('v320false')]
  TDLTV320FalseRulesTest = class
  strict private
    FWork: string;
    FJson: string;
    FDone: string;
    function LintFolder(const pFolder: string): string;
  public
    /// <summary>Copies and indexes both folders once and runs lint-all with the repaired rules.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>lint-all reports the marked lines of the file and no other.</summary>
    /// <param name="pFile">The file, below tests\lint-project; its head says what it holds.</param>
    /// <param name="pRule">The rule that is asked.</param>
    [Test]
    [TestCase('enum', 'false320\uOne.pas,unused-enum-value')]
    [TestCase('enum of the same name', 'false320\uTwo.pas,unused-enum-value')]
    [TestCase('counter step', 'false320\uCounter.pas,undocumented-check-suppression')]
    [TestCase('option block', 'false320\Options320.dpr,undocumented-check-suppression')]
    [TestCase('generated copy', 'false320\uMade320.pas,duplicate-code')]
    [TestCase('copy by hand', 'false320\uHand320.pas,duplicate-code')]
    [TestCase('form named in a property', 'false320app\uOpened.pas,unit-used-by-no-unit')]
    [TestCase('form named in a list', 'false320app\uListed.pas,unit-used-by-no-unit')]
    [TestCase('form named by its class', 'false320app\uByClass.pas,unit-used-by-no-unit')]
    [TestCase('form named in a caption', 'false320app\uLost.pas,unit-used-by-no-unit')]
    [TestCase('form named outside the program', 'false320app\uForeign.pas,unit-used-by-no-unit')]
    [TestCase('form of another program', 'false320app\uTwice.pas,unit-used-by-no-unit')]
    procedure MarkedLinesOnly(const pFile, pRule: string);
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.JSON, System.Generics.Collections, System.RegularExpressions, System.StrUtils,
  DLT.Engine, DLT.Paths, DLT.WorkDir;

const
  AREA = 'v320false';
  FIXTURES = 'tests\lint-project\';
  FOLDERS: array[0..1] of string = ('false320', 'false320app');
  RULES = 'unused-enum-value,undocumented-check-suppression,duplicate-code,unit-used-by-no-unit';

{ The marked lines of pRule in one file. }
function MarksOf(const pFile, pRule: string): string;
begin
  var Parts: TArray<string>:= nil;
  var Text: TArray<string>:= TFile.ReadAllLines(pFile);
  var Marker: TRegEx:= TRegEx.Create('// HIT(\+\d)? ([\w\-]+)$');
  for var I: Integer:= 0 to High(Text) do
  begin
    var Mark: TMatch:= Marker.Match(Text[I]);
    if Mark.Success and (Mark.Groups[2].Value = pRule) then Parts:= Parts + [(I + 1 + StrToIntDef(Mark.Groups[1].Value, 0)).ToString];
  end;
  Result:= string.Join(' ', Parts);
end;

{ The lines that pRule reports in the file whose path ends in pFile, each once, in order. }
function FindingsIn(const pJson, pFile, pRule: string): string;
begin
  var Lines: TList<Integer>:= TList<Integer>.Create;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson);
    for var Finding: TJSONValue in TJSONArray(Doc) do
    begin
      if (Finding.GetValue<string>('rule', '') <> pRule) or not EndsText('\' + pFile, Finding.GetValue<string>('file_path', '')) then Continue;
      var Line: Integer:= Finding.GetValue<Integer>('start_line', 0);
      if not Lines.Contains(Line) then Lines.Add(Line);
    end;
    Lines.Sort;
    var Parts: TArray<string>:= nil;
    for var Line: Integer in Lines do Parts:= Parts + [Line.ToString];
    Result:= string.Join(' ', Parts);
  finally
    Doc.Free;
    Lines.Free;
  end;
end;

{ Copies and indexes a folder of tests\lint-project and runs lint-all with the repaired rules. }
function TDLTV320FalseRulesTest.LintFolder(const pFolder: string): string;
begin
  var Place: string:= TPath.Combine(FWork, pFolder);
  TDirectory.Copy(TDLPaths.Repo(FIXTURES + pFolder), Place);
  FDone:= FDone + TDLEngine.Run(['index', Place, '--db', Place + '.sqlite'], FWork).StdOut;
  Result:= TDLEngine.Run(['lint-all', '--quiet', '--db', Place + '.sqlite', '--json', '--library-db', 'none', '--config', TPath.Combine(FWork, 'empty.json'),
    '--rules-dir', TDLPaths.Repo('rules'), '--enable', RULES], FWork).StdOut;
end;

procedure TDLTV320FalseRulesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  var Parts: TArray<string>:= nil;
  for var Folder: string in FOLDERS do
  begin
    var Found: string:= Trim(LintFolder(Folder));
    Parts:= Parts + [Copy(Found, 2, Length(Found) - 2)];
  end;
  FJson:= '[' + string.Join(',', Parts) + ']';
end;

procedure TDLTV320FalseRulesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

// positive-control: uOne, uCounter, uHand320, uLost and uForeign have marked lines, true findings of the same rules
procedure TDLTV320FalseRulesTest.MarkedLinesOnly(const pFile, pRule: string);
begin
  Assert.AreEqual(MarksOf(TDLPaths.Repo(FIXTURES + pFile), pRule), FindingsIn(FJson, pFile, pRule), FDone);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV320FalseRulesTest);

end.
