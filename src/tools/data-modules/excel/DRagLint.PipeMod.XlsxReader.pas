unit DRagLint.PipeMod.XlsxReader;

{ drag-lint 2.2 lane D02 (SPEC-PIPEMOD 8.4): the .xlsx reader core of the Excel data module. Reads an Office Open
  XML workbook directly -- System.Zip over a share-deny-none file stream plus a forward-only XML pass over each part
  -- with no Excel, no OLE / COM and no ACE driver, so it runs on a server and in Win64. Read only.

  One sheet = one table. The header row names the fields; the column types are inferred from the first infer_rows
  data rows and then VALIDATED over the rest of the sheet while it streams: a late cell that does not fit is E_ROW
  naming sheet, column, row and value, never a silent coercion. One row is in memory at a time (plus the inference
  window); sharedStrings.xml is spooled to the job's temp folder when its part is larger than the spool limit.
  The module driver (lane D03, dl-data-excel.exe) maps TXlsxWorkbook / TXlsxSheetReader onto IPipeModDriver. }

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  DRagLint.PipeMod.Protocol,
  DRagLint.PipeMod.Wire,
  DRagLint.PipeMod.XlsxReader.Infer;

const
  /// <summary>conn header_row default: the first sheet row holds the field names.</summary>
  XLSX_DEFAULT_HEADER_ROW = 1;
  /// <summary>conn infer_rows default: data rows the types are inferred from (0 = the whole sheet first).</summary>
  XLSX_DEFAULT_INFER_ROWS = 200;
  /// <summary>Spool limit: a sharedStrings.xml part larger than this (uncompressed) is spooled to the temp folder.
  /// </summary>
  XLSX_DEFAULT_SPOOL_BYTES = Int64(64) * 1024 * 1024;
  /// <summary>Warning: a column whose inference rows mix categories is delivered as text.</summary>
  W_MIXED_COLUMN = 'W_MIXED_COLUMN';
  /// <summary>Warning: an empty header cell; the field is named COLUMN_n.</summary>
  W_HEADER_EMPTY = 'W_HEADER_EMPTY';
  /// <summary>Warning: a repeated header name; the field gets _2, _3 ...</summary>
  W_HEADER_DUPLICATE = 'W_HEADER_DUPLICATE';
  /// <summary>Warning: an error value (#N/A, #DIV/0! ...) delivered as NULL.</summary>
  W_CELL_ERROR = 'W_CELL_ERROR';
  /// <summary>Warning: non-empty rows below the empty row that ends the table are not read.</summary>
  W_ROWS_AFTER_EMPTY = 'W_ROWS_AFTER_EMPTY';
  /// <summary>Warning: sharedStrings.xml is over the spool limit but no temp folder was given; held in memory.
  /// </summary>
  W_SPOOL_NO_TMPDIR = 'W_SPOOL_NO_TMPDIR';
  /// <summary>Warning: the 1900 date system's phantom day 1900-02-29 (serial 60) delivered as NULL.</summary>
  W_INVALID_DATE = 'W_INVALID_DATE';

