unit XlsxReaderTests;

/// <summary>Excel reader core (SPEC-PIPEMOD 8.4, lane D02): the .xlsx reader against the generated fixture set
/// (tests\pipemod\fixtures\excel, PipeMod.XlsxFixture). Category v220d02.</summary>
/// <remarks>Every expected value is a literal here; the fixture generator is checked for determinism against the
/// committed set and its fixture.json. Each warning / refusal test has a positive control (the same check on a
/// case that must NOT warn / refuse, or the value right before the misfit). The spool test builds a 70 MiB
/// sharedStrings.xml at run time and bounds the process working-set growth, with the in-memory load as the control.
/// </remarks>

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  DUnitX.TestFramework,
  DRagLint.PipeMod.Protocol,
  DRagLint.PipeMod.Wire,
  DRagLint.PipeMod.XlsxReader;

type
  /// <summary>The .xlsx reader on the fixture set.</summary>
  [TestFixture]
  [Category('v220d02')]
  TXlsxReaderTests = class
  private
    FGenDir: string;
    FRepoDir: string;
    FWarnings: TList<string>;
    function Fx(const pName: string): string;
    function Book(const pName: string): TXlsxWorkbook; overload;
    function Book(const pName: string; const pOptions: TXlsxOptions): TXlsxWorkbook; overload;
    function ReadAll(pBook: TXlsxWorkbook; const pSheet: string; out pColumns: TArray<TPipeModColumn>)
      : TArray<TPipeModRow>;
    function WarningCount(const pCode: string; const pSheet: string = ''): Integer;
    function WarningText(const pCode: string): string;
    function ColumnIndex(const pColumns: TArray<TPipeModColumn>; const pName: string): Integer;
  public
    /// <summary>Generates the fixture set into a scratch folder once.</summary>
    [SetupFixture] procedure MakeFixtures;
    /// <summary>Frees the warning list.</summary>
    [TearDownFixture] procedure FreeFixtures;
    /// <summary>Clears the warnings before each test.</summary>
    [Setup] procedure ClearWarnings;
    /// <summary>A fresh generator run equals the committed files and their fixture.json SHA-256.</summary>
    [Test] procedure FixtureCommittedAndDeterministic;
    /// <summary>Worksheets in workbook order, the chart sheet left out, the hidden flag, the 1900 date system.</summary>
    [Test] procedure SheetList;
    /// <summary>Every row of the 8.4 inference table on sheet Types.</summary>
    [Test] procedure InferenceTable;
    /// <summary>The delivered values of sheet Types, row by row.</summary>
    [Test] procedure TypedValues;
    /// <summary>A mixed column is text + W_MIXED_COLUMN naming the counts; pure columns do not warn.</summary>
    [Test] procedure MixedColumnWarns;
    /// <summary>Error cells are NULL + W_CELL_ERROR; the numeric cell between them is a value.</summary>
    [Test] procedure ErrorCellsAreNull;
    /// <summary>Header: trimmed, empty -> COLUMN_n, repeats -> _2 / _3 (case-insensitive), numeric header text.</summary>
    [Test] procedure HeaderRules;
    /// <summary>A late misfit (row 7, after 3 inference rows) is E_ROW naming sheet, column, row, cell and value.
    /// </summary>
    [Test] procedure LateMisfitIsERow;
    /// <summary>infer_rows 0 scans the whole sheet first: the same column becomes text + W_MIXED_COLUMN.</summary>
    [Test] procedure InferRowsZeroScansAll;
    /// <summary>conn types forces a column's type: the late text is delivered, no E_ROW.</summary>
    [Test] procedure TypesOverride;
    /// <summary>A late value right of the last column is E_ROW; infer_rows 0 widens to COLUMN_3.</summary>
    [Test] procedure LateValueRightOfColumns;
    /// <summary>The first empty row ends the table; rows below warn W_ROWS_AFTER_EMPTY; CountRows agrees.</summary>
    [Test] procedure EmptyRowEndsTable;
    /// <summary>conn header_row 3 + sheet: the rows above the header are skipped; only that sheet is listed.</summary>
    [Test] procedure HeaderRowAndSheetFromConn;
    /// <summary>1900 system: serial 1 / 59 / 61 dates, the phantom serial 60 NULL + W_INVALID_DATE.</summary>
    [Test] procedure Serials1900;
    /// <summary>1904 date system: serial 0 = 1904-01-01.</summary>
    [Test] procedure Date1904;
    /// <summary>Another writer's layout: prefixes, other part names, no r, inline / rich / escaped strings.</summary>
    [Test] procedure PrefixedLayout;
    /// <summary>.xls, an OLE2 (protected) file, a non-ZIP file and a missing file are E_OPEN with the advice.</summary>
    [Test] procedure RefusedFilesAreEOpen;
    /// <summary>conn refusals: header_row 0, infer_rows -1, a types entry that is no supported wire type.</summary>
    [Test] procedure ConnRefusals;
    /// <summary>A small spool limit spools types.xlsx's strings (same values, file in TmpDir, deleted on free);
    /// no TmpDir -> W_SPOOL_NO_TMPDIR and in memory.</summary>
    [Test] procedure SpoolSmallLimit;
    /// <summary>70 MiB shared strings: spooled above 64 MiB, working set bounded; in-memory load as control.</summary>
    [Test] procedure SpoolBigSharedStrings;
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.DateUtils,
  Winapi.Windows,
  Winapi.PsAPI,
  PipeMod.XlsxFixture,
  DLT.Paths,
  DLT.Temp;

