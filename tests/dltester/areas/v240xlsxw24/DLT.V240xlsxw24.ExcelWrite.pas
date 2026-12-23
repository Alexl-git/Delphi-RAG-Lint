unit DLT.V240xlsxw24.ExcelWrite;

/// <summary>2.4 row XLSXW24: Excel write -- the writer core (DRagLint.PipeMod.XlsxWriter), the write-new target
/// (DRagLint.PipeMod.XlsxTarget) and the excel driver's write caps, against spec
/// 2026-12-22-field-import-excel-write-design.md section 6 and host cases X1-X10 at module level.</summary>
/// <remarks>Every workbook is read back through the D02 reader (TXlsxWorkbook) with conn "types" = the written wire
/// types, and the rows go through PmCsvFieldOf + TPipeModCsvWriter -- the bytes the CSV module writes for the same
/// rows -- so "read back = written" is a byte comparison of two CSV texts. Expected values are literals of the test.
/// Category v240xlsxw24.</remarks>

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  DUnitX.TestFramework,
  DRagLint.PipeMod.Protocol,
  DRagLint.PipeMod.Wire;

type
  /// <summary>Excel write (spec section 6).</summary>
  [TestFixture]
  [Category('v240xlsxw24')]
  TDLV240xlsxw24ExcelWrite = class
  private
    FWarnings: TStringList;
    class function NewBook(const pName: string): string; static;
    function WriteBook(const pFile, pJobId: string; const pTables: TArray<string>;
      const pColumns: TArray<TArray<TPipeModColumn>>; const pRows: TArray<TArray<TPipeModRow>>;
      pBatchRows: Integer): string;
    function Warned(const pCode: string): Integer;
  public
    /// <summary>Creates the warning list.</summary>
    [Setup] procedure Setup;
    /// <summary>Frees the warning list.</summary>
    [TearDown] procedure TearDown;
    /// <summary>X1: the golden rows (every writable wire type, NULLs) read back through the D02 reader are byte-equal
    /// to the CSV of the same rows; the package has no sharedStrings part and the reader opens it.</summary>
    [Test] procedure GoldenRowsReadBackEqualCsv;
    /// <summary>X2: the same rows into two new folders (and with another batch size) give byte-identical workbooks,
    /// every ZIP entry stamped 1980-01-01 00:00; positive control: one changed value changes the bytes.</summary>
    [Test] procedure SameRowsSameBytes;
    /// <summary>X3 (CONTROL of the plan row): texts =1+1, +A1, -2, @SUM(A1) are inline-string cells, no f element in
    /// any entry, read back as the same text; positive control: the scan finds the formulas of the D02 fixture
    /// types.xlsx.</summary>
    [Test] procedure FormulaLookingTextIsString;
    /// <summary>X4: i64 2^53 + 1 and a 20-digit dec are written as text with W_PRECISION_TEXT and read back as the
    /// same text; control: 2^53 and a 15-digit dec stay numbers.</summary>
    [Test] procedure PrecisionLossIsText;
    /// <summary>X5: 1899-12-31 (ISO text + W_DATE_AS_TEXT), 1900-02-28 (serial 59), 1900-03-01 (61), 9999-12-31
    /// (2958465), time 23:59:59.9999 -- serials as literals, read back equal.</summary>
    [Test] procedure DateSerialsAndRange;
    /// <summary>X6: a literal _x0041_, U+0001, CR LF, &amp;&lt;&gt; and edge spaces read back equal; the escape of
    /// _x0041_ is _x005F_x0041_.</summary>
    [Test] procedure EscapesRoundTrip;
    /// <summary>X7: a write interrupted after three acknowledged batches (plus an uncommitted fourth and stray bytes
    /// in the part) resumes in a new session of the same job and finishes sha256-equal to an uninterrupted run;
    /// control: another job id is refused.</summary>
    [Test] procedure ResumeAfterKillIsShaEqual;
    /// <summary>X8: a blob column is E_TYPE_UNSUPPORTED at write-begin and nothing is written for it.</summary>
    [Test] procedure BlobColumnIsRefused;
    /// <summary>X9: a folder holding a file of someone else is E_TARGET_NOT_JOB_OWNED and stays untouched; control: an
    /// empty folder is claimed.</summary>
    [Test] procedure ForeignFolderIsRefused;
    /// <summary>X10: data row 1 048 576 is E_LIMIT; the rows before it and an earlier table stay complete in the
    /// finished workbook.</summary>
    [Test] procedure RowLimitIsELimit;
    /// <summary>6.3: forbidden characters, the 31-character cut, Sheet&lt;N&gt;, History and repeats get ~2 / ~3;
    /// W_SHEET_RENAMED names both.</summary>
    [Test] procedure SheetNamesFollowTheRules;
    /// <summary>The excel module now lists write-new, truncate and finish beside read and count-exact.</summary>
    [Test] procedure CapsIncludeWriteNewAndFinish;
    /// <summary>Cap field-meta, slice 1: label = column name, table label = sheet, source = file!sheet; a text column
    /// gets max_chars / scanned_rows over the whole sheet (also past infer_rows); a number column states neither.
    /// </summary>
    [Test] procedure FieldMetaMeasuresTextColumns;
  end;

implementation

