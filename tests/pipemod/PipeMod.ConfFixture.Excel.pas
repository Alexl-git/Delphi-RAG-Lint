unit PipeMod.ConfFixture.Excel;

{ drag-lint 2.2 lane D03 (SPEC-PIPEMOD sections 7 and 8.4): the conformance-suite descriptor of dl-data-excel -- which
  sheets the module must show and the EXPECTED VALUE of every cell, as literals of the test (the cells below are
  written by Prepare with its own XML, never read back through the module under test).

  It plugs into PIPEMOD-CONF's suite (tests\pipemod\PipeMod.ConfFixtures.pas, TPmConfFixture): PipeModConformance
  --kind excel --exe <dl-data-excel.exe>, and DLTester area v220d03 (the driver in process). Prepare writes ONE
  workbook, conf.xlsx, with TXlsxZipWriter (tests\pipemod\PipeMod.XlsxFixture.pas), deterministic bytes:
  * ALLTYPES -- i64, text, dec, bool, date, ts and a text column with NULLs; four rows (the last one nearly empty)
  * MIXED    -- a column of numbers and text: delivered as text + W_MIXED_COLUMN (the warning the suite expects)
  * EMPTY    -- a header row and no data
  * BIG      -- generated rows (cancel / memory); at most BIG_MAX rows (a sheet holds 1 048 576)
  The write groups (2.4: the kind writes) use a sample of its own: no blob, bytes or f32 / f64 (a sheet has no blob, and a
  number with a fraction reads back as dec), i64 in place of i32. Test-only. }

interface

uses
  System.SysUtils,
  System.JSON,
  DRagLint.PipeMod.Protocol,
  DRagLint.PipeMod.Wire,
  PipeMod.ConfFixtures;

const
  /// <summary>Most rows of the BIG sheet (the suite's default of 2 000 000 does not fit a sheet; a smaller sheet still
  /// spans many batches).</summary>
  XLS_BIG_MAX = 200000;

type
  /// <summary>The descriptor of the generated Excel fixture (one workbook, conf.xlsx).</summary>
  /// <remarks>Owned by the caller of the suite. Prepare is called once with a new folder.</remarks>
  TPmConfExcelFixture = class(TPmConfFixture)
  private
    FFile: string;
    FBigRows: Int64;
    function ConnOn(const pFile: string): TJSONObject;
  public
    /// <summary>Creates the descriptor.</summary>
    /// <param name="pBigRows">Rows of the BIG sheet (capped to XLS_BIG_MAX; 0 = no BIG sheet).</param>
    constructor Create(pBigRows: Int64);
    /// <summary>Writes conf.xlsx into pDir.</summary>
    /// <param name="pDir">A new folder.</param>
    procedure Prepare(const pDir: string); override;
    /// <summary>The read conn of the prepared workbook.</summary>
    /// <returns>A new object.</returns>
    function ReadConn: TJSONObject; override;
    /// <summary>A conn naming a new workbook in pDir.</summary>
    /// <param name="pDir">The folder.</param>
    /// <returns>A new object.</returns>
    function WriteConn(const pDir: string): TJSONObject; override;
    /// <summary>A conn naming a workbook in pDir.</summary>
    /// <param name="pDir">The folder.</param>
    /// <returns>A new object.</returns>
    function ReadBackConn(const pDir: string): TJSONObject; override;
    /// <summary>A conn naming a workbook that does not exist (open = E_OPEN).</summary>
    /// <param name="pPath">The missing path (a folder, as for the other kinds; the file name is appended).</param>
    /// <returns>A new object.</returns>
    function BadOpenConn(const pPath: string): TJSONObject; override;
    /// <summary>The workbook (C-RO hashes it before and after).</summary>
    /// <returns>The absolute path.</returns>
    function FixtureFiles: TArray<string>; override;
    /// <summary>ID i64, T text, D dec, G bool, S ts, Y date, M text with line breaks.</summary>
    /// <returns>The columns.</returns>
    function SampleColumns: TArray<TPipeModColumn>; override;
    /// <summary>Nine rows, one with a NULL text.</summary>
    /// <returns>The rows.</returns>
    function SampleRows: TArray<TPipeModRow>; override;
    /// <summary>A i64, B text.</summary>
    /// <returns>The columns.</returns>
    function NoKeyColumns: TArray<TPipeModColumn>; override;
    /// <summary>ALLTYPES has an i64 beyond 2^53: the import writes it as text and says so.</summary>
    /// <returns>W_PRECISION_TEXT.</returns>
    function ExpectedImportWarnings: TArray<string>; override;
    /// <summary>MIXED on top of the common tables: a table whose import gives back the exported chain.</summary>
    /// <returns>ALLTYPES, EMPTY, MIXED.</returns>
    function CliTables: TArray<string>; override;
    /// <summary>The text cell of W_PRECISION_TEXT makes ALLTYPES.ID a text column in the new workbook.</summary>
    /// <param name="pTable">A name of CliTables.</param>
    /// <returns>True for ALLTYPES.</returns>
    function ImportChangesTypes(const pTable: string): Boolean; override;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Math,
  PipeMod.XlsxFixture;

