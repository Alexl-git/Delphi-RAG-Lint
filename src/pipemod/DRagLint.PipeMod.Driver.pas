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

  /// <summary>Per-column facts behind cap field-meta (field-import spec 2.3). '' / -1 = not stated (the key is then
  /// absent on the wire and the repository column stays at its seed default).</summary>
  TPipeModColumnMeta = record
    /// <summary>The column name as the source shows it, before any normalisation (key meta.label).</summary>
    SourceLabel: string;
    /// <summary>Longest text value in characters over the scanned rows; only for wire text with size 0 (meta.max_chars).</summary>
    MaxChars: Integer;
    /// <summary>Rows the meta scan read (meta.scanned_rows).</summary>
    ScannedRows: Int64;
    /// <summary>The source's own format code, when every scanned cell shares one (meta.display_format).</summary>
    DisplayFormat: string;
    /// <summary>Dialect of DisplayFormat, e.g. 'excel' (meta.format_dialect).</summary>
    FormatDialect: string;
    /// <summary>Column width in characters (meta.display_width).</summary>
    DisplayWidth: Integer;
    /// <summary>Default value text as the source states it (meta.default).</summary>
    DefaultText: string;
    /// <summary>Picture / edit mask (meta.edit_mask).</summary>
    EditMask: string;
    /// <summary>A comment on the column (meta.description).</summary>
    Description: string;
    /// <summary>A meta record with every key "not stated".</summary>
    /// <returns>The record.</returns>
    class function Empty: TPipeModColumnMeta; static;
  end;

  /// <summary>describe with "meta": true -- the plain description plus per-table and per-column meta.</summary>
  TPipeModTableMeta = record
    /// <summary>The plain describe facts (columns, key, rows).</summary>
    Info: TPipeModTableInfo;
    /// <summary>The table name as the source shows it (table_meta.label).</summary>
    TableLabel: string;
    /// <summary>Where the table lives, never a credential (table_meta.source).</summary>
    Source: string;
    /// <summary>One entry per Info.Columns entry, same order.</summary>
    Columns: TArray<TPipeModColumnMeta>;
  end;

  /// <summary>The reply of finish.</summary>
  TPipeModFinishInfo = record
    /// <summary>The completed target file.</summary>
    FileName: string;
    /// <summary>Its size in bytes.</summary>
    Bytes: Int64;
    /// <summary>Its SHA-256, lower-case hex.</summary>
    Sha256: string;
  end;

  /// <summary>Optional driver part behind cap field-meta: per-column facts the field repository can use.</summary>
  /// <remarks>The skeleton (ModuleMain) asks Supports(Driver, IPipeModFieldMeta) once at hello; a driver that lists
  /// field-meta in Caps but does not implement the interface is answered E_INTERNAL at hello (conformance C-HELLO).
  /// The meta scan is read-only (S1) and holds no row.</remarks>
  IPipeModFieldMeta = interface
    ['{5E0C7B2A-91D4-4F36-8A1B-3C6D2E9F0A47}']
    /// <summary>Describe plus meta for one table; scans the whole table when a meta key needs it.</summary>
    /// <param name="pTable">Table.</param>
    /// <returns>The description with meta; Columns has one entry per Info.Columns entry.</returns>
    /// <exception cref="EPipeModError">E_NO_TABLE, or the driver's read error.</exception>
    function DescribeMeta(const pTable: string): TPipeModTableMeta;
  end;

  /// <summary>Optional driver part behind cap finish: completes a write-new target after the last write-end.</summary>
  /// <remarks>Discovered like IPipeModFieldMeta. Idempotent: a second Finish rebuilds the same bytes from the committed
  /// parts.</remarks>
  IPipeModFinisher = interface
    ['{B3F81D6C-2A47-4E95-9C0E-7D5A1F2B8E36}']
    /// <summary>Completes the target.</summary>
    /// <returns>File, size and SHA-256 of the completed target.</returns>
    /// <exception cref="EPipeModError">E_LIMIT, E_INTERNAL.</exception>
    function Finish: TPipeModFinishInfo;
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

/// <summary>The described reply with meta (field-import spec 2.3): each column object gains "meta", the reply gains
/// "table_meta". Keys that are not stated ('' / -1) are left out.</summary>
/// <param name="pMeta">The description with meta.</param>
/// <param name="pId">Request id.</param>
/// <returns>A new object; the caller owns it.</returns>
function PmTableMetaToJson(const pMeta: TPipeModTableMeta; pId: Int64): TJSONObject;

