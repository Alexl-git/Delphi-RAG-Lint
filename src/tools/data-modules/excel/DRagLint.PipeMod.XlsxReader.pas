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
    FSharedStringCount: Integer;
    FSharedStringsMemoryBytes: Int64;
    FSpoolFileName: string;
    FSpool: TFileStream;
    FSpoolOffsets: TArray<Int64>;
    FSpoolLengths: TArray<Integer>;
    FCacheIndex: TArray<Integer>;
    FCacheText: TArray<string>;
    procedure Load;
    procedure LoadStyles(const pBytes: TBytes);
    procedure LoadSharedStrings(pSource: TStream; pSpool: Boolean);
    procedure AddString(const pText: string);
    function GetSharedStringsSpooled: Boolean;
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
    property SharedStringCount: Integer read FSharedStringCount;
    /// <summary>True when the shared strings live in the spool file.</summary>
    property SharedStringsSpooled: Boolean read GetSharedStringsSpooled;
    /// <summary>Bytes of shared-string text held in memory (UTF-16).</summary>
    property SharedStringsMemoryBytes: Int64 read FSharedStringsMemoryBytes;
    /// <summary>The spool file ('' when not spooled).</summary>
    property SpoolFileName: string read FSpoolFileName;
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
    FSheet: TXlsxSheetInfo;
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
    property Sheet: TXlsxSheetInfo read FSheet;
    /// <summary>Data rows delivered so far.</summary>
    property RowsRead: Int64 read FRowsRead;
    /// <summary>1-based sheet row of the last delivered row (0 before the first).</summary>
    property LastSheetRow: Integer read FLastSheetRow;
  end;

implementation

uses
  DRagLint.Core.DirWalk,
  System.Math,
  System.StrUtils,
  System.IOUtils,
  System.Zip,
  DRagLint.PipeMod.XlsxReader.Xml;

const
  CACHE_SIZE = 4096;
  OLE2_MAGIC: array[0..7] of Byte = ($D0, $CF, $11, $E0, $A1, $B1, $1A, $E1);
  ZIP_MAGIC_0 = Ord('P');
  ZIP_MAGIC_1 = Ord('K');
  MAX_ERROR_WARNINGS = 10;
  MSG_VALUE_MAX = 60;
  ASCII_LAST = 126;
  HEX_UNIT_DIGITS = 4;
  STRINGS_GROW = 1024;
  BUFFER_GROW = 16;
  { the t= attribute of a cell (ECMA-376 ST_CellType), in CT_ order }
  CELL_TYPES: array[0..5] of string = ('s', 'inlineStr', 'str', 'b', 'e', 'd');
  CT_SHARED = 0;
  CT_INLINE = 1;
  CT_FORMULA_STRING = 2;
  CT_BOOL = 3;
  CT_ERROR = 4;
  CT_ISO_DATE = 5;
  REL_OFFICE_DOCUMENT = '/officeDocument';
  REL_WORKSHEET = '/worksheet';
  REL_SHARED_STRINGS = '/sharedStrings';
  REL_STYLES = '/styles';
  DEFAULT_WORKBOOK_PART = 'xl/workbook.xml';

type
  TZipPart = record
    Index: Integer;
    Size: Int64;
  end;

  /// <summary>One open handle on the package: file stream (share deny none) + ZIP directory.</summary>
  TXlsxPackage = class
  private
    FFile: TFileStream;
    FZip: TZipFile;
    FNames: TDictionary<string, Integer>;
  public
    constructor Create(const pFileName: string);
    destructor Destroy; override;
    function Find(const pPart: string; out pFound: TZipPart): Boolean;
    function ReadBytes(const pPart: string): TBytes;
    function OpenStream(const pPart: string): TStream;
  end;

  /// <summary>Raw rows of one sheet in sheet order, from sheetData.</summary>
  TXlsxSheetScanner = class
  private
    FBook: TXlsxWorkbook;
    FPackage: TXlsxPackage;
    FXml: TXlsxXmlReader;
    FInData: Boolean;
    FDone: Boolean;
    FLastRow: Integer;
    function ReadCell(var pLastCol: Integer; out pCell: TXlsxCell): Boolean;
    function InlineText: string;
  public
    constructor Create(pBook: TXlsxWorkbook; const pPart: string);
    destructor Destroy; override;
    function NextRow(out pRow: TXlsxRawRow): Boolean;
  end;

  /// <summary>Header + data rows of a sheet: skips rows above the header, ends at the first empty row.</summary>
  TXlsxRowFeed = class
  private
    FScanner: TXlsxSheetScanner;
    FHeader: TXlsxRawRow;
    FPending: TXlsxRawRow;
    FHasPending: Boolean;
    FExpected: Integer;
    FEnded: Boolean;
    FEndRow: Integer;
    FTrailing: Integer;
  public
    constructor Create(pBook: TXlsxWorkbook; const pPart: string; pHeaderRow: Integer);
    destructor Destroy; override;
    function NextData(out pRow: TXlsxRawRow): Boolean;
    property Header: TXlsxRawRow read FHeader;
    property EndRow: Integer read FEndRow;
    property Trailing: Integer read FTrailing;
  end;

function OpenError(const pFile, pWhy: string): EPipeModError;
begin
  Result := EPipeModError.CreateCode(E_OPEN, Format('%s: %s', [ExtractFileName(pFile), pWhy]));
end;

function AsciiSafe(const pText: string): string;
var
  C: Char;
  VOut: TStringBuilder;