type
  /// <summary>Receives a warning (never loses data: the value it names is delivered as stated in the message).
  /// </summary>
  /// <param name="pCode">W_... code of this unit.</param>
  /// <param name="pMsg">7-bit ASCII text.</param>
  /// <param name="pSheet">Sheet name ('' when not about one sheet).</param>
  /// <param name="pColumn">Field name ('' when not about one column).</param>
  TXlsxWarningEvent = reference to procedure(const pCode, pMsg, pSheet, pColumn: string);

  /// <summary>A wire type forced by the conn ("types": {"COL": "text"}), skipping inference for that column.</summary>
  TXlsxTypeOverride = record
    /// <summary>Field name (case-insensitive; a name no sheet has is ignored).</summary>
    Column: string;
    /// <summary>pwText, pwBool, pwI64, pwDec, pwDate, pwTs or pwTime.</summary>
    Wire: TPipeModWireType;
  end;

  /// <summary>Reader options; the conn keys of SPEC-PIPEMOD 8.4 plus the job's temp folder.</summary>
  TXlsxOptions = record
    /// <summary>1-based sheet row holding the field names (conn header_row).</summary>
    HeaderRow: Integer;
    /// <summary>Data rows the types are inferred from; 0 = scan the whole sheet first (conn infer_rows).</summary>
    InferRows: Integer;
    /// <summary>Only this sheet is a table ('' = every worksheet; conn sheet).</summary>
    Sheet: string;
    /// <summary>Forced wire types (conn types).</summary>
    Types: TArray<TXlsxTypeOverride>;
    /// <summary>The job's temp folder (job.tmp_dir) for the shared-strings spool; '' = never spool.</summary>
    TmpDir: string;
    /// <summary>Spool limit in bytes (uncompressed sharedStrings.xml).</summary>
    SpoolBytes: Int64;
    /// <summary>The defaults: header row 1, 200 inference rows, every sheet, no temp folder, 64 MiB.</summary>
    /// <returns>The options.</returns>
    class function Defaults: TXlsxOptions; static;
    /// <summary>Options from an open frame's conn object (file is read by the caller).</summary>
    /// <param name="pConn">conn: header_row, infer_rows, sheet, types; nil = the defaults.</param>
    /// <param name="pTmpDir">job.tmp_dir.</param>
    /// <returns>The options.</returns>
    /// <exception cref="EPipeModError">E_OPEN: header_row below 1, infer_rows below 0, or a types entry that is not
    /// a supported wire name.</exception>
    class function OfConn(const pConn: TJSONObject; const pTmpDir: string): TXlsxOptions; static;
  end;

  /// <summary>One worksheet of the workbook, in workbook order.</summary>
  TXlsxSheetInfo = record
    /// <summary>Sheet name as the workbook spells it (= the table name).</summary>
    Name: string;
    /// <summary>Package part of the sheet XML (e.g. xl/worksheets/sheet1.xml).</summary>
    Part: string;
    /// <summary>True for a hidden / very hidden sheet (still a table).</summary>
    Hidden: Boolean;
  end;

  TXlsxSheetReader = class;

  /// <summary>An open .xlsx workbook: sheet list, date system, styles and the shared-string table.</summary>
  /// <remarks>
  /// Ownership: the caller frees the workbook AFTER every TXlsxSheetReader it opened (they read its strings and
  /// styles). The file is opened share-deny-none (a workbook open in Excel can be read) and is not held open
  /// between calls: each sheet reader opens its own handle. A spool file lives in TmpDir until Destroy deletes it.
  /// Not thread-safe.
  /// </remarks>
  TXlsxWorkbook = class
  private
    FFileName: string;
    FOptions: TXlsxOptions;
    FOnWarning: TXlsxWarningEvent;
    FSheets: TArray<TXlsxSheetInfo>;
    FDate1904: Boolean;
    FStyleClass: TArray<TXlsxDateClass>;
    FStrings: TArray<string>;
    FStringCount: Integer;
    FMemoryBytes: Int64;
    FSpoolName: string;
    FSpool: TFileStream;
    FSpoolOffsets: TArray<Int64>;
    FSpoolLengths: TArray<Integer>;
    FCacheIndex: TArray<Integer>;
    FCacheText: TArray<string>;
    procedure Load;
    procedure LoadStyles(const pBytes: TBytes);
    procedure LoadSharedStrings(pSource: TStream; pSpool: Boolean);
    procedure AddString(const pText: string);
    function GetSpooled: Boolean;
  public
    /// <summary>Opens the workbook and loads its sheet list, styles and shared strings.</summary>
    /// <param name="pFileName">The .xlsx / .xlsm file.</param>
    /// <param name="pOptions">Options (TXlsxOptions.Defaults / OfConn).</param>
    /// <param name="pOnWarning">Warning receiver; nil = warnings are dropped.</param>
    /// <exception cref="EPipeModError">E_OPEN: missing file, a .xls / OLE2 compound file ("save as .xlsx"), an
    /// .xlsb, not a ZIP package, no workbook part, malformed XML. E_NO_TABLE: options.Sheet names no sheet.
    /// </exception>
    constructor Create(const pFileName: string; const pOptions: TXlsxOptions; const pOnWarning: TXlsxWarningEvent = nil);
    /// <summary>Frees the strings and deletes the spool file.</summary>
    destructor Destroy; override;
    /// <summary>The worksheets that are tables (options.Sheet filters), in workbook order.</summary>
    /// <returns>The sheets (chart sheets are never listed).</returns>
    function Sheets: TArray<TXlsxSheetInfo>;
    /// <summary>Finds a sheet by name (case-insensitive, like Excel).</summary>
    /// <param name="pName">Sheet name.</param>
    /// <param name="pInfo">The sheet when found.</param>
    /// <returns>True when found.</returns>
    function FindSheet(const pName: string; out pInfo: TXlsxSheetInfo): Boolean;
    /// <summary>Opens a sheet for reading: reads the header and the inference window, fixes the columns.</summary>
    /// <param name="pName">Sheet name.</param>
    /// <returns>The reader; the caller frees it before the workbook.</returns>
    /// <exception cref="EPipeModError">E_NO_TABLE: no such sheet. E_OPEN: malformed sheet XML.</exception>
    function OpenSheet(const pName: string): TXlsxSheetReader;
    /// <summary>Exact data-row count of a sheet (a full pass; the rows a reader would deliver).</summary>
    /// <param name="pName">Sheet name.</param>
    /// <returns>Rows below the header up to the empty row that ends the table.</returns>
    /// <exception cref="EPipeModError">E_NO_TABLE: no such sheet.</exception>
    function CountRows(const pName: string): Int64;
    /// <summary>Shared string by index (from memory or the spool).</summary>
    /// <param name="pIndex">0-based index.</param>
    /// <returns>The string.</returns>
    /// <exception cref="EPipeModError">E_OPEN: index out of range.</exception>
    function SharedString(pIndex: Integer): string;
    /// <summary>What the number format of a cell style shows.</summary>
    /// <param name="pStyle">The s attribute (cellXfs index).</param>
    /// <returns>xdcNone for an unknown index.</returns>
    function StyleDateClass(pStyle: Integer): TXlsxDateClass;
    /// <summary>The file.</summary>
    property FileName: string read FFileName;
    /// <summary>The options in force.</summary>
    property Options: TXlsxOptions read FOptions;
    /// <summary>True for the 1904 date system (workbookPr date1904).</summary>
    property Date1904: Boolean read FDate1904;
    /// <summary>Number of shared strings.</summary>
    property SharedStringCount: Integer read FStringCount;
    /// <summary>True when the shared strings live in the spool file.</summary>
    property SharedStringsSpooled: Boolean read GetSpooled;
    /// <summary>Bytes of shared-string text held in memory (UTF-16).</summary>
    property SharedStringsMemoryBytes: Int64 read FMemoryBytes;
    /// <summary>The spool file ('' when not spooled).</summary>
    property SpoolFileName: string read FSpoolName;
  end;

  /// <summary>Streams the data rows of one sheet as typed pipe-module rows.</summary>
  /// <remarks>
  /// Columns are fixed at creation: the header row (trimmed; empty = COLUMN_n; repeats _2, _3) widened to the
  /// last column that holds data in the inference window. A row has one value per column; an empty or error cell
  /// is NULL. The table ends at the first entirely empty row (W_ROWS_AFTER_EMPTY when non-empty rows follow).
  /// Raised by Next (E_ROW, fatal for the table): a late cell that does not fit its column's type, a value in a
  /// column right of the last column. Ownership: freed by the caller, before its workbook. Not thread-safe.
  /// </remarks>
  TXlsxSheetReader = class
  private
    FBook: TXlsxWorkbook;
    FInfo: TXlsxSheetInfo;
    FFeed: TObject;
    FColumns: TArray<TPipeModColumn>;
    FLenient: TArray<Boolean>;
    FBuffer: TArray<TXlsxRawRow>;
    FBufferCount: Integer;
    FBufferPos: Integer;
    FRowsRead: Int64;
    FLastSheetRow: Integer;
    FErrorWarnings: Integer;
    FInferRows: Integer;
    procedure Infer;
    procedure Warn(const pCode, pMsg, pColumn: string);
    function ConvertRow(const pRaw: TXlsxRawRow): TPipeModRow;
  public
    /// <summary>Opens the sheet: header, inference window (or a whole-sheet inference pass), columns.</summary>
    /// <param name="pBook">The workbook; must outlive the reader.</param>
    /// <param name="pInfo">The sheet.</param>
    constructor Create(pBook: TXlsxWorkbook; const pInfo: TXlsxSheetInfo);
    /// <summary>Closes the sheet stream.</summary>
    destructor Destroy; override;
    /// <summary>The columns: name, wire type, native = "xlsx &lt;category&gt;", nullable.</summary>
    /// <returns>One per field, in sheet order.</returns>
    function Columns: TArray<TPipeModColumn>;
    /// <summary>Reads the next data row.</summary>
    /// <param name="pRow">One value per column.</param>
    /// <returns>False at the end of the table.</returns>
    /// <exception cref="EPipeModError">E_ROW (sheet, column, 0-based data row; the message names the cell, the
    /// value and the advice infer_rows 0 / types).</exception>
    function Next(out pRow: TPipeModRow): Boolean;
    /// <summary>The sheet.</summary>
    property Sheet: TXlsxSheetInfo read FInfo;
    /// <summary>Data rows delivered so far.</summary>
    property RowsRead: Int64 read FRowsRead;
    /// <summary>1-based sheet row of the last delivered row (0 before the first).</summary>
    property LastSheetRow: Integer read FLastSheetRow;
  end;

