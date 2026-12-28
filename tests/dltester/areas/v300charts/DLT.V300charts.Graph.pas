unit DLT.V300charts.Graph;

/// <summary>`graph --format html` is a page to read, `graph --format dot` draws no more than a reader can take in and says what
/// it leaves out.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.V300charts.Fixture;

type
  [TestFixture]
  [Category('v300charts')]
  TDLV300chartsGraphTest = class
  strict private
    FFx: TChartFx;
    class function UnitsDrawn(const pDot: string): Integer; static;
  public
    [SetupFixture]
    procedure SetupFixture;
    [TearDownFixture]
    procedure TearDownFixture;
    [Test]
    procedure Html_ListsTheLinksInTables;
    [Test]
    procedure Html_KeepsTheDataBlock;
    [Test]
    procedure Dot_StopsAtTheLimitAndSaysSo;
    [Test]
    procedure Dot_KeepsTheUnitWithTheMostReferences;
    [Test]
    procedure Dot_WithoutLimitDrawsAll;
    [Test]
    procedure Dot_BelowTheLimitHasNoNote;
    [Test]
    procedure Dot_RefusesALimitThatIsNoNumber;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Engine;

const
  NOTE = 'boxes and ';

procedure TDLV300chartsGraphTest.SetupFixture;
begin
  FFx:= TChartFx.Make('v300graph');
end;

procedure TDLV300chartsGraphTest.TearDownFixture;
begin
  FFx.Drop;
end;

class function TDLV300chartsGraphTest.UnitsDrawn(const pDot: string): Integer;
begin
  Result:= TRegEx.Matches(pDot, '(?m)^  "[^"]+" \[label=').Count;
end;

procedure TDLV300chartsGraphTest.Html_ListsTheLinksInTables;
begin
  var Page: string:= FFx.Run(['graph', '--format', 'html']);
  Assert.IsTrue(TRegEx.IsMatch(Page, '<td>uRingA</td><td>uRingB</td><td class="n">\d+</td><td>(certain|by name only)</td>'), 'no row uRingA -> uRingB');
  Assert.Contains(Page, 'type="search"');
  Assert.DoesNotContain(Page, '<li><code>');
  Assert.DoesNotContain(Page, '&quot;weight&quot;');
end;

procedure TDLV300chartsGraphTest.Html_KeepsTheDataBlock;
begin
  Assert.IsTrue(TRegEx.IsMatch(FFx.Run(['graph', '--format', 'html']), '<script type="application/json" id="graph">\{"schema":"drag-lint.graph/1"'), 'no data block');
end;

procedure TDLV300chartsGraphTest.Dot_StopsAtTheLimitAndSaysSo;
begin
  var Drawn: string:= FFx.Run(['graph', '--format', 'dot', '--node-limit', '5']);
  Assert.AreEqual(5, UnitsDrawn(Drawn));
  Assert.IsTrue(TRegEx.IsMatch(Drawn, '5 of \d+ boxes and \d+ of \d+ arrows drawn'), 'no note');
  Assert.Contains(Drawn, '--node-limit N');
end;

procedure TDLV300chartsGraphTest.Dot_KeepsTheUnitWithTheMostReferences;
begin
  Assert.Contains(FFx.Run(['graph', '--format', 'dot', '--node-limit', '2']), '"uBase" [label=');
end;

procedure TDLV300chartsGraphTest.Dot_WithoutLimitDrawsAll;
begin
  var Drawn: string:= FFx.Run(['graph', '--format', 'dot', '--node-limit', '0']);
  Assert.IsTrue(UnitsDrawn(Drawn) >= 24, 'units: ' + IntToStr(UnitsDrawn(Drawn)));
  Assert.DoesNotContain(Drawn, NOTE);
end;

procedure TDLV300chartsGraphTest.Dot_BelowTheLimitHasNoNote;
begin
  Assert.DoesNotContain(FFx.Run(['graph', '--format', 'dot']), NOTE);
end;

procedure TDLV300chartsGraphTest.Dot_RefusesALimitThatIsNoNumber;
begin
  var Answer: TDLRunResult:= TDLEngine.Run(['graph', '--format', 'dot', '--node-limit', 'many', '--db', FFx.Fx.Db], FFx.Fx.Dir);
  Assert.AreEqual(2, Answer.ExitCode, Answer.Both);
  Assert.Contains(Answer.StdErr, '--node-limit');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV300chartsGraphTest);

end.
