unit DRagLint.PipeMod.Driver;

{ drag-lint 1.67 lane PIPEMOD-CORE (SPEC-PIPEMOD section 6): the one interface every data module implements -- rows in,
  rows out -- plus the request records the skeleton hands it and their JSON (shared with the host, so both ends build
  and parse `read` / `write-begin` / `open` the same way). Pure: no FireDAC, no VCL; Win32 and Win64.

  The skeleton (DRagLint.PipeMod.ModuleMain) owns framing, batching, the chain, acks, cancel, the stdin thread, stderr
  logging and the standalone CLI. Before a driver method is called the skeleton has already refused: a write verb on
  a read connection or a kind without write-new (E_READ_ONLY), a non-plain expr without expr-sql (E_EXPR_UNSUPPORTED),
  order_by without order-by (E_UNSUPPORTED). It emulates skip_rows (read and discard) for a driver without skip-rows,
  and computes checksum through BeginRead / ReadRow. }

interface

uses
  System.SysUtils,
  System.JSON,
  DRagLint.PipeMod.Protocol,
  DRagLint.PipeMod.Wire;

type
  /// <summary>Raised by a driver method the kind does not support (answered as E_UNSUPPORTED).</summary>
  EPipeModUnsupported = class(EPipeModError)
  public
    /// <summary>Creates the error.</summary>
    /// <param name="pWhat">What is not supported (ASCII).</param>
    constructor Create(const pWhat: string);
  end;

  /// <summary>The job a connection belongs to (the "job" object of open).</summary>
  TPipeModJob = record
    /// <summary>Job id; a file-based write-new target records it in the FILE .dl-data-job\job.id (.dl-data-job is a
    /// FOLDER, SPEC-PIPEMOD 5.2 / 8.3; the host keeps its journal in the same folder).</summary>
    Id: string;
    /// <summary>Plan hash of a regeneration ('' outside one); the Firebird write gate compares it (S2).</summary>
    PlanHash: string;
    /// <summary>The only directory the module may create temp files in (S10); '' = none allowed.</summary>
    TmpDir: string;
    /// <summary>True for the standalone `import --new`: the driver must create the target in this run and refuse an
    /// existing one (owner question Q1 default).</summary>
    CreateNew: Boolean;
  end;

  /// <summary>What open reports back (the opened reply).</summary>
  TPipeModOpenInfo = record
    /// <summary>True when the connection cannot write.</summary>
    ReadOnly: Boolean;
    /// <summary>Server / file description for the report (never a credential).</summary>
    Server: string;
    /// <summary>Character set of the connection ('' when not applicable).</summary>
    Charset: string;
  end;

  /// <summary>Who the driver is (the driver object of hello).</summary>
  TPipeModDriverInfo = record
    /// <summary>Driver name (e.g. 'FireDAC FB', 'BDE').</summary>
    Name: string;
    /// <summary>Driver / client library version ('' when unknown).</summary>
    Version: string;
    /// <summary>SQL dialect of expr-sql ('' without that capability), e.g. 'firebird'.</summary>
    Dialect: string;
  end;

  /// <summary>One entry of list-tables.</summary>
  TPipeModTable = record
    /// <summary>Table name.</summary>
    Name: string;
    /// <summary>'table', 'view', 'sheet' or 'file'.</summary>
    Kind: string;
    /// <summary>Rows, -1 when unknown without a count.</summary>
    Rows: Int64;
  end;

  /// <summary>The reply of describe.</summary>
  TPipeModTableInfo = record
    /// <summary>Columns in table order.</summary>
    Columns: TArray<TPipeModColumn>;
    /// <summary>Primary key column names in key order (empty = no key).</summary>
    Key: TArray<string>;
    /// <summary>Rows, -1 when unknown without a count.</summary>
    Rows: Int64;
  end;

  /// <summary>One column a read asks for.</summary>
  TPipeModReadColumn = record
    /// <summary>The column name delivered.</summary>
    Name: string;
    /// <summary>The expression; '' or the plain / quoted name = the column itself.</summary>
    Expr: string;
  end;

  /// <summary>A read request (the read message).</summary>
  TPipeModRead = record
    /// <summary>Table.</summary>
    Table: string;
    /// <summary>Columns to deliver, in order; empty = every column in describe order.</summary>
    Columns: TArray<TPipeModReadColumn>;
    /// <summary>Order by these columns (driver with order-by only).</summary>
    OrderBy: TArray<string>;
    /// <summary>Rows to skip. The driver sees a non-zero value only with the skip-rows capability.</summary>
    SkipRows: Int64;
    /// <summary>Rows per batch (default 1000).</summary>
    BatchRows: Integer;
    /// <summary>Encoded size at which a batch closes (default 8 MiB).</summary>
    MaxBatchBytes: Integer;
    /// <summary>Largest blob / memo travelling inside its row (default 65536).</summary>
    InlineBlob: Integer;
    /// <summary>Number of the first batch (resume: the next batch number).</summary>
    FirstBatch: Cardinal;
    /// <summary>Chain to continue from (hex); '' = chain(0) of the table.</summary>
    Chain: string;
  end;

  /// <summary>A write request (the write-begin message).</summary>
  TPipeModWrite = record
    /// <summary>Table.</summary>
    Table: string;
    /// <summary>Columns of every row that follows, in order.</summary>
    Columns: TArray<TPipeModColumn>;
    /// <summary>True: the insert needs OVERRIDING SYSTEM VALUE (Firebird identity ALWAYS).</summary>
    IdentityAlways: Boolean;
    /// <summary>Number of the first batch (resume: the next batch number).</summary>
    FirstBatch: Cardinal;
    /// <summary>Chain to continue from (hex); '' = chain(0) of the table.</summary>
    Chain: string;
  end;

  /// <summary>What the skeleton offers a driver.</summary>
  /// <remarks>
  /// Thread-safe; Cancelled may be polled from long driver work (a count pass, a big describe).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.PipeMod.Driver.pas), declaration (DRagLint.PipeMod.ModuleMain.pas), DRagLint.PipeMod.ModuleMain.RunCli (DRagLint.PipeMod.ModuleMain.pas)</para>
  /// <para>Used in units: DRagLint.PipeMod.Driver, DRagLint.PipeMod.ModuleMain</para>
  /// <para>Implemented by: TPmCliContext, TPmContext</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  IPipeModContext = interface
    ['{9C2A4E61-3B7D-4F08-A15E-6D2B8C0E4F93}']
    /// <summary>Sends a warning frame (a warning never loses data).</summary>
    /// <param name="pCode">W_... code.</param>
    /// <param name="pMsg">Message (ASCII, no credential).</param>
    /// <param name="pTable">Table ('' = none).</param>
    /// <param name="pColumn">Column ('' = none).</param>
    procedure Warning(const pCode, pMsg, pTable, pColumn: string);
    /// <summary>Writes one stderr log line (never a credential, never row data).</summary>
    /// <param name="pMsg">The line.</param>
    procedure Log(const pMsg: string);
    /// <summary>True once the host sent cancel.</summary>
    /// <returns>The flag.</returns>
    function Cancelled: Boolean;
  end;

  /// <summary>One data module kind, in-process: rows in / rows out (SPEC-PIPEMOD section 6).</summary>
  /// <remarks>
  /// One instance serves one module process, on the skeleton's main thread only. Calls come in protocol
  /// order: Open first, Close last; one read OR one write at a time. A read-only kind raises EPipeModUnsupported from
  /// the write methods (the skeleton answers E_READ_ONLY before calling them anyway). Every other refusal is an
  /// EPipeModError with a code of section 3.6; any other exception becomes E_INTERNAL.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.PipeMod.Driver.pas), declaration (DRagLint.PipeMod.ModuleMain.pas), DRagLint.PipeMod.ModuleMain.CliExport (DRagLint.PipeMod.ModuleMain.pas), DRagLint.PipeMod.ModuleMain.ExportTable (DRagLint.PipeMod.ModuleMain.pas), DRagLint.PipeMod.ModuleMain.PmHelloReply (DRagLint.PipeMod.ModuleMain.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.PipeMod.Driver, DRagLint.PipeMod.ModuleMain</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  IPipeModDriver = interface
    ['{2F7B9D13-6A4C-4E85-B0D2-8E1F3A5C7B60}']
    /// <summary>The kind ('fake', 'csv', 'firebird', 'paradox', 'excel'); equals the exe's dl-data-KIND.</summary>
    /// <returns>The kind.</returns>
    function Kind: string;
    /// <summary>Capability names of section 3.3.</summary>
    /// <returns>The capabilities.</returns>
    function Caps: TArray<string>;
    /// <summary>Driver name / version / dialect for hello.</summary>
    /// <returns>The info.</returns>
    function Info: TPipeModDriverInfo;
    /// <summary>Opens the connection.</summary>
    /// <param name="pConn">Kind-specific connection object; it holds the credentials. Not owned.</param>
    /// <param name="pWrite">True for mode write-new.</param>
    /// <param name="pJob">The job.</param>
    /// <returns>The opened reply.</returns>
    /// <exception cref="EPipeModError">E_OPEN, E_DRIVER_MISSING, E_TARGET_NOT_JOB_OWNED.</exception>
    function Open(const pConn: TJSONObject; pWrite: Boolean; const pJob: TPipeModJob): TPipeModOpenInfo;
    /// <summary>Lists the tables.</summary>
    /// <returns>The tables.</returns>
    function ListTables: TArray<TPipeModTable>;
    /// <summary>Describes one table.</summary>
    /// <param name="pTable">Table.</param>
    /// <returns>Columns, key, rows.</returns>
    /// <exception cref="EPipeModError">E_NO_TABLE.</exception>
    function Describe(const pTable: string): TPipeModTableInfo;
    /// <summary>Counts the rows of a table now.</summary>
    /// <param name="pTable">Table.</param>
    /// <returns>Rows.</returns>
    /// <exception cref="EPipeModError">E_NO_TABLE.</exception>
    function Count(const pTable: string): Int64;
    /// <summary>Starts a read.</summary>
    /// <param name="pRequest">The request (SkipRows already 0 unless the driver has skip-rows).</param>
    /// <param name="pColumns">The delivered columns, in row order (a pwUnsupported one makes the skeleton refuse with
    /// E_TYPE_UNSUPPORTED before the first row).</param>
    /// <exception cref="EPipeModError">E_NO_TABLE, E_NO_COLUMN, E_EXPR_UNSUPPORTED.</exception>
    procedure BeginRead(const pRequest: TPipeModRead; out pColumns: TArray<TPipeModColumn>);
    /// <summary>Reads the next row.</summary>
    /// <param name="pRow">The row, one value per delivered column; a blob stream in it stays valid until the next
    /// ReadRow / EndRead.</param>
    /// <returns>False when no row is left.</returns>
    /// <exception cref="EPipeModError">E_TEXT_ENCODING and other per-row failures (with At(table, column, -1, row)).</exception>
    function ReadRow(out pRow: TPipeModRow): Boolean;
    /// <summary>Ends the read (also after a failure or a cancel).</summary>
    procedure EndRead;
    /// <summary>Starts writing a table of a write-new connection.</summary>
    /// <param name="pRequest">The request.</param>
    /// <exception cref="EPipeModError">E_NO_TABLE, E_NO_COLUMN, E_READ_ONLY.</exception>
    procedure BeginWrite(const pRequest: TPipeModWrite);
    /// <summary>Writes one row into the open batch (not durable yet).</summary>
    /// <param name="pRow">The row, columns as BeginWrite named them.</param>
    /// <exception cref="EPipeModError">E_ROW when the target refuses the row.</exception>
    procedure WriteRow(const pRow: TPipeModRow);
    /// <summary>Commits the open batch; durable when it returns (one transaction per batch, R5).</summary>
    procedure CommitBatch;
    /// <summary>Rolls the open batch back (E_ROW, cancel).</summary>
    procedure RollbackBatch;
    /// <summary>Ends the write of the table: after the last CommitBatch, and also after a failed or cancelled write,
    /// where it must roll back anything uncommitted.</summary>
    procedure EndWrite;
    /// <summary>Empties a table of the job-owned target (resume / restart).</summary>
    /// <param name="pTable">Table.</param>
    procedure Truncate(const pTable: string);
    /// <summary>Closes the connection; nothing uncommitted stays.</summary>
    procedure Close;
  end;

  /// <summary>Makes the driver of a module; called once per process (or per in-process test).</summary>
  TPipeModDriverFactory = reference to function(const pContext: IPipeModContext): IPipeModDriver;

