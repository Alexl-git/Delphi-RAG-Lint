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
  uMicThreadStorage,
  uMicServerLockService;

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

  /// <summary>Loads, locks and saves rows of the three tables on one connection.</summary>
  /// <remarks>Not thread-safe: one connection and one handler per request. Free the handler before the connection.</remarks>
  TRowHandler = class
  strict private
    FConnection: TFDConnection;
    FError: string;
    FUser: string;
    FLock: string;
    function Refuse(pStatus: Integer; const pError: string): Integer;
    function Edit<I: IMicObject>(const pRow: I; const pService: ILockDataService<I>; out pError: string): TRowLockState;
    function Carry<I: IMicObject>(const pRow: I; const pData: IDataService<I>; const pService: ILockDataService<I>; const pAction: string;
      out pReason: string): TRowLockState;
    function Status(pState: TRowLockState; const pReason: string; pLog: TRequestLog): Integer;
    function Answer<I: IMicObject>(const pRow: I; const pData: IDataService<I>; const pService: ILockDataService<I>; pLog: TRequestLog; const pAction: string;
      pRequest, pReply: TStream): Integer;
    function Customer(const pStorage: IThreadStorage; const pAction: string; pRequest, pReply: TStream): Integer;
    function Order(const pStorage: IThreadStorage; const pAction: string; pRequest, pReply: TStream): Integer;
    function OrderItem(const pStorage: IThreadStorage; const pAction: string; pRequest, pReply: TStream): Integer;
  public
    /// <summary>A handler on a connection.</summary>
    /// <param name="pConnection">The connection; not owned.</param>
    constructor Create(pConnection: TFDConnection);
    /// <summary>Loads, locks or saves one row.</summary>
    /// <param name="pTable">CUSTOMER, ORDERS or ORDER_ITEM.</param>
    /// <param name="pAction">One of the ACTION_ constants. ACTION_SAVE without Lock saves a row that was not opened for editing.</param>
    /// <param name="pRequest">The row the client sent, at its start. For a load only its key columns count.</param>
    /// <param name="pReply">Gets the row when the result is HTTP_OK, nothing otherwise.</param>
    /// <returns>HTTP_OK, HTTP_NOT_FOUND, HTTP_CONFLICT, HTTP_BAD_REQUEST or HTTP_FAILED.</returns>
    function Handle(const pTable, pAction: string; pRequest, pReply: TStream): Integer;
    /// <summary>Why the last Handle did not give HTTP_OK; '' when it did.</summary>
    property Error: string read FError;
    /// <summary>The user who sends the request; the others read this name when they want the same row.</summary>
    property User: string read FUser write FUser;
    /// <summary>The lock: ACTION_EDIT sets it, the later requests about the row need it.</summary>
    property Lock: string read FLock write FLock;
  end;

implementation

uses
  System.StrUtils,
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

{ the station is '': HTTP does not tell whether a client still runs, so no lock can be removed before it ends }
function TRowHandler.Edit<I>(const pRow: I; const pService: ILockDataService<I>; out pError: string): TRowLockState;
var
  Lock: TRowLock;
begin
  Result:= pService.LoadForEdit(pRow, FUser, '', Lock);
  FLock:= Lock.Token;
  pError:= if Result = rlsHeldByOther then Lock.LockedBy + ' edits this row' else '';
end;

{ does what pAction, which Answer knows, says }
function TRowHandler.Carry<I>(const pRow: I; const pData: IDataService<I>; const pService: ILockDataService<I>; const pAction: string;
  out pReason: string): TRowLockState;
var
  Left: Double;
begin
  pReason:= '';
  if pAction = ACTION_LOAD then
    Result:= if pData.Load(pRow) then rlsDone else rlsNotFound
  else if pAction = ACTION_EDIT then
    Result:= Edit<I>(pRow, pService, pReason)
  else if pAction = ACTION_SAVE_EXIT then
    Result:= pService.SaveAndRelease(pRow, FLock)
  else if pAction = ACTION_RENEW then
    Result:= pService.Renew(pRow, FLock, Left)
  else if pAction = ACTION_RELEASE then
    Result:= pService.Release(pRow, FLock)
  else if FLock <> '' then
    Result:= pService.SaveLocked(pRow, FLock)
  else
    Result:= if pData.Save(pRow) then rlsDone else rlsHeldByOther;
