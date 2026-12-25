unit DLT.V280idedpi28.Windows;

/// <summary>Size, place and colours of the windows that are built in code (IDEDPI28, 2.8). In the plugin: Completion, Hover, Signature,
/// the dock panels and the Lint Rules page. In the separate programs: the rules editor and its dialogs, the field repository, project
/// setup and the question of DL Console.</summary>
/// <remarks>WindowFitHarness.dpr lays every window out at 96, 120, 144 and 192 dpi, moves the dock panels from each resolution to each
/// other, and measures each text against its control. ToolFitHarness.dpr does the same with the windows of the programs. They run without RAD Studio, on a desktop of its own. Category v280idedpi28.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>No text is cut, no control covers another, and a pop-up stays on the monitor of its editor.</summary>
  [TestFixture]
  [Category('v280idedpi28')]
  TDLV280Idedpi28WindowsTest = class
  strict private
  type
    TRun = record
      Built : Boolean;
      Build : string;
      Output: string;
      Code  : Integer;
    end;
  var
    FPlugin: TRun;
    FTools : TRun;
    FToolsDark: TRun;
    function BuildAndRun(const pHarness, pWork, pUnits, pOptions, pArg: string): TRun;
    procedure RunHarness(const pHarness, pWork, pArg: string; var pRun: TRun);
    procedure CheckRun(const pRun: TRun; pCases: Integer);
  public
    /// <summary>Compiles the two harnesses once and runs them.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>The windows and the harnesses compile for Win64.</summary>
    [Test] procedure HarnessBuilds;
    /// <summary>Every case of the plugin windows passes, and none was left out.</summary>
    [Test] procedure EveryWindowFits;
    /// <summary>The same for the windows of the separate programs; each starts at the resolution of its monitor.</summary>
    /// <param name="pDark">False: Segoe UI 9 in light colours; True: Verdana 11 in dark colours. Each is a run of its own: both
    /// together need nearly the time limit of one run.</param>
    [Test]
    [TestCase('light', 'False')]
    [TestCase('dark', 'True')]
    procedure EveryToolWindowFits(pDark: Boolean);
    /// <summary>Each program with such windows tells Windows that it scales itself; else Windows stretches its picture.</summary>
    [Test] procedure EveryToolScalesItself;
    /// <summary>A pop-up lies in the work area of its monitor, also left of or above the main one; a too large one is made smaller.</summary>
    /// <param name="pAt">The wanted place and size: left, top, width, height.</param>
    /// <param name="pArea">The work area: left, top, right, bottom.</param>
    /// <param name="pWanted">The expected rectangle: left, top, right, bottom.</param>
    [Test]
    [TestCase('main monitor, free', '100 100 300 200,0 0 1920 1040,100 100 400 300')]
    [TestCase('main monitor, bottom right corner', '1900 1030 300 200,0 0 1920 1040,1620 840 1920 1040')]
    [TestCase('left monitor, free', '-1500 100 300 200,-1920 0 0 1040,-1500 100 -1200 300')]
    [TestCase('left monitor, at its right edge', '-5 100 300 200,-1920 0 0 1040,-300 100 0 300')]
    [TestCase('left monitor, left of its edge', '-2000 100 300 200,-1920 0 0 1040,-1920 100 -1620 300')]
    [TestCase('monitor above, at its bottom', '100 -10 300 200,0 -1080 1920 -40,100 -240 400 -40')]
    [TestCase('larger than the monitor', '-1000 500 3000 2000,-1920 0 0 1040,-1920 0 0 1040')]
    procedure PopupStaysOnItsMonitor(const pAt, pArea, pWanted: string);
    /// <summary>No unit of the plugin or of a program creates a window without a resolution or uses the work area of the main monitor.</summary>
    [Test] procedure NoWindowSkipsTheHelper;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  System.IOUtils,
  System.RegularExpressions,
  DragLint.Plugin.WindowFit,
  DLT.Paths,
  DLT.Process,
  DLT.Temp,
  DLT.T4e.Dcc,
  DLT.T4e9.Common;

const
  FIXTURES   = 'tests\dltester\areas\v280idedpi28\fixtures';
  CATALOG    = 'tests\autotest\fixtures\plugui\rules-sample.json';
  PLUGIN_SRC = 'src\delphi-plugin';
  PAGE       = 'DragLint.Plugin.LintOptionsFrame.pas';
  TOOLS_SRC  = 'src\tools';
  HARNESS    = 'WindowFitHarness';
  CASES      = 122;
  TOOL_HARNESS = 'ToolFitHarness';
  { the harness takes the look from the name of its folder; the cases are those of one look }
  LIGHT      = 'light';
  DARK       = 'dark';
  TOOL_CASES = 224;
  TAIL_LINES = 15;
  RUN_MS     = 300000;

