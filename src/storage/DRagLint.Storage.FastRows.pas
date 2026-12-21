unit DRagLint.Storage.FastRows;

/// <summary>2.2 PERF22B: TFastRows, front-to-back rows of one parameterless SELECT for a whole-index read, stepped on
/// a FireDAC SQLite connection's own sqlite3 handle (no TDataSet row per row).</summary>
/// <remarks>Its own unit so that a reader below the store (DRagLint.Index.DispatchResolver) can use it without a
/// cycle through DRagLint.Storage.SQLite. The store's TRawStatement does the same for its point readers.</remarks>

interface

uses
  FireDAC.Comp.Client;

type
  /// <summary>The rows of one parameterless SELECT, front to back. On a FireDAC SQLite connection the statement is
  /// stepped on the connection's own sqlite3 handle; on any other connection, or when the raw prepare fails, a
  /// forward-only TFDQuery answers instead. Both modes read the same values: a NULL number reads 0, a NULL text ''.</summary>
  /// <remarks>Columns are addressed by their position in the SELECT list. Not thread-safe: one cursor, one caller.
  /// Free it before the connection commits, rolls back or closes; the raw statement is finalized on Free.</remarks>
  TFastRows = class
  strict private
    FLib  : TObject;   { TSQLiteLib of the connection, not owned; nil in TFDQuery mode }
    FStmt : Pointer;   { psqlite3_stmt, owned; nil in TFDQuery mode }
    FQuery: TFDQuery;  { owned; nil in raw mode }
    FFirst: Boolean;   { TFDQuery mode: the row Open fetched is not consumed yet }
  public
    /// <summary>Prepares (raw mode) or opens (TFDQuery mode) ASql on AConn.</summary>
    /// <param name="AConn">An open connection; not owned.</param>
    /// <param name="ASql">A SELECT with no parameters.</param>
    /// <remarks>A raw prepare that fails is retried as a TFDQuery, so a bad statement fails with FireDAC's own error
    /// from its Open, which names the cause.</remarks>
    constructor Create(AConn: TFDConnection; const ASql: string);
    /// <summary>Finalizes the statement or frees the query.</summary>
    destructor Destroy; override;
    /// <summary>Moves to the next row; the first call moves to the first row.</summary>
    /// <returns>True on a row, False after the last one.</returns>
    /// <exception cref="EDatabaseError">Raw mode: a step answered neither a row nor done.</exception>
    function Next: Boolean;
    /// <summary>The current row's column ACol as an integer; 0 when NULL.</summary>
    /// <param name="ACol">Zero-based position in the SELECT list.</param>
    /// <returns>The value.</returns>
    function Int(ACol: Integer): Int64;
    /// <summary>The current row's column ACol as text; '' when NULL.</summary>
    /// <param name="ACol">Zero-based position in the SELECT list.</param>
    /// <returns>The value.</returns>
    function Text(ACol: Integer): string;
    /// <summary>Whether the current row's column ACol is NULL.</summary>
    /// <param name="ACol">Zero-based position in the SELECT list.</param>
    /// <returns>True on NULL.</returns>
    function IsNull(ACol: Integer): Boolean;
    /// <summary>True when the rows come from a raw statement (diagnostics and tests).</summary>
    /// <returns>The mode.</returns>
    function IsRaw: Boolean;
  end;

implementation

uses
  Data.DB,
  System.SysUtils,
  FireDAC.Phys.SQLiteCli,
  FireDAC.Phys.SQLiteWrapper,
  FireDAC.Stan.Util;

const
  ROWSET = 1000; { rows per fetch in TFDQuery mode (FireDAC default 50) }

constructor TFastRows.Create(AConn: TFDConnection; const ASql: string);
var
  Tail: PByte;
  St  : psqlite3_stmt;
begin
  inherited Create;
  var Native: TObject:= if (AConn <> nil) and AConn.Connected then TObject(AConn.CliObj) else nil;
  if Native is TSQLiteDatabase then
  begin
    var Lib: TSQLiteLib:= TSQLiteDatabase(Native).Lib;
    St  := nil;
    Tail:= nil;
    if Lib.Fsqlite3_prepare(TSQLiteDatabase(Native).Handle, PByte(PChar(ASql)), -1, St, Tail) = SQLITE_OK then
    begin
      FLib := Lib;
      FStmt:= St;
      Exit;
    end;
    if St <> nil then Lib.Fsqlite3_finalize(St);
  end;
  FQuery:= TFDQuery.Create(nil);
  FQuery.Connection:= AConn;
  FQuery.FetchOptions.Unidirectional:= True;
  FQuery.FetchOptions.RowsetSize    := ROWSET;
  FQuery.SQL.Text:= ASql;
  FQuery.Open;  // dl:ok dataset-open-without-close@086b -- REVIEWED 2026-12-21 PERF22B: the cursor IS the object: Destroy frees the query (closing it), also when Create raises
  FFirst:= True;
end;

destructor TFastRows.Destroy;
begin
  if FStmt <> nil then TSQLiteLib(FLib).Fsqlite3_finalize(psqlite3_stmt(FStmt));
  FQuery.Free;
  inherited;
end;

function TFastRows.Next: Boolean;
var
  Code: Integer;
begin
  if FStmt = nil then
  begin
    if FFirst then FFirst:= False else FQuery.Next;
    Exit(not FQuery.Eof);
  end;
  var FpExc: NativeUInt:= FDDisableFPExc; { as TSQLiteStatement does around a step }
  try
    Code:= TSQLiteLib(FLib).Fsqlite3_step(psqlite3_stmt(FStmt));
  finally
    FDResetFPExc(FpExc);
  end;
  if (Code <> SQLITE_ROW) and (Code <> SQLITE_DONE) then
    raise EDatabaseError.CreateFmt('TFastRows: sqlite3_step answered %d', [Code]);
  Result:= Code = SQLITE_ROW;
end;

function TFastRows.Int(ACol: Integer): Int64;
begin
  Result:= if FStmt = nil then FQuery.Fields[ACol].AsLargeInt
           else TSQLiteLib(FLib).Fsqlite3_column_int64(psqlite3_stmt(FStmt), ACol); { NULL reads 0, as AsLargeInt does }
end;

function TFastRows.Text(ACol: Integer): string;
begin
  if FStmt = nil then Exit(FQuery.Fields[ACol].AsString);
  var P: PByte:= TSQLiteLib(FLib).Fsqlite3_column_text(psqlite3_stmt(FStmt), ACol);
  if P = nil then Exit('');
  { *_text first: it converts to UTF-16, then *_bytes counts that form }
  SetString(Result, PChar(P), TSQLiteLib(FLib).Fsqlite3_column_bytes(psqlite3_stmt(FStmt), ACol) div SizeOf(Char));
end;

function TFastRows.IsNull(ACol: Integer): Boolean;
begin
  Result:= if FStmt = nil then FQuery.Fields[ACol].IsNull
           else TSQLiteLib(FLib).Fsqlite3_column_type(psqlite3_stmt(FStmt), ACol) = SQLITE_NULL;
end;

function TFastRows.IsRaw: Boolean;
begin
  Result:= FStmt <> nil;
end;

end.
