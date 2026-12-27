unit DRagLint.PipeMod.Protocol;

{ drag-lint 1.67 lane PIPEMOD-CORE (SPEC-PIPEMOD sections 3.3, 3.5, 3.6): the names of protocol `dl-data 1` -- message
  names, error codes, capability names, wire type names, defaults -- and the JSON of a control frame and of a column.
  Pure: no FireDAC, no VCL; compiles for Win32 and Win64 from the same source. Shared by the host (drag-lint.exe) and
  every module (dl-data-<kind>.exe). }

interface

uses
  System.SysUtils,
  System.JSON;

const
  /// <summary>The protocol major this source speaks.</summary>
  PM_PROTOCOL = 1;
  /// <summary>The oldest protocol major this source still accepts.</summary>
  PM_PROTOCOL_MIN = 1;
  /// <summary>The protocol name; also the prefix of every table's chain seed (3.4).</summary>
  PM_PROTOCOL_NAME = 'dl-data 1';
  /// <summary>The protocol revision this source speaks inside major 1 (field-import spec 2.1). hello carries it as
  /// "protocol_rev"; an absent key means revision 1. The host never refuses a module for its revision, only a request
  /// whose capability the module lacks (E_CAP_MISSING).</summary>
  PM_PROTOCOL_REV = 2;

  /// <summary>Default maximum frame payload (16 MiB, 3.2).</summary>
  PM_DEFAULT_MAX_FRAME = 16 * 1024 * 1024;
  /// <summary>Smallest maximum frame payload a hello may negotiate (1 MiB, 3.2).</summary>
  PM_MIN_MAX_FRAME = 1024 * 1024;
  /// <summary>Default rows per batch (owner ruling R5).</summary>
  PM_DEFAULT_BATCH_ROWS = 1000;
  /// <summary>Default encoded size at which a batch closes (8 MiB, 3.4).</summary>
  PM_DEFAULT_MAX_BATCH_BYTES = 8 * 1024 * 1024;
  /// <summary>Default largest BLOB / memo value that travels inside its row (3.4).</summary>
  PM_DEFAULT_INLINE_BLOB = 65536;
  /// <summary>Largest B frame payload, its 9-byte header included (1 MiB = the smallest max_frame, 3.2 / 3.4).</summary>
  PM_BLOB_CHUNK = 1024 * 1024;

  { ---- message names (the "t" key) ---- }

  /// <summary>Message: first exchange, both directions.</summary>
  PM_T_HELLO = 'hello';
  /// <summary>Message: host opens a connection.</summary>
  PM_T_OPEN = 'open';
  /// <summary>Reply to open.</summary>
  PM_T_OPENED = 'opened';
  /// <summary>Message: list the tables.</summary>
  PM_T_LIST_TABLES = 'list-tables';
  /// <summary>Reply to list-tables.</summary>
  PM_T_TABLES = 'tables';
  /// <summary>Message: describe one table.</summary>
  PM_T_DESCRIBE = 'describe';
  /// <summary>Reply to describe.</summary>
  PM_T_DESCRIBED = 'described';
  /// <summary>Message: read one table.</summary>
  PM_T_READ = 'read';
  /// <summary>First reply to read, before the R / B frames.</summary>
  PM_T_READ_BEGIN = 'read-begin';
  /// <summary>Last reply to read, after the R / B frames.</summary>
  PM_T_READ_END = 'read-end';
  /// <summary>Message: start writing one table.</summary>
  PM_T_WRITE_BEGIN = 'write-begin';
  /// <summary>Reply to write-begin.</summary>
  PM_T_WRITE_READY = 'write-ready';
  /// <summary>Reply to one R frame (+ its B frames) after its COMMIT.</summary>
  PM_T_ACK = 'ack';
  /// <summary>Message: the table is complete.</summary>
  PM_T_WRITE_END = 'write-end';
  /// <summary>Reply to write-end.</summary>
  PM_T_WRITE_DONE = 'write-done';
  /// <summary>Message: count the rows of a table.</summary>
  PM_T_COUNT = 'count';
  /// <summary>Reply to count.</summary>
  PM_T_COUNTED = 'counted';
  /// <summary>Message: re-read a table and hash it; no rows travel.</summary>
  PM_T_CHECKSUM = 'checksum';
  /// <summary>Reply to checksum.</summary>
  PM_T_CHECKSUMMED = 'checksummed';
  /// <summary>Message: empty a table of a job-owned target.</summary>
  PM_T_TRUNCATE = 'truncate';
  /// <summary>Reply to truncate.</summary>
  PM_T_TRUNCATED = 'truncated';
  /// <summary>Message: stop what is running.</summary>
  PM_T_CANCEL = 'cancel';
  /// <summary>Reply to cancel.</summary>
  PM_T_CANCELLED = 'cancelled';
  /// <summary>Message: end the session; the module exits after the reply.</summary>
  PM_T_CLOSE = 'close';
  /// <summary>Reply to close.</summary>
  PM_T_CLOSED = 'closed';
  /// <summary>Unsolicited: rows so far (at most once a second).</summary>
  PM_T_PROGRESS = 'progress';
  /// <summary>Unsolicited: a warning (never loses data).</summary>
  PM_T_WARNING = 'warning';
  /// <summary>An error (reply or unsolicited).</summary>
  PM_T_ERROR = 'error';
  /// <summary>Host completes a write-new target (cap finish, revision 2): sent after the last write-end, before close.</summary>
  PM_T_FINISH = 'finish';
  /// <summary>Reply to finish: file, bytes, sha256 of the completed target.</summary>
  PM_T_FINISHED = 'finished';

  { ---- error codes (3.6) ---- }

  /// <summary>Bad magic / frame / order of messages. Fatal.</summary>
  E_PROTOCOL = 'E_PROTOCOL';
  /// <summary>No common protocol major. Fatal.</summary>
  E_PROTOCOL_VERSION = 'E_PROTOCOL_VERSION';
  /// <summary>Verb or capability the module does not have. Not fatal.</summary>
  E_UNSUPPORTED = 'E_UNSUPPORTED';
  /// <summary>Cannot open (file missing, login refused, driver refuses). Not fatal.</summary>
  E_OPEN = 'E_OPEN';
  /// <summary>The runtime a driver needs is not installed. Fatal.</summary>
  E_DRIVER_MISSING = 'E_DRIVER_MISSING';
  /// <summary>A write verb on a read connection or a read-only kind. Not fatal.</summary>
  E_READ_ONLY = 'E_READ_ONLY';
  /// <summary>write-new on a target that does not carry this job's mark. Fatal.</summary>
  E_TARGET_NOT_JOB_OWNED = 'E_TARGET_NOT_JOB_OWNED';
  /// <summary>No such table. Not fatal.</summary>
  E_NO_TABLE = 'E_NO_TABLE';
  /// <summary>No such column. Not fatal.</summary>
  E_NO_COLUMN = 'E_NO_COLUMN';
  /// <summary>A non-trivial expr without the expr-sql capability. Not fatal.</summary>
  E_EXPR_UNSUPPORTED = 'E_EXPR_UNSUPPORTED';
  /// <summary>A column whose type has no wire type. Not fatal.</summary>
  E_TYPE_UNSUPPORTED = 'E_TYPE_UNSUPPORTED';
  /// <summary>A byte that does not map to UTF-8. Fatal for the table.</summary>
  E_TEXT_ENCODING = 'E_TEXT_ENCODING';
  /// <summary>One row refused by the target; the batch is rolled back. Fatal for the table.</summary>
  E_ROW = 'E_ROW';
  /// <summary>Counts or chains differ. Fatal for the table.</summary>
  E_CHECKSUM = 'E_CHECKSUM';
  /// <summary>Over a stated BLOB limit. Fatal for the table.</summary>
  E_BLOB_TOO_LARGE = 'E_BLOB_TOO_LARGE';
  /// <summary>The running verb was cancelled. Not fatal.</summary>
  E_CANCELLED = 'E_CANCELLED';
  /// <summary>Anything else (exception class + message). Fatal.</summary>
  E_INTERNAL = 'E_INTERNAL';
  /// <summary>Host side only: the module exited without closed / the pipe broke.</summary>
  E_MODULE_DIED = 'E_MODULE_DIED';
  /// <summary>Host side only: a reply did not come in time.</summary>
  E_MODULE_TIMEOUT = 'E_MODULE_TIMEOUT';
  /// <summary>A format limit (rows / columns / bytes of the target) would be exceeded. Fatal for the table.</summary>
  E_LIMIT = 'E_LIMIT';
  /// <summary>Host side only: the request needs a capability the module did not list in hello. Never on the wire.</summary>
  E_CAP_MISSING = 'E_CAP_MISSING';
  /// <summary>Host side only (repo import-fields): the table exists in the repository from another source.</summary>
  E_TABLE_OWNED = 'E_TABLE_OWNED';
  /// <summary>Host side only (repo import-fields): two source tables normalise to one name.</summary>
  E_NAME_COLLISION = 'E_NAME_COLLISION';
  /// <summary>Host side only (repo import-fields): a normalised table name is longer than 56 characters.</summary>
  E_NAME_TOO_LONG = 'E_NAME_TOO_LONG';

  { ---- warning codes (revision 2) ---- }

  /// <summary>Warning (excel write): a number Excel cannot hold exactly was written as text.</summary>
  W_PRECISION_TEXT = 'W_PRECISION_TEXT';
  /// <summary>Warning (excel write): a date outside 1900-01-01 .. 9999-12-31 was written as ISO text.</summary>
  W_DATE_AS_TEXT = 'W_DATE_AS_TEXT';
  /// <summary>Warning (excel write): a tstz / timetz value was written as ISO text with its zone.</summary>
  W_TZ_AS_TEXT = 'W_TZ_AS_TEXT';
  /// <summary>Warning (excel write): rows whose every cell is NULL (count per table).</summary>
  W_NULL_ROW = 'W_NULL_ROW';
  /// <summary>Warning (excel write): empty-string values (count per column); a reader sees them as NULL.</summary>
  W_EMPTY_STRING = 'W_EMPTY_STRING';
  /// <summary>Warning (excel write): a table name was changed to make a valid sheet name.</summary>
  W_SHEET_RENAMED = 'W_SHEET_RENAMED';
  /// <summary>Warning (host, import): a normalised field name collided and got a _2, _3 suffix.</summary>
  W_NAME_SUFFIXED = 'W_NAME_SUFFIXED';
  /// <summary>Warning (host, import): a meta value longer than its repository column was cut.</summary>
  W_VALUE_CUT = 'W_VALUE_CUT';

  { ---- capability names (3.3) ---- }

  /// <summary>Capability: read tables.</summary>
  PM_CAP_READ = 'read';
  /// <summary>Capability: write into a new, job-owned target.</summary>
  PM_CAP_WRITE_NEW = 'write-new';
  /// <summary>Capability: the expr of a read column may be SQL of the module's dialect.</summary>
  PM_CAP_EXPR_SQL = 'expr-sql';
  /// <summary>Capability: order_by is honoured.</summary>
  PM_CAP_ORDER_BY = 'order-by';
  /// <summary>Capability: server-side skip_rows (without it the skeleton reads and discards).</summary>
  PM_CAP_SKIP_ROWS = 'skip-rows';
  /// <summary>Capability: every read between open and close sees one consistent state.</summary>
  PM_CAP_SNAPSHOT = 'snapshot';
  /// <summary>Capability: count is exact.</summary>
  PM_CAP_COUNT_EXACT = 'count-exact';
  /// <summary>Capability: BLOB values are streamed (not held whole).</summary>
  PM_CAP_BLOB_STREAM = 'blob-stream';
  /// <summary>Capability: truncate (write-new targets only).</summary>
  PM_CAP_TRUNCATE = 'truncate';
  /// <summary>Capability: zoned time types (tstz, timetz).</summary>
  PM_CAP_TZ = 'tz';
  /// <summary>Capability (revision 2): describe honours "meta": true (IPipeModFieldMeta); deterministic per source.</summary>
  PM_CAP_FIELD_META = 'field-meta';
  /// <summary>Capability (revision 2): the target is complete only after a finish request (IPipeModFinisher).</summary>
  PM_CAP_FINISH = 'finish';

  { ---- frame types (3.2) ---- }

  /// <summary>Frame type: control JSON.</summary>
  PM_FRAME_CONTROL = Ord('J');
  /// <summary>Frame type: row batch.</summary>
  PM_FRAME_ROWS = Ord('R');
  /// <summary>Frame type: blob chunk.</summary>
  PM_FRAME_BLOB = Ord('B');