const
  MIB = Int64(1024) * 1024;
  BIG_SST_BYTES = 70 * MIB;
  SPOOLED_WS_LIMIT = 40 * MIB;
  INMEMORY_WS_FLOOR = 100 * MIB;
  UNITS_HOUR = Cardinal(36000000);
  TYPES_ROWS = 3;
  LATE_INFER = 3;

function Days(pY, pM, pD: Word): Int32;
begin
  Result := PmDaysOf(EncodeDate(pY, pM, pD));
end;

function WorkingSet: Int64;
var
  VCounters: TProcessMemoryCounters;
begin
  VCounters.cb := SizeOf(VCounters);
  if not GetProcessMemoryInfo(GetCurrentProcess, @VCounters, SizeOf(VCounters)) then
    RaiseLastOSError;
  Result := VCounters.WorkingSetSize;
end;

procedure TXlsxReaderTests.MakeFixtures;
begin
  FWarnings := TList<string>.Create;
  FGenDir := TDLTemp.NewTestDir('TXlsxReaderTests', 'fixtures');
  XlsxMakeFixture(FGenDir);
  FRepoDir := TDLPaths.Repo('tests\pipemod\fixtures\excel');
end;

procedure TXlsxReaderTests.FreeFixtures;
begin
  FWarnings.Free;
end;

procedure TXlsxReaderTests.ClearWarnings;
begin
  FWarnings.Clear;
end;

function TXlsxReaderTests.Fx(const pName: string): string;
begin
  { the committed file; FixtureCommittedAndDeterministic proves it equals a fresh generator run }
  Result := TPath.Combine(FRepoDir, pName);
end;

function TXlsxReaderTests.Book(const pName: string): TXlsxWorkbook;
begin
  Result := Book(pName, TXlsxOptions.Defaults);
end;

function TXlsxReaderTests.Book(const pName: string; const pOptions: TXlsxOptions): TXlsxWorkbook;
var
  VList: TList<string>;
begin
  VList := FWarnings;
  Result := TXlsxWorkbook.Create(Fx(pName), pOptions,
    procedure(const pCode, pMsg, pSheet, pColumn: string)
    begin
      VList.Add(pCode + '|' + pSheet + '|' + pColumn + '|' + pMsg);
    end);
end;

function TXlsxReaderTests.ReadAll(pBook: TXlsxWorkbook; const pSheet: string;
  out pColumns: TArray<TPipeModColumn>): TArray<TPipeModRow>;
var
  VReader: TXlsxSheetReader;
  VRow: TPipeModRow;
begin
  Result := nil;
  VReader := pBook.OpenSheet(pSheet);
  try
    pColumns := VReader.Columns;
    while VReader.Next(VRow) do
      Result := Result + [VRow];
  finally
    VReader.Free;
  end;
end;

function TXlsxReaderTests.WarningCount(const pCode, pSheet: string): Integer;
var
  S: string;
begin
  Result := 0;
  for S in FWarnings do
    if S.StartsWith(pCode + '|' + pSheet) then
      Inc(Result);
end;

function TXlsxReaderTests.WarningText(const pCode: string): string;
var
  S: string;
begin
  Result := '';
  for S in FWarnings do
    if S.StartsWith(pCode + '|') then
      Result := Result + S + #10;
end;

function TXlsxReaderTests.ColumnIndex(const pColumns: TArray<TPipeModColumn>; const pName: string): Integer;
begin
  for Result := 0 to High(pColumns) do
    if pColumns[Result].Name = pName then
      Exit;
  Assert.Fail('no column ' + pName);
  Result := -1;
end;

{ ---- fixture ---- }

procedure TXlsxReaderTests.FixtureCommittedAndDeterministic;
var
  VJson: TJSONObject;
  VFiles: TJSONArray;
  VItem: TJSONValue;
  VName: string;
  VSeen: Integer;
begin
  VJson := TJSONObject.ParseJSONValue(TFile.ReadAllText(Fx('fixture.json'))) as TJSONObject;
  Assert.IsNotNull(VJson, 'fixture.json parses');
  try
    VFiles := VJson.GetValue<TJSONArray>('files');
    VSeen := 0;
    for VItem in VFiles do
    begin
      VName := VItem.GetValue<string>('name');
      Assert.AreEqual(VItem.GetValue<string>('sha256'), XlsxFileSha256(Fx(VName)), 'committed ' + VName + ' = fixture.json');
      Assert.AreEqual(XlsxFileSha256(Fx(VName)), XlsxFileSha256(TPath.Combine(FGenDir, VName)),
        'fresh generator run = committed ' + VName);
      Inc(VSeen);
    end;
    Assert.AreEqual(Integer(Length(XlsxFixtureFiles)), VSeen, 'every fixture file is in fixture.json');
  finally
    VJson.Free;
  end;
  { positive control: the hash comparison can tell two fixture files apart }
  Assert.AreNotEqual(XlsxFileSha256(Fx('types.xlsx')), XlsxFileSha256(Fx('date1904.xlsx')));
end;

{ ---- workbook ---- }

procedure TXlsxReaderTests.SheetList;
var
  VBook: TXlsxWorkbook;
  VSheets: TArray<TXlsxSheetInfo>;
  VNames: string;
  VInfo: TXlsxSheetInfo;