const
  KIND_SHEET = 'sheet';
  WORKBOOK_NAME = 'conf.xlsx';
  NS_MAIN = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  NS_REL = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  NS_PKG = 'http://schemas.openxmlformats.org/package/2006/relationships';
  REL_BASE = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships/';
  SHEET_TYPE = 'application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml';
  XML_HEAD = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' + #13#10;
  SHEET_NAMES: array[0..3] of string = ('ALLTYPES', 'MIXED', 'EMPTY', 'BIG');
  UNITS_PER_HOUR = 36_000_000;
  SAMPLE_ROWS = 9;
  SAMPLE_NULL_ROW = 2;
  SAMPLE_YEAR = 2023;
  ID_MAX = '9223372036854775807';
  { cellXfs index -> number format: 1 = 14 (date), 2 = 22 (date and time) }
  STYLES = XML_HEAD + '<styleSheet xmlns="' + NS_MAIN + '"><fonts count="1"><font><sz val="11"/><name val="Calibri"/></font>' +
    '</fonts><fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/>' +
    '</fill></fills><borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>' +
    '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>' +
    '<cellXfs count="3"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>' +
    '<xf numFmtId="14" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>' +
    '<xf numFmtId="22" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/></cellXfs></styleSheet>';

function Col(const pName: string; pWire: TPipeModWireType): TPipeModColumn;
begin
  Result := PmConfColumn(pName, pWire);
end;

function SheetSpec(const pName: string; const pColumns: TArray<TPipeModColumn>; pRows: Int64;
  const pExpected: TPmConfExpected; pCheckAll: Boolean): TPmConfTableSpec;
begin
  Result := Default(TPmConfTableSpec);
  Result.Name := pName;
  Result.Kind := KIND_SHEET;
  Result.Columns := pColumns;
  Result.Rows := pRows;
  Result.Expected := pExpected;
  Result.CheckAll := pCheckAll;
end;

function Stamp(pY, pM, pD: Word; pHours: Integer): TPipeModValue;
begin
  Result := TPipeModValue.OfStamp(PmDaysOf(EncodeDate(pY, pM, pD)), Cardinal(pHours) * UNITS_PER_HOUR);
end;