type
  /// <summary>The wire type of a column (3.5).</summary>
  TPipeModWireType = (pwUnsupported, pwBool, pwI16, pwI32, pwI64, pwF32, pwF64, pwDec, pwDate, pwTime, pwTs, pwTsTz,
    pwTimeTz, pwText, pwBytes, pwBlob, pwMemo);

  /// <summary>One column as describe / read-begin / write-begin carry it (3.5).</summary>
  TPipeModColumn = record
    /// <summary>Column name as the source spells it.</summary>
    Name: string;
    /// <summary>Wire type; pwUnsupported = describe reports it, a read naming it is E_TYPE_UNSUPPORTED.</summary>
    Wire: TPipeModWireType;
    /// <summary>The driver's own type text (for the report only).</summary>
    Native: string;
    /// <summary>Characters for text, bytes for bytes, 0 when not applicable.</summary>
    Size: Integer;
    /// <summary>Digits of a dec column (0 when not applicable).</summary>
    Precision: Integer;
    /// <summary>Scale of a dec column (0 when not applicable).</summary>
    Scale: Integer;
    /// <summary>True when the column may hold NULL.</summary>
    Nullable: Boolean;
    /// <summary>Source character set name ('' when not applicable).</summary>
    Charset: string;
    /// <summary>Code page the module converted from (0 = none / UTF-8 source).</summary>
    Codepage: Integer;
    /// <summary>True when the column is part of the primary key.</summary>
    Key: Boolean;
    /// <summary>True for an identity / autoincrement column.</summary>
    Identity: Boolean;
    /// <summary>True for a computed column (never written).</summary>
    Computed: Boolean;
    /// <summary>True for fixed-length text (CHAR): padding is delivered as stored.</summary>
    Fixed: Boolean;
  end;

  /// <summary>A protocol error: raised by a driver or the skeleton, sent as an error frame (3.6).</summary>
  /// <remarks>
  /// Msg must be 7-bit ASCII and must never carry a credential; Native is scrubbed before it is sent.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.PipeMod.Client.OsCheck (DRagLint.PipeMod.Client.pas), DRagLint.PipeMod.Client.TPipeModClient.Died (DRagLint.PipeMod.Client.pas), DRagLint.PipeMod.Client.TPipeModClient.ErrorOf (DRagLint.PipeMod.Client.pas), DRagLint.PipeMod.Client.TPipeModClient.NextFrame (DRagLint.PipeMod.Client.pas), DRagLint.PipeMod.Client.TPipeModClient.Request (DRagLint.PipeMod.Client.pas) (+82 more)</para>
  /// <para>Used in units: DRagLint.CLI.Data, DRagLint.PipeMod.Client, DRagLint.PipeMod.CsvText, DRagLint.PipeMod.Driver, DRagLint.PipeMod.Job, DRagLint.PipeMod.ModuleMain, DRagLint.PipeMod.Protocol, DRagLint.PipeMod.RegenAdapter, DRagLint.PipeMod.Registry, DRagLint.PipeMod.Wire</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EPipeModError = class(Exception)
  private
    FCode: string;
    FTable: string;
    FColumn: string;
    FBatch: Int64;
    FRow: Int64;
    FNative: string;
  public
    /// <summary>Creates an error with a code from section 3.6.</summary>
    /// <param name="pCode">E_... code.</param>
    /// <param name="pMsg">Message, 7-bit ASCII, no credential.</param>
    constructor CreateCode(const pCode, pMsg: string);
    /// <summary>Sets where the error happened; returns Self so a raise can chain it.</summary>
    /// <param name="pTable">Table ('' = none).</param>
    /// <param name="pColumn">Column ('' = none).</param>
    /// <param name="pBatch">Batch number (-1 = none).</param>
    /// <param name="pRow">Row number inside the table, 0-based (-1 = none).</param>
    /// <returns>Self.</returns>
    function At(const pTable, pColumn: string; pBatch, pRow: Int64): EPipeModError;
    /// <summary>Sets the driver's own message (credentials are scrubbed when it is sent); returns Self.</summary>
    /// <param name="pNative">The driver message.</param>
    /// <returns>Self.</returns>
    function WithNative(const pNative: string): EPipeModError;
    /// <summary>The E_... code.</summary>
    property Code: string read FCode;
    /// <summary>Table the error refers to ('' = none).</summary>
    property Table: string read FTable;
    /// <summary>Column the error refers to ('' = none).</summary>
    property Column: string read FColumn;
    /// <summary>Batch number (-1 = none).</summary>
    property Batch: Int64 read FBatch;
    /// <summary>Row number (-1 = none).</summary>
    property Row: Int64 read FRow;
    /// <summary>Driver message ('' = none).</summary>
    property Native: string read FNative;
  end;

