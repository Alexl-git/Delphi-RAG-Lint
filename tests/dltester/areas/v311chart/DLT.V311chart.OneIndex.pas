unit DLT.V311chart.OneIndex;

/// <summary>`ask lands-where` and `ask crosses-boundary` on a program that talks to the database itself, with its one index.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.V311chart.Fixture;

type
  [TestFixture]
  [Category('v311chart')]
  TDLV311chartOneIndexTest = class
  strict private
    FFx: TTripFx;
    function Ask(const pQuestion, pTarget: string; const pMore: TArray<string> = nil; const pDb: string = 'one.sqlite'): string;
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The statements of the program that write and read the column, and the query of the form that writes its own rows.</summary>
    [Test] procedure TheStatementsOfTheProgramAreFound;
    /// <summary>A statement written over several lines is one statement; one that names the table without the column is counted, not drawn.</summary>
    [Test] procedure AStatementWithoutTheColumnIsOnlyCounted;
    /// <summary>A dataset in a field of the form, and a table component: both reach their table.</summary>
    [Test]
    [TestCase('PrivateField', 'frmParts.edtPart,PARTS.PART_NAME,FParts : TFDQuery')]
    [TestCase('TableComponent', 'frmOrders.edtNote,NOTES.NOTE,tblNotes.TableName')]
    procedure OtherDataSetsReachTheirTable(const pTarget, pColumn, pRow: string);
    /// <summary>With the scripts the column is checked and drawn at its declaration; without them the answer says that it is not checked.</summary>
    [Test] procedure TheColumnIsCheckedOnlyWithScripts;
    /// <summary>A client of a server gets the answer of its own index with a note that names the missing part.</summary>
    [Test] procedure AClientIsToldThatItsServerIsMissing;
    /// <summary>A program without a transport unit: said so, and its calls to the database are listed, those of called routines too.</summary>
    [Test]
    [TestCase('Handler', 'TfrmOrders.qryOrdersAfterPost,cnnBook.StartTransaction in TfrmOrders.qryOrdersAfterPost @uOrders.pas:36')]
    [TestCase('ThroughACall', 'TfrmParts.PartsAfterPost,FParts.ApplyUpdates in TfrmParts.SaveParts @uParts.pas:48')]
    [TestCase('Open', 'TfrmOrders.FormCreate,tblNotes.Open in TfrmOrders.FormCreate @uOrders.pas:31')]
    procedure ARoutineStaysInTheProgram(const pTarget, pRow: string);
    /// <summary>A routine without a database call gets no list, and the verdict claims no more than what was looked at.</summary>
    [Test] procedure ARoutineWithoutADatabaseCall;
    /// <summary>A client with a pipe unit keeps its answer.</summary>
    [Test] procedure AClientWithATransportUnitKeepsItsAnswer;
    /// <summary>Scripts that do not declare the table: the answer says that the column is not checked, and does not stop.</summary>
    [Test]
    [TestCase('LandsWhere', 'lands-where')]
    [TestCase('FeedsFrom', 'feeds-from')]
    [TestCase('RoundTrip', 'round-trip')]
    procedure ScriptsWithoutTheTableDoNotStopTheAnswer(const pQuestion: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

function TDLV311chartOneIndexTest.Ask(const pQuestion, pTarget: string; const pMore: TArray<string>; const pDb: string): string;
begin
  Result:= FFx.Run(['ask', pQuestion, '--target', pTarget, '--db', FFx.At(pDb), '--plain', '--out-root', FFx.At('out')] + pMore);
end;

procedure TDLV311chartOneIndexTest.SetupFixture;
begin
  FFx:= TTripFx.Make('v311oneidx');
end;

procedure TDLV311chartOneIndexTest.TearDownFixture;
begin
  FFx.Drop;
end;

procedure TDLV311chartOneIndexTest.TheStatementsOfTheProgramAreFound;
begin
  var T: string:= Ask('lands-where', 'frmOrders.edtStreet');
  Assert.Contains(T, 'note -- one index:');
  Assert.Contains(T, 'write and read places in this program');
  Assert.Contains(T, 'WRITES in TStreets.Rename: UPDATE ORDERS names STREET @uStreets.pas:34');
  Assert.Contains(T, 'WRITES in TStreets.RemoveOrder: DELETE FROM ORDERS, the whole row @uStreets.pas:41');
  Assert.Contains(T, 'WRITES by qryOrders : TFDQuery: its changed rows, by Post or ApplyUpdates @uOrders.pas:13');
  Assert.Contains(T, 'READS in TStreets.Load: SELECT * FROM ORDERS @uStreets.pas:51');
  Assert.Contains(T, 'READS in frmOrders.qryOrders.SQL.Strings: SELECT FROM ORDERS names STREET @uOrders.dfm:37');
end;

procedure TDLV311chartOneIndexTest.AStatementWithoutTheColumnIsOnlyCounted;
begin
  var T: string:= Ask('lands-where', 'frmOrders.edtStreet');
  Assert.DoesNotContain(T, 'TStreets.CountOrders');
  Assert.Contains(T, '1 more statement(s) name ORDERS without STREET, not shown');
end;

procedure TDLV311chartOneIndexTest.OtherDataSetsReachTheirTable(const pTarget, pColumn, pRow: string);
begin
  var T: string:= Ask('lands-where', pTarget);
  Assert.Contains(T, pRow);
  Assert.Contains(FFx.FileOf('graph.dot'), '<B> ' + pColumn + ' </B>');
end;

procedure TDLV311chartOneIndexTest.TheColumnIsCheckedOnlyWithScripts;
begin
  Assert.Contains(Ask('lands-where', 'frmOrders.edtStreet'), 'triggers (not checked, no SQL scripts)');
  Assert.Contains(FFx.FileOf('graph.dot'), 'not checked: no SQL-script index was given');
  var T: string:= Ask('lands-where', 'frmOrders.edtStreet', ['--sql-db', FFx.At('sql.sqlite')]);
  Assert.Contains(T, 'ORDERS.STREET @schema.sql:3');
  Assert.Contains(T, 'WRITES in TStreets.Rename:');
  Assert.DoesNotContain(T, 'not checked');
end;

procedure TDLV311chartOneIndexTest.AClientIsToldThatItsServerIsMissing;
begin
  var T: string:= Ask('lands-where', 'frmOrders.edtStreet', nil, 'client.sqlite');
  Assert.Contains(T, 'add --server-db');
  Assert.Contains(T, 'has transport units (Pipes.Protocol, uPipeClient): what its server writes and reads is not shown');
end;

procedure TDLV311chartOneIndexTest.ARoutineStaysInTheProgram(const pTarget, pRow: string);
begin
  var T: string:= Ask('crosses-boundary', pTarget);
  Assert.Contains(T, '0 transport calls, no transport unit in this program');
  Assert.Contains(T, pRow);
  Assert.DoesNotContain(T, 'counterpart');
  Assert.Contains(FFx.FileOf('graph.dot'), 'VERDICT: speaks to the database itself');
end;

procedure TDLV311chartOneIndexTest.ARoutineWithoutADatabaseCall;
begin
  var T: string:= Ask('crosses-boundary', 'TStreets.Caption');
  Assert.Contains(T, '0 transport calls, no transport unit in this program');
  Assert.Contains(T, 'an internet or socket component');
  var Dot: string:= FFx.FileOf('graph.dot');
  Assert.Contains(Dot, 'VERDICT: no transport unit in this program');
  Assert.DoesNotContain(Dot, 'calls to the database<');
end;

procedure TDLV311chartOneIndexTest.AClientWithATransportUnitKeepsItsAnswer;
begin
  var T: string:= Ask('crosses-boundary', 'TfrmOrders.FormCreate', nil, 'client.sqlite');
  Assert.Contains(T, 'no counterpart index given');
  Assert.DoesNotContain(T, 'no transport unit');
end;

procedure TDLV311chartOneIndexTest.ScriptsWithoutTheTableDoNotStopTheAnswer(const pQuestion: string);
begin
  TDirectory.CreateDirectory(FFx.At('few'));
  TFile.WriteAllText(FFx.At('few\few.sql'), 'CREATE TABLE ORDERS (ID INTEGER NOT NULL);'#13#10);
  FFx.Run(['index', FFx.At('few\few.sql'), '--db', FFx.At('few.sqlite')]);
  var T: string:= Ask(pQuestion, 'frmOrders.edtNote', ['--sql-db', FFx.At('few.sqlite')]);
  if pQuestion <> 'round-trip' then
    T:= FFx.FileOf('graph.dot');
  Assert.Contains(T, 'not checked: no SQL script of the index declares NOTES');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311chartOneIndexTest);
end.
