unit DLT.V300legacy.OptionsPage;

/// <summary>The Lint rules page of the IDE options and of the DL Console offers the built-in profiles, and its Use box names the
/// profile every run of the project takes.</summary>
/// <remarks>Category v300legacy. fixtures\LegacyPageHarness.dpr holds the cases; no window opens. An engine folder with the profiles
/// file of this repository lies beside the harness, as beside the plugin.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Builds the harness and judges its answer.</summary>
  [TestFixture]
  [Category('v300legacy')]
  TDLTV300LegacyOptionsPageTest = class
  public
    /// <summary>The harness compiles for Win64 and every case passes.</summary>
    [Test] procedure ProfileCanBeChosenAndUsed;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  System.SysUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.T4e9.Common,
  DLT.Temp;

const
  FIXTURES = 'tests\dltester\areas\v300legacy\fixtures';
  CATALOG = 'tests\autotest\fixtures\plugui\rules-sample.json';
  PROFILES = 'rules\house-profiles.json';
  PAGE = 'src\delphi-plugin\DragLint.Plugin.LintOptionsFrame.pas';
  HARNESS = 'LegacyPageHarness';
  CASES = 12;
  TAIL_LINES = 15;
  RUN_MS = 180000;

procedure TDLTV300LegacyOptionsPageTest.ProfileCanBeChosenAndUsed;
begin
  if not TT4eDcc.Available then Assert.Pass('SKIP: RAD Studio is not installed');
  var Work: string:= TDLTemp.NewTestDir('V300legacy', 'OptionsPage');
  var Pub: string:= TPath.Combine(Work, 'pub');
  var OutDir: string:= TPath.Combine(Work, 'h');
  var Engine: string:= TPath.Combine(Work, 'dll-win64');
  var Project: string:= TPath.Combine(Work, 'project');
  for var Dir: string in [Pub, OutDir, Project, TPath.Combine(Engine, 'rules')] do TDirectory.CreateDirectory(Dir);
  TFile.WriteAllText(TPath.Combine(Pub, ExtractFileName(PAGE)),
    TRegEx.Replace(TFile.ReadAllText(TDLPaths.Repo(PAGE), TEncoding.ANSI), '(?m)^  private\r?$', '  public'), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Engine, 'drag-lint.exe'), 'a file only: the page starts nothing the harness waits for');
  TFile.Copy(TDLPaths.Repo(PROFILES), TPath.Combine(Engine, PROFILES));
  var S: string:= TDLPaths.Repo('src');
  var Units: string:= Pub + ';' + S + '\delphi-plugin;' + TDLPaths.Repo('tests\autotest\fixtures\plugui\stub') + ';' + S + '\core;' + S + '\lint;' +
    S + '\parser;' + S + '\index;' + S + '\doc;' + S + '\config;' + S + '\project';
  var Build: TDLProcResult:= TT4e9.GatedBat(OutDir, 'harness_build.bat', ['cd /d "' + TDLPaths.Repo(FIXTURES) + '"',
    'dcc64 -CC -B -DDRAGLINT_TEST_REGROOT -NSSystem;Winapi;Vcl;Vcl.Imaging;Data -U"' + Units + '" -E"' + OutDir + '" -N0"' + OutDir + '" ' + HARNESS + '.dpr']);
  Assert.IsTrue(TT4e9.BuildOk(Build), TT4e9.Tail(Build.StdOut, TAIL_LINES));
  var Run: TDLProcResult:= TDLProcess.Run(TPath.Combine(OutDir, HARNESS + '.exe'), [TDLPaths.Repo(CATALOG), Project], OutDir, RUN_MS);
  Assert.AreEqual(0, TRegEx.Matches(Run.Both, '(?m)^\[FAIL\]').Count, Run.Both);
  Assert.AreEqual(CASES, TRegEx.Matches(Run.Both, '(?m)^\[PASS\]').Count, Run.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV300LegacyOptionsPageTest);

end.