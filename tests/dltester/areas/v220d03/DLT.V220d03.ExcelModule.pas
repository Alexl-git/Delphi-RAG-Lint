unit DLT.V220d03.ExcelModule;

/// <summary>2.2 row D03: the Excel data module (SPEC-PIPEMOD 8.4) -- the driver of dl-data-excel.exe over the reader core
/// (D02), through the same conformance suite as the csv / firebird / paradox modules (in process here; the exe runs the
/// same suite through the DLTester twin DLT.Ps2509.PipemodConformance, check excel-exe) and through the standalone CLI.</summary>
/// <remarks>The suite runs once in the fixture set-up against the generated workbook (PipeMod.ConfFixture.Excel); a
/// second run against a fixture whose conn is bent (header_row 2) is the positive control: the same checks must FAIL.
/// The CLI half exports the workbook to CSV and compares the bytes with the committed golden files in
/// tests\pipemod\fixtures\excel\golden. Category v220d03.</remarks>

interface

uses
  System.Classes,
  System.JSON,
  DUnitX.TestFramework,
  PipeMod.ConfFixtures,
  PipeMod.ConfFixture.Excel,
  PipeMod.Conformance;

type
  /// <summary>The Excel fixture with a bent read conn: the suite must find it wrong (positive control).</summary>
  TBentExcelFixture = class(TPmConfExcelFixture)
  public
    /// <summary>The read conn with header_row 2: the sheets' first data row becomes the header.</summary>
    /// <returns>A new object.</returns>
    function ReadConn: TJSONObject; override;
  end;

  /// <summary>dl-data-excel: conformance in process, warnings, golden CSV, refusals.</summary>
  [TestFixture]
  [Category('v220d03')]
  TDLV220d03ExcelModule = class
  private
    FSuite: TPmConformance;
    FFixture: TPmConfFixture;
    FLines: TStringList;
    FBentSuite: TPmConformance;
    FBentFixture: TPmConfFixture;
    FWorkDir: string;
    function ExportTo(const pTables: TArray<string>; out pErr: string; out pOutDir: string): Integer;
    function ConnFile: string;
  public
    /// <summary>Runs the suite twice (good fixture, bent fixture) and prepares the workbook for the CLI tests.</summary>
    [SetupFixture] procedure RunSuites;
    /// <summary>Frees the suites.</summary>
    [TearDownFixture] procedure FreeSuites;
    /// <summary>Every group of the suite that applies to a read-only Excel kind ran and none failed.</summary>
    [Test] procedure ConformanceHasNoFailure;
    /// <summary>The suite is not vacuous: a floor of checks ran, the read groups all ran, the write groups were skipped
    /// by the caps of the read view (since 2.4 the kind writes; area v240xlsxw24 covers the writer).</summary>
    [Test] procedure ConformanceIsNotVacuous;
    /// <summary>Positive control: the same suite against a bent conn reports failures in the list / read groups.</summary>
    [Test] procedure BentFixtureFailsConformance;
    /// <summary>The module says what it is: kind excel, caps read, write-new, count-exact, truncate, finish, field-meta
    /// (2.4 XLSXW24; 2.2: read + count-exact only).</summary>
    [Test] procedure CapsAreReadAndCountExact;
    /// <summary>Export of ALLTYPES and MIXED is byte-equal to the committed golden CSV files and export.json lists them.
    /// </summary>
    [Test] procedure ExportEqualsGolden;
    /// <summary>A mixed column warns once per export (describe is quiet), the export ends with exit 1 (done with
    /// warnings); positive control: ALLTYPES alone exports with exit 0 and no warning.</summary>
    [Test] procedure MixedColumnWarnsOnce;
    /// <summary>import --new into the folder of an existing workbook is refused (E_TARGET_NOT_JOB_OWNED) and the
    /// workbook is untouched (2.2: the kind was read-only).</summary>
    [Test] procedure ImportIsRefused;
    /// <summary>A missing workbook is E_OPEN; positive control: the same conn on the real workbook lists four sheets.
    /// </summary>
    [Test] procedure MissingWorkbookIsEOpen;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  DRagLint.Core.Model,
  DRagLint.PipeMod.Protocol,
  DRagLint.PipeMod.Driver,
  DRagLint.PipeMod.Wire,
  DRagLint.PipeMod.ModuleMain,
  PipeMod.Excel.Driver,
  DLT.Paths,
  DLT.Temp;