begin
  VOut := TStringBuilder.Create;
  try
    for C in pText do
      if InRange(Ord(C), Ord(' '), ASCII_LAST) then
        VOut.Append(C)
      else
        VOut.Append('\u' + IntToHex(Ord(C), HEX_UNIT_DIGITS));
    Result := VOut.ToString;
  finally
    VOut.Free;
  end;
end;

function ShortValue(const pText: string): string;
begin
  Result := if Length(pText) > MSG_VALUE_MAX then Copy(pText, 1, MSG_VALUE_MAX) + '...' else pText;
  Result := AsciiSafe(Result);
end;

function OpenShared(const pFileName: string): TFileStream;
begin
  { share deny none: a workbook open in Excel (which holds it deny-write) can still be read }
  Result := nil;
  try
    Result := TFileStream.Create(pFileName, fmOpenRead or fmShareDenyNone);
  except
    on E: EFOpenError do
      Exception.RaiseOuterException(OpenError(pFileName, 'cannot open the file (' + AsciiSafe(E.Message) + ')'));
  end;
end;

{ ---- part paths ---- }

function PartDir(const pPart: string): string;
var
  VSlash: Integer;
begin
  VSlash := LastDelimiter('/', pPart);
  Result := Copy(pPart, 1, VSlash);
end;

function ResolveTarget(const pBaseDir, pTarget: string): string;
var
  VParts: TArray<string>;
  VOut: TList<string>;
  S: string;
begin
  Result := if pTarget.StartsWith('/') then Copy(pTarget, 2, MaxInt) else pBaseDir + pTarget;
  VParts := Result.Split(['/']);
  VOut := TList<string>.Create;
  try
    for S in VParts do
      if S = '..' then
      begin
        if VOut.Count > 0 then
          VOut.Delete(VOut.Count - 1);
      end
      else if (S <> '.') and (S <> '') then
        VOut.Add(S);
    Result := string.Join('/', VOut.ToArray);
  finally
    VOut.Free;
  end;
end;

{ ---- TXlsxPackage ---- }

constructor TXlsxPackage.Create(const pFileName: string);
var
  I: Integer;
begin
  inherited Create;
  FNames := TDictionary<string, Integer>.Create;
  FFile := OpenShared(pFileName);
  FZip := TZipFile.Create;
  try
    FZip.Open(FFile, zmRead);  // dl:ok dataset-open-without-close@5c34 -- REVIEWED 2026-12-21 v220 D02: a TZipFile, not a dataset; Destroy closes it (the package object's lifetime is the handle's)
  except
    on E: Exception do
      Exception.RaiseOuterException(OpenError(pFileName, 'not an .xlsx package (ZIP directory unreadable: ' +
        AsciiSafe(E.Message) + ')'));
  end;
  for I := 0 to FZip.FileCount - 1 do
    FNames.AddOrSetValue(LowerCase(FZip.FileNames[I]), I);
end;

destructor TXlsxPackage.Destroy;
begin
  if FZip <> nil then
    FZip.Close;
  FZip.Free;
  FFile.Free;
  FNames.Free;
  inherited;
end;

function TXlsxPackage.Find(const pPart: string; out pFound: TZipPart): Boolean;
var
  VIndex: Integer;
begin
  pFound := Default(TZipPart);
  Result := FNames.TryGetValue(LowerCase(pPart), VIndex);
  if Result then
  begin
    pFound.Index := VIndex;
    pFound.Size := FZip.FileInfos[VIndex].UncompressedSize64;
  end;
end;

function TXlsxPackage.ReadBytes(const pPart: string): TBytes;
var
  VPart: TZipPart;
begin
  if not Find(pPart, VPart) then
    Exit(nil);
  FZip.Read(VPart.Index, Result);
end;

function TXlsxPackage.OpenStream(const pPart: string): TStream;
var
  VPart: TZipPart;
  VHeader: TZipHeader;
begin
  if not Find(pPart, VPart) then
    Exit(nil);
  FZip.Read(VPart.Index, Result, VHeader);
end;

{ ---- TXlsxOptions ---- }

class function TXlsxOptions.Defaults: TXlsxOptions;
begin
  Result := Default(TXlsxOptions);
  Result.HeaderRow := XLSX_DEFAULT_HEADER_ROW;
  Result.InferRows := XLSX_DEFAULT_INFER_ROWS;
  Result.SpoolBytes := XLSX_DEFAULT_SPOOL_BYTES;
end;

class function TXlsxOptions.OfConn(const pConn: TJSONObject; const pTmpDir: string): TXlsxOptions;
var
  VTypes: TJSONObject;
  VPair: TJSONPair;
  VOver: TXlsxTypeOverride;
begin
  Result := Defaults;
  Result.TmpDir := pTmpDir;
  if pConn = nil then
    Exit;
  Result.HeaderRow := pConn.GetValue<Integer>('header_row', XLSX_DEFAULT_HEADER_ROW);
  Result.InferRows := pConn.GetValue<Integer>('infer_rows', XLSX_DEFAULT_INFER_ROWS);
  Result.Sheet := pConn.GetValue<string>('sheet', '');
  if Result.HeaderRow < 1 then
    raise EPipeModError.CreateCode(E_OPEN, 'conn header_row must be 1 or more');
  if Result.InferRows < 0 then
    raise EPipeModError.CreateCode(E_OPEN, 'conn infer_rows must be 0 (whole sheet) or more');
  VTypes := pConn.GetValue('types') as TJSONObject;
  if VTypes = nil then
    Exit;
  for VPair in VTypes do
  begin
    VOver.Column := VPair.JsonString.Value;
    if not PmTryWireFromName(VPair.JsonValue.Value, VOver.Wire)
      or (VOver.Wire not in [pwText, pwBool, pwI64, pwDec, pwDate, pwTs, pwTime]) then
      raise EPipeModError.CreateCode(E_OPEN, Format('conn types.%s: "%s" is not one of text, bool, i64, dec, date, ' +
        'ts, time', [AsciiSafe(VOver.Column), AsciiSafe(VPair.JsonValue.Value)]));
    Result.Types := Result.Types + [VOver];
  end;