/// <summary>The description with meta of a described reply; a reply without meta keys gives every key "not stated".</summary>
/// <param name="pMsg">The reply.</param>
/// <returns>The description; Columns has one entry per Info.Columns entry.</returns>
/// <exception cref="EPipeModError">E_PROTOCOL on a malformed reply or a meta value of the wrong JSON type or range.</exception>
function PmTableMetaFromJson(const pMsg: TJSONObject): TPipeModTableMeta;

/// <summary>The finished reply.</summary>
/// <param name="pInfo">The finish facts.</param>
/// <param name="pId">Request id.</param>
/// <returns>A new object.</returns>
function PmFinishedToJson(const pInfo: TPipeModFinishInfo; pId: Int64): TJSONObject;

/// <summary>The finish facts of a finished reply.</summary>
/// <param name="pMsg">The reply.</param>
/// <returns>The facts (Bytes -1 when absent).</returns>
/// <exception cref="EPipeModError">E_PROTOCOL on a malformed reply.</exception>
function PmFinishedFromJson(const pMsg: TJSONObject): TPipeModFinishInfo;

implementation

uses
  System.Math;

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

{ ---- revision 2: meta and finish ---- }

const
  KEY_META = 'meta';
  KEY_TABLE_META = 'table_meta';
  KEY_LABEL = 'label';
  KEY_MAX_CHARS = 'max_chars';
  KEY_SCANNED_ROWS = 'scanned_rows';
  KEY_DISPLAY_FORMAT = 'display_format';
  KEY_FORMAT_DIALECT = 'format_dialect';
  KEY_DISPLAY_WIDTH = 'display_width';
  KEY_DEFAULT = 'default';
  KEY_EDIT_MASK = 'edit_mask';
  KEY_DESCRIPTION = 'description';
  KEY_SOURCE = 'source';
  KEY_FILE = 'file';
  KEY_BYTES = 'bytes';
  KEY_SHA256 = 'sha256';

class function TPipeModColumnMeta.Empty: TPipeModColumnMeta;
begin
  Result := Default(TPipeModColumnMeta);
  Result.MaxChars := -1;
  Result.ScannedRows := -1;
  Result.DisplayWidth := -1;
end;

procedure AddText(const pObj: TJSONObject; const pKey, pValue: string);
begin
  if pValue <> '' then
    pObj.AddPair(pKey, pValue);
end;

procedure AddCount(const pObj: TJSONObject; const pKey: string; pValue: Int64);
begin
  if pValue >= 0 then
    pObj.AddPair(pKey, TJSONNumber.Create(pValue));
end;

function MetaText(const pObj: TJSONObject; const pKey: string): string;
var
  VValue: TJSONValue;
begin
  VValue := pObj.GetValue(pKey);
  if (VValue = nil) or (VValue is TJSONNull) then
    Exit('');
  if VValue is not TJSONString then
    raise EPipeModError.CreateCode(E_PROTOCOL, Format('meta key "%s" is not a string', [pKey]));
  Result := VValue.Value;
end;

function MetaCount(const pObj: TJSONObject; const pKey: string): Int64;
begin
  Result := PmInt(pObj, pKey, -1);
  if (Result < 0) and (pObj.GetValue(pKey) is TJSONNumber) then
    raise EPipeModError.CreateCode(E_PROTOCOL, Format('meta key "%s" is negative (%d)', [pKey, Result]));
end;

function MetaCount32(const pObj: TJSONObject; const pKey: string): Integer;
var
  VValue: Int64;
begin
  VValue := MetaCount(pObj, pKey);
  if VValue > High(Integer) then
    raise EPipeModError.CreateCode(E_PROTOCOL, Format('meta key "%s" is out of range (%d)', [pKey, VValue]));
  Result := Integer(VValue);
end;

function ColumnMetaToJson(const pMeta: TPipeModColumnMeta): TJSONObject;
begin
  Result := TJSONObject.Create;
  AddText(Result, KEY_LABEL, pMeta.SourceLabel);
  AddCount(Result, KEY_MAX_CHARS, pMeta.MaxChars);
  AddCount(Result, KEY_SCANNED_ROWS, pMeta.ScannedRows);
  AddText(Result, KEY_DISPLAY_FORMAT, pMeta.DisplayFormat);
  AddText(Result, KEY_FORMAT_DIALECT, pMeta.FormatDialect);
  AddCount(Result, KEY_DISPLAY_WIDTH, pMeta.DisplayWidth);
  AddText(Result, KEY_DEFAULT, pMeta.DefaultText);
  AddText(Result, KEY_EDIT_MASK, pMeta.EditMask);
  AddText(Result, KEY_DESCRIPTION, pMeta.Description);