begin
  VBook := Book('types.xlsx');
  try
    VSheets := VBook.Sheets;
    VNames := '';
    for VInfo in VSheets do
      VNames := VNames + VInfo.Name + (if VInfo.Hidden then '(hidden)' else '') + ',';
    Assert.AreEqual('Types,Header,Late,Wide,Gap,Offset,Old,Hidden(hidden),', VNames, 'worksheets; Chart1 is no table');
    Assert.IsFalse(VBook.Date1904, '1900 date system');
    Assert.IsTrue(VBook.FindSheet('types', VInfo), 'sheet names are case-insensitive');
    Assert.AreEqual('xl/worksheets/sheet1.xml', VInfo.Part);
    Assert.IsFalse(VBook.FindSheet('Chart1', VInfo), 'a chart sheet is not found');
  finally
    VBook.Free;
  end;
end;

procedure TXlsxReaderTests.InferenceTable;
const
  EXPECTED: array[0..15] of string = ('INT_COL=i64', 'DEC_COL=dec', 'DATE_COL=date', 'TS_COL=ts', 'TIME_COL=time',
    'BOOL_COL=bool', 'TEXT_COL=text', 'EMPTY_COL=text', 'MIXED_COL=text', 'FORMULA_COL=i64', 'ERR_COL=i64',
    'BIG_COL=dec', 'FMT_COL=i64', 'CUSTOM_TS=ts', 'ELAPSED=dec', 'ISO_COL=date');
var
  VBook: TXlsxWorkbook;
  VReader: TXlsxSheetReader;
  VCols: TArray<TPipeModColumn>;
  K: Integer;
begin
  VBook := Book('types.xlsx');
  try
    VReader := VBook.OpenSheet('Types');
    try
      VCols := VReader.Columns;
    finally
      VReader.Free;
    end;
  finally
    VBook.Free;
  end;
  Assert.AreEqual(Integer(Length(EXPECTED)), Integer(Length(VCols)), 'one column per header cell');
  for K := 0 to High(EXPECTED) do
  begin
    Assert.AreEqual(EXPECTED[K], VCols[K].Name + '=' + PmWireName(VCols[K].Wire));
    Assert.IsTrue(VCols[K].Nullable, VCols[K].Name + ' nullable');
  end;
  Assert.AreEqual('xlsx empty', VCols[7].Native, 'all-empty column');
  Assert.AreEqual('xlsx mixed', VCols[8].Native, 'mixed column');
  Assert.AreEqual('xlsx i64', VCols[0].Native);
end;

procedure TXlsxReaderTests.TypedValues;
var
  VBook: TXlsxWorkbook;
  VCols: TArray<TPipeModColumn>;
  VRows: TArray<TPipeModRow>;
  R: TPipeModRow;
begin
  VBook := Book('types.xlsx');
  try
    VRows := ReadAll(VBook, 'Types', VCols);
  finally
    VBook.Free;
  end;
  Assert.AreEqual(TYPES_ROWS, Integer(Length(VRows)), 'three data rows');
  R := VRows[0];
  Assert.AreEqual(Int64(1), R[0].AsInt);
  Assert.AreEqual('1.5', R[1].AsText);
  Assert.AreEqual(Days(2023, 3, 15), R[2].Days, 'serial 45000 (1900) = 2023-03-15');
  Assert.AreEqual(Days(2023, 3, 15), R[3].Days);
  Assert.AreEqual(12 * UNITS_HOUR, R[3].TimeUnits, '.5 = noon');
  Assert.AreEqual(6 * UNITS_HOUR, R[4].TimeUnits, '0.25 = 06:00');
  Assert.AreEqual(Int64(1), R[5].AsInt, 'TRUE');
  Assert.AreEqual('alpha', R[6].AsText);
  Assert.IsTrue(R[7].IsNull, 'empty column');
  Assert.AreEqual('7', R[8].AsText, 'mixed: number as stored');
  Assert.AreEqual(Int64(2), R[9].AsInt, 'formula: cached value');
  Assert.IsTrue(R[10].IsNull, '#N/A');
  Assert.AreEqual('12345678901234567890', R[11].AsText, 'over Int64: dec, stored text');
  Assert.AreEqual(Int64(3), R[12].AsInt, '0.00 is not a date format');
  Assert.AreEqual(Days(2023, 3, 15), R[13].Days);
  Assert.AreEqual(18 * UNITS_HOUR, R[13].TimeUnits, 'custom yyyy-mm-dd hh:mm:ss');
  Assert.AreEqual('1.5', R[14].AsText, '[h]:mm:ss is a duration: dec');
  Assert.AreEqual(Days(2024, 2, 29), R[15].Days, 't="d" ISO date');
  R := VRows[1];
  Assert.AreEqual(Int64(-42), R[0].AsInt);
  Assert.AreEqual('2', R[1].AsText);
  Assert.AreEqual(Days(2023, 3, 16), R[2].Days);
  Assert.AreEqual(Cardinal(0), R[3].TimeUnits);
  Assert.AreEqual(12 * UNITS_HOUR, R[4].TimeUnits);
  Assert.AreEqual(Int64(0), R[5].AsInt, 'FALSE');
  Assert.IsFalse(R[5].IsNull);
  Assert.AreEqual('beta & <gamma>', R[6].AsText, 'inline string, entities');
  Assert.IsTrue(R[7].IsNull, 'styled cell without a value');
  Assert.AreEqual('seven', R[8].AsText);
  Assert.AreEqual(Int64(-84), R[9].AsInt);
  Assert.AreEqual(Int64(5), R[10].AsInt);
  Assert.AreEqual('1', R[11].AsText);
  Assert.AreEqual(Int64(4), R[12].AsInt, 'quoted "Day " is not a date format');
  Assert.AreEqual(Days(2024, 3, 1), R[15].Days);
  R := VRows[2];
  Assert.AreEqual(High(Int64), R[0].AsInt, 'Int64 max');
  Assert.AreEqual('1.25E-3', R[1].AsText, 'dec keeps the stored E form');
  Assert.IsTrue(R[2].IsNull, 'missing cell');
  Assert.AreEqual(Days(2023, 3, 17), R[3].Days);
  Assert.AreEqual(6 * UNITS_HOUR, R[3].TimeUnits);
  Assert.AreEqual(Cardinal(86399) * 10000, R[4].TimeUnits, '23:59:59 from a custom hh:mm format');
  Assert.IsTrue(R[5].IsNull);
  Assert.AreEqual('xy', R[6].AsText, 't="str" formula string');
  Assert.IsTrue(R[7].IsNull, 'empty shared string');
  Assert.AreEqual('TRUE', R[8].AsText, 'mixed: boolean as TRUE');
  Assert.AreEqual(Int64(6), R[9].AsInt);
  Assert.IsTrue(R[10].IsNull, '#DIV/0!');
  Assert.AreEqual('-5', R[11].AsText);
  Assert.AreEqual(Days(2024, 3, 2), R[15].Days);
