unit Test.RowHandler;

{ The hand-written part of the server, without a network: a request goes in as a stream, the answer comes out as one. }

interface

uses
  System.Classes,
  DUnitX.TestFramework,
  uCUSTOMER,
  uRowHandler;

type
  /// <summary>TRowHandler against the test database.</summary>
  [TestFixture]
  TRowHandlerTests = class
  strict private
    FHolder: TComponent;
    FSent: TmcCUSTOMER;
    FHandler: TRowHandler;
    FRequest: TMemoryStream;
    FReply: TMemoryStream;
    function Send(const pTable, pAction: string): Integer;
  public
    /// <summary>A filled customer as the request; the database has no row with its key.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Frees what Setup made.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>A saved row comes back from a load with the value of every column.</summary>
    [Test]
    procedure SavedRowComesBack;
    /// <summary>A key without a row gives HTTP_NOT_FOUND, not HTTP_FAILED, and no body.</summary>
    [Test]
    procedure MissingRowIsNotFound;
    /// <summary>A request that is one byte short gives HTTP_BAD_REQUEST, and nothing is saved.</summary>
    [Test]
    procedure ShortRequestIsRefused;
    /// <summary>A row the database refuses gives HTTP_FAILED with the reason.</summary>
    [Test]
    procedure RefusedRowIsFailed;
    /// <summary>An unknown table or action gives HTTP_BAD_REQUEST.</summary>
    [Test]
    procedure UnknownRequestIsRefused;
  end;

implementation

uses
  System.SysUtils,
  Data.FmtBcd,
  uOrmTestDb,
  uOrderDeskProtocol,
  Test.BinRoundTrip.CUSTOMER;

const
  CREDIT = '2500.75';

procedure TRowHandlerTests.Setup;
begin
  FHolder:= TComponent.Create(nil);
  { owned by FHolder, so an interface reference does not free it }
  FSent:= TmcCUSTOMER.Create(FHolder);
  TOrmFixtureCUSTOMER.Fill(FSent);
  FHandler:= TRowHandler.Create(OrmTestThreadStorage.DataBase);
  FRequest:= TMemoryStream.Create;
  FReply:= TMemoryStream.Create;
  OrmTestThreadStorage.DataBase.ExecSQL('DELETE FROM CUSTOMER WHERE CUSTOMER_ID = :P0', [FSent.CUSTOMER_ID]);
end;

procedure TRowHandlerTests.TearDown;
begin
  FReply.Free;
  FRequest.Free;
  FHandler.Free;
  FHolder.Free;
end;

function TRowHandlerTests.Send(const pTable, pAction: string): Integer;
begin
  FRequest.Clear;
  FReply.Clear;
  Assert.IsTrue(FSent.WriteTo(FRequest).Ok, 'the request was not written');
  FRequest.Position:= 0;
  Result:= FHandler.Handle(pTable, pAction, FRequest, FReply);
  FReply.Position:= 0;
end;

procedure TRowHandlerTests.SavedRowComesBack;
var
  Loaded: TmcCUSTOMER;
begin
  { the column keeps two decimals, the value of Fill has three }
  FSent.CREDIT_LIMIT:= StrToBcd(CREDIT, TFormatSettings.Invariant);
  Assert.AreEqual(HTTP_OK, Send('CUSTOMER', ACTION_SAVE), FHandler.Error);
  Assert.AreEqual(HTTP_OK, Send('CUSTOMER', ACTION_LOAD), FHandler.Error);
  Loaded:= TmcCUSTOMER.Create(FHolder);
  Assert.IsTrue(Loaded.ReadFrom(FReply).Ok, 'the answer is no row');
  Assert.AreEqual('', TOrmFixtureCUSTOMER.FirstDiff(Loaded, FSent), 'a column came back with another value');
end;

procedure TRowHandlerTests.MissingRowIsNotFound;
begin
  Assert.AreEqual(HTTP_NOT_FOUND, Send('CUSTOMER', ACTION_LOAD));
  Assert.AreEqual(Int64(0), FReply.Size, 'an answer without a row has a body');
end;

procedure TRowHandlerTests.ShortRequestIsRefused;
begin
  FSent.WriteTo(FRequest);
  FRequest.Size:= FRequest.Size - 1;
  FRequest.Position:= 0;
  Assert.AreEqual(HTTP_BAD_REQUEST, FHandler.Handle('CUSTOMER', ACTION_SAVE, FRequest, FReply));
  Assert.AreEqual(HTTP_NOT_FOUND, Send('CUSTOMER', ACTION_LOAD), 'the damaged row was saved');
end;

procedure TRowHandlerTests.RefusedRowIsFailed;
begin
  { NAME has 60 characters }
  FSent.NAME:= StringOfChar('x', 61);
  Assert.AreEqual(HTTP_FAILED, Send('CUSTOMER', ACTION_SAVE));
  Assert.AreNotEqual('', FHandler.Error, 'no reason');
end;

procedure TRowHandlerTests.UnknownRequestIsRefused;
begin
  Assert.AreEqual(HTTP_BAD_REQUEST, Send('SUPPLIER', ACTION_LOAD));
  Assert.AreEqual(HTTP_BAD_REQUEST, Send('CUSTOMER', 'delete'));
end;

initialization
  TDUnitX.RegisterTestFixture(TRowHandlerTests);

end.