uses
  System.IOUtils,
  System.Zip,
  System.Hash,
  System.Generics.Collections,
  DRagLint.PipeMod.Driver,
  DRagLint.PipeMod.CsvText,
  DRagLint.PipeMod.XlsxReader,
  DRagLint.PipeMod.XlsxNames,
  DRagLint.PipeMod.XlsxWriter,
  DRagLint.PipeMod.XlsxTarget,
  PipeMod.Excel.Driver,
  DLT.Paths,
  DLT.Temp;

const
  AREA = 'v240xlsxw24';
  JOB = 'job-v240xlsxw24';
  GOLDEN = 'GOLDEN';
  { 2026-12-22 and 1900 dates as wire days (days since 0001-01-01) are computed from TDateTime literals below }
  UNITS_PER_SECOND = 10000;
  SECONDS_PER_DAY = 86400;

function Col(const pName: string; pWire: TPipeModWireType; pSize: Integer = 0): TPipeModColumn;
begin
  Result := Default(TPipeModColumn);
  Result.Name := pName;
  Result.Wire := pWire;
  Result.Size := pSize;
  Result.Nullable := True;
end;

function DaysOf(pYear, pMonth, pDay: Word): Int32;
begin
  Result := PmDaysOf(EncodeDate(pYear, pMonth, pDay));
end;

function UnitsOf(pHour, pMinute, pSecond: Cardinal; pUnits: Cardinal = 0): Cardinal;
begin
  Result := ((pHour * 60 + pMinute) * 60 + pSecond) * UNITS_PER_SECOND + pUnits;
end;

function Txt(const pText: string): TPipeModValue;
begin
  Result := TPipeModValue.OfText(pText);
end;

function GoldenColumns: TArray<TPipeModColumn>;
begin
  Result := [Col('ID', pwI32), Col('FLAG', pwBool), Col('SMALL', pwI16), Col('BIG', pwI64), Col('F64', pwF64),
    Col('F32', pwF32), Col('AMOUNT', pwDec), Col('DAY', pwDate), Col('AT', pwTime), Col('STAMP', pwTs),
    Col('ZONED', pwTsTz), Col('NAME', pwText, 20), Col('NOTE', pwMemo)];
end;

function GoldenRows: TArray<TPipeModRow>;
var
  VDay: Int32;