/// <summary>The protocol name of a wire type ('bool', 'i32', ..., 'unsupported').</summary>
/// <param name="pWire">The wire type.</param>
/// <returns>The name of section 3.5.</returns>
function PmWireName(pWire: TPipeModWireType): string;

/// <summary>The wire type of a protocol name.</summary>
/// <param name="pName">A name of section 3.5.</param>
/// <param name="pWire">The wire type.</param>
/// <returns>False when the name is unknown.</returns>
function PmTryWireFromName(const pName: string; out pWire: TPipeModWireType): Boolean;

/// <summary>True when an error code is fatal (3.6; "fatal for the table" counts as fatal).</summary>
/// <param name="pCode">E_... code.</param>
/// <returns>True for a fatal code; an unknown code is fatal.</returns>
function PmErrorIsFatal(const pCode: string): Boolean;

/// <summary>True when a capability name is one of section 3.3.</summary>
/// <param name="pCap">The name.</param>
/// <returns>True when known.</returns>
function PmIsKnownCap(const pCap: string): Boolean;

/// <summary>True when a capability list holds a name.</summary>
/// <param name="pCaps">The list.</param>
/// <param name="pCap">The name.</param>
/// <returns>True when present.</returns>
function PmHasCap(const pCaps: TArray<string>; const pCap: string): Boolean;

