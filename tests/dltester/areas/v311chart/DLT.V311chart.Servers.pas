unit DLT.V311chart.Servers;

/// <summary>`ask lands-where` with the indexes of a client, of its server and of the SQL scripts: a dataset that round-trip follows is followed here too, and
/// a server without TDataService classes is read by its SQL texts.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.V311chart.Fixture;

type
  [TestFixture]
  [Category('v311chart')]
  TDLV311chartServersTest = class
  strict private
    FFx: TTripFx;
    function LandsWhere(const pTarget, pServer: string): string;
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A dataset in a private field of the form, filled over the pipe: its table, its DataService and its control are found.</summary>
    [Test] procedure ADataSetInAFieldReachesItsDataService;
    /// <summary>A server that keeps its SQL in classes of its own: the statements that write and read the column.</summary>
    [Test]
    [TestCase('DataSetOnTheForm', 'frmOrders.edtStreet,ORDERS.STREET,WRITES in TOrderStore.UpdateRecord: UPDATE ORDERS names STREET @uOrderStore.pas:86')]
    [TestCase('Reads', 'frmOrders.edtStreet,ORDERS.STREET,READS in TOrderStore.HandleTableLoad: SELECT FROM ORDERS names STREET @uOrderStore.pas:44')]
    procedure AServerWithoutDataServicesIsReadByItsTexts(const pTarget, pColumn, pRow: string);
    /// <summary>What such an answer lacks is said in the chart: there is no DataService, and the way from the client to the statement is not shown.</summary>
    [Test] procedure WhatIsMissingIsSaid;
    /// <summary>A server that never names the table: said so, with the table and the control.</summary>
    [Test] procedure ATableTheServerNeverNames;
    /// <summary>A server index without SQL and server classes is no server program: said before the result, and in the chart.</summary>
    [Test] procedure AnIndexThatIsNoServerIsNamed;
    /// <summary>Two swapped indexes are still refused.</summary>
    [Test] procedure SwappedIndexesAreRefused;
  end;

implementation

uses
  System.SysUtils;

const
  DATA_SERVER = 'dserver.sqlite';
  OWN_SERVER = 'server.sqlite';
  NO_SERVER = 'noserver.sqlite';
  DOUBT = 'this index looks like no server program';

function TDLV311chartServersTest.LandsWhere(const pTarget, pServer: string): string;
begin
  Result:= FFx.Run(['ask', 'lands-where', '--target', pTarget, '--db', FFx.At('client.sqlite'), '--server-db', FFx.At(pServer), '--sql-db', FFx.At('sql.sqlite'),
    '--plain', '--out-root', FFx.At('out')]);
end;

procedure TDLV311chartServersTest.SetupFixture;
begin
  FFx:= TTripFx.Make('v311servers');
  FFx.Run(['index', '--project', FFx.At('ds\DataServer.dpr'), '--db', FFx.At(DATA_SERVER)]);
  FFx.Run(['index', '--project', FFx.At('ds\Calculator.dpr'), '--db', FFx.At(NO_SERVER)]);
end;

procedure TDLV311chartServersTest.TearDownFixture;
begin
  FFx.Drop;
end;

procedure TDLV311chartServersTest.ADataSetInAFieldReachesItsDataService;
begin
  var T: string:= LandsWhere('frmParts.edtPart', DATA_SERVER);
  Assert.Contains(T, 'uPartsService.pas:41');
  Assert.Contains(T, 'uPartsService.pas:35');
  var Dot: string:= FFx.FileOf('graph.dot');
  Assert.Contains(Dot, 'TDataService_PARTS_SERVER (found by name; 1 DataService classes)');
  Assert.Contains(Dot, '1 resolve to PARTS');
  Assert.DoesNotContain(Dot, 'chain stops here');
end;

procedure TDLV311chartServersTest.AServerWithoutDataServicesIsReadByItsTexts(const pTarget, pColumn, pRow: string);
begin
  var T: string:= LandsWhere(pTarget, OWN_SERVER);
  Assert.Contains(T, pRow);
  Assert.Contains(T, pColumn + ' @schema.sql:3');
end;

procedure TDLV311chartServersTest.WhatIsMissingIsSaid;
begin
  LandsWhere('frmOrders.edtStreet', OWN_SERVER);
  var Dot: string:= FFx.FileOf('graph.dot');
  Assert.Contains(Dot, 'the server has no TDataService class');
  Assert.Contains(Dot, 'how a change gets from the client to these statements is not shown');
end;

procedure TDLV311chartServersTest.ATableTheServerNeverNames;
begin
  LandsWhere('frmParts.edtPart', OWN_SERVER);
  var Dot: string:= FFx.FileOf('graph.dot');
  Assert.Contains(Dot, 'no SQL text of the client or the server names PARTS.PART_NAME');
  Assert.Contains(Dot, '1 resolve to PARTS');
end;

procedure TDLV311chartServersTest.AnIndexThatIsNoServerIsNamed;
begin
  var T: string:= LandsWhere('frmOrders.edtStreet', NO_SERVER);
  Assert.Contains(T, DOUBT + ': noserver.sqlite');
  Assert.IsTrue(T.IndexOf('CHART lands-where') > T.IndexOf(DOUBT), 'the doubt stands behind the result');
  Assert.Contains(FFx.FileOf('graph.dot'), DOUBT);
  Assert.DoesNotContain(LandsWhere('frmOrders.edtStreet', OWN_SERVER), DOUBT);
  Assert.DoesNotContain(LandsWhere('frmParts.edtPart', DATA_SERVER), DOUBT);
end;

procedure TDLV311chartServersTest.SwappedIndexesAreRefused;
const
  EXIT_REFUSED = 1;
begin
  Assert.Contains(FFx.Run(['ask', 'lands-where', '--target', 'frmParts.edtPart', '--db', FFx.At(DATA_SERVER), '--server-db', FFx.At('client.sqlite'),
    '--sql-db', FFx.At('sql.sqlite'), '--plain', '--out-root', FFx.At('out')], EXIT_REFUSED), 'so it is a SERVER index');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311chartServersTest);

end.
