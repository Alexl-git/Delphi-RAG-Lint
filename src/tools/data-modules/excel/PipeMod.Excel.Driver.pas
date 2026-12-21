unit PipeMod.Excel.Driver;

{ drag-lint 2.2 lane D03 (SPEC-PIPEMOD section 8.4): the driver of dl-data-excel.exe -- the sheets of an .xlsx workbook as
  tables, READ-ONLY as a kind (R6; Excel write is a later slice). A thin mapping of the Excel reader core
  (DRagLint.PipeMod.XlsxReader, lane D02) onto IPipeModDriver; every rule of the format (header names, type inference,
  late misfit = E_ROW, 1900 / 1904 dates, the sharedStrings spool) lives in the reader and is described in
  src\tools\data-modules\excel\README.md.

  * conn: "file", "header_row" (1), "infer_rows" (200), "sheet" (optional: only that sheet is a table), "types".
  * Tables = worksheets (kind "sheet", hidden ones included; a chart sheet is never a table). Rows are unknown
    without a count (-1); count is exact and a full pass of the sheet (cap count-exact).
  * No Excel, no OLE / COM, no ACE driver: Win64, runs on a server. The workbook is opened share-deny-none, so a file
    open in Excel can be read. Nothing is ever written to it.
  * The only file the module creates is the sharedStrings spool (a workbook whose sharedStrings.xml is above 64 MiB),
    inside job.tmp_dir (S10); without a job temp folder the strings stay in memory (W_SPOOL_NO_TMPDIR).
  * Warnings of the reader (W_MIXED_COLUMN, W_HEADER_EMPTY, W_HEADER_DUPLICATE, W_CELL_ERROR, W_ROWS_AFTER_EMPTY,
    W_INVALID_DATE, W_SPOOL_NO_TMPDIR) are forwarded as warning frames; a warning never loses data. }

interface

uses
  DRagLint.PipeMod.Driver;

const
  /// <summary>The kind of this module (dl-data-excel.exe).</summary>
  EXCEL_KIND = 'excel';

/// <summary>The driver factory of the Excel module (SPEC-PIPEMOD 8.4).</summary>
/// <returns>A factory making one Excel driver per call; the driver keeps the context for warnings and log lines.
/// </returns>
/// <remarks>Each driver serves one connection on one thread (IPipeModDriver contract). The kind is read-only: the
/// skeleton answers every write verb with E_READ_ONLY before the driver is asked.</remarks>
function ExcelDriverFactory: TPipeModDriverFactory;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DRagLint.Core.Model, // dl:ok uses-global-census@744f -- REVIEWED 2026-12-21 D03: constants only (the version), no global variable
  DRagLint.PipeMod.Protocol, // dl:ok uses-global-census@de31 -- REVIEWED 2026-12-21 D03: constants only (protocol names, capabilities, error codes), no global variable
  DRagLint.PipeMod.Wire,
  DRagLint.PipeMod.XlsxReader;

const
  DRIVER_NAME = 'Excel .xlsx reader (System.Zip)';
  CONN_FILE = 'file';
  KIND_SHEET = 'sheet';
  ROWS_UNKNOWN = -1;
  CAP_LIST: array[0..1] of string = (PM_CAP_READ, PM_CAP_COUNT_EXACT);

type
  /// <summary>One slot of a read: the delivered column and its index in the sheet.</summary>
  TExcelSlot = record
    Column: TPipeModColumn;
    Field: Integer;
  end;

  TExcelDriver = class(TInterfacedObject, IPipeModDriver)
  strict private
    FContext: IPipeModContext;
    FBook: TXlsxWorkbook;
    FReader: TXlsxSheetReader;
    FSlots: TArray<TExcelSlot>;
    FQuiet: Boolean;
    procedure RequireOpen;
    procedure Forward(const pCode, pMsg, pSheet, pColumn: string);
    function SheetColumns(const pTable: string): TArray<TPipeModColumn>;
  public
    constructor Create(const pContext: IPipeModContext);
    destructor Destroy; override;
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

function ReadOnlyKind: EPipeModUnsupported;
begin
  Result := EPipeModUnsupported.Create('excel is a read-only kind (R6): no write-new, no truncate');
end;

constructor TExcelDriver.Create(const pContext: IPipeModContext);
begin
  inherited Create;
  FContext := pContext;
end;

destructor TExcelDriver.Destroy;
begin
  Close;
  inherited;
end;

function TExcelDriver.Kind: string;
begin
  Result := EXCEL_KIND;
end;

function TExcelDriver.Caps: TArray<string>;
begin
  SetLength(Result, Length(CAP_LIST));
  for var i := 0 to High(CAP_LIST) do
    Result[i] := CAP_LIST[i];
end;

function TExcelDriver.Info: TPipeModDriverInfo;
begin
  Result := Default(TPipeModDriverInfo);
  Result.Name := DRIVER_NAME;
  Result.Version := DRAGLINT_VERSION;
end;

procedure TExcelDriver.RequireOpen;
begin
  if FBook = nil then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'excel: no open connection');
end;

{ the reader's warnings travel as warning frames: the sheet is the table, the column is the column. Describe is quiet:
  a table is described, then read, and the same warning would arrive twice (the read carries it). }