end;

{ ---- TXlsxWorkbook ---- }

constructor TXlsxWorkbook.Create(const pFileName: string; const pOptions: TXlsxOptions;
  const pOnWarning: TXlsxWarningEvent);
var
  VInfo: TXlsxSheetInfo;
  I: Integer;
begin
  inherited Create;
  FFileName := pFileName;
  FOptions := pOptions;
  FOnWarning := pOnWarning;
  SetLength(FCacheIndex, CACHE_SIZE);
  SetLength(FCacheText, CACHE_SIZE);
  for I := 0 to CACHE_SIZE - 1 do
    FCacheIndex[I] := -1;
  Load;
  if (FOptions.Sheet <> '') and not FindSheet(FOptions.Sheet, VInfo) then
    raise EPipeModError.CreateCode(E_NO_TABLE, Format('%s: no sheet "%s"', [ExtractFileName(pFileName),
      AsciiSafe(FOptions.Sheet)]));
end;

destructor TXlsxWorkbook.Destroy;
begin
  FSpool.Free;
  if FSpoolFileName <> '' then
    System.SysUtils.DeleteFile(FSpoolFileName);
  inherited;
end;

procedure CheckSignature(const pFileName: string);
var
  VFile: TFileStream;
  VHead: array[0..7] of Byte;
  VRead: Integer;
begin
  if not FileExists(pFileName) then
    raise OpenError(pFileName, 'file not found');
  if SameText(ExtractFileExt(pFileName), '.xls') then
    raise OpenError(pFileName, 'a .xls (Excel 97-2003 BIFF) workbook is not read: save it as .xlsx');
  VFile := OpenShared(pFileName);
  try
    FillChar(VHead, SizeOf(VHead), 0);
    VRead := VFile.Read(VHead, SizeOf(VHead));
  finally
    VFile.Free;
  end;
  if (VRead = SizeOf(VHead)) and CompareMem(@VHead[0], @OLE2_MAGIC[0], SizeOf(VHead)) then
    raise OpenError(pFileName, 'an OLE2 compound file (a .xls workbook, or a password-protected .xlsx) is not read: ' +
      'save it as an unprotected .xlsx');
  if (VRead < 2) or (VHead[0] <> ZIP_MAGIC_0) or (VHead[1] <> ZIP_MAGIC_1) then
    raise OpenError(pFileName, 'not an .xlsx package (no ZIP signature)');
end;

function XmlOf(const pBytes: TBytes): TXlsxXmlReader;
begin
  Result := TXlsxXmlReader.Create(TBytesStream.Create(pBytes), True);
end;

type
  TRel = record
    Id: string;
    RelType: string;
    Target: string;
  end;

function ReadRels(pPackage: TXlsxPackage; const pRelsPart, pBaseDir: string): TArray<TRel>;
var
  VXml: TXlsxXmlReader;
  VRel: TRel;
  VBytes: TBytes;
begin
  Result := nil;
  VBytes := pPackage.ReadBytes(pRelsPart);
  if VBytes = nil then
    Exit;
  VXml := XmlOf(VBytes);
  try
    while VXml.Next <> xtEof do
      if (VXml.Token = xtStart) and (VXml.LocalName = 'Relationship') then
      begin
        VRel.Id := VXml.Attr('Id');
        VRel.RelType := VXml.Attr('Type');
        VRel.Target := if SameText(VXml.Attr('TargetMode'), 'External') then ''
          else ResolveTarget(pBaseDir, VXml.Attr('Target'));
        Result := Result + [VRel];
      end;
  finally
    VXml.Free;
  end;
end;

function RelOfType(const pRels: TArray<TRel>; const pTypeTail: string): string;
var
  VRel: TRel;
begin
  for VRel in pRels do
    if VRel.RelType.EndsWith(pTypeTail) then
      Exit(VRel.Target);
  Result := '';
end;

procedure TXlsxWorkbook.Load;
var
  VPackage: TXlsxPackage;
  VWorkbookPart: string;
  VRels: TArray<TRel>;
  VRel: TRel;
  VXml: TXlsxXmlReader;
  VInfo: TXlsxSheetInfo;
  VRid: string;
  VState: string;
  VBytes: TBytes;
  VPart: TZipPart;
  VStream: TStream;
  VSpool: Boolean;
  VSstPart: string;