/// <summary>A read request with the protocol defaults (every column, no order, batch 1000 / 8 MiB, inline 65536).</summary>
/// <param name="pTable">Table.</param>
/// <returns>The request.</returns>
function PmDefaultRead(const pTable: string): TPipeModRead;

/// <summary>The read message of a request.</summary>
/// <param name="pRead">The request.</param>
/// <param name="pId">Request id.</param>
/// <returns>A new object; the caller owns it.</returns>
function PmReadToJson(const pRead: TPipeModRead; pId: Int64): TJSONObject;

/// <summary>The request of a read message (absent keys take the defaults of PmDefaultRead).</summary>
/// <param name="pMsg">The message.</param>
/// <returns>The request.</returns>
/// <exception cref="EPipeModError">E_PROTOCOL on a malformed message.</exception>
function PmReadFromJson(const pMsg: TJSONObject): TPipeModRead;

/// <summary>The write-begin message of a request.</summary>
/// <param name="pWrite">The request.</param>
/// <param name="pId">Request id.</param>
/// <returns>A new object; the caller owns it.</returns>
function PmWriteToJson(const pWrite: TPipeModWrite; pId: Int64): TJSONObject;

/// <summary>The request of a write-begin message.</summary>
/// <param name="pMsg">The message.</param>
/// <returns>The request.</returns>
/// <exception cref="EPipeModError">E_PROTOCOL on a malformed message.</exception>
function PmWriteFromJson(const pMsg: TJSONObject): TPipeModWrite;