{ ALLTYPES: columns ID, NAME, AMOUNT, FLAG, DAY, STAMP, NOTE }
function AllTypesValue(pRow: Int64; pColumn: Integer): TPipeModValue;
begin
  Result := TPipeModValue.Null;
  case pRow of
    1:
      case pColumn of
        0: Result := TPipeModValue.OfInt(1);
        1: Result := TPipeModValue.OfText('Alpha');
        2: Result := TPipeModValue.OfText('12.5');
        3: Result := TPipeModValue.OfBool(True);
        4: Result := TPipeModValue.OfStamp(PmDaysOf(EncodeDate(2023, 1, 1)), 0);
        5: Result := Stamp(2023, 1, 1, 18);
        6: Result := TPipeModValue.OfText('one & <two>');
      end;
    2:
      case pColumn of
        0: Result := TPipeModValue.OfInt(High(Int64));
        1: Result := TPipeModValue.OfText('Caf' + #$00E9 + ' ' + #$20AC);
        2: Result := TPipeModValue.OfText('0.001');
        3: Result := TPipeModValue.OfBool(False);
        4: Result := TPipeModValue.OfStamp(PmDaysOf(EncodeDate(2023, 3, 15)), 0);
        5: Result := Stamp(2023, 3, 15, 12);
      end;
    3:
      case pColumn of
        0: Result := TPipeModValue.OfInt(3);
        1: Result := TPipeModValue.OfText('Gamma');
        2: Result := TPipeModValue.OfText('-100');
        3: Result := TPipeModValue.OfBool(True);
        4: Result := TPipeModValue.OfStamp(PmDaysOf(EncodeDate(2025, 1, 1)), 0);
        5: Result := Stamp(2025, 1, 1, 6);
        6: Result := TPipeModValue.OfText('three');
      end;
    4:
      if pColumn = 0 then
        Result := TPipeModValue.OfInt(4);
  end;
end;

{ MIXED: K = 1..3; V holds 7, "seven", 7.5 -- a mixed column is text, a number as stored }
function MixedValue(pRow: Int64; pColumn: Integer): TPipeModValue;
const
  TEXTS: array[1..3] of string = ('7', 'seven', '7.5');
begin
  if pColumn = 0 then
    Exit(TPipeModValue.OfInt(pRow));
  Result := if InRange(pRow, Low(TEXTS), High(TEXTS)) then TPipeModValue.OfText(TEXTS[pRow]) else TPipeModValue.Null;
end;

function NoRows(pRow: Int64; pColumn: Integer): TPipeModValue;
begin
  Result := TPipeModValue.Null;
end;

function BigValue(pRow: Int64; pColumn: Integer): TPipeModValue;
begin
  Result := if pColumn = 0 then TPipeModValue.OfInt(pRow) else TPipeModValue.OfText('row' + IntToStr(pRow));
end;

{ ---- the workbook ---- }

function InlineCell(const pRef, pText: string): string;
begin
  Result := Format('<c r="%s" t="inlineStr"><is><t>%s</t></is></c>', [pRef, pText]);
end;

function NumCell(const pRef, pValue: string; pStyle: Integer = 0): string;
begin
  Result := Format('<c r="%s" s="%d"><v>%s</v></c>', [pRef, pStyle, pValue]);
end;

function BoolCell(const pRef: string; pValue: Integer): string;
begin
  Result := Format('<c r="%s" t="b"><v>%d</v></c>', [pRef, pValue]);
end;

function RowOf(pNumber: Integer; const pCells: string): string;
begin
  Result := Format('<row r="%d">%s</row>', [pNumber, pCells]);
end;

function SheetXml(const pRows: string): string;
begin
  Result := XML_HEAD + '<worksheet xmlns="' + NS_MAIN + '" xmlns:r="' + NS_REL + '"><sheetData>' + pRows +
    '</sheetData></worksheet>';
end;

function AllTypesXml: string;
begin
  Result := SheetXml(
    RowOf(1, InlineCell('A1', 'ID') + InlineCell('B1', 'NAME') + InlineCell('C1', 'AMOUNT') + InlineCell('D1', 'FLAG') +
      InlineCell('E1', 'DAY') + InlineCell('F1', 'STAMP') + InlineCell('G1', 'NOTE')) +
    RowOf(2, NumCell('A2', '1') + InlineCell('B2', 'Alpha') + NumCell('C2', '12.5') + BoolCell('D2', 1) +
      NumCell('E2', '44927', 1) + NumCell('F2', '44927.75', 2) + InlineCell('G2', 'one &amp; &lt;two&gt;')) +
    RowOf(3, NumCell('A3', ID_MAX) + InlineCell('B3', 'Caf&#233; &#8364;') + NumCell('C3', '0.001') +
      BoolCell('D3', 0) + NumCell('E3', '45000', 1) + NumCell('F3', '45000.5', 2)) +
    RowOf(4, NumCell('A4', '3') + InlineCell('B4', 'Gamma') + NumCell('C4', '-100') + BoolCell('D4', 1) +
      NumCell('E4', '45658', 1) + NumCell('F4', '45658.25', 2) + InlineCell('G4', 'three')) +
    RowOf(5, NumCell('A5', '4')));
end;

function MixedXml: string;
begin
  Result := SheetXml(
    RowOf(1, InlineCell('A1', 'K') + InlineCell('B1', 'V')) +
    RowOf(2, NumCell('A2', '1') + NumCell('B2', '7')) +
    RowOf(3, NumCell('A3', '2') + InlineCell('B3', 'seven')) +
    RowOf(4, NumCell('A4', '3') + NumCell('B4', '7.5')));
end;

function EmptyXml: string;
begin
  Result := SheetXml(RowOf(1, InlineCell('A1', 'ID') + InlineCell('B1', 'NAME')));
end;

{ the BIG sheet goes through a temp file: pRows rows never sit in memory at once }
procedure WriteBigSheet(const pFileName: string; pRows: Int64);
var
  VWriter: TStreamWriter;
begin
  VWriter := TStreamWriter.Create(pFileName, False, TEncoding.UTF8);
  try
    VWriter.Write(XML_HEAD + '<worksheet xmlns="' + NS_MAIN + '"><sheetData>');
    VWriter.Write(RowOf(1, InlineCell('A1', 'ID') + InlineCell('B1', 'PAD')));
    for var i := 1 to pRows do
      VWriter.Write(RowOf(Integer(i) + 1, NumCell('A' + IntToStr(i + 1), IntToStr(i)) +
        InlineCell('B' + IntToStr(i + 1), 'row' + IntToStr(i))));
    VWriter.Write('</sheetData></worksheet>');
  finally
    VWriter.Free;
  end;
end;

function Rel(const pId, pType, pTarget: string): string;
begin
  Result := '<Relationship Id="' + pId + '" Type="' + REL_BASE + pType + '" Target="' + pTarget + '"/>';
end;

procedure WriteWorkbook(const pFile: string; pBigRows: Int64);
var
  VZip: TXlsxZipWriter;
  VBigTmp, VBook, VRels, VTypes: string;
  VCount: Integer;
  VStream: TFileStream;
begin
  VCount := if pBigRows > 0 then Length(SHEET_NAMES) else Length(SHEET_NAMES) - 1;
  VBook := XML_HEAD + '<workbook xmlns="' + NS_MAIN + '" xmlns:r="' + NS_REL + '"><sheets>';
  VRels := XML_HEAD + '<Relationships xmlns="' + NS_PKG + '">';
  VTypes := '';
  for var i := 0 to VCount - 1 do
  begin
    VBook := VBook + Format('<sheet name="%s" sheetId="%d" r:id="rId%d"/>', [SHEET_NAMES[i], i + 1, i + 1]); // dl:ok concat-in-loop@f2e5 -- REVIEWED 2026-12-21 D03: fixture XML of a few hundred bytes, built once per run
    VRels := VRels + Rel('rId' + IntToStr(i + 1), 'worksheet', Format('worksheets/sheet%d.xml', [i + 1])); // dl:ok concat-in-loop@40c9 -- REVIEWED 2026-12-21 D03: fixture XML of a few hundred bytes, built once per run
    VTypes := VTypes + Format('<Override PartName="/xl/worksheets/sheet%d.xml" ContentType="%s"/>', [i + 1, SHEET_TYPE]); // dl:ok concat-in-loop@e6b9 -- REVIEWED 2026-12-21 D03: fixture XML of a few hundred bytes, built once per run
  end;
  VBook := VBook + '</sheets></workbook>';
  VRels := VRels + Rel('rId90', 'styles', 'styles.xml') + '</Relationships>';
  VBigTmp := pFile + '.big.tmp';
  VZip := TXlsxZipWriter.Create(pFile);
  try
    VZip.AddText('[Content_Types].xml', XML_HEAD + '<Types xmlns="http://schemas.openxmlformats.org/package/2006/' +
      'content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>' +
      '<Default Extension="xml" ContentType="application/xml"/>' + VTypes + '<Override PartName="/xl/workbook.xml" ' +
      'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/></Types>');
    VZip.AddText('_rels/.rels', XML_HEAD + '<Relationships xmlns="' + NS_PKG + '">' + Rel('rId1', 'officeDocument',
      'xl/workbook.xml') + '</Relationships>');
    VZip.AddText('xl/workbook.xml', VBook);
    VZip.AddText('xl/_rels/workbook.xml.rels', VRels);
    VZip.AddText('xl/styles.xml', STYLES);
    VZip.AddText('xl/worksheets/sheet1.xml', AllTypesXml);
    VZip.AddText('xl/worksheets/sheet2.xml', MixedXml);
    VZip.AddText('xl/worksheets/sheet3.xml', EmptyXml);
    if pBigRows > 0 then
    begin
      WriteBigSheet(VBigTmp, pBigRows);
      VStream := TFileStream.Create(VBigTmp, fmOpenRead or fmShareDenyWrite);
      try
        VZip.AddStream('xl/worksheets/sheet4.xml', VStream, True);
      finally
        VStream.Free;
      end;
    end;
  finally
    VZip.Free;
  end;
  TFile.Delete(VBigTmp);
end;

{ ---- TPmConfExcelFixture ---- }

constructor TPmConfExcelFixture.Create(pBigRows: Int64);
begin
  inherited Create;
  FKind := 'excel';
  FBigRows := if pBigRows > XLS_BIG_MAX then XLS_BIG_MAX else pBigRows;
  FTables := [
    SheetSpec('ALLTYPES', [Col('ID', pwI64), Col('NAME', pwText), Col('AMOUNT', pwDec), Col('FLAG', pwBool),
      Col('DAY', pwDate), Col('STAMP', pwTs), Col('NOTE', pwText)], 4, AllTypesValue, True),
    SheetSpec('MIXED', [Col('K', pwI64), Col('V', pwText)], 3, MixedValue, True),
    SheetSpec('EMPTY', [Col('ID', pwText), Col('NAME', pwText)], 0, NoRows, True)];
  KeyedTable := 'ALLTYPES';
  NoKeyTable := 'ALLTYPES';
  EmptyTable := 'EMPTY';
  UnsupportedTable := '';
  BlobTable := '';
  BigTable := '';
  if FBigRows > 0 then
  begin
    FTables := FTables + [SheetSpec('BIG', [Col('ID', pwI64), Col('PAD', pwText)], FBigRows, BigValue, False)];
    BigTable := 'BIG';
  end;
end;

procedure TPmConfExcelFixture.Prepare(const pDir: string);
begin
  TDirectory.CreateDirectory(pDir);
  FFile := TPath.Combine(pDir, WORKBOOK_NAME);
  WriteWorkbook(FFile, FBigRows);
end;

function TPmConfExcelFixture.ConnOn(const pFile: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('file', pFile);
end;

function TPmConfExcelFixture.ReadConn: TJSONObject;
begin
  Result := ConnOn(FFile);
end;

function TPmConfExcelFixture.WriteConn(const pDir: string): TJSONObject;
begin
  Result := ConnOn(TPath.Combine(pDir, WORKBOOK_NAME));
end;

function TPmConfExcelFixture.ReadBackConn(const pDir: string): TJSONObject;
begin
  Result := ConnOn(TPath.Combine(pDir, WORKBOOK_NAME));
end;

function TPmConfExcelFixture.BadOpenConn(const pPath: string): TJSONObject;
begin
  Result := ConnOn(TPath.Combine(pPath, WORKBOOK_NAME));
end;

function TPmConfExcelFixture.SampleColumns: TArray<TPipeModColumn>;
begin
  Result := [Col('ID', pwI64), Col('T', pwText), Col('D', pwDec), Col('G', pwBool), Col('S', pwTs), Col('Y', pwDate),
    Col('M', pwText)];
end;

function TPmConfExcelFixture.SampleRows: TArray<TPipeModRow>;
begin
  Result := nil;
  for var r := 1 to SAMPLE_ROWS do
    Result := Result + [[TPipeModValue.OfInt(r), if r = SAMPLE_NULL_ROW then TPipeModValue.Null else
      TPipeModValue.OfText('t' + IntToStr(r) + #$00FC), TPipeModValue.OfText(IntToStr(r) + '.5'), TPipeModValue.OfBool(
      Odd(r)), Stamp(SAMPLE_YEAR, 1, r, r), TPipeModValue.OfStamp(PmDaysOf(EncodeDate(SAMPLE_YEAR, r, 1)), 0),
      TPipeModValue.OfText('m' + IntToStr(r) + #10'x')]];
end;

function TPmConfExcelFixture.NoKeyColumns: TArray<TPipeModColumn>;
begin
  Result := [Col('A', pwI64), Col('B', pwText)];
end;

function TPmConfExcelFixture.ExpectedImportWarnings: TArray<string>;
begin
  Result := [W_PRECISION_TEXT];
end;

function TPmConfExcelFixture.CliTables: TArray<string>;
begin
  Result := inherited CliTables + ['MIXED'];
end;

function TPmConfExcelFixture.ImportChangesTypes(const pTable: string): Boolean;
begin
  Result := pTable = KeyedTable;
end;

function TPmConfExcelFixture.FixtureFiles: TArray<string>;
begin
  Result := if FFile = '' then nil else [FFile];
end;

end.
