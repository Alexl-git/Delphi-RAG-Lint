unit DLT.V270optsave.OptionsPages;

/// <summary>2.7 OPTSAVE27: the Lint rules page and the Linter page of Tools > Options, built from the product units and driven
/// without a window: a save never replaces a settings file the page did not read, a file of another project, a file somebody
/// changed since, or one with a typing error; it says so and the edits stay.</summary>
/// <remarks>fixtures\OptionsPagesHarness.dpr holds the cases. It needs private parts of the two page units, so it is compiled
/// against copies whose private sections are public. Category v270optsave.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Builds the harness once and judges its answer.</summary>
  [TestFixture]
  [Category('v270optsave')]
  TDLV270OptionsPagesTest = class
  strict private
    FBuild : string;
    FBuilt : Boolean;
    FOutput: string;
    FExit  : Cardinal;
  public
    /// <summary>Builds and runs the harness.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>The page units and the harness compile for Win64.</summary>
    [Test] procedure HarnessBuilds;
    /// <summary>Every case passes, and none was left out.</summary>
    [Test] procedure EveryCasePasses;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.Temp,
  DLT.T4e.Dcc,
  DLT.T4e9.Common;

const
  FIXTURES   = 'tests\dltester\areas\v270optsave\fixtures';
  CATALOG    = 'tests\autotest\fixtures\plugui\rules-sample.json';
  PLUGIN_SRC = 'src\delphi-plugin';
  HARNESS    = 'OptionsPagesHarness';
  CASES      = 70;
  TAIL_LINES = 15;
  RUN_MS     = 180000;
  PAGES: array[0..1] of string = ('DragLint.Plugin.LintOptionsFrame', 'DragLint.Plugin.OptionsFrames');

procedure TDLV270OptionsPagesTest.SetupFixture;
begin
  FBuilt:= False;
  if not TT4eDcc.Available then Exit;
  var Work: string:= TDLTemp.NewTestDir('V270optsave', 'OptionsPages');
  var Pub: string:= TPath.Combine(Work, 'pub');
  var OutDir: string:= TPath.Combine(Work, 'h');
  var Projects: string:= TPath.Combine(Work, 'projects');
  for var Dir: string in [Pub, OutDir, Projects] do TDirectory.CreateDirectory(Dir);
  var Plug: string:= TDLPaths.Repo(PLUGIN_SRC);
  var PrivatePart: TRegEx:= TRegEx.Create('(?m)^  private\r?$');
  for var Page: string in PAGES do
    TFile.WriteAllText(TPath.Combine(Pub, Page + '.pas'),
      PrivatePart.Replace(TFile.ReadAllText(TPath.Combine(Plug, Page + '.pas'), TEncoding.ANSI), '  public'), TEncoding.ASCII);
  TFile.Copy(TPath.Combine(Plug, PAGES[1] + '.dfm'), TPath.Combine(Pub, PAGES[1] + '.dfm'), True);
  var S: string:= TDLPaths.Repo('src');
  var Units: string:= Pub + ';' + Plug + ';' + TDLPaths.Repo('tests\autotest\fixtures\plugui\stub') + ';' + S + '\core;' + S + '\lint;' +
    S + '\parser;' + S + '\index;' + S + '\doc;' + S + '\config;' + S + '\project';
  var B: TDLProcResult:= TT4e9.GatedBat(OutDir, 'harness_build.bat', ['cd /d "' + TDLPaths.Repo(FIXTURES) + '"',
    'dcc64 -CC -B -NSSystem;Winapi;Vcl;Vcl.Imaging;Data -U"' + Units + '" -E"' + OutDir + '" -N0"' + OutDir + '" ' + HARNESS + '.dpr']);
  FBuild:= TT4e9.Tail(B.StdOut, TAIL_LINES);
  FBuilt:= TT4e9.BuildOk(B);
  if not FBuilt then Exit;
  var R: TDLProcResult:= TDLProcess.Run(TPath.Combine(OutDir, HARNESS + '.exe'), [TDLPaths.Repo(CATALOG), Projects], OutDir, RUN_MS);
  FOutput:= R.Both;
  FExit:= R.ExitCode;
end;

procedure TDLV270OptionsPagesTest.HarnessBuilds;
begin
  if not TT4eDcc.Available then Assert.Pass('SKIP: RAD Studio is not installed');
  Assert.IsTrue(FBuilt, FBuild);
end;

procedure TDLV270OptionsPagesTest.EveryCasePasses;
begin
  if not TT4eDcc.Available then Assert.Pass('SKIP: RAD Studio is not installed');
  var Failing: TArray<string>:= nil;
  for var Hit: TMatch in TRegEx.Matches(FOutput, '(?m)^\[FAIL\][^\r\n]*') do Failing:= Failing + [Hit.Value];
  Assert.AreEqual('', string.Join(sLineBreak, Failing));
  Assert.AreEqual(CASES, TRegEx.Matches(FOutput, '(?m)^\[PASS\]').Count, 'cases that passed; exit ' + FExit.ToString + '; ' + FOutput);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270OptionsPagesTest);

end.