begin
  CheckSignature(FFileName);
  VPackage := TXlsxPackage.Create(FFileName);
  try
    try
      VWorkbookPart := RelOfType(ReadRels(VPackage, '_rels/.rels', ''), REL_OFFICE_DOCUMENT);
      if VWorkbookPart = '' then
        VWorkbookPart := DEFAULT_WORKBOOK_PART;
      if SameText(ExtractFileExt(VWorkbookPart), '.bin') then
        raise OpenError(FFileName, 'an .xlsb (binary) workbook is not read: save it as .xlsx');
      VBytes := VPackage.ReadBytes(VWorkbookPart);
      if VBytes = nil then
        raise OpenError(FFileName, 'no workbook part (' + VWorkbookPart + ') in the package');
      VRels := ReadRels(VPackage, PartDir(VWorkbookPart) + '_rels/' + ExtractFileName(
        StringReplace(VWorkbookPart, '/', PathDelim, [rfReplaceAll])) + '.rels', PartDir(VWorkbookPart));
      VXml := XmlOf(VBytes);
      try
        while VXml.Next <> xtEof do
        begin
          if VXml.Token <> xtStart then
            Continue;
          if VXml.LocalName = 'workbookPr' then
            FDate1904 := (VXml.Attr('date1904') = '1') or SameText(VXml.Attr('date1904'), 'true')
          else if VXml.LocalName = 'sheet' then
          begin
            VInfo.Name := VXml.Attr('name');
            VRid := VXml.Attr('id');
            VState := VXml.Attr('state');
            VInfo.Hidden := (VState = 'hidden') or (VState = 'veryHidden');
            VInfo.Part := '';
            for VRel in VRels do
              if (VRel.Id = VRid) and VRel.RelType.EndsWith(REL_WORKSHEET) then
                VInfo.Part := VRel.Target;
            if VInfo.Part <> '' then
              FSheets := FSheets + [VInfo];
          end;
        end;
      finally
        VXml.Free;
      end;
      LoadStyles(VPackage.ReadBytes(RelOfType(VRels, REL_STYLES)));
      VSstPart := RelOfType(VRels, REL_SHARED_STRINGS);
      if (VSstPart <> '') and VPackage.Find(VSstPart, VPart) then
      begin
        VSpool := VPart.Size > FOptions.SpoolBytes;
        if VSpool and (FOptions.TmpDir = '') then
        begin
          VSpool := False;
          if Assigned(FOnWarning) then
            FOnWarning(W_SPOOL_NO_TMPDIR, Format('sharedStrings.xml is %d bytes (over the %d byte spool limit) but no ' +
              'temp folder was given: held in memory', [VPart.Size, FOptions.SpoolBytes]), '', '');
        end;
        VStream := VPackage.OpenStream(VSstPart);
        try
          LoadSharedStrings(VStream, VSpool);
        finally
          VStream.Free;
        end;
      end;
    except
      on E: EXlsxXml do
        Exception.RaiseOuterException(OpenError(FFileName, 'malformed XML: ' + AsciiSafe(E.Message)));
      on E: EZipException do
        Exception.RaiseOuterException(OpenError(FFileName, 'damaged package: ' + AsciiSafe(E.Message)));
    end;
  finally
    VPackage.Free;
  end;
end;

procedure TXlsxWorkbook.LoadStyles(const pBytes: TBytes);
var
  VXml: TXlsxXmlReader;
  VCodes: TDictionary<Integer, string>;
  VInXfs: Boolean;
  VId: Integer;
  VCode: string;
begin
  FStyleClass := nil;
  if pBytes = nil then
    Exit;
  VCodes := TDictionary<Integer, string>.Create;
  VXml := XmlOf(pBytes);
  try
    VInXfs := False;
    while VXml.Next <> xtEof do
    begin
      if VXml.Token = xtStart then
      begin
        if VXml.LocalName = 'numFmt' then
          VCodes.AddOrSetValue(StrToIntDef(VXml.Attr('numFmtId'), 0), VXml.Attr('formatCode'))
        else if (VXml.LocalName = 'cellXfs') and not VXml.IsEmptyElement then
          VInXfs := True
        else if VInXfs and (VXml.LocalName = 'xf') then
        begin
          VId := StrToIntDef(VXml.Attr('numFmtId'), 0);
          if not VCodes.TryGetValue(VId, VCode) then
            VCode := '';
          FStyleClass := FStyleClass + [XlsxClassifyNumFmt(VId, VCode)];
        end;
      end
      else if (VXml.Token = xtEnd) and (VXml.LocalName = 'cellXfs') then
        VInXfs := False;
    end;
  finally
    VXml.Free;
    VCodes.Free;
  end;
end;

procedure TXlsxWorkbook.AddString(const pText: string);
var
  VBytes: TBytes;
begin
  if FSpool <> nil then
  begin
    VBytes := TEncoding.UTF8.GetBytes(pText);
    if FSharedStringCount >= Length(FSpoolOffsets) then
    begin
      SetLength(FSpoolOffsets, Length(FSpoolOffsets) * 2 + STRINGS_GROW);
      SetLength(FSpoolLengths, Length(FSpoolOffsets));
    end;
    FSpoolOffsets[FSharedStringCount] := FSpool.Position;
    FSpoolLengths[FSharedStringCount] := Length(VBytes);
    if VBytes <> nil then
      FSpool.WriteBuffer(VBytes[0], Length(VBytes));
  end
  else
  begin
    if FSharedStringCount >= Length(FStrings) then
      SetLength(FStrings, Length(FStrings) * 2 + STRINGS_GROW);
    FStrings[FSharedStringCount] := pText;
    Inc(FSharedStringsMemoryBytes, Length(pText) * SizeOf(Char));
  end;
  Inc(FSharedStringCount);
end;

function SiText(pXml: TXlsxXmlReader): string;
var
  VStop: Integer;
  VText: TStringBuilder;
begin
  { standing on <si>: the text of every t outside rPh (phonetic runs) }
  if pXml.IsEmptyElement then
    Exit('');
  VStop := pXml.Depth - 1;
  VText := TStringBuilder.Create;
  try
    while pXml.Next <> xtEof do
    begin
      if pXml.Token = xtStart then
      begin
        if pXml.LocalName = 'rPh' then
          pXml.SkipElement
        else if pXml.LocalName = 't' then
          VText.Append(pXml.ReadElementText);
      end
      else if (pXml.Token = xtEnd) and (pXml.Depth = VStop) then
        Break;
    end;
    Result := XlsxUnescapeXString(VText.ToString);
  finally
    VText.Free;
  end;