/// <summary>The job object of an open message.</summary>
/// <param name="pJob">The job.</param>
/// <returns>A new object.</returns>
function PmJobToJson(const pJob: TPipeModJob): TJSONObject;

/// <summary>The job of an open message's "job" object (absent = empty job).</summary>
/// <param name="pMsg">The open message.</param>
/// <returns>The job.</returns>
function PmJobFromJson(const pMsg: TJSONObject): TPipeModJob;

/// <summary>The tables reply.</summary>
/// <param name="pTables">The tables.</param>
/// <param name="pId">Request id.</param>
/// <returns>A new object.</returns>
function PmTablesToJson(const pTables: TArray<TPipeModTable>; pId: Int64): TJSONObject;

/// <summary>The tables of a tables reply.</summary>
/// <param name="pMsg">The reply.</param>
/// <returns>The tables.</returns>
/// <exception cref="EPipeModError">E_PROTOCOL on a malformed reply.</exception>
function PmTablesFromJson(const pMsg: TJSONObject): TArray<TPipeModTable>;

/// <summary>The described reply.</summary>
/// <param name="pInfo">The table info.</param>
/// <param name="pId">Request id.</param>
/// <returns>A new object.</returns>
function PmTableInfoToJson(const pInfo: TPipeModTableInfo; pId: Int64): TJSONObject;

