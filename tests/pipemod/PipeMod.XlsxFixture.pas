unit PipeMod.XlsxFixture;

{ drag-lint 2.2 lane D02 (SPEC-PIPEMOD 8.4 "Fixture"): makes the generated .xlsx set of the Excel reader tests.
  TEST CODE ONLY -- linked into DLTester (area v220d02) and XlsxMakeFixture.exe (tests\pipemod\fixtures\excel), never
  into dl-data-excel.exe. The bytes are deterministic (fixed ZIP time stamp, the RTL's zlib), so the committed set in
  tests\pipemod\fixtures\excel and a fresh run agree byte for byte; fixture.json carries the SHA-256 of each file.

  The set (every expected value is a literal in XlsxReaderTests.pas, never read back through the reader):
  * types.xlsx    -- Excel layout (xl/workbook.xml, sharedStrings, styles with a cellStyleXfs trap). Sheets:
                     Types (one column per inference row of 8.4, error cells, formulas, ISO t="d" cells),
                     Header (trim, empty -> COLUMN_n, repeats -> _2/_3, numeric header, data right of the header),
                     Late (late misfit at row 7), Wide (a late value right of the last column), Gap (the empty row
                     ends the table), Offset (header on row 3), Old (1900 serials 1 / 59 / 60 / 61), Hidden (state
                     hidden), plus a chart sheet that is NOT a table.
  * date1904.xlsx -- workbookPr date1904="1".
  * prefixed.xlsx -- another writer's layout: "x:" prefixed elements, workbook at xl/wb.xml, absolute relationship
                     targets, rows / cells without r, inline strings, rich-text + phonetic shared strings, _xHHHH_
                     escapes, character references, raw UTF-8, xml:space, a STORED (not deflated) part, no styles.
  * legacy.xls, protected.xlsx -- an OLE2 compound file header (BIFF / encrypted package).
  * notzip.xlsx   -- plain bytes, no ZIP signature.
  The 70 MiB shared-strings workbook of the spool test is made by XlsxMakeBigStrings at test time, never committed. }

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections;

type
  /// <summary>A deterministic ZIP writer (fixed time stamp; stored or raw-deflate entries).</summary>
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
    FOut: TFileStream;
    FEntries: TList<TEntry>;
    procedure WriteLocalHeader(const pEntry: TEntry);
  public
    /// <summary>Creates the archive file (overwrites).</summary>
    /// <param name="pFileName">Target file.</param>
    constructor Create(const pFileName: string);
    /// <summary>Writes the central directory and closes the file.</summary>
    destructor Destroy; override;
    /// <summary>Adds an entry from a stream (read from its position to its end, in chunks).</summary>
    /// <param name="pName">Entry name.</param>
    /// <param name="pSource">The bytes.</param>
    /// <param name="pDeflate">True: raw deflate (method 8); False: stored (method 0).</param>
    procedure AddStream(const pName: string; pSource: TStream; pDeflate: Boolean);
    /// <summary>Adds an entry of UTF-8 text.</summary>
    /// <param name="pName">Entry name.</param>
    /// <param name="pText">The text (encoded as UTF-8, no BOM).</param>
    /// <param name="pDeflate">True: deflated.</param>
    procedure AddText(const pName, pText: string; pDeflate: Boolean = True);
  end;

/// <summary>Creates the committed fixture set + fixture.json in a folder.</summary>
/// <param name="pDir">Target folder; created when missing; its fixture files are overwritten.</param>
procedure XlsxMakeFixture(const pDir: string);

/// <summary>The fixture file names, in fixture.json order.</summary>
/// <returns>The names.</returns>
function XlsxFixtureFiles: TArray<string>;

/// <summary>SHA-256 of a file, upper-case hex.</summary>
/// <param name="pFileName">The file.</param>
/// <returns>64 hex digits.</returns>
function XlsxFileSha256(const pFileName: string): string;

/// <summary>Creates a workbook whose sharedStrings.xml is at least pMinBytes (uncompressed) for the spool test.
/// </summary>
/// <param name="pFileName">Target .xlsx.</param>
/// <param name="pWorkDir">Folder for the temporary part file (deleted before returning).</param>
/// <param name="pMinBytes">Minimum uncompressed size of sharedStrings.xml.</param>
/// <returns>The number of shared strings; sheet "Big" (header V) holds rows with strings 0, n div 2, n - 1.</returns>
function XlsxMakeBigStrings(const pFileName, pWorkDir: string; pMinBytes: Int64): Integer;

/// <summary>The text of shared string i of the big workbook.</summary>
/// <param name="pIndex">0-based index.</param>
/// <returns>The string.</returns>
function XlsxBigString(pIndex: Integer): string;

implementation

uses
  System.ZLib,
  System.Hash,
  System.IOUtils;

const
  SIG_LOCAL = $04034B50;
  SIG_CENTRAL = $02014B50;
  SIG_END = $06054B50;
  ZIP_VERSION = 20;
  METHOD_STORED = 0;
  METHOD_DEFLATE = 8;
  { 2026-12-21 00:00:00 as a DOS date / time: fixed, so the bytes do not depend on the clock }
  DOS_DATE = ((2026 - 1980) shl 9) or (12 shl 5) or 21;
  DOS_TIME = 0;
  CHUNK = 65536;
  RAW_DEFLATE_BITS = -15;
  BIG_PAD = 90;

  NS_MAIN = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  NS_REL = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  NS_PKG = 'http://schemas.openxmlformats.org/package/2006/relationships';
  REL_BASE = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships/';
  XML_HEAD = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' + #13#10;

{ ---- TXlsxZipWriter ---- }

constructor TXlsxZipWriter.Create(const pFileName: string);
begin
  inherited Create;
  FEntries := TList<TEntry>.Create;
  FOut := TFileStream.Create(pFileName, fmCreate);
end;

procedure WriteU16(pOut: TStream; pValue: Word);
begin
  pOut.WriteBuffer(pValue, SizeOf(pValue));
end;

procedure WriteU32(pOut: TStream; pValue: Cardinal);
begin
  pOut.WriteBuffer(pValue, SizeOf(pValue));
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

procedure TXlsxZipWriter.AddStream(const pName: string; pSource: TStream; pDeflate: Boolean);
var
  VEntry: TEntry;
  VBuf: TBytes;
  VRead: Integer;
  VDataStart: Int64;
  VEnd: Int64;
  VSize: Int64;
  VZip: TZCompressionStream;
begin
  VEntry := Default(TEntry);
  VEntry.Name := TEncoding.ASCII.GetBytes(pName);
  VEntry.Method := if pDeflate then METHOD_DEFLATE else METHOD_STORED;
  VEntry.Offset := Cardinal(FOut.Position);
  WriteLocalHeader(VEntry);
  VDataStart := FOut.Position;
  SetLength(VBuf, CHUNK);
  VEntry.Crc := crc32(0, nil, 0);
  VSize := 0;
  if pDeflate then
  begin
    VZip := TZCompressionStream.Create(FOut, zcDefault, RAW_DEFLATE_BITS);
    try
      repeat
        VRead := pSource.Read(VBuf[0], CHUNK);
        if VRead > 0 then
        begin
          VEntry.Crc := crc32(VEntry.Crc, @VBuf[0], VRead);
          Inc(VSize, VRead);
          VZip.WriteBuffer(VBuf[0], VRead);
        end;
      until VRead <= 0;
    finally
      VZip.Free;
    end;
  end
  else
    repeat
      VRead := pSource.Read(VBuf[0], CHUNK);
      if VRead > 0 then
      begin
        VEntry.Crc := crc32(VEntry.Crc, @VBuf[0], VRead);
        Inc(VSize, VRead);
        FOut.WriteBuffer(VBuf[0], VRead);
      end;
    until VRead <= 0;
  VEnd := FOut.Position;
  VEntry.Size := Cardinal(VSize);
  VEntry.CompSize := Cardinal(VEnd - VDataStart);
  FOut.Position := VEntry.Offset;
  WriteLocalHeader(VEntry);
  FOut.Position := VEnd;
  FEntries.Add(VEntry);
end;

procedure TXlsxZipWriter.AddText(const pName, pText: string; pDeflate: Boolean);
var
  VStream: TBytesStream;
begin
  VStream := TBytesStream.Create(TEncoding.UTF8.GetBytes(pText));
  try
    AddStream(pName, VStream, pDeflate);
  finally
    VStream.Free;
  end;
end;

destructor TXlsxZipWriter.Destroy;
var
  VEntry: TEntry;
  VDirStart: Int64;
begin
  if FOut <> nil then
  begin
    VDirStart := FOut.Position;
    for VEntry in FEntries do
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
    WriteU32(FOut, SIG_END);
    WriteU16(FOut, 0);
    WriteU16(FOut, 0);
    WriteU16(FOut, FEntries.Count);
    WriteU16(FOut, FEntries.Count);
    WriteU32(FOut, Cardinal(FOut.Position - VDirStart));
    WriteU32(FOut, Cardinal(VDirStart));
    WriteU16(FOut, 0);
    FOut.Free;
  end;
  FEntries.Free;
  inherited;
end;

{ ---- XML snippets ---- }

function ContentTypes(const pExtra: string): string;
begin
  Result := XML_HEAD + '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">' +
    '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>' +
    '<Default Extension="xml" ContentType="application/xml"/>' + pExtra + '</Types>';
end;

function RootRels(const pWorkbook: string): string;
begin
  Result := XML_HEAD + '<Relationships xmlns="' + NS_PKG + '"><Relationship Id="rId1" Type="' + REL_BASE +
    'officeDocument" Target="' + pWorkbook + '"/></Relationships>';
end;

function Rel(const pId, pType, pTarget: string): string;
begin
  Result := '<Relationship Id="' + pId + '" Type="' + REL_BASE + pType + '" Target="' + pTarget + '"/>';
end;

function Sheet(const pRows: string): string;
begin
  Result := XML_HEAD + '<worksheet xmlns="' + NS_MAIN + '" xmlns:r="' + NS_REL + '"><dimension ref="A1"/>' +
    '<sheetViews><sheetView workbookViewId="0"/></sheetViews><sheetFormatPr defaultRowHeight="15"/>' +
    '<sheetData>' + pRows + '</sheetData><pageMargins left="0.7" right="0.7" top="0.75" bottom="0.75" header="0.3" ' +
    'footer="0.3"/></worksheet>';
end;

function Row(pNum: Integer; const pCells: string): string;
begin
  Result := Format('<row r="%d" spans="1:16">', [pNum]) + pCells + '</row>';
end;

{ cell helpers: N number, S shared string, B boolean, E error, D ISO date, I inline string, F formula + cached }

function N(const pRef, pValue: string; pStyle: Integer = 0): string;
begin
  Result := if pStyle = 0 then Format('<c r="%s"><v>%s</v></c>', [pRef, pValue])
    else Format('<c r="%s" s="%d"><v>%s</v></c>', [pRef, pStyle, pValue]);
end;

function S(const pRef: string; pIndex: Integer): string;
begin
  Result := Format('<c r="%s" t="s"><v>%d</v></c>', [pRef, pIndex]);
end;

function B(const pRef: string; pValue: Integer): string;
begin
  Result := Format('<c r="%s" t="b"><v>%d</v></c>', [pRef, pValue]);
end;

function E(const pRef, pValue: string): string;
begin
  Result := Format('<c r="%s" t="e"><v>%s</v></c>', [pRef, pValue]);
end;

function D(const pRef, pValue: string): string;
begin
  Result := Format('<c r="%s" t="d"><v>%s</v></c>', [pRef, pValue]);
end;

function I(const pRef, pValue: string): string;
begin
  Result := Format('<c r="%s" t="inlineStr"><is><t>%s</t></is></c>', [pRef, pValue]);
end;

function F(const pRef, pFormula, pCached: string; const pType: string = ''): string;
begin
  Result := Format('<c r="%s"%s><f>%s</f><v>%s</v></c>', [pRef, if pType = '' then '' else ' t="' + pType + '"',
    pFormula, pCached]);
end;

function Sst(const pItems: array of string): string;
var
  VItem: string;
begin
  Result := XML_HEAD + Format('<sst xmlns="%s" count="%d" uniqueCount="%d">', [NS_MAIN, Length(pItems),
    Length(pItems)]);
  for VItem in pItems do
    Result := Result + '<si><t>' + VItem + '</t></si>';
  Result := Result + '</sst>';
end;

const
  { cellXfs index -> numFmtId: 0 General, 1 14 date, 2 22 date+time, 3 21 h:mm:ss, 4 164 custom date+time,
    5 165 '0.00', 6 166 elapsed [h]:mm:ss, 7 167 quoted '"Day "0', 8 168 custom hh:mm }
  STYLES = XML_HEAD + '<styleSheet xmlns="' + NS_MAIN + '"><numFmts count="5">' +
    '<numFmt numFmtId="164" formatCode="yyyy\-mm\-dd\ hh:mm:ss"/><numFmt numFmtId="165" formatCode="0.00"/>' +
    '<numFmt numFmtId="166" formatCode="[h]:mm:ss"/><numFmt numFmtId="167" formatCode="&quot;Day &quot;0"/>' +
    '<numFmt numFmtId="168" formatCode="hh:mm"/></numFmts>' +
    '<fonts count="1"><font><sz val="11"/><name val="Calibri"/></font></fonts>' +
    '<fills count="1"><fill><patternFill patternType="none"/></fill></fills>' +
    '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>' +
    { the trap: an xf with a date format in cellStyleXfs must not be taken for cell style 0 }
    '<cellStyleXfs count="1"><xf numFmtId="14" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>' +
    '<cellXfs count="9"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>' +
    '<xf numFmtId="14" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>' +
    '<xf numFmtId="22" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>' +
    '<xf numFmtId="21" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>' +
    '<xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>' +
    '<xf numFmtId="165" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>' +
    '<xf numFmtId="166" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>' +
    '<xf numFmtId="167" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>' +
    '<xf numFmtId="168" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/></cellXfs>' +
    '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>';

  { shared strings of types.xlsx, by index }
  TYPES_SST: array[0..21] of string = ('INT_COL', 'DEC_COL', 'DATE_COL', 'TS_COL', 'TIME_COL', 'BOOL_COL',
    'TEXT_COL', 'EMPTY_COL', 'MIXED_COL', 'FORMULA_COL', 'ERR_COL', 'BIG_COL', 'FMT_COL', 'CUSTOM_TS', 'ELAPSED',
    'ISO_COL', 'alpha', '', 'seven', '  Name  ', 'name', 'Name');

function TypesSheet: string;
begin
  Result := Sheet(
    Row(1, S('A1', 0) + S('B1', 1) + S('C1', 2) + S('D1', 3) + S('E1', 4) + S('F1', 5) + S('G1', 6) + S('H1', 7) +
      S('I1', 8) + S('J1', 9) + S('K1', 10) + S('L1', 11) + S('M1', 12) + S('N1', 13) + S('O1', 14) + S('P1', 15)) +
    Row(2, N('A2', '1') + N('B2', '1.5') + N('C2', '45000', 1) + N('D2', '45000.5', 2) + N('E2', '0.25', 3) +
      B('F2', 1) + S('G2', 16) + N('I2', '7') + F('J2', 'A2*2', '2') + E('K2', '#N/A') +
      N('L2', '12345678901234567890') + N('M2', '3', 5) + N('N2', '45000.75', 4) + N('O2', '1.5', 6) +
      D('P2', '2024-02-29')) +
    Row(3, N('A3', '-42') + N('B3', '2') + N('C3', '45001', 1) + N('D3', '45001', 2) + N('E3', '0.5', 3) +
      B('F3', 0) + I('G3', 'beta &amp; &lt;gamma&gt;') + '<c r="H3" s="1"/>' + S('I3', 18) +
      F('J3', 'A3*2', '-84') + N('K3', '5') + N('L3', '1') + N('M3', '4', 7) + N('N3', '45001', 4) +
      N('O3', '2', 6) + D('P3', '2024-03-01')) +
    Row(4, N('A4', '9223372036854775807') + N('B4', '1.25E-3') + N('D4', '45002.25', 2) +
      N('E4', '0.999988425925926', 8) + F('G4', '"x"&amp;"y"', 'xy', 'str') + S('H4', 17) + B('I4', 1) +
      F('J4', 'A2*6', '6') + E('K4', '#DIV/0!') + N('L4', '-5') + N('M4', '5', 5) + N('N4', '45002', 4) +
      N('O4', '3', 6) + D('P4', '2024-03-02')));
end;

function HeaderSheet: string;
begin
  { A "  Name  ", B empty cell, C "name", D "Name", E numeric header 2024, F no header but data below }
  Result := Sheet(
    Row(1, S('A1', 19) + '<c r="B1"/>' + S('C1', 20) + S('D1', 21) + N('E1', '2024')) +
    Row(2, I('A2', 'x') + N('B2', '1') + N('C2', '2') + N('D2', '3') + N('E2', '4') + N('F2', '5')));
end;

function LateSheet: string;
var
  R: Integer;
  VRows: string;
begin
  VRows := Row(1, I('A1', 'AMOUNT') + I('B1', 'NOTE'));
  for R := 2 to 6 do
    VRows := VRows + Row(R, N('A' + IntToStr(R), IntToStr(R - 1)) + I('B' + IntToStr(R), 'n' + IntToStr(R)));  // dl:ok concat-in-loop@417f -- REVIEWED 2026-12-21 v220 D02: fixture XML of a few KB, built once per run
  VRows := VRows + Row(7, I('A7', 'oops') + I('B7', 'n7'));
  Result := Sheet(VRows);
end;

function WideSheet: string;
begin
  Result := Sheet(Row(1, I('A1', 'A') + I('B1', 'B')) + Row(2, N('A2', '1') + N('B2', '2')) +
    Row(3, N('A3', '3') + N('B3', '4')) + Row(4, N('A4', '5') + N('B4', '6') + N('C4', '7')));
end;

function GapSheet: string;
begin
  { row 4 missing = empty: the table is rows 2-3; rows 5, 6 below are not read; row 8 is an empty row element }
  Result := Sheet(Row(1, I('A1', 'ID')) + Row(2, N('A2', '1')) + Row(3, N('A3', '2')) + Row(5, N('A5', '3')) +
    Row(6, N('A6', '4')) + '<row r="8"/>');
end;

function OffsetSheet: string;
begin
  Result := Sheet(Row(1, I('A1', 'Quarterly report')) + Row(2, I('B2', 'draft')) +
    Row(3, I('A3', 'COL_A') + I('B3', 'COL_B')) + Row(4, N('A4', '10') + I('B4', 'ten')) +
    Row(5, N('A5', '20') + I('B5', 'twenty')));
end;

function OldSheet: string;
begin
  Result := Sheet(Row(1, I('A1', 'OLD')) + Row(2, N('A2', '1', 1)) + Row(3, N('A3', '59', 1)) +
    Row(4, N('A4', '60', 1)) + Row(5, N('A5', '61', 1)));
end;

function HiddenSheet: string;
begin
  Result := Sheet(Row(1, I('A1', 'H')) + Row(2, N('A2', '1')));
end;

const
  SHEET_TYPE = 'application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml';
  TYPES_SHEETS: array[0..7] of string = ('Types', 'Header', 'Late', 'Wide', 'Gap', 'Offset', 'Old', 'Hidden');

procedure MakeTypes(const pFile: string);
var
  VZip: TXlsxZipWriter;
  VWb: string;
  VRels: string;
  VTypes: string;
  K: Integer;
  VBodies: array[0..7] of string;
begin
  VBodies[0] := TypesSheet;
  VBodies[1] := HeaderSheet;
  VBodies[2] := LateSheet;
  VBodies[3] := WideSheet;
  VBodies[4] := GapSheet;
  VBodies[5] := OffsetSheet;
  VBodies[6] := OldSheet;
  VBodies[7] := HiddenSheet;
  VWb := XML_HEAD + '<workbook xmlns="' + NS_MAIN + '" xmlns:r="' + NS_REL + '"><workbookPr defaultThemeVersion="164011"/>' +
    '<bookViews><workbookView xWindow="0" yWindow="0" windowWidth="28800" windowHeight="12300"/></bookViews><sheets>';
  VRels := XML_HEAD + '<Relationships xmlns="' + NS_PKG + '">';
  VTypes := '';
  for K := 0 to High(TYPES_SHEETS) do
  begin
    VWb := VWb + Format('<sheet name="%s" sheetId="%d"%s r:id="rId%d"/>', [TYPES_SHEETS[K], K + 1,  // dl:ok concat-in-loop@c091 -- REVIEWED 2026-12-21 v220 D02: fixture XML of a few KB, built once per run
      if TYPES_SHEETS[K] = 'Hidden' then ' state="hidden"' else '', K + 1]);
    { the chart sheet sits between Old and Hidden in workbook order }
    if TYPES_SHEETS[K] = 'Old' then
      VWb := VWb + '<sheet name="Chart1" sheetId="20" r:id="rId20"/>';  // dl:ok concat-in-loop@2b0e -- REVIEWED 2026-12-21 v220 D02: fixture XML of a few KB, built once per run
    VRels := VRels + Rel('rId' + IntToStr(K + 1), 'worksheet', Format('worksheets/sheet%d.xml', [K + 1]));  // dl:ok concat-in-loop@75db -- REVIEWED 2026-12-21 v220 D02: fixture XML of a few KB, built once per run
    VTypes := VTypes + Format('<Override PartName="/xl/worksheets/sheet%d.xml" ContentType="%s"/>', [K + 1, SHEET_TYPE]);  // dl:ok concat-in-loop@074f -- REVIEWED 2026-12-21 v220 D02: fixture XML of a few KB, built once per run
  end;
  VWb := VWb + '</sheets><calcPr calcId="191029"/></workbook>';
  VRels := VRels + Rel('rId20', 'chartsheet', 'chartsheets/sheet1.xml') + Rel('rId30', 'styles', 'styles.xml') +
    Rel('rId31', 'sharedStrings', 'sharedStrings.xml') + '</Relationships>';
  VZip := TXlsxZipWriter.Create(pFile);
  try
    VZip.AddText('[Content_Types].xml', ContentTypes(VTypes +
      '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'));
    VZip.AddText('_rels/.rels', RootRels('xl/workbook.xml'));
    VZip.AddText('xl/workbook.xml', VWb);
    VZip.AddText('xl/_rels/workbook.xml.rels', VRels);
    VZip.AddText('xl/styles.xml', STYLES);
    VZip.AddText('xl/sharedStrings.xml', Sst(TYPES_SST));
    for K := 0 to High(VBodies) do
      VZip.AddText(Format('xl/worksheets/sheet%d.xml', [K + 1]), VBodies[K]);
    VZip.AddText('xl/chartsheets/sheet1.xml', XML_HEAD + '<chartsheet xmlns="' + NS_MAIN + '"><sheetPr/></chartsheet>');
  finally
    VZip.Free;
  end;
end;

procedure Make1904(const pFile: string);
var
  VZip: TXlsxZipWriter;
begin
  VZip := TXlsxZipWriter.Create(pFile);
  try
    VZip.AddText('[Content_Types].xml', ContentTypes(''));
    VZip.AddText('_rels/.rels', RootRels('xl/workbook.xml'));
    VZip.AddText('xl/workbook.xml', XML_HEAD + '<workbook xmlns="' + NS_MAIN + '" xmlns:r="' + NS_REL + '">' +
      '<workbookPr date1904="1"/><sheets><sheet name="D" sheetId="1" r:id="rId1"/></sheets></workbook>');
    VZip.AddText('xl/_rels/workbook.xml.rels', XML_HEAD + '<Relationships xmlns="' + NS_PKG + '">' +
      Rel('rId1', 'worksheet', 'worksheets/sheet1.xml') + Rel('rId2', 'styles', 'styles.xml') + '</Relationships>');
    VZip.AddText('xl/styles.xml', STYLES);
    VZip.AddText('xl/worksheets/sheet1.xml', Sheet(Row(1, I('A1', 'WHEN') + I('B1', 'AT')) +
      Row(2, N('A2', '0', 1) + N('B2', '0.5', 2)) + Row(3, N('A3', '1', 1) + N('B3', '43538.5', 2)) +
      Row(4, N('A4', '43538', 1) + N('B4', '43538.75', 2))));
  finally
    VZip.Free;
  end;
end;

procedure MakePrefixed(const pFile: string);
const
  XNS = 'xmlns:x="' + NS_MAIN + '"';
var
  VZip: TXlsxZipWriter;
  VSst: string;
  VRows: string;
  K: Integer;
begin
  VSst := XML_HEAD + '<!-- written by another writer --><x:sst ' + XNS + '>' +
    '<x:si><x:r><x:rPr><x:b/></x:rPr><x:t>Hello </x:t></x:r><x:r><x:t>World</x:t></x:r>' +
    '<x:rPh sb="0" eb="1"><x:t>PHONETIC</x:t></x:rPh><x:phoneticPr fontId="1"/></x:si>' +
    '<x:si><x:t xml:space="preserve">  padded  </x:t></x:si>' +
    '<x:si><x:t>line1_x000D__x000A_line2_x005F_x0041_</x:t></x:si>' +
    '<x:si><x:t>&#233;t&#xE9; caf&#233;</x:t></x:si>' +
    { raw UTF-8: U+00DC U+006E U+00EF U+0063 U+00F8 U+0064 U+00E9 (the ZIP writer encodes the text as UTF-8) }
    '<x:si><x:t>' + #$00DC'n'#$00EF'c'#$00F8'd'#$00E9 + '</x:t></x:si>' +
    '<x:si><x:t><![CDATA[a<b]]></x:t></x:si></x:sst>';
  VRows := '<x:row><x:c t="inlineStr"><x:is><x:t>GREETING</x:t></x:is></x:c><x:c t="inlineStr"><x:is>' +
    '<x:r><x:t>N</x:t></x:r><x:r><x:t>UM</x:t></x:r></x:is></x:c></x:row>';
  for K := 0 to 5 do
    VRows := VRows + Format('<x:row><x:c t="s"><x:v>%d</x:v></x:c><x:c><x:v>%d</x:v></x:c></x:row>', [K, K + 1]);  // dl:ok concat-in-loop@e101 -- REVIEWED 2026-12-21 v220 D02: fixture XML of a few KB, built once per run
  VZip := TXlsxZipWriter.Create(pFile);
  try
    VZip.AddText('[Content_Types].xml', ContentTypes(''));
    VZip.AddText('_rels/.rels', RootRels('/xl/wb.xml'));
    VZip.AddText('xl/wb.xml', XML_HEAD + '<x:workbook ' + XNS + ' xmlns:r="' + NS_REL + '"><x:sheets>' +
      '<x:sheet name="P" sheetId="1" r:id="R1a"/></x:sheets></x:workbook>');
    VZip.AddText('xl/_rels/wb.xml.rels', XML_HEAD + '<Relationships xmlns="' + NS_PKG + '">' +
      Rel('R1a', 'worksheet', '/xl/worksheets/data.xml') + Rel('R2b', 'sharedStrings', '/xl/strings.xml') +
      '</Relationships>');
    VZip.AddText('xl/strings.xml', VSst, False);
    VZip.AddText('xl/worksheets/data.xml', XML_HEAD + '<x:worksheet ' + XNS + '><x:sheetData>' + VRows +
      '</x:sheetData></x:worksheet>');
  finally
    VZip.Free;
  end;
end;

procedure WriteBytes(const pFile: string; const pBytes: TBytes);
var
  VOut: TFileStream;
begin
  VOut := TFileStream.Create(pFile, fmCreate);
  try
    if pBytes <> nil then
      VOut.WriteBuffer(pBytes[0], Length(pBytes));
  finally
    VOut.Free;
  end;
end;

function Ole2Header: TBytes;
const
  MAGIC: array[0..7] of Byte = ($D0, $CF, $11, $E0, $A1, $B1, $1A, $E1);
  SECTOR = 512;
begin
  SetLength(Result, SECTOR);
  FillChar(Result[0], SECTOR, 0);
  Move(MAGIC[0], Result[0], SizeOf(MAGIC));
end;

function XlsxFixtureFiles: TArray<string>;
begin
  Result := ['types.xlsx', 'date1904.xlsx', 'prefixed.xlsx', 'legacy.xls', 'protected.xlsx', 'notzip.xlsx'];
end;

function XlsxFileSha256(const pFileName: string): string;
begin
  Result := UpperCase(THashSHA2.GetHashStringFromFile(pFileName, THashSHA2.TSHA2Version.SHA256));
end;

procedure XlsxMakeFixture(const pDir: string);
var
  VJson: TStringBuilder;
  VName: string;
  VFirst: Boolean;
begin
  if not ForceDirectories(pDir) then
    raise EInOutError.CreateFmt('cannot create %s', [pDir]);
  MakeTypes(TPath.Combine(pDir, 'types.xlsx'));
  Make1904(TPath.Combine(pDir, 'date1904.xlsx'));
  MakePrefixed(TPath.Combine(pDir, 'prefixed.xlsx'));
  WriteBytes(TPath.Combine(pDir, 'legacy.xls'), Ole2Header);
  WriteBytes(TPath.Combine(pDir, 'protected.xlsx'), Ole2Header);
  WriteBytes(TPath.Combine(pDir, 'notzip.xlsx'), TEncoding.ASCII.GetBytes('this is not a ZIP package' + #13#10));
  VJson := TStringBuilder.Create;
  try
    VJson.Append('{'#13#10'  "format": "dl-data excel fixture 1",'#13#10);
    VJson.Append('  "generated_by": "XlsxMakeFixture.exe <dir> (tests\\pipemod\\PipeMod.XlsxFixture.pas); deterministic ' +
      'bytes: fixed ZIP time stamp, RTL zlib",'#13#10);
    VJson.Append('  "note": "Expected cell values are literals in tests\\pipemod\\XlsxReaderTests.pas, not here.",'#13#10);
    VJson.Append('  "files": [');
    VFirst := True;
    for VName in XlsxFixtureFiles do
    begin
      if not VFirst then
        VJson.Append(',');
      VFirst := False;
      VJson.AppendFormat(#13#10'    {"name": "%s", "bytes": %d, "sha256": "%s"}', [VName,
        TFile.GetSize(TPath.Combine(pDir, VName)), XlsxFileSha256(TPath.Combine(pDir, VName))]);
    end;
    VJson.Append(#13#10'  ]'#13#10'}'#13#10);
    TFile.WriteAllText(TPath.Combine(pDir, 'fixture.json'), VJson.ToString, TEncoding.ASCII);
  finally
    VJson.Free;
  end;
end;

{ ---- the big shared-strings workbook (spool test) ---- }

function XlsxBigString(pIndex: Integer): string;
begin
  Result := Format('S%.7d-', [pIndex]) + StringOfChar(Char(Ord('a') + pIndex mod 26), BIG_PAD);
end;

function XlsxMakeBigStrings(const pFileName, pWorkDir: string; pMinBytes: Int64): Integer;
var
  VPartFile: string;
  VPart: TFileStream;
  VWriter: TStreamWriter;
  VZip: TXlsxZipWriter;
  VCount: Integer;
begin
  if not ForceDirectories(pWorkDir) then
    raise EInOutError.CreateFmt('cannot create %s', [pWorkDir]);
  VPartFile := TPath.Combine(pWorkDir, 'big-sst.xml');
  VWriter := TStreamWriter.Create(VPartFile, False, TEncoding.ASCII);
  try
    VWriter.Write(XML_HEAD + '<sst xmlns="' + NS_MAIN + '">');
    VCount := 0;
    while VWriter.BaseStream.Position < pMinBytes do
    begin
      VWriter.Write('<si><t>' + XlsxBigString(VCount) + '</t></si>');
      Inc(VCount);
    end;
    VWriter.Write('</sst>');
  finally
    VWriter.Free;
  end;
  VZip := TXlsxZipWriter.Create(pFileName);
  try
    VZip.AddText('[Content_Types].xml', ContentTypes(''));
    VZip.AddText('_rels/.rels', RootRels('xl/workbook.xml'));
    VZip.AddText('xl/workbook.xml', XML_HEAD + '<workbook xmlns="' + NS_MAIN + '" xmlns:r="' + NS_REL + '">' +
      '<sheets><sheet name="Big" sheetId="1" r:id="rId1"/></sheets></workbook>');
    VZip.AddText('xl/_rels/workbook.xml.rels', XML_HEAD + '<Relationships xmlns="' + NS_PKG + '">' +
      Rel('rId1', 'worksheet', 'worksheets/sheet1.xml') + Rel('rId2', 'sharedStrings', 'sharedStrings.xml') +
      '</Relationships>');
    VPart := TFileStream.Create(VPartFile, fmOpenRead or fmShareDenyWrite);
    try
      VZip.AddStream('xl/sharedStrings.xml', VPart, True);
    finally
      VPart.Free;
    end;
    VZip.AddText('xl/worksheets/sheet1.xml', Sheet(Row(1, I('A1', 'V')) + Row(2, S('A2', 0)) +
      Row(3, S('A3', VCount div 2)) + Row(4, S('A4', VCount - 1))));
  finally
    VZip.Free;
  end;
  System.SysUtils.DeleteFile(VPartFile);
  Result := VCount;
end;

end.
