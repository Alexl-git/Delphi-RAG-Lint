unit uMicServerListService;

{ Written once by drag-lint (repo gen-dataservice --list-delete) and kept when it exists: change it freely.
  List and Delete of the server data services. Both take their statement from the SELECT the unit of the table prepares for Load
  (region 8A), so they follow each column and key that update-orm brings into it. }

interface

uses
  IuMicObject,
  uMicServerDataService,
  iLoggingServiceP,
  FireDAC.Comp.Client,
  System.SysUtils,
  uMicThreadStorage;

type
  /// <summary>A data service that also lists and deletes the rows of its table.</summary>
  /// <remarks>Without a GUID, as the interface it extends: it would be the same one for every table. Take it from the class.</remarks>
  IListDataService<I: IMicObject> = interface(IDataService<I>)
    /// <summary>Reads the rows of the table.</summary>
    /// <param name="pFilter">What stands behind FROM: 'WHERE CITY = :CITY ORDER BY NAME'; '' = every row, in any order. It becomes a part of the
    /// statement: write a parameter for each value, never the value itself.</param>
    /// <param name="pValues">The values of the parameters, in the order they stand in pFilter.</param>
    /// <param name="pRows">The rows, each an object of its own; nil when no row fits or the call failed.</param>
    /// <returns>True when the table was read, also without a row; False on a failure (logged).</returns>
    /// <remarks>All rows are in memory at once: limit a large table in pFilter, for example with ROWS 1 TO 200.</remarks>
    function List(const pFilter: string; const pValues: TArray<Variant>; out pRows: TArray<I>): Boolean;
    /// <summary>Deletes the row whose key columns pObj has.</summary>
    /// <param name="pObj">An object with the key; its other columns do not count, and it keeps its values.</param>
    /// <returns>True when the row was deleted; False when there is none, or on a failure (logged): a key column is not set, or another row refers
    /// to this one.</returns>
    function Delete(const pObj: I): Boolean;
  end;

  /// <summary>Server-side data service of one table with List and Delete, one transaction per call.</summary>
  /// <remarks>Not thread-safe: one instance per thread storage. A descendant implements NewRow and the methods of
  /// TMicServerDataService.</remarks>
  TMicServerListService<I: IMicObject> = class(TMicServerDataService<I>, IListDataService<I>)
  strict private
    FListLog: IABZLoggingSys;
    FListContext: TLogContext;
    FListTable: string;
    FSelect: string;
    FDelete: string;
    procedure SplitLoadSql;
    procedure UseSql(const pSql: string);
    procedure OnOwnQuery(pTransaction: TFDCustomTransaction; const pWork: TFunc<Boolean>; out pDone: Boolean);
    procedure CallFailed(pError: Exception; pTransaction: TFDCustomTransaction; const pWhat: string);
    procedure InTransaction(pTransaction: TFDCustomTransaction; const pWhat: string; const pWork: TFunc<Boolean>; out pDone: Boolean);
  protected
    /// <summary>A new, empty object of the table.</summary>
    /// <returns>The object; the reference owns it.</returns>
    function NewRow: I; virtual; abstract;
  public
    /// <summary>A service of one table; nothing is prepared until the first call.</summary>
    /// <param name="pThreadStorage">Connection and transactions of the calling thread.</param>
    /// <param name="pLog">The log; must not be nil.</param>
    /// <param name="pTableName">The table as the repository names it.</param>
    /// <param name="pTableId">The table as an identifier: log context and query names.</param>
    /// <param name="pGenName">Its Firebird generator; '' when the key has none.</param>
    constructor Create(const pThreadStorage: IThreadStorage; const pLog: IABZLoggingSys;
      const pTableName, pTableId, pGenName: string);
    /// <summary>Reads the rows of the table.</summary>
    /// <param name="pFilter">What stands behind FROM; '' = every row.</param>
    /// <param name="pValues">The values of the parameters of pFilter.</param>
    /// <param name="pRows">The rows; nil when no row fits or the call failed.</param>
    /// <returns>True when the table was read; False on a failure (logged).</returns>
    function List(const pFilter: string; const pValues: TArray<Variant>; out pRows: TArray<I>): Boolean;
    /// <summary>Deletes the row whose key columns pObj has.</summary>
    /// <param name="pObj">An object with the key.</param>
    /// <returns>True when the row was deleted; False when there is none, or on a failure (logged).</returns>
    function Delete(const pObj: I): Boolean;
  end;

implementation

uses
  System.Classes,
  Data.DB,
  FireDAC.Stan.Intf,
  uMicColumnValues,
  FireDAC.Stan.Error,
  System.Generics.Collections,
  FireDAC.Stan.Param;

{ takes the SELECT of the unit of the table apart: what stands before its WHERE line, and FROM with that line for the DELETE }
procedure TMicServerListService<I>.SplitLoadSql;
const
  WORD_WHERE = 'WHERE ';
  WORD_FROM = 'FROM ';
var
  Lines: TStrings;
  Last: Integer;
begin
  if FSelect <> '' then
    Exit;
  PrepareLoadSql;
  Lines:= FQryLoad.SQL;
  Last:= Lines.Count - 1;
  while (Last > 0) and (Lines[Last].Trim = '') do
    Dec(Last);
  if (Last > 0) and Lines[Last].TrimLeft.StartsWith(WORD_WHERE, {IgnoreCase=}True) and
    Lines[Last - 1].TrimLeft.StartsWith(WORD_FROM, {IgnoreCase=}True) then
  begin
    FDelete:= 'DELETE ' + Lines[Last - 1].Trim + sLineBreak + Lines[Last].Trim;
    Dec(Last);
  end
  else if FQryLoad.Params.Count > 0 then
    raise EDatabaseError.CreateFmt('%s: List and Delete need FROM and WHERE of region 8A on the last two lines of the statement', [FListTable]);
  while Lines.Count > Last + 1 do
    Lines.Delete(Last + 1);
  { the text of the query can end without a line break }
  FSelect:= Lines.Text.TrimRight + sLineBreak;