/// <summary>The table info of a described reply.</summary>
/// <param name="pMsg">The reply.</param>
/// <returns>The info.</returns>
/// <exception cref="EPipeModError">E_PROTOCOL on a malformed reply.</exception>
function PmTableInfoFromJson(const pMsg: TJSONObject): TPipeModTableInfo;

implementation

const
  KEY_TABLE = 'table';
  KEY_COLUMNS = 'columns';
  KEY_CHAIN = 'chain';
  KEY_FIRST_BATCH = 'first_batch';
  KEY_ROWS = 'rows';
  KEY_JOB = 'job';

constructor EPipeModUnsupported.Create(const pWhat: string);
begin
  inherited CreateCode(E_UNSUPPORTED, pWhat);
end;

function PmDefaultRead(const pTable: string): TPipeModRead;
begin
  Result := Default(TPipeModRead);
  Result.Table := pTable;
  Result.BatchRows := PM_DEFAULT_BATCH_ROWS;
  Result.MaxBatchBytes := PM_DEFAULT_MAX_BATCH_BYTES;
  Result.InlineBlob := PM_DEFAULT_INLINE_BLOB;
end;

function PmReadToJson(const pRead: TPipeModRead; pId: Int64): TJSONObject;
var
  VColumns: TJSONArray;
  VColumn: TJSONObject;
