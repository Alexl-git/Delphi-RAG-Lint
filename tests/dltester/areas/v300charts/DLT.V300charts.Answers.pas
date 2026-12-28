unit DLT.V300charts.Answers;

/// <summary>What the charts say: no text about one project, every write of a field, two-argument registrations, nothing left
/// out in silence, the table behind a dataset, run-time links in a code map.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.V300charts.Fixture;

type
  [TestFixture]
  [Category('v300charts')]
  TDLV300chartsAnswersTest = class
  strict private
    FFx: TChartFx;
    procedure MapOf(const pName: string; const pNodes: TArray<string>);
  public
    [SetupFixture]
    procedure SetupFixture;
    [TearDownFixture]
    procedure TearDownFixture;
    [Test]
    procedure Consumers_SayNothingAboutAnotherProject;
    [Test]
    procedure WhoWrites_CountsEveryWayToChangeAField;
    [Test]
    procedure WhoWrites_CountsInclude;
    [Test]
    procedure WhoWrites_LeavesTheReadersOut;
    [Test]
    procedure Wiring_FindsTheTwoArgumentRegistration;
    [Test]
    procedure ContainerMap_HasBothRegistrationsAndNotTheClassWithoutService;
    [Test]
    procedure Hotspots_DrawEveryUnitByDefault;
    [Test]
    procedure Hotspots_SayHowManyUnitsAreLeftOut;
    [Test]
    procedure MainSequence_SaysHowManyUnitsAreLeftOut;
    [Test]
    procedure FeedsFrom_GoesOnToTheTableOfTheFormFile;
    [Test]
    procedure FeedsFrom_StopsAtADatasetWithoutSql;
    [Test]
    procedure CodeMap_LinksPostToItsHandler;
    [Test]
    procedure CodeMap_DrawsNoLinkWithoutAPost;
    [Test]
    procedure CodeMap_OffersTheHandlerAmongTheCallees;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  HANDLER = 'uData.TdmShop.qryOrdersAfterPost';
  TRIGGERS = '"triggers"';

procedure TDLV300chartsAnswersTest.SetupFixture;
begin
  FFx:= TChartFx.Make('v300ans');
end;

procedure TDLV300chartsAnswersTest.TearDownFixture;
begin
  FFx.Drop;
end;

procedure TDLV300chartsAnswersTest.Consumers_SayNothingAboutAnotherProject;
begin
  FFx.Ask('consumers', 'ORDERS.STATUS');
  var Drawn: string:= FFx.FileOf('consumers', 'graph.dot');
  Assert.Contains(Drawn, 'ORDERS');
  Assert.DoesNotContain(Drawn, '5 live tables');
  Assert.DoesNotContain(Drawn, '2026-09');
  Assert.DoesNotContain(Drawn, 'scratch');
end;

procedure TDLV300chartsAnswersTest.WhoWrites_CountsEveryWayToChangeAField;
begin
  var Answer: string:= FFx.Ask('who-writes', 'uCount.TCounter.FTotal');
  for var Name: string in TArray<string>.Create('ByAssign', 'ByInc', 'ByDec', 'ByVar', 'ByOut') do
    Assert.Contains(Answer, Name);
end;

procedure TDLV300chartsAnswersTest.WhoWrites_CountsInclude;
begin
  Assert.Contains(FFx.Ask('who-writes', 'uCount.TCounter.FSet'), 'ByInclude');
end;

procedure TDLV300chartsAnswersTest.WhoWrites_LeavesTheReadersOut;
begin
  var Answer: string:= FFx.Ask('who-writes', 'uCount.TCounter.FTotal');
  Assert.DoesNotContain(Answer, 'OnlyReads');
  Assert.DoesNotContain(Answer, 'ByValue');
end;

procedure TDLV300chartsAnswersTest.Wiring_FindsTheTwoArgumentRegistration;
begin
  FFx.Ask('wiring', 'uReg.IStore');
  Assert.IsTrue(TRegEx.IsMatch(FFx.FileOf('wiring', 'facts.json'), 'TStore'), 'no registration of IStore');
