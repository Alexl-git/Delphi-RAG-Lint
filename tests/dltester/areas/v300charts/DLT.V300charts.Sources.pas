unit DLT.V300charts.Sources;

/// <summary>The sources of the charts and their wiki pages: no fixed text about one project, and the default of --cap that a
/// page names is the one the question registers.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v300charts')]
  TDLV300chartsSourcesTest = class
  strict private
    class function CodeOf(const pFile: string): string; static;
  public
    [Test]
    procedure NoTextNamesOneProject;
    [Test]
    procedure WikiNamesTheRegisteredDefault;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  DLT.Paths;

{ The text without comments: what a comment says is not shown to anybody. }
class function TDLV300chartsSourcesTest.CodeOf(const pFile: string): string;
begin
  Result:= TRegEx.Replace(TFile.ReadAllText(pFile, TEncoding.ANSI), '(?s)(''(?:[^''\r\n]|'''')*'')|//[^\r\n]*|\{.*?\}|\(\*.*?\*\)', '$1');
end;

procedure TDLV300chartsSourcesTest.NoTextNamesOneProject;
const
  FOREIGN = '''[^''\r\n]*(\b20\d\d-\d\d-\d\d\b|live tables|on CLIENT\b|charts\\scratch|C:\\Projects|\bORM3\b|Micronite)[^''\r\n]*''';
begin
  Assert.IsTrue(TRegEx.IsMatch('Note:= ''5 live tables are not in the scripts (2026-09-23)'';', FOREIGN), 'the check finds nothing');
  var Seen: Integer:= 0;
  for var Folder: string in TArray<string>.Create('src\charts', 'src\report') do
    for var FileName: string in TDirectory.GetFiles(TDLPaths.Repo(Folder), '*.pas') do
    begin
      Inc(Seen);
      var Hit: TMatch:= TRegEx.Match(CodeOf(FileName), FOREIGN); // dl:ok regex-created-in-loop@0584 -- a test, few passes
      Assert.IsFalse(Hit.Success, ExtractFileName(FileName) + ': ' + Hit.Value);
    end;
  Assert.IsTrue(Seen > 50, 'too few sources read');
end;

procedure TDLV300chartsSourcesTest.WikiNamesTheRegisteredDefault;
begin
  var Checked: Integer:= 0;
  for var FileName: string in TDirectory.GetFiles(TDLPaths.Repo('src\charts'), 'DRagLint.Charts.Q.*.pas') do
  begin
    var Source: string:= CodeOf(FileName);
    var Own: TMatch:= TRegEx.Match(Source, 'RegisterChartQuestion\((\w+), \w+, DEFAULT_CAP\)'); // dl:ok regex-created-in-loop@b778 -- a test, few passes
    if not Own.Success then Continue;
    var Id: string:= TRegEx.Match(Source, '\b' + Own.Groups[1].Value + '\s*=\s*''([\w-]+)''').Groups[1].Value;
    var Number: string:= TRegEx.Match(Source, 'DEFAULT_CAP = (\d+)').Groups[1].Value; // dl:ok regex-created-in-loop@f49a -- a test, few passes
    var Page: string:= TDLPaths.Repo(if Id = 'datamodule-map' then 'docs\wiki\datamodule-report.md' else 'docs\wiki\ask-' + Id + '.md');
    Assert.IsTrue(TFile.Exists(Page), Id + ' has no page');
    Assert.IsTrue(TRegEx.IsMatch(TFile.ReadAllText(Page, TEncoding.UTF8), '--cap[^\r\n]*\(default ' + Number + '\b'), Id + ': the page does not say "--cap ... (default ' + Number + ')"');
    Inc(Checked);
  end;
  Assert.IsTrue(Checked >= 15, 'questions checked: ' + IntToStr(Checked));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV300chartsSourcesTest);

end.