begin
  Result := PmMessage(PM_T_READ, pId);
  Result.AddPair(KEY_TABLE, pRead.Table);
  VColumns := TJSONArray.Create;
  for var VItem in pRead.Columns do
  begin
    VColumn := TJSONObject.Create;
    VColumn.AddPair('name', VItem.Name);
    if VItem.Expr <> '' then
      VColumn.AddPair('expr', VItem.Expr);
    VColumns.AddElement(VColumn);
  end;
  Result.AddPair(KEY_COLUMNS, VColumns);
  Result.AddPair('order_by', PmStrArrayJson(pRead.OrderBy));
  Result.AddPair('skip_rows', TJSONNumber.Create(pRead.SkipRows));
  Result.AddPair('batch_rows', TJSONNumber.Create(pRead.BatchRows));
  Result.AddPair('max_batch_bytes', TJSONNumber.Create(pRead.MaxBatchBytes));
  Result.AddPair('inline_blob', TJSONNumber.Create(pRead.InlineBlob));
  Result.AddPair(KEY_FIRST_BATCH, TJSONNumber.Create(pRead.FirstBatch));
  if pRead.Chain <> '' then
    Result.AddPair(KEY_CHAIN, pRead.Chain);
end;

function PmReadFromJson(const pMsg: TJSONObject): TPipeModRead;
var
  VValue: TJSONValue;
  VColumn: TPipeModReadColumn;
begin
  Result := PmDefaultRead(PmStr(pMsg, KEY_TABLE));
  if Result.Table = '' then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'read without "table"');
  VValue := pMsg.GetValue(KEY_COLUMNS);
  if VValue is TJSONArray then
    for var VItem in TJSONArray(VValue) do
    begin
      if (VItem is not TJSONObject) then
        raise EPipeModError.CreateCode(E_PROTOCOL, 'read column is not an object');
      VColumn.Name := PmStr(TJSONObject(VItem), 'name');
      VColumn.Expr := PmStr(TJSONObject(VItem), 'expr');
      if VColumn.Name = '' then
        raise EPipeModError.CreateCode(E_PROTOCOL, 'read column without "name"');
      Result.Columns := Result.Columns + [VColumn];
    end
  else if (VValue <> nil) and (VValue is not TJSONNull) then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'read "columns" is not an array');
  Result.OrderBy := PmStrArray(pMsg, 'order_by');
  Result.SkipRows := PmInt(pMsg, 'skip_rows', 0);
  Result.BatchRows := PmInt32(pMsg, 'batch_rows', PM_DEFAULT_BATCH_ROWS);
  Result.MaxBatchBytes := PmInt32(pMsg, 'max_batch_bytes', PM_DEFAULT_MAX_BATCH_BYTES);
  Result.InlineBlob := PmInt32(pMsg, 'inline_blob', PM_DEFAULT_INLINE_BLOB);
  Result.FirstBatch := PmUInt32(pMsg, KEY_FIRST_BATCH, 0);
  Result.Chain := PmStr(pMsg, KEY_CHAIN);
  if (Result.SkipRows < 0) or (Result.BatchRows < 1) or (Result.MaxBatchBytes < 1) or (Result.InlineBlob < 0) then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'read: skip_rows, batch_rows, max_batch_bytes or inline_blob out of range');
end;

function PmWriteToJson(const pWrite: TPipeModWrite; pId: Int64): TJSONObject;
begin
  Result := PmMessage(PM_T_WRITE_BEGIN, pId);
  Result.AddPair(KEY_TABLE, pWrite.Table);
  Result.AddPair(KEY_COLUMNS, PmColumnsToJson(pWrite.Columns));
  Result.AddPair('identity_always', TJSONBool.Create(pWrite.IdentityAlways));
  Result.AddPair(KEY_FIRST_BATCH, TJSONNumber.Create(pWrite.FirstBatch));
  if pWrite.Chain <> '' then
    Result.AddPair(KEY_CHAIN, pWrite.Chain);