begin
  VDay := DaysOf(2026, 12, 22);  // dl:ok large-magic-number@11d1 -- REVIEWED 2026-12-22 v240 XLSXW24: fixture literal -- the expected value IS the literal (spec section 7)
  Result := [
    [TPipeModValue.OfInt(1), TPipeModValue.OfBool(True), TPipeModValue.OfInt(-32768), TPipeModValue.OfInt(1234567890123),  // dl:ok large-magic-number@34b9, unreadable-literal@34b9 -- REVIEWED 2026-12-22 v240 XLSXW24: fixture literal -- the expected value IS the literal (spec section 7)
     TPipeModValue.OfFloat(0.1), TPipeModValue.OfFloat(Single(0.1)), Txt('12.50'), TPipeModValue.OfStamp(VDay, 0),
     TPipeModValue.OfStamp(0, UnitsOf(8, 30, 0)), TPipeModValue.OfStamp(VDay, UnitsOf(23, 59, 59, 9999)),  // dl:ok large-magic-number@87b3 -- REVIEWED 2026-12-22 v240 XLSXW24: fixture literal -- the expected value IS the literal (spec section 7)
     TPipeModValue.OfStamp(VDay, UnitsOf(12, 0, 0), 'Europe/Berlin'), Txt('alpha'), Txt('line 1' + #10 + 'line 2')],
    [TPipeModValue.OfInt(2), TPipeModValue.OfBool(False), TPipeModValue.Null, TPipeModValue.OfInt(-7),
     TPipeModValue.OfFloat(-1.5E300), TPipeModValue.OfFloat(Single(3.25)), Txt('-0.001'),
     TPipeModValue.OfStamp(DaysOf(1900, 3, 1), 0), TPipeModValue.OfStamp(0, 0),  // dl:ok large-magic-number@ae69 -- REVIEWED 2026-12-22 v240 XLSXW24: fixture literal -- the expected value IS the literal (spec section 7)
     TPipeModValue.OfStamp(DaysOf(1999, 1, 1), 0), TPipeModValue.Null, Txt('beta "quoted", comma'),  // dl:ok large-magic-number@e4db -- REVIEWED 2026-12-22 v240 XLSXW24: fixture literal -- the expected value IS the literal (spec section 7)
     TPipeModValue.Null],
    [TPipeModValue.OfInt(3), TPipeModValue.Null, TPipeModValue.OfInt(32767), TPipeModValue.Null, TPipeModValue.Null,  // dl:ok large-magic-number@67f1 -- REVIEWED 2026-12-22 v240 XLSXW24: fixture literal -- the expected value IS the literal (spec section 7)
     TPipeModValue.Null, TPipeModValue.Null, TPipeModValue.Null, TPipeModValue.Null, TPipeModValue.Null,
     TPipeModValue.Null, Txt(#$00FC'ml'#$00E4'ut ' + #$4E2D), TPipeModValue.OfText('memo')],
    [TPipeModValue.OfInt(4), TPipeModValue.OfBool(True), TPipeModValue.OfInt(0), TPipeModValue.OfInt(9007199254740992),  // dl:ok large-magic-number@ece5, unreadable-literal@ece5 -- REVIEWED 2026-12-22 v240 XLSXW24: fixture literal -- the expected value IS the literal (spec section 7)
     TPipeModValue.OfFloat(123456.789), TPipeModValue.OfFloat(Single(-0.5)), Txt('99999999999999'),
     TPipeModValue.OfStamp(DaysOf(1900, 1, 1), 0), TPipeModValue.OfStamp(0, UnitsOf(23, 59, 59, 9999)),  // dl:ok large-magic-number@e356 -- REVIEWED 2026-12-22 v240 XLSXW24: fixture literal -- the expected value IS the literal (spec section 7)
     TPipeModValue.OfStamp(DaysOf(1900, 3, 1), UnitsOf(0, 0, 1)), TPipeModValue.OfStamp(VDay, 1, '+02:00'),  // dl:ok large-magic-number@d7b1 -- REVIEWED 2026-12-22 v240 XLSXW24: fixture literal -- the expected value IS the literal (spec section 7)
     Txt('=1+1'), Txt('tab'#9'end')]];
end;

{ the reader's "types" name of a written wire type }
function ReaderType(pWire: TPipeModWireType): string;
begin
  case pWire of
    pwBool:
      Result := 'bool';
    pwI16, pwI32, pwI64:
      Result := 'i64';
    pwF32, pwF64, pwDec:
      Result := 'dec';
    pwDate:
      Result := 'date';
    pwTime:
      Result := 'time';
    pwTs:
      Result := 'ts';
  else
    Result := 'text';
  end;
end;

{ The CSV the CSV module writes for these rows (header + PmCsvFieldOf per value). }
function CsvOf(const pColumns: TArray<TPipeModColumn>; const pRows: TArray<TPipeModRow>): string;
var
  VStream: TBytesStream;
  VWriter: TPipeModCsvWriter;
  VNames: TArray<string>;
  VFields: TArray<TPipeModCsvField>;
begin
  VStream := TBytesStream.Create;
  try
    VWriter := TPipeModCsvWriter.Create(VStream, False);
    try
      VNames := nil;
      for var VColumn in pColumns do
        VNames := VNames + [VColumn.Name];
      VWriter.WriteHeader(VNames);
      SetLength(VFields, Length(pColumns));
      for var VRow in pRows do
      begin
        for var i := 0 to High(pColumns) do
          VFields[i] := PmCsvFieldOf(pColumns[i], VRow[i]);
        VWriter.WriteRecord(VFields);
      end;
      VWriter.Flush;
    finally
      VWriter.Free;
    end;
    Result := TEncoding.UTF8.GetString(VStream.Bytes, 0, VStream.Size);
  finally
    VStream.Free;
  end;
end;

{ Reads a sheet back through the D02 reader with types = the written wire types (pTextColumns forces text) and
  returns its CSV; the columns are the written ones, so a value equal on the wire prints the same text. }
function ReadBackCsv(const pFile, pSheet: string; const pColumns: TArray<TPipeModColumn>;
  const pTextColumns: TArray<string> = nil): string;
var
  VConn, VTypes: TJSONObject;
  VBook: TXlsxWorkbook;
  VReader: TXlsxSheetReader;
  VRow: TPipeModRow;
  VRows: TArray<TPipeModRow>;
  VColumns, VReadColumns: TArray<TPipeModColumn>;
  VForced: Boolean;
begin
  VConn := TJSONObject.Create;
  try
    VConn.AddPair('file', pFile);
    VTypes := TJSONObject.Create;
    VConn.AddPair('types', VTypes);
    VColumns := pColumns;
    for var i := 0 to High(VColumns) do
    begin
      VForced := False;
      for var VName in pTextColumns do
        VForced := VForced or SameText(VName, VColumns[i].Name);
      if VForced then
        VColumns[i].Wire := pwText;
      VTypes.AddPair(VColumns[i].Name, ReaderType(VColumns[i].Wire));
    end;
    VBook := TXlsxWorkbook.Create(pFile, TXlsxOptions.OfConn(VConn, ''), nil);
    try
      VReader := VBook.OpenSheet(pSheet);
      try
        VRows := nil;
        while VReader.Next(VRow) do
          VRows := VRows + [Copy(VRow)];
        VReadColumns := VReader.Columns;
        Assert.AreEqual(Length(VColumns), Length(VReadColumns), 'read-back column count');
      finally
        VReader.Free;
      end;
    finally
      VBook.Free;
    end;
  finally
    VConn.Free;
  end;
  { the rows print through the READER's columns (i64 / dec / text ...): a value equal on the wire prints the text the
    CSV module prints for the written value }
  Result := CsvOf(VReadColumns, VRows);
end;

function EntryTexts(const pFile: string): TDictionary<string, string>;
var
  VZip: TZipFile;
  VBytes: TBytes;
begin
  Result := TDictionary<string, string>.Create;
  VZip := TZipFile.Create;
  try
    VZip.Open(pFile, zmRead);
    for var i := 0 to VZip.FileCount - 1 do
    begin
      VZip.Read(i, VBytes);
      Result.Add(VZip.FileNames[i], TEncoding.UTF8.GetString(VBytes));
    end;
  finally
    VZip.Free;
  end;
end;

function SheetXml(const pFile: string; pIndex: Integer = 1): string;
var
  VTexts: TDictionary<string, string>;
begin
  VTexts := EntryTexts(pFile);
  try
    if not VTexts.TryGetValue('xl/worksheets/sheet' + IntToStr(pIndex) + '.xml', Result) then
      Result := '';
  finally
    VTexts.Free;
  end;
end;

function RaisedCode(const pProc: TProc): string;
begin
  Result := '';
  try
    pProc();
  except
    on E: EPipeModError do
      Result := E.Code;
  end;
end;

{ ---- fixture ---- }

procedure TDLV240xlsxw24ExcelWrite.Setup;
begin
  FWarnings := TStringList.Create;
end;

procedure TDLV240xlsxw24ExcelWrite.TearDown;
begin
  FWarnings.Free;
end;

class function TDLV240xlsxw24ExcelWrite.NewBook(const pName: string): string;
begin
  Result := TPath.Combine(TPath.Combine(TDLTemp.NewTestDir(AREA, pName), 'out'), 'out.xlsx');
end;

function TDLV240xlsxw24ExcelWrite.Warned(const pCode: string): Integer;
begin
  Result := 0;
  for var VLine in FWarnings do
    if VLine.StartsWith(pCode + ' ') then
      Inc(Result);
end;

function TDLV240xlsxw24ExcelWrite.WriteBook(const pFile, pJobId: string; const pTables: TArray<string>;
  const pColumns: TArray<TArray<TPipeModColumn>>; const pRows: TArray<TArray<TPipeModRow>>;
  pBatchRows: Integer): string;
var
  VTarget: TXlsxWriteTarget;
  VWarnings: TStringList;
  VPending: Integer;
begin
  VWarnings := FWarnings;
  VTarget := TXlsxWriteTarget.Create(pFile, pJobId, True,
    procedure(const pCode, pMsg, pTable, pColumn: string)
    begin
      VWarnings.Add(pCode + ' ' + pMsg);
    end);
  try
    if (Length(pColumns) <> Length(pTables)) or (Length(pRows) <> Length(pTables)) then
      raise EArgumentException.Create('WriteBook: one column list and one row list per table');
    for var t := 0 to High(pTables) do
    begin
      VTarget.BeginSheet(pTables[t], pColumns[t]);
      VPending := 0;
      for var VRow in pRows[t] do
      begin
        VTarget.AddRow(VRow);
        Inc(VPending);
        if VPending >= pBatchRows then
        begin
          VTarget.Commit;
          VPending := 0;
        end;
      end;
      VTarget.Commit;
      VTarget.EndSheet;
    end;
    Result := VTarget.Finish.Sha256;
  finally
    VTarget.Free;
  end;
end;

{ ---- tests ---- }

procedure TDLV240xlsxw24ExcelWrite.GoldenRowsReadBackEqualCsv;
var
  VFile, VSha: string;
  VTexts: TDictionary<string, string>;
begin
  VFile := NewBook('x1');
  VSha := WriteBook(VFile, JOB, [GOLDEN], [GoldenColumns], [GoldenRows], 2);
  Assert.AreEqual(LowerCase(THashSHA2.GetHashStringFromFile(VFile)), VSha, 'finished.sha256 = sha256 of the file');
  Assert.AreEqual(CsvOf(GoldenColumns, GoldenRows), ReadBackCsv(VFile, GOLDEN, GoldenColumns),
    'read back through the D02 reader = the CSV of the written rows');
  VTexts := EntryTexts(VFile);
  try
    Assert.IsFalse(VTexts.ContainsKey('xl/sharedStrings.xml'), 'no sharedStrings part (all text is inlineStr)');
    Assert.IsFalse(VTexts.ContainsKey('docProps/core.xml'), 'no docProps (it would carry a time)');
    Assert.AreEqual(Integer(6), Integer(VTexts.Count), 'six entries: content types, two rels, workbook, styles, one sheet');
  finally
    VTexts.Free;
  end;
  Assert.AreEqual(1, Warned(W_TZ_AS_TEXT), 'the zoned column warns once: ' + FWarnings.Text);
end;

procedure TDLV240xlsxw24ExcelWrite.SameRowsSameBytes;
var
  VA, VB, VC, VD, VFileA: string;
  VRows: TArray<TPipeModRow>;
  VBytes: TBytes;
begin
  VFileA := NewBook('x2a');
  VA := WriteBook(VFileA, JOB, [GOLDEN], [GoldenColumns], [GoldenRows], 2);
  VB := WriteBook(NewBook('x2b'), JOB + '-other', [GOLDEN], [GoldenColumns], [GoldenRows], 2);
  VC := WriteBook(NewBook('x2c'), JOB, [GOLDEN], [GoldenColumns], [GoldenRows], 1);
  Assert.AreEqual(VA, VB, 'two new folders, two job ids: the same bytes');
  Assert.AreEqual(VA, VC, 'another batch size: the same bytes');
  VRows := GoldenRows;
  VRows[0][0] := TPipeModValue.OfInt(100);
  VD := WriteBook(NewBook('x2d'), JOB, [GOLDEN], [GoldenColumns], [VRows], 2);
  Assert.AreNotEqual(VA, VD, 'positive control: one changed value changes the bytes');
  { local header of the first entry: time at offset 10, date at 12 (1980-01-01 = 0x0021) }
  VBytes := TFile.ReadAllBytes(VFileA);
  Assert.IsTrue(Length(VBytes) > 14, 'workbook bytes');
  Assert.AreEqual(Integer(0), Integer(VBytes[10] or (VBytes[11] shl 8)), 'DOS time 00:00:00');
  Assert.AreEqual(Integer($21), Integer(VBytes[12] or (VBytes[13] shl 8)), 'DOS date 1980-01-01');
end;

procedure TDLV240xlsxw24ExcelWrite.FormulaLookingTextIsString;
const
  TEXTS: array[0..3] of string = ('=1+1', '+A1', '-2', '@SUM(A1)');
var
  VFile, VXml: string;
  VColumns: TArray<TPipeModColumn>;
  VRows: TArray<TPipeModRow>;
  VTexts: TDictionary<string, string>;
  VFixture: string;
  VFound: Boolean;
begin
  VColumns := [Col('T', pwText)];
  VRows := nil;
  for var VText in TEXTS do
    VRows := VRows + [[Txt(VText)]];
  VFile := NewBook('x3');
  WriteBook(VFile, JOB, ['F'], [VColumns], [VRows], 10);
  VTexts := EntryTexts(VFile);
  try
    for var VPair in VTexts do
      Assert.IsFalse(VPair.Value.Contains('<f>') or VPair.Value.Contains('<f '), 'no f element in ' + VPair.Key);
  finally
    VTexts.Free;
  end;
  VXml := SheetXml(VFile);
  for var i := 0 to High(TEXTS) do
    Assert.IsTrue(VXml.Contains(Format('<c r="A%d" t="inlineStr"><is><t xml:space="preserve">%s</t></is></c>',
      [i + 2, TEXTS[i]])), TEXTS[i] + ' is an inline string: ' + VXml);
  Assert.AreEqual(CsvOf(VColumns, VRows), ReadBackCsv(VFile, 'F', VColumns), 'read back as the same text');
  { positive control: the scan sees the formulas of the D02 fixture }
  VFixture := TDLPaths.Repo('tests\pipemod\fixtures\excel\types.xlsx');
  VTexts := EntryTexts(VFixture);
  try
    VFound := False;
    for var VPair in VTexts do
      VFound := VFound or VPair.Value.Contains('<f>') or VPair.Value.Contains('<f ');
    Assert.IsTrue(VFound, 'control: the scan finds formulas in types.xlsx');
  finally
    VTexts.Free;
  end;
end;

procedure TDLV240xlsxw24ExcelWrite.PrecisionLossIsText;
var
  VFile, VXml: string;
  VColumns: TArray<TPipeModColumn>;
  VRows: TArray<TPipeModRow>;
begin
  VColumns := [Col('I', pwI64), Col('D', pwDec)];
  VRows := [[TPipeModValue.OfInt(9007199254740993), Txt('12345678901234567890')],  // dl:ok large-magic-number@33f6, unreadable-literal@33f6 -- REVIEWED 2026-12-22 v240 XLSXW24: fixture literal -- the expected value IS the literal (spec section 7)
    [TPipeModValue.OfInt(9007199254740992), Txt('123456789012345')]];  // dl:ok large-magic-number@d821, unreadable-literal@d821 -- REVIEWED 2026-12-22 v240 XLSXW24: fixture literal -- the expected value IS the literal (spec section 7)
  VFile := NewBook('x4');
  WriteBook(VFile, JOB, ['P'], [VColumns], [VRows], 10);
  VXml := SheetXml(VFile);
  Assert.IsTrue(VXml.Contains('<c r="A2" t="inlineStr"><is><t xml:space="preserve">9007199254740993</t>'), VXml);
  Assert.IsTrue(VXml.Contains('<c r="B2" t="inlineStr"><is><t xml:space="preserve">12345678901234567890</t>'), VXml);
  Assert.IsTrue(VXml.Contains('<c r="A3"><v>9007199254740992</v></c>'), 'control: 2^53 is a number: ' + VXml);
  Assert.IsTrue(VXml.Contains('<c r="B3"><v>123456789012345</v></c>'), 'control: 15 digits are a number: ' + VXml);
  Assert.AreEqual(2, Warned(W_PRECISION_TEXT), 'one W_PRECISION_TEXT per column: ' + FWarnings.Text);
  Assert.AreEqual(CsvOf(VColumns, VRows), ReadBackCsv(VFile, 'P', VColumns, ['I', 'D']),
    'read back as the same text');
end;

procedure TDLV240xlsxw24ExcelWrite.DateSerialsAndRange;
var
  VFile, VXml: string;
  VColumns: TArray<TPipeModColumn>;
  VRows: TArray<TPipeModRow>;
begin
  VColumns := [Col('D', pwDate), Col('T', pwTime)];
  VRows := [[TPipeModValue.OfStamp(DaysOf(1899, 12, 31), 0), TPipeModValue.OfStamp(0, UnitsOf(23, 59, 59, 9999))],  // dl:ok large-magic-number@27ea -- REVIEWED 2026-12-22 v240 XLSXW24: fixture literal -- the expected value IS the literal (spec section 7)
    [TPipeModValue.OfStamp(DaysOf(1900, 2, 28), 0), TPipeModValue.OfStamp(0, 1)],  // dl:ok large-magic-number@4b75 -- REVIEWED 2026-12-22 v240 XLSXW24: fixture literal -- the expected value IS the literal (spec section 7)
    [TPipeModValue.OfStamp(DaysOf(1900, 3, 1), 0), TPipeModValue.OfStamp(0, UnitsOf(12, 0, 0))],  // dl:ok large-magic-number@94db -- REVIEWED 2026-12-22 v240 XLSXW24: fixture literal -- the expected value IS the literal (spec section 7)
    [TPipeModValue.OfStamp(DaysOf(9999, 12, 31), 0), TPipeModValue.OfStamp(0, 0)]];  // dl:ok large-magic-number@ba41 -- REVIEWED 2026-12-22 v240 XLSXW24: fixture literal -- the expected value IS the literal (spec section 7)
  VFile := NewBook('x5');
  WriteBook(VFile, JOB, ['DT'], [VColumns], [VRows], 10);
  VXml := SheetXml(VFile);
  Assert.IsTrue(VXml.Contains('<c r="A2" t="inlineStr"><is><t xml:space="preserve">1899-12-31</t>'), VXml);
  Assert.IsTrue(VXml.Contains('<c r="A3" s="2"><v>59</v></c>'), '1900-02-28 = 59: ' + VXml);
  Assert.IsTrue(VXml.Contains('<c r="A4" s="2"><v>61</v></c>'), '1900-03-01 = 61: ' + VXml);
  Assert.IsTrue(VXml.Contains('<c r="A5" s="2"><v>2958465</v></c>'), '9999-12-31 = 2958465: ' + VXml);
  Assert.IsTrue(VXml.Contains('<c r="B4" s="4"><v>0.5</v></c>'), '12:00 = 0.5: ' + VXml);
  Assert.AreEqual(1, Warned(W_DATE_AS_TEXT), FWarnings.Text);
  { D read as text: the ISO text cell and the serial cells (shown yyyy-mm-dd) print what a date column prints }
  Assert.AreEqual(CsvOf(VColumns, VRows), ReadBackCsv(VFile, 'DT', VColumns, ['D']), 'read back equal');
end;

procedure TDLV240xlsxw24ExcelWrite.EscapesRoundTrip;
var
  VFile: string;
  VColumns: TArray<TPipeModColumn>;
  VRows: TArray<TPipeModRow>;
begin
  Assert.AreEqual('_x005F_x0041_', XlsxEscapeText('_x0041_'));
  Assert.AreEqual('_x0001_', XlsxEscapeText(#1));
  Assert.AreEqual('a_x000D_' + #10 + 'b', XlsxEscapeText('a' + #13#10 + 'b'));
  Assert.AreEqual('_xZZ_ &amp;&lt;&gt;', XlsxEscapeText('_xZZ_ &<>'));
  VColumns := [Col('T', pwText)];
  VRows := [[Txt('_x0041_')], [Txt('a' + #1 + 'b')], [Txt('cr' + #13#10 + 'lf')], [Txt('&<>"''')],
    [Txt('  edge  ')], [Txt('_x005F_ and _x00')]];
  VFile := NewBook('x6');
  WriteBook(VFile, JOB, ['E'], [VColumns], [VRows], 10);
  Assert.AreEqual(CsvOf(VColumns, VRows), ReadBackCsv(VFile, 'E', VColumns), 'every text reads back equal');
end;

procedure TDLV240xlsxw24ExcelWrite.ResumeAfterKillIsShaEqual;
var
  VClean, VFile, VPart, VCode: string;
  VTarget: TXlsxWriteTarget;
  VRows: TArray<TPipeModRow>;
  VStream: TFileStream;
  VJunk: TBytes;
begin
  VRows := GoldenRows + GoldenRows;
  VClean := WriteBook(NewBook('x7clean'), JOB, [GOLDEN], [GoldenColumns], [VRows], 2);
  VFile := NewBook('x7');
  VTarget := TXlsxWriteTarget.Create(VFile, JOB, True, nil);
  try
    VTarget.BeginSheet(GOLDEN, GoldenColumns);
    for var i := 0 to 5 do
    begin
      VTarget.AddRow(VRows[i]);
      if i mod 2 = 1 then
        VTarget.Commit;
    end;
    VTarget.AddRow(VRows[6]); { batch 4: never acknowledged }
  finally
    VTarget.Free; { the kill: no EndSheet, no Finish }
  end;
  VPart := TPath.Combine(ExtractFileDir(VFile), '.dl-data-job\xlsx\sheet1.xml.part');
  VStream := TFileStream.Create(VPart, fmOpenReadWrite);
  try
    VStream.Seek(0, soEnd);
    VJunk := TEncoding.ASCII.GetBytes('<row r="99"><c r="A99"><v>1</v>');
    VStream.WriteBuffer(VJunk[0], Length(VJunk)); { bytes after the committed length (a crash mid-append) }
  finally
    VStream.Free;
  end;
  VCode := RaisedCode(
    procedure
    begin
      TXlsxWriteTarget.Create(VFile, JOB + '-other', False, nil).Free;
    end);
  Assert.AreEqual(E_TARGET_NOT_JOB_OWNED, VCode, 'control: another job is refused');
  VTarget := TXlsxWriteTarget.Create(VFile, JOB, False, nil);
  try
    Assert.AreEqual(Int64(6), VTarget.Rows(GOLDEN), 'the new session finds exactly the three acknowledged batches');
    VTarget.BeginSheet(GOLDEN, GoldenColumns);
    for var i := 6 to High(VRows) do
    begin
      VTarget.AddRow(VRows[i]);
      if i mod 2 = 1 then
        VTarget.Commit;
    end;
    VTarget.Commit;
    VTarget.EndSheet;
    Assert.AreEqual(VClean, VTarget.Finish.Sha256, 'resumed workbook = the uninterrupted one');
    Assert.AreEqual(VClean, VTarget.Finish.Sha256, 'a second finish gives the same bytes');
  finally
    VTarget.Free;
  end;
end;

procedure TDLV240xlsxw24ExcelWrite.BlobColumnIsRefused;
var
  VFile, VCode: string;
  VTarget: TXlsxWriteTarget;
begin
  VFile := NewBook('x8');
  VTarget := TXlsxWriteTarget.Create(VFile, JOB, True, nil);
  try
    VCode := RaisedCode(
      procedure
      begin
        VTarget.BeginSheet('B', [Col('ID', pwI32), Col('PIC', pwBlob)]);
      end);
    Assert.AreEqual(E_TYPE_UNSUPPORTED, VCode, 'a blob column');
    Assert.AreEqual(Integer(0), Integer(VTarget.Sheets.Count), 'no sheet was started');
    VCode := RaisedCode(
      procedure
      begin
        VTarget.BeginSheet('C', [Col('RAW', pwBytes)]);
      end);
    Assert.AreEqual(E_TYPE_UNSUPPORTED, VCode, 'a bytes column');
    Assert.IsFalse(TFile.Exists(TPath.Combine(ExtractFileDir(VFile), '.dl-data-job\xlsx\sheet1.xml.part')),
      'no part written');
  finally
    VTarget.Free;
  end;
end;

procedure TDLV240xlsxw24ExcelWrite.ForeignFolderIsRefused;
var
  VFile, VOther, VCode: string;
begin
  VFile := NewBook('x9');
  TDirectory.CreateDirectory(ExtractFileDir(VFile));
  VOther := TPath.Combine(ExtractFileDir(VFile), 'keep.txt');
  TFile.WriteAllText(VOther, 'someone else', TEncoding.ASCII);
  VCode := RaisedCode(
    procedure
    begin
      TXlsxWriteTarget.Create(VFile, JOB, False, nil).Free;
    end);
  Assert.AreEqual(E_TARGET_NOT_JOB_OWNED, VCode);
  Assert.AreEqual('someone else', TFile.ReadAllText(VOther, TEncoding.ASCII), 'the file is untouched');
  Assert.IsFalse(TDirectory.Exists(TPath.Combine(ExtractFileDir(VFile), '.dl-data-job')), 'nothing was created');
  VFile := NewBook('x9b');
  TDirectory.CreateDirectory(ExtractFileDir(VFile));
  TXlsxWriteTarget.Create(VFile, JOB, True, nil).Free;
  Assert.IsTrue(TFile.Exists(TPath.Combine(ExtractFileDir(VFile), '.dl-data-job\job.id')),
    'control: an empty folder is claimed');
end;

procedure TDLV240xlsxw24ExcelWrite.RowLimitIsELimit;
var
  VFile, VCode: string;
  VTarget: TXlsxWriteTarget;
  VRow: TPipeModRow;
  VBook: TXlsxWorkbook;
begin
  VFile := NewBook('x10');
  VTarget := TXlsxWriteTarget.Create(VFile, JOB, True, nil);
  try
    VTarget.BeginSheet('SMALL', [Col('V', pwI32)]);
    VTarget.AddRow([TPipeModValue.OfInt(1)]);
    VTarget.Commit;
    VTarget.EndSheet;
    VTarget.BeginSheet('HUGE', [Col('V', pwI32)]);
    SetLength(VRow, 1);
    for var i := 1 to XLSX_MAX_DATA_ROWS do
    begin
      VRow[0] := TPipeModValue.OfInt(i);
      VTarget.AddRow(VRow);
      if i mod 50000 = 0 then  // dl:ok large-magic-number@ea56 -- REVIEWED 2026-12-22 v240 XLSXW24: fixture literal -- the expected value IS the literal (spec section 7)
        VTarget.Commit;
    end;
    VTarget.Commit;
    VCode := RaisedCode(
      procedure
      begin
        VTarget.AddRow([TPipeModValue.OfInt(0)]);
      end);
    Assert.AreEqual(E_LIMIT, VCode, 'data row 1 048 576');
    VTarget.EndSheet;
    Assert.AreEqual(Int64(XLSX_MAX_DATA_ROWS), VTarget.Rows('HUGE'), 'every row before the limit is committed');
    VTarget.Finish;
  finally
    VTarget.Free;
  end;
  VBook := TXlsxWorkbook.Create(VFile, TXlsxOptions.Defaults, nil);
  try
    Assert.AreEqual(Int64(1), VBook.CountRows('SMALL'), 'the earlier table is complete');
    Assert.AreEqual(Int64(XLSX_MAX_DATA_ROWS), VBook.CountRows('HUGE'), 'the full sheet reads back');
  finally
    VBook.Free;
  end;
end;

procedure TDLV240xlsxw24ExcelWrite.SheetNamesFollowTheRules;
var
  VFile: string;
  VTarget: TXlsxWriteTarget;
begin
  Assert.AreEqual('a_b_c_d_e_f_g_h', XlsxSheetName('a[b]c:d*e?f/g\h', 1, nil));
  Assert.AreEqual(StringOfChar('x', 31), XlsxSheetName(StringOfChar('x', 40), 1, nil));  // dl:ok large-magic-number@fcc3 -- REVIEWED 2026-12-22 v240 XLSXW24: fixture literal -- the expected value IS the literal (spec section 7)
  Assert.AreEqual('Sheet3', XlsxSheetName('', 3, nil));
  Assert.AreEqual('history~2', XlsxSheetName('history', 1, nil));
  Assert.AreEqual('Data~2', XlsxSheetName('Data', 2, ['DATA']));
  Assert.AreEqual('Data~3', XlsxSheetName('Data', 3, ['DATA', 'Data~2']));
  Assert.AreEqual(StringOfChar('y', 29) + '~2', XlsxSheetName(StringOfChar('y', 35), 2, [StringOfChar('y', 31)]));  // dl:ok large-magic-number@1bc4 -- REVIEWED 2026-12-22 v240 XLSXW24: fixture literal -- the expected value IS the literal (spec section 7)
  Assert.AreEqual('Plain', XlsxSheetName('Plain', 1, ['Other']), 'control: a valid unique name is kept');
  VFile := NewBook('names');
  VTarget := TXlsxWriteTarget.Create(VFile, JOB, True,
    procedure(const pCode, pMsg, pTable, pColumn: string)
    begin
      FWarnings.Add(pCode + ' ' + pMsg);
    end);
  try
    VTarget.BeginSheet('a/b', [Col('V', pwI32)]);
    VTarget.EndSheet;
    VTarget.BeginSheet('Plain', [Col('V', pwI32)]);
    VTarget.EndSheet;
    Assert.AreEqual(1, Warned(W_SHEET_RENAMED), FWarnings.Text);
    Assert.IsTrue(FWarnings.Text.Contains('table=a/b sheet=a_b'), FWarnings.Text);
  finally
    VTarget.Free;
  end;
end;

type
  TNullContext = class(TInterfacedObject, IPipeModContext)
  public
    procedure Warning(const pCode, pMsg, pTable, pColumn: string);
    procedure Log(const pMsg: string);
    function Cancelled: Boolean;
  end;

procedure TNullContext.Warning(const pCode, pMsg, pTable, pColumn: string);
begin
  // a test context: warnings are not looked at here
end;

procedure TNullContext.Log(const pMsg: string);
begin
  // a test context: log lines are not looked at here
end;

function TNullContext.Cancelled: Boolean;
begin
  Result := False;
end;

procedure TDLV240xlsxw24ExcelWrite.CapsIncludeWriteNewAndFinish;
var
  VDriver: IPipeModDriver;
  VCaps: TArray<string>;
begin
  VDriver := ExcelDriverFactory()(TNullContext.Create);
  VCaps := VDriver.Caps;
  for var VCap in [PM_CAP_READ, PM_CAP_COUNT_EXACT, PM_CAP_WRITE_NEW, PM_CAP_TRUNCATE, PM_CAP_FINISH] do
    Assert.IsTrue(PmHasCap(VCaps, VCap), 'cap ' + VCap);
  Assert.IsTrue(Supports(VDriver, IPipeModFinisher), 'cap finish <=> IPipeModFinisher');
end;

procedure TDLV240xlsxw24ExcelWrite.FieldMetaMeasuresTextColumns;
var
  VFile: string;
  VRows: TArray<TPipeModRow>;
  VDriver: IPipeModDriver;
  VConn: TJSONObject;
  VMeta: TPipeModTableMeta;
begin
  VRows := nil;
  for var i := 1 to 300 do  // dl:ok large-magic-number@5475 -- REVIEWED 2026-12-22 v240 XLSXW24: fixture literal -- the expected value IS the literal (spec section 7)
    VRows := VRows + [[TPipeModValue.OfInt(i), Txt(StringOfChar('a', if i = 280 then 25 else i mod 7 + 1))]];  // dl:ok large-magic-number@2c4a -- REVIEWED 2026-12-22 v240 XLSXW24: fixture literal -- the expected value IS the literal (spec section 7)
  VRows[1][1] := TPipeModValue.Null;
  VFile := NewBook('meta');
  WriteBook(VFile, JOB, ['M'], [[Col('N', pwI64), Col('S', pwText)]], [VRows], 100);
  VDriver := ExcelDriverFactory()(TNullContext.Create);
  VConn := TJSONObject.Create;
  try
    VConn.AddPair('file', VFile);
    VConn.AddPair('infer_rows', TJSONNumber.Create(10));
    VDriver.Open(VConn, False, Default(TPipeModJob));
  finally
    VConn.Free;
  end;
  try
    VMeta := (VDriver as IPipeModFieldMeta).DescribeMeta('M');
  finally
    VDriver.Close;
  end;
  Assert.AreEqual('M', VMeta.TableLabel);
  Assert.AreEqual(VFile + '!M', VMeta.Source);
  Assert.AreEqual(Integer(2), Integer(Length(VMeta.Columns)));
  Assert.AreEqual('N', VMeta.Columns[0].SourceLabel);
  Assert.AreEqual('S', VMeta.Columns[1].SourceLabel);
  Assert.AreEqual(25, VMeta.Columns[1].MaxChars, 'the longest text is row 280, past infer_rows 10');  // dl:ok large-magic-number@15a9 -- REVIEWED 2026-12-22 v240 XLSXW24: fixture literal -- the expected value IS the literal (spec section 7)
  Assert.AreEqual(Int64(300), VMeta.Columns[1].ScannedRows);  // dl:ok large-magic-number@8a9c -- REVIEWED 2026-12-22 v240 XLSXW24: fixture literal -- the expected value IS the literal (spec section 7)
  Assert.AreEqual(-1, VMeta.Columns[0].MaxChars, 'a number column states no max_chars');
  Assert.AreEqual(Int64(-1), VMeta.Columns[0].ScannedRows);
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV240xlsxw24ExcelWrite);

end.