procedure TDLV280Idedpi28WindowsTest.SetupFixture;
begin
  if not TT4eDcc.Available then Exit;
  var Work: string:= TDLTemp.NewTestDir('V280idedpi28', 'Windows');
  var Pub: string:= TPath.Combine(Work, 'pub');
  TDirectory.CreateDirectory(Pub);
  var Plug: string:= TDLPaths.Repo(PLUGIN_SRC);
  { the harness fills the page without an engine, so it needs the private parts }
  TFile.WriteAllText(TPath.Combine(Pub, PAGE),
    TRegEx.Replace(TFile.ReadAllText(TPath.Combine(Plug, PAGE), TEncoding.ANSI), '(?m)^  private\r?$', '  public'), TEncoding.ASCII);
  var Units: string:= Plug;
  for var Dir: string in TDirectory.GetDirectories(TDLPaths.Repo('src'), '*', TSearchOption.soAllDirectories) do
    if not SameText(Dir, Plug) and not Dir.Contains('\src\tools') and (Length(TDirectory.GetFiles(Dir, '*.pas')) > 0) then
      Units:= Units + ';' + Dir;
  FPlugin:= BuildAndRun(HARNESS, TPath.Combine(Work, 'h'), Pub + ';' + Units, '-LUdesignide ', TDLPaths.Repo(CATALOG));
  var Tools: string:= TDLPaths.Repo(TOOLS_SRC) + '\';
  var Books: string:= TPath.Combine(Work, 'books');
  TDirectory.CreateDirectory(TPath.Combine(Books, LIGHT));
  TDirectory.CreateDirectory(TPath.Combine(Books, DARK));
  FTools:= BuildAndRun(TOOL_HARNESS, TPath.Combine(Work, 't'),
    Tools + 'convrules-editor;' + Tools + 'field-repo;' + Tools + 'project-setup;' + Tools + 'dl-console;' + Units, '', TPath.Combine(Books, LIGHT));
  FToolsDark:= FTools;
  if FTools.Built then RunHarness(TOOL_HARNESS, TPath.Combine(Work, 't'), TPath.Combine(Books, DARK), FToolsDark);
end;

function TDLV280Idedpi28WindowsTest.BuildAndRun(const pHarness, pWork, pUnits, pOptions, pArg: string): TRun;
begin
  Result:= Default(TRun);
  TDirectory.CreateDirectory(pWork);
  var B: TDLProcResult:= TT4e9.GatedBat(pWork, 'harness_build.bat', ['cd /d "' + TDLPaths.Repo(FIXTURES) + '"',
    'dcc64 -Q -B -DDRAGLINT_TEST_REGROOT ' + pOptions + '-NSSystem;Winapi;System.Win;Vcl;Vcl.Imaging;Data;FireDAC -U"' + pUnits + '" -E"' +
    pWork + '" -N0"' + pWork + '" ' + pHarness + '.dpr']);
  Result.Build:= TT4e9.Tail(B.StdOut, TAIL_LINES);
  Result.Built:= TT4e9.BuildOk(B);
  if Result.Built then RunHarness(pHarness, pWork, pArg, Result);
end;

procedure TDLV280Idedpi28WindowsTest.RunHarness(const pHarness, pWork, pArg: string; var pRun: TRun);
begin
  var R: TDLProcResult:= TDLProcess.Run(TPath.Combine(pWork, pHarness + '.exe'), [pArg], pWork, RUN_MS);
  pRun.Output:= R.Both;
  pRun.Code:= R.ExitCode;
end;

procedure TDLV280Idedpi28WindowsTest.HarnessBuilds;
begin
  if not TT4eDcc.Available then Assert.Pass('SKIP: RAD Studio is not installed');
  Assert.IsTrue(FPlugin.Built, FPlugin.Build);
  Assert.IsTrue(FTools.Built, FTools.Build);
end;

procedure TDLV280Idedpi28WindowsTest.CheckRun(const pRun: TRun; pCases: Integer);
begin
  if not TT4eDcc.Available then Assert.Pass('SKIP: RAD Studio is not installed');
  var Failing: string:= '';
  for var Hit: TMatch in TRegEx.Matches(pRun.Output, '(?m)^\[FAIL\][^\r\n]*(\r?\n    [^\r\n]*)*') do Failing:= Failing + Hit.Value + sLineBreak;
  Assert.AreEqual('', Failing);
  Assert.AreEqual(pCases, TRegEx.Matches(pRun.Output, '(?m)^\[PASS\]').Count, 'cases that passed; exit ' + pRun.Code.ToString + '; ' + pRun.Output);