end;

procedure TXlsxReaderTests.MixedColumnWarns;
var
  VBook: TXlsxWorkbook;
  VCols: TArray<TPipeModColumn>;
begin
  VBook := Book('types.xlsx');
  try
    ReadAll(VBook, 'Types', VCols);
  finally
    VBook.Free;
  end;
  Assert.AreEqual(1, WarningCount(W_MIXED_COLUMN), 'exactly one mixed column: ' + WarningText(W_MIXED_COLUMN));
  Assert.IsTrue(WarningText(W_MIXED_COLUMN).Contains('W_MIXED_COLUMN|Types|MIXED_COL|Types.MIXED_COL: 1 numeric, ' +
    '1 boolean, 1 text -> text'), WarningText(W_MIXED_COLUMN));
  { positive control: the pure columns beside it do not warn }
  Assert.IsFalse(WarningText(W_MIXED_COLUMN).Contains('INT_COL'));
end;

procedure TXlsxReaderTests.ErrorCellsAreNull;
var
  VBook: TXlsxWorkbook;
  VCols: TArray<TPipeModColumn>;
  VRows: TArray<TPipeModRow>;
begin
  VBook := Book('types.xlsx');
  try
    VRows := ReadAll(VBook, 'Types', VCols);
  finally
    VBook.Free;
  end;
  Assert.AreEqual(TYPES_ROWS, Integer(Length(VRows)));
  Assert.AreEqual(2, WarningCount(W_CELL_ERROR, 'Types'), WarningText(W_CELL_ERROR));
  Assert.IsTrue(WarningText(W_CELL_ERROR).Contains('K2') and WarningText(W_CELL_ERROR).Contains('#N/A'));
  Assert.IsTrue(WarningText(W_CELL_ERROR).Contains('K4') and WarningText(W_CELL_ERROR).Contains('#DIV/0!'));
  Assert.IsTrue(VRows[0][10].IsNull and VRows[2][10].IsNull, 'error cells are NULL');
  { positive control: the value between the two errors is delivered }
  Assert.IsFalse(VRows[1][10].IsNull);
  Assert.AreEqual(Int64(5), VRows[1][10].AsInt);
end;

procedure TXlsxReaderTests.HeaderRules;
var
  VBook: TXlsxWorkbook;
  VCols: TArray<TPipeModColumn>;
  VRows: TArray<TPipeModRow>;
  VNames: string;
  VCol: TPipeModColumn;
begin
  VBook := Book('types.xlsx');
  try
    VRows := ReadAll(VBook, 'Header', VCols);
    VNames := '';
    for VCol in VCols do
      VNames := VNames + VCol.Name + ',';
    Assert.AreEqual('Name,COLUMN_2,name_2,Name_3,2024,COLUMN_6,', VNames);
    Assert.AreEqual(2, WarningCount(W_HEADER_EMPTY, 'Header'), WarningText(W_HEADER_EMPTY));
    Assert.AreEqual(2, WarningCount(W_HEADER_DUPLICATE, 'Header'), WarningText(W_HEADER_DUPLICATE));
    Assert.AreEqual(1, Integer(Length(VRows)));
    Assert.AreEqual(Int64(5), VRows[0][5].AsInt, 'data under the header-less column F');
    { positive control: a clean header row does not warn }
    FWarnings.Clear;
    ReadAll(VBook, 'Types', VCols);
    Assert.AreEqual(0, WarningCount(W_HEADER_EMPTY) + WarningCount(W_HEADER_DUPLICATE), 'Types header is clean');
  finally
    VBook.Free;
  end;
end;

{ ---- late rows ---- }

procedure TXlsxReaderTests.LateMisfitIsERow;
var
  VOptions: TXlsxOptions;
  VBook: TXlsxWorkbook;
  VReader: TXlsxSheetReader;
  VRow: TPipeModRow;
  K: Integer;
  VRaised: EPipeModError;
