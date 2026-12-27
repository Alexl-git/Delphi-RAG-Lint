unit DLT.V300charts.NoDot;

/// <summary>Without Graphviz `ask` still answers: the text, exit 0, and a note that only the picture is missing. And the place of
/// the chart window of RAD Studio.</summary>

interface

uses
  System.Classes,
  DUnitX.TestFramework,
  DLT.V300charts.Fixture;

type
  [TestFixture]
  [Category('v300charts')]
  TDLV300chartsNoDotTest = class
  strict private
    FFx: TChartFx;
    FKept: TStringList;
    procedure HideDot;
    procedure ShowDot;
    function Rows(const pAnswer: string): string;
  public
    [SetupFixture]
    procedure SetupFixture;
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>The answer has the same lines as with Graphviz, plus the note.</summary>
    /// <param name="pQuestion">The question.</param>
    /// <param name="pTarget">Its target.</param>
    [Test]
    [TestCase('Cycles', 'cycles,project')]
    [TestCase('Deps', 'deps,uRingA')]
    [TestCase('Hotspots', 'hotspots,project')]
    procedure TheTextIsTheSame(const pQuestion, pTarget: string);
    /// <summary>The page, which RAD Studio and DL Console show, holds the text and the reason, and no picture of an earlier run.</summary>
    [Test] procedure ThePageShowsTheText;
    /// <summary>A path somebody set that does not exist is named in the note.</summary>
    [Test] procedure AWrongPathIsNamed;
    /// <summary>--json: exit 0, found, and the note is part of the answer.</summary>
    [Test] procedure JsonHasTheNote;
    /// <summary>The first time about half the monitor, in its middle.</summary>
    [Test] procedure Window_FirstPlace;
    /// <summary>The stored place comes back, moved into a monitor that became smaller.</summary>
    [Test] procedure Window_StoredPlace;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Types,
  System.Win.Registry,
  DragLint.Plugin.ChartPlace,
  DLT.Engine;

const
  NOTE = 'NOTE the chart could not be drawn: Graphviz (dot.exe) was not found, so only the picture is missing';
  TEST_KEY = 'Software\DragLint\TestV300charts';
  NAMES: array[0..4] of string = ('PATH', 'DRAGLINT_DOT', 'APPDATA', 'ProgramFiles', 'ProgramW6432');

procedure TDLV300chartsNoDotTest.SetupFixture;
begin
  FFx:= TChartFx.Make('v300nodot');
  FKept:= TStringList.Create;
end;

procedure TDLV300chartsNoDotTest.TearDownFixture;
begin
  FreeAndNil(FKept);
  FFx.Drop;
end;

{ A PATH with nothing but Windows, no settings file, no default installation. }
procedure TDLV300chartsNoDotTest.HideDot;
begin
  FKept.Clear;
  for var One: string in NAMES do
    FKept.Add(One + '=' + GetEnvironmentVariable(One));
  SetEnvironmentVariable('PATH', PChar(GetEnvironmentVariable('SystemRoot') + '\System32'));
  SetEnvironmentVariable('DRAGLINT_DOT', nil);
  for var One: string in ['APPDATA', 'ProgramFiles', 'ProgramW6432'] do
    SetEnvironmentVariable(PChar(One), PChar(FFx.Fx.Work));
end;

procedure TDLV300chartsNoDotTest.ShowDot;
begin
  for var I: Integer:= 0 to FKept.Count - 1 do
    if FKept.ValueFromIndex[I] = '' then
      SetEnvironmentVariable(PChar(FKept.Names[I]), nil)
    else
      SetEnvironmentVariable(PChar(FKept.Names[I]), PChar(FKept.ValueFromIndex[I]));
end;

{ The answer without its first line (it holds the time) and without the note. }
function TDLV300chartsNoDotTest.Rows(const pAnswer: string): string;
begin
  var Lines: TStringList:= TStringList.Create;
  try
    Lines.Text:= pAnswer;
    for var I: Integer:= Lines.Count - 1 downto 0 do
      if Lines[I].StartsWith('NOTE the chart') or Lines[I].Contains(', asked on ') then
        Lines.Delete(I);
    Result:= Lines.Text;
  finally
    Lines.Free;
  end;
