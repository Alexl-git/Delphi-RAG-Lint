unit PipeMod.Excel.Driver;

{ drag-lint 2.2 lane D03 (SPEC-PIPEMOD section 8.4), write path 2.4 lane XLSXW24 (spec
  2026-12-22-field-import-excel-write-design.md section 6): the driver of dl-data-excel.exe -- the sheets of an .xlsx
  workbook as tables. A thin mapping of the Excel reader core (DRagLint.PipeMod.XlsxReader, lane D02) and of the
  writer core (DRagLint.PipeMod.XlsxTarget / XlsxWriter, lane XLSXW24) onto IPipeModDriver; every rule of the format
  lives in those units and is described in src\tools\data-modules\excel\README.md.

  * Read conn: "file", "header_row" (1), "infer_rows" (200), "sheet" (optional: only that sheet is a table), "types".
    Tables = worksheets (kind "sheet", hidden ones included; a chart sheet is never a table). Rows are unknown
    without a count (-1); count is exact and a full pass of the sheet (cap count-exact). The workbook is opened
    share-deny-none and never written.
  * Write-new conn: "file" -- a NEW workbook; its folder must be new / empty (or hold only the host's job folder) or
    carry this job's .dl-data-job\job.id (resume). Each table becomes one sheet; a batch is durable when it is
    acknowledged; the workbook itself is assembled by finish (cap finish), after the last write-end.
  * No Excel, no OLE / COM, no ACE driver: Win64, runs on a server.
  * The only file a read creates is the sharedStrings spool (a workbook whose sharedStrings.xml is above 64 MiB),
    inside job.tmp_dir (S10); without a job temp folder the strings stay in memory (W_SPOOL_NO_TMPDIR).
  * Warnings of the reader (W_MIXED_COLUMN, W_HEADER_EMPTY, W_HEADER_DUPLICATE, W_CELL_ERROR, W_ROWS_AFTER_EMPTY,
    W_INVALID_DATE, W_SPOOL_NO_TMPDIR) and of the writer (W_SHEET_RENAMED, W_PRECISION_TEXT, W_DATE_AS_TEXT,
    W_TZ_AS_TEXT, W_EMPTY_STRING, W_NULL_ROW) are forwarded as warning frames; a warning never loses data. }

interface

uses
  DRagLint.PipeMod.Driver;

const
  /// <summary>The kind of this module (dl-data-excel.exe).</summary>
  EXCEL_KIND = 'excel';

/// <summary>The driver factory of the Excel module (SPEC-PIPEMOD 8.4).</summary>
/// <returns>A factory making one Excel driver per call; the driver keeps the context for warnings and log lines.
/// </returns>
/// <remarks>Each driver serves one connection on one thread (IPipeModDriver contract). A read connection never writes
/// the workbook; a write-new connection writes only inside its job-owned folder.</remarks>
function ExcelDriverFactory: TPipeModDriverFactory;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DRagLint.Core.Model, // dl:ok uses-global-census@744f -- REVIEWED 2026-12-21 D03: constants only (the version), no global variable
  DRagLint.PipeMod.Protocol, // dl:ok uses-global-census@de31 -- REVIEWED 2026-12-21 D03: constants only (protocol names, capabilities, error codes), no global variable
  DRagLint.PipeMod.Wire,
  DRagLint.PipeMod.XlsxReader,
  DRagLint.PipeMod.XlsxWriter,
  DRagLint.PipeMod.XlsxTarget;

const
  DRIVER_NAME = 'Excel .xlsx reader / writer (System.Zip, zlib)';
  CONN_FILE = 'file';
  KIND_SHEET = 'sheet';
  ROWS_UNKNOWN = -1;
  CANCEL_MASK = 1023; { check the cancel flag every 1024 rows of a meta scan }

type
  /// <summary>One slot of a read: the delivered column and its index in the sheet.</summary>
  TExcelSlot = record
    Column: TPipeModColumn;
    Field: Integer;
  end;

  TExcelDriver = class(TInterfacedObject, IPipeModDriver, IPipeModFinisher, IPipeModFieldMeta)
  strict private
    FContext: IPipeModContext;
    FBook: TXlsxWorkbook;
    FReader: TXlsxSheetReader;
    FSlots: TArray<TExcelSlot>;
    FQuiet: Boolean;
    FTarget: TXlsxWriteTarget;
    FWriting: Boolean;
    procedure RequireOpen;
    function RequireTarget(const pTable: string): TXlsxWriteTarget;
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
    function Finish: TPipeModFinishInfo;
    function DescribeMeta(const pTable: string): TPipeModTableMeta;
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
  Result := [PM_CAP_READ, PM_CAP_WRITE_NEW, PM_CAP_COUNT_EXACT, PM_CAP_TRUNCATE, PM_CAP_FINISH, PM_CAP_FIELD_META];
end;

function TExcelDriver.Info: TPipeModDriverInfo;
begin
  Result := Default(TPipeModDriverInfo);
  Result.Name := DRIVER_NAME;
  Result.Version := DRAGLINT_VERSION;
end;

procedure TExcelDriver.RequireOpen;
begin
  if (FBook = nil) and (FTarget = nil) then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'excel: no open connection');
end;

function TExcelDriver.RequireTarget(const pTable: string): TXlsxWriteTarget;
begin
  if FTarget = nil then
    raise EPipeModError.CreateCode(E_READ_ONLY, 'excel: the connection was opened for read').At(pTable, '', -1, -1);
  Result := FTarget;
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
  if (FBook <> nil) or (FTarget <> nil) then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'excel: the connection is already open');
  VFile := PmStr(pConn, CONN_FILE);
  if VFile = '' then
    raise EPipeModError.CreateCode(E_OPEN, 'excel conn has no "file"');
  VFile := TPath.GetFullPath(VFile);
  Result := Default(TPipeModOpenInfo);
  Result.Server := VFile;
  if pWrite then
  begin
    FTarget := TXlsxWriteTarget.Create(VFile, pJob.Id, pJob.CreateNew, Forward);
    FContext.Log(Format('excel: write-new %s, %d sheet(s) of this job', [PmAscii(VFile), FTarget.Sheets.Count]));
    Result.ReadOnly := False;
    Exit;
  end;
  FBook := TXlsxWorkbook.Create(VFile, TXlsxOptions.OfConn(pConn, pJob.TmpDir), Forward);
  FContext.Log(Format('excel: %s, %d sheet(s)', [PmAscii(VFile), Length(FBook.Sheets)]));
  Result.ReadOnly := True;
end;

function TExcelDriver.ListTables: TArray<TPipeModTable>;
var
  VTable: TPipeModTable;
begin
  RequireOpen;
  Result := nil;
  if FTarget <> nil then
  begin
    for var VSheet in FTarget.Sheets do
    begin
      VTable.Name := VSheet.Table;
      VTable.Kind := KIND_SHEET;
      VTable.Rows := VSheet.Len.Rows;
      Result := Result + [VTable];
    end;
    Exit;
  end;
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
var
  VSheet: TXlsxTargetSheet;
begin
  RequireOpen;
  Result := Default(TPipeModTableInfo);
  if FTarget <> nil then
  begin
    VSheet := FTarget.Find(pTable);
    if VSheet = nil then
      raise EPipeModError.CreateCode(E_NO_TABLE, Format('%s was not written by this job',
        [PmAscii(pTable)])).At(pTable, '', -1, -1);
    Result.Columns := VSheet.Columns;
    Result.Rows := VSheet.Len.Rows;
    Exit;
  end;
  Result.Columns := SheetColumns(pTable);
  Result.Rows := ROWS_UNKNOWN;
end;

function TExcelDriver.Count(const pTable: string): Int64;
begin
  RequireOpen;
  Result := if FTarget <> nil then FTarget.Rows(pTable) else FBook.CountRows(pTable);
end;

procedure TExcelDriver.BeginRead(const pRequest: TPipeModRead; out pColumns: TArray<TPipeModColumn>);
var
  VAll: TArray<TPipeModColumn>;
  VSlot: TExcelSlot;
begin
  RequireOpen;
  if FBook = nil then
    raise EPipeModError.CreateCode(E_UNSUPPORTED, 'excel: a write-new connection is not read: finish, then open the ' +
      'workbook for read').At(pRequest.Table, '', -1, -1);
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
  RequireTarget(pRequest.Table).BeginSheet(pRequest.Table, pRequest.Columns);
  FWriting := True;
