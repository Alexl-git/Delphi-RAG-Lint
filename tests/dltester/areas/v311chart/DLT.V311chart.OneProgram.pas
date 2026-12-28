unit DLT.V311chart.OneProgram;

/// <summary>`ask round-trip` on ordinary programs: a dataset on the form or in a private field of it, calls without parentheses, one
/// index for a program without a server, and the same shapes in a client with a server.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.V311chart.Fixture;

type
  [TestFixture]
  [Category('v311chart')]
  TDLV311chartOneProgramTest = class
  strict private
    FFx: TTripFx;
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A query on the form, its SQL in the form file, its handler wired there: followed to the table and back.</summary>
    [Test] procedure AQueryOnTheFormIsFollowed;
    /// <summary>`Query.ApplyUpdates;` and `Result:= Query.ApplyUpdates = 0` are the write; no text says that none follows.</summary>
    [Test]
    [TestCase('Statement', 'frmOrders.edtStreet,APPLIES qryOrders.ApplyUpdates,by qryOrders.ApplyUpdates')]
    [TestCase('InAnExpression', 'frmParts.edtPart,APPLIES FParts.ApplyUpdates,by FParts.ApplyUpdates')]
    procedure AWriteWithoutParenthesesIsSeen(const pTarget, pStep, pHow: string);
    /// <summary>`if SaveParts then`: a function of the program called without parentheses is a step.</summary>
    [Test] procedure ACallWithoutParenthesesInAConditionIsAStep;
    /// <summary>A table component without a handler: a Post writes the row, and the answer says so.</summary>
    [Test] procedure ATableWithoutAHandlerWritesByPost;
    /// <summary>A query in a private field of the form, created in code.</summary>
    [Test] procedure APrivateFieldIsFollowed;
    /// <summary>With the SQL scripts the column is checked; without them the answer says that it is not.</summary>
    [Test] procedure TheColumnIsCheckedOnlyWithScripts;
    /// <summary>No server part is invented, and the picture has one lane for the program.</summary>
    [Test] procedure ThePictureHasOneLaneForTheProgram;
    /// <summary>In a client with a server the same shapes reach the server and its ApplyUpdates without parentheses.</summary>
    [Test]
    [TestCase('OnTheForm', 'frmOrders.edtStreet,ORDERS.STREET')]
    [TestCase('PrivateField', 'frmParts.edtPart,PARTS.PART_NAME')]
    procedure AClientReachesTheServer(const pTarget, pColumn: string);
    /// <summary>The handler that the server attaches is shown as fired by the ApplyUpdates without parentheses.</summary>
    [Test] procedure TheAttachedHandlerIsFired;
  end;

implementation

uses
  System.SysUtils;

procedure TDLV311chartOneProgramTest.SetupFixture;
begin
  FFx:= TTripFx.Make('v311one');
end;

procedure TDLV311chartOneProgramTest.TearDownFixture;
begin
  FFx.Drop;
end;

procedure TDLV311chartOneProgramTest.AQueryOnTheFormIsFollowed;
begin
  var T: string:= FFx.One('frmOrders.edtStreet');
  Assert.Contains(T, 'SETS dsOrders.DataSet := qryOrders @uOrders.dfm:');
  Assert.Contains(T, 'BINDS qryOrders : TFDQuery @uOrders.pas:');
  Assert.Contains(T, 'READS ORDERS [inferred] @uOrders.dfm:');
  Assert.Contains(T, 'FIRES qryOrders.AfterPost -> qryOrdersAfterPost @uOrders.dfm:');
  Assert.Contains(T, 'RUNS qryOrders.Open @uOrders.pas:');
  Assert.Contains(T, ', 0 unresolved.');
end;

procedure TDLV311chartOneProgramTest.AWriteWithoutParenthesesIsSeen(const pTarget, pStep, pHow: string);
begin
  var T: string:= FFx.One(pTarget);
  Assert.AreNotEqual('', StepOf(T, pStep), T);
  Assert.Contains(StepOf(T, 'WRITES '), pHow);
  Assert.DoesNotContain(T, 'no ApplyUpdates');
  Assert.DoesNotContain(T, 'ApplyUpdates was found');
end;

procedure TDLV311chartOneProgramTest.ACallWithoutParenthesesInAConditionIsAStep;
begin
  Assert.Contains(FFx.One('frmParts.edtPart'), 'CALLS TfrmParts.SaveParts @uParts.pas:');
end;

procedure TDLV311chartOneProgramTest.ATableWithoutAHandlerWritesByPost;
begin
  var T: string:= FFx.One('frmOrders.edtNote');
  Assert.Contains(StepOf(T, 'RUNS tblNotes.Post'), 'no write handler is wired on it, a Post writes the row');
  Assert.Contains(StepOf(T, 'WRITES NOTES.NOTE'), 'by the Post of tblNotes itself');
end;

procedure TDLV311chartOneProgramTest.APrivateFieldIsFollowed;
begin
  var T: string:= FFx.One('frmParts.edtPart');
  Assert.Contains(T, 'SETS dsParts.DataSet := FParts @uParts.pas:');
  Assert.Contains(StepOf(T, 'READS PARTS '), 'the SQL text given to FParts');
  Assert.DoesNotContain(T, 'not declared in this index');
end;

procedure TDLV311chartOneProgramTest.TheColumnIsCheckedOnlyWithScripts;
begin
  Assert.Contains(StepOf(FFx.One('frmOrders.edtStreet'), 'READS ORDERS.STREET'), 'not checked: no SQL-script index was given');
  Assert.Contains(StepOf(FFx.One('frmOrders.edtStreet', ['--sql-db', FFx.At('sql.sqlite')]), 'READS ORDERS.STREET'),
    'STREET is a column of the ORDERS declaration');
end;

procedure TDLV311chartOneProgramTest.ThePictureHasOneLaneForTheProgram;
begin
  var T: string:= FFx.One('frmOrders.edtStreet', ['--mode', 'data-flow']);
  Assert.Contains(T, 'TIERS program -> database');
  Assert.Contains(T, 'no process boundary: this program writes to the database itself');
  Assert.DoesNotContain(T, 'CROSSES');
  var Dot: string:= FFx.FileOf('graph.dot');
  Assert.Contains(Dot, 'cluster_lane_program');
  Assert.DoesNotContain(Dot, 'cluster_lane_server');
end;

procedure TDLV311chartOneProgramTest.AClientReachesTheServer(const pTarget, pColumn: string);
begin
  var T: string:= FFx.Three(pTarget);
  Assert.Contains(T, 'TIERS client -> pipe -> server -> database');
  Assert.Contains(T, 'ROUTES cmdDelta TO TOrderStore.HandleDelta');
  Assert.Contains(T, 'SERVER ROUTES cmdTableLoad TO TOrderStore.HandleTableLoad');
  Assert.Contains(T, 'WRITES ' + pColumn);
  Assert.Contains(T, 'DATABASE READS ' + pColumn);
end;

procedure TDLV311chartOneProgramTest.TheAttachedHandlerIsFired;
begin
  var T: string:= FFx.Three('frmOrders.edtStreet');
  Assert.Contains(StepOf(T, 'CALLS TOrderStore.UpdateRecord'), 'fired by Changes.ApplyUpdates at :');
  Assert.AreNotEqual('', StepOf(T, 'APPLIES Changes.ApplyUpdates'), T);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311chartOneProgramTest);
end.