begin
  VOptions := TXlsxOptions.Defaults;
  VOptions.InferRows := LATE_INFER;
  VBook := Book('types.xlsx', VOptions);
  try
    VReader := VBook.OpenSheet('Late');
    try
      Assert.AreEqual('i64', PmWireName(VReader.Columns[0].Wire), 'AMOUNT inferred from rows 2-4');
      { positive control: the five rows before the misfit are delivered }
      for K := 1 to 5 do
      begin
        Assert.IsTrue(VReader.Next(VRow), 'row ' + IntToStr(K));
        Assert.AreEqual(Int64(K), VRow[0].AsInt);
      end;
      VRaised := nil;
      try
        VReader.Next(VRow);
      except
        on E: EPipeModError do
          VRaised := EPipeModError(AcquireExceptionObject);
      end;
      Assert.IsNotNull(VRaised, 'row 7 "oops" in an i64 column raises');
      try
        Assert.AreEqual(E_ROW, VRaised.Code);
        Assert.AreEqual('Late', VRaised.Table);
        Assert.AreEqual('AMOUNT', VRaised.Column);
        Assert.AreEqual(Int64(5), VRaised.Row, '0-based data row');
        Assert.IsTrue(VRaised.Message.Contains('row 7') and VRaised.Message.Contains('A7')
          and VRaised.Message.Contains('"oops"') and VRaised.Message.Contains('"infer_rows": 0')
          and VRaised.Message.Contains('"types": {"AMOUNT": "text"}'), VRaised.Message);
      finally
        VRaised.Free;
      end;
    finally
      VReader.Free;
    end;
  finally
    VBook.Free;
  end;
end;

procedure TXlsxReaderTests.InferRowsZeroScansAll;
var
  VOptions: TXlsxOptions;
  VBook: TXlsxWorkbook;
  VCols: TArray<TPipeModColumn>;
  VRows: TArray<TPipeModRow>;
begin
  VOptions := TXlsxOptions.Defaults;
  VOptions.InferRows := 0;
  VBook := Book('types.xlsx', VOptions);
  try
    VRows := ReadAll(VBook, 'Late', VCols);
  finally
    VBook.Free;
  end;
  Assert.AreEqual('text', PmWireName(VCols[0].Wire));
  Assert.AreEqual(6, Integer(Length(VRows)));
  Assert.AreEqual('1', VRows[0][0].AsText);
  Assert.AreEqual('oops', VRows[5][0].AsText);
  Assert.AreEqual(1, WarningCount(W_MIXED_COLUMN, 'Late'), WarningText(W_MIXED_COLUMN));
  Assert.IsTrue(WarningText(W_MIXED_COLUMN).Contains('5 numeric, 1 text -> text'), WarningText(W_MIXED_COLUMN));
end;

procedure TXlsxReaderTests.TypesOverride;
var
  VConn: TJSONObject;
  VBook: TXlsxWorkbook;
  VCols: TArray<TPipeModColumn>;
  VRows: TArray<TPipeModRow>;
begin
  VConn := TJSONObject.ParseJSONValue('{"file": "x", "infer_rows": 3, "types": {"amount": "text"}}') as TJSONObject;
  try
    VBook := Book('types.xlsx', TXlsxOptions.OfConn(VConn, ''));
  finally
    VConn.Free;
  end;
  try
    VRows := ReadAll(VBook, 'Late', VCols);
  finally
    VBook.Free;
  end;
  Assert.AreEqual('text', PmWireName(VCols[0].Wire), 'forced (name case-insensitive)');
  Assert.AreEqual('xlsx forced text', VCols[0].Native);
  Assert.AreEqual(6, Integer(Length(VRows)), 'no E_ROW');
  Assert.AreEqual('5', VRows[4][0].AsText);
  Assert.AreEqual('oops', VRows[5][0].AsText);
  Assert.AreEqual('text', PmWireName(VCols[1].Wire), 'NOTE inferred as usual');
end;

procedure TXlsxReaderTests.LateValueRightOfColumns;
var
  VOptions: TXlsxOptions;
  VBook: TXlsxWorkbook;
  VCols: TArray<TPipeModColumn>;
  VRows: TArray<TPipeModRow>;
  VMsg: string;
  VCode: string;
begin
  VOptions := TXlsxOptions.Defaults;
  VOptions.InferRows := 2;
  VBook := Book('types.xlsx', VOptions);
  try
    VMsg := '';
    try
      ReadAll(VBook, 'Wide', VCols);
    except
      on E: EPipeModError do
      begin
        VMsg := E.Message;
        VCode := E.Code;
      end;
    end;
    Assert.AreEqual(E_ROW, VCode, 'C4 right of the two columns');
    Assert.IsTrue(VMsg.Contains('C4') and VMsg.Contains('right of the last column'), VMsg);
  finally
    VBook.Free;
  end;
  { positive control: scanning the whole sheet first widens the table }
  VOptions.InferRows := 0;
  VBook := Book('types.xlsx', VOptions);
  try
    VRows := ReadAll(VBook, 'Wide', VCols);
  finally
    VBook.Free;
  end;
  Assert.AreEqual(3, Integer(Length(VCols)));
  Assert.AreEqual('COLUMN_3', VCols[2].Name);
  Assert.AreEqual(3, Integer(Length(VRows)));
  Assert.AreEqual(Int64(7), VRows[2][2].AsInt);
  Assert.IsTrue(VRows[0][2].IsNull);
