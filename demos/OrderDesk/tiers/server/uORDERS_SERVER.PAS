unit uORDERS_SERVER;

// ORDERS SERVER-side data service: IDataService<ImcORDERS> through FireDAC on TMicServerDataService
// (uMicServerDataService), which owns the connection, the transactions, the logging and the
// Load / Save / NextID flow. This unit holds the per-table parts only.
// The lock on a record, List and Delete come from TMicServerLockService (uMicServerLockService).

interface

uses
  uMicServerLockService,
  iORDERS,
  uMicThreadStorage,
  iLoggingServiceP;

type
  /// <summary>Server-side data service of table ORDERS.</summary>
  TDataService_ORDERS_SERVER = class(TMicServerLockService<ImcORDERS>)
  protected
    procedure PrepareLoadSql; override;
    procedure PrepareSaveSql; override;
    procedure LoadKeys(const pObj: ImcORDERS); override;
    procedure ReadRow(const pObj: ImcORDERS); override;
    procedure SaveKeys(const pObj: ImcORDERS); override;
    procedure WriteParams(const pObj: ImcORDERS); override;
    function NewRow: ImcORDERS; override;
  public
    /// <summary>The service on a connection holder.</summary>
    /// <param name="pThreadStorage">Connection and transactions of the calling thread.</param>
    /// <param name="ALog">The log.</param>
    constructor Create(const pThreadStorage: IThreadStorage; const ALog: IABZLoggingSys);
  end;

implementation

uses
  System.Classes,
  FireDAC.Stan.Param,
  uORDERS;

procedure TDataService_ORDERS_SERVER.PrepareLoadSql;
begin
{$REGION 'DB-RAD 8A hash=2e720eecba9a3ea0'}
     FQryLoad.SQL.Clear;
     FQryLoad.SQL.Add('SELECT ');
     FQryLoad.SQL.Add('  CUSTOMER_ID AS CUSTOMER_ID,  ORDER_DATE AS ORDER_DATE,  ORDER_ID AS ORDER_ID,  PAID AS PAID');
     FQryLoad.SQL.Add('FROM ORDERS');
     FQryLoad.SQL.Add('  WHERE ( (ORDER_ID = :ORDER_ID)  )');
      FQryLoad.Prepare;
{$ENDREGION 'DB-RAD 8A'}
end;

procedure TDataService_ORDERS_SERVER.PrepareSaveSql;
begin
{$REGION 'DB-RAD 9A hash=d288d5e0a6c9e878'}
    FQrySave.CommandText.Add('UPDATE OR INSERT INTO ORDERS');
    FQrySave.CommandText.Add('  (CUSTOMER_ID, ORDER_DATE, ORDER_ID, PAID)');
    FQrySave.CommandText.Add('  VALUES (:CUSTOMER_ID, :ORDER_DATE, :ORDER_ID, :PAID)');
      FQrySave.Prepare;
{$ENDREGION 'DB-RAD 9A'}
end;

procedure TDataService_ORDERS_SERVER.LoadKeys(const pObj: ImcORDERS);
begin
{$REGION 'DB-RAD 8K hash=050f9427d3f2f199'}
  CheckKeys(['ORDER_ID'], [pObj.ORDER_ID > 0], 'Load');
  FQryLoad.ParamByName('ORDER_ID').AsInteger:= pObj.ORDER_ID;
{$ENDREGION 'DB-RAD 8K'}
end;

procedure TDataService_ORDERS_SERVER.ReadRow(const pObj: ImcORDERS);
begin
{$REGION 'DB-RAD 8 hash=fb766ee840e56018'}
      pObj.CUSTOMER_ID:= FQryLoad.Fields[0].AsInteger ;
      pObj.ORDER_DATE:= FQryLoad.Fields[1].AsDateTime ;
      pObj.ORDER_ID:= FQryLoad.Fields[2].AsInteger ;
      pObj.PAID:= FQryLoad.Fields[3].AsBoolean ;
{$ENDREGION 'DB-RAD 8'}
end;

procedure TDataService_ORDERS_SERVER.SaveKeys(const pObj: ImcORDERS);
begin
{$REGION 'DB-RAD 9K hash=81d06e9d26b2567f'}
  CheckKeys(['ORDER_ID'], [pObj.ORDER_ID > 0], 'Save');
{$ENDREGION 'DB-RAD 9K'}
end;

procedure TDataService_ORDERS_SERVER.WriteParams(const pObj: ImcORDERS);
begin
{$REGION 'DB-RAD 9 hash=fd92f8d49cffbc89'}
      FQrySave.Params[0].Value:= pObj.CUSTOMER_ID ;
      FQrySave.Params[1].Value:= pObj.ORDER_DATE ;
      FQrySave.Params[2].Value:= pObj.ORDER_ID ;
      FQrySave.Params[3].Value:= pObj.PAID ;
{$ENDREGION 'DB-RAD 9'}
end;

function TDataService_ORDERS_SERVER.NewRow: ImcORDERS;
begin
  Result:= TmcORDERS.Create(nil);
end;

constructor TDataService_ORDERS_SERVER.Create(const pThreadStorage: IThreadStorage; const ALog: IABZLoggingSys);
begin
  inherited Create(pThreadStorage, ALog, 'ORDERS', 'ORDERS', '');
end;

end.
