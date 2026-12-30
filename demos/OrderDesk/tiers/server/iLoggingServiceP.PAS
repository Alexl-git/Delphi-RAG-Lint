unit iLoggingServiceP;

{ Written once by drag-lint (repo gen-orm / gen-dataservice --base-units on) and kept when it exists: change it freely.
  What a generated data service tells its caller about its work, and a log that keeps the last error. }

interface

uses
  System.SysUtils;

type
  /// <summary>The severity of a message.</summary>
  TMessageType = (mtInfo, mtWarning, mtError);

  /// <summary>What a data service was doing when it logged.</summary>
  TLogContext = record
    /// <summary>The table.</summary>
    Table: string;
    /// <summary>The SQL statement.</summary>
    Sql: string;
    /// <summary>The FireDAC error code; 0 = none.</summary>
    ErrorCode: Integer;
    /// <summary>The context of one statement.</summary>
    /// <param name="pTable">The table.</param>
    /// <param name="pSql">The statement.</param>
    /// <returns>The context, without an error code.</returns>
    class function ForDB(const pTable, pSql: string): TLogContext; static;
  end;

  /// <summary>Receives the messages of a data service. A service does not raise a database error: it logs it here and its
  /// Load / Save gives False.</summary>
  IABZLoggingSys = interface
    ['{7D3A9C15-4E62-4B0A-95F8-1C6E2D7B8A43}']
    /// <summary>Something to look at; the service goes on.</summary>
    /// <param name="pMsg">The text.</param>
    /// <param name="pContext">The statement.</param>
    procedure Warning(const pMsg: string; const pContext: TLogContext);
    /// <summary>A step of the service.</summary>
    /// <param name="pMsg">The text.</param>
    /// <param name="pContext">The statement.</param>
    procedure Trace(const pMsg: string; const pContext: TLogContext);
    /// <summary>A database error; the transaction is rolled back.</summary>
    /// <param name="pError">The exception, valid during the call.</param>
    /// <param name="pContext">The statement and the error code.</param>
    procedure LogFireDACError(pError: Exception; const pContext: TLogContext);
    /// <summary>Any other error; the transaction is rolled back.</summary>
    /// <param name="pError">The exception, valid during the call.</param>
    /// <param name="pMsg">What the service was doing.</param>
    /// <param name="pContext">The statement.</param>
    procedure LogException(pError: Exception; const pMsg: string; const pContext: TLogContext);
    /// <summary>A transaction was committed.</summary>
    /// <param name="pContext">The statement.</param>
    procedure LogTransactionCommit(const pContext: TLogContext);
    /// <summary>A transaction was rolled back.</summary>
    /// <param name="pMsg">Why.</param>
    /// <param name="pContext">The statement.</param>
    procedure LogTransactionRollback(const pMsg: string; const pContext: TLogContext);
    /// <summary>A message without a statement.</summary>
    /// <param name="pType">Its severity.</param>
    /// <param name="pMsg">The text.</param>
    /// <param name="pLevel">Its detail level; 1 = always of interest.</param>
    procedure LogMessage(pType: TMessageType; const pMsg: string; pLevel: Integer);
  end;

  /// <summary>A log that keeps the text of the last failure and drops the rest. Derive from it, or implement
  /// IABZLoggingSys, to write a file.</summary>
  TLastErrorLog = class(TInterfacedObject, IABZLoggingSys)
  strict private
    FLastError: string;
  public
    /// <summary>Drops the warning.</summary>
    /// <param name="pMsg">The text.</param>
    /// <param name="pContext">The statement.</param>
    procedure Warning(const pMsg: string; const pContext: TLogContext);
    /// <summary>Drops the step.</summary>
    /// <param name="pMsg">The text.</param>
    /// <param name="pContext">The statement.</param>
    procedure Trace(const pMsg: string; const pContext: TLogContext);
    /// <summary>Keeps the message of a database error.</summary>
    /// <param name="pError">The exception.</param>
    /// <param name="pContext">The statement.</param>
    procedure LogFireDACError(pError: Exception; const pContext: TLogContext);
    /// <summary>Keeps the message of any other error.</summary>
    /// <param name="pError">The exception.</param>
    /// <param name="pMsg">What the service was doing.</param>
    /// <param name="pContext">The statement.</param>
    procedure LogException(pError: Exception; const pMsg: string; const pContext: TLogContext);
    /// <summary>Drops the commit.</summary>
    /// <param name="pContext">The statement.</param>
    procedure LogTransactionCommit(const pContext: TLogContext);
    /// <summary>Keeps why the transaction was rolled back, for example because Load found no row; an error behind it has its own
    /// call, which replaces the text.</summary>
    /// <param name="pMsg">Why.</param>
    /// <param name="pContext">The statement.</param>
    procedure LogTransactionRollback(const pMsg: string; const pContext: TLogContext);
    /// <summary>Keeps the text of an error and drops the rest.</summary>
    /// <param name="pType">Its severity.</param>
    /// <param name="pMsg">The text.</param>
    /// <param name="pLevel">Its detail level.</param>
    procedure LogMessage(pType: TMessageType; const pMsg: string; pLevel: Integer);
    /// <summary>The last error since TakeLastError was called.</summary>
    /// <returns>The text, forgotten by the call; '' = no error.</returns>
    function TakeLastError: string;
  end;

implementation

class function TLogContext.ForDB(const pTable, pSql: string): TLogContext;
begin
  Result.Table:= pTable;
  Result.Sql:= pSql;
  Result.ErrorCode:= 0;
end;

procedure TLastErrorLog.Warning(const pMsg: string; const pContext: TLogContext);
begin
  { dropped }
end;

procedure TLastErrorLog.Trace(const pMsg: string; const pContext: TLogContext);
begin
  { dropped }
end;

procedure TLastErrorLog.LogFireDACError(pError: Exception; const pContext: TLogContext);
begin
  FLastError:= Format('%s: %s', [pContext.Table, pError.Message]);
end;

procedure TLastErrorLog.LogException(pError: Exception; const pMsg: string; const pContext: TLogContext);
begin
  FLastError:= Format('%s: %s', [pMsg, pError.Message]);
end;

procedure TLastErrorLog.LogTransactionCommit(const pContext: TLogContext);
begin
  { dropped }
end;

procedure TLastErrorLog.LogTransactionRollback(const pMsg: string; const pContext: TLogContext);
begin
  FLastError:= Format('%s: %s', [pContext.Table, pMsg]);
end;

procedure TLastErrorLog.LogMessage(pType: TMessageType; const pMsg: string; pLevel: Integer);
begin
  case pType of
    mtError: FLastError:= pMsg;
    mtInfo, mtWarning: Trace(pMsg, Default(TLogContext));
  end;
end;

function TLastErrorLog.TakeLastError: string;
begin
  Result:= FLastError;
  FLastError:= '';
end;

end.