end;

procedure TXlsxReaderTests.EmptyRowEndsTable;
var
  VBook: TXlsxWorkbook;
  VCols: TArray<TPipeModColumn>;
  VRows: TArray<TPipeModRow>;
begin
  VBook := Book('types.xlsx');
  try
    VRows := ReadAll(VBook, 'Gap', VCols);
    Assert.AreEqual(2, Integer(Length(VRows)), 'rows 2-3; row 4 is empty');
    Assert.AreEqual(Int64(2), VRows[1][0].AsInt);
    Assert.AreEqual(1, WarningCount(W_ROWS_AFTER_EMPTY, 'Gap'), WarningText(W_ROWS_AFTER_EMPTY));
    Assert.IsTrue(WarningText(W_ROWS_AFTER_EMPTY).Contains('empty row 4; 2 non-empty row(s)'),
      WarningText(W_ROWS_AFTER_EMPTY));
    Assert.AreEqual(Int64(2), VBook.CountRows('Gap'), 'count-exact = the rows a read delivers');
    { positive control: a sheet without a gap does not warn and counts all its rows }
    FWarnings.Clear;
    ReadAll(VBook, 'Types', VCols);
    Assert.AreEqual(0, WarningCount(W_ROWS_AFTER_EMPTY));
    Assert.AreEqual(Int64(TYPES_ROWS), VBook.CountRows('Types'));
  finally
    VBook.Free;
  end;
end;

procedure TXlsxReaderTests.HeaderRowAndSheetFromConn;
var
  VConn: TJSONObject;
  VBook: TXlsxWorkbook;
  VCols: TArray<TPipeModColumn>;
  VRows: TArray<TPipeModRow>;
begin
  VConn := TJSONObject.ParseJSONValue('{"header_row": 3, "sheet": "Offset"}') as TJSONObject;
  try
    VBook := Book('types.xlsx', TXlsxOptions.OfConn(VConn, ''));
  finally
    VConn.Free;
  end;
  try
    Assert.AreEqual(1, Integer(Length(VBook.Sheets)), 'conn sheet: one table');
    Assert.AreEqual('Offset', VBook.Sheets[0].Name);
    VRows := ReadAll(VBook, 'Offset', VCols);
  finally
    VBook.Free;
  end;
  Assert.AreEqual(2, Integer(Length(VCols)));
  Assert.AreEqual('COL_A', VCols[0].Name);
  Assert.AreEqual('i64', PmWireName(VCols[0].Wire));
  Assert.AreEqual('COL_B', VCols[1].Name);
  Assert.AreEqual(2, Integer(Length(VRows)));
  Assert.AreEqual(Int64(20), VRows[1][0].AsInt);
  Assert.AreEqual('twenty', VRows[1][1].AsText);
end;

{ ---- dates ---- }

procedure TXlsxReaderTests.Serials1900;
var
  VBook: TXlsxWorkbook;
  VCols: TArray<TPipeModColumn>;
  VRows: TArray<TPipeModRow>;
begin
  VBook := Book('types.xlsx');
  try
    VRows := ReadAll(VBook, 'Old', VCols);
  finally
    VBook.Free;
  end;
  Assert.AreEqual('date', PmWireName(VCols[0].Wire));
  Assert.AreEqual(4, Integer(Length(VRows)));
  Assert.AreEqual(Days(1900, 1, 1), VRows[0][0].Days, 'serial 1');
  Assert.AreEqual(Days(1900, 2, 28), VRows[1][0].Days, 'serial 59');
  Assert.IsTrue(VRows[2][0].IsNull, 'serial 60 = phantom 1900-02-29');
  Assert.AreEqual(Days(1900, 3, 1), VRows[3][0].Days, 'serial 61');
  Assert.AreEqual(1, WarningCount(W_INVALID_DATE, 'Old'), WarningText(W_INVALID_DATE));
end;

procedure TXlsxReaderTests.Date1904;
var
  VBook: TXlsxWorkbook;
  VCols: TArray<TPipeModColumn>;
  VRows: TArray<TPipeModRow>;
begin
  VBook := Book('date1904.xlsx');
  try
    Assert.IsTrue(VBook.Date1904);
    VRows := ReadAll(VBook, 'D', VCols);
  finally
    VBook.Free;
  end;
  Assert.AreEqual('date', PmWireName(VCols[0].Wire));
  Assert.AreEqual('ts', PmWireName(VCols[1].Wire));
  Assert.AreEqual(3, Integer(Length(VRows)));
  Assert.AreEqual(Days(1904, 1, 1), VRows[0][0].Days, '1904 serial 0');
  Assert.AreEqual(Days(1904, 1, 2), VRows[1][0].Days);
  Assert.AreEqual(Days(2023, 3, 15), VRows[2][0].Days, '1904 serial 43538 = 1900 serial 45000');
  Assert.AreEqual(Days(1904, 1, 1), VRows[0][1].Days);
  Assert.AreEqual(12 * UNITS_HOUR, VRows[0][1].TimeUnits);
  Assert.AreEqual(Days(2023, 3, 15), VRows[2][1].Days);
  Assert.AreEqual(18 * UNITS_HOUR, VRows[2][1].TimeUnits);
end;

{ ---- other layouts ---- }