end;

function TRowHandler.Status(pState: TRowLockState; const pReason: string; pLog: TRequestLog): Integer;
begin
  if pLog.Failed then
    Exit(Refuse(HTTP_FAILED, pLog.TakeLastError));
  case pState of
    rlsDone: Result:= HTTP_OK;
    rlsNotFound: Result:= Refuse(HTTP_NOT_FOUND, 'no such row');
    rlsLost: Result:= Refuse(HTTP_CONFLICT, 'your lock on this row is lost: load it again');
    rlsChanged: Result:= Refuse(HTTP_CONFLICT, 'the row was changed by another program: load it again');
    rlsHeldByOther: Result:= Refuse(HTTP_CONFLICT, if pReason = '' then 'another user edits this row' else pReason);
  else
    Result:= Refuse(HTTP_FAILED, 'the lock table does not answer');
  end;
end;

function TRowHandler.Answer<I>(const pRow: I; const pData: IDataService<I>; const pService: ILockDataService<I>; pLog: TRequestLog;
  const pAction: string; pRequest, pReply: TStream): Integer;
var
  Outcome: TMicStreamResult;
  Reason: string;
begin
  if not MatchStr(pAction, [ACTION_LOAD, ACTION_EDIT, ACTION_SAVE, ACTION_SAVE_EXIT, ACTION_RENEW, ACTION_RELEASE]) then
    Exit(Refuse(HTTP_BAD_REQUEST, 'unknown action ' + pAction));
  Outcome:= pRow.ReadFrom(pRequest);
  if not Outcome.Ok then
    Exit(Refuse(HTTP_BAD_REQUEST, Outcome.Msg));
  Result:= Status(Carry<I>(pRow, pData, pService, pAction, Reason), Reason, pLog);
  if Result <> HTTP_OK then
    Exit;
  Outcome:= pRow.WriteTo(pReply);
  if not Outcome.Ok then
    Result:= Refuse(HTTP_FAILED, Outcome.Msg);
end;

{ the three below are the same but for the table: this is what a further table costs on the server }

function TRowHandler.Customer(const pStorage: IThreadStorage; const pAction: string; pRequest, pReply: TStream): Integer;
begin
  var Log: TRequestLog:= TRequestLog.Create;
  var LogRef: IABZLoggingSys:= Log;
  var Row: ImcCUSTOMER:= TmcCUSTOMER.Create(nil);
  var Service: TDataService_CUSTOMER_SERVER:= TDataService_CUSTOMER_SERVER.Create(pStorage, LogRef);
  var Data: IDataService<ImcCUSTOMER>:= Service;
  Result:= Answer<ImcCUSTOMER>(Row, Data, Service, Log, pAction, pRequest, pReply);
end;

function TRowHandler.Order(const pStorage: IThreadStorage; const pAction: string; pRequest, pReply: TStream): Integer;
begin
  var Log: TRequestLog:= TRequestLog.Create;
  var LogRef: IABZLoggingSys:= Log;
  var Row: ImcORDERS:= TmcORDERS.Create(nil);
  var Service: TDataService_ORDERS_SERVER:= TDataService_ORDERS_SERVER.Create(pStorage, LogRef);
  var Data: IDataService<ImcORDERS>:= Service;
  Result:= Answer<ImcORDERS>(Row, Data, Service, Log, pAction, pRequest, pReply);
end;

function TRowHandler.OrderItem(const pStorage: IThreadStorage; const pAction: string; pRequest, pReply: TStream): Integer;
begin
  var Log: TRequestLog:= TRequestLog.Create;
  var LogRef: IABZLoggingSys:= Log;
  var Row: ImcORDER_ITEM:= TmcORDER_ITEM.Create(nil);
  var Service: TDataService_ORDER_ITEM_SERVER:= TDataService_ORDER_ITEM_SERVER.Create(pStorage, LogRef);
  var Data: IDataService<ImcORDER_ITEM>:= Service;
  Result:= Answer<ImcORDER_ITEM>(Row, Data, Service, Log, pAction, pRequest, pReply);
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
