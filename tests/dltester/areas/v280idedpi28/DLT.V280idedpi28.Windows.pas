unit DLT.V280idedpi28.Windows;

/// <summary>Size, place and colours of the plugin windows that are built in code (IDEDPI28, 2.8): Completion, Hover, Signature, the
/// dock panels and the Lint Rules page.</summary>
/// <remarks>WindowFitHarness.dpr lays every window out at 96, 120, 144 and 192 dpi, moves the dock panels from each resolution to each
/// other, and measures each text against its control. It runs without RAD Studio, on a desktop of its own. Category v280idedpi28.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>No text is cut, no control covers another, and a pop-up stays on the monitor of its editor.</summary>
  [TestFixture]
  [Category('v280idedpi28')]
  TDLV280Idedpi28WindowsTest = class
  strict private
    FBuilt : Boolean;
    FBuild : string;
    FOutput: string;
    FExit  : Integer;
  public
    /// <summary>Compiles the harness once and runs it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>The windows and the harness compile for Win64.</summary>
    [Test] procedure HarnessBuilds;
    /// <summary>Every case passes, and none was left out.</summary>
    [Test] procedure EveryWindowFits;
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
    /// <summary>No plugin unit creates a window without a resolution or uses the work area of the main monitor.</summary>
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
  HARNESS    = 'WindowFitHarness';
  CASES      = 114;
  TAIL_LINES = 15;
  RUN_MS     = 300000;

procedure TDLV280Idedpi28WindowsTest.SetupFixture;
begin
  FBuilt:= False;
  if not TT4eDcc.Available then Exit;
  var Work: string:= TDLTemp.NewTestDir('V280idedpi28', 'Windows');
  var Pub: string:= TPath.Combine(Work, 'pub');
  var OutDir: string:= TPath.Combine(Work, 'h');
  TDirectory.CreateDirectory(Pub);
  TDirectory.CreateDirectory(OutDir);
  var Plug: string:= TDLPaths.Repo(PLUGIN_SRC);
  { the harness fills the page without an engine, so it needs the private parts }
  TFile.WriteAllText(TPath.Combine(Pub, PAGE),
    TRegEx.Replace(TFile.ReadAllText(TPath.Combine(Plug, PAGE), TEncoding.ANSI), '(?m)^  private\r?$', '  public'), TEncoding.ASCII);
  var Units: string:= Pub + ';' + Plug;
  for var Dir: string in TDirectory.GetDirectories(TDLPaths.Repo('src'), '*', TSearchOption.soAllDirectories) do
    if not SameText(Dir, Plug) and not Dir.Contains('\src\tools') and (Length(TDirectory.GetFiles(Dir, '*.pas')) > 0) then
      Units:= Units + ';' + Dir;
  var B: TDLProcResult:= TT4e9.GatedBat(OutDir, 'harness_build.bat', ['cd /d "' + TDLPaths.Repo(FIXTURES) + '"',
    'dcc64 -Q -B -DDRAGLINT_TEST_REGROOT -LUdesignide -NSSystem;Winapi;System.Win;Vcl;Vcl.Imaging;Data;FireDAC -U"' + Units + '" -E"' +
    OutDir + '" -N0"' + OutDir + '" ' + HARNESS + '.dpr']);
  FBuild:= TT4e9.Tail(B.StdOut, TAIL_LINES);
  FBuilt:= TT4e9.BuildOk(B);
  if not FBuilt then Exit;
  var R: TDLProcResult:= TDLProcess.Run(TPath.Combine(OutDir, HARNESS + '.exe'), [TDLPaths.Repo(CATALOG)], OutDir, RUN_MS);
  FOutput:= R.Both;
  FExit:= R.ExitCode;
end;

procedure TDLV280Idedpi28WindowsTest.HarnessBuilds;
begin
  if not TT4eDcc.Available then Assert.Pass('SKIP: RAD Studio is not installed');
  Assert.IsTrue(FBuilt, FBuild);
end;

procedure TDLV280Idedpi28WindowsTest.EveryWindowFits;
begin
  if not TT4eDcc.Available then Assert.Pass('SKIP: RAD Studio is not installed');
  var Failing: string:= '';
  for var Hit: TMatch in TRegEx.Matches(FOutput, '(?m)^\[FAIL\][^\r\n]*(\r?\n    [^\r\n]*)*') do Failing:= Failing + Hit.Value + sLineBreak;
  Assert.AreEqual('', Failing);
  Assert.AreEqual(CASES, TRegEx.Matches(FOutput, '(?m)^\[PASS\]').Count, 'cases that passed; exit ' + FExit.ToString + '; ' + FOutput);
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
  for var Path: string in TDirectory.GetFiles(TDLPaths.Repo(PLUGIN_SRC), '*.pas') do
  begin
    Inc(Count);
    for var Hit: TMatch in Skips.Matches(TFile.ReadAllText(Path, TEncoding.ANSI)) do
      { the helper itself }
      if not Path.EndsWith('.ThemeHook.pas') then Faults:= Faults + TPath.GetFileName(Path) + ': ' + Hit.Value.Trim + sLineBreak;
  end;
  Assert.IsTrue(Count > 0, 'no plugin unit was read');
  Assert.AreEqual('', Faults);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV280Idedpi28WindowsTest);

end.