end;

function ColumnMetaFromJson(const pObj: TJSONObject): TPipeModColumnMeta;
begin
  Result := TPipeModColumnMeta.Empty;
  if pObj = nil then
    Exit;
  Result.SourceLabel := MetaText(pObj, KEY_LABEL);
  Result.MaxChars := MetaCount32(pObj, KEY_MAX_CHARS);
  Result.ScannedRows := MetaCount(pObj, KEY_SCANNED_ROWS);
  Result.DisplayFormat := MetaText(pObj, KEY_DISPLAY_FORMAT);
  Result.FormatDialect := MetaText(pObj, KEY_FORMAT_DIALECT);
  Result.DisplayWidth := MetaCount32(pObj, KEY_DISPLAY_WIDTH);
  Result.DefaultText := MetaText(pObj, KEY_DEFAULT);
  Result.EditMask := MetaText(pObj, KEY_EDIT_MASK);
  Result.Description := MetaText(pObj, KEY_DESCRIPTION);
end;

function PmTableMetaToJson(const pMeta: TPipeModTableMeta; pId: Int64): TJSONObject;
var
  VColumns: TJSONArray;
  VTable: TJSONObject;
begin
  Result := PmTableInfoToJson(pMeta.Info, pId);
  try
    VColumns := Result.GetValue(KEY_COLUMNS) as TJSONArray;
    for var i := 0 to Min(VColumns.Count, Length(pMeta.Columns)) - 1 do
      (VColumns.Items[i] as TJSONObject).AddPair(KEY_META, ColumnMetaToJson(pMeta.Columns[i]));
    VTable := TJSONObject.Create;
    Result.AddPair(KEY_TABLE_META, VTable);
    AddText(VTable, KEY_LABEL, pMeta.TableLabel);
    AddText(VTable, KEY_SOURCE, pMeta.Source);
  except
    Result.Free;
    raise;
  end;
end;

function PmTableMetaFromJson(const pMsg: TJSONObject): TPipeModTableMeta;
var
  VColumns: TJSONValue;
  VValue: TJSONValue;
  VItem: TJSONValue;
begin
  Result := Default(TPipeModTableMeta);
  Result.Info := PmTableInfoFromJson(pMsg);
  SetLength(Result.Columns, Length(Result.Info.Columns));
  VColumns := pMsg.GetValue(KEY_COLUMNS);
  for var i := 0 to High(Result.Columns) do
  begin
    VItem := (VColumns as TJSONArray).Items[i];
    VValue := (VItem as TJSONObject).GetValue(KEY_META);
    if (VValue <> nil) and (VValue is not TJSONNull) and (VValue is not TJSONObject) then
      raise EPipeModError.CreateCode(E_PROTOCOL, Format('column %s: "meta" is not an object',
        [PmAscii(Result.Info.Columns[i].Name)]));
    try
      Result.Columns[i] := ColumnMetaFromJson(if VValue is TJSONObject then TJSONObject(VValue) else nil);
    except
      on E: EPipeModError do
      begin
        { keep the inner error object: name the column in its message and position }
        E.Message := Format('column %s: %s', [PmAscii(Result.Info.Columns[i].Name), E.Message]);
        E.At('', Result.Info.Columns[i].Name, -1, -1);
        raise;
      end;
    end;
  end;
  VValue := pMsg.GetValue(KEY_TABLE_META);
  if VValue is TJSONObject then
  begin
    Result.TableLabel := MetaText(TJSONObject(VValue), KEY_LABEL);
    Result.Source := MetaText(TJSONObject(VValue), KEY_SOURCE);
  end
  else if (VValue <> nil) and (VValue is not TJSONNull) then
    raise EPipeModError.CreateCode(E_PROTOCOL, '"table_meta" is not an object');
end;

function PmFinishedToJson(const pInfo: TPipeModFinishInfo; pId: Int64): TJSONObject;
begin
  Result := PmMessage(PM_T_FINISHED, pId);
  Result.AddPair(KEY_FILE, pInfo.FileName);
  Result.AddPair(KEY_BYTES, TJSONNumber.Create(pInfo.Bytes));
  Result.AddPair(KEY_SHA256, pInfo.Sha256);
end;

function PmFinishedFromJson(const pMsg: TJSONObject): TPipeModFinishInfo;
begin
  Result := Default(TPipeModFinishInfo);
  Result.FileName := PmStr(pMsg, KEY_FILE);
  Result.Bytes := PmInt(pMsg, KEY_BYTES, -1);
  Result.Sha256 := PmStr(pMsg, KEY_SHA256);
end;

end.
