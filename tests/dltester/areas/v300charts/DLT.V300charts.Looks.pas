unit DLT.V300charts.Looks;

/// <summary>The geometry of the charts, read from the drawings: boxes apart, texts inside their box, texts beside arrows
/// apart, one arrow for many calls.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.V300charts.Fixture;

type
  [TestFixture]
  [Category('v300charts')]
  TDLV300chartsLooksTest = class
  strict private
    FFx: TChartFx;
    class procedure CheckApart(const pBoxes: TArray<TDrawnBox>; const pWhat: string; pLeast: Integer); static;
  public
    [SetupFixture]
    procedure SetupFixture;
    [TearDownFixture]
    procedure TearDownFixture;
    [Test]
    procedure MainSequence_NoBoxCoversAnother;
    [Test]
    procedure MainSequence_KeepsEveryPoint;
    [Test]
    procedure Hotspots_NoTextIsWiderThanItsBox;
    [Test]
    procedure Cycles_NoTwoTextsShareAPlace;
    [Test]
    procedure Cycles_KeepTheLineOfEveryArrow;
    [Test]
    procedure Implementors_DrawOneArrowWithTheCount;
    [Test]
    procedure Implementors_ACapHidesNoCallOfADrawnRoutine;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  ROUNDING = 1.0;

procedure TDLV300chartsLooksTest.SetupFixture;
begin
  FFx:= TChartFx.Make('v300look');
end;

procedure TDLV300chartsLooksTest.TearDownFixture;
begin
  FFx.Drop;
end;

class procedure TDLV300chartsLooksTest.CheckApart(const pBoxes: TArray<TDrawnBox>; const pWhat: string; pLeast: Integer);
begin
  Assert.IsTrue(Length(pBoxes) >= pLeast, Format('%d %s, expected %d', [Length(pBoxes), pWhat, pLeast]));
  for var I: Integer:= 0 to High(pBoxes) do
    for var J: Integer:= I + 1 to High(pBoxes) do
      Assert.IsFalse(pBoxes[I].Covers(pBoxes[J]), Format('%s: "%s" and "%s" overlap', [pWhat, pBoxes[I].Name, pBoxes[J].Name]));
end;

procedure TDLV300chartsLooksTest.MainSequence_NoBoxCoversAnother;
begin
  FFx.Ask('main-sequence', 'project');
  CheckApart(FFx.Boxes('main-sequence'), 'boxes', 24);
end;

procedure TDLV300chartsLooksTest.MainSequence_KeepsEveryPoint;
begin
  FFx.Ask('main-sequence', 'project');
  Assert.AreEqual(24, Integer(TRegEx.Matches(FFx.FileOf('main-sequence', 'graph.dot'), 'tooltip="[^"]*uCrowdWithAVery').Count), 'units of the crowd');
end;

procedure TDLV300chartsLooksTest.Hotspots_NoTextIsWiderThanItsBox;
begin
  FFx.Ask('hotspots', 'project');
  var Boxes: TArray<TDrawnBox>:= FFx.Boxes('hotspots');
  Assert.IsTrue(Length(Boxes) >= 24, 'boxes: ' + IntToStr(Length(Boxes)));
  for var Box: TDrawnBox in Boxes do
    Assert.IsTrue(Box.TextWidth <= Box.Right - Box.Left + ROUNDING, Format('%s: text %.0f, box %.0f', [Box.Name, Box.TextWidth, Box.Right - Box.Left]));
end;

procedure TDLV300chartsLooksTest.Cycles_NoTwoTextsShareAPlace;
begin
  FFx.Ask('cycles', 'uPairA');
  CheckApart(FFx.ArrowTexts('cycles'), 'texts beside arrows', 2);
end;

procedure TDLV300chartsLooksTest.Cycles_KeepTheLineOfEveryArrow;
begin
  FFx.Ask('cycles', 'uRingA');
  CheckApart(FFx.ArrowTexts('cycles'), 'texts beside arrows', 0);
  Assert.AreEqual(6, Integer(TRegEx.Matches(FFx.FileOf('cycles', 'graph.dot'), 'tooltip="uRing[ABC] uses uRing[ABC], line 7"', [roIgnoreCase]).Count), 'arrows with a line');
end;

procedure TDLV300chartsLooksTest.Implementors_DrawOneArrowWithTheCount;
begin
  FFx.Ask('implementors', 'uReg.IStore');
  var Drawn: string:= FFx.FileOf('implementors', 'graph.dot');
  Assert.AreEqual(1, Integer(TRegEx.Matches(Drawn, '(?m)^.*UseMuch.*->.*label="[^"]*call[^"]*"').Count), 'arrows for nine calls');
  Assert.IsTrue(TRegEx.IsMatch(Drawn, '->.*label="[^"]*x9'), 'no count on the arrow');
end;

procedure TDLV300chartsLooksTest.Implementors_ACapHidesNoCallOfADrawnRoutine;
begin
  FFx.Ask('implementors', 'uReg.IStore', ['--cap', '1']);
  var Drawn: string:= FFx.FileOf('implementors', 'graph.dot');
  Assert.IsTrue(TRegEx.IsMatch(Drawn, '->.*label="[^"]*x9'), 'the arrow has not all nine calls');
  Assert.Contains(Drawn, '+1 more use sites not drawn (9 of 10)');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV300chartsLooksTest);

end.