end;

procedure TExcelDriver.WriteRow(const pRow: TPipeModRow);
begin
  if not FWriting then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'excel: WriteRow outside a write');
  FTarget.AddRow(pRow);
end;

procedure TExcelDriver.CommitBatch;
begin
  if not FWriting then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'excel: CommitBatch outside a write');
  FTarget.Commit;
end;

procedure TExcelDriver.RollbackBatch;
begin
  if FWriting then
    FTarget.Rollback;
end;

procedure TExcelDriver.EndWrite;
begin
  if not FWriting then
    Exit;
  FWriting := False;
  FTarget.EndSheet;
end;

procedure TExcelDriver.Truncate(const pTable: string);
begin
  RequireTarget(pTable).TruncateSheet(pTable);
end;

function TExcelDriver.Finish: TPipeModFinishInfo;
var
  VDone: TXlsxFinished;
begin
  VDone := RequireTarget('').Finish;
  FContext.Log(Format('excel: finished %s, %d byte(s), %d sheet(s)', [PmAscii(VDone.FileName), VDone.Bytes,
    FTarget.Sheets.Count]));
  Result := Default(TPipeModFinishInfo);
  Result.FileName := VDone.FileName;
  Result.Bytes := VDone.Bytes;
  Result.Sha256 := VDone.Sha256;
end;

{ cap field-meta, slice 1 (field-import spec section 5): label = the column name as the reader gives it (the header
  text, trimmed; COLUMN_n / _2 for an empty or repeated header), table label = the sheet name, source =
  <file>!<sheet>; for a text column the whole sheet is scanned once (whatever infer_rows says; the inference window
  still decides the wire type) and max_chars / scanned_rows are exact. display_format / display_width: XLSXMETA25. }
function TExcelDriver.DescribeMeta(const pTable: string): TPipeModTableMeta;
var
  VReader: TXlsxSheetReader;
  VRow: TPipeModRow;
  VRows: Int64;
begin
  RequireOpen;
  if FBook = nil then
    raise EPipeModError.CreateCode(E_UNSUPPORTED, 'excel: describe with meta needs a read connection').At(pTable, '',
      -1, -1);
  Result := Default(TPipeModTableMeta);
  FQuiet := True;
  try
    VReader := FBook.OpenSheet(pTable);
    try
      Result.Info.Columns := VReader.Columns;
      Result.Info.Rows := ROWS_UNKNOWN;
      Result.TableLabel := VReader.Sheet.Name;
      Result.Source := FBook.FileName + '!' + VReader.Sheet.Name;
      SetLength(Result.Columns, Length(Result.Info.Columns));
      for var i := 0 to High(Result.Columns) do
      begin
        Result.Columns[i] := TPipeModColumnMeta.Empty;
        Result.Columns[i].SourceLabel := Result.Info.Columns[i].Name;
        if Result.Info.Columns[i].Wire = pwText then
          Result.Columns[i].MaxChars := 0;
      end;
      VRows := 0;
      while VReader.Next(VRow) do
      begin
        Inc(VRows);
        for var i := 0 to High(Result.Columns) do
          if (Result.Columns[i].MaxChars >= 0) and not VRow[i].IsNull and
            (Length(VRow[i].AsText) > Result.Columns[i].MaxChars) then
            Result.Columns[i].MaxChars := Length(VRow[i].AsText);
        if (VRows and CANCEL_MASK = 0) and FContext.Cancelled then
          raise EPipeModError.CreateCode(E_CANCELLED, 'excel: describe with meta cancelled').At(pTable, '', -1, VRows);
      end;
      for var i := 0 to High(Result.Columns) do
        if Result.Columns[i].MaxChars >= 0 then
          Result.Columns[i].ScannedRows := VRows;
    finally
      VReader.Free;
    end;
  finally
    FQuiet := False;
  end;
end;

procedure TExcelDriver.Close;begin
  EndRead;
  if FWriting then
  begin
    FTarget.Rollback;
    EndWrite;
  end;
  FreeAndNil(FTarget);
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
