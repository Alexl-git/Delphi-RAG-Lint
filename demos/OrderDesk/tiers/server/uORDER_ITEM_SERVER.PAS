unit uORDER_ITEM_SERVER;

// ORDER_ITEM SERVER-side data service: IDataService<ImcORDER_ITEM> through FireDAC on TMicServerDataService
// (uMicServerDataService), which owns the connection, the transactions, the logging and the
// Load / Save / NextID flow. This unit holds the per-table parts only.
// The lock on a record, List and Delete come from TMicServerLockService (uMicServerLockService).

interface

uses
  uMicServerLockService,
  iORDER_ITEM,
  uMicThreadStorage,
  iLoggingServiceP;

type
  /// <summary>Server-side data service of table ORDER_ITEM.</summary>
  TDataService_ORDER_ITEM_SERVER = class(TMicServerLockService<ImcORDER_ITEM>)
  protected
    procedure PrepareLoadSql; override;
    procedure PrepareSaveSql; override;
    procedure LoadKeys(const pObj: ImcORDER_ITEM); override;
    procedure ReadRow(const pObj: ImcORDER_ITEM); override;
    procedure SaveKeys(const pObj: ImcORDER_ITEM); override;
    procedure WriteParams(const pObj: ImcORDER_ITEM); override;
    function NewRow: ImcORDER_ITEM; override;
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
  Data.FmtBcd,
  uMicColumnValues,
  uORDER_ITEM;

procedure TDataService_ORDER_ITEM_SERVER.PrepareLoadSql;
begin
{$REGION 'DB-RAD 8A hash=0bcf5d62888b867b'}
     FQryLoad.SQL.Clear;
     FQryLoad.SQL.Add('SELECT ');
     FQryLoad.SQL.Add('  ITEM_NO AS ITEM_NO,  ORDER_ID AS ORDER_ID,  PRICE AS PRICE,  PRODUCT AS PRODUCT,  QUANTITY AS QUANTITY');
     FQryLoad.SQL.Add('FROM ORDER_ITEM');
     FQryLoad.SQL.Add('  WHERE ( (ITEM_NO = :ITEM_NO)  AND  (ORDER_ID = :ORDER_ID)  )');
      FQryLoad.Prepare;
{$ENDREGION 'DB-RAD 8A'}
end;

procedure TDataService_ORDER_ITEM_SERVER.PrepareSaveSql;
begin
{$REGION 'DB-RAD 9A hash=58d23a677ce06065'}
    FQrySave.CommandText.Add('UPDATE OR INSERT INTO ORDER_ITEM');
    FQrySave.CommandText.Add('  (ITEM_NO, ORDER_ID, PRICE, PRODUCT, QUANTITY)');
    FQrySave.CommandText.Add('  VALUES (:ITEM_NO, :ORDER_ID, :PRICE, :PRODUCT, :QUANTITY)');
      FQrySave.Prepare;
{$ENDREGION 'DB-RAD 9A'}
end;

procedure TDataService_ORDER_ITEM_SERVER.LoadKeys(const pObj: ImcORDER_ITEM);
begin
{$REGION 'DB-RAD 8K hash=89879cfe85f49e8a'}
  CheckKeys(['ITEM_NO', 'ORDER_ID'], [pObj.ITEM_NO > 0, pObj.ORDER_ID > 0], 'Load');
  FQryLoad.ParamByName('ITEM_NO').AsInteger:= pObj.ITEM_NO;
  FQryLoad.ParamByName('ORDER_ID').AsInteger:= pObj.ORDER_ID;
{$ENDREGION 'DB-RAD 8K'}
end;

procedure TDataService_ORDER_ITEM_SERVER.ReadRow(const pObj: ImcORDER_ITEM);
begin
{$REGION 'DB-RAD 8 hash=be461d1d950e1831'}
      pObj.ITEM_NO:= FQryLoad.Fields[0].AsInteger ;
      pObj.ORDER_ID:= FQryLoad.Fields[1].AsInteger ;
      pObj.PRICE:= FQryLoad.Fields[2].AsBCD ;
      pObj.PRODUCT:= FQryLoad.Fields[3].AsString ;
      pObj.QUANTITY:= FQryLoad.Fields[4].AsInteger ;
{$ENDREGION 'DB-RAD 8'}
end;

procedure TDataService_ORDER_ITEM_SERVER.SaveKeys(const pObj: ImcORDER_ITEM);
begin
{$REGION 'DB-RAD 9K hash=0e0691ac2871e8a0'}
  CheckKeys(['ITEM_NO', 'ORDER_ID'], [pObj.ITEM_NO > 0, pObj.ORDER_ID > 0], 'Save');
{$ENDREGION 'DB-RAD 9K'}
end;

procedure TDataService_ORDER_ITEM_SERVER.WriteParams(const pObj: ImcORDER_ITEM);
begin
{$REGION 'DB-RAD 9 hash=0616e8f90bf8e088'}
      FQrySave.Params[0].Value:= pObj.ITEM_NO ;
      FQrySave.Params[1].Value:= pObj.ORDER_ID ;
      FQrySave.Params[2].Value:= VarFMTBcdCreate(FitBcd(pObj.PRICE, 'PRICE', '21474836.47')) ;
      FQrySave.Params[3].Value:= pObj.PRODUCT ;
      FQrySave.Params[4].Value:= pObj.QUANTITY ;
{$ENDREGION 'DB-RAD 9'}
end;

function TDataService_ORDER_ITEM_SERVER.NewRow: ImcORDER_ITEM;
begin
  Result:= TmcORDER_ITEM.Create(nil);
end;

constructor TDataService_ORDER_ITEM_SERVER.Create(const pThreadStorage: IThreadStorage; const ALog: IABZLoggingSys);
begin
  inherited Create(pThreadStorage, ALog, 'ORDER_ITEM', 'ORDER_ITEM', '');
end;

end.