/// <summary>A control message object with "t" (and "id" when pId is at least 0).</summary>
/// <param name="pName">Message name (PM_T_...).</param>
/// <param name="pId">Request number; -1 = no id key.</param>
/// <returns>A new object; the caller owns it.</returns>
function PmMessage(const pName: string; pId: Int64 = -1): TJSONObject;

/// <summary>The UTF-8 bytes (no BOM) of a control message.</summary>
/// <param name="pMsg">The message.</param>
/// <returns>The frame payload.</returns>
function PmJsonBytes(const pMsg: TJSONObject): TBytes;

/// <summary>Parses a control frame payload.</summary>
/// <param name="pPayload">UTF-8 JSON bytes.</param>
/// <returns>A new object; the caller owns it.</returns>
/// <exception cref="EPipeModError">E_PROTOCOL when the payload is not a JSON object with a string "t".</exception>
function PmParseMessage(const pPayload: TBytes): TJSONObject;

/// <summary>The "t" of a message.</summary>
/// <param name="pMsg">The message.</param>
/// <returns>The message name ('' when absent).</returns>
function PmMessageName(const pMsg: TJSONObject): string;

/// <summary>The "id" of a message.</summary>
/// <param name="pMsg">The message.</param>
/// <returns>The id, -1 when absent.</returns>
function PmMessageId(const pMsg: TJSONObject): Int64;

/// <summary>A string key of a message.</summary>
/// <param name="pMsg">The message.</param>
/// <param name="pKey">The key.</param>
/// <param name="pDefault">Value when the key is absent or null.</param>
/// <returns>The value.</returns>
function PmStr(const pMsg: TJSONObject; const pKey: string; const pDefault: string = ''): string;

