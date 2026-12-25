unit DRagLint.PipeMod.XlsxTarget;

{ drag-lint 2.4 lane XLSXW24 (spec 2026-12-22-field-import-excel-write-design.md 6.2): the write-new TARGET of the
  Excel module -- one NEW .xlsx workbook built from durable sheet parts, so a batch is a transaction like the CSV
  module's (R5) and an interrupted job resumes.

  Layout (all inside the job-owned folder of the workbook):
    <dir>\.dl-data-job\job.id               the job that owns the folder (the CSV module's rule and file name, S2)
    <dir>\.dl-data-job\xlsx\sheet<N>.json   table, sheet name, columns (N = 1-based table order)
    <dir>\.dl-data-job\xlsx\sheet<N>.xml.part  the sheet head + every committed row
    <dir>\.dl-data-job\xlsx\sheet<N>.len    "<committed bytes> <rows> <header bytes>", replaced atomically
    <dir>\<file>.xlsx                       written by Finish only: <file>.xlsx.tmp, flush, rename
  One batch = the buffered rows appended to the part, FlushFileBuffers, then the .len (the CSV module's order). A
  reopen cuts every part back to its .len, so a crash leaves exactly the acknowledged batches; Truncate cuts to the
  header. Finish closes nothing in the parts (the closing tags go into the ZIP entry) and may run again: the same
  committed parts give the same bytes. Nothing here deletes a file of the folder (data discard does). }

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  DRagLint.PipeMod.Protocol,
  DRagLint.PipeMod.Wire,
  DRagLint.PipeMod.XlsxNames,
  DRagLint.PipeMod.XlsxWriter;

type
  /// <summary>Receives a warning of the writer (code, message, table, column).</summary>
  TXlsxTargetWarning = reference to procedure(const pCode, pMsg, pTable, pColumn: string);

  /// <summary>The durable mark of a written sheet.</summary>
  TXlsxSheetLen = record
    /// <summary>Committed bytes of the part.</summary>
    Committed: Int64;
    /// <summary>Committed data rows.</summary>
    Rows: Int64;
    /// <summary>Bytes of the sheet head (the header row included).</summary>
    Header: Int64;
  end;

  /// <summary>One sheet of the target.</summary>
  TXlsxTargetSheet = class
  private
    FIndex: Integer;
    FTable: string;
    FSheet: string;
    FColumns: TArray<TPipeModColumn>;
    FLen: TXlsxSheetLen;
  public
    /// <summary>1-based table order (the N of sheetN.xml).</summary>
    property Index: Integer read FIndex;
    /// <summary>The table name as the host sent it.</summary>
    property Table: string read FTable;
    /// <summary>The sheet name (XlsxSheetName).</summary>
    property Sheet: string read FSheet;
    /// <summary>The columns of write-begin.</summary>
    property Columns: TArray<TPipeModColumn> read FColumns;
    /// <summary>The committed mark.</summary>
    property Len: TXlsxSheetLen read FLen;
  end;

  /// <summary>What Finish produced.</summary>
  TXlsxFinished = record
    /// <summary>Full path of the workbook.</summary>
    FileName: string;
    /// <summary>Its size in bytes.</summary>
    Bytes: Int64;
    /// <summary>SHA-256 of its bytes, lower-case hex.</summary>
    Sha256: string;
  end;

  /// <summary>A write-new Excel target: claim, sheets, batches, truncate, finish.</summary>
  /// <remarks>Not thread-safe; one instance per connection. Only one sheet is written at a time.</remarks>
  TXlsxWriteTarget = class
  private
    FFileName: string;
    FDir: string;
    FSheets: TObjectList<TXlsxTargetSheet>;
    FOnWarning: TXlsxTargetWarning;
    FSheet: TXlsxTargetSheet;
    FStream: TFileStream;
    FBuffer: TMemoryStream;
    FPending: Int64;
    FRolledBack: Boolean;
    FNotes: TArray<TXlsxNoteCounts>;
    FNullRows: Int64;
    function JobDir: string;
    function PartDir: string;
    function PartPath(pIndex: Integer): string;
    function LenPath(pIndex: Integer): string;
    function MetaPath(pIndex: Integer): string;
    procedure Claim(const pJobId: string; pCreateNew: Boolean);
    procedure LoadSheets;
    procedure WriteLen(const pSheet: TXlsxTargetSheet; const pLen: TXlsxSheetLen);
    procedure Warn(const pCode, pMsg, pTable, pColumn: string);
    procedure ReportNotes;
  public
    /// <summary>Opens (claims) the target of a write-new connection and recovers an interrupted job.</summary>
    /// <param name="pFile">The workbook path (conn.file).</param>
    /// <param name="pJobId">The job id (required).</param>
    /// <param name="pCreateNew">True: only a new or empty folder is accepted (import --new).</param>
    /// <param name="pOnWarning">Warning sink; may be nil.</param>
    /// <exception cref="EPipeModError">E_TARGET_NOT_JOB_OWNED when the folder is not new / empty and not this job's;
    /// E_OPEN when a mark is damaged.</exception>
    constructor Create(const pFile, pJobId: string; pCreateNew: Boolean; const pOnWarning: TXlsxTargetWarning);
    /// <summary>Closes the open sheet; uncommitted rows are dropped (as after a crash).</summary>
    destructor Destroy; override;
    /// <summary>The sheet of a table, or nil.</summary>
    /// <param name="pTable">Table (case-insensitive).</param>
    /// <returns>The sheet.</returns>
    function Find(const pTable: string): TXlsxTargetSheet;
    /// <summary>Starts writing a table: a new sheet, or the same table of an interrupted job (append).</summary>
    /// <param name="pTable">Table.</param>
    /// <param name="pColumns">Columns.</param>
    /// <exception cref="EPipeModError">E_TYPE_UNSUPPORTED (bytes / blob), E_LIMIT (columns), E_NO_COLUMN (other
    /// columns than the interrupted write), E_PROTOCOL (a sheet is open).</exception>
    procedure BeginSheet(const pTable: string; const pColumns: TArray<TPipeModColumn>);
    /// <summary>Adds one row to the open batch.</summary>
    /// <param name="pRow">One value per column.</param>
    /// <exception cref="EPipeModError">E_LIMIT at data row 1 048 576; E_ROW / E_TEXT_ENCODING of the cell.</exception>
    procedure AddRow(const pRow: TPipeModRow);
    /// <summary>Makes the open batch durable (part append, flush, .len).</summary>
    /// <exception cref="EPipeModError">E_LIMIT when the part would pass 4 GiB (the batch is dropped).</exception>
    procedure Commit;
    /// <summary>Drops the open batch.</summary>
    procedure Rollback;
    /// <summary>Ends the sheet; uncommitted rows are dropped; the per-column warnings are sent when it was not rolled
    /// back.</summary>
    procedure EndSheet;
    /// <summary>Empties the sheet of a table (back to its header row).</summary>
    /// <param name="pTable">Table.</param>
    /// <exception cref="EPipeModError">E_NO_TABLE when this job did not write it.</exception>
    procedure TruncateSheet(const pTable: string);
    /// <summary>Committed rows of a table.</summary>
    /// <param name="pTable">Table.</param>
    /// <returns>Rows.</returns>
    /// <exception cref="EPipeModError">E_NO_TABLE when this job did not write it.</exception>
    function Rows(const pTable: string): Int64;
    /// <summary>Builds the workbook from the committed parts (idempotent).</summary>
    /// <returns>File, size, SHA-256.</returns>
    /// <exception cref="EPipeModError">E_PROTOCOL while a sheet is open; E_LIMIT past 4 GiB.</exception>
    function Finish: TXlsxFinished;
    /// <summary>The workbook path.</summary>
    property FileName: string read FFileName;
    /// <summary>The sheets in table order.</summary>
    property Sheets: TObjectList<TXlsxTargetSheet> read FSheets;
  end;

const
  /// <summary>The job folder of a write-new target (shared with the host and the CSV module).</summary>
  XLSX_JOB_DIR = '.dl-data-job';
  /// <summary>The job id file inside XLSX_JOB_DIR.</summary>
  XLSX_JOB_ID_FILE = 'job.id';
  /// <summary>The parts folder inside XLSX_JOB_DIR.</summary>
  XLSX_PART_DIR = 'xlsx';

implementation

uses
  DRagLint.Core.DirWalk,
  Winapi.Windows,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.Generics.Defaults;

const
  LEN_FIELDS = 3;
  TMP_EXT = '.tmp';
  KEY_TABLE = 'table';
  KEY_SHEET = 'sheet';
  KEY_COLUMNS = 'columns';
  KEY_INDEX = 'index';
  META_PATTERN = 'sheet*.json';

function TargetError(const pCode, pMsg: string): EPipeModError;
begin
  Result := EPipeModError.CreateCode(pCode, pMsg);
end;

procedure FlushHandle(const pStream: THandleStream; const pWhat: string);
begin
  if not FlushFileBuffers(pStream.Handle) then
    raise TargetError(E_INTERNAL, Format('FlushFileBuffers on %s: %s', [PmAscii(pWhat), SysErrorMessage(GetLastError)]));
end;

procedure ReplaceFile(const pFrom, pTo: string);
begin
  if not MoveFileEx(PChar(pFrom), PChar(pTo), MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
    raise TargetError(E_INTERNAL, Format('cannot replace %s: %s', [PmAscii(pTo), SysErrorMessage(GetLastError)]));
end;

{ temp file, flush, rename: a crash leaves the old or the new content }
procedure WriteDurable(const pPath: string; const pBytes: TBytes);
var
  VStream: TFileStream;
begin
  VStream := TFileStream.Create(pPath + TMP_EXT, fmCreate or fmShareExclusive);
  try
    if Length(pBytes) > 0 then
      VStream.WriteBuffer(pBytes[0], Length(pBytes));
    FlushHandle(VStream, pPath);
  finally
    VStream.Free;
  end;
  ReplaceFile(pPath + TMP_EXT, pPath);
end;

function SameColumns(const pA, pB: TArray<TPipeModColumn>): Boolean;
begin
  if Length(pA) <> Length(pB) then
    Exit(False);
  for var i := 0 to High(pA) do
    if not SameText(pA[i].Name, pB[i].Name) or (pA[i].Wire <> pB[i].Wire) or (pA[i].Size <> pB[i].Size) then
      Exit(False);
  Result := True;
end;

{ ---- TXlsxWriteTarget ---- }

constructor TXlsxWriteTarget.Create(const pFile, pJobId: string; pCreateNew: Boolean;
  const pOnWarning: TXlsxTargetWarning);
begin
  inherited Create;
  FSheets := TObjectList<TXlsxTargetSheet>.Create(True);
  FBuffer := TMemoryStream.Create;
  FOnWarning := pOnWarning;
  FFileName := TPath.GetFullPath(pFile);
  FDir := ExtractFileDir(FFileName);
  Claim(pJobId, pCreateNew);
  LoadSheets;
end;

destructor TXlsxWriteTarget.Destroy;
begin
  { no rollback write: bytes after the committed length never reached the part (the batch is buffered), and a
    reopen cuts anything longer }
  FStream.Free;
  FBuffer.Free;
  FSheets.Free;
  inherited;
end;

function TXlsxWriteTarget.JobDir: string;
begin
  Result := TPath.Combine(FDir, XLSX_JOB_DIR);
end;

function TXlsxWriteTarget.PartDir: string;
begin
  Result := TPath.Combine(JobDir, XLSX_PART_DIR);
end;

function TXlsxWriteTarget.PartPath(pIndex: Integer): string;
begin
  Result := TPath.Combine(PartDir, Format('sheet%d.xml.part', [pIndex]));
end;

function TXlsxWriteTarget.LenPath(pIndex: Integer): string;
begin
  Result := TPath.Combine(PartDir, Format('sheet%d.len', [pIndex]));
end;

function TXlsxWriteTarget.MetaPath(pIndex: Integer): string;
begin
  Result := TPath.Combine(PartDir, Format('sheet%d.json', [pIndex]));
end;

procedure TXlsxWriteTarget.Warn(const pCode, pMsg, pTable, pColumn: string);
begin
  if Assigned(FOnWarning) then
    FOnWarning(pCode, pMsg, pTable, pColumn);
end;

procedure TXlsxWriteTarget.Claim(const pJobId: string; pCreateNew: Boolean);
var
  VIdFile: string;
  VHostOnly: Boolean;
begin
  if Trim(pJobId) = '' then
    raise TargetError(E_TARGET_NOT_JOB_OWNED, 'write-new needs a job id (S2)');
  VIdFile := TPath.Combine(JobDir, XLSX_JOB_ID_FILE);
  if TDirectory.Exists(FDir) and not TDirectory.IsEmpty(FDir) then
  begin
    if TFile.Exists(VIdFile) then
    begin
      if pCreateNew or (Trim(TFile.ReadAllText(VIdFile, TEncoding.ASCII)) <> pJobId) then
        raise TargetError(E_TARGET_NOT_JOB_OWNED, Format('folder %s is owned by another job (or exists: create-new)',
          [PmAscii(FDir)]));
      Exit; { resume of this job (the workbook of an earlier finish may exist: finish rebuilds it) }
    end;
    { the host creates its journal folder first: a folder holding only that, with no module mark, is claimed }
    VHostOnly := not pCreateNew and (Length(TDirectory.GetFiles(FDir)) = 0) and
      (Length(TDirectory.GetDirectories(FDir)) = 1) and TDirectory.Exists(JobDir) and not TDirectory.Exists(PartDir);
    if not VHostOnly then
      raise TargetError(E_TARGET_NOT_JOB_OWNED, Format('folder %s is not empty and not owned by job %s',
        [PmAscii(FDir), PmAscii(pJobId)]));
  end;
  CreateFolderIfMissing(PartDir);
  WriteDurable(VIdFile, TEncoding.ASCII.GetBytes(pJobId));
end;

procedure TXlsxWriteTarget.LoadSheets;
var
  VValue: TJSONValue;
  VSheet: TXlsxTargetSheet;
  VParts: TArray<string>;
  VLen: TXlsxSheetLen;
  VStream: TFileStream;
begin
  FSheets.Clear;
  if not TDirectory.Exists(PartDir) then
    Exit;
  for var VPath in TDirectory.GetFiles(PartDir, META_PATTERN) do
  begin
    VValue := TJSONObject.ParseJSONValue(TFile.ReadAllText(VPath, TEncoding.UTF8));
    try
      if VValue is not TJSONObject then
        raise TargetError(E_OPEN, Format('the sheet mark %s is damaged', [PmAscii(ExtractFileName(VPath))]));
      VSheet := TXlsxTargetSheet.Create;
      FSheets.Add(VSheet);
      VSheet.FIndex := PmInt32(TJSONObject(VValue), KEY_INDEX, 0);
      VSheet.FTable := PmStr(TJSONObject(VValue), KEY_TABLE);
      VSheet.FSheet := PmStr(TJSONObject(VValue), KEY_SHEET);
      VSheet.FColumns := PmColumnsFromJson(TJSONObject(VValue), KEY_COLUMNS);
    finally
      VValue.Free;
    end;
    if (VSheet.FIndex < 1) or (VSheet.FTable = '') or (VSheet.FColumns = nil) then
      raise TargetError(E_OPEN, Format('the sheet mark %s is damaged', [PmAscii(ExtractFileName(VPath))]));
  end;
  FSheets.Sort(TComparer<TXlsxTargetSheet>.Construct(
    function(const pLeft, pRight: TXlsxTargetSheet): Integer
    begin
      Result := pLeft.Index - pRight.Index;
    end));
  for var i := 0 to FSheets.Count - 1 do
  begin
    VSheet := FSheets[i];
    if VSheet.Index <> i + 1 then
      raise TargetError(E_OPEN, Format('sheet marks are not numbered 1..%d (sheet%d.json missing)', [FSheets.Count,
        i + 1]));
    VLen := Default(TXlsxSheetLen);
    if TFile.Exists(LenPath(VSheet.Index)) then
    begin
      VParts := Trim(TFile.ReadAllText(LenPath(VSheet.Index), TEncoding.ASCII)).Split([' ']);
      if (Length(VParts) <> LEN_FIELDS) or not TryStrToInt64(VParts[0], VLen.Committed) or
        not TryStrToInt64(VParts[1], VLen.Rows) or not TryStrToInt64(VParts[2], VLen.Header) then
        raise TargetError(E_OPEN, Format('%s: the mark sheet%d.len is damaged', [PmAscii(VSheet.Table),
          VSheet.Index]));
    end;
    VSheet.FLen := VLen;
    if not TFile.Exists(PartPath(VSheet.Index)) then
      raise TargetError(E_OPEN, Format('%s: the part sheet%d.xml.part is missing', [PmAscii(VSheet.Table),
        VSheet.Index]));
    VStream := TFileStream.Create(PartPath(VSheet.Index), fmOpenReadWrite or fmShareDenyWrite);
    try
      if VStream.Size < VLen.Committed then
        raise TargetError(E_OPEN, Format('%s: sheet%d.xml.part holds %d byte(s), %d were committed',
          [PmAscii(VSheet.Table), VSheet.Index, VStream.Size, VLen.Committed]));
      if VStream.Size > VLen.Committed then
      begin
        VStream.Size := VLen.Committed;
        FlushHandle(VStream, PartPath(VSheet.Index));
      end;
    finally
      VStream.Free;
    end;
  end;
end;

procedure TXlsxWriteTarget.WriteLen(const pSheet: TXlsxTargetSheet; const pLen: TXlsxSheetLen);
begin
  WriteDurable(LenPath(pSheet.Index), TEncoding.ASCII.GetBytes(Format('%d %d %d', [pLen.Committed, pLen.Rows,
    pLen.Header])));
  pSheet.FLen := pLen;
end;

function TXlsxWriteTarget.Find(const pTable: string): TXlsxTargetSheet;
begin
  for var VSheet in FSheets do
    if SameText(VSheet.Table, pTable) then
      Exit(VSheet);
  Result := nil;
end;

procedure TXlsxWriteTarget.BeginSheet(const pTable: string; const pColumns: TArray<TPipeModColumn>);
var
  VSheet: TXlsxTargetSheet;
  VNames: TArray<string>;
  VMeta: TJSONObject;
  VHead: TBytes;
  VLen: TXlsxSheetLen;
begin
  if FSheet <> nil then
    raise TargetError(E_PROTOCOL, Format('write-begin of %s while %s is open', [PmAscii(pTable),
      PmAscii(FSheet.Table)]));
  XlsxCheckColumns(pTable, pColumns);
  VSheet := Find(pTable);
  if VSheet <> nil then
  begin
    { resume: the same columns, append after the committed length }
    if not SameColumns(VSheet.Columns, pColumns) then
      raise TargetError(E_NO_COLUMN, Format('%s was written with other columns', [PmAscii(pTable)])).At(pTable, '',
        -1, -1);
    FStream := TFileStream.Create(PartPath(VSheet.Index), fmOpenReadWrite or fmShareDenyWrite);
    if FStream.Size <> VSheet.Len.Committed then
      FStream.Size := VSheet.Len.Committed;
    FStream.Seek(0, soEnd);
  end
  else
  begin
    VNames := nil;
    for var VItem in FSheets do
      VNames := VNames + [VItem.Sheet];
    VSheet := TXlsxTargetSheet.Create;
    VSheet.FIndex := FSheets.Count + 1;
    VSheet.FTable := pTable;
    VSheet.FSheet := XlsxSheetName(pTable, VSheet.FIndex, VNames);
    VSheet.FColumns := pColumns;
    FSheets.Add(VSheet);
    if VSheet.Sheet <> pTable then
      Warn(W_SHEET_RENAMED, Format('table=%s sheet=%s', [PmAscii(pTable), PmAscii(VSheet.Sheet)]), pTable, '');
    FStream := TFileStream.Create(PartPath(VSheet.Index), fmCreate or fmShareDenyWrite);
    VHead := TEncoding.UTF8.GetBytes(XlsxSheetHead(pColumns));
    FStream.WriteBuffer(VHead[0], Length(VHead));
    FlushHandle(FStream, PartPath(VSheet.Index));
    VLen := Default(TXlsxSheetLen);
    VLen.Header := Length(VHead);
    VLen.Committed := VLen.Header;
    WriteLen(VSheet, VLen);
    VMeta := TJSONObject.Create;
    try
      VMeta.AddPair(KEY_INDEX, TJSONNumber.Create(VSheet.Index));
      VMeta.AddPair(KEY_TABLE, pTable);
      VMeta.AddPair(KEY_SHEET, VSheet.Sheet);
      VMeta.AddPair(KEY_COLUMNS, PmColumnsToJson(pColumns));
      { the mark goes last: a crash before it leaves a part without a mark, which the next open does not see }
      WriteDurable(MetaPath(VSheet.Index), TEncoding.UTF8.GetBytes(VMeta.ToJSON));
    finally
      VMeta.Free;
    end;
  end;
  FSheet := VSheet;
  FBuffer.Clear;
  FPending := 0;
  FRolledBack := False;
  FNullRows := 0;
  FNotes := nil;
  SetLength(FNotes, Length(pColumns));
end;

procedure TXlsxWriteTarget.AddRow(const pRow: TPipeModRow);
var
  VRowNo: Int64;
  VBytes: TBytes;
  VAllNull: Boolean;
begin
  if FSheet = nil then
    raise TargetError(E_PROTOCOL, 'a row outside a write');
  VRowNo := FSheet.Len.Rows + FPending;
  if VRowNo >= XLSX_MAX_DATA_ROWS then
    raise TargetError(E_LIMIT, Format('%s: a sheet holds at most %d data rows (row 1 is the header); data row %d ' +
      'does not fit', [PmAscii(FSheet.Table), XLSX_MAX_DATA_ROWS, VRowNo + 1])).At(FSheet.Table, '', -1, VRowNo);
  VBytes := TEncoding.UTF8.GetBytes(XlsxRowXml(FSheet.Table, FSheet.Columns, Integer(VRowNo) + 2, pRow, FNotes,
    VAllNull));
  if VAllNull then
    Inc(FNullRows);
  FBuffer.WriteBuffer(VBytes[0], Length(VBytes));
  Inc(FPending);
end;

procedure TXlsxWriteTarget.Commit;
var
  VLen: TXlsxSheetLen;
begin
  if FSheet = nil then
    raise TargetError(E_PROTOCOL, 'commit outside a write');
  if FPending = 0 then
    Exit;
  if FSheet.Len.Committed + FBuffer.Size + Length(XLSX_SHEET_TAIL) > XLSX_MAX_ZIP_BYTES then
  begin
    Rollback;
    raise TargetError(E_LIMIT, Format('%s: the sheet would pass the 4 GiB limit of a package without Zip64',
      [PmAscii(FSheet.Table)])).At(FSheet.Table, '', -1, FSheet.Len.Rows);
  end;
  FStream.Seek(0, soEnd);
  FStream.WriteBuffer(FBuffer.Memory^, FBuffer.Size);
  FlushHandle(FStream, PartPath(FSheet.Index));
  VLen := FSheet.Len;
  VLen.Committed := FStream.Size;
  Inc(VLen.Rows, FPending);
  WriteLen(FSheet, VLen);
  FBuffer.Clear;
  FPending := 0;
  FRolledBack := False;
end;

procedure TXlsxWriteTarget.Rollback;
begin
  FBuffer.Clear;
  FPending := 0;
  FRolledBack := True;
end;

procedure TXlsxWriteTarget.ReportNotes;
const
  NOTE_CODES: array[TXlsxCellNote] of string = ('', W_PRECISION_TEXT, W_DATE_AS_TEXT, W_TZ_AS_TEXT, W_EMPTY_STRING);
  NOTE_TEXTS: array[TXlsxCellNote] of string = ('', 'value(s) Excel cannot hold exactly written as text',
    'date(s) outside 1900-01-01 .. 9999-12-31 written as ISO text', 'value(s) with a zone written as ISO text',
    'empty string(s) written as no cell: a reader sees NULL');
begin
  for var i := 0 to High(FNotes) do
    for var VNote := Succ(xcnNone) to High(TXlsxCellNote) do
      if FNotes[i][VNote] > 0 then
        Warn(NOTE_CODES[VNote], Format('%s.%s: %d %s', [PmAscii(FSheet.Table), PmAscii(FSheet.Columns[i].Name),
          FNotes[i][VNote], NOTE_TEXTS[VNote]]), FSheet.Table, FSheet.Columns[i].Name);
  if FNullRows > 0 then
    Warn(W_NULL_ROW, Format('%s: %d row(s) with every cell NULL: a reader ends the table at an empty row',
      [PmAscii(FSheet.Table), FNullRows]), FSheet.Table, '');
end;

procedure TXlsxWriteTarget.EndSheet;
begin
  if FSheet = nil then
    Exit;
  try
    if FPending > 0 then
      Rollback; { uncommitted rows never stay }
    if not FRolledBack then
      ReportNotes;
  finally
    FreeAndNil(FStream);
    FSheet := nil;
    FNotes := nil;
  end;
end;

procedure TXlsxWriteTarget.TruncateSheet(const pTable: string);
var
  VSheet: TXlsxTargetSheet;
  VLen: TXlsxSheetLen;
  VStream: TFileStream;
begin
  if FSheet <> nil then
    raise TargetError(E_PROTOCOL, Format('truncate of %s while a write is open', [PmAscii(pTable)]));
  VSheet := Find(pTable);
  if VSheet = nil then
    raise TargetError(E_NO_TABLE, Format('%s was not written by this job', [PmAscii(pTable)])).At(pTable, '', -1, -1);
  VStream := TFileStream.Create(PartPath(VSheet.Index), fmOpenReadWrite or fmShareDenyWrite);
  try
    VStream.Size := VSheet.Len.Header;
    FlushHandle(VStream, PartPath(VSheet.Index));
  finally
    VStream.Free;
  end;
  VLen := VSheet.Len;
  VLen.Committed := VLen.Header;
  VLen.Rows := 0;
  WriteLen(VSheet, VLen);
end;

function TXlsxWriteTarget.Rows(const pTable: string): Int64;
var
  VSheet: TXlsxTargetSheet;
begin
  VSheet := Find(pTable);
  if VSheet = nil then
    raise TargetError(E_NO_TABLE, Format('%s was not written by this job', [PmAscii(pTable)])).At(pTable, '', -1, -1);
  Result := VSheet.Len.Rows;
end;

function TXlsxWriteTarget.Finish: TXlsxFinished;
var
  VSheets: TArray<TXlsxPackageSheet>;
  VItem: TXlsxPackageSheet;
  VTmp: string;
  VStream: TFileStream;
begin
  if FSheet <> nil then
    raise TargetError(E_PROTOCOL, Format('finish while %s is open', [PmAscii(FSheet.Table)]));
  VSheets := nil;
  for var VSheet in FSheets do
  begin
    VItem.Name := VSheet.Sheet;
    VItem.PartFile := PartPath(VSheet.Index);
    VItem.PartBytes := VSheet.Len.Committed;
    VSheets := VSheets + [VItem];
  end;
  VTmp := FFileName + TMP_EXT;
  VStream := TFileStream.Create(VTmp, fmCreate or fmShareExclusive);
  try
    XlsxWritePackage(VStream, VSheets);
    FlushHandle(VStream, VTmp);
  finally
    VStream.Free;
  end;
  ReplaceFile(VTmp, FFileName);
  Result := Default(TXlsxFinished);
  Result.FileName := FFileName;
  Result.Bytes := TFile.GetSize(FFileName);
  Result.Sha256 := LowerCase(THashSHA2.GetHashStringFromFile(FFileName));
end;

end.