implementation

{ CONTRACT STUB (lane D02): the interface above is the reader API D03 builds on; the bodies below are empty on
  purpose (no sheets, no rows) so the v220d02 tests can be watched failing before the reader is implemented. }

class function TXlsxOptions.Defaults: TXlsxOptions;
begin
  Result := Default(TXlsxOptions);
  Result.HeaderRow := XLSX_DEFAULT_HEADER_ROW;
  Result.InferRows := XLSX_DEFAULT_INFER_ROWS;
  Result.SpoolBytes := XLSX_DEFAULT_SPOOL_BYTES;
end;

class function TXlsxOptions.OfConn(const pConn: TJSONObject; const pTmpDir: string): TXlsxOptions;
begin
  Result := Defaults;
  Result.TmpDir := pTmpDir;
end;

constructor TXlsxWorkbook.Create(const pFileName: string; const pOptions: TXlsxOptions;
  const pOnWarning: TXlsxWarningEvent);
begin
  inherited Create;
  FFileName := pFileName;
  FOptions := pOptions;
  FOnWarning := pOnWarning;
end;

destructor TXlsxWorkbook.Destroy;
begin
  inherited;
end;

procedure TXlsxWorkbook.Load;
begin
end;

procedure TXlsxWorkbook.LoadStyles(const pBytes: TBytes);
begin
end;

