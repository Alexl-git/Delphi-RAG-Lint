unit uMicServerLockService;

{ Written once by drag-lint (repo gen-dataservice --row-lock) and kept when it exists: change it freely.
  A lock on one record, for the time a user edits it. It is a row of the table DL_ROW_LOCK (dl_row_lock.sql), so no transaction stays open
  while the user types. It ends by itself when it is not renewed, and it is checked again in the transaction of the save. The key comes from the
  SELECT the unit of the table prepares for Load (region 8A). Needs Firebird 4 or later. }

interface

uses
  IuMicObject,
  uMicServerListService,
  iLoggingServiceP,
  System.Generics.Collections,
  FireDAC.Comp.Client,
  FireDAC.Stan.Error,
  FireDAC.Stan.Param,
  System.SysUtils,
  uMicThreadStorage;

const
  /// <summary>The table of the locks; dl_row_lock.sql creates it.</summary>
  ROW_LOCK_TABLE = 'DL_ROW_LOCK';
  /// <summary>The station of LoadForEdit in a program that opens the database itself: each station has a connection of its own, which stays open
  /// as long as the program runs. Never pass it in a server that works for other stations.</summary>
  STATION_OWN_CONNECTION = '<own connection>';

type
  /// <summary>How a call about a lock ended.</summary>
  /// <remarks>rlsDone: done. rlsHeldByOther: another form has the record. rlsLost: the lock is no longer yours, because another took the record or
  /// an admin removed the lock; nothing was saved. rlsChanged: the record was changed or deleted by a program that does not use the lock; nothing was
  /// saved. rlsNotFound: no such record, or no lock on it. rlsFailed: an error, see the log. The rest only from ForceRelease:
  /// rlsNotAdmin: the user may not. rlsStationConnected: the station that made the lock is connected. rlsStationUnknown: nobody can tell.</remarks>
  TRowLockState = (rlsDone, rlsHeldByOther, rlsLost, rlsChanged, rlsNotFound, rlsFailed, rlsNotAdmin, rlsStationConnected, rlsStationUnknown);

  /// <summary>Whether a station is connected; ssUnknown when that is not certain.</summary>
  TStationState = (ssUnknown, ssConnected, ssDisconnected);

  /// <summary>One lock.</summary>
  TRowLock = record
    /// <summary>The key of the record, as KeyText gives it.</summary>
    KeyText: string;
    /// <summary>Who has it; '' when that user is taking it at this moment.</summary>
    LockedBy: string;
    /// <summary>The station that made it.</summary>
    Station: string;
    /// <summary>The proof that the lock is yours; '' in a lock of another.</summary>
    Token: string;
    /// <summary>The time until it ends, in days.</summary>
    DaysLeft: Double;
  end;

  /// <summary>What only your program knows. You implement it and pass it to ForceRelease.</summary>
  IRowLockRules = interface
    ['{4D0B7C1E-52A6-4B0F-9C3A-7E1D85F2A964}']
    /// <summary>Whether a user may remove the lock of another.</summary>
    /// <param name="pWho">The user ForceRelease was called for.</param>
    /// <returns>True for an admin.</returns>
    function IsAdmin(const pWho: string): Boolean;
    /// <summary>Whether a station is connected to your server. Not asked for a lock made with STATION_OWN_CONNECTION.</summary>
    /// <param name="pStation">The station as LoadForEdit got it.</param>
    /// <returns>ssDisconnected only when it is certain; ssUnknown refuses.</returns>
    function StationState(const pStation: string): TStationState;
  end;

  /// <summary>A data service that locks one record while it is edited.</summary>
  /// <remarks>Without a GUID, as the interface it extends. Save and Delete refuse a record that another form has; they do not see that the
  /// object is old, so a form that edits uses LoadForEdit and SaveLocked.</remarks>
  ILockDataService<I: IMicObject> = interface(IListDataService<I>)
    /// <summary>Locks the record whose key pObj has, then loads it.</summary>
    /// <param name="pObj">The object to fill.</param>
    /// <param name="pWho">The user, for the others to read.</param>
    /// <param name="pStation">The station, as your program names it; STATION_OWN_CONNECTION when it has a database connection of its own;
    /// '' = not known, then no admin can remove the lock.</param>
    /// <param name="pLock">rlsDone: your lock with its token. rlsHeldByOther: who has the record.</param>
    /// <returns>rlsDone, rlsHeldByOther, rlsNotFound (a new record needs no lock) or rlsFailed.</returns>
    function LoadForEdit(const pObj: I; const pWho, pStation: string; out pLock: TRowLock): TRowLockState;
    /// <summary>Saves the record, keeps the lock and renews it.</summary>
    /// <param name="pObj">The object to save.</param>
    /// <param name="pToken">The token of LoadForEdit.</param>
    /// <returns>rlsDone, rlsLost, rlsChanged or rlsFailed; nothing was saved unless it is rlsDone.</returns>
    function SaveLocked(const pObj: I; const pToken: string): TRowLockState;
    /// <summary>Save and Exit: saves the record and ends the lock, both or neither.</summary>
    /// <param name="pObj">The object to save.</param>
    /// <param name="pToken">The token of LoadForEdit.</param>
    /// <returns>As SaveLocked. The lock stays when the record was not saved.</returns>
    function SaveAndRelease(const pObj: I; const pToken: string): TRowLockState;
    /// <summary>Starts the time of the lock again; call it while the user works.</summary>
    /// <param name="pObj">An object with the key.</param>
    /// <param name="pToken">The token of LoadForEdit.</param>
    /// <param name="pDaysLeft">The time until the lock ends, in days; 0 when it is not yours.</param>
    /// <returns>rlsDone, rlsLost or rlsFailed.</returns>
    function Renew(const pObj: I; const pToken: string; out pDaysLeft: Double): TRowLockState;
    /// <summary>Ends the lock without saving: Cancel, or the form closes.</summary>
    /// <param name="pObj">An object with the key.</param>
    /// <param name="pToken">The token of LoadForEdit.</param>
    /// <returns>rlsDone, rlsLost or rlsFailed.</returns>
    function Release(const pObj: I; const pToken: string): TRowLockState;
    /// <summary>Removes the lock of another user whose station is no longer connected.</summary>
    /// <param name="pObj">An object with the key.</param>
    /// <param name="pWho">The user who asks for it; pRules says whether he is an admin.</param>
    /// <param name="pRules">The answers of your program; nil = nobody is an admin.</param>
    /// <returns>rlsDone, rlsNotAdmin, rlsStationConnected, rlsStationUnknown, rlsNotFound or rlsFailed.</returns>
    function ForceRelease(const pObj: I; const pWho: string; const pRules: IRowLockRules): TRowLockState;
    /// <summary>The locks on records of this table that have not ended, without tokens: for the marks in a list.</summary>
    /// <returns>The locks; nil when there is none, or on a failure (logged).</returns>
    function Locks: TArray<TRowLock>;
    /// <summary>The key of a record as the locks have it: finds the record of a list in Locks.</summary>
    /// <param name="pObj">An object with the key.</param>
    /// <returns>The text; '' on a failure (logged).</returns>
    function KeyText(const pObj: I): string;
  end;

  /// <summary>Server-side data service of one table with a lock on one record, one transaction per call.</summary>
  /// <remarks>Not thread-safe: one instance per thread storage. Only the clock of the database counts.</remarks>
  TMicServerLockService<I: IMicObject> = class(TMicServerListService<I>, IDataService<I>, IListDataService<I>, ILockDataService<I>)
  strict private
  const
    { 15 minutes }
    LOCK_DAYS = 15 / (24 * 60);
    KEY_LENGTH = 200;
    WHO_LENGTH = 100;
    PARAM_VERSION = 'DL_VERSION';
    OF_RECORD = ' WHERE TABLE_NAME = :T AND ROW_KEY = :K';
    OF_TOKEN = OF_RECORD + ' AND TOKEN = :N';
    ENDS_AT = 'CURRENT_TIMESTAMP + CAST(:D AS DOUBLE PRECISION)';
    DAYS_LEFT = 'CAST(EXPIRES_UTC - CURRENT_TIMESTAMP AS DOUBLE PRECISION) AS DAYS_LEFT';
    { computer and Windows user of a connection; '\' for an embedded database, which has neither }
    NO_COMPUTER = '\';
    STATION_NOW = 'COALESCE(RDB$GET_CONTEXT(''SYSTEM'', ''CLIENT_HOST''), '''') || ''\'' || COALESCE(RDB$GET_CONTEXT(''SYSTEM'', ''CLIENT_OS_USER''), '''')';
    STATION_LISTED = 'COALESCE(A.MON$REMOTE_HOST, '''') || ''\'' || COALESCE(A.MON$REMOTE_OS_USER, '''')';
  strict private
    FLockLog: IABZLoggingSys;
    FLockContext: TLogContext;
    FLockTable: string;
    FLockDays: Double;
    FKeySql: string;
    FQueries: TObjectDictionary<string, TFDQuery>;
    FQueriesOf: TFDConnection;
    class function IsBusy(pError: EFDDBEngineException): Boolean; static;
    class function ValueText(pParam: TFDParam): string; static;
    function Query(const pSql: string): TFDQuery;
    procedure FindKeySql;
    function KeyQuery(const pObj: I; const pColumn, pMore: string): TFDQuery;
    function KeyOf(const pObj: I): string;
    function KeyGiven(const pObj: I): Boolean;
    function LockQuery(const pSql, pKey: string): TFDQuery;
    class function LockOf(const pKey, pWho, pStation: string): TRowLock; static;
    function Written(const pSql: string; const pLock: TRowLock): Boolean;
    function Take(const pLock: TRowLock): Boolean;
    function Hold(const pKey, pToken: string): Boolean;
    function Drop(const pKey, pToken: string): Boolean;
    function Holder(const pKey: string): TRowLock;
    function RowVersion(const pObj: I): Int64;
    procedure StoreVersion(const pKey: string; pVersion: Int64);
    function Unchanged(const pObj: I; const pKey: string): Boolean;
    procedure ForgetOld;
    function ConnectionState(const pStation: string; pConnection: Int64): TStationState;
    procedure CallFailed(pError: Exception; const pWhat: string);
    function InTransaction(const pWhat: string; const pWork: TFunc<TRowLockState>): TRowLockState;
    function PlainSave(const pObj: I): Boolean;
    function PlainDelete(const pObj: I): Boolean;
    function SaveWith(const pObj: I; const pToken, pWhat: string; const pEnd: TFunc<string, TRowLockState>): TRowLockState;
    function WithoutToken(const pObj: I; const pWhat: string; const pWork: TFunc<Boolean>): Boolean;
  public
    /// <summary>A service of one table; nothing is prepared until the first call.</summary>
    /// <param name="pThreadStorage">Connection and transactions of the calling thread.</param>
    /// <param name="pLog">The log; must not be nil.</param>
    /// <param name="pTableName">The table as the repository names it.</param>
    /// <param name="pTableId">The table as an identifier: log context and query names.</param>
    /// <param name="pGenName">Its Firebird generator; '' when the key has none.</param>
    constructor Create(const pThreadStorage: IThreadStorage; const pLog: IABZLoggingSys;
      const pTableName, pTableId, pGenName: string);
    /// <summary>Frees the queries. The locks stay until they are released or end by themselves.</summary>
    destructor Destroy; override;
    /// <summary>Locks the record, then loads it.</summary>
    /// <param name="pObj">The object to fill; it has the key.</param>
    /// <param name="pWho">The user.</param>
    /// <param name="pStation">The station; STATION_OWN_CONNECTION when it has a database connection of its own.</param>
    /// <param name="pLock">Your lock, or who has the record.</param>
    /// <returns>rlsDone, rlsHeldByOther, rlsNotFound or rlsFailed.</returns>
    function LoadForEdit(const pObj: I; const pWho, pStation: string; out pLock: TRowLock): TRowLockState;
    /// <summary>Saves the record and renews the lock.</summary>
    /// <param name="pObj">The object to save.</param>
    /// <param name="pToken">The token of LoadForEdit.</param>
    /// <returns>rlsDone, rlsLost, rlsChanged or rlsFailed.</returns>
    function SaveLocked(const pObj: I; const pToken: string): TRowLockState;
    /// <summary>Saves the record and ends the lock.</summary>
    /// <param name="pObj">The object to save.</param>
    /// <param name="pToken">The token of LoadForEdit.</param>
    /// <returns>rlsDone, rlsLost, rlsChanged or rlsFailed.</returns>
    function SaveAndRelease(const pObj: I; const pToken: string): TRowLockState;
    /// <summary>Starts the time of the lock again.</summary>
    /// <param name="pObj">An object with the key.</param>
    /// <param name="pToken">The token of LoadForEdit.</param>
    /// <param name="pDaysLeft">The time until the lock ends, in days.</param>
    /// <returns>rlsDone, rlsLost or rlsFailed.</returns>
    function Renew(const pObj: I; const pToken: string; out pDaysLeft: Double): TRowLockState;
    /// <summary>Ends the lock without saving.</summary>
    /// <param name="pObj">An object with the key.</param>
    /// <param name="pToken">The token of LoadForEdit.</param>
    /// <returns>rlsDone, rlsLost or rlsFailed.</returns>
    function Release(const pObj: I; const pToken: string): TRowLockState;
    /// <summary>Removes the lock of another user whose station is no longer connected.</summary>
    /// <param name="pObj">An object with the key.</param>
    /// <param name="pWho">The user who asks for it.</param>
    /// <param name="pRules">The answers of your program; nil = nobody is an admin.</param>
    /// <returns>rlsDone, or why the lock stays.</returns>
    function ForceRelease(const pObj: I; const pWho: string; const pRules: IRowLockRules): TRowLockState;
    /// <summary>The locks on records of this table that have not ended.</summary>
    /// <returns>The locks, without tokens.</returns>
    function Locks: TArray<TRowLock>;
    /// <summary>The key of a record as the locks have it.</summary>
    /// <param name="pObj">An object with the key.</param>
    /// <returns>The text; '' on a failure (logged).</returns>
    function KeyText(const pObj: I): string;
    /// <summary>Saves a record that was not opened for editing.</summary>
    /// <param name="pObj">The object to save.</param>
    /// <returns>True when the row was written; False when a form has the record, or on a failure (logged).</returns>
    function Save(const pObj: I): Boolean;
    /// <summary>Deletes a record nobody has.</summary>
    /// <param name="pObj">An object with the key.</param>
    /// <returns>True when the row was deleted; False when a form has the record, when there is none, or on a failure (logged).</returns>
    function Delete(const pObj: I): Boolean;
    /// <summary>How long a lock lives without a sign of life, in days; 15 minutes when you do not set it.</summary>
    property LockDays: Double read FLockDays write FLockDays;
  end;

implementation

uses
  System.Variants,
  Data.FmtBcd,
  FireDAC.Stan.Intf,
  System.Classes,
  Data.DB,
  System.Hash,
  CommonExceptions,
  uMicColumnValues;

class function TMicServerLockService<I>.IsBusy(pError: EFDDBEngineException): Boolean;
begin
  Result:= pError.Kind in [ekUKViolated, ekRecordLocked];
end;

{ one text for one value, whatever the settings of Windows are; Firebird compares texts without the blanks at their end }
class function TMicServerLockService<I>.ValueText(pParam: TFDParam): string;
begin
  if VarIsArray(pParam.Value) then
  begin
    var Digits: TArray<string>:= nil;
    for var Each: AnsiChar in pParam.AsBlob do
      Digits:= Digits + [IntToHex(Ord(Each))];
    Exit(string.Join('', Digits));
  end;
  case pParam.DataType of
    ftDate, ftTime, ftDateTime, ftTimeStamp:
      Result:= FormatDateTime('yyyymmddhhnnsszzz', pParam.AsDateTime);
    ftFloat, ftSingle, ftExtended:
      Result:= FloatToStr(pParam.AsExtended, TFormatSettings.Invariant);
    ftCurrency, ftBCD, ftFMTBcd:
      Result:= BcdToStr(pParam.AsFMTBCD, TFormatSettings.Invariant);
  else
    Result:= VarToStr(pParam.Value).TrimRight([' ']);
  end;
end;

{ a query of its own for each statement, in the transaction of the save }
function TMicServerLockService<I>.Query(const pSql: string): TFDQuery;
begin
  if FQueriesOf <> ThreadStorage.DataBase then
  begin
    FQueries.Clear;
    FQueriesOf:= ThreadStorage.DataBase;
  end;
  if not FQueries.TryGetValue(pSql, Result) then
  begin
    Result:= TFDQuery.Create(nil);
    FQueries.Add(pSql, Result);
    Result.Connection:= FQueriesOf;
    Result.Transaction:= ThreadStorage.UpdateTransaction;
    { as in the base class: a letter outside the BMP takes two characters }
    Result.FormatOptions.OwnMapRules:= True;
    Result.FormatOptions.MapRules.Add(dtWideString, dtWideMemo);
    Result.SQL.Text:= pSql;
  end;
  { prepared, its parameters have the types of the database: a text keeps the letters of every alphabet }
  if not Result.Prepared then
    Result.Prepare;
end;


{ FROM and WHERE of region 8A, its last two lines }
procedure TMicServerLockService<I>.FindKeySql;
var
  LoadQuery: TFDQuery;
  Lines: TArray<string>;
begin
  if FKeySql <> '' then
    Exit;
  LoadQuery:= FQryLoad;
  FQryLoad:= TFDQuery.Create(nil);
  try
    FQryLoad.Connection:= ThreadStorage.DataBase;
    FQryLoad.Transaction:= ThreadStorage.UpdateTransaction;
    PrepareLoadSql;
    Lines:= FQryLoad.SQL.Text.Trim.Split([sLineBreak]);
    if FQryLoad.Params.Count = 0 then
      raise EDatabaseError.CreateFmt('%s has no key, so no record of it can be locked', [FLockTable]);
  finally
    FQryLoad.Free;
    FQryLoad:= LoadQuery;
  end;
  if (High(Lines) < 1) or not Lines[High(Lines)].TrimLeft.StartsWith('WHERE ', {IgnoreCase=}True) or
    not Lines[High(Lines) - 1].TrimLeft.StartsWith('FROM ', {IgnoreCase=}True) then
    raise EDatabaseError.CreateFmt('%s: a lock needs FROM and WHERE of region 8A on the last two lines of the statement', [FLockTable]);
  FKeySql:= ' ' + Lines[High(Lines) - 1].Trim + ' ' + Lines[High(Lines)].Trim;
end;

{ LoadKeys binds the key to FQryLoad, so the query stands in for it }
function TMicServerLockService<I>.KeyQuery(const pObj: I; const pColumn, pMore: string): TFDQuery;
var
  LoadQuery: TFDQuery;
begin
  FindKeySql;
  Result:= Query('SELECT ' + pColumn + FKeySql + pMore);
  LoadQuery:= FQryLoad;
  FQryLoad:= Result;
  try
    LoadKeys(pObj);
  finally
    FQryLoad:= LoadQuery;
  end;
end;

{ '4:1234;' = length and text of each key column; a long text, or one with other letters than those of ASCII, as its hash }
function TMicServerLockService<I>.KeyOf(const pObj: I): string;
begin
  var Keys: TFDParams:= KeyQuery(pObj, 'RDB$RECORD_VERSION', '').Params;
  var Parts: TArray<string>:= nil;
  for var Number: Integer:= 0 to Keys.Count - 1 do
  begin
    var Part: string:= ValueText(Keys[Number]);
    Parts:= Parts + [Format('%d:%s;', [Part.Length, Part])];
  end;
  Result:= string.Join('', Parts);
  var Plain: Boolean:= Result.Length <= KEY_LENGTH;
  for var Letter: Char in Result do
    Plain:= Plain and (Letter >= ' ') and (Letter <= '~');
  if not Plain then
    Result:= 'sha256:' + THashSHA2.GetHashString(Result);
end;

{ False for a new row whose key the save draws }
function TMicServerLockService<I>.KeyGiven(const pObj: I): Boolean;
begin
  try
    Result:= Assigned(KeyQuery(pObj, 'RDB$RECORD_VERSION', ''));
  except
    on EUndefinedKeyValue do
      Result:= False;
  end;
end;

function TMicServerLockService<I>.LockQuery(const pSql, pKey: string): TFDQuery;
begin
  Result:= Query(pSql);
  Result.ParamByName('T').AsString:= FLockTable;
  Result.ParamByName('K').AsString:= pKey;
end;

class function TMicServerLockService<I>.LockOf(const pKey, pWho, pStation: string): TRowLock;
begin
  Result:= Default(TRowLock);
  Result.KeyText:= pKey;
  Result.LockedBy:= pWho;
  Result.Station:= pStation;
end;

{ pSql has %0:s for the station and %1:s for the connection }
function TMicServerLockService<I>.Written(const pSql: string; const pLock: TRowLock): Boolean;
begin
  var Own: Boolean:= pLock.Station = STATION_OWN_CONNECTION;
  var Lock: TFDQuery:= LockQuery(Format(pSql, [if Own then STATION_NOW else ':S', if Own then 'CURRENT_CONNECTION' else 'NULL']), pLock.KeyText);
  Lock.ParamByName('N').AsString:= pLock.Token;
  Lock.ParamByName('W').AsString:= pLock.LockedBy.Substring(0, WHO_LENGTH);
  Lock.ParamByName('D').AsFloat:= FLockDays;
  if not Own then
    Lock.ParamByName('S').AsString:= pLock.Station;
  Lock.ExecSQL;
  Result:= Lock.RowsAffected = 1;
end;

{ first the row of a lock that has ended, then a new row; the primary key decides between two that come at the same time }
function TMicServerLockService<I>.Take(const pLock: TRowLock): Boolean;
begin
  try
    Result:= Written('UPDATE ' + ROW_LOCK_TABLE + ' SET TOKEN = :N, LOCKED_BY = :W, STATION = %s, CONNECTION_ID = %s, SINCE_UTC = CURRENT_TIMESTAMP, ' +
      'EXPIRES_UTC = ' + ENDS_AT + ', ROW_VERSION = NULL' + OF_RECORD + ' AND EXPIRES_UTC <= CURRENT_TIMESTAMP', pLock);
    if not Result then
      Result:= Written('INSERT INTO ' + ROW_LOCK_TABLE + ' (TABLE_NAME, ROW_KEY, TOKEN, LOCKED_BY, STATION, CONNECTION_ID, SINCE_UTC, EXPIRES_UTC) ' +
        'VALUES (:T, :K, :N, :W, %s, %s, CURRENT_TIMESTAMP, ' + ENDS_AT + ')', pLock);
  except
    on E: EFDDBEngineException do
    begin
      if not IsBusy(E) then
        raise;
      Result:= False;
    end;
  end;
end;

{ renews the lock where the token fits. A program that lost its connection and has a new one is found by the new one }
function TMicServerLockService<I>.Hold(const pKey, pToken: string): Boolean;
begin
  var Lock: TFDQuery:= LockQuery('UPDATE ' + ROW_LOCK_TABLE + ' SET EXPIRES_UTC = ' + ENDS_AT +
    ', CONNECTION_ID = IIF(CONNECTION_ID IS NULL, NULL, CURRENT_CONNECTION)' + OF_TOKEN, pKey);
  Lock.ParamByName('N').AsString:= pToken;
  Lock.ParamByName('D').AsFloat:= FLockDays;
  Lock.ExecSQL;
  Result:= Lock.RowsAffected = 1;
end;

function TMicServerLockService<I>.Drop(const pKey, pToken: string): Boolean;
begin
  var Lock: TFDQuery:= LockQuery('DELETE FROM ' + ROW_LOCK_TABLE + OF_TOKEN, pKey);
  Lock.ParamByName('N').AsString:= pToken;
  Lock.ExecSQL;
  Result:= Lock.RowsAffected = 1;
end;

function TMicServerLockService<I>.Holder(const pKey: string): TRowLock;
begin
  Result:= Default(TRowLock);
  Result.KeyText:= pKey;
  var Lock: TFDQuery:= LockQuery('SELECT LOCKED_BY, STATION, ' + DAYS_LEFT + ' FROM ' + ROW_LOCK_TABLE + OF_RECORD, pKey);
  Lock.Open;
  try
    if Lock.IsEmpty then
      Exit;
    Result.LockedBy:= Lock.Fields[0].AsString;
    Result.Station:= Lock.Fields[1].AsString;
    Result.DaysLeft:= Lock.Fields[2].AsFloat;
  finally
    Lock.Close;
  end;
end;

{ Firebird keeps it in every row: the transaction that wrote it. 0 = no such row }
function TMicServerLockService<I>.RowVersion(const pObj: I): Int64;
begin
  var Row: TFDQuery:= KeyQuery(pObj, 'RDB$RECORD_VERSION', '');
  Row.Open;
  try
    Result:= if Row.IsEmpty then 0 else Row.Fields[0].AsLargeInt;
  finally
    Row.Close;
  end;
end;

procedure TMicServerLockService<I>.StoreVersion(const pKey: string; pVersion: Int64);
begin
  var Lock: TFDQuery:= LockQuery('UPDATE ' + ROW_LOCK_TABLE + ' SET ROW_VERSION = :V' + OF_RECORD, pKey);
  Lock.ParamByName('V').AsLargeInt:= pVersion;
  Lock.ExecSQL;
end;

{ one statement compares and locks: WITH LOCK writes a new version, so it cannot be read afterwards }
function TMicServerLockService<I>.Unchanged(const pObj: I; const pKey: string): Boolean;
begin
  var Row: TFDQuery:= KeyQuery(pObj, '1', ' AND RDB$RECORD_VERSION = :' + PARAM_VERSION + ' WITH LOCK');
  var Lock: TFDQuery:= LockQuery('SELECT ROW_VERSION FROM ' + ROW_LOCK_TABLE + OF_RECORD, pKey);
  Lock.Open;
  try
    Row.ParamByName(PARAM_VERSION).AsLargeInt:= Lock.Fields[0].AsLargeInt;
  finally
    Lock.Close;
  end;
  Row.Open;
  try
    Result:= not Row.IsEmpty;
  finally
    Row.Close;
  end;
end;

{ locks that ended a day ago and that nobody asked for since }
procedure TMicServerLockService<I>.ForgetOld;
begin
  try
    Query('DELETE FROM ' + ROW_LOCK_TABLE + ' WHERE EXPIRES_UTC < CURRENT_TIMESTAMP - 1').ExecSQL;
  except
    { another connection is deleting them }
    on E: EFDDBEngineException do
      if not IsBusy(E) then
        raise;
  end;
end;

{ Two tiers: is the connection of the lock, or another one of the same computer and Windows user, in the list of the database? A user without the
  right to see the connections of others gets a list that is too short: then nobody can tell. All programs of an embedded database are on one
  computer without a name, so each connection but the one that asks counts there }
function TMicServerLockService<I>.ConnectionState(const pStation: string; pConnection: Int64): TStationState;
const
  LISTED = ' FROM MON$ATTACHMENTS A WHERE A.MON$SYSTEM_FLAG = 0 AND ';
begin
  var List: TFDQuery:= Query('SELECT IIF(RDB$SYSTEM_PRIVILEGE(MONITOR_ANY_ATTACHMENT), 1, 0),' +
    ' (SELECT COUNT(*)' + LISTED + 'A.MON$ATTACHMENT_ID = CURRENT_CONNECTION AND ' + STATION_LISTED + ' = ' + STATION_NOW + '),' +
    ' (SELECT COUNT(*)' + LISTED + '(A.MON$ATTACHMENT_ID = :C OR ' + STATION_LISTED + ' = :S' +
    (if pStation = NO_COMPUTER then ' AND A.MON$ATTACHMENT_ID <> CURRENT_CONNECTION' else '') + '))' +
    ' FROM RDB$DATABASE');
  List.ParamByName('C').AsLargeInt:= pConnection;
  List.ParamByName('S').AsString:= pStation;
  List.Open;
  try
    if List.Fields[2].AsInteger > 0 then
      Result:= ssConnected
    else if (List.Fields[0].AsInteger = 1) and (List.Fields[1].AsInteger = 1) then
      Result:= ssDisconnected
    else
      Result:= ssUnknown;
  finally
    List.Close;
  end;
end;

procedure TMicServerLockService<I>.CallFailed(pError: Exception; const pWhat: string);
begin
  ClearClientError(ThreadStorage.DataBase);
  if (pError is EFDDBEngineException) and (EFDDBEngineException(pError).Kind = ekObjNotExists) then
    FLockLog.Warning('is the table ' + ROW_LOCK_TABLE + ' missing? dl_row_lock.sql creates it', FLockContext);
  if pError is EFDException then
  begin
    FLockContext.ErrorCode:= EFDException(pError).FDCode;
    FLockLog.LogFireDACError(pError, FLockContext);
  end
  else
    FLockLog.LogException(pError, Format('Unexpected error in %s %s', [FLockTable, pWhat]), FLockContext);
end;

{ rlsDone commits, every other answer rolls back; an exception is logged and gives rlsFailed }
function TMicServerLockService<I>.InTransaction(const pWhat: string; const pWork: TFunc<TRowLockState>): TRowLockState;
var
  Started: Boolean;
begin
  FLockContext:= TLogContext.ForDB(FLockTable, pWhat);
  Started:= False;
  try
    if not ThreadStorage.DataBase.Connected then
      ThreadStorage.DataBase.Open;
    ThreadStorage.UpdateTransaction.StartTransaction;
    Started:= True;
    Result:= pWork();
    if Result = rlsDone then
      ThreadStorage.UpdateTransaction.Commit
    else
      ThreadStorage.UpdateTransaction.Rollback;
  except
    on E: Exception do
    begin
      Result:= rlsFailed;
      CallFailed(E, pWhat);
      try
        if Started and ThreadStorage.UpdateTransaction.Active then
          ThreadStorage.UpdateTransaction.Rollback;
      except
        on ERollback: Exception do
          FLockLog.LogException(ERollback, 'Rollback failed after ' + pWhat + ' error', FLockContext);
      end;
    end;
  end;
end;

function TMicServerLockService<I>.PlainSave(const pObj: I): Boolean;
begin
  Result:= inherited Save(pObj);
end;

function TMicServerLockService<I>.PlainDelete(const pObj: I): Boolean;
begin
  Result:= inherited Delete(pObj);
end;

{ pEnd gets the key and ends or keeps the lock, in the transaction of the save }
function TMicServerLockService<I>.SaveWith(const pObj: I; const pToken, pWhat: string; const pEnd: TFunc<string, TRowLockState>): TRowLockState;
begin
  var Modified: Boolean:= pObj.Modified;
  Result:= InTransaction(pWhat, function: TRowLockState
    begin
      var Key: string:= KeyOf(pObj);
      if not Hold(Key, pToken) then
        Exit(rlsLost);
      if not Unchanged(pObj, Key) then
        Exit(rlsChanged);
      if not PlainSave(pObj) then
        Exit(rlsFailed);
      Result:= pEnd(Key);
    end);
  { the Save inside has cleared it, and was then undone }
  if Result <> rlsDone then
    pObj.Modified:= Modified;
end;

{ takes the lock for the length of the transaction. A new row whose key the save draws is known to nobody yet }
function TMicServerLockService<I>.WithoutToken(const pObj: I; const pWhat: string; const pWork: TFunc<Boolean>): Boolean;
begin
  var Modified: Boolean:= pObj.Modified;
  Result:= InTransaction(pWhat, function: TRowLockState
    begin
      if not KeyGiven(pObj) then
        Exit(if pWork() then rlsDone else rlsFailed);
      var Key: string:= KeyOf(pObj);
      var Short: TRowLock:= LockOf(Key, pWhat, '');
      Short.Token:= pWhat;
      if not Take(Short) then
      begin
        FLockLog.Warning(Format('%s refused: %s has the record %s', [pWhat, Holder(Key).LockedBy, Key]), FLockContext);
        Exit(rlsHeldByOther);
      end;
      if not pWork() then
        Exit(rlsFailed);
      Result:= if Drop(Key, pWhat) then rlsDone else rlsLost;
    end) = rlsDone;
  if not Result then
    pObj.Modified:= Modified;
end;

constructor TMicServerLockService<I>.Create(const pThreadStorage: IThreadStorage; const pLog: IABZLoggingSys;
  const pTableName, pTableId, pGenName: string);
begin
  inherited Create(pThreadStorage, pLog, pTableName, pTableId, pGenName);
  FLockLog:= pLog;
  FLockTable:= pTableName;
  FLockDays:= LOCK_DAYS;
  FQueries:= TObjectDictionary<string, TFDQuery>.Create([doOwnsValues]);
end;

destructor TMicServerLockService<I>.Destroy;
begin
  FQueries.Free;
  inherited Destroy;
end;

function TMicServerLockService<I>.LoadForEdit(const pObj: I; const pWho, pStation: string; out pLock: TRowLock): TRowLockState;
var
  Lock: TRowLock;
begin
  Lock:= Default(TRowLock);
  Result:= InTransaction('LoadForEdit', function: TRowLockState
    begin
      ForgetOld;
      var Mine: TRowLock:= LockOf(KeyOf(pObj), pWho, pStation);
      Mine.Token:= TGUID.NewGuid.ToString.Replace('{', '').Replace('}', '').Replace('-', '');
      if not Take(Mine) then
      begin
        Lock:= Holder(Mine.KeyText);
        Exit(rlsHeldByOther);
      end;
      { the version before the row: a change in between shows as a change }
      var Version: Int64:= RowVersion(pObj);
      if Version = 0 then
        Exit(rlsNotFound);
      StoreVersion(Mine.KeyText, Version);
      Lock:= Holder(Mine.KeyText);
      Lock.Token:= Mine.Token;
      Result:= rlsDone;
    end);
  pLock:= Lock;
  if Result <> rlsDone then
    Exit;
  if Load(pObj) then
    Exit;
  if Release(pObj, Lock.Token) <> rlsDone then
    FLockLog.Warning('the lock on ' + FLockTable + ' ' + Lock.KeyText + ' stays until its time ends', FLockContext);
  pLock:= Default(TRowLock);
  Result:= rlsFailed;
end;

function TMicServerLockService<I>.SaveLocked(const pObj: I; const pToken: string): TRowLockState;
begin
  Result:= SaveWith(pObj, pToken, 'SaveLocked', function(pKey: string): TRowLockState
    begin
      StoreVersion(pKey, RowVersion(pObj));
      Result:= rlsDone;
    end);
end;

function TMicServerLockService<I>.SaveAndRelease(const pObj: I; const pToken: string): TRowLockState;
begin
  Result:= SaveWith(pObj, pToken, 'SaveAndRelease', function(pKey: string): TRowLockState
    begin
      Result:= if Drop(pKey, pToken) then rlsDone else rlsLost;
    end);
end;

function TMicServerLockService<I>.Renew(const pObj: I; const pToken: string; out pDaysLeft: Double): TRowLockState;
begin
  Result:= InTransaction('Renew', function: TRowLockState
    begin
      Result:= if Hold(KeyOf(pObj), pToken) then rlsDone else rlsLost;
    end);
  pDaysLeft:= if Result = rlsDone then FLockDays else 0;
end;

function TMicServerLockService<I>.Release(const pObj: I; const pToken: string): TRowLockState;
begin
  Result:= InTransaction('Release', function: TRowLockState
    begin
      Result:= if Drop(KeyOf(pObj), pToken) then rlsDone else rlsLost;
    end);
end;

function TMicServerLockService<I>.ForceRelease(const pObj: I; const pWho: string; const pRules: IRowLockRules): TRowLockState;
begin
  if not Assigned(pRules) or not pRules.IsAdmin(pWho) then
    Exit(rlsNotAdmin);
  Result:= InTransaction('ForceRelease', function: TRowLockState
    begin
      var Key: string:= KeyOf(pObj);
      { WITH LOCK: from here to the end of the transaction the station cannot renew it }
      var Lock: TFDQuery:= LockQuery('SELECT TOKEN, LOCKED_BY, STATION, CONNECTION_ID FROM ' + ROW_LOCK_TABLE + OF_RECORD +
        ' AND EXPIRES_UTC > CURRENT_TIMESTAMP WITH LOCK', Key);
      Lock.Open;
      try
        if Lock.IsEmpty then
          Exit(rlsNotFound);
        var Station: string:= Lock.Fields[2].AsString;
        var State: TStationState:= ssUnknown;
        if not Lock.Fields[3].IsNull then
          State:= ConnectionState(Station, Lock.Fields[3].AsLargeInt)
        else if Station <> '' then
          State:= pRules.StationState(Station);
        if State <> ssDisconnected then
          Exit(if State = ssConnected then rlsStationConnected else rlsStationUnknown);
        if not Drop(Key, Lock.Fields[0].AsString) then
          Exit(rlsNotFound);
        FLockLog.Warning(Format('%s removed the lock of %s on %s %s', [pWho, Lock.Fields[1].AsString, FLockTable, Key]), FLockContext);
        Result:= rlsDone;
      finally
        Lock.Close;
      end;
    end);
end;

function TMicServerLockService<I>.Locks: TArray<TRowLock>;
var
  Found: TArray<TRowLock>;
begin
  Found:= nil;
  var State: TRowLockState:= InTransaction('Locks', function: TRowLockState
    begin
      var List: TFDQuery:= Query('SELECT ROW_KEY, LOCKED_BY, STATION, ' + DAYS_LEFT + ' FROM ' + ROW_LOCK_TABLE +
        ' WHERE TABLE_NAME = :T AND EXPIRES_UTC > CURRENT_TIMESTAMP ORDER BY ROW_KEY');
      List.ParamByName('T').AsString:= FLockTable;
      List.Open;
      try
        while not List.Eof do
        begin
          var Lock: TRowLock:= LockOf(List.Fields[0].AsString, List.Fields[1].AsString, List.Fields[2].AsString);
          Lock.DaysLeft:= List.Fields[3].AsFloat;
          Found:= Found + [Lock];
          List.Next;
        end;
      finally
        List.Close;
      end;
      Result:= rlsDone;
    end);
  Result:= if State = rlsDone then Found else nil;
end;

function TMicServerLockService<I>.KeyText(const pObj: I): string;
var
  Text: string;
begin
  var State: TRowLockState:= InTransaction('KeyText', function: TRowLockState
    begin
      Text:= KeyOf(pObj);
      Result:= rlsDone;
    end);
  Result:= if State = rlsDone then Text else '';
end;

function TMicServerLockService<I>.Save(const pObj: I): Boolean;
begin
  Result:= WithoutToken(pObj, 'Save', function: Boolean
    begin
      Result:= PlainSave(pObj);
    end);
end;

function TMicServerLockService<I>.Delete(const pObj: I): Boolean;
begin
  Result:= WithoutToken(pObj, 'Delete', function: Boolean
    begin
      Result:= PlainDelete(pObj);
    end);
end;

end.