end;

procedure TDLV280Idedpi28WindowsTest.EveryWindowFits;
begin
  CheckRun(FPlugin, CASES);
end;

procedure TDLV280Idedpi28WindowsTest.EveryToolWindowFits(pDark: Boolean);
begin
  CheckRun(if pDark then FToolsDark else FTools, TOOL_CASES);
end;

procedure TDLV280Idedpi28WindowsTest.EveryToolScalesItself;
const
  { program and the compiled resource with its manifest }
  PROGRAMS: array[0..5, 0..1] of string = (
    ('convrules-editor\ConvRulesEditor.dpr', '..\..\common\DRagLint.UI.Dpi.res'),
    ('field-repo\dl-field-repo.dpr', '..\..\common\DRagLint.UI.Dpi.res'),
    ('field-repo\dl-field-repo-std.dpr', '..\..\common\DRagLint.UI.Dpi.res'),
    ('view-host\drag-lint-view.dpr', '..\..\common\DRagLint.UI.Dpi.res'),
    ('project-setup\dl-project-setup.dpr', 'dl-project-setup.res'),
    ('dl-console\dl-console.dpr', 'dl-console-app.res'));
begin
  for var I: Integer:= Low(PROGRAMS) to High(PROGRAMS) do
  begin
    var Path: string:= TPath.Combine(TDLPaths.Repo(TOOLS_SRC), PROGRAMS[I, 0]);
    Assert.Contains(TFile.ReadAllText(Path, TEncoding.ANSI), '{$R ''' + PROGRAMS[I, 1] + '''}', PROGRAMS[I, 0]);
    var Res: string:= TPath.GetFullPath(TPath.Combine(TPath.GetDirectoryName(Path), PROGRAMS[I, 1]));
    Assert.Contains(TEncoding.ANSI.GetString(TFile.ReadAllBytes(Res)), 'PerMonitorV2', Res);
  end;
end;
procedure TDLV280Idedpi28WindowsTest.PopupStaysOnItsMonitor(const pAt, pArea, pWanted: string);

  function Numbers(const pText: string): TRect;
  begin
    var Parts: TArray<string>:= pText.Split([' ']);
    Assert.AreEqual<Integer>(4, Length(Parts), pText);
    Result:= Rect(Parts[0].ToInteger, Parts[1].ToInteger, Parts[2].ToInteger, Parts[3].ToInteger);
  end;

begin
  var At: TRect:= Numbers(pAt);
  var Got: TRect:= PopupBounds(At.TopLeft, At.Right, At.Bottom, Numbers(pArea));
  Assert.AreEqual(pWanted, Format('%d %d %d %d', [Got.Left, Got.Top, Got.Right, Got.Bottom]));
end;

procedure TDLV280Idedpi28WindowsTest.NoWindowSkipsTheHelper;
begin
  var Skips: TRegEx:= TRegEx.Create('(?im)^(?!\s*(//|\{)).*?(\b(inherited |\w+Form\.)CreateNew\(|\bTForm\.Create\(|\(\s*SPI_GETWORKAREA).*$');
  Assert.AreEqual<Integer>(4, Skips.Matches('  inherited CreateNew(AOwner);'#13#10'  F:= TForm.CreateNew(nil);'#13#10'  F:= TForm.Create(nil);'#13#10 +
    '  SystemParametersInfo(SPI_GETWORKAREA, 0, @R, 0);'#13#10'  inherited CreateScaledNew(AOwner, 0);').Count, 'CONTROL');
  var Faults: string:= '';
  var Count: Integer:= 0;
  for var Path: string in TDirectory.GetFiles(TDLPaths.Repo(PLUGIN_SRC), '*.pas') +
    TDirectory.GetFiles(TDLPaths.Repo(TOOLS_SRC), '*.pas', TSearchOption.soAllDirectories) do
  begin
    Inc(Count);
    for var Hit: TMatch in Skips.Matches(TFile.ReadAllText(Path, TEncoding.ANSI)) do
      { the helper itself }
      if not Path.EndsWith('.ThemeHook.pas') then Faults:= Faults + TPath.GetFileName(Path) + ': ' + Hit.Value.Trim + sLineBreak;
  end;
  Assert.IsTrue(Count > 0, 'no unit was read');
  Assert.AreEqual('', Faults);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV280Idedpi28WindowsTest);

end.