end;

procedure TMicServerListService<I>.UseSql(const pSql: string);
begin
  FListContext:= TLogContext.ForDB(FListTable, pSql);
  FQryLoad.SQL.Text:= pSql;
  FQryLoad.Prepare;
end;

{ PrepareLoadSql, LoadKeys and ReadRow work on FQryLoad: while pWork runs it is a query of its own, and the one of Load stays prepared }
procedure TMicServerListService<I>.OnOwnQuery(pTransaction: TFDCustomTransaction; const pWork: TFunc<Boolean>; out pDone: Boolean);
var
  LoadQuery: TFDQuery;
begin
  LoadQuery:= FQryLoad;
  FQryLoad:= TFDQuery.Create(nil);
  try
    FQryLoad.Connection:= ThreadStorage.DataBase;
    FQryLoad.Transaction:= pTransaction;
    { as in the base class: a letter outside the BMP takes two characters }
    FQryLoad.FormatOptions.OwnMapRules:= True;
    FQryLoad.FormatOptions.MapRules.Add(dtWideString, dtWideMemo);
    SplitLoadSql;
    pDone:= pWork();
  finally
    FQryLoad.Free;
    FQryLoad:= LoadQuery;
  end;
end;

{ rolls back and logs, as Load and Save do; nothing is raised }
procedure TMicServerListService<I>.CallFailed(pError: Exception; pTransaction: TFDCustomTransaction; const pWhat: string);
begin
  ClearClientError(ThreadStorage.DataBase);
  try
    if pTransaction.Active then
      pTransaction.Rollback;
  except
    on ERollback: Exception do
      FListLog.LogException(ERollback, 'Rollback failed after ' + pWhat + ' error', FListContext);
  end;
  if pError is EFDException then
  begin
    FListContext.ErrorCode:= EFDException(pError).FDCode;
    FListLog.LogFireDACError(pError, FListContext);
  end
  else
    FListLog.LogException(pError, Format('Unexpected error in %s %s', [FListTable, pWhat]), FListContext);
end;

{ pDone: the answer of pWork; False when it failed. No row to delete is an answer too: nothing was changed, and nothing is an error }
procedure TMicServerListService<I>.InTransaction(pTransaction: TFDCustomTransaction; const pWhat: string; const pWork: TFunc<Boolean>; out pDone: Boolean);
begin
  FListContext:= TLogContext.ForDB(FListTable, pWhat);
  FListLog.Trace(pWhat + ' Start', FListContext);
  try
    if not ThreadStorage.DataBase.Connected then
      ThreadStorage.DataBase.Open;
    pTransaction.StartTransaction;  // dl:ok begin-end-pair-not-in-finally@edcb -- REVIEWED 2026-12-30 drag-lint: CallFailed in the handler below rolls back
    OnOwnQuery(pTransaction, pWork, pDone);
    pTransaction.Commit;
    FListLog.LogTransactionCommit(FListContext);
  except
    on E: Exception do
    begin
      CallFailed(E, pTransaction, pWhat);
      pDone:= False;
    end;
  end;
end;

constructor TMicServerListService<I>.Create(const pThreadStorage: IThreadStorage; const pLog: IABZLoggingSys;
  const pTableName, pTableId, pGenName: string);
begin
  inherited Create(pThreadStorage, pLog, pTableName, pTableId, pGenName);
  FListLog:= pLog;
  FListTable:= pTableName;
end;

function TMicServerListService<I>.List(const pFilter: string; const pValues: TArray<Variant>; out pRows: TArray<I>): Boolean;
var
  Found: TArray<I>;
begin
  Found:= nil;
  InTransaction(ThreadStorage.Transaction, 'List', function: Boolean
    var
      Rows: TList<I>;
      Row: I;
      Number: Integer;
    begin
      UseSql(FSelect + pFilter);
      if FQryLoad.Params.Count <> Length(pValues) then
        raise EDatabaseError.CreateFmt('%s: the filter has %d parameters, and %d values were given', [FListTable, FQryLoad.Params.Count, Length(pValues)]);
      for Number:= 0 to High(pValues) do
        FQryLoad.Params[Number].Value:= pValues[Number];
      FQryLoad.Open;
      Rows:= TList<I>.Create;
      try
        while not FQryLoad.Eof do
        begin
          Row:= NewRow;
          ReadRow(Row);
          Row.Modified:= False;
          Rows.Add(Row);
          FQryLoad.Next;
        end;
        Found:= Rows.ToArray;
      finally
        Rows.Free;
      end;
      Result:= True;
    end, Result);
  pRows:= if Result then Found else nil;
end;

function TMicServerListService<I>.Delete(const pObj: I): Boolean;
begin
  InTransaction(ThreadStorage.UpdateTransaction, 'Delete', function: Boolean
    begin
      if FDelete = '' then
        raise EDatabaseError.CreateFmt('%s has no key, so Delete cannot tell which row is meant', [FListTable]);
      UseSql(FDelete);
      LoadKeys(pObj);
      FQryLoad.ExecSQL;
      if FQryLoad.RowsAffected > 1 then
        raise EDatabaseError.CreateFmt('%s: %d rows have this key, none was deleted', [FListTable, FQryLoad.RowsAffected]);
      Result:= FQryLoad.RowsAffected = 1;
    end, Result);
end;

end.