end;

procedure TXlsxWorkbook.LoadSharedStrings(pSource: TStream; pSpool: Boolean);
var
  VXml: TXlsxXmlReader;
begin
  if pSpool then
  begin
    if not TryCreateFolder(FOptions.TmpDir) then
      raise EPipeModError.CreateCode(E_INTERNAL, 'cannot create the temp folder for the shared-string spool');
    FSpoolFileName := TPath.Combine(FOptions.TmpDir, 'xlsx-sst-' + TGUID.NewGuid.ToString.Trim(['{', '}']) + '.tmp');
    FSpool := TFileStream.Create(FSpoolFileName, fmCreate or fmShareExclusive);
  end;
  VXml := TXlsxXmlReader.Create(pSource, False);
  try
    while VXml.Next <> xtEof do
      if (VXml.Token = xtStart) and (VXml.LocalName = 'si') then
        AddString(SiText(VXml));
  finally
    VXml.Free;
  end;
end;

function TXlsxWorkbook.SharedString(pIndex: Integer): string;
var
  VSlot: Integer;
  VBytes: TBytes;
begin
  if (pIndex < 0) or (pIndex >= FSharedStringCount) then
    raise EPipeModError.CreateCode(E_OPEN, Format('%s: shared string %d does not exist (%d strings)',
      [ExtractFileName(FFileName), pIndex, FSharedStringCount]));
  if FSpool = nil then
    Exit(FStrings[pIndex]);  // dl:ok index-possibly-out-of-range@aae2 -- REVIEWED 2026-12-21 v220 D02: guarded above against FSharedStringCount, which never exceeds Length(FStrings)
  VSlot := pIndex mod CACHE_SIZE;  // dl:ok index-possibly-out-of-range@c718 -- REVIEWED 2026-12-21 v220 D02: pIndex >= 0 is guarded above, so the slot is 0..CACHE_SIZE-1 = the cache arrays' range
  if FCacheIndex[VSlot] = pIndex then
    Exit(FCacheText[VSlot]);
  SetLength(VBytes, FSpoolLengths[pIndex]);
  FSpool.Position := FSpoolOffsets[pIndex];
  if VBytes <> nil then
    FSpool.ReadBuffer(VBytes[0], Length(VBytes));
  Result := TEncoding.UTF8.GetString(VBytes);
  FCacheIndex[VSlot] := pIndex;
  FCacheText[VSlot] := Result;
end;

function TXlsxWorkbook.GetSharedStringsSpooled: Boolean;
begin
  Result := FSpool <> nil;
end;

function TXlsxWorkbook.StyleDateClass(pStyle: Integer): TXlsxDateClass;
begin
  Result := if (pStyle >= 0) and (pStyle < Length(FStyleClass)) then FStyleClass[pStyle] else xdcNone;
end;

function TXlsxWorkbook.Sheets: TArray<TXlsxSheetInfo>;
var
  VInfo: TXlsxSheetInfo;
begin
  if FOptions.Sheet = '' then
    Exit(Copy(FSheets));
  Result := nil;
  if FindSheet(FOptions.Sheet, VInfo) then
    Result := [VInfo];
end;

function TXlsxWorkbook.FindSheet(const pName: string; out pInfo: TXlsxSheetInfo): Boolean;
var
  VInfo: TXlsxSheetInfo;
begin
  for VInfo in FSheets do
    if SameText(VInfo.Name, pName) then
    begin
      pInfo := VInfo;
      Exit(True);
    end;
  pInfo := Default(TXlsxSheetInfo);
  Result := False;
end;

function NoSheet(pBook: TXlsxWorkbook; const pName: string): EPipeModError;
begin
  Result := EPipeModError.CreateCode(E_NO_TABLE, Format('%s: no sheet "%s"', [ExtractFileName(pBook.FileName),
    AsciiSafe(pName)]));
  Result.At(pName, '', -1, -1);
end;

function TXlsxWorkbook.OpenSheet(const pName: string): TXlsxSheetReader;
var
  VInfo: TXlsxSheetInfo;
begin
  if not FindSheet(pName, VInfo) or ((FOptions.Sheet <> '') and not SameText(VInfo.Name, FOptions.Sheet)) then
    raise NoSheet(Self, pName);
  Result := TXlsxSheetReader.Create(Self, VInfo);
end;

function TXlsxWorkbook.CountRows(const pName: string): Int64;
var
  VInfo: TXlsxSheetInfo;
  VFeed: TXlsxRowFeed;
  VRow: TXlsxRawRow;
begin
  if not FindSheet(pName, VInfo) then
    raise NoSheet(Self, pName);
  Result := 0;
  VFeed := TXlsxRowFeed.Create(Self, VInfo.Part, FOptions.HeaderRow);
  try
    while VFeed.NextData(VRow) do
      Inc(Result);
  finally
    VFeed.Free;
  end;
end;

{ ---- TXlsxSheetScanner ---- }

constructor TXlsxSheetScanner.Create(pBook: TXlsxWorkbook; const pPart: string);
var
  VStream: TStream;
begin
  inherited Create;
  FBook := pBook;
  FPackage := TXlsxPackage.Create(pBook.FileName);
  VStream := FPackage.OpenStream(pPart);
  if VStream = nil then
    raise OpenError(pBook.FileName, 'sheet part ' + pPart + ' is missing from the package');
  FXml := TXlsxXmlReader.Create(VStream, True);
end;

destructor TXlsxSheetScanner.Destroy;
begin
  FXml.Free;
  FPackage.Free;
  inherited;
