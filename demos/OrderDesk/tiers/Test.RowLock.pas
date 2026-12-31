unit Test.RowLock;

{ The lock on one row (repo gen-dataservice --row-lock), as two users of the server meet it. }

interface

uses
  System.Classes,
  DUnitX.TestFramework,
  uRowHandler;

type
  /// <summary>TRowHandler with two users and one customer.</summary>
  [TestFixture]
  TRowLockTests = class
  strict private
    FHandler: TRowHandler;
    procedure Expect(pStatus: Integer; const pUser, pAction, pCity: string; const pLock: string = '');
    function CityNow: string;
  public
    /// <summary>A saved customer that nobody edits.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Frees what Setup made.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>While Ann edits the row, Ben can read it but neither edit nor save it, and he reads her name.</summary>
    [Test]
    procedure SecondUserIsRefused;
    /// <summary>Save keeps the lock, save-exit ends it: then Ben can edit.</summary>
    [Test]
    procedure SaveAndExitEndsTheLock;
    /// <summary>Release ends the lock and saves nothing; a save with the old lock is refused.</summary>
    [Test]
    procedure ReleasedLockSavesNothing;
  end;

implementation

uses
  uMicStreamTypes,
  iCUSTOMER,
  uCUSTOMER,
  uOrmTestDb,
  uOrderDeskProtocol;

const
  KEY = 700;
  ANN = 'Ann';
  BEN = 'Ben';

procedure TRowLockTests.Setup;
begin
  FHandler:= TRowHandler.Create(OrmTestThreadStorage.DataBase);
  OrmTestThreadStorage.DataBase.ExecSQL('DELETE FROM DL_ROW_LOCK WHERE TABLE_NAME = ''CUSTOMER''');
  Expect(HTTP_OK, ANN, ACTION_SAVE, 'Bath');
end;

procedure TRowLockTests.TearDown;
begin
  FHandler.Free;
end;

{ sends the customer with pCity and compares the status of the answer }
procedure TRowLockTests.Expect(pStatus: Integer; const pUser, pAction, pCity, pLock: string);
var
  Row: ImcCUSTOMER;
  Request: TMemoryStream;
  Reply: TMemoryStream;
begin
  Row:= TmcCUSTOMER.Create(nil);
  Row.CUSTOMER_ID:= KEY;
  Row.NAME:= 'Baker';
  Row.CITY:= pCity;
  Reply:= nil;
  Request:= TMemoryStream.Create;
  try
    Reply:= TMemoryStream.Create;
    Assert.IsTrue(Row.WriteTo(Request).Ok);
    Request.Position:= 0;
    FHandler.User:= pUser;
    FHandler.Lock:= pLock;
    Assert.AreEqual(pStatus, FHandler.Handle('CUSTOMER', pAction, Request, Reply), pUser + ' ' + pAction + ' ' + FHandler.Error);
  finally
    Reply.Free;
    Request.Free;
  end;
end;

function TRowLockTests.CityNow: string;
begin
  Result:= OrmTestThreadStorage.DataBase.ExecSQLScalar('SELECT CITY FROM CUSTOMER WHERE CUSTOMER_ID = :P0', [KEY]);
end;

procedure TRowLockTests.SecondUserIsRefused;
begin
  Expect(HTTP_OK, ANN, ACTION_EDIT, '');
  Assert.AreNotEqual('', FHandler.Lock);
  Expect(HTTP_CONFLICT, BEN, ACTION_EDIT, '');
  Assert.AreEqual('Ann edits this row', FHandler.Error);
  Assert.AreEqual('', FHandler.Lock, 'the lock of Ann goes to nobody else');
  Expect(HTTP_CONFLICT, BEN, ACTION_SAVE, 'Hull');
  Expect(HTTP_OK, BEN, ACTION_LOAD, '');
  Assert.AreEqual('Bath', CityNow);
end;

procedure TRowLockTests.SaveAndExitEndsTheLock;
begin
  Expect(HTTP_OK, ANN, ACTION_EDIT, '');
  var Lock: string:= FHandler.Lock;
  Expect(HTTP_OK, ANN, ACTION_SAVE, 'York', Lock);
  Expect(HTTP_OK, ANN, ACTION_RENEW, '', Lock);
  Expect(HTTP_CONFLICT, BEN, ACTION_EDIT, '');
  Expect(HTTP_OK, ANN, ACTION_SAVE_EXIT, 'Leeds', Lock);
  Assert.AreEqual('Leeds', CityNow);
  Expect(HTTP_OK, BEN, ACTION_EDIT, '');
end;

procedure TRowLockTests.ReleasedLockSavesNothing;
begin
  Expect(HTTP_OK, ANN, ACTION_EDIT, '');
  var Lock: string:= FHandler.Lock;
  Expect(HTTP_OK, ANN, ACTION_RELEASE, 'York', Lock);
  Expect(HTTP_OK, BEN, ACTION_EDIT, '');
  Expect(HTTP_CONFLICT, ANN, ACTION_SAVE, 'York', Lock);
  Assert.AreEqual('Bath', CityNow);
end;

initialization
  TDUnitX.RegisterTestFixture(TRowLockTests);

end.