end;

function PmWriteFromJson(const pMsg: TJSONObject): TPipeModWrite;
begin
  Result := Default(TPipeModWrite);
  Result.Table := PmStr(pMsg, KEY_TABLE);
  if Result.Table = '' then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'write-begin without "table"');
  Result.Columns := PmColumnsFromJson(pMsg, KEY_COLUMNS);
  if Result.Columns = nil then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'write-begin without "columns"');
  Result.IdentityAlways := PmBool(pMsg, 'identity_always', False);
  Result.FirstBatch := PmUInt32(pMsg, KEY_FIRST_BATCH, 0);
  Result.Chain := PmStr(pMsg, KEY_CHAIN);
end;

function PmJobToJson(const pJob: TPipeModJob): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', pJob.Id);
  Result.AddPair('plan_hash', pJob.PlanHash);
  Result.AddPair('tmp_dir', pJob.TmpDir);
  Result.AddPair('create_new', TJSONBool.Create(pJob.CreateNew));
end;

function PmJobFromJson(const pMsg: TJSONObject): TPipeModJob;
var
  VJob: TJSONValue;
begin
  Result := Default(TPipeModJob);
  VJob := pMsg.GetValue(KEY_JOB);
  if (VJob is not TJSONObject) then
    Exit;
  Result.Id := PmStr(TJSONObject(VJob), 'id');
  Result.PlanHash := PmStr(TJSONObject(VJob), 'plan_hash');
  Result.TmpDir := PmStr(TJSONObject(VJob), 'tmp_dir');
  Result.CreateNew := PmBool(TJSONObject(VJob), 'create_new', False);
end;

function PmTablesToJson(const pTables: TArray<TPipeModTable>; pId: Int64): TJSONObject;
var
  VTables: TJSONArray;
  VTable: TJSONObject;
begin
  Result := PmMessage(PM_T_TABLES, pId);
  VTables := TJSONArray.Create;
  for var VItem in pTables do
  begin
    VTable := TJSONObject.Create;
    VTable.AddPair('name', VItem.Name);
    VTable.AddPair('kind', VItem.Kind);
    VTable.AddPair(KEY_ROWS, TJSONNumber.Create(VItem.Rows));
    VTables.AddElement(VTable);
  end;
  Result.AddPair('tables', VTables);
end;

function PmTablesFromJson(const pMsg: TJSONObject): TArray<TPipeModTable>;
var
  VValue: TJSONValue;
  VTable: TPipeModTable;
begin
  Result := nil;
  VValue := pMsg.GetValue('tables');
  if (VValue is not TJSONArray) then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'tables reply without "tables"');
  for var VItem in TJSONArray(VValue) do
  begin
    if (VItem is not TJSONObject) then
      raise EPipeModError.CreateCode(E_PROTOCOL, 'tables entry is not an object');
    VTable.Name := PmStr(TJSONObject(VItem), 'name');
    VTable.Kind := PmStr(TJSONObject(VItem), 'kind');
    VTable.Rows := PmInt(TJSONObject(VItem), KEY_ROWS, -1);
    Result := Result + [VTable];
  end;
end;

function PmTableInfoToJson(const pInfo: TPipeModTableInfo; pId: Int64): TJSONObject;
begin
  Result := PmMessage(PM_T_DESCRIBED, pId);
  Result.AddPair(KEY_COLUMNS, PmColumnsToJson(pInfo.Columns));
  Result.AddPair('key', PmStrArrayJson(pInfo.Key));
  Result.AddPair(KEY_ROWS, TJSONNumber.Create(pInfo.Rows));
end;

function PmTableInfoFromJson(const pMsg: TJSONObject): TPipeModTableInfo;
begin
  Result := Default(TPipeModTableInfo);
  Result.Columns := PmColumnsFromJson(pMsg, KEY_COLUMNS);
  Result.Key := PmStrArray(pMsg, 'key');
  Result.Rows := PmInt(pMsg, KEY_ROWS, -1);
end;

end.