/// <summary>An integer key of a message.</summary>
/// <param name="pMsg">The message.</param>
/// <param name="pKey">The key.</param>
/// <param name="pDefault">Value when the key is absent or null.</param>
/// <returns>The value.</returns>
/// <exception cref="EPipeModError">E_PROTOCOL when the key holds something else than a number.</exception>
function PmInt(const pMsg: TJSONObject; const pKey: string; pDefault: Int64): Int64;

/// <summary>An integer key that must fit an Integer.</summary>
/// <param name="pMsg">The message.</param>
/// <param name="pKey">The key.</param>
/// <param name="pDefault">Value when the key is absent or null.</param>
/// <returns>The value.</returns>
/// <exception cref="EPipeModError">E_PROTOCOL when the key is not a number or out of the Integer range.</exception>
function PmInt32(const pMsg: TJSONObject; const pKey: string; pDefault: Integer): Integer;

/// <summary>An integer key that must fit a Cardinal (u32).</summary>
/// <param name="pMsg">The message.</param>
/// <param name="pKey">The key.</param>
/// <param name="pDefault">Value when the key is absent or null.</param>
/// <returns>The value.</returns>
/// <exception cref="EPipeModError">E_PROTOCOL when the key is not a number or out of the u32 range.</exception>
function PmUInt32(const pMsg: TJSONObject; const pKey: string; pDefault: Cardinal): Cardinal;

/// <summary>A boolean key of a message.</summary>
/// <param name="pMsg">The message.</param>
/// <param name="pKey">The key.</param>
/// <param name="pDefault">Value when the key is absent or null.</param>
/// <returns>The value.</returns>
function PmBool(const pMsg: TJSONObject; const pKey: string; pDefault: Boolean): Boolean;

/// <summary>A string-array key of a message.</summary>
/// <param name="pMsg">The message.</param>
/// <param name="pKey">The key.</param>
/// <returns>The strings (empty when absent).</returns>
/// <exception cref="EPipeModError">E_PROTOCOL when the key is not an array of strings.</exception>
function PmStrArray(const pMsg: TJSONObject; const pKey: string): TArray<string>;

/// <summary>A JSON array of strings.</summary>
/// <param name="pItems">The strings.</param>
/// <returns>A new array; the caller (or the object it is added to) owns it.</returns>
function PmStrArrayJson(const pItems: TArray<string>): TJSONArray;

/// <summary>The JSON of a column (3.5).</summary>
/// <param name="pColumn">The column.</param>
/// <returns>A new object; the caller owns it.</returns>
function PmColumnToJson(const pColumn: TPipeModColumn): TJSONObject;

/// <summary>A column from its JSON (3.5).</summary>
/// <param name="pJson">The object.</param>
/// <returns>The column.</returns>
/// <exception cref="EPipeModError">E_PROTOCOL when "name" is missing or "wire" is unknown.</exception>
function PmColumnFromJson(const pJson: TJSONObject): TPipeModColumn;

/// <summary>A JSON array of columns.</summary>
/// <param name="pColumns">The columns.</param>
/// <returns>A new array.</returns>
function PmColumnsToJson(const pColumns: TArray<TPipeModColumn>): TJSONArray;

/// <summary>Columns from a JSON array key of a message.</summary>
/// <param name="pMsg">The message.</param>
/// <param name="pKey">The key (usually 'columns').</param>
/// <returns>The columns (empty when absent).</returns>
/// <exception cref="EPipeModError">E_PROTOCOL on a malformed column.</exception>
function PmColumnsFromJson(const pMsg: TJSONObject; const pKey: string): TArray<TPipeModColumn>;

/// <summary>An error frame object (3.6) of an error.</summary>
/// <param name="pId">Request id the error answers (-1 = unsolicited).</param>
/// <param name="pError">The error: code, message and where (table / column / batch / row / native).</param>
/// <param name="pSecrets">Secrets to scrub from msg and native (PmScrub).</param>
/// <returns>A new object; "fatal" follows PmErrorIsFatal; msg and native are scrubbed 7-bit ASCII.</returns>
function PmErrorMessage(pId: Int64; const pError: EPipeModError; const pSecrets: TArray<string>): TJSONObject;

/// <summary>Replaces every occurrence of each secret (case-insensitive) by '***' and drops non-ASCII characters.</summary>
/// <param name="pText">The text.</param>
/// <param name="pSecrets">The secrets (empty strings ignored).</param>
/// <returns>The scrubbed 7-bit ASCII text.</returns>
/// <remarks>
/// Also masks 'password=...' / 'pwd=...' key values up to the next ';' or end of text.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.PipeMod.Client.TPipeModClient.Scrub (DRagLint.PipeMod.Client.pas), DRagLint.PipeMod.Client.TPmModuleProcess.AddStderrLine (DRagLint.PipeMod.Client.pas), DRagLint.PipeMod.ModuleMain.RunCli (DRagLint.PipeMod.ModuleMain.pas), DRagLint.PipeMod.ModuleMain.TPmCliContext.Log (DRagLint.PipeMod.ModuleMain.pas), DRagLint.PipeMod.ModuleMain.TPmCliContext.Warning (DRagLint.PipeMod.ModuleMain.pas) (+5 more)</para>
/// <para>Calls: DRagLint.PipeMod.Protocol.MaskKeyValues, DRagLint.PipeMod.Protocol.PmAscii, System.SysUtils.StringReplace</para>
/// <seealso cref="DRagLint.PipeMod.Protocol.MaskKeyValues"/>
/// <seealso cref="DRagLint.PipeMod.Protocol.PmAscii"/>
/// <seealso cref="System.SysUtils.StringReplace"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PmScrub(const pText: string; const pSecrets: TArray<string>): string;

