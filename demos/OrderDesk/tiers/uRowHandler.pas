unit uRowHandler;

{ Answers one request with the generated classes and services. It knows nothing of HTTP but the status codes,
  so the tests call it without a network. }

interface

uses
  System.Classes,
  System.SysUtils,
  FireDAC.Comp.Client,
  IuMicObject,
  iLoggingServiceP,
  uMicThreadStorage;

type
  /// <summary>A log that also tells a failure from a row that does not exist: Load gives False for both.</summary>
  TRequestLog = class(TLastErrorLog, IABZLoggingSys)
  strict private
    FFailed: Boolean;
  public
    /// <summary>Notes a failure and keeps its text.</summary>
    /// <param name="pError">The exception.</param>
    /// <param name="pContext">The statement.</param>
    procedure LogFireDACError(pError: Exception; const pContext: TLogContext);
    /// <summary>Notes a failure and keeps its text.</summary>
    /// <param name="pError">The exception.</param>
    /// <param name="pMsg">What the service was doing.</param>
    /// <param name="pContext">The statement.</param>
    procedure LogException(pError: Exception; const pMsg: string; const pContext: TLogContext);
    /// <summary>True when an error was logged.</summary>
    property Failed: Boolean read FFailed;
  end;

  /// <summary>Loads and saves rows of the three tables on one connection.</summary>
  /// <remarks>Not thread-safe: one connection and one handler per request. Free the handler before the connection.</remarks>
  TRowHandler = class
  strict private
    FConnection: TFDConnection;
    FError: string;
    function Refuse(pStatus: Integer; const pError: string): Integer;
    function Answer<I: IMicObject>(const pRow: I; const pService: IDataService<I>; pLog: TRequestLog; const pAction: string;
      pRequest, pReply: TStream): Integer;
    function Customer(const pStorage: IThreadStorage; const pAction: string; pRequest, pReply: TStream): Integer;
    function Order(const pStorage: IThreadStorage; const pAction: string; pRequest, pReply: TStream): Integer;
    function OrderItem(const pStorage: IThreadStorage; const pAction: string; pRequest, pReply: TStream): Integer;
  public
    /// <summary>A handler on a connection.</summary>
    /// <param name="pConnection">The connection; not owned.</param>
    constructor Create(pConnection: TFDConnection);
    /// <summary>Loads or saves one row.</summary>
    /// <param name="pTable">CUSTOMER, ORDERS or ORDER_ITEM.</param>
    /// <param name="pAction">ACTION_LOAD or ACTION_SAVE.</param>
    /// <param name="pRequest">The row the client sent, at its start. For a load only its key columns count.</param>
    /// <param name="pReply">Gets the row when the result is HTTP_OK, nothing otherwise.</param>
    /// <returns>HTTP_OK, HTTP_NOT_FOUND, HTTP_BAD_REQUEST or HTTP_FAILED.</returns>
    function Handle(const pTable, pAction: string; pRequest, pReply: TStream): Integer;
    /// <summary>Why the last Handle did not give HTTP_OK; '' when it did.</summary>
    property Error: string read FError;
  end;

implementation

uses
  uMicStreamTypes,
  uOrderDeskProtocol,
  iCUSTOMER,
  uCUSTOMER,
  uCUSTOMER_SERVER,
  iORDERS,
  uORDERS,
  uORDERS_SERVER,
  iORDER_ITEM,
  uORDER_ITEM,
  uORDER_ITEM_SERVER;

procedure TRequestLog.LogFireDACError(pError: Exception; const pContext: TLogContext);
begin
  FFailed:= True;
  inherited LogFireDACError(pError, pContext);
end;

procedure TRequestLog.LogException(pError: Exception; const pMsg: string; const pContext: TLogContext);
begin
  FFailed:= True;
  inherited LogException(pError, pMsg, pContext);
end;

constructor TRowHandler.Create(pConnection: TFDConnection);
begin
  inherited Create;
  FConnection:= pConnection;
end;

function TRowHandler.Refuse(pStatus: Integer; const pError: string): Integer;
begin
  FError:= pError;
  Result:= pStatus;
end;

function TRowHandler.Answer<I>(const pRow: I; const pService: IDataService<I>; pLog: TRequestLog; const pAction: string;
  pRequest, pReply: TStream): Integer;
var
  Outcome: TMicStreamResult;
  Done: Boolean;
begin
  Outcome:= pRow.ReadFrom(pRequest);
  if not Outcome.Ok then
    Exit(Refuse(HTTP_BAD_REQUEST, Outcome.Msg));
  if pAction = ACTION_LOAD then
    Done:= pService.Load(pRow)
  else if pAction = ACTION_SAVE then
    Done:= pService.Save(pRow)
  else
    Exit(Refuse(HTTP_BAD_REQUEST, 'unknown action ' + pAction));
  if not Done then
    Exit(Refuse(if pLog.Failed then HTTP_FAILED else HTTP_NOT_FOUND, pLog.TakeLastError));
  Outcome:= pRow.WriteTo(pReply);
  if not Outcome.Ok then
    Exit(Refuse(HTTP_FAILED, Outcome.Msg));
  Result:= HTTP_OK;
end;

{ the three below are the same but for the table: this is what a further table costs on the server }

function TRowHandler.Customer(const pStorage: IThreadStorage; const pAction: string; pRequest, pReply: TStream): Integer;
begin
  var Log: TRequestLog:= TRequestLog.Create;
  var LogRef: IABZLoggingSys:= Log;
  var Row: ImcCUSTOMER:= TmcCUSTOMER.Create(nil);
  var Service: IDataService<ImcCUSTOMER>:= TDataService_CUSTOMER_SERVER.Create(pStorage, LogRef);
  Result:= Answer<ImcCUSTOMER>(Row, Service, Log, pAction, pRequest, pReply);
end;

function TRowHandler.Order(const pStorage: IThreadStorage; const pAction: string; pRequest, pReply: TStream): Integer;
begin
  var Log: TRequestLog:= TRequestLog.Create;
  var LogRef: IABZLoggingSys:= Log;
  var Row: ImcORDERS:= TmcORDERS.Create(nil);
  var Service: IDataService<ImcORDERS>:= TDataService_ORDERS_SERVER.Create(pStorage, LogRef);
  Result:= Answer<ImcORDERS>(Row, Service, Log, pAction, pRequest, pReply);
end;

function TRowHandler.OrderItem(const pStorage: IThreadStorage; const pAction: string; pRequest, pReply: TStream): Integer;
begin
  var Log: TRequestLog:= TRequestLog.Create;
  var LogRef: IABZLoggingSys:= Log;
  var Row: ImcORDER_ITEM:= TmcORDER_ITEM.Create(nil);
  var Service: IDataService<ImcORDER_ITEM>:= TDataService_ORDER_ITEM_SERVER.Create(pStorage, LogRef);
  Result:= Answer<ImcORDER_ITEM>(Row, Service, Log, pAction, pRequest, pReply);
end;

function TRowHandler.Handle(const pTable, pAction: string; pRequest, pReply: TStream): Integer;
var
  Storage: IThreadStorage;
begin
  FError:= '';
  Storage:= TMicThreadStorage.Create(FConnection);
  if pTable = 'CUSTOMER' then
    Result:= Customer(Storage, pAction, pRequest, pReply)
  else if pTable = 'ORDERS' then
    Result:= Order(Storage, pAction, pRequest, pReply)
  else if pTable = 'ORDER_ITEM' then
    Result:= OrderItem(Storage, pAction, pRequest, pReply)
  else
    Result:= Refuse(HTTP_BAD_REQUEST, 'unknown table ' + pTable);
end;

end.
