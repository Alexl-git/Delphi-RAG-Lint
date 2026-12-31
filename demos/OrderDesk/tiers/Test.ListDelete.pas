unit Test.ListDelete;

{ List and Delete of the data services (repo gen-dataservice --list-delete), against the test database. }

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TDataService_CUSTOMER_SERVER: the rows of the table as objects, and one of them deleted.</summary>
  [TestFixture]
  TListDeleteTests = class
  public
    /// <summary>A saved customer is in the list that asks for its key, with its columns.</summary>
    [Test]
    procedure ListHoldsTheSavedRow;
    /// <summary>Delete removes that row; a second Delete finds none and returns False.</summary>
    [Test]
    procedure DeleteRemovesTheRowOnce;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  System.Variants,
  iCUSTOMER,
  uCUSTOMER,
  uCUSTOMER_SERVER,
  uOrmTestDb,
  Test.BinRoundTrip.CUSTOMER;

const
  BY_KEY = 'WHERE CUSTOMER_ID = :CUSTOMER_ID';

{ a filled customer of pHolder, saved through pService: the only row with its key }
function SavedRow(pHolder: TComponent; pService: TDataService_CUSTOMER_SERVER): TmcCUSTOMER;
begin
  { owned by pHolder, so an interface reference does not free it }
  Result:= TmcCUSTOMER.Create(pHolder);
  TOrmFixtureCUSTOMER.Fill(Result);
  OrmTestThreadStorage.DataBase.ExecSQL('DELETE FROM CUSTOMER WHERE CUSTOMER_ID = :P0', [Result.CUSTOMER_ID]);
  Assert.IsTrue(pService.Save(Result), 'not saved');
end;

procedure TListDeleteTests.ListHoldsTheSavedRow;
var
  Holder: TComponent;
  Service: TDataService_CUSTOMER_SERVER;
  Sent: TmcCUSTOMER;
  Rows: TArray<ImcCUSTOMER>;
begin
  Holder:= TComponent.Create(nil);
  Service:= TDataService_CUSTOMER_SERVER.Create(OrmTestThreadStorage, OrmTestLog);
  try
    Sent:= SavedRow(Holder, Service);
    Assert.IsTrue(Service.List(BY_KEY, [Sent.CUSTOMER_ID], Rows), 'the list failed');
    Assert.AreEqual(1, Integer(Length(Rows)));
    Assert.AreEqual(Sent.NAME, Rows[0].NAME);
  finally
    Service.Free;
    Holder.Free;
  end;
end;

procedure TListDeleteTests.DeleteRemovesTheRowOnce;
var
  Holder: TComponent;
  Service: TDataService_CUSTOMER_SERVER;
  Sent: TmcCUSTOMER;
  Rows: TArray<ImcCUSTOMER>;
begin
  Holder:= TComponent.Create(nil);
  Service:= TDataService_CUSTOMER_SERVER.Create(OrmTestThreadStorage, OrmTestLog);
  try
    Sent:= SavedRow(Holder, Service);
    Assert.IsTrue(Service.Delete(Sent), 'not deleted');
    Assert.IsTrue(Service.List(BY_KEY, [Sent.CUSTOMER_ID], Rows), 'the list failed');
    Assert.AreEqual(0, Integer(Length(Rows)));
    Assert.IsFalse(Service.Delete(Sent), 'a row that is gone was deleted again');
  finally
    Service.Free;
    Holder.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TListDeleteTests);

end.