/// <summary>Text reduced to 7-bit printable ASCII ('?' for anything else; tab / CR / LF become a space).</summary>
/// <param name="pText">The text.</param>
/// <returns>The ASCII text.</returns>
function PmAscii(const pText: string): string;

/// <summary>True when an expr is only the column name itself (plain or double-quoted), which every kind can evaluate.</summary>
/// <param name="pName">The column name.</param>
/// <param name="pExpr">The expr ('' counts as plain).</param>
/// <returns>True when plain.</returns>
function PmIsPlainExpr(const pName, pExpr: string): Boolean;

implementation

uses
  System.StrUtils;

const
  WIRE_NAMES: array[TPipeModWireType] of string = ('unsupported', 'bool', 'i16', 'i32', 'i64', 'f32', 'f64', 'dec',
    'date', 'time', 'ts', 'tstz', 'timetz', 'text', 'bytes', 'blob', 'memo');
  NOT_FATAL: array[0..8] of string = (E_UNSUPPORTED, E_OPEN, E_READ_ONLY, E_NO_TABLE, E_NO_COLUMN,
    E_EXPR_UNSUPPORTED, E_TYPE_UNSUPPORTED, E_CANCELLED, E_MODULE_TIMEOUT);
  KNOWN_CAPS: array[0..11] of string = (PM_CAP_READ, PM_CAP_WRITE_NEW, PM_CAP_EXPR_SQL, PM_CAP_ORDER_BY,
    PM_CAP_SKIP_ROWS, PM_CAP_SNAPSHOT, PM_CAP_COUNT_EXACT, PM_CAP_BLOB_STREAM, PM_CAP_TRUNCATE, PM_CAP_TZ,
    PM_CAP_FIELD_META, PM_CAP_FINISH);
  SECRET_MASK = '***';  // dl:ok hardcoded-credential@e949 -- REVIEWED 2026-12-05 v167 PIPEMOD-CORE: key NAMES the scrubber masks (password= / pwd=), not a secret value
  SECRET_KEYS: array[0..2] of string = ('password=', 'pwd=', '"password":');
  ASCII_FIRST = #32;
  ASCII_LAST = #126;
  DQUOTE = '"';

{ ---- EPipeModError ---- }

constructor EPipeModError.CreateCode(const pCode, pMsg: string);
begin
  inherited Create(pMsg);
  FCode := pCode;
  FBatch := -1;
  FRow := -1;
end;

function EPipeModError.At(const pTable, pColumn: string; pBatch, pRow: Int64): EPipeModError;
begin
  FTable := pTable;
  FColumn := pColumn;
  FBatch := pBatch;
  FRow := pRow;
  Result := Self;
end;

function EPipeModError.WithNative(const pNative: string): EPipeModError;
begin
  FNative := pNative;
  Result := Self;
end;

{ ---- names ---- }

function PmWireName(pWire: TPipeModWireType): string;
begin
  Result := WIRE_NAMES[pWire];
end;

function PmTryWireFromName(const pName: string; out pWire: TPipeModWireType): Boolean;
begin
  for var VWire := Low(TPipeModWireType) to High(TPipeModWireType) do
    if SameText(WIRE_NAMES[VWire], pName) then
    begin
      pWire := VWire;
      Exit(True);
    end;
  pWire := pwUnsupported;
  Result := False;
end;

function PmErrorIsFatal(const pCode: string): Boolean;
begin
  Result := not MatchStr(pCode, NOT_FATAL);
end;

function PmIsKnownCap(const pCap: string): Boolean;
begin
  Result := MatchStr(pCap, KNOWN_CAPS);
end;

function PmHasCap(const pCaps: TArray<string>; const pCap: string): Boolean;
begin
  Result := MatchStr(pCap, pCaps);
end;

{ ---- JSON ---- }

function PmMessage(const pName: string; pId: Int64): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('t', pName);
  if pId >= 0 then
    Result.AddPair('id', TJSONNumber.Create(pId));
end;

function PmJsonBytes(const pMsg: TJSONObject): TBytes;
begin
  Result := TEncoding.UTF8.GetBytes(pMsg.ToJSON);
end;

function PmParseMessage(const pPayload: TBytes): TJSONObject;
var
  VValue: TJSONValue;