end;

function TXlsxSheetScanner.InlineText: string;
begin
  Result := SiText(FXml);
end;

function TXlsxSheetScanner.ReadCell(var pLastCol: Integer; out pCell: TXlsxCell): Boolean;
var
  VType: string;
  VValue: string;
  VInline: string;
  VHasInline: Boolean;
  VStop: Integer;
  VRef: string;
begin
  { standing on <c> }
  pCell := Default(TXlsxCell);
  VRef := FXml.Attr('r');
  pCell.Col := if VRef <> '' then XlsxColumnOfRef(VRef) else pLastCol + 1;
  if pCell.Col <= 0 then
    pCell.Col := pLastCol + 1;
  pLastCol := pCell.Col;
  VType := FXml.Attr('t', 'n');
  pCell.DateClass := FBook.StyleDateClass(StrToIntDef(FXml.Attr('s'), 0));
  VValue := '';
  VInline := '';
  VHasInline := False;
  if not FXml.IsEmptyElement then
  begin
    VStop := FXml.Depth - 1;
    while FXml.Next <> xtEof do
    begin
      if FXml.Token = xtStart then
      begin
        if FXml.LocalName = 'v' then
          VValue := FXml.ReadElementText
        else if FXml.LocalName = 'is' then
        begin
          VInline := InlineText;
          VHasInline := True;
        end
        else
          FXml.SkipElement;
      end
      else if (FXml.Token = xtEnd) and (FXml.Depth = VStop) then
        Break;
    end;
  end;
  case IndexStr(VType, CELL_TYPES) of
    CT_SHARED:
      begin
        if VValue = '' then
          Exit(False);
        pCell.Text := FBook.SharedString(StrToIntDef(VValue, -1));
        pCell.Kind := xckText;
      end;
    CT_INLINE:
      begin
        pCell.Text := if VHasInline then VInline else XlsxUnescapeXString(VValue);
        pCell.Kind := xckText;
      end;
    CT_FORMULA_STRING:
      begin
        pCell.Text := XlsxUnescapeXString(VValue);
        pCell.Kind := xckText;
      end;
    CT_BOOL:
      begin
        if VValue = '' then
          Exit(False);
        pCell.Text := if (VValue = '1') or SameText(VValue, 'true') then '1' else '0';
        pCell.Kind := xckBool;
      end;
    CT_ERROR:
      begin
        pCell.Text := VValue;
        pCell.Kind := xckError;
      end;
    CT_ISO_DATE:
      begin
        pCell.Text := Trim(VValue);
        pCell.Kind := xckIsoDate;
      end;
  else
    { t="n" or absent }
    pCell.Text := Trim(VValue);
    pCell.Kind := xckNumber;
  end;
  if (pCell.Kind <> xckError) and (pCell.Text = '') then
    Exit(False);
  if pCell.Kind <> xckNumber then
    pCell.DateClass := xdcNone;
  Result := True;
end;

function TXlsxSheetScanner.NextRow(out pRow: TXlsxRawRow): Boolean;
var
  VStop: Integer;
  VCell: TXlsxCell;
  VLastCol: Integer;
  VCells: TList<TXlsxCell>;
begin
  Result := False;
  pRow := Default(TXlsxRawRow);
  if FDone then
    Exit(False);
  try
    { move to the next <row> inside <sheetData> }
    repeat
      if FXml.Next = xtEof then
      begin
        FDone := True;
        Exit(False);
      end;
      if FXml.Token = xtStart then
      begin
        if FXml.LocalName = 'sheetData' then
        begin
          if FXml.IsEmptyElement then
          begin
            FDone := True;
            Exit(False);
          end;
          FInData := True;
        end
        else if FInData and (FXml.LocalName = 'row') then
          Break
        else if FInData then
          FXml.SkipElement;
      end
      else if (FXml.Token = xtEnd) and (FXml.LocalName = 'sheetData') then
      begin
        FDone := True;
        Exit(False);
      end;
    until False;
    pRow.RowNum := StrToIntDef(FXml.Attr('r'), FLastRow + 1);
    FLastRow := pRow.RowNum;
    if FXml.IsEmptyElement then
      Exit(True);
    VStop := FXml.Depth - 1;
    VLastCol := 0;
    VCells := TList<TXlsxCell>.Create;
    try
      while FXml.Next <> xtEof do
      begin
        if FXml.Token = xtStart then
        begin
          if FXml.LocalName = 'c' then
          begin
            if ReadCell(VLastCol, VCell) then
              VCells.Add(VCell);
          end
          else
            FXml.SkipElement;
        end
        else if (FXml.Token = xtEnd) and (FXml.Depth = VStop) then
          Break;
      end;
      pRow.Cells := VCells.ToArray;
    finally
      VCells.Free;
    end;
    Result := True;
  except
    on E: EXlsxXml do
      Exception.RaiseOuterException(OpenError(FBook.FileName, 'malformed sheet XML: ' + AsciiSafe(E.Message)));
    on E: EZipException do
      Exception.RaiseOuterException(OpenError(FBook.FileName, 'damaged package: ' + AsciiSafe(E.Message)));
  end;
end;

{ ---- TXlsxRowFeed ---- }

constructor TXlsxRowFeed.Create(pBook: TXlsxWorkbook; const pPart: string; pHeaderRow: Integer);
var
  VRow: TXlsxRawRow;