end;

procedure TDLV300chartsNoDotTest.TheTextIsTheSame(const pQuestion, pTarget: string);
begin
  var Drawn: string:= FFx.Ask(pQuestion, pTarget);
  var Told: string;
  HideDot;
  try
    Told:= FFx.Ask(pQuestion, pTarget);
  finally
    ShowDot;
  end;
  Assert.Contains(Told, NOTE);
  Assert.DoesNotContain(Drawn, NOTE);
  Assert.AreEqual(Rows(Drawn), Rows(Told));
end;

procedure TDLV300chartsNoDotTest.ThePageShowsTheText;
begin
  FFx.Ask('deps', 'uRingB');
  Assert.Contains(FFx.FileOf('deps', 'index.html'), '<svg', 'control: with Graphviz the page has a picture');
  HideDot;
  try
    FFx.Ask('deps', 'uRingB');
  finally
    ShowDot;
  end;
  var Page: string:= FFx.FileOf('deps', 'index.html');
  Assert.Contains(Page, 'only the picture is missing');
  Assert.IsTrue(Page.Contains('uRingC'), 'the page has the rows of the answer');
  Assert.IsFalse(Page.Contains('<g id="graph0"'), 'no picture of the run before');
end;

procedure TDLV300chartsNoDotTest.AWrongPathIsNamed;
begin
  var Told: string;
  HideDot;
  try
    SetEnvironmentVariable('DRAGLINT_DOT', 'C:\no\such\dot.exe');
    Told:= FFx.Ask('deps', 'uRingA');
  finally
    ShowDot;
  end;
  Assert.Contains(Told, NOTE);
  Assert.Contains(Told, 'DRAGLINT_DOT names C:\no\such\dot.exe');
end;

procedure TDLV300chartsNoDotTest.JsonHasTheNote;
begin
  var Told: string;
  HideDot;
  try
    Told:= FFx.Ask('deps', 'uRingC', ['--json']);
  finally
    ShowDot;
  end;
  Assert.Contains(Told, 'only the picture is missing');
  Assert.IsTrue(Told.Replace(' ', '').Contains('"found":true'), Told);
end;

procedure TDLV300chartsNoDotTest.Window_FirstPlace;
begin
  var Area: TRect:= Rect(100, 50, 2020, 1130);
  var R: TRect:= ChartWindowBounds(TRect.Empty, Area);
  Assert.IsTrue(Area.Contains(R), 'inside the monitor');
  Assert.AreEqual(0.5, R.Width * R.Height / (Area.Width * Area.Height), 0.05, 'about half of it');
  Assert.AreEqual(Double(Area.CenterPoint.X), Double(R.CenterPoint.X), 1.0, 'in the middle');
end;

procedure TDLV300chartsNoDotTest.Window_StoredPlace;
begin
  var Reg: TRegistry:= TRegistry.Create;
  try
    Reg.DeleteKey(TEST_KEY);
    Assert.IsTrue(LoadChartBounds(TEST_KEY).IsEmpty, 'nothing stored yet');
    var Place: TRect:= Rect(300, 200, 1500, 900);
    SaveChartBounds(TEST_KEY, Place);
    Assert.IsTrue(ChartWindowBounds(LoadChartBounds(TEST_KEY), Rect(0, 0, 1920, 1040)) = Place, 'the place comes back');
    SaveChartBounds(TEST_KEY, TRect.Empty);
    Assert.IsTrue(LoadChartBounds(TEST_KEY) = Place, 'an empty place is not stored');
    var Small: TRect:= Rect(0, 0, 1280, 720);
    Assert.IsTrue(Small.Contains(ChartWindowBounds(Place, Small)), 'moved into the smaller monitor');
  finally
    Reg.DeleteKey(TEST_KEY);
    Reg.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV300chartsNoDotTest);

end.