begin
  try
    VValue := TJSONObject.ParseJSONValue(pPayload, 0, Length(pPayload), [TJSONObject.TJSONParseOption.IsUTF8,
      TJSONObject.TJSONParseOption.RaiseExc]);
  except
    on E: Exception do
      Exception.RaiseOuterException(EPipeModError.CreateCode(E_PROTOCOL, 'control frame is not JSON: ' + PmAscii(E.Message)));
  end;
  if (VValue is not TJSONObject) then
  begin
    VValue.Free;
    raise EPipeModError.CreateCode(E_PROTOCOL, 'control frame is not a JSON object');
  end;
  Result := TJSONObject(VValue);
  if Result.GetValue('t') is not TJSONString then
  begin
    Result.Free;
    raise EPipeModError.CreateCode(E_PROTOCOL, 'control frame has no "t"');
  end;
end;

function PmMessageName(const pMsg: TJSONObject): string;
begin
  Result := PmStr(pMsg, 't');
end;

function PmMessageId(const pMsg: TJSONObject): Int64;
begin
  Result := PmInt(pMsg, 'id', -1);
end;

function PmStr(const pMsg: TJSONObject; const pKey, pDefault: string): string;
var
  VValue: TJSONValue;
begin
  VValue := pMsg.GetValue(pKey);
  if (VValue = nil) or (VValue is TJSONNull) then
    Exit(pDefault);
  Result := VValue.Value;
end;

function PmInt(const pMsg: TJSONObject; const pKey: string; pDefault: Int64): Int64;
var
  VValue: TJSONValue;
begin
  VValue := pMsg.GetValue(pKey);
  if (VValue = nil) or (VValue is TJSONNull) then
    Exit(pDefault);
  if (VValue is not TJSONNumber) then
    raise EPipeModError.CreateCode(E_PROTOCOL, Format('key "%s" is not a number', [PmAscii(pKey)]));
  Result := TJSONNumber(VValue).AsInt64;
end;

function PmInt32(const pMsg: TJSONObject; const pKey: string; pDefault: Integer): Integer;
var
  VValue: Int64;
begin
  VValue := PmInt(pMsg, pKey, pDefault);
  if (VValue < Low(Integer)) or (VValue > High(Integer)) then
    raise EPipeModError.CreateCode(E_PROTOCOL, Format('key "%s" is out of the i32 range', [PmAscii(pKey)]));
  Result := Integer(VValue);
end;

function PmUInt32(const pMsg: TJSONObject; const pKey: string; pDefault: Cardinal): Cardinal;
var
  VValue: Int64;
begin
  VValue := PmInt(pMsg, pKey, pDefault);
  if (VValue < 0) or (VValue > High(Cardinal)) then
    raise EPipeModError.CreateCode(E_PROTOCOL, Format('key "%s" is out of the u32 range', [PmAscii(pKey)]));
  Result := Cardinal(VValue);
end;

{ The array under a key; nil when absent or null. }
function ArrayOf(const pMsg: TJSONObject; const pKey: string): TJSONArray;
var
  VValue: TJSONValue;
begin
  VValue := pMsg.GetValue(pKey);
  if (VValue = nil) or (VValue is TJSONNull) then
    Exit(nil);
  if VValue is not TJSONArray then
    raise EPipeModError.CreateCode(E_PROTOCOL, Format('key "%s" is not an array', [PmAscii(pKey)]));
  Result := TJSONArray(VValue);
end;
function PmBool(const pMsg: TJSONObject; const pKey: string; pDefault: Boolean): Boolean;
var
  VValue: TJSONValue;
begin
  VValue := pMsg.GetValue(pKey);
  Result := if VValue is TJSONBool then TJSONBool(VValue).AsBoolean else pDefault;
end;

function PmStrArray(const pMsg: TJSONObject; const pKey: string): TArray<string>;
var
  VArray: TJSONArray;
begin
  Result := nil;
  VArray := ArrayOf(pMsg, pKey);
  if VArray = nil then
    Exit;
  for var VItem in VArray do
  begin
    if (VItem is not TJSONString) then
      raise EPipeModError.CreateCode(E_PROTOCOL, Format('key "%s" holds a non-string', [PmAscii(pKey)]));
    Result := Result + [VItem.Value];
  end;
end;

function PmStrArrayJson(const pItems: TArray<string>): TJSONArray;
begin
  Result := TJSONArray.Create;
  for var VItem in pItems do
    Result.Add(VItem);
end;

function PmColumnToJson(const pColumn: TPipeModColumn): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', pColumn.Name);
  Result.AddPair('wire', PmWireName(pColumn.Wire));
  Result.AddPair('native', pColumn.Native);
  Result.AddPair('size', TJSONNumber.Create(pColumn.Size));
  Result.AddPair('precision', TJSONNumber.Create(pColumn.Precision));
  Result.AddPair('scale', TJSONNumber.Create(pColumn.Scale));
  Result.AddPair('nullable', TJSONBool.Create(pColumn.Nullable));
  Result.AddPair('charset', pColumn.Charset);
  Result.AddPair('codepage', TJSONNumber.Create(pColumn.Codepage));
  Result.AddPair('key', TJSONBool.Create(pColumn.Key));
  Result.AddPair('identity', TJSONBool.Create(pColumn.Identity));
  Result.AddPair('computed', TJSONBool.Create(pColumn.Computed));
  Result.AddPair('fixed', TJSONBool.Create(pColumn.Fixed));