procedure TExcelDriver.Forward(const pCode, pMsg, pSheet, pColumn: string);
begin
  if FQuiet then
    Exit;
  FContext.Warning(pCode, PmAscii(pMsg), PmAscii(pSheet), PmAscii(pColumn));
end;

function TExcelDriver.Open(const pConn: TJSONObject; pWrite: Boolean; const pJob: TPipeModJob): TPipeModOpenInfo;
var
  VFile: string;
begin
  if pWrite then
    raise EPipeModError.CreateCode(E_READ_ONLY, 'excel is a read-only kind (R6): open write-new refused');
  if FBook <> nil then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'excel: the connection is already open');
  VFile := PmStr(pConn, CONN_FILE);
  if VFile = '' then
    raise EPipeModError.CreateCode(E_OPEN, 'excel conn has no "file"');
  VFile := TPath.GetFullPath(VFile);
  FBook := TXlsxWorkbook.Create(VFile, TXlsxOptions.OfConn(pConn, pJob.TmpDir), Forward);
  FContext.Log(Format('excel: %s, %d sheet(s)', [PmAscii(VFile), Length(FBook.Sheets)]));
  Result := Default(TPipeModOpenInfo);
  Result.ReadOnly := True;
  Result.Server := VFile;
end;

function TExcelDriver.ListTables: TArray<TPipeModTable>;
var
  VTable: TPipeModTable;
begin
  RequireOpen;
  Result := nil;
  for var VSheet in FBook.Sheets do
  begin
    VTable.Name := VSheet.Name;
    VTable.Kind := KIND_SHEET;
    VTable.Rows := ROWS_UNKNOWN;
    Result := Result + [VTable];
  end;
end;

function TExcelDriver.SheetColumns(const pTable: string): TArray<TPipeModColumn>;
var
  VReader: TXlsxSheetReader;
begin
  FQuiet := True;
  try
    VReader := FBook.OpenSheet(pTable);
    try
      Result := VReader.Columns;
    finally
      VReader.Free;
    end;
  finally
    FQuiet := False;
  end;
end;

function TExcelDriver.Describe(const pTable: string): TPipeModTableInfo;
begin
  RequireOpen;
  Result := Default(TPipeModTableInfo);
  Result.Columns := SheetColumns(pTable);
  Result.Rows := ROWS_UNKNOWN;
end;

function TExcelDriver.Count(const pTable: string): Int64;
begin
  RequireOpen;
  Result := FBook.CountRows(pTable);
end;

procedure TExcelDriver.BeginRead(const pRequest: TPipeModRead; out pColumns: TArray<TPipeModColumn>);
var
  VAll: TArray<TPipeModColumn>;
  VSlot: TExcelSlot;
begin
  RequireOpen;
  EndRead;
  FReader := FBook.OpenSheet(pRequest.Table);
  try
    VAll := FReader.Columns;
    FSlots := nil;
    if pRequest.Columns = nil then
      for var i := 0 to High(VAll) do
      begin
        VSlot.Column := VAll[i];
        VSlot.Field := i;
        FSlots := FSlots + [VSlot];
      end
    else
      for var VWanted in pRequest.Columns do
      begin
        VSlot.Field := -1;
        for var i := 0 to High(VAll) do
          if SameText(VAll[i].Name, VWanted.Name) then
          begin
            VSlot.Column := VAll[i];
            VSlot.Field := i;
          end;
        if VSlot.Field < 0 then
          raise EPipeModError.CreateCode(E_NO_COLUMN, Format('%s has no column %s', [PmAscii(pRequest.Table),
            PmAscii(VWanted.Name)])).At(pRequest.Table, VWanted.Name, -1, -1);
        FSlots := FSlots + [VSlot];
      end;
  except
    EndRead;
    raise;
  end;
  pColumns := nil;
  for var VItem in FSlots do
    pColumns := pColumns + [VItem.Column];
end;

function TExcelDriver.ReadRow(out pRow: TPipeModRow): Boolean;
var
  VFull: TPipeModRow;
begin
  pRow := nil;
  if FReader = nil then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'excel: ReadRow without BeginRead');
  Result := FReader.Next(VFull);
  if not Result then
    Exit;
  SetLength(pRow, Length(FSlots));
  for var i := 0 to High(FSlots) do
    pRow[i] := VFull[FSlots[i].Field];
end;

procedure TExcelDriver.EndRead;
begin
  FSlots := nil;
  FreeAndNil(FReader);
end;

procedure TExcelDriver.BeginWrite(const pRequest: TPipeModWrite);
begin
  raise ReadOnlyKind;
end;

procedure TExcelDriver.WriteRow(const pRow: TPipeModRow);
begin
  raise ReadOnlyKind;
end;

procedure TExcelDriver.CommitBatch;
begin
  raise ReadOnlyKind;
end;

procedure TExcelDriver.RollbackBatch;
begin
  raise ReadOnlyKind;
end;

procedure TExcelDriver.EndWrite;
begin
  // nothing to roll back: a read-only kind never started a write
end;

procedure TExcelDriver.Truncate(const pTable: string);
begin
  raise ReadOnlyKind;
end;

procedure TExcelDriver.Close;
begin
  EndRead;
  FreeAndNil(FBook);
end;

function ExcelDriverFactory: TPipeModDriverFactory;
begin
  Result :=
    function(const pContext: IPipeModContext): IPipeModDriver
    begin
      Result := TExcelDriver.Create(pContext);
    end;
end;

end.
