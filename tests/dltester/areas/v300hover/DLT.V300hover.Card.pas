unit DLT.V300hover.Card;

/// <summary>The hover card of the plugin: no wider than a part of its monitor, and no text is lost (HOVER300, 2.10).</summary>
/// <remarks>HoverCardHarness.dpr lays cards out at 96, 144 and 192 dpi without RAD Studio, on a desktop of its own. Category v300hover.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The limit of the width, and the cards of the harness.</summary>
  [TestFixture]
  [Category('v300hover')]
  TDLV300HoverCardTest = class
  strict private
    FBuilt: Boolean;
    FBuild: string;
    FOutput: string;
  public
    /// <summary>Compiles the harness once and runs it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>The widest card on a monitor.</summary>
    /// <param name="pMonitor">Width of the work area.</param>
    /// <param name="pPPI">Its resolution.</param>
    /// <param name="pWidest">The limit in pixels.</param>
    [Test]
    [TestCase('1920, 100 %', '1920,96,1000')]
    [TestCase('3840, 100 %', '3840,96,1000')]
    [TestCase('3840, 150 %', '3840,144,1500')]
    [TestCase('3840, 200 %', '3840,192,2000')]
    [TestCase('1920, 200 %: three fifths', '1920,192,1152')]
    [TestCase('1366, 100 %: three fifths', '1366,96,820')]
    [TestCase('640, 100 %: the smallest', '640,96,480')]
    [TestCase('800, 200 %: all of it', '800,192,800')]
    procedure WidestCard(pMonitor, pPPI, pWidest: Integer);
    /// <summary>Every case of the harness passes: long cards are limited, complete and still react to a click; short ones are not
    /// broken.</summary>
    [Test] procedure EveryCardFits;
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
  FIXTURES = 'tests\dltester\areas\v300hover\fixtures';
  PLUGIN_SRC = 'src\delphi-plugin';
  HARNESS = 'HoverCardHarness';
  CASES = 42;
  TAIL_LINES = 15;
  RUN_MS = 300000;

procedure TDLV300HoverCardTest.SetupFixture;
begin
  if not TT4eDcc.Available then Exit;
  var Work: string:= TDLTemp.NewTestDir('V300hover', 'Card');
  var Units: string:= TDLPaths.Repo(PLUGIN_SRC);
  for var Dir: string in TDirectory.GetDirectories(TDLPaths.Repo('src'), '*', TSearchOption.soAllDirectories) do
    if not Dir.Contains('\src\tools') and (Length(TDirectory.GetFiles(Dir, '*.pas')) > 0) then
      Units:= Units + ';' + Dir;
  var B: TDLProcResult:= TT4e9.GatedBat(Work, 'harness_build.bat', ['cd /d "' + TDLPaths.Repo(FIXTURES) + '"',
    'dcc64 -Q -B -DDRAGLINT_TEST_REGROOT -LUdesignide -NSSystem;Winapi;System.Win;Vcl;Vcl.Imaging;Data;FireDAC -U"' + Units + '" -E"' +
    Work + '" -N0"' + Work + '" ' + HARNESS + '.dpr']);
  FBuild:= TT4e9.Tail(B.StdOut, TAIL_LINES);
  FBuilt:= TT4e9.BuildOk(B);
  if FBuilt then FOutput:= TDLProcess.Run(TPath.Combine(Work, HARNESS + '.exe'), [], Work, RUN_MS).Both;
end;

procedure TDLV300HoverCardTest.WidestCard(pMonitor, pPPI, pWidest: Integer);
begin
  Assert.AreEqual(pWidest, PopupMaxWidth(Rect(-pMonitor, 0, 0, 1000), pPPI));
end;

procedure TDLV300HoverCardTest.EveryCardFits;
begin
  if not TT4eDcc.Available then Assert.Pass('SKIP: RAD Studio is not installed');
  Assert.IsTrue(FBuilt, FBuild);
  var Failing: string:= '';
  for var Hit: TMatch in TRegEx.Matches(FOutput, '(?m)^\[FAIL\][^\r\n]*') do Failing:= Failing + Hit.Value + sLineBreak;
  Assert.AreEqual('', Failing);
  Assert.AreEqual(CASES, TRegEx.Matches(FOutput, '(?m)^\[PASS\]').Count, FOutput);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV300HoverCardTest);

end.