procedure TXlsxReaderTests.PrefixedLayout;
var
  VBook: TXlsxWorkbook;
  VCols: TArray<TPipeModColumn>;
  VRows: TArray<TPipeModRow>;
  K: Integer;
begin
  VBook := Book('prefixed.xlsx');
  try
    Assert.AreEqual(1, Integer(Length(VBook.Sheets)));
    Assert.AreEqual('xl/worksheets/data.xml', VBook.Sheets[0].Part, 'absolute target');
    VRows := ReadAll(VBook, 'P', VCols);
  finally
    VBook.Free;
  end;
  Assert.AreEqual(2, Integer(Length(VCols)));
  Assert.AreEqual('GREETING', VCols[0].Name, 'inline string header');
  Assert.AreEqual('NUM', VCols[1].Name, 'rich inline string header');
  Assert.AreEqual('text', PmWireName(VCols[0].Wire));
  Assert.AreEqual('i64', PmWireName(VCols[1].Wire), 'no styles part: plain numbers');
  Assert.AreEqual(6, Integer(Length(VRows)), 'rows without r are numbered in order');
  Assert.AreEqual('Hello World', VRows[0][0].AsText, 'rich runs joined, phonetic run left out');
  Assert.AreEqual('  padded  ', VRows[1][0].AsText, 'xml:space preserve');
  Assert.AreEqual('line1'#13#10'line2_x0041_', VRows[2][0].AsText, '_xHHHH_ escapes; _x005F_ escapes the underscore');
  Assert.AreEqual(#$E9't'#$E9' caf'#$E9, VRows[3][0].AsText, 'character references');
  Assert.AreEqual(#$DC'n'#$EF'c'#$F8'd'#$E9, VRows[4][0].AsText, 'raw UTF-8');
  Assert.AreEqual('a<b', VRows[5][0].AsText, 'CDATA');
  for K := 0 to 5 do
    Assert.AreEqual(Int64(K + 1), VRows[K][1].AsInt);
end;

procedure TXlsxReaderTests.RefusedFilesAreEOpen;

  function OpenMessage(const pFile: string; out pCode: string): string;
  var
    VBook: TXlsxWorkbook;
  begin
    Result := '';
    pCode := '';
    try
      VBook := TXlsxWorkbook.Create(pFile, TXlsxOptions.Defaults);
      VBook.Free;
    except
      on E: EPipeModError do
      begin
        pCode := E.Code;
        Result := E.Message;
      end;
    end;
  end;

var
  VCode: string;
  VMsg: string;
begin
  VMsg := OpenMessage(Fx('legacy.xls'), VCode);
  Assert.AreEqual(E_OPEN, VCode, 'legacy.xls: ' + VMsg);
  Assert.IsTrue(VMsg.Contains('save it as .xlsx'), VMsg);
  VMsg := OpenMessage(Fx('protected.xlsx'), VCode);
  Assert.AreEqual(E_OPEN, VCode, 'protected.xlsx: ' + VMsg);
  Assert.IsTrue(VMsg.Contains('OLE2') and VMsg.Contains('.xlsx'), VMsg);
  VMsg := OpenMessage(Fx('notzip.xlsx'), VCode);
  Assert.AreEqual(E_OPEN, VCode, 'notzip.xlsx: ' + VMsg);
  Assert.IsTrue(VMsg.Contains('ZIP'), VMsg);
  VMsg := OpenMessage(TPath.Combine(FGenDir, 'missing.xlsx'), VCode);
  Assert.AreEqual(E_OPEN, VCode, 'missing: ' + VMsg);
  Assert.IsTrue(VMsg.Contains('not found'), VMsg);
  { positive control: a real workbook opens with no refusal }
  VMsg := OpenMessage(Fx('types.xlsx'), VCode);
  Assert.AreEqual('', VCode, VMsg);
end;

procedure TXlsxReaderTests.ConnRefusals;

  function Refusal(const pJson: string): string;
  var
    VConn: TJSONObject;
  begin
    Result := '';
    VConn := TJSONObject.ParseJSONValue(pJson) as TJSONObject;
    try
      try
        TXlsxOptions.OfConn(VConn, '');
      except
        on E: EPipeModError do
          Result := E.Code + ' ' + E.Message;
      end;
    finally
      VConn.Free;
    end;
  end;

begin
  Assert.IsTrue(Refusal('{"header_row": 0}').StartsWith(E_OPEN + ' conn header_row'), Refusal('{"header_row": 0}'));
  Assert.IsTrue(Refusal('{"infer_rows": -1}').StartsWith(E_OPEN + ' conn infer_rows'), Refusal('{"infer_rows": -1}'));
  Assert.IsTrue(Refusal('{"types": {"X": "blob"}}').StartsWith(E_OPEN + ' conn types.X'),
    Refusal('{"types": {"X": "blob"}}'));
  { positive control: a valid conn is accepted and read }
  Assert.AreEqual('', Refusal('{"header_row": 2, "infer_rows": 0, "types": {"X": "dec"}}'));
end;

{ ---- spool ---- }

procedure TXlsxReaderTests.SpoolSmallLimit;
var
  VOptions: TXlsxOptions;
  VBook: TXlsxWorkbook;
  VCols: TArray<TPipeModColumn>;
  VRows: TArray<TPipeModRow>;
  VTmp: string;
  VSpool: string;
begin
  VTmp := TDLTemp.NewTestDir('TXlsxReaderTests', 'SpoolSmallLimit');
  VOptions := TXlsxOptions.Defaults;
  VOptions.TmpDir := VTmp;
  VOptions.SpoolBytes := 16;
  VBook := Book('types.xlsx', VOptions);
  try
    Assert.IsTrue(VBook.SharedStringsSpooled, 'over a 16 byte limit');
    VSpool := VBook.SpoolFileName;
    Assert.IsTrue(VSpool.StartsWith(VTmp) and FileExists(VSpool), 'spool file in TmpDir: ' + VSpool);
    Assert.AreEqual(Int64(0), VBook.SharedStringsMemoryBytes);
    VRows := ReadAll(VBook, 'Types', VCols);
    Assert.AreEqual('INT_COL', VCols[0].Name, 'header from the spool');
    Assert.AreEqual('alpha', VRows[0][6].AsText);
    Assert.AreEqual('seven', VRows[1][8].AsText);
  finally
    VBook.Free;
  end;
  Assert.IsFalse(FileExists(VSpool), 'spool file deleted on free');
  Assert.AreEqual(0, Integer(Length(TDirectory.GetFiles(VTmp))), 'nothing left in TmpDir');
  { no TmpDir: warned, held in memory }
  VOptions.TmpDir := '';
  VBook := Book('types.xlsx', VOptions);
  try
    Assert.IsFalse(VBook.SharedStringsSpooled);
    Assert.AreEqual(1, WarningCount(W_SPOOL_NO_TMPDIR), WarningText(W_SPOOL_NO_TMPDIR));
  finally
    VBook.Free;
  end;
  { positive control: under the default limit nothing is spooled and nothing warns }
  FWarnings.Clear;
  VOptions := TXlsxOptions.Defaults;
  VOptions.TmpDir := VTmp;
  VBook := Book('types.xlsx', VOptions);
  try
    Assert.IsFalse(VBook.SharedStringsSpooled);
    Assert.AreEqual(Int64(22), Int64(VBook.SharedStringCount));
    Assert.AreEqual(0, WarningCount(W_SPOOL_NO_TMPDIR));
  finally
    VBook.Free;
  end;
end;

procedure TXlsxReaderTests.SpoolBigSharedStrings;
var
  VDir: string;
  VTmp: string;
  VFile: string;
  VCount: Integer;
  VOptions: TXlsxOptions;
  VBook: TXlsxWorkbook;
  VCols: TArray<TPipeModColumn>;
  VRows: TArray<TPipeModRow>;
  VBefore: Int64;
  VGrowth: Int64;
  VSpool: string;
begin
  VDir := TDLTemp.NewTestDir('TXlsxReaderTests', 'SpoolBigSharedStrings');
  VTmp := TPath.Combine(VDir, 'job-tmp');
  VFile := TPath.Combine(VDir, 'big.xlsx');
  VCount := XlsxMakeBigStrings(VFile, TPath.Combine(VDir, 'gen'), BIG_SST_BYTES);
  { spooled (default 64 MiB limit): measured first, before the in-memory control grows the heap }
  VOptions := TXlsxOptions.Defaults;
  VOptions.TmpDir := VTmp;
  VBefore := WorkingSet;
  VBook := TXlsxWorkbook.Create(VFile, VOptions);
  try
    VRows := ReadAll(VBook, 'Big', VCols);
    VGrowth := WorkingSet - VBefore;
    VSpool := VBook.SpoolFileName;
    Assert.IsTrue(VBook.SharedStringsSpooled, 'a 70 MiB sharedStrings.xml is spooled');
    Assert.IsTrue(VSpool.StartsWith(VTmp) and FileExists(VSpool), VSpool);
    Assert.AreEqual(VCount, VBook.SharedStringCount);
    Assert.AreEqual(Int64(0), VBook.SharedStringsMemoryBytes);
    Assert.AreEqual(3, Integer(Length(VRows)));
    Assert.AreEqual(XlsxBigString(0), VRows[0][0].AsText);
    Assert.AreEqual(XlsxBigString(VCount div 2), VRows[1][0].AsText);
    Assert.AreEqual(XlsxBigString(VCount - 1), VRows[2][0].AsText);
    Assert.IsTrue(VGrowth < SPOOLED_WS_LIMIT, Format('spooled working-set growth %d MiB < %d MiB',
      [VGrowth div MIB, SPOOLED_WS_LIMIT div MIB]));
  finally
    VBook.Free;
  end;
  Assert.IsFalse(FileExists(VSpool), 'spool deleted');
  { positive control: the same workbook held in memory does grow the working set past the floor }
  VOptions.SpoolBytes := High(Int64);
  VBefore := WorkingSet;
  VBook := TXlsxWorkbook.Create(VFile, VOptions);
  try
    VGrowth := WorkingSet - VBefore;
    Assert.IsFalse(VBook.SharedStringsSpooled);
    Assert.IsTrue(VBook.SharedStringsMemoryBytes > INMEMORY_WS_FLOOR, IntToStr(VBook.SharedStringsMemoryBytes));
    Assert.IsTrue(VGrowth > INMEMORY_WS_FLOOR, Format('in-memory working-set growth %d MiB > %d MiB (the measurement ' +
      'can see a load)', [VGrowth div MIB, INMEMORY_WS_FLOOR div MIB]));
  finally
    VBook.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TXlsxReaderTests);

end.