const
  BIG_ROWS = 3000;
  RUN_FLOOR = 60;
  EXIT_WARNINGS = 1;

function TBentExcelFixture.ReadConn: TJSONObject;
begin
  Result := inherited ReadConn;
  Result.AddPair('header_row', TJSONNumber.Create(2));
end;

type
  { 2.4 XLSXW24: the excel driver writes now (write-new, finish), but the PIPEMOD write groups write a sample with a
    blob column -- which a sheet refuses by design -- and read back without a finish. The D03 suite therefore runs
    against the READ view of the driver: every call delegated, caps read + count-exact only, so the skeleton refuses
    every write verb (E_READ_ONLY) exactly as for the 2.2 kind. The writer has its own area (v240xlsxw24). }
  TReadOnlyExcel = class(TInterfacedObject, IPipeModDriver)
  strict private
    FInner: IPipeModDriver;
  public
    constructor Create(const pInner: IPipeModDriver);
    function Kind: string;
    function Caps: TArray<string>;
    function Info: TPipeModDriverInfo;
    function Open(const pConn: TJSONObject; pWrite: Boolean; const pJob: TPipeModJob): TPipeModOpenInfo;
    function ListTables: TArray<TPipeModTable>;
    function Describe(const pTable: string): TPipeModTableInfo;
    function Count(const pTable: string): Int64;
    procedure BeginRead(const pRequest: TPipeModRead; out pColumns: TArray<TPipeModColumn>);
    function ReadRow(out pRow: TPipeModRow): Boolean;
    procedure EndRead;
    procedure BeginWrite(const pRequest: TPipeModWrite);
    procedure WriteRow(const pRow: TPipeModRow);
    procedure CommitBatch;
    procedure RollbackBatch;
    procedure EndWrite;
    procedure Truncate(const pTable: string);
    procedure Close;
  end;

constructor TReadOnlyExcel.Create(const pInner: IPipeModDriver);
begin
  inherited Create;
  FInner := pInner;
end;

function TReadOnlyExcel.Kind: string;
begin
  Result := FInner.Kind;
end;

function TReadOnlyExcel.Caps: TArray<string>;
begin
  Result := [PM_CAP_READ, PM_CAP_COUNT_EXACT];
end;

function TReadOnlyExcel.Info: TPipeModDriverInfo;
begin
  Result := FInner.Info;
end;

function TReadOnlyExcel.Open(const pConn: TJSONObject; pWrite: Boolean; const pJob: TPipeModJob): TPipeModOpenInfo;
begin
  if pWrite then
    raise EPipeModError.CreateCode(E_READ_ONLY, 'the read view of excel opens no write-new connection');
  Result := FInner.Open(pConn, pWrite, pJob);
end;

function TReadOnlyExcel.ListTables: TArray<TPipeModTable>;
begin
  Result := FInner.ListTables;
end;

function TReadOnlyExcel.Describe(const pTable: string): TPipeModTableInfo;
begin
  Result := FInner.Describe(pTable);
end;

function TReadOnlyExcel.Count(const pTable: string): Int64;
begin
  Result := FInner.Count(pTable);
end;

procedure TReadOnlyExcel.BeginRead(const pRequest: TPipeModRead; out pColumns: TArray<TPipeModColumn>);
begin
  FInner.BeginRead(pRequest, pColumns);
end;

function TReadOnlyExcel.ReadRow(out pRow: TPipeModRow): Boolean;
begin
  Result := FInner.ReadRow(pRow);
end;

procedure TReadOnlyExcel.EndRead;
begin
  FInner.EndRead;
end;

procedure TReadOnlyExcel.BeginWrite(const pRequest: TPipeModWrite);
begin
  raise EPipeModUnsupported.Create('the read view of excel writes nothing');
end;

procedure TReadOnlyExcel.WriteRow(const pRow: TPipeModRow);
begin
  raise EPipeModUnsupported.Create('the read view of excel writes nothing');
end;

procedure TReadOnlyExcel.CommitBatch;
begin
  raise EPipeModUnsupported.Create('the read view of excel writes nothing');