begin
  inherited Create;
  FScanner := TXlsxSheetScanner.Create(pBook, pPart);
  FHeader.RowNum := pHeaderRow;
  FExpected := pHeaderRow + 1;
  while FScanner.NextRow(VRow) do
  begin
    if VRow.RowNum < pHeaderRow then
      Continue;
    if VRow.RowNum = pHeaderRow then
      FHeader := VRow
    else
    begin
      FPending := VRow;
      FHasPending := True;
    end;
    Exit;
  end;
end;

destructor TXlsxRowFeed.Destroy;
begin
  FScanner.Free;
  inherited;
end;

function TXlsxRowFeed.NextData(out pRow: TXlsxRawRow): Boolean;
var
  VRow: TXlsxRawRow;
begin
  pRow := Default(TXlsxRawRow);
  if FEnded then
    Exit(False);
  if FHasPending then
  begin
    VRow := FPending;
    FHasPending := False;
    Result := True;
  end
  else
    Result := FScanner.NextRow(VRow);
  if Result and (VRow.RowNum = FExpected) and (VRow.Cells <> nil) then
  begin
    Inc(FExpected);
    pRow := VRow;
    Exit;
  end;
  { the end of the table: the first entirely empty row (or a missing row number, or the end of sheetData) }
  FEnded := True;
  FEndRow := FExpected;
  if Result and (VRow.Cells <> nil) then
    Inc(FTrailing);
  while FScanner.NextRow(VRow) do
    if VRow.Cells <> nil then
      Inc(FTrailing);
  Result := False;
end;

{ ---- TXlsxSheetReader ---- }

constructor TXlsxSheetReader.Create(pBook: TXlsxWorkbook; const pInfo: TXlsxSheetInfo);
begin
  inherited Create;
  FBook := pBook;
  FSheet := pInfo;
  FInferRows := pBook.Options.InferRows;
  FFeed := TXlsxRowFeed.Create(pBook, pInfo.Part, pBook.Options.HeaderRow);
  Infer;
end;

destructor TXlsxSheetReader.Destroy;
begin
  FFeed.Free;
  inherited;
end;

procedure TXlsxSheetReader.Warn(const pCode, pMsg, pColumn: string);
begin
  if Assigned(FBook.FOnWarning) then
    FBook.FOnWarning(pCode, pMsg, FSheet.Name, pColumn);
end;

procedure TXlsxSheetReader.Infer;
var
  VFeed: TXlsxRowFeed;
  VScan: TXlsxRowFeed;
  VRow: TXlsxRawRow;
  VCell: TXlsxCell;
  VTally: TArray<TXlsxColumnTally>;
  VWidth: Integer;
  VHeaderText: TArray<string>;
  VNames: TDictionary<string, Integer>;
  VName: string;
  VBase: string;
  VSuffix: Integer;
  VMixed: Boolean;
  VOver: TXlsxTypeOverride;
  I: Integer;
  VWindow: Integer;

  procedure TallyRow(const pRow: TXlsxRawRow);
  var
    VC: TXlsxCell;
  begin
    for VC in pRow.Cells do
    begin
      if VC.Col > Length(VTally) then
        SetLength(VTally, VC.Col);
      VTally[VC.Col - 1].Add(VC);
      if VC.Col > VWidth then
        VWidth := VC.Col;
    end;
  end;

begin
  VFeed := TXlsxRowFeed(FFeed);
  VWidth := 0;
  for VCell in VFeed.Header.Cells do
    if VCell.Col > VWidth then
      VWidth := VCell.Col;
  SetLength(VTally, VWidth);
  if FInferRows = 0 then
  begin
    { whole-sheet inference: a pass of its own, then read from the top }
    VScan := TXlsxRowFeed.Create(FBook, FSheet.Part, FBook.Options.HeaderRow);
    try
      VWindow := 0;
      while VScan.NextData(VRow) do
      begin
        TallyRow(VRow);
        Inc(VWindow);
      end;
    finally
      VScan.Free;
    end;
  end
  else
  begin
    while (FBufferCount < FInferRows) and VFeed.NextData(VRow) do
    begin
      if FBufferCount >= Length(FBuffer) then
        SetLength(FBuffer, FBufferCount * 2 + BUFFER_GROW);
      FBuffer[FBufferCount] := VRow;
      Inc(FBufferCount);
      TallyRow(VRow);
    end;
    VWindow := FBufferCount;
  end;
  SetLength(VTally, VWidth);
  { names }
  SetLength(VHeaderText, VWidth);
  for VCell in VFeed.Header.Cells do
    VHeaderText[VCell.Col - 1] := Trim(XlsxCellText(VCell, FBook.Date1904));
  SetLength(FColumns, VWidth);
  SetLength(FLenient, VWidth);
  VNames := TDictionary<string, Integer>.Create;
  try
    for I := 0 to VWidth - 1 do
    begin
      VName := VHeaderText[I];
      if VName = '' then
      begin
        VName := 'COLUMN_' + IntToStr(I + 1);
        Warn(W_HEADER_EMPTY, Format('sheet %s cell %s%d: empty header -> %s', [AsciiSafe(FSheet.Name),
          XlsxColumnLetters(I + 1), VFeed.Header.RowNum, VName]), VName);
      end;
      if VNames.ContainsKey(UpperCase(VName)) then
      begin
        VBase := VName;
        VSuffix := 2;
        while VNames.ContainsKey(UpperCase(VBase + '_' + IntToStr(VSuffix))) do
          Inc(VSuffix);
        VName := VBase + '_' + IntToStr(VSuffix);
        Warn(W_HEADER_DUPLICATE, Format('sheet %s cell %s%d: header "%s" repeats -> %s', [AsciiSafe(FSheet.Name),
          XlsxColumnLetters(I + 1), VFeed.Header.RowNum, AsciiSafe(VBase), AsciiSafe(VName)]), VName);
      end;
      VNames.Add(UpperCase(VName), I);
      FColumns[I] := Default(TPipeModColumn);
      FColumns[I].Name := VName;
      FColumns[I].Nullable := True;
      FColumns[I].Wire := VTally[I].Wire(VMixed);
      if VMixed then
      begin
        FColumns[I].Native := 'xlsx mixed';
        Warn(W_MIXED_COLUMN, Format('%s.%s: %s -> text', [AsciiSafe(FSheet.Name), AsciiSafe(VName),
          VTally[I].MixText]), VName);
      end
      else if VTally[I].Typed = 0 then
        FColumns[I].Native := 'xlsx empty'
      else
        FColumns[I].Native := 'xlsx ' + PmWireName(FColumns[I].Wire);
    end;
    for VOver in FBook.Options.Types do
      if VNames.TryGetValue(UpperCase(VOver.Column), I) then
      begin
        FColumns[I].Wire := VOver.Wire;
        FColumns[I].Native := 'xlsx forced ' + PmWireName(VOver.Wire);
        FLenient[I] := True;
      end;
  finally
    VNames.Free;
  end;
  FInferRows := VWindow;