procedure TXlsxWorkbook.LoadSharedStrings(pSource: TStream; pSpool: Boolean);
begin
end;

procedure TXlsxWorkbook.AddString(const pText: string);
begin
end;

function TXlsxWorkbook.GetSpooled: Boolean;
begin
  Result := False;
end;

function TXlsxWorkbook.Sheets: TArray<TXlsxSheetInfo>;
begin
  Result := nil;
end;

function TXlsxWorkbook.FindSheet(const pName: string; out pInfo: TXlsxSheetInfo): Boolean;
begin
  pInfo := Default(TXlsxSheetInfo);
  Result := False;
end;

function TXlsxWorkbook.OpenSheet(const pName: string): TXlsxSheetReader;
var
  VInfo: TXlsxSheetInfo;
begin
  VInfo := Default(TXlsxSheetInfo);
  VInfo.Name := pName;
  Result := TXlsxSheetReader.Create(Self, VInfo);
end;

function TXlsxWorkbook.CountRows(const pName: string): Int64;
begin
  Result := 0;
end;

function TXlsxWorkbook.SharedString(pIndex: Integer): string;
begin
  Result := '';
end;

function TXlsxWorkbook.StyleDateClass(pStyle: Integer): TXlsxDateClass;
begin
  Result := xdcNone;
end;

constructor TXlsxSheetReader.Create(pBook: TXlsxWorkbook; const pInfo: TXlsxSheetInfo);
begin
  inherited Create;
  FBook := pBook;
  FInfo := pInfo;
end;

destructor TXlsxSheetReader.Destroy;
begin
  inherited;
end;

procedure TXlsxSheetReader.Infer;
begin
end;

procedure TXlsxSheetReader.Warn(const pCode, pMsg, pColumn: string);
begin
end;

function TXlsxSheetReader.ConvertRow(const pRaw: TXlsxRawRow): TPipeModRow;
begin
  Result := nil;
end;

function TXlsxSheetReader.Columns: TArray<TPipeModColumn>;
begin
  Result := nil;
end;

function TXlsxSheetReader.Next(out pRow: TPipeModRow): Boolean;
begin
  pRow := nil;
  Result := False;
end;

end.