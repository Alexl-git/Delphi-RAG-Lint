unit DLT.T4fs16.H3Common;

/// <summary>Shared helpers of the t4fs16 twins (DTEST4F slice 16, helper h3): `sql --json` rows with a JSON null kept DISTINCT from an empty string (the runners read them with ConvertFrom-Json, where $null -eq '' is False), and the runner's `Has` row filter.</summary>
/// <remarks>Spawned engine only (TT3.Go). Not thread-safe; used from fixture setup code. Category T4fs16.</remarks>

interface

uses
  System.SysUtils,
  DLT.T2c4.Common;

const
  /// <summary>The cell text of a JSON null in SqlRows (a control character no engine value contains).</summary>
  S16_NULL = #1;

type
  /// <summary>Rows of a `sql --json` answer.</summary>
  TS16Rows = record
    /// <summary>Column names in answer order.</summary>
    Cols: TArray<string>;
    /// <summary>Positional rows; a JSON null cell is S16_NULL.</summary>
    Rows: TArray<TArray<string>>;
    /// <summary>The value of column pCol in row pRow.</summary>
    /// <param name="pRow">Row index.</param>
    /// <param name="pCol">Column name.</param>
    /// <returns>The cell text (S16_NULL for a JSON null); '' when the column is unknown.</returns>
    function Cell(pRow: Integer; const pCol: string): string;
  end;

  /// <summary>Minimal SQLite access over the engine's own sqlite3.dll for the runners' DlSqlite / SqliteHelper reads of a scratch DB (rows of any statement incl. EXPLAIN QUERY PLAN, write statements).</summary>
  /// <remarks>Scratch DBs only (the callers pass fixture DBs under a TC4Fx folder). The dll is the one beside DLTESTER_ENGINE_EXE, loaded once per process.</remarks>
  TS16Sqlite = class
  public
    /// <summary>Opens pDb read-only, runs pSql and returns every row as text (NULL cell = S16_NULL).</summary>
    /// <param name="pDb">The scratch database file.</param>
    /// <param name="pSql">Any statement that yields rows.</param>
    /// <returns>The rows; empty for no row.</returns>
    /// <exception cref="EInOutError">The statement did not prepare.</exception>
    class function Rows(const pDb, pSql: string): TArray<TArray<string>>;
    /// <summary>Opens pDb read-write and runs pSql (one or more statements).</summary>
    /// <param name="pDb">The scratch database file.</param>
    /// <param name="pSql">The statements.</param>
    /// <returns>The sqlite result code (0 = ok).</returns>
    class function Exec(const pDb, pSql: string): Integer;
  end;

  /// <summary>Static helpers of the t4fs16 twins.</summary>
  TT4s16 = class
  public
    /// <summary>Spawns `sql --db --query --json` and maps the positional rows; a failed query or non-JSON output gives zero rows.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pDb">The scratch index DB.</param>
    /// <param name="pQuery">The SELECT.</param>
    /// <returns>The rows.</returns>
    class function SqlRows(pFx: TC4Fx; const pDb, pQuery: string): TS16Rows;
  end;

implementation

uses
  System.JSON,
  Winapi.Windows,
  DLT.T3s1.Common,
  DLT.T4f.Common;

type
  TOpenV2 = function(pFile: PAnsiChar; out pDb: Pointer; pFlags: Integer; pVfs: PAnsiChar): Integer; cdecl;
  TCloseFn = function(pDb: Pointer): Integer; cdecl;
  TPrepareFn = function(pDb: Pointer; pSql: PAnsiChar; pLen: Integer; out pStmt: Pointer; pTail: Pointer): Integer; cdecl;
  TStepFn = function(pStmt: Pointer): Integer; cdecl;
  TColCountFn = function(pStmt: Pointer): Integer; cdecl;
  TColTextFn = function(pStmt: Pointer; pCol: Integer): PAnsiChar; cdecl;
  TColTypeFn = function(pStmt: Pointer; pCol: Integer): Integer; cdecl;
  TFinalizeFn = function(pStmt: Pointer): Integer; cdecl;
  TExecFn = function(pDb: Pointer; pSql: PAnsiChar; pCb, pArg: Pointer; pErr: Pointer): Integer; cdecl;

const
  SQLITE_OPEN_READONLY = 1;
  SQLITE_OPEN_READWRITE = 2;
  SQLITE_ROW = 100;
  SQLITE_NULL = 5;
  SQLITE_NO_STRLEN = -1;

var
  GLib: HMODULE;
  GOpen: TOpenV2;
  GClose: TCloseFn;
  GPrepare: TPrepareFn;
  GStep: TStepFn;
  GColCount: TColCountFn;
  GColText: TColTextFn;
  GColType: TColTypeFn;
  GFinalize: TFinalizeFn;
  GExec: TExecFn;

procedure LoadSqlite;
begin
  if GLib <> 0 then
    Exit;
  var Dll: string:= ExtractFilePath(TT3.Exe) + 'sqlite3.dll';
  GLib:= LoadLibrary(PChar(Dll));
  if GLib = 0 then
    raise EInOutError.Create('cannot load ' + Dll);
  GOpen:= GetProcAddress(GLib, 'sqlite3_open_v2');
  GClose:= GetProcAddress(GLib, 'sqlite3_close');
  GPrepare:= GetProcAddress(GLib, 'sqlite3_prepare_v2');
  GStep:= GetProcAddress(GLib, 'sqlite3_step');
  GColCount:= GetProcAddress(GLib, 'sqlite3_column_count');
  GColText:= GetProcAddress(GLib, 'sqlite3_column_text');
  GColType:= GetProcAddress(GLib, 'sqlite3_column_type');
  GFinalize:= GetProcAddress(GLib, 'sqlite3_finalize');
  GExec:= GetProcAddress(GLib, 'sqlite3_exec');
end;

function OpenDb(const pDb: string; pFlags: Integer): Pointer;
begin
  LoadSqlite;
  Result:= nil;
  var Rc: Integer:= GOpen(PAnsiChar(UTF8String(pDb)), Result, pFlags, nil);
  if Rc <> 0 then
    raise EInOutError.Create('sqlite open failed (' + IntToStr(Rc) + '): ' + pDb);
end;

class function TS16Sqlite.Rows(const pDb, pSql: string): TArray<TArray<string>>;
begin
  Result:= nil;
  var Db: Pointer:= OpenDb(TT4fDb.Guard(pDb), SQLITE_OPEN_READONLY);
  try
    var St: Pointer:= nil;
    if GPrepare(Db, PAnsiChar(UTF8String(pSql)), SQLITE_NO_STRLEN, St, nil) <> 0 then
      raise EInOutError.Create('sqlite prepare failed: ' + pSql);
    try
      var N: Integer:= GColCount(St);
      while GStep(St) = SQLITE_ROW do
      begin
        var Row: TArray<string>:= nil;
        for var C: Integer:= 0 to N - 1 do
          Row:= Row + [(if GColType(St, C) = SQLITE_NULL then S16_NULL else string(UTF8String(GColText(St, C))))];
        Result:= Result + [Row];
      end;
    finally
      GFinalize(St);
    end;
  finally
    GClose(Db);
  end;
end;

class function TS16Sqlite.Exec(const pDb, pSql: string): Integer;
begin
  var Db: Pointer:= OpenDb(TT4fDb.Guard(pDb), SQLITE_OPEN_READWRITE);
  try
    Result:= GExec(Db, PAnsiChar(UTF8String(pSql)), nil, nil, nil);
  finally
    GClose(Db);
  end;
end;

function TS16Rows.Cell(pRow: Integer; const pCol: string): string;
begin
  Result:= '';
  for var I: Integer:= 0 to High(Cols) do
    if SameText(Cols[I], pCol) then
      Exit(Rows[pRow][I]);  // dl:ok index-possibly-out-of-range@5116 -- REVIEWED 2026-12-09 DTEST4F: pRow is the caller row loop index as in the runner $rows[$i]; an out-of-range row is a twin bug that must fail loudly
end;

class function TT4s16.SqlRows(pFx: TC4Fx; const pDb, pQuery: string): TS16Rows;
begin
  Result.Cols:= nil;
  Result.Rows:= nil;
  var Txt: string:= TT3.Go(pFx, ['sql', '--query', pQuery, '--db', TT4fDb.Guard(pDb), '--json']).StdOut;
  var B: Integer:= Txt.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    if J = nil then
      Exit;
    var Cs: TJSONValue:= J.FindValue('columns');
    if Cs is TJSONArray then
      for var C: TJSONValue in TJSONArray(Cs) do
        Result.Cols:= Result.Cols + [(if C is TJSONObject then C.GetValue<string>('name') else C.Value)];
    var Rs: TJSONValue:= J.FindValue('rows');
    if Rs is TJSONArray then
      for var R: TJSONValue in TJSONArray(Rs) do
      begin
        var Row: TArray<string>:= nil;
        if R is TJSONArray then
          for var V: TJSONValue in TJSONArray(R) do
            Row:= Row + [(if V is TJSONNull then S16_NULL else V.Value)];
        Result.Rows:= Result.Rows + [Row];
      end;
  finally
    J.Free;
  end;
end;

end.