end;

procedure TReadOnlyExcel.RollbackBatch;
begin
  // the read view never started a write: nothing to roll back
end;

procedure TReadOnlyExcel.EndWrite;
begin
  // the read view never started a write: nothing to end
end;

procedure TReadOnlyExcel.Truncate(const pTable: string);
begin
  raise EPipeModUnsupported.Create('the read view of excel writes nothing');
end;

procedure TReadOnlyExcel.Close;
begin
  FInner.Close;
end;

function ReadOnlyExcelFactory: TPipeModDriverFactory;
var
  VInner: TPipeModDriverFactory;
begin
  VInner := ExcelDriverFactory();
  Result :=
    function(const pContext: IPipeModContext): IPipeModDriver
    begin
      Result := TReadOnlyExcel.Create(VInner(pContext));
    end;
end;
function NewSuite(const pFixture: TPmConfFixture; const pDir: string; const pLines: TStringList): TPmConformance;
var
  VTarget: TPmConfTarget;
  VOptions: TPmConfOptions;
  VLines: TStringList;
begin
  VLines := pLines;
  VTarget := Default(TPmConfTarget);
  VTarget.Kind := EXCEL_KIND;
  VTarget.FaultSwitches := False;
  VTarget.Factory :=
    function(const pFaults: string): TPipeModDriverFactory
    begin
      Result := ReadOnlyExcelFactory();
    end;
  VOptions := TPmConfOptions.Defaults(pDir);
  VOptions.ExpectedVersion := DRAGLINT_VERSION;
  Result := TPmConformance.Create(VTarget, pFixture, VOptions,
    procedure(const pLine: string)
    begin
      VLines.Add(pLine);
    end);
end;

procedure TDLV220d03ExcelModule.RunSuites;
var
  VBentLines: TStringList;
begin
  FLines := TStringList.Create;
  FFixture := TPmConfExcelFixture.Create(BIG_ROWS);
  FSuite := NewSuite(FFixture, TDLTemp.NewTestDir('v220d03', 'conformance'), FLines);
  FSuite.Run;
  VBentLines := TStringList.Create;
  try
    FBentFixture := TBentExcelFixture.Create(BIG_ROWS);
    FBentSuite := NewSuite(FBentFixture, TDLTemp.NewTestDir('v220d03', 'bent'), VBentLines);
    FBentSuite.Run;
  finally
    VBentLines.Free;
  end;
  FWorkDir := TDLTemp.NewTestDir('v220d03', 'cli');
  FFixture.Prepare(TPath.Combine(FWorkDir, 'book'));
  TFile.WriteAllText(ConnFile, '{"file":' + TJSONString.Create(TPath.Combine(FWorkDir, 'book\conf.xlsx')).ToJSON + '}',
    TEncoding.ASCII);
end;

procedure TDLV220d03ExcelModule.FreeSuites;
begin
  FreeAndNil(FBentSuite);
  FreeAndNil(FBentFixture);
  FreeAndNil(FSuite);
  FreeAndNil(FFixture);
  FreeAndNil(FLines);
end;

function TDLV220d03ExcelModule.ConnFile: string;
begin
  Result := TPath.Combine(FWorkDir, 'conn.json');
end;

function RunCliText(const pArgs: TArray<string>; out pOut, pErr: string): Integer;
var
  VOut, VErr: string;
begin
  VOut := '';
  VErr := '';
  Result := RunCli(ExcelDriverFactory(), pArgs,
    procedure(const pLine: string)
    begin
      VOut := VOut + pLine + sLineBreak;
    end,
    procedure(const pLine: string)
    begin
      VErr := VErr + pLine + sLineBreak;
    end);
  pOut := VOut;
  pErr := VErr;
end;

function TDLV220d03ExcelModule.ExportTo(const pTables: TArray<string>; out pErr: string; out pOutDir: string): Integer;
var
  VArgs: TArray<string>;
  VOut: string;
begin
  pOutDir := TPath.Combine(TDLTemp.NewTestDir('v220d03', 'export'), 'out');
  VArgs := ['export', '--conn-file', ConnFile, '--out', pOutDir];
  for var VTable in pTables do
    VArgs := VArgs + ['--table', VTable];
  Result := RunCliText(VArgs, VOut, pErr);