end;

function PmColumnFromJson(const pJson: TJSONObject): TPipeModColumn;
begin
  Result := Default(TPipeModColumn);
  Result.Name := PmStr(pJson, 'name');
  if Result.Name = '' then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'column without "name"');
  if not PmTryWireFromName(PmStr(pJson, 'wire'), Result.Wire) then
    raise EPipeModError.CreateCode(E_PROTOCOL, Format('column %s: unknown wire type "%s"',
      [PmAscii(Result.Name), PmAscii(PmStr(pJson, 'wire'))]));
  Result.Native := PmStr(pJson, 'native');
  Result.Size := PmInt32(pJson, 'size', 0);
  Result.Precision := PmInt32(pJson, 'precision', 0);
  Result.Scale := PmInt32(pJson, 'scale', 0);
  Result.Nullable := PmBool(pJson, 'nullable', True);
  Result.Charset := PmStr(pJson, 'charset');
  Result.Codepage := PmInt32(pJson, 'codepage', 0);
  Result.Key := PmBool(pJson, 'key', False);
  Result.Identity := PmBool(pJson, 'identity', False);
  Result.Computed := PmBool(pJson, 'computed', False);
  Result.Fixed := PmBool(pJson, 'fixed', False);
end;

function PmColumnsToJson(const pColumns: TArray<TPipeModColumn>): TJSONArray;
begin
  Result := TJSONArray.Create;
  for var VColumn in pColumns do
    Result.AddElement(PmColumnToJson(VColumn));
end;

function PmColumnsFromJson(const pMsg: TJSONObject; const pKey: string): TArray<TPipeModColumn>;
var
  VArray: TJSONArray;
begin
  Result := nil;
  VArray := ArrayOf(pMsg, pKey);
  if VArray = nil then
    Exit;
  for var VItem in VArray do
  begin
    if (VItem is not TJSONObject) then
      raise EPipeModError.CreateCode(E_PROTOCOL, Format('key "%s" holds a non-object', [PmAscii(pKey)]));
    Result := Result + [PmColumnFromJson(TJSONObject(VItem))];
  end;
end;

function PmErrorMessage(pId: Int64; const pError: EPipeModError; const pSecrets: TArray<string>): TJSONObject;
begin
  Result := PmMessage(PM_T_ERROR, pId);
  Result.AddPair('code', pError.Code);
  Result.AddPair('fatal', TJSONBool.Create(PmErrorIsFatal(pError.Code)));
  Result.AddPair('msg', PmScrub(pError.Message, pSecrets));
  if pError.Table <> '' then
    Result.AddPair('table', pError.Table);
  if pError.Column <> '' then
    Result.AddPair('column', pError.Column);
  if pError.Batch >= 0 then
    Result.AddPair('batch', TJSONNumber.Create(pError.Batch));
  if pError.Row >= 0 then
    Result.AddPair('row', TJSONNumber.Create(pError.Row));
  if pError.Native <> '' then
    Result.AddPair('native', PmScrub(pError.Native, pSecrets));
end;

{ ---- text ---- }

function PmAscii(const pText: string): string;
var
  VBuilder: TStringBuilder;
begin
  VBuilder := TStringBuilder.Create(Length(pText));
  try
    for var VChar in pText do
      if CharInSet(VChar, [ASCII_FIRST..ASCII_LAST]) then
        VBuilder.Append(VChar)
      else if CharInSet(VChar, [#9, #10, #13]) then
        VBuilder.Append(' ')
      else
        VBuilder.Append('?');
    Result := VBuilder.ToString;
  finally
    VBuilder.Free;
  end;
end;

function MaskKeyValues(const pText: string): string;
var
  VPos, VEnd: Integer;
begin
  Result := pText;
  for var VKey in SECRET_KEYS do
  begin
    VPos := Pos(LowerCase(VKey), LowerCase(Result));
    while VPos > 0 do
    begin
      VEnd := VPos + Length(VKey);
      while (VEnd <= Length(Result)) and not CharInSet(Result[VEnd], [';', ',', '}', ' ']) do
        Inc(VEnd);
      Result := Copy(Result, 1, VPos + Length(VKey) - 1) + SECRET_MASK + Copy(Result, VEnd, MaxInt);
      VPos := PosEx(LowerCase(VKey), LowerCase(Result), VPos + Length(VKey) + Length(SECRET_MASK));
    end;
  end;
end;

function PmScrub(const pText: string; const pSecrets: TArray<string>): string;
begin
  Result := pText;
  for var VSecret in pSecrets do
    if VSecret <> '' then
      Result := StringReplace(Result, VSecret, SECRET_MASK, [rfReplaceAll, rfIgnoreCase]);
  Result := PmAscii(MaskKeyValues(Result));
end;

function PmIsPlainExpr(const pName, pExpr: string): Boolean;
begin
  Result := (pExpr = '') or (pExpr = pName) or (pExpr = DQUOTE + StringReplace(pName, DQUOTE, DQUOTE + DQUOTE,
    [rfReplaceAll]) + DQUOTE);
end;

end.