end;

function TXlsxSheetReader.Columns: TArray<TPipeModColumn>;
begin
  Result := Copy(FColumns);
end;

function TXlsxSheetReader.ConvertRow(const pRaw: TXlsxRawRow): TPipeModRow;
var
  VCell: TXlsxCell;
  VValue: TPipeModValue;
  VColName: string;
  VErr: EPipeModError;
  VRef: string;
  I: Integer;
begin
  SetLength(Result, Length(FColumns));
  for I := 0 to High(Result) do
    Result[I] := TPipeModValue.Null;
  for VCell in pRaw.Cells do
  begin
    VRef := XlsxColumnLetters(VCell.Col) + IntToStr(pRaw.RowNum);
    if VCell.Col > Length(FColumns) then
    begin
      VErr := EPipeModError.CreateCode(E_ROW, Format('sheet %s row %d (cell %s): value "%s" is right of the last ' +
        'column (%d columns from the header and the first %d data rows); set "infer_rows": 0 to scan the whole ' +
        'sheet first', [AsciiSafe(FSheet.Name), pRaw.RowNum, VRef, ShortValue(VCell.Text), Length(FColumns),
        FInferRows]));
      raise VErr.At(FSheet.Name, '', -1, FRowsRead);
    end;
    VColName := FColumns[VCell.Col - 1].Name;
    if VCell.Kind = xckError then
    begin
      Inc(FErrorWarnings);
      if FErrorWarnings <= MAX_ERROR_WARNINGS then
        Warn(W_CELL_ERROR, Format('sheet %s cell %s (%s): error value %s -> NULL%s', [AsciiSafe(FSheet.Name), VRef,
          AsciiSafe(VColName), ShortValue(VCell.Text),
          if FErrorWarnings = MAX_ERROR_WARNINGS then ' (further error cells of this sheet are not reported)' else '']),
          VColName);
      Continue;
    end;
    if (FColumns[VCell.Col - 1].Wire in [pwDate, pwTs, pwTime]) and XlsxIsPhantom1900(VCell, FBook.Date1904) then
    begin
      Warn(W_INVALID_DATE, Format('sheet %s cell %s (%s): serial 60 is the 1900 date system''s phantom 1900-02-29 -> ' +
        'NULL', [AsciiSafe(FSheet.Name), VRef, AsciiSafe(VColName)]), VColName);
      Continue;
    end;
    if not XlsxConvertCell(VCell, FColumns[VCell.Col - 1].Wire, FBook.Date1904, FLenient[VCell.Col - 1], VValue) then
    begin
      VErr := EPipeModError.CreateCode(E_ROW, Format('sheet %s column %s row %d (cell %s): value "%s" does not fit ' +
        '%s (inferred from the first %d data rows); set "infer_rows": 0 to scan the whole sheet first, or ' +
        '"types": {"%s": "text"}', [AsciiSafe(FSheet.Name), AsciiSafe(VColName), pRaw.RowNum, VRef,
        ShortValue(XlsxCellText(VCell, FBook.Date1904)), PmWireName(FColumns[VCell.Col - 1].Wire), FInferRows,
        AsciiSafe(VColName)]));
      raise VErr.At(FSheet.Name, VColName, -1, FRowsRead);
    end;
    Result[VCell.Col - 1] := VValue;
  end;
end;

function TXlsxSheetReader.Next(out pRow: TPipeModRow): Boolean;
var
  VRaw: TXlsxRawRow;
  VFeed: TXlsxRowFeed;
begin
  pRow := nil;
  VFeed := TXlsxRowFeed(FFeed);
  if FBufferPos < FBufferCount then
  begin
    VRaw := FBuffer[FBufferPos];
    FBuffer[FBufferPos] := Default(TXlsxRawRow);
    Inc(FBufferPos);
  end
  else if not VFeed.NextData(VRaw) then
  begin
    if VFeed.Trailing > 0 then
    begin
      Warn(W_ROWS_AFTER_EMPTY, Format('sheet %s: the table ends at the empty row %d; %d non-empty row(s) below it ' +
        'are not read', [AsciiSafe(FSheet.Name), VFeed.EndRow, VFeed.Trailing]), '');
      VFeed.FTrailing := 0;
    end;
    Exit(False);
  end;
  pRow := ConvertRow(VRaw);
  Inc(FRowsRead);
  FLastSheetRow := VRaw.RowNum;
  Result := True;
end;

end.