end;

procedure TDLV220d03ExcelModule.ConformanceHasNoFailure;
var
  VFails: string;
begin
  VFails := '';
  for var VLine in FLines do
    if VLine.StartsWith('FAIL ') then
      VFails := VFails + sLineBreak + VLine;
  Assert.AreEqual('', VFails, 'failed checks');
  Assert.AreEqual(0, FSuite.Failed, 'suite failed count');
end;

procedure TDLV220d03ExcelModule.ConformanceIsNotVacuous;
begin
  Assert.IsTrue(FSuite.Ran >= RUN_FLOOR, Format('%d check(s) ran, floor %d', [FSuite.Ran, RUN_FLOOR]));
  for var VStats in FSuite.Stats do
    if MatchText(VStats.Group, ['C-HELLO', 'C-LIST', 'C-READ', 'C-CANCEL', 'C-RO', 'C-CLI']) then
      Assert.IsTrue(VStats.Ran > 0, VStats.Group + ': no check ran')
    else if MatchText(VStats.Group, ['C-WRITE', 'C-RESUME', 'C-OWN']) then
      Assert.IsTrue((VStats.Ran = 0) and (VStats.Skipped > 0), VStats.Group + ': the read view skips it by the caps');
end;

procedure TDLV220d03ExcelModule.BentFixtureFailsConformance;
var
  VFailedGroups: string;
begin
  VFailedGroups := '';
  for var VStats in FBentSuite.Stats do
    if VStats.Failed > 0 then
      VFailedGroups := VFailedGroups + VStats.Group + ' ';
  Assert.IsTrue(FBentSuite.Failed > 0, 'the bent conn must fail the suite');
  Assert.IsTrue(VFailedGroups.Contains('C-LIST'), 'C-LIST must fail: ' + VFailedGroups);
  Assert.IsTrue(VFailedGroups.Contains('C-READ'), 'C-READ must fail: ' + VFailedGroups);
end;

procedure TDLV220d03ExcelModule.CapsAreReadAndCountExact;
var
  VOut, VErr: string;
  VHello: TJSONObject;
  VCaps: TJSONArray;
begin
  Assert.AreEqual(0, RunCliText(['--caps', '--json'], VOut, VErr), VErr);
  VHello := TJSONObject.ParseJSONValue(VOut) as TJSONObject;
  try
    Assert.IsNotNull(VHello, VOut);
    Assert.AreEqual('excel', VHello.GetValue<string>('kind'));
    VCaps := VHello.GetValue<TJSONArray>('caps');
    Assert.AreEqual(6, VCaps.Count, VOut);
    Assert.AreEqual('read', VCaps.Items[0].Value);
    Assert.AreEqual('write-new', VCaps.Items[1].Value);
    Assert.AreEqual('count-exact', VCaps.Items[2].Value);
    Assert.AreEqual('truncate', VCaps.Items[3].Value);
    Assert.AreEqual('finish', VCaps.Items[4].Value);
    Assert.AreEqual('field-meta', VCaps.Items[5].Value);
  finally
    VHello.Free;
  end;
end;

procedure TDLV220d03ExcelModule.ExportEqualsGolden;
var
  VErr, VDir, VGolden: string;
  VJson: TJSONObject;
  VTables: TJSONArray;
  VGot, VWant: TBytes;
  VAt: Integer;
