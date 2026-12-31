unit uCUSTOMER_SERVER;

// CUSTOMER SERVER-side data service: IDataService<ImcCUSTOMER> through FireDAC on TMicServerDataService
// (uMicServerDataService), which owns the connection, the transactions, the logging and the
// Load / Save / NextID flow. This unit holds the per-table parts only.
// The lock on a record, List and Delete come from TMicServerLockService (uMicServerLockService).

interface

uses
  uMicServerLockService,
  iCUSTOMER,
  uMicThreadStorage,
  iLoggingServiceP;

type
  /// <summary>Server-side data service of table CUSTOMER.</summary>
  TDataService_CUSTOMER_SERVER = class(TMicServerLockService<ImcCUSTOMER>)
  protected
    procedure PrepareLoadSql; override;
    procedure PrepareSaveSql; override;
    procedure LoadKeys(const pObj: ImcCUSTOMER); override;
    procedure ReadRow(const pObj: ImcCUSTOMER); override;
    procedure SaveKeys(const pObj: ImcCUSTOMER); override;
    procedure WriteParams(const pObj: ImcCUSTOMER); override;
    function NewRow: ImcCUSTOMER; override;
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
  uCUSTOMER;

procedure TDataService_CUSTOMER_SERVER.PrepareLoadSql;
begin
{$REGION 'DB-RAD 8A hash=036fab3108f56f99'}
     FQryLoad.SQL.Clear;
     FQryLoad.SQL.Add('SELECT ');
     FQryLoad.SQL.Add('  CITY AS CITY,  CREDIT_LIMIT AS CREDIT_LIMIT,  CUSTOMER_ID AS CUSTOMER_ID,  EMAIL AS EMAIL,  GRADE AS GRADE,  NAME AS NAME');
     FQryLoad.SQL.Add('FROM CUSTOMER');
     FQryLoad.SQL.Add('  WHERE ( (CUSTOMER_ID = :CUSTOMER_ID)  )');
      FQryLoad.Prepare;
{$ENDREGION 'DB-RAD 8A'}
end;

procedure TDataService_CUSTOMER_SERVER.PrepareSaveSql;
begin
{$REGION 'DB-RAD 9A hash=5236d983fa15153f'}
    FQrySave.CommandText.Add('UPDATE OR INSERT INTO CUSTOMER');
    FQrySave.CommandText.Add('  (CITY, CREDIT_LIMIT, CUSTOMER_ID, EMAIL, GRADE, NAME)');
    FQrySave.CommandText.Add('  VALUES (:CITY, :CREDIT_LIMIT, :CUSTOMER_ID, :EMAIL, :GRADE, :NAME)');
      FQrySave.Prepare;
{$ENDREGION 'DB-RAD 9A'}
end;

procedure TDataService_CUSTOMER_SERVER.LoadKeys(const pObj: ImcCUSTOMER);
begin
{$REGION 'DB-RAD 8K hash=5a338b32cef1c57e'}
  CheckKeys(['CUSTOMER_ID'], [pObj.CUSTOMER_ID > 0], 'Load');
  FQryLoad.ParamByName('CUSTOMER_ID').AsInteger:= pObj.CUSTOMER_ID;
{$ENDREGION 'DB-RAD 8K'}
end;

procedure TDataService_CUSTOMER_SERVER.ReadRow(const pObj: ImcCUSTOMER);
begin
{$REGION 'DB-RAD 8 hash=9e740daf55ad40bb'}
      pObj.CITY:= FQryLoad.Fields[0].AsString ;
      pObj.CREDIT_LIMIT:= FQryLoad.Fields[1].AsBCD ;
      pObj.CUSTOMER_ID:= FQryLoad.Fields[2].AsInteger ;
      pObj.EMAIL:= FQryLoad.Fields[3].AsString ;
      pObj.GRADE:= FQryLoad.Fields[4].AsInteger ;
      pObj.NAME:= FQryLoad.Fields[5].AsString ;
{$ENDREGION 'DB-RAD 8'}
end;

procedure TDataService_CUSTOMER_SERVER.SaveKeys(const pObj: ImcCUSTOMER);
begin
{$REGION 'DB-RAD 9K hash=85b8a72c140a0934'}
  CheckKeys(['CUSTOMER_ID'], [pObj.CUSTOMER_ID > 0], 'Save');
{$ENDREGION 'DB-RAD 9K'}
end;

procedure TDataService_CUSTOMER_SERVER.WriteParams(const pObj: ImcCUSTOMER);
begin
{$REGION 'DB-RAD 9 hash=20db7f30b6573be8'}
      FQrySave.Params[0].Value:= pObj.CITY ;
      FQrySave.Params[1].Value:= VarFMTBcdCreate(FitBcd(pObj.CREDIT_LIMIT, 'CREDIT_LIMIT', '21474836.47')) ;
      FQrySave.Params[2].Value:= pObj.CUSTOMER_ID ;
      FQrySave.Params[3].Value:= pObj.EMAIL ;
      if SmallInt(pObj.GRADE) <> pObj.GRADE then System.Error(reRangeError);
      FQrySave.Params[4].Value:= pObj.GRADE ;
      FQrySave.Params[5].Value:= pObj.NAME ;
{$ENDREGION 'DB-RAD 9'}
end;

function TDataService_CUSTOMER_SERVER.NewRow: ImcCUSTOMER;
begin
  Result:= TmcCUSTOMER.Create(nil);
end;

constructor TDataService_CUSTOMER_SERVER.Create(const pThreadStorage: IThreadStorage; const ALog: IABZLoggingSys);
begin
  inherited Create(pThreadStorage, ALog, 'CUSTOMER', 'CUSTOMER', '');
end;

end.