end;

procedure TDLV300chartsAnswersTest.ContainerMap_HasBothRegistrationsAndNotTheClassWithoutService;
begin
  FFx.Ask('container-map', 'project');
  var Drawn: string:= FFx.FileOf('container-map', 'graph.dot');
  Assert.Contains(Drawn, 'TStore');
  Assert.Contains(Drawn, 'IStore');
  Assert.Contains(Drawn, 'TLog');
  Assert.DoesNotContain(Drawn, 'TPlain');
end;

procedure TDLV300chartsAnswersTest.Hotspots_DrawEveryUnitByDefault;
begin
  FFx.Ask('hotspots', 'project');
  var Drawn: string:= FFx.FileOf('hotspots', 'graph.dot');
  Assert.AreEqual(24, Integer(TRegEx.Matches(Drawn, 'tooltip="[^"]*uCrowdWithAVery').Count), 'units of the crowd');
  Assert.DoesNotContain(Drawn, 'not drawn');
end;

procedure TDLV300chartsAnswersTest.Hotspots_SayHowManyUnitsAreLeftOut;
begin
  FFx.Ask('hotspots', 'project', ['--cap', '5']);
  Assert.IsTrue(TRegEx.IsMatch(FFx.FileOf('hotspots', 'graph.svg'), '\d+ more unit\(s\) not drawn \(--cap 5\)'), 'no note');
end;

procedure TDLV300chartsAnswersTest.MainSequence_SaysHowManyUnitsAreLeftOut;
begin
  FFx.Ask('main-sequence', 'project', ['--cap', '5']);
  Assert.IsTrue(TRegEx.IsMatch(FFx.FileOf('main-sequence', 'graph.svg'), '\d+ more unit\(s\) not drawn \(--cap 5\)'), 'no note');
end;

procedure TDLV300chartsAnswersTest.FeedsFrom_GoesOnToTheTableOfTheFormFile;
begin
  Assert.Contains(FFx.Ask('feeds-from', 'frmShow.edtStatus'), 'ORDERS.STATUS @schema.sql:3');
end;

procedure TDLV300chartsAnswersTest.FeedsFrom_StopsAtADatasetWithoutSql;
begin
  var Answer: string:= FFx.Ask('feeds-from', 'frmShow.edtOpen');
  Assert.Contains(Answer, 'qryOpen');
  Assert.DoesNotContain(Answer, 'schema.sql');
end;

procedure TDLV300chartsAnswersTest.MapOf(const pName: string; const pNodes: TArray<string>);
begin
  FFx.Run(['codemap', 'new', pName]);
  FFx.Run(['codemap', 'add', pName] + pNodes);
end;

procedure TDLV300chartsAnswersTest.CodeMap_LinksPostToItsHandler;
begin
  MapOf('post', ['uData.TdmShop.CloseOrder', HANDLER]);
  Assert.Contains(FFx.Run(['codemap', 'show', 'post', '--json']), TRIGGERS);
  Assert.Contains(FFx.Run(['codemap', 'show', 'post', '--dot']), 'triggers');
end;

procedure TDLV300chartsAnswersTest.CodeMap_DrawsNoLinkWithoutAPost;
begin
  MapOf('quiet', ['uData.TdmShop.Quiet', HANDLER, 'uData.TdmShop.qryOrdersAfterScroll']);
  Assert.DoesNotContain(FFx.Run(['codemap', 'show', 'quiet', '--json']), TRIGGERS);
end;

procedure TDLV300chartsAnswersTest.CodeMap_OffersTheHandlerAmongTheCallees;
begin
  MapOf('offer', ['uData.TdmShop.CloseOrder']);
  Assert.Contains(FFx.Run(['codemap', 'related', 'offer', 'uData.TdmShop.CloseOrder', '--kind', 'callees']), 'qryOrdersAfterPost');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV300chartsAnswersTest);

end.
