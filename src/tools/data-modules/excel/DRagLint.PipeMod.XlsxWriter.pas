unit DRagLint.PipeMod.XlsxWriter;

{ drag-lint 2.4 lane XLSXW24 (spec 2026-12-22-field-import-excel-write-design.md section 6): the .xlsx WRITER core of
  the Excel data module (dl-data-excel.exe `write-new`). Pure Object Pascal, no Excel / OLE / COM: cell XML, sheet
  names, styles, the package parts, and a deterministic ZIP writer (raw deflate through the RTL's zlib, every entry
  stamped 1980-01-01 00:00:00), so the same rows give the same bytes.

  Spec section 6.2 step 0, answered in this lane: System.Zip.TZipFile is not used. Its Add overloads take the whole
  entry from one stream and stamp the time from the clock unless a local header is passed; the sheet entry is a part
  file PLUS a closing tail that must never be written into the part, so the package is written by TXlsxZipWriter
  below (the D02 fixture writer's layout, now production code) with a pinned DOS time stamp. The D02 reader opens a
  package without xl/sharedStrings.xml (TXlsxWorkbook.Load skips a missing part), so no empty sst part is written.

  Cells (6.4): NULL = no c element; bool t="b"; integers / floats / short decimals as numbers; dates / times /
  timestamps as serials (1900 system, the phantom 1900-02-29 accounted) with styles 2 / 4 / 3; text and memo as
  t="inlineStr" -- never a formula, whatever the text starts with. A value Excel cannot hold exactly is written as the
  TEXT the CSV module writes for it (PmCsvFieldOf), so a read-back as text equals the CSV export byte for byte. }

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  DRagLint.PipeMod.Protocol,
  DRagLint.PipeMod.Wire,
  DRagLint.PipeMod.XlsxNames;

const
  /// <summary>Characters in one cell.</summary>
  XLSX_MAX_CELL_CHARS = 32767;
  /// <summary>Largest uncompressed entry and largest package without Zip64 (4 GiB - 1).</summary>
  XLSX_MAX_ZIP_BYTES = Int64($FFFFFFFF);
  /// <summary>The closing tags of a sheet part; written into the ZIP entry at finish, never into the part file.</summary>
  XLSX_SHEET_TAIL = '</sheetData></worksheet>';


type
  /// <summary>What a cell had to give up (counted per column, reported as one warning per column).</summary>
  TXlsxCellNote = (xcnNone, xcnPrecisionText, xcnDateAsText, xcnTzAsText, xcnEmptyString);

  /// <summary>Per-column counts of TXlsxCellNote while a table is written.</summary>
  TXlsxNoteCounts = array[TXlsxCellNote] of Int64;

  /// <summary>One sheet of a package: its name and the committed bytes of its part file.</summary>
  TXlsxPackageSheet = record
    /// <summary>The sheet name (already made valid by XlsxSheetName).</summary>
    Name: string;
    /// <summary>The part file holding the sheet head and the committed rows ('' = an empty sheet).</summary>
    PartFile: string;
    /// <summary>Committed bytes of the part file; bytes after it are ignored.</summary>
    PartBytes: Int64;
  end;

  /// <summary>A deterministic ZIP writer: fixed time stamp 1980-01-01 00:00:00, stored or raw-deflate entries, no
  /// Zip64.</summary>
  /// <remarks>Not thread-safe. Every size and offset must stay at or below XLSX_MAX_ZIP_BYTES; a larger entry or
  /// archive raises EPipeModError E_LIMIT. The central directory is written by Close (or the destructor).</remarks>
  TXlsxZipWriter = class
  private
    type
      TEntry = record
        Name: TBytes;
        Method: Word;
        Crc: Cardinal;
        CompSize: Cardinal;
        Size: Cardinal;
        Offset: Cardinal;
      end;
  private
    FOut: TStream;
    FOwnsOut: Boolean;
    FEntries: TList<TEntry>;
    FClosed: Boolean;
    procedure WriteLocalHeader(const pEntry: TEntry);
  public
    /// <summary>Starts an archive on a stream (written from its current position).</summary>
    /// <param name="pOut">The target stream; must support Seek.</param>
    /// <param name="pOwnsOut">True: the writer frees the stream.</param>
    constructor Create(pOut: TStream; pOwnsOut: Boolean);
    /// <summary>Closes the archive (if Close was not called) and frees an owned stream.</summary>
    destructor Destroy; override;
    /// <summary>Adds one entry: pCount bytes of pSource from its position, then pTail.</summary>
    /// <param name="pName">Entry name (7-bit ASCII).</param>
    /// <param name="pSource">The bytes; nil = none.</param>
    /// <param name="pCount">Bytes to take from pSource.</param>
    /// <param name="pTail">Bytes appended after them (may be empty).</param>
    /// <param name="pDeflate">True: raw deflate (method 8); False: stored (method 0).</param>
    /// <exception cref="EPipeModError">E_LIMIT when the entry or the archive passes 4 GiB.</exception>
    procedure AddEntry(const pName: string; pSource: TStream; pCount: Int64; const pTail: TBytes; pDeflate: Boolean);
    /// <summary>Adds an entry of UTF-8 text, deflated.</summary>
    /// <param name="pName">Entry name.</param>
    /// <param name="pText">The text (UTF-8, no BOM).</param>
    procedure AddText(const pName, pText: string);
    /// <summary>Writes the central directory. Further entries are refused.</summary>
    procedure Close;
  end;

/// <summary>The column letters of a 1-based column index (1 -> A, 16384 -> XFD).</summary>
/// <param name="pCol">The column, at least 1.</param>
/// <returns>The letters.</returns>
function XlsxColumnRef(pCol: Integer): string;

/// <summary>Escapes a text for a t element (6.4): &amp; &lt; &gt; as entities; characters XML 1.0 forbids and CR as
/// _xHHHH_; a literal _xHHHH_ as _x005F_xHHHH_ (the reader's XlsxUnescapeXString inverts both).</summary>
/// <param name="pText">The text; must be well-formed UTF-16 (the caller checks).</param>
/// <returns>The escaped text.</returns>
function XlsxEscapeText(const pText: string): string;

/// <summary>The column width of 6.5: clamp(size, 8, 60) for text with a size, 30 for text without, 12 for dates and
/// numbers, 20 for timestamps, 8 for booleans.</summary>
/// <param name="pColumn">The column.</param>
/// <returns>Width in characters.</returns>
function XlsxColumnWidth(const pColumn: TPipeModColumn): Integer;

/// <summary>Refuses a column the writer cannot hold (6.1 / 6.4): a bytes / blob / unsupported column is
/// E_TYPE_UNSUPPORTED.</summary>
/// <param name="pTable">Table (for the message).</param>
/// <param name="pColumns">The columns.</param>
/// <exception cref="EPipeModError">E_TYPE_UNSUPPORTED, or E_LIMIT for more than 16 384 columns or none.</exception>
procedure XlsxCheckColumns(const pTable: string; const pColumns: TArray<TPipeModColumn>);

/// <summary>The XML of one cell (6.4), or '' for a NULL / an empty text (no c element).</summary>
/// <param name="pTable">Table (for messages).</param>
/// <param name="pColumn">The column.</param>
/// <param name="pCol">1-based column index.</param>
/// <param name="pRowNum">1-based sheet row number.</param>
/// <param name="pValue">The value.</param>
/// <param name="pNote">What the cell gave up (xcnNone when it is exact).</param>
/// <returns>The c element.</returns>
/// <exception cref="EPipeModError">E_ROW for NaN / Inf and for a text longer than 32 767 characters;
/// E_TEXT_ENCODING for a lone surrogate.</exception>
function XlsxCellXml(const pTable: string; const pColumn: TPipeModColumn; pCol, pRowNum: Integer;
  const pValue: TPipeModValue; out pNote: TXlsxCellNote): string;

/// <summary>The XML of one data row: &lt;row r="n"&gt; with its cells, or &lt;row r="n"/&gt; when every cell is
/// NULL.</summary>
/// <param name="pTable">Table (for messages).</param>
/// <param name="pColumns">The columns.</param>
/// <param name="pRowNum">1-based sheet row number (data rows start at 2).</param>
/// <param name="pRow">One value per column.</param>
/// <param name="pNotes">Per-column counts, raised by what the cells gave up; length = columns.</param>
/// <param name="pAllNull">True when the row has no cell.</param>
/// <returns>The row element.</returns>
function XlsxRowXml(const pTable: string; const pColumns: TArray<TPipeModColumn>; pRowNum: Integer;
  const pRow: TPipeModRow; var pNotes: TArray<TXlsxNoteCounts>; out pAllNull: Boolean): string;

/// <summary>The head of a sheet part: XML declaration, worksheet, cols (6.5), sheetData and the header row (row 1,
/// style 1, the column names as inline strings).</summary>
/// <param name="pColumns">The columns (at least one).</param>
/// <returns>The head; the part continues with data rows and ends with XLSX_SHEET_TAIL in the package.</returns>
function XlsxSheetHead(const pColumns: TArray<TPipeModColumn>): string;

/// <summary>xl/styles.xml: five cell formats -- 0 General, 1 header (bold), 2 date yyyy-mm-dd (164), 3 timestamp
/// yyyy-mm-dd hh:mm:ss (165), 4 time hh:mm:ss (166).</summary>
/// <returns>The part text.</returns>
function XlsxStylesXml: string;

/// <summary>Writes a complete .xlsx package (6.2): [Content_Types].xml, _rels/.rels, xl/workbook.xml,
/// xl/_rels/workbook.xml.rels, xl/styles.xml, xl/worksheets/sheet1.xml .. sheetN.xml, in this order, deflated, time
/// stamps fixed. No docProps, no sharedStrings, no calcChain, no theme.</summary>
/// <param name="pOut">The target stream (written from its position; not freed). The caller flushes it.</param>
/// <param name="pSheets">The sheets in order; none = one empty sheet "Sheet1".</param>
/// <exception cref="EPipeModError">E_LIMIT when a sheet entry or the package passes 4 GiB.</exception>
procedure XlsxWritePackage(pOut: TStream; const pSheets: TArray<TXlsxPackageSheet>);

implementation

uses
  System.Math,
  System.ZLib,
  DRagLint.PipeMod.CsvText;

const
  SIG_LOCAL = $04034B50;
  SIG_CENTRAL = $02014B50;
  SIG_END = $06054B50;
  ZIP_VERSION = 20;
  METHOD_STORED = 0;
  METHOD_DEFLATE = 8;
  { 1980-01-01 00:00:00 as a DOS date / time (the earliest the format holds): the bytes never depend on the clock }
  DOS_DATE = (1 shl 5) or 1;
  DOS_TIME = 0;
  CHUNK = 65536;
  RAW_DEFLATE_BITS = -15;
  LETTERS = 26;

  NS_MAIN = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  NS_REL = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  NS_PKG = 'http://schemas.openxmlformats.org/package/2006/relationships';
  NS_TYPES = 'http://schemas.openxmlformats.org/package/2006/content-types';
  REL_BASE = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships/';
  CT_BASE = 'application/vnd.openxmlformats-officedocument.spreadsheetml.';
  XML_HEAD = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' + #13#10;

  STYLE_HEADER = 1;
  STYLE_DATE = 2;
  STYLE_TS = 3;
  STYLE_TIME = 4;

  WIDTH_MIN = 8;
  WIDTH_MAX = 60;
  WIDTH_TEXT = 30;
  WIDTH_NUMBER = 12;
  WIDTH_TS = 20;
  WIDTH_BOOL = 8;

  { integers Excel's Double holds exactly: |v| <= 2^53 }
  EXACT_INT = Int64(9_007_199_254_740_992);
  { significant digits Excel keeps, and the exponent range of its numbers }
  EXCEL_DIGITS = 15;
  EXCEL_EXP_MAX = 307;
  EXCEL_EXP_MIN = -307;
  EXPONENT_CAP = 100000;
  DECIMAL_BASE = 10;
  { 1900-01-01, 1900-03-01 and 9999-12-31 as TDateTime (TDateTime 0 = 1899-12-30) }
  DT_FIRST = 2;
  DT_AFTER_PHANTOM = 61;
  DT_LAST = 2_958_465;
  { TYPED on purpose: Cardinal / an untyped 864000000.0 constant is evaluated in Currency (4 decimals) by dcc64 13.2 --
    found by X5 (08:30:00 came back 08:29:54.24) }
  UNITS_PER_DAY: Double = 864000000.0;
  TIME_DIGITS = 17;
  DIGITS_DOUBLE = 15;
  DIGITS_DOUBLE_EXACT = 17;
  DIGITS_SINGLE = 7;
  DIGITS_SINGLE_EXACT = 9;
  XESC_LEN = 7;
  HEX_DIGITS = 4;
  SURROGATE_FIRST = $D800;
  SURROGATE_LAST = $DFFF;

{ ---- TXlsxZipWriter ---- }

procedure WriteU16(pOut: TStream; pValue: Word);
begin
  pOut.WriteBuffer(pValue, SizeOf(pValue));
end;

procedure WriteU32(pOut: TStream; pValue: Cardinal);
begin
  pOut.WriteBuffer(pValue, SizeOf(pValue));
end;

function LimitError(const pWhat: string): EPipeModError;
begin
  Result := EPipeModError.CreateCode(E_LIMIT, Format('%s passes the 4 GiB limit of a package without Zip64', [pWhat]));
end;

constructor TXlsxZipWriter.Create(pOut: TStream; pOwnsOut: Boolean);
begin
  inherited Create;
  FEntries := TList<TEntry>.Create;
  FOut := pOut;
  FOwnsOut := pOwnsOut;
end;

destructor TXlsxZipWriter.Destroy;
begin
  try
    if not FClosed and (FOut <> nil) then
      Close;
  finally
    if FOwnsOut then
      FOut.Free;
    FEntries.Free;
    inherited;
  end;
end;

procedure CheckLimit(pBytes: Int64; const pWhat: string);
begin
  if pBytes > XLSX_MAX_ZIP_BYTES then
    raise LimitError(pWhat);
end;

procedure TXlsxZipWriter.WriteLocalHeader(const pEntry: TEntry);
begin
  WriteU32(FOut, SIG_LOCAL);
  WriteU16(FOut, ZIP_VERSION);
  WriteU16(FOut, 0);
  WriteU16(FOut, pEntry.Method);
  WriteU16(FOut, DOS_TIME);
  WriteU16(FOut, DOS_DATE);
  WriteU32(FOut, pEntry.Crc);
  WriteU32(FOut, pEntry.CompSize);
  WriteU32(FOut, pEntry.Size);
  WriteU16(FOut, Length(pEntry.Name));
  WriteU16(FOut, 0);
  FOut.WriteBuffer(pEntry.Name[0], Length(pEntry.Name));
end;

procedure TXlsxZipWriter.AddEntry(const pName: string; pSource: TStream; pCount: Int64; const pTail: TBytes;
  pDeflate: Boolean);
var
  VEntry: TEntry;
  VBuf: TBytes;
  VLeft, VSize, VDataStart, VEnd: Int64;
  VRead: Integer;
  VZip: TZCompressionStream;
  VSink: TStream;

  procedure Put(const pBytes; pLen: Integer);
  begin
    if pLen <= 0 then
      Exit;
    VEntry.Crc := crc32(VEntry.Crc, @pBytes, pLen);
    Inc(VSize, pLen);
    VSink.WriteBuffer(pBytes, pLen);
  end;

begin
  if FClosed then
    raise EPipeModError.CreateCode(E_INTERNAL, 'zip: entry after Close');
  CheckLimit(pCount + Length(pTail), 'entry ' + pName);
  CheckLimit(FOut.Position, 'the package');
  VEntry := Default(TEntry);
  VEntry.Name := TEncoding.ASCII.GetBytes(pName);
  VEntry.Method := if pDeflate then METHOD_DEFLATE else METHOD_STORED;
  VEntry.Offset := Cardinal(FOut.Position);
  WriteLocalHeader(VEntry);
  VDataStart := FOut.Position;
  VEntry.Crc := crc32(0, nil, 0);
  VSize := 0;
  SetLength(VBuf, CHUNK);
  VZip := if pDeflate then TZCompressionStream.Create(FOut, zcDefault, RAW_DEFLATE_BITS) else nil;
  try
    VSink := FOut;
    if VZip <> nil then
      VSink := VZip;
    VLeft := if pSource <> nil then pCount else 0;
    while VLeft > 0 do
    begin
      VRead := pSource.Read(VBuf[0], Integer(Min(Int64(CHUNK), VLeft)));
      if VRead <= 0 then
        raise EPipeModError.CreateCode(E_INTERNAL, Format('zip: entry %s: the source ended %d byte(s) early',
          [pName, VLeft]));
      Put(VBuf[0], VRead);
      Dec(VLeft, VRead);
    end;
    if Length(pTail) > 0 then
      Put(pTail[0], Length(pTail));
  finally
    VZip.Free;
  end;
  VEnd := FOut.Position;
  CheckLimit(VEnd, 'the package');
  VEntry.Size := Cardinal(VSize);
  VEntry.CompSize := Cardinal(VEnd - VDataStart);
  FOut.Position := VEntry.Offset;
  WriteLocalHeader(VEntry);
  FOut.Position := VEnd;
  FEntries.Add(VEntry);
end;

procedure TXlsxZipWriter.AddText(const pName, pText: string);
begin
  AddEntry(pName, nil, 0, TEncoding.UTF8.GetBytes(pText), True);
end;

procedure TXlsxZipWriter.Close;
var
  VDirStart, VDirSize: Int64;
begin
  if FClosed then
    Exit;
  FClosed := True;
  VDirStart := FOut.Position;
  for var VEntry in FEntries do
  begin
    WriteU32(FOut, SIG_CENTRAL);
    WriteU16(FOut, ZIP_VERSION);
    WriteU16(FOut, ZIP_VERSION);
    WriteU16(FOut, 0);
    WriteU16(FOut, VEntry.Method);
    WriteU16(FOut, DOS_TIME);
    WriteU16(FOut, DOS_DATE);
    WriteU32(FOut, VEntry.Crc);
    WriteU32(FOut, VEntry.CompSize);
    WriteU32(FOut, VEntry.Size);
    WriteU16(FOut, Length(VEntry.Name));
    WriteU16(FOut, 0);
    WriteU16(FOut, 0);
    WriteU16(FOut, 0);
    WriteU16(FOut, 0);
    WriteU32(FOut, 0);
    WriteU32(FOut, VEntry.Offset);
    FOut.WriteBuffer(VEntry.Name[0], Length(VEntry.Name));
  end;
  CheckLimit(FOut.Position, 'the package');
  VDirSize := FOut.Position - VDirStart;
  WriteU32(FOut, SIG_END);
  WriteU16(FOut, 0);
  WriteU16(FOut, 0);
  WriteU16(FOut, FEntries.Count);
  WriteU16(FOut, FEntries.Count);
  WriteU32(FOut, Cardinal(VDirSize));
  WriteU32(FOut, Cardinal(VDirStart));
  WriteU16(FOut, 0);
end;

{ ---- names, references, escaping ---- }

function XlsxColumnRef(pCol: Integer): string;
var
  VCol: Integer;
begin
  Result := '';
  VCol := pCol;
  while VCol > 0 do
  begin
    Result := Char(Ord('A') + (VCol - 1) mod LETTERS) + Result;
    VCol := (VCol - 1) div LETTERS;
  end;
end;

function IsHex4(const pText: string; pAt: Integer): Boolean;
begin
  Result := pAt + HEX_DIGITS - 1 <= Length(pText);
  if Result then
    for var i := pAt to pAt + HEX_DIGITS - 1 do
      if not CharInSet(pText[i], ['0'..'9', 'A'..'F', 'a'..'f']) then
        Exit(False);
end;

function XlsxEscapeText(const pText: string): string;
var
  VOut: TStringBuilder;
  C: Char;
begin
  VOut := TStringBuilder.Create(Length(pText) + 16);
  try
    for var i := 1 to Length(pText) do
    begin
      C := pText[i];
      case C of
        '&':
          VOut.Append('&amp;');
        '<':
          VOut.Append('&lt;');
        '>':
          VOut.Append('&gt;');
        '_':
          begin
            { a literal _xHHHH_ would be read as an escape: escape its underscore }
            if (i + XESC_LEN - 1 <= Length(pText)) and (pText[i + 1] = 'x') and IsHex4(pText, i + 2) and
              (pText[i + XESC_LEN - 1] = '_') then
              VOut.Append('_x005F_')
            else
              VOut.Append(C);
          end;
        #9, #10:
          VOut.Append(C);
        #0..#8, #11..#31, #$FFFE, #$FFFF:
          VOut.Append('_x' + IntToHex(Ord(C), HEX_DIGITS) + '_');
      else
        VOut.Append(C);
      end;
    end;
    Result := VOut.ToString;
  finally
    VOut.Free;
  end;
end;

function AttrEscape(const pText: string): string;
begin
  Result := StringReplace(XlsxEscapeText(pText), '"', '&quot;', [rfReplaceAll]);
end;

function XlsxColumnWidth(const pColumn: TPipeModColumn): Integer;
begin
  case pColumn.Wire of
    pwText, pwMemo:
      Result := if pColumn.Size > 0 then EnsureRange(pColumn.Size, WIDTH_MIN, WIDTH_MAX) else WIDTH_TEXT;
    pwTsTz, pwTimeTz:
      Result := WIDTH_TEXT;
    pwTs:
      Result := WIDTH_TS;
    pwBool:
      Result := WIDTH_BOOL;
  else
    Result := WIDTH_NUMBER;
  end;
end;

procedure XlsxCheckColumns(const pTable: string; const pColumns: TArray<TPipeModColumn>);
begin
  if pColumns = nil then
    raise EPipeModError.CreateCode(E_NO_COLUMN, Format('%s: a sheet needs at least one column',
      [PmAscii(pTable)])).At(pTable, '', -1, -1);
  if Length(pColumns) > XLSX_MAX_COLUMNS then
    raise EPipeModError.CreateCode(E_LIMIT, Format('%s: %d columns, a sheet holds at most %d', [PmAscii(pTable),
      Length(pColumns), XLSX_MAX_COLUMNS])).At(pTable, '', -1, -1);
  for var VColumn in pColumns do
    if VColumn.Wire in [pwUnsupported, pwBytes, pwBlob] then
      raise EPipeModError.CreateCode(E_TYPE_UNSUPPORTED, Format('%s.%s: a %s column is not written to Excel (a ' +
        'report carries no binary)', [PmAscii(pTable), PmAscii(VColumn.Name), (if VColumn.Wire = pwUnsupported then
        VColumn.Native else PmWireName(VColumn.Wire))])).At(pTable, VColumn.Name, -1, -1);
end;

{ ---- cells ---- }

function NumberCell(const pRef, pText: string; pStyle: Integer = 0): string;
begin
  Result := if pStyle = 0 then '<c r="' + pRef + '"><v>' + pText + '</v></c>'
    else '<c r="' + pRef + '" s="' + IntToStr(pStyle) + '"><v>' + pText + '</v></c>';
end;

function TextCell(const pRef, pText: string; pStyle: Integer = 0): string;
begin
  Result := '<c r="' + pRef + '"' + (if pStyle = 0 then '' else ' s="' + IntToStr(pStyle) + '"') +
    ' t="inlineStr"><is><t xml:space="preserve">' + XlsxEscapeText(pText) + '</t></is></c>';
end;

{ Counts a run of digits at pAt: total digits, and the 0-based position (in the whole digit sequence) of the first
  non-zero one, -1 while none was seen. }
procedure ScanDigits(const pText: string; var pAt: Integer; var pTotal, pFirstSig: Integer);
begin
  while (pAt <= Length(pText)) and CharInSet(pText[pAt], ['0'..'9']) do
  begin
    if (pFirstSig < 0) and (pText[pAt] <> '0') then
      pFirstSig := pTotal;
    Inc(pTotal);
    Inc(pAt);
  end;
end;

{ True when a decimal text is a plain number Excel holds exactly: -?digits(.digits)?([eE][+-]?digits)?, at most 15
  significant digits, magnitude inside 1E-307 .. 9.99E+307. }
function ExcelExactDecimal(const pText: string): Boolean;
var
  I, VExp, VIntDigits, VTotal, VFirstSig, VExpDigits: Integer;
  VExpNeg, VWellFormed: Boolean;
begin
  I := 1;
  if (I <= Length(pText)) and CharInSet(pText[I], ['-', '+']) then
    Inc(I);
  VTotal := 0;
  VFirstSig := -1;
  ScanDigits(pText, I, VTotal, VFirstSig);
  VIntDigits := VTotal;
  VWellFormed := VIntDigits > 0;
  if VWellFormed and (I <= Length(pText)) and (pText[I] = '.') then
  begin
    Inc(I);
    ScanDigits(pText, I, VTotal, VFirstSig);
    VWellFormed := VTotal > VIntDigits;
  end;
  VExp := 0;
  if VWellFormed and (I <= Length(pText)) and CharInSet(pText[I], ['e', 'E']) then
  begin
    Inc(I);
    VExpNeg := (I <= Length(pText)) and (pText[I] = '-');
    if (I <= Length(pText)) and CharInSet(pText[I], ['-', '+']) then
      Inc(I);
    VExpDigits := 0;
    while (I <= Length(pText)) and CharInSet(pText[I], ['0'..'9']) do
    begin
      if VExp < EXPONENT_CAP then
        VExp := VExp * DECIMAL_BASE + Ord(pText[I]) - Ord('0');
      Inc(VExpDigits);
      Inc(I);
    end;
    VWellFormed := VExpDigits > 0;
    if VExpNeg then
      VExp := -VExp;
  end;
  if not VWellFormed or (I <= Length(pText)) then
    Exit(False);
  if VFirstSig < 0 then
    Exit(True); { zero }
  { decimal exponent of the first significant digit }
  VExp := VExp + VIntDigits - 1 - VFirstSig;
  Result := (VTotal - VFirstSig <= EXCEL_DIGITS) and InRange(VExp, EXCEL_EXP_MIN, EXCEL_EXP_MAX);
end;
function ReadsBack(const pText: string; pValue: Double; pSingle: Boolean): Boolean;
var
  VBack: Double;
  VWant, VGot: Single;
begin
  if not TryStrToFloat(pText, VBack, TFormatSettings.Invariant) then
    Exit(False);
  if not pSingle then
    Exit(CompareMem(@VBack, @pValue, SizeOf(Double)));
  VWant := pValue;
  VGot := VBack;
  Result := CompareMem(@VGot, @VWant, SizeOf(Single));
end;

{ The shortest decimal text that reads back to the same bits (the CSV module's rule, without its hex fallback):
  '' when none does. }
function FloatNumberText(pValue: Double; pSingle: Boolean): string;
begin
  for var VDigits in (if pSingle then [DIGITS_SINGLE, DIGITS_SINGLE_EXACT] else [DIGITS_DOUBLE, DIGITS_DOUBLE_EXACT]) do
  begin
    Result := FloatToStrF(pValue, ffGeneral, VDigits, 0, TFormatSettings.Invariant);
    if ReadsBack(Result, pValue, pSingle) then
      Exit;
  end;
  Result := '';
end;

{ The 1900-system serial of wire days; False outside 1900-01-01 .. 9999-12-31. }
function SerialOf(pDays: Int32; out pSerial: Integer): Boolean;
var
  VDate: Integer;
begin
  VDate := Trunc(PmDateTimeOf(pDays, 0));
  Result := InRange(VDate, DT_FIRST, DT_LAST);
  { Excel counts the phantom 1900-02-29: from 1900-03-01 on its serial equals the TDateTime, before it is one less }
  pSerial := if VDate >= DT_AFTER_PHANTOM then VDate else VDate - 1;
end;

function FractionText(pValue: Double): string;
begin
  Result := FloatToStrF(pValue, ffGeneral, TIME_DIGITS, 0, TFormatSettings.Invariant);
end;

function CsvText(const pColumn: TPipeModColumn; const pValue: TPipeModValue): string;
begin
  Result := PmCsvFieldOf(pColumn, pValue).Text;
end;

function XlsxCellXml(const pTable: string; const pColumn: TPipeModColumn; pCol, pRowNum: Integer;
  const pValue: TPipeModValue; out pNote: TXlsxCellNote): string;
var
  VRef, VText: string;
  VSerial: Integer;

  function RowError(const pCode, pMsg: string): EPipeModError;
  begin
    Result := EPipeModError.CreateCode(pCode, Format('%s.%s cell %s: %s', [PmAscii(pTable), PmAscii(pColumn.Name),
      VRef, pMsg])).At(pTable, pColumn.Name, -1, pRowNum - 2);
  end;

begin
  pNote := xcnNone;
  Result := '';
  if pValue.IsNull then
    Exit;
  VRef := XlsxColumnRef(pCol) + IntToStr(pRowNum);
  case pColumn.Wire of
    pwBool:
      Result := '<c r="' + VRef + '" t="b"><v>' + (if pValue.AsInt <> 0 then '1' else '0') + '</v></c>';
    pwI16, pwI32, pwI64:
      if InRange(pValue.AsInt, -EXACT_INT, EXACT_INT) then
        Result := NumberCell(VRef, IntToStr(pValue.AsInt))
      else
      begin
        Result := TextCell(VRef, IntToStr(pValue.AsInt));
        pNote := xcnPrecisionText;
      end;
    pwF32, pwF64:
      begin
        if IsNan(pValue.AsFloat) or IsInfinite(pValue.AsFloat) then
          raise RowError(E_ROW, 'NaN / Inf has no Excel number');
        VText := FloatNumberText(pValue.AsFloat, pColumn.Wire = pwF32);
        if VText <> '' then
          Result := NumberCell(VRef, VText)
        else
        begin
          Result := TextCell(VRef, CsvText(pColumn, pValue));
          pNote := xcnPrecisionText;
        end;
      end;
    pwDec:
      if ExcelExactDecimal(pValue.AsText) then
        Result := NumberCell(VRef, pValue.AsText)
      else
      begin
        Result := TextCell(VRef, pValue.AsText);
        pNote := xcnPrecisionText;
      end;
    pwDate:
      if SerialOf(pValue.Days, VSerial) then
        Result := NumberCell(VRef, IntToStr(VSerial), STYLE_DATE)
      else
      begin
        Result := TextCell(VRef, CsvText(pColumn, pValue));
        pNote := xcnDateAsText;
      end;
    pwTime:
      Result := NumberCell(VRef, FractionText(pValue.TimeUnits / UNITS_PER_DAY), STYLE_TIME);
    pwTs:
      if SerialOf(pValue.Days, VSerial) then
        Result := NumberCell(VRef, FractionText(VSerial + pValue.TimeUnits / UNITS_PER_DAY), STYLE_TS)
      else
      begin
        Result := TextCell(VRef, CsvText(pColumn, pValue));
        pNote := xcnDateAsText;
      end;
    pwTsTz, pwTimeTz:
      begin
        Result := TextCell(VRef, CsvText(pColumn, pValue));
        pNote := xcnTzAsText;
      end;
    pwText, pwMemo:
      begin
        VText := if pColumn.Wire = pwText then pValue.AsText else CsvText(pColumn, pValue);
        if VText = '' then
        begin
          pNote := xcnEmptyString;
          Exit('');
        end;
        if Length(VText) > XLSX_MAX_CELL_CHARS then
          raise RowError(E_ROW, Format('%d characters, a cell holds at most %d', [Length(VText),
            XLSX_MAX_CELL_CHARS]));
        if not PmIsWellFormedUtf16(VText) then
          raise RowError(E_TEXT_ENCODING, 'the text is not valid UTF-16 (lone surrogate)');
        Result := TextCell(VRef, VText);
      end;
  else
    raise RowError(E_TYPE_UNSUPPORTED, 'a ' + PmWireName(pColumn.Wire) + ' value is not written to Excel');
  end;
end;

function XlsxRowXml(const pTable: string; const pColumns: TArray<TPipeModColumn>; pRowNum: Integer;
  const pRow: TPipeModRow; var pNotes: TArray<TXlsxNoteCounts>; out pAllNull: Boolean): string;
var
  VOut: TStringBuilder;
  VCell: string;
  VNote: TXlsxCellNote;
begin
  if Length(pRow) <> Length(pColumns) then
    raise EPipeModError.CreateCode(E_ROW, Format('%s: a row of %d value(s), the table has %d column(s)',
      [PmAscii(pTable), Length(pRow), Length(pColumns)])).At(pTable, '', -1, pRowNum - 2);
  if Length(pNotes) <> Length(pColumns) then
    SetLength(pNotes, Length(pColumns));
  pAllNull := True;
  VOut := TStringBuilder.Create;
  try
    for var i := 0 to High(pColumns) do
    begin
      VCell := XlsxCellXml(pTable, pColumns[i], i + 1, pRowNum, pRow[i], VNote);
      if VNote <> xcnNone then
        Inc(pNotes[i][VNote]);
      if VCell <> '' then
      begin
        pAllNull := False;
        VOut.Append(VCell);
      end;
    end;
    Result := if pAllNull then '<row r="' + IntToStr(pRowNum) + '"/>'
      else '<row r="' + IntToStr(pRowNum) + '">' + VOut.ToString + '</row>';
  finally
    VOut.Free;
  end;
end;

function XlsxSheetHead(const pColumns: TArray<TPipeModColumn>): string;
var
  VOut: TStringBuilder;
begin
  VOut := TStringBuilder.Create;
  try
    VOut.Append(XML_HEAD).Append('<worksheet xmlns="').Append(NS_MAIN).Append('" xmlns:r="').Append(NS_REL)
      .Append('"><cols>');
    for var i := 0 to High(pColumns) do
      VOut.Append(Format('<col min="%d" max="%d" width="%d" customWidth="1"/>', [i + 1, i + 1,
        XlsxColumnWidth(pColumns[i])]));
    VOut.Append('</cols><sheetData><row r="1">');
    for var i := 0 to High(pColumns) do
      VOut.Append(TextCell(XlsxColumnRef(i + 1) + '1', pColumns[i].Name, STYLE_HEADER));
    VOut.Append('</row>');
    Result := VOut.ToString;
  finally
    VOut.Free;
  end;
end;

{ ---- package parts ---- }

function XlsxStylesXml: string;
begin
  Result := XML_HEAD + '<styleSheet xmlns="' + NS_MAIN + '">' +
    '<numFmts count="3"><numFmt numFmtId="164" formatCode="yyyy-mm-dd"/>' +
    '<numFmt numFmtId="165" formatCode="yyyy-mm-dd hh:mm:ss"/><numFmt numFmtId="166" formatCode="hh:mm:ss"/></numFmts>' +
    '<fonts count="2"><font><sz val="11"/><name val="Calibri"/><family val="2"/></font>' +
    '<font><b/><sz val="11"/><name val="Calibri"/><family val="2"/></font></fonts>' +
    '<fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill>' +
    '</fills><borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>' +
    '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>' +
    '<cellXfs count="5"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>' +
    '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>' +
    '<xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>' +
    '<xf numFmtId="165" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>' +
    '<xf numFmtId="166" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/></cellXfs>' +
    '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>';
end;

function ContentTypesXml(pSheets: Integer): string;
var
  VOut: TStringBuilder;
begin
  VOut := TStringBuilder.Create;
  try
    VOut.Append(XML_HEAD).Append('<Types xmlns="').Append(NS_TYPES).Append('">')
      .Append('<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>')
      .Append('<Default Extension="xml" ContentType="application/xml"/>')
      .Append('<Override PartName="/xl/workbook.xml" ContentType="').Append(CT_BASE).Append('sheet.main+xml"/>')
      .Append('<Override PartName="/xl/styles.xml" ContentType="').Append(CT_BASE).Append('styles+xml"/>');
    for var i := 1 to pSheets do
      VOut.Append('<Override PartName="/xl/worksheets/sheet').Append(i).Append('.xml" ContentType="').Append(CT_BASE)
        .Append('worksheet+xml"/>');
    Result := VOut.Append('</Types>').ToString;
  finally
    VOut.Free;
  end;
end;

function RootRelsXml: string;
begin
  Result := XML_HEAD + '<Relationships xmlns="' + NS_PKG + '"><Relationship Id="rId1" Type="' + REL_BASE +
    'officeDocument" Target="xl/workbook.xml"/></Relationships>';
end;

function WorkbookXml(const pNames: TArray<string>): string;
var
  VOut: TStringBuilder;
begin
  VOut := TStringBuilder.Create;
  try
    VOut.Append(XML_HEAD).Append('<workbook xmlns="').Append(NS_MAIN).Append('" xmlns:r="').Append(NS_REL)
      .Append('"><bookViews><workbookView/></bookViews><sheets>');
    for var i := 0 to High(pNames) do
      VOut.Append(Format('<sheet name="%s" sheetId="%d" r:id="rId%d"/>', [AttrEscape(pNames[i]), i + 1, i + 1]));
    Result := VOut.Append('</sheets></workbook>').ToString;
  finally
    VOut.Free;
  end;
end;

function WorkbookRelsXml(pSheets: Integer): string;
var
  VOut: TStringBuilder;
begin
  VOut := TStringBuilder.Create;
  try
    VOut.Append(XML_HEAD).Append('<Relationships xmlns="').Append(NS_PKG).Append('">');
    for var i := 1 to pSheets do
      VOut.Append(Format('<Relationship Id="rId%d" Type="%sworksheet" Target="worksheets/sheet%d.xml"/>',
        [i, REL_BASE, i]));
    Result := VOut.Append(Format('<Relationship Id="rId%d" Type="%sstyles" Target="styles.xml"/></Relationships>',
      [pSheets + 1, REL_BASE])).ToString;
  finally
    VOut.Free;
  end;
end;

procedure XlsxWritePackage(pOut: TStream; const pSheets: TArray<TXlsxPackageSheet>);
var
  VSheets: TArray<TXlsxPackageSheet>;
  VNames: TArray<string>;
  VZip: TXlsxZipWriter;
  VPart: TFileStream;
  VEmpty: TXlsxPackageSheet;
begin
  VSheets := pSheets;
  if VSheets = nil then
  begin
    VEmpty := Default(TXlsxPackageSheet);
    VEmpty.Name := 'Sheet1';
    VSheets := [VEmpty];
  end;
  VNames := nil;
  for var VSheet in VSheets do
    VNames := VNames + [VSheet.Name];
  VZip := TXlsxZipWriter.Create(pOut, False);
  try
    VZip.AddText('[Content_Types].xml', ContentTypesXml(Length(VSheets)));
    VZip.AddText('_rels/.rels', RootRelsXml);
    VZip.AddText('xl/workbook.xml', WorkbookXml(VNames));
    VZip.AddText('xl/_rels/workbook.xml.rels', WorkbookRelsXml(Length(VSheets)));
    VZip.AddText('xl/styles.xml', XlsxStylesXml);
    for var i := 0 to High(VSheets) do
      if VSheets[i].PartFile = '' then
        VZip.AddText(Format('xl/worksheets/sheet%d.xml', [i + 1]), XML_HEAD + '<worksheet xmlns="' + NS_MAIN +
          '"><sheetData/></worksheet>')
      else
      begin
        VPart := TFileStream.Create(VSheets[i].PartFile, fmOpenRead or fmShareDenyWrite);
        try
          if VPart.Size < VSheets[i].PartBytes then
            raise EPipeModError.CreateCode(E_INTERNAL, Format('sheet %s: the part holds %d byte(s), %d were committed',
              [PmAscii(VSheets[i].Name), VPart.Size, VSheets[i].PartBytes]));
          VZip.AddEntry(Format('xl/worksheets/sheet%d.xml', [i + 1]), VPart, VSheets[i].PartBytes,
            TEncoding.ASCII.GetBytes(XLSX_SHEET_TAIL), True);
        finally
          VPart.Free;
        end;
      end;
    VZip.Close;
  finally
    VZip.Free;
  end;
end;

end.