begin
  VGolden := TDLPaths.Repo('tests\pipemod\fixtures\excel\golden');
  ExportTo(['ALLTYPES', 'MIXED'], VErr, VDir);
  for var VName in ['ALLTYPES.csv', 'MIXED.csv'] do
  begin
    Assert.IsTrue(TFile.Exists(TPath.Combine(VDir, VName)), VName + ' was not exported: ' + VErr);
    VGot := TFile.ReadAllBytes(TPath.Combine(VDir, VName));
    VWant := TFile.ReadAllBytes(TPath.Combine(VGolden, VName));
    VAt := 0;
    while (VAt < Length(VWant)) and (VAt < Length(VGot)) and (VGot[VAt] = VWant[VAt]) do
      Inc(VAt);
    Assert.IsTrue((VAt = Length(VWant)) and (VAt = Length(VGot)), VName + ' differs from the golden file at byte ' +
      IntToStr(VAt) + ' (' + IntToStr(Length(VGot)) + ' got, ' + IntToStr(Length(VWant)) + ' want): ' +
      TEncoding.UTF8.GetString(VGot));
  end;
  VJson := TJSONObject.ParseJSONValue(TFile.ReadAllText(TPath.Combine(VDir, 'export.json'), TEncoding.UTF8))
    as TJSONObject;
  try
    Assert.AreEqual('excel', VJson.GetValue<string>('kind'));
    VTables := VJson.GetValue<TJSONArray>('tables');
    Assert.AreEqual(2, VTables.Count, 'export.json lists the two exported tables');
    Assert.AreEqual(4, VTables.Items[0].GetValue<Integer>('rows'));
    Assert.AreEqual(3, VTables.Items[1].GetValue<Integer>('rows'));
  finally
    VJson.Free;
  end;
end;

procedure TDLV220d03ExcelModule.MixedColumnWarnsOnce;
var
  VErr, VDir, VClean: string;
  VAt, VCount: Integer;
begin
  Assert.AreEqual(EXIT_WARNINGS, ExportTo(['MIXED'], VErr, VDir), VErr);
  VCount := 0;
  VAt := 1;
  while True do
  begin
    VAt := Pos('W_MIXED_COLUMN', VErr, VAt);
    if VAt = 0 then
      Break;
    Inc(VCount);
    Inc(VAt);
  end;
  Assert.AreEqual(1, VCount, 'W_MIXED_COLUMN once (describe is quiet): ' + VErr);
  Assert.IsTrue(VErr.Contains('MIXED.V: 2 numeric, 1 text -> text'), VErr);
  Assert.AreEqual(0, ExportTo(['ALLTYPES'], VClean, VDir), 'ALLTYPES exports without a warning: ' + VClean);
  Assert.IsFalse(VClean.Contains('W_'), VClean);
end;

procedure TDLV220d03ExcelModule.ImportIsRefused;
var
  VOut, VErr, VFrom, VBook: string;
  VCode: Integer;
  VBefore, VAfter: TBytes;
begin
  { 2.4 XLSXW24: the kind writes now; what stays refused is an import into a folder another job (or nobody) owns }
  ExportTo(['MIXED'], VErr, VFrom);
  VBook := TPath.Combine(FWorkDir, 'book\conf.xlsx');
  VBefore := TFile.ReadAllBytes(VBook);
  VCode := RunCliText(['import', '--conn-file', ConnFile, '--from', VFrom, '--new'], VOut, VErr);
  Assert.IsTrue(VCode <> 0, 'import --new into the folder of an existing workbook must be refused: ' + VOut + VErr);
  Assert.IsTrue((VOut + VErr).Contains('E_TARGET_NOT_JOB_OWNED'), 'the refusal is named: ' + VOut + VErr);
  VAfter := TFile.ReadAllBytes(VBook);
  Assert.IsTrue((Length(VAfter) = Length(VBefore)) and CompareMem(@VBefore[0], @VAfter[0], Length(VBefore)),
    'the workbook is untouched');
end;
procedure TDLV220d03ExcelModule.MissingWorkbookIsEOpen;
var
  VOut, VErr, VMissing: string;
  VCode: Integer;
begin
  VMissing := TPath.Combine(FWorkDir, 'missing.json');
  TFile.WriteAllText(VMissing, '{"file":' + TJSONString.Create(TPath.Combine(FWorkDir, 'nope.xlsx')).ToJSON + '}',
    TEncoding.ASCII);
  VCode := RunCliText(['list', '--conn-file', VMissing], VOut, VErr);
  Assert.IsTrue(VCode <> 0, 'a missing workbook must fail: ' + VOut + VErr);
  Assert.IsTrue((VOut + VErr).Contains('E_OPEN'), VOut + VErr);
  Assert.AreEqual(0, RunCliText(['list', '--conn-file', ConnFile], VOut, VErr), VErr);
  Assert.IsTrue(VOut.Contains('ALLTYPES') and VOut.Contains('BIG'), 'positive control: ' + VOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220d03ExcelModule);

end.
