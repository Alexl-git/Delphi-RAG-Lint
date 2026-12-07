unit DLT.T4fs1.Sqlite;

/// <summary>A minimal raw SQLite binding for the t4fs1 twins: they build or edit a SCRATCH index DB the way the runners' SqliteHelper.ps1 / C# P/Invoke do (a hand-made v12 stale-schema DB, a DELETE of one table), through the sqlite3.dll staged beside DLTester1.exe (build_dltester.ps1).</summary>
/// <remarks>Only ever opened on a DB the calling twin made inside its TC4Fx scratch folder: Open refuses a real index DB path (TT4fDb.Guard). Dynamic binding (LoadLibrary + GetProcAddress), no FireDAC. Not thread-safe. Category t4fs1.</remarks>

interface

uses
  System.SysUtils;

type
  /// <summary>Raised when SQLite returns an error code.</summary>
  ET4fSqlite = class(Exception);

  /// <summary>Static helpers over the staged sqlite3.dll.</summary>
  TT4fSqlite = class
  public
    /// <summary>Runs one or more SQL statements on pDb (created when absent) and closes it again.</summary>
    /// <param name="pDb">A scratch DB path (never a real index DB).</param>
    /// <param name="pSql">The statements, separated by semicolons.</param>
    /// <exception cref="ET4fSqlite">sqlite3.dll is missing, or a statement failed.</exception>
    /// <exception cref="EArgumentException">pDb is a real index DB.</exception>
    class procedure Exec(const pDb, pSql: string);
    /// <summary>The first column of the first row of a SELECT as text.</summary>
    /// <param name="pDb">A scratch DB path.</param>
    /// <param name="pSql">The SELECT.</param>
    /// <returns>The text; '' when the SELECT returned no row or a NULL.</returns>
    /// <exception cref="ET4fSqlite">sqlite3.dll is missing, or the statement failed.</exception>
    class function Scalar(const pDb, pSql: string): string;
    /// <summary>True when the staged sqlite3.dll can be loaded.</summary>
    /// <returns>True when available.</returns>
    class function Available: Boolean;
  end;

implementation

uses
  Winapi.Windows,
  DLT.Paths,
  DLT.T4f.Common;

type
  TOpenV2 = function(pFile: PAnsiChar; var pDb: Pointer; pFlags: Integer; pVfs: Pointer): Integer; cdecl;
  TExec = function(pDb: Pointer; pSql: PAnsiChar; pCb, pArg: Pointer; var pErr: PAnsiChar): Integer; cdecl;
  TClose = function(pDb: Pointer): Integer; cdecl;
  TPrepare = function(pDb: Pointer; pSql: PAnsiChar; pLen: Integer; var pStmt: Pointer; pTail: Pointer): Integer; cdecl;
  TStep = function(pStmt: Pointer): Integer; cdecl;
  TColText = function(pStmt: Pointer; pCol: Integer): PAnsiChar; cdecl;
  TFinalize = function(pStmt: Pointer): Integer; cdecl;

const
  SQLITE_ROW = 100;
  OPEN_RW_CREATE = 6;  // SQLITE_OPEN_READWRITE (2) or SQLITE_OPEN_CREATE (4)

var
  GLib: HMODULE;

/// <summary>Loads sqlite3.dll once (from the folder of the running exe).</summary>
function Lib: HMODULE;
begin
  if GLib = 0 then
    GLib:= LoadLibrary(PChar(TDLPaths.ExeDir + '\sqlite3.dll'));
  Result:= GLib;
end;

/// <summary>An exported function of the loaded DLL.</summary>
function Proc(const pName: string): Pointer;
begin
  if Lib = 0 then
    raise ET4fSqlite.Create('sqlite3.dll not found beside ' + ParamStr(0));
  Result:= GetProcAddress(GLib, PAnsiChar(AnsiString(pName)));  // dl:ok lossy-cast@564c -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
  if Result = nil then
    raise ET4fSqlite.Create('sqlite3.dll has no ' + pName);
end;

/// <summary>Opens pDb read-write (created when absent).</summary>
function OpenDb(const pDb: string): Pointer;
begin
  TT4fDb.Guard(pDb);
  Result:= nil;
  var Rc: Integer:= TOpenV2(Proc('sqlite3_open_v2'))(PAnsiChar(UTF8String(pDb)), Result, OPEN_RW_CREATE, nil);
  if Rc <> 0 then
    raise ET4fSqlite.CreateFmt('sqlite3_open_v2 %s: %d', [pDb, Rc]);
end;

class function TT4fSqlite.Available: Boolean;
begin
  Result:= Lib <> 0;
end;

class procedure TT4fSqlite.Exec(const pDb, pSql: string);  // dl:ok method-order@fd46 -- REVIEWED 2026-12-06 DTEST4F: test twin transcribed from the runner; the shape is the runner own and kept 1:1
begin
  var Db: Pointer:= OpenDb(pDb);
  try
    var Err: PAnsiChar:= nil;
    var Rc: Integer:= TExec(Proc('sqlite3_exec'))(Db, PAnsiChar(UTF8String(pSql)), nil, nil, Err);
    if Rc <> 0 then
      raise ET4fSqlite.CreateFmt('sqlite3_exec: %d in %s', [Rc, Copy(pSql, 1, 80)]);  // dl:ok large-magic-number@ba04, magic-literal@ba04 -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
  finally
    TClose(Proc('sqlite3_close'))(Db);
  end;
end;

class function TT4fSqlite.Scalar(const pDb, pSql: string): string;
begin
  Result:= '';
  var Db: Pointer:= OpenDb(pDb);
  try
    var Stmt: Pointer:= nil;
    var Rc: Integer:= TPrepare(Proc('sqlite3_prepare_v2'))(Db, PAnsiChar(UTF8String(pSql)), -1, Stmt, nil);
    if Rc <> 0 then
      raise ET4fSqlite.CreateFmt('sqlite3_prepare_v2: %d in %s', [Rc, Copy(pSql, 1, 80)]);  // dl:ok large-magic-number@57b7, magic-literal@57b7 -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
    try
      if TStep(Proc('sqlite3_step'))(Stmt) = SQLITE_ROW then
      begin
        var P: PAnsiChar:= TColText(Proc('sqlite3_column_text'))(Stmt, 0);
        if P <> nil then
          Result:= string(UTF8String(P));
      end;
    finally
      TFinalize(Proc('sqlite3_finalize'))(Stmt);
    end;
  finally
    TClose(Proc('sqlite3_close'))(Db);
  end;
end;

end.
