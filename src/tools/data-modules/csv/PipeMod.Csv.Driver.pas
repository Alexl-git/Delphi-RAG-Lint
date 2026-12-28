unit PipeMod.Csv.Driver;

{ drag-lint 1.67 lane PIPEMOD-CSV (SPEC-PIPEMOD section 8.3): the driver of dl-data-csv.exe -- a folder of UTF-8 CSV
  files in the regeneration seed dialect (DRagLint.PipeMod.CsvText), read and write-new.

  conn object keys: "directory", "encoding" (utf-8 only), "separator" (one character, default ','), "header" (default
  true).
  Table = one *.csv file directly in the directory (no recursion); its name is the file name without .csv. When an
  export.json ("dl-data export 1") lies beside the files, its tables come first with their columns, wire types and
  key; a *.csv it does not name is still a table, every column text (the seed behaviour: the sink converts). Rows come
  in file order (no order-by, no skip-rows: the skeleton reads and discards); count is a full pass.

  Read (S1): files are opened fmOpenRead or fmShareDenyNone; nothing in the folder is created or changed.

  Write-new (S2, R5): the target directory must be new or empty (it is claimed: .dl-data-job\job.id = the job id), or
  already carry this job's .dl-data-job\job.id (resume), or hold nothing but a .dl-data-job folder without a job.id
  and without table marks (the host created its journal there first; it is claimed). Anything else is
  E_TARGET_NOT_JOB_OWNED with nothing written; job.create_new (import --new) accepts only a new or empty folder.
  Write-new writes the seed dialect only (separator ',', a header row). One batch = append + FlushFileBuffers + the
  committed length recorded in .dl-data-job\<file>.len ("<committed bytes> <rows> <header bytes>", replaced
  atomically); a rollback, a reopen after a crash and truncate cut the file back to a recorded length -- the CSV
  meaning of "transaction". export.json is kept beside the files (columns, key, and after a completed table its
  rows + chain over a read-back pass with the defaults of the standalone export, so `import` verifies it). }

interface

uses
  DRagLint.PipeMod.Driver;

const
  /// <summary>The kind of this module (dl-data-csv.exe).</summary>
  CSV_KIND = 'csv';
  /// <summary>The job folder inside a write-new target (S2): job.id plus one FILE.len per written table.</summary>
  CSV_JOB_DIR = '.dl-data-job';
  /// <summary>File inside CSV_JOB_DIR naming the job that owns the target (7-bit ASCII job id).</summary>
  CSV_JOB_ID_FILE = 'job.id';

/// <summary>The driver factory of dl-data-csv (SPEC-PIPEMOD 8.3).</summary>
/// <returns>A factory making one CSV driver per call; the driver keeps the context for cancel checks and log lines.
/// </returns>
/// <remarks>Each driver serves one connection on one thread (IPipeModDriver contract).</remarks>
function CsvDriverFactory: TPipeModDriverFactory;

implementation

uses
  DRagLint.Core.DirWalk,
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.IOUtils,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults,
  DRagLint.Core.Model, // dl:ok uses-global-census@744f -- REVIEWED 2026-12-05 v167 PIPEMOD-CSV: constants only (protocol names, defaults, version), no global variable
  DRagLint.PipeMod.Protocol, // dl:ok uses-global-census@de31 -- REVIEWED 2026-12-05 v167 PIPEMOD-CSV: constants only (protocol names, defaults, version), no global variable
  DRagLint.PipeMod.Wire,
  DRagLint.PipeMod.CsvText, // dl:ok uses-global-census@cca5 -- REVIEWED 2026-12-05 v167 PIPEMOD-CSV: constants only (protocol names, defaults, version), no global variable
  DRagLint.PipeMod.ModuleMain; // dl:ok uses-global-census@ace6 -- REVIEWED 2026-12-05 v167 PIPEMOD-CSV: constants only (protocol names, defaults, version), no global variable

const
  CSV_EXT = '.csv';
  LEN_EXT = '.len';
  TMP_EXT = '.tmp';
  KEY_DIRECTORY = 'directory';
  KEY_ENCODING = 'encoding';
  KEY_SEPARATOR = 'separator';
  KEY_HEADER = 'header';
  KEY_FORMAT = 'format';
  KEY_KIND = 'kind';
  KEY_MODULE_VERSION = 'module_version';
  KEY_TABLES = 'tables';
  KEY_NAME = 'name';
  KEY_FILE = 'file';
  KEY_COLUMNS = 'columns';
  KEY_KEY = 'key';
  KEY_ROWS = 'rows';
  KEY_BATCHES = 'batches';
  KEY_CHAIN = 'chain';
  KEY_BATCH_ROWS = 'batch_rows';
  KEY_MAX_BATCH_BYTES = 'max_batch_bytes';
  KEY_INLINE_BLOB = 'inline_blob';
  ENCODING_UTF8 = 'utf-8';
  ENCODING_UTF8_SHORT = 'utf8';
  TABLE_KIND_FILE = 'file';
  NATIVE_TEXT = 'csv text';
  NO_HEADER_PREFIX = 'c';
  CHARSET_UTF8 = 'UTF8';
  SERVER_PREFIX = 'csv:';
  DRIVER_NAME = 'UTF-8 CSV (seed dialect)';
  CANCEL_MASK = 1023; { check the cancel flag every 1024 records of a pass }
  LEN_FIELDS = 3;

type
  { the durable mark of a written table }
  TCsvLen = record
    Committed: Int64;
    Rows: Int64;
    Header: Int64;
  end;

  { one table of the folder }
  TCsvTable = class
  private
    FName: string;
    FFileName: string;
    FColumns: TArray<TPipeModColumn>;
    FKey: TArray<string>;
    FTyped: Boolean;
    FEntry: TJSONObject;
  public
    property Name: string read FName write FName;
    property FileName: string read FFileName write FFileName;
    property Columns: TArray<TPipeModColumn> read FColumns write FColumns;
    property Key: TArray<string> read FKey write FKey;
    { True when export.json describes the table (its columns are typed) }
    property Typed: Boolean read FTyped write FTyped;
    { the export.json entry (owned by the root object), nil for a loose file }
    property Entry: TJSONObject read FEntry write FEntry;
  end;

  { one delivered column of a read: its description and its field index in the record }
  TCsvSlot = record
    Column: TPipeModColumn;
    Field: Integer;
  end;

  TCsvDriver = class(TInterfacedObject, IPipeModDriver, IPipeModFieldMeta) // dl:ok god-class@3ff0, high-response@3ff0 -- REVIEWED 2026-12-05 v167 PIPEMOD-CSV: one IPipeModDriver (17 methods) plus the folder / mark helpers of that one connection; a split would only move private state between classes
  private
    FContext: IPipeModContext;
    FDir: string;
    FSeparator: Char;
    FHeader: Boolean;
    FWrite: Boolean;
    FExport: TJSONObject;
    FTables: TObjectList<TCsvTable>;
    FReader: TPipeModCsvReader;
    FReadTable: TCsvTable;
    FReadSlots: TArray<TCsvSlot>;
    FReadWidth: Integer;
    FReadRow: Int64;
    FWriteTable: TCsvTable;
    FWriteStream: TFileStream;
    FWriter: TPipeModCsvWriter;
    FWriteColumns: TArray<TPipeModColumn>;
    FFields: TArray<TPipeModCsvField>;
    FCommitted: TCsvLen;
    FPending: Integer;
    FRolledBack: Boolean;
    function JobDir: string;
    function FilePath(const pTable: TCsvTable): string;
    function LenPath(const pTable: TCsvTable): string;
    function ExportPath: string;
    procedure ClaimTarget(const pJob: TPipeModJob);
    procedure LoadExport;
    procedure ScanLooseFiles;
    procedure Recover;
    procedure SaveExport;
    function FindTable(const pName: string): TCsvTable;
    function RequireTable(const pName: string): TCsvTable;
    function FindFile(const pFileName: string): TCsvTable;
    function TableColumns(const pTable: TCsvTable): TArray<TPipeModColumn>;
    function OpenReader(const pTable: TCsvTable): TPipeModCsvReader;
    function TryReadLen(const pTable: TCsvTable; out pLen: TCsvLen): Boolean;
    procedure WriteLen(const pTable: TCsvTable; const pLen: TCsvLen);
    function AddWrittenTable(const pName: string; const pColumns: TArray<TPipeModColumn>): TCsvTable;
    procedure CreateTableFile(const pTable: TCsvTable; out pLen: TCsvLen);
    procedure FinishTable(const pTable: TCsvTable);
    procedure CheckCancel(pRecords: Int64; const pTable: string);
  public
    constructor Create(const pContext: IPipeModContext);
    destructor Destroy; override;
    function Kind: string;
    function Caps: TArray<string>;
    function Info: TPipeModDriverInfo;
    function Open(const pConn: TJSONObject; pWrite: Boolean; const pJob: TPipeModJob): TPipeModOpenInfo;
    function ListTables: TArray<TPipeModTable>;
    function Describe(const pTable: string): TPipeModTableInfo;
    { IPipeModFieldMeta (revision 2) }
    function DescribeMeta(const pTable: string): TPipeModTableMeta;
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

{ ---- helpers ---- }

function CsvError(const pCode, pMsg: string): EPipeModError;
begin
  Result := EPipeModError.CreateCode(pCode, pMsg);
end;

{ The file name of a table: the same mapping as the standalone export (ModuleMain.SafeFileName). }
function SafeFileName(const pTable: string): string;
begin
  Result := pTable;
  for var i := 1 to Length(Result) do
    if CharInSet(Result[i], ['\', '/', ':', '*', '?', '"', '<', '>', '|']) or (Result[i] < ' ') then
      Result[i] := '_';
  Result := Result + CSV_EXT;
end;

procedure SetPair(const pObject: TJSONObject; const pKey: string; const pValue: TJSONValue);
begin
  pObject.RemovePair(pKey).Free;
  pObject.AddPair(pKey, pValue);
end;

function SameColumns(const pA, pB: TArray<TPipeModColumn>): Boolean;
begin
  if Length(pA) <> Length(pB) then
    Exit(False);
  for var i := 0 to High(pA) do
    if not SameText(pA[i].Name, pB[i].Name) or (pA[i].Wire <> pB[i].Wire) then
      Exit(False);
  Result := True;
end;

function KeyNames(const pColumns: TArray<TPipeModColumn>): TArray<string>;
begin
  Result := nil;
  for var VColumn in pColumns do
    if VColumn.Key then
      Result := Result + [VColumn.Name];
end;

procedure FlushHandle(const pStream: THandleStream; const pWhat: string);
begin
  if not FlushFileBuffers(pStream.Handle) then
    raise CsvError(E_INTERNAL, Format('FlushFileBuffers on %s: %s', [PmAscii(pWhat), SysErrorMessage(GetLastError)]));
end;

{ Writes a small file so that a crash leaves either the old or the new content: temp file, flush, rename. }
procedure WriteDurable(const pPath: string; const pBytes: TBytes);
var
  VTmp: string;
  VStream: TFileStream;
begin
  VTmp := pPath + TMP_EXT;
  VStream := TFileStream.Create(VTmp, fmCreate or fmShareExclusive);
  try
    if Length(pBytes) > 0 then
      VStream.WriteBuffer(pBytes[0], Length(pBytes));
    FlushHandle(VStream, VTmp);
  finally
    VStream.Free;
  end;
  if not MoveFileEx(PChar(VTmp), PChar(pPath), MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
    raise CsvError(E_INTERNAL, Format('cannot replace %s: %s', [PmAscii(pPath), SysErrorMessage(GetLastError)]));
end;

{ ---- TCsvDriver ---- }

constructor TCsvDriver.Create(const pContext: IPipeModContext);
begin
  inherited Create;
  FContext := pContext;
  FTables := TObjectList<TCsvTable>.Create(True);
  FSeparator := PM_CSV_SEPARATOR;
  FHeader := True;
end;

destructor TCsvDriver.Destroy;
begin
  { no rollback here: bytes after the committed length are cut when the job reopens the target (a crash is the same) }
  FWriter.Free;
  FWriteStream.Free;
  FReader.Free;
  FTables.Free;
  FExport.Free;
  inherited;
end;

function TCsvDriver.Kind: string;
begin
  Result := CSV_KIND;
end;

function TCsvDriver.Caps: TArray<string>;
begin
  Result := [PM_CAP_READ, PM_CAP_WRITE_NEW, PM_CAP_COUNT_EXACT, PM_CAP_BLOB_STREAM, PM_CAP_TRUNCATE, PM_CAP_FIELD_META];
end;

function TCsvDriver.Info: TPipeModDriverInfo;
begin
  Result := Default(TPipeModDriverInfo);
  Result.Name := DRIVER_NAME;
  Result.Version := DRAGLINT_VERSION;
end;

function TCsvDriver.JobDir: string;
begin
  Result := TPath.Combine(FDir, CSV_JOB_DIR);
end;

function TCsvDriver.FilePath(const pTable: TCsvTable): string;
begin
  Result := TPath.Combine(FDir, pTable.FileName);
end;

function TCsvDriver.LenPath(const pTable: TCsvTable): string;
begin
  Result := TPath.Combine(JobDir, pTable.FileName + LEN_EXT);
end;

function TCsvDriver.ExportPath: string;
begin
  Result := TPath.Combine(FDir, PM_EXPORT_JSON);
end;

function TCsvDriver.Open(const pConn: TJSONObject; pWrite: Boolean; const pJob: TPipeModJob): TPipeModOpenInfo;
var
  VEncoding, VSeparator: string;
begin
  FDir := PmStr(pConn, KEY_DIRECTORY);
  if FDir = '' then
    raise CsvError(E_OPEN, 'conn has no "directory"');
  try
    FDir := TPath.GetFullPath(FDir);
  except
    on E: Exception do
      Exception.RaiseOuterException(CsvError(E_OPEN, Format('directory %s: %s', [PmAscii(FDir), PmAscii(E.Message)])));
  end;
  VEncoding := PmStr(pConn, KEY_ENCODING, ENCODING_UTF8);
  if not SameText(VEncoding, ENCODING_UTF8) and not SameText(VEncoding, ENCODING_UTF8_SHORT) then
    raise CsvError(E_OPEN, Format('encoding "%s" is not supported: the CSV module reads and writes UTF-8 only',
      [PmAscii(VEncoding)]));
  VSeparator := PmStr(pConn, KEY_SEPARATOR, PM_CSV_SEPARATOR);
  if (Length(VSeparator) <> 1) or CharInSet(VSeparator[1], ['"', #10, #13]) then
    raise CsvError(E_OPEN, Format('separator "%s" must be one character other than a quote or a line break',
      [PmAscii(VSeparator)]));
  FSeparator := VSeparator[1];
  FHeader := PmBool(pConn, KEY_HEADER, True);
  if pWrite then
  begin
    if (FSeparator <> PM_CSV_SEPARATOR) or not FHeader then
      raise CsvError(E_OPEN, 'write-new writes the seed dialect only (separator ",", a header row)');
    ClaimTarget(pJob);
  end
  else if not TDirectory.Exists(FDir) then
    raise CsvError(E_OPEN, Format('directory %s does not exist', [PmAscii(FDir)]));
  FWrite := pWrite;
  LoadExport;
  if pWrite then
    Recover;
  ScanLooseFiles;
  Result := Default(TPipeModOpenInfo);
  Result.ReadOnly := not pWrite;
  Result.Server := SERVER_PREFIX + FDir;
  Result.Charset := CHARSET_UTF8;
end;

procedure TCsvDriver.ClaimTarget(const pJob: TPipeModJob);
var
  VIdFile: string;
  VHostOnly: Boolean;
begin
  if Trim(pJob.Id) = '' then
    raise CsvError(E_TARGET_NOT_JOB_OWNED, 'write-new needs a job id (S2)');
  VIdFile := TPath.Combine(JobDir, CSV_JOB_ID_FILE);
  if TDirectory.Exists(FDir) and not TDirectory.IsEmpty(FDir) then
  begin
    if TFile.Exists(VIdFile) then
    begin
      if pJob.CreateNew or (Trim(TFile.ReadAllText(VIdFile, TEncoding.ASCII)) <> pJob.Id) then
        raise CsvError(E_TARGET_NOT_JOB_OWNED, Format('directory %s is owned by another job (or exists: create-new)',
          [PmAscii(FDir)]));
      Exit; { resume of this job }
    end;
    VHostOnly := not pJob.CreateNew and (Length(TDirectory.GetFiles(FDir)) = 0) and
      (Length(TDirectory.GetDirectories(FDir)) = 1) and TDirectory.Exists(JobDir) and
      (Length(TDirectory.GetFiles(JobDir, '*' + LEN_EXT)) = 0);
    if not VHostOnly then
      raise CsvError(E_TARGET_NOT_JOB_OWNED, Format('directory %s is not empty and not owned by job %s',
        [PmAscii(FDir), PmAscii(pJob.Id)]));
  end;
  CreateFolderIfMissing(JobDir);
  WriteDurable(VIdFile, TEncoding.ASCII.GetBytes(pJob.Id));
end;

procedure TCsvDriver.LoadExport;
var
  VValue, VTables: TJSONValue;
  VTable: TCsvTable;
  VEntry: TJSONObject;
begin
  FTables.Clear;
  FreeAndNil(FExport);
  if not TFile.Exists(ExportPath) then
    Exit;
  VValue := TJSONObject.ParseJSONValue(TFile.ReadAllText(ExportPath, TEncoding.UTF8));
  if (VValue is not TJSONObject) or (PmStr(TJSONObject(VValue), KEY_FORMAT) <> PM_EXPORT_FORMAT) then
  begin
    VValue.Free;
    raise CsvError(E_OPEN, Format('%s in %s is not a "%s" descriptor', [PM_EXPORT_JSON, PmAscii(FDir),
      PM_EXPORT_FORMAT]));
  end;
  FExport := TJSONObject(VValue);
  VTables := FExport.GetValue(KEY_TABLES);
  if VTables is not TJSONArray then
    raise CsvError(E_OPEN, Format('%s has no "tables" array', [PM_EXPORT_JSON]));
  for var VItem in TJSONArray(VTables) do
  begin
    if VItem is not TJSONObject then
      raise CsvError(E_OPEN, Format('%s: a table entry is not an object', [PM_EXPORT_JSON]));
    VEntry := TJSONObject(VItem);
    VTable := TCsvTable.Create;
    FTables.Add(VTable);
    VTable.Name := PmStr(VEntry, KEY_NAME);
    VTable.FileName := PmStr(VEntry, KEY_FILE, SafeFileName(VTable.Name));
    VTable.Typed := True;
    VTable.Entry := VEntry;
    if (VTable.Name = '') or not SameText(ExtractFileName(VTable.FileName), VTable.FileName) or
      (VTable.FileName = '') then
      raise CsvError(E_OPEN, Format('%s: table "%s" names no file in the folder ("%s")', [PM_EXPORT_JSON,
        PmAscii(VTable.Name), PmAscii(VTable.FileName)]));
    try
      VTable.Columns := PmColumnsFromJson(VEntry, KEY_COLUMNS);
      VTable.Key := PmStrArray(VEntry, KEY_KEY);
    except
      on E: EPipeModError do
        Exception.RaiseOuterException(CsvError(E_OPEN, Format('%s: table %s: %s', [PM_EXPORT_JSON, PmAscii(VTable.Name), E.Message])));
    end;
    if VTable.Columns = nil then
      raise CsvError(E_OPEN, Format('%s: table %s has no columns', [PM_EXPORT_JSON, PmAscii(VTable.Name)]));
  end;
end;

procedure TCsvDriver.ScanLooseFiles;
var
  VLoose: TList<TCsvTable>;
  VTable: TCsvTable;
  VName: string;
begin
  if not TDirectory.Exists(FDir) then
    Exit;
  VLoose := TList<TCsvTable>.Create;
  try
    for var VPath in TDirectory.GetFiles(FDir, '*' + CSV_EXT) do
    begin
      { '*.csv' also matches 8.3 aliases such as x.csvx: the extension must be exactly .csv }
      if not SameText(ExtractFileExt(VPath), CSV_EXT) or (FindFile(ExtractFileName(VPath)) <> nil) then
        Continue;
      VName := ChangeFileExt(ExtractFileName(VPath), '');
      if FindTable(VName) <> nil then
        Continue;
      VTable := TCsvTable.Create;
      VTable.Name := VName;
      VTable.FileName := ExtractFileName(VPath);
      VLoose.Add(VTable);
    end;
    VLoose.Sort(TComparer<TCsvTable>.Construct(
      function(const pLeft, pRight: TCsvTable): Integer
      begin
        Result := CompareText(pLeft.Name, pRight.Name);
      end));
    for var VItem in VLoose do
      FTables.Add(VItem);
  finally
    VLoose.Free;
  end;
end;

procedure TCsvDriver.Recover;
var
  VLen: TCsvLen;
  VStream: TFileStream;
begin
  for var VTable in FTables do
    if TryReadLen(VTable, VLen) then
    begin
      if not TFile.Exists(FilePath(VTable)) then
        raise CsvError(E_OPEN, Format('%s: the committed file %s is missing', [PmAscii(VTable.Name),
          PmAscii(VTable.FileName)]));
      VStream := TFileStream.Create(FilePath(VTable), fmOpenReadWrite or fmShareDenyWrite);
      try
        if VStream.Size < VLen.Committed then
          raise CsvError(E_OPEN, Format('%s: %s holds %d byte(s), %d were committed', [PmAscii(VTable.Name),
            PmAscii(VTable.FileName), VStream.Size, VLen.Committed]));
        if VStream.Size > VLen.Committed then
        begin
          FContext.Log(Format('csv: %s: cut %d uncommitted byte(s)', [PmAscii(VTable.Name),
            VStream.Size - VLen.Committed]));
          VStream.Size := VLen.Committed;
          FlushHandle(VStream, VTable.FileName);
        end;
      finally
        VStream.Free;
      end;
    end;
end;

procedure TCsvDriver.SaveExport;
begin
  WriteDurable(ExportPath, TEncoding.UTF8.GetBytes(FExport.Format(2)));
end;

function TCsvDriver.FindTable(const pName: string): TCsvTable;
begin
  for var VTable in FTables do
    if SameText(VTable.Name, pName) then
      Exit(VTable);
  Result := nil;
end;

function TCsvDriver.RequireTable(const pName: string): TCsvTable;
begin
  Result := FindTable(pName);
  if Result = nil then
    raise CsvError(E_NO_TABLE, Format('%s has no table %s', [PmAscii(FDir), PmAscii(pName)])).At(pName, '', -1, -1);
end;

function TCsvDriver.FindFile(const pFileName: string): TCsvTable;
begin
  for var VTable in FTables do
    if SameText(VTable.FileName, pFileName) then
      Exit(VTable);
  Result := nil;
end;

{ The field positions of the blob columns: their long base64 values stream from the file instead of being held whole
  (v167 TAILS167B B2: a 5 MiB blob peaked at 51 MiB, about 10x). }
function BlobFields(const pColumns: TArray<TPipeModColumn>): TArray<Integer>;
begin
  Result := nil;
  for var i := 0 to High(pColumns) do
    if pColumns[i].Wire = pwBlob then
      Result := Result + [i];
end;

{ Base64 characters above which a blob field streams: one group past what decodes to pInlineBlob bytes, so a blob
  that travels inline in its row keeps its text. }
function StreamMinChars(pInlineBlob: Integer): Integer;
const
  B64_GROUP_CHARS = 4;
  B64_GROUP_BYTES = 3;
begin
  Result := (Max(pInlineBlob, 0) div B64_GROUP_BYTES + 1) * B64_GROUP_CHARS;
end;

function TCsvDriver.OpenReader(const pTable: TCsvTable): TPipeModCsvReader;
var
  VStream: TFileStream;
begin
  if not TFile.Exists(FilePath(pTable)) then
    raise CsvError(E_NO_TABLE, Format('the file %s of table %s is missing', [PmAscii(pTable.FileName),
      PmAscii(pTable.Name)])).At(pTable.Name, '', -1, -1);
  try
    VStream := TFileStream.Create(FilePath(pTable), fmOpenRead or fmShareDenyNone); // dl:ok maybe-object-leak@5349 -- REVIEWED 2026-12-05 v167 PIPEMOD-CSV: the reader owns the stream from its first statement; a raising constructor runs its destructor, which frees it
  except
    on E: EFOpenError do
      Exception.RaiseOuterException(CsvError(E_OPEN, Format('%s: %s', [PmAscii(pTable.FileName), PmAscii(E.Message)]))
        .At(pTable.Name, '', -1, -1));
  end;
  try
    Result := TPipeModCsvReader.Create(VStream, True, pTable.Typed or FHeader, FSeparator);
  except
    on E: EPipeModError do
    begin
      E.At(pTable.Name, E.Column, -1, -1);
      raise;
    end;
  end;
end;

function TCsvDriver.TableColumns(const pTable: TCsvTable): TArray<TPipeModColumn>;
var
  VReader: TPipeModCsvReader;
  VNames: TArray<string>;
  VFields: TArray<TPipeModCsvField>;
  VColumn: TPipeModColumn;
begin
  if pTable.Typed then
    Exit(pTable.Columns);
  VReader := OpenReader(pTable);
  try
    if FHeader then
      VNames := VReader.Header
    else
    begin
      VNames := nil;
      if VReader.ReadRecord(VFields) then
        for var i := 1 to Length(VFields) do
          VNames := VNames + [NO_HEADER_PREFIX + IntToStr(i)];
    end;
  finally
    VReader.Free;
  end;
  Result := nil;
  for var VName in VNames do
  begin
    VColumn := Default(TPipeModColumn);
    VColumn.Name := VName;
    VColumn.Wire := pwText;
    VColumn.Native := NATIVE_TEXT;
    VColumn.Nullable := True;
    VColumn.Charset := CHARSET_UTF8;
    Result := Result + [VColumn];
  end;
end;

function TCsvDriver.ListTables: TArray<TPipeModTable>;
var
  VItem: TPipeModTable;
begin
  Result := nil;
  for var VTable in FTables do
  begin
    VItem.Name := VTable.Name;
    VItem.Kind := TABLE_KIND_FILE;
    VItem.Rows := -1;
    Result := Result + [VItem];
  end;
end;

function TCsvDriver.Describe(const pTable: string): TPipeModTableInfo;
var
  VTable: TCsvTable;
begin
  VTable := RequireTable(pTable);
  Result := Default(TPipeModTableInfo);
  Result.Columns := TableColumns(VTable);
  Result.Key := VTable.Key;
  Result.Rows := -1;
end;

{ revision 2, cap field-meta: label = the header text (the column name), table_meta.label = the file name without
  .csv, source = the file path. A typed table (export.json) states its declared types and sizes and needs no scan; a
  loose file's columns are all text of size 0, so one read-only streaming pass measures max_chars per column (the
  longest value in characters; NULL and '' count 0) and scanned_rows. }
function TCsvDriver.DescribeMeta(const pTable: string): TPipeModTableMeta;
var
  VTable: TCsvTable;
  VReader: TPipeModCsvReader;
  VFields: TArray<TPipeModCsvField>;
  VMax: TArray<Integer>;
  VRows: Int64;
begin
  VTable := RequireTable(pTable);
  Result := Default(TPipeModTableMeta);
  Result.Info := Describe(pTable);
  Result.TableLabel := TPath.GetFileNameWithoutExtension(VTable.FileName);
  Result.Source := FilePath(VTable);
  SetLength(Result.Columns, Length(Result.Info.Columns));
  for var i := 0 to High(Result.Columns) do
  begin
    Result.Columns[i] := TPipeModColumnMeta.Empty;
    Result.Columns[i].SourceLabel := Result.Info.Columns[i].Name;
  end;
  if VTable.Typed then
    Exit;
  SetLength(VMax, Length(Result.Columns));
  VRows := 0;
  VReader := OpenReader(VTable);
  try
    while VReader.ReadRecord(VFields) do
    begin
      Inc(VRows);
      CheckCancel(VRows, VTable.Name);
      for var i := 0 to Min(High(VFields), High(VMax)) do
        if not VFields[i].IsNull then
          VMax[i] := Max(VMax[i], Length(VFields[i].Text));
    end;
  finally
    VReader.Free;
  end;
  for var i := 0 to High(Result.Columns) do
  begin
    Result.Columns[i].MaxChars := VMax[i];
    Result.Columns[i].ScannedRows := VRows;
  end;
end;

procedure TCsvDriver.CheckCancel(pRecords: Int64; const pTable: string);
begin
  if ((pRecords and CANCEL_MASK) = 0) and FContext.Cancelled then
    raise CsvError(E_CANCELLED, Format('%s: cancelled after %d record(s)', [PmAscii(pTable), pRecords])).At(pTable,
      '', -1, pRecords);
end;

function TCsvDriver.Count(const pTable: string): Int64;
var
  VTable: TCsvTable;
  VReader: TPipeModCsvReader;
  VFields: TArray<TPipeModCsvField>;
begin
  VTable := RequireTable(pTable);
  Result := 0;
  VReader := OpenReader(VTable);
  try
    if VTable.Typed then
      VReader.StreamBase64Fields(BlobFields(VTable.Columns), StreamMinChars(PM_DEFAULT_INLINE_BLOB));
    try
      CheckCancel(Result, VTable.Name);
      while VReader.ReadRecord(VFields) do
      begin
        Inc(Result);
        CheckCancel(Result, VTable.Name);
      end;
    except
      on E: EPipeModError do
      begin
        if E.Table = '' then
          E.At(VTable.Name, E.Column, -1, Result);
        raise;
      end;
    end;
  finally
    VReader.Free;
  end;
end;

procedure TCsvDriver.BeginRead(const pRequest: TPipeModRead; out pColumns: TArray<TPipeModColumn>);
var
  VTable: TCsvTable;
  VAll: TArray<TPipeModColumn>;
  VSlot: TCsvSlot;
  VSlots: TArray<TCsvSlot>;
begin
  EndRead;
  VTable := RequireTable(pRequest.Table);
  VAll := TableColumns(VTable);
  VSlots := nil;
  if pRequest.Columns = nil then
    for var i := 0 to High(VAll) do
    begin
      VSlot.Column := VAll[i];
      VSlot.Field := i;
      VSlots := VSlots + [VSlot];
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
        raise CsvError(E_NO_COLUMN, Format('%s has no column %s', [PmAscii(VTable.Name),
          PmAscii(VWanted.Name)])).At(VTable.Name, VWanted.Name, -1, -1);
      VSlots := VSlots + [VSlot];
    end;
  pColumns := nil;
  for var VItem in VSlots do
    pColumns := pColumns + [VItem.Column];
  FReader := OpenReader(VTable);
  if VTable.Typed then
  begin
    if Length(FReader.Header) <> Length(VAll) then
      raise CsvError(E_NO_COLUMN, Format('%s: the header of %s has %d column(s), %s names %d', [PmAscii(VTable.Name),
        PmAscii(VTable.FileName), Length(FReader.Header), PM_EXPORT_JSON, Length(VAll)])).At(VTable.Name, '', -1, -1);
    for var i := 0 to High(VAll) do
      if not SameText(FReader.Header[i], VAll[i].Name) then
        raise CsvError(E_NO_COLUMN, Format('%s: header column %d is %s, %s says %s', [PmAscii(VTable.Name), i + 1,
          PmAscii(FReader.Header[i]), PM_EXPORT_JSON, PmAscii(VAll[i].Name)])).At(VTable.Name, VAll[i].Name, -1, -1);
  end;
  FReader.StreamBase64Fields(BlobFields(VAll), StreamMinChars(pRequest.InlineBlob));
  FReadTable := VTable;
  FReadSlots := VSlots;
  FReadWidth := Length(VAll);
  FReadRow := 0;
end;

function TCsvDriver.ReadRow(out pRow: TPipeModRow): Boolean;
var
  VFields: TArray<TPipeModCsvField>;
  VSlot: TCsvSlot;
begin
  pRow := nil;
  if FReader = nil then
    raise CsvError(E_PROTOCOL, 'ReadRow outside a read');
  try
    if not FReader.ReadRecord(VFields) then
      Exit(False);
  except
    on E: EPipeModError do
    begin
      E.At(FReadTable.Name, E.Column, -1, FReadRow);
      raise;
    end;
  end;
  if Length(VFields) <> FReadWidth then
    raise CsvError(E_ROW, Format('%s: record %d has %d field(s), the table %d', [PmAscii(FReadTable.Name),
      FReadRow + 1, Length(VFields), FReadWidth])).At(FReadTable.Name, '', -1, FReadRow);
  SetLength(pRow, Length(FReadSlots));
  for var i := 0 to High(FReadSlots) do
  begin
    VSlot := FReadSlots[i];
    try
      pRow[i] := PmValueOfCsv(VSlot.Column, VFields[VSlot.Field]);
    except
      on E: EPipeModError do
      begin
        E.At(FReadTable.Name, VSlot.Column.Name, -1, FReadRow);
        raise;
      end;
    end;
  end;
  Inc(FReadRow);
  Result := True;
end;

procedure TCsvDriver.EndRead;
begin
  FreeAndNil(FReader);
  FReadTable := nil;
  FReadSlots := nil;
end;

function TCsvDriver.TryReadLen(const pTable: TCsvTable; out pLen: TCsvLen): Boolean;
var
  VParts: TArray<string>;
begin
  pLen := Default(TCsvLen);
  if (FDir = '') or not TFile.Exists(LenPath(pTable)) then
    Exit(False);
  VParts := Trim(TFile.ReadAllText(LenPath(pTable), TEncoding.ASCII)).Split([' ']);
  if (Length(VParts) <> LEN_FIELDS) or not TryStrToInt64(VParts[0], pLen.Committed) or
    not TryStrToInt64(VParts[1], pLen.Rows) or not TryStrToInt64(VParts[2], pLen.Header) then
    raise CsvError(E_OPEN, Format('%s: the mark %s is damaged', [PmAscii(pTable.Name),
      PmAscii(pTable.FileName + LEN_EXT)]));
  Result := True;
end;

procedure TCsvDriver.WriteLen(const pTable: TCsvTable; const pLen: TCsvLen);
begin
  WriteDurable(LenPath(pTable), TEncoding.ASCII.GetBytes(Format('%d %d %d', [pLen.Committed, pLen.Rows,
    pLen.Header])));
end;

function TCsvDriver.AddWrittenTable(const pName: string; const pColumns: TArray<TPipeModColumn>): TCsvTable;
var
  VEntry: TJSONObject;
begin
  if FExport = nil then
  begin
    FExport := TJSONObject.Create;
    FExport.AddPair(KEY_FORMAT, PM_EXPORT_FORMAT);
    FExport.AddPair(KEY_KIND, CSV_KIND);
    FExport.AddPair(KEY_MODULE_VERSION, DRAGLINT_VERSION);
    FExport.AddPair(KEY_TABLES, TJSONArray.Create);
  end;
  Result := FindTable(pName);
  if Result = nil then
  begin
    Result := TCsvTable.Create;
    FTables.Add(Result);
    Result.Name := pName;
    Result.FileName := SafeFileName(pName);
  end;
  if Result.Entry = nil then
  begin
    VEntry := TJSONObject.Create;
    (FExport.GetValue(KEY_TABLES) as TJSONArray).AddElement(VEntry);
    Result.Entry := VEntry;
  end;
  Result.Typed := True;
  Result.Columns := pColumns;
  Result.Key := KeyNames(pColumns);
  for var VKey in [KEY_BATCHES, KEY_CHAIN, KEY_BATCH_ROWS, KEY_MAX_BATCH_BYTES, KEY_INLINE_BLOB] do
    Result.Entry.RemovePair(VKey).Free;
  SetPair(Result.Entry, KEY_NAME, TJSONString.Create(pName));
  SetPair(Result.Entry, KEY_FILE, TJSONString.Create(Result.FileName));
  SetPair(Result.Entry, KEY_COLUMNS, PmColumnsToJson(pColumns));
  SetPair(Result.Entry, KEY_KEY, PmStrArrayJson(Result.Key));
  SetPair(Result.Entry, KEY_ROWS, TJSONNumber.Create(0));
end;

procedure TCsvDriver.CreateTableFile(const pTable: TCsvTable; out pLen: TCsvLen);
var
  VWriter: TPipeModCsvWriter;
  VNames: TArray<string>;
begin
  FWriteStream := TFileStream.Create(FilePath(pTable), fmCreate or fmShareDenyWrite);
  VNames := nil;
  for var VColumn in pTable.Columns do
    VNames := VNames + [VColumn.Name];
  VWriter := TPipeModCsvWriter.Create(FWriteStream, False);
  try
    VWriter.WriteHeader(VNames);
  finally
    VWriter.Free;
  end;
  FlushHandle(FWriteStream, pTable.FileName);
  pLen := Default(TCsvLen);
  pLen.Header := FWriteStream.Size;
  pLen.Committed := pLen.Header;
  WriteLen(pTable, pLen);
end;

procedure TCsvDriver.BeginWrite(const pRequest: TPipeModWrite);
var
  VTable, VOther: TCsvTable;
  VLen: TCsvLen;
begin
  if not FWrite then
    raise CsvError(E_READ_ONLY, 'the connection was opened for read').At(pRequest.Table, '', -1, -1);
  if FWriteTable <> nil then
    raise CsvError(E_PROTOCOL, Format('write-begin of %s while %s is open', [PmAscii(pRequest.Table),
      PmAscii(FWriteTable.Name)]));
  if pRequest.Columns = nil then
    raise CsvError(E_NO_COLUMN, Format('%s: a write needs columns', [PmAscii(pRequest.Table)]));
  for var VColumn in pRequest.Columns do
    if VColumn.Wire = pwUnsupported then
      raise CsvError(E_TYPE_UNSUPPORTED, Format('%s.%s: type %s has no wire type', [PmAscii(pRequest.Table),
        PmAscii(VColumn.Name), PmAscii(VColumn.Native)])).At(pRequest.Table, VColumn.Name, -1, -1);
  VTable := FindTable(pRequest.Table);
  if (VTable <> nil) and TryReadLen(VTable, VLen) then
  begin
    { resume: the same columns, append after the committed length }
    if not VTable.Typed or not SameColumns(VTable.Columns, pRequest.Columns) then
      raise CsvError(E_NO_COLUMN, Format('%s was written with other columns', [PmAscii(VTable.Name)])).At(
        VTable.Name, '', -1, -1);
    FWriteStream := TFileStream.Create(FilePath(VTable), fmOpenReadWrite or fmShareDenyWrite);
    if FWriteStream.Size <> VLen.Committed then
      FWriteStream.Size := VLen.Committed;
    FWriteStream.Seek(0, soEnd);
  end
  else
  begin
    VOther := FindFile(SafeFileName(pRequest.Table));
    if (VOther <> nil) and not SameText(VOther.Name, pRequest.Table) then
      raise CsvError(E_NO_TABLE, Format('%s: the file %s already holds table %s', [PmAscii(pRequest.Table),
        PmAscii(SafeFileName(pRequest.Table)), PmAscii(VOther.Name)])).At(pRequest.Table, '', -1, -1);
    VTable := AddWrittenTable(pRequest.Table, pRequest.Columns);
    SaveExport;
    CreateTableFile(VTable, VLen);
  end;
  FWriter := TPipeModCsvWriter.Create(FWriteStream, False);
  FWriteTable := VTable;
  FWriteColumns := pRequest.Columns;
  SetLength(FFields, Length(FWriteColumns));
  FCommitted := VLen;
  FPending := 0;
  FRolledBack := False;
end;

procedure TCsvDriver.WriteRow(const pRow: TPipeModRow);
var
  VRowNo: Int64;
begin
  if FWriter = nil then
    raise CsvError(E_PROTOCOL, 'WriteRow outside a write');
  VRowNo := FCommitted.Rows + FPending;
  if Length(pRow) <> Length(FWriteColumns) then
    raise CsvError(E_ROW, Format('%s: a row of %d value(s), the table has %d column(s)', [PmAscii(FWriteTable.Name),
      Length(pRow), Length(FWriteColumns)])).At(FWriteTable.Name, '', -1, VRowNo);
  for var i := 0 to High(FWriteColumns) do
  begin
    try
      FFields[i] := PmCsvFieldOf(FWriteColumns[i], pRow[i]);
    except
      on E: EPipeModError do
      begin
        E.At(FWriteTable.Name, FWriteColumns[i].Name, -1, VRowNo);
        raise;
      end;
    end;
    { a lone surrogate would become U+FFFD in the UTF-8 file: refuse it instead of losing the character }
    if not FFields[i].IsNull and not PmIsWellFormedUtf16(FFields[i].Text) then
      raise CsvError(E_TEXT_ENCODING, Format('%s.%s: the text is not valid UTF-16 (lone surrogate)',
        [PmAscii(FWriteTable.Name), PmAscii(FWriteColumns[i].Name)])).At(FWriteTable.Name, FWriteColumns[i].Name, -1,
        VRowNo);
  end;
  FWriter.WriteRecord(FFields);
  Inc(FPending);
end;

procedure TCsvDriver.CommitBatch;
var
  VLen: TCsvLen;
begin
  if FWriter = nil then
    raise CsvError(E_PROTOCOL, 'CommitBatch outside a write');
  if FPending = 0 then
    Exit;
  FWriter.Flush;
  FlushHandle(FWriteStream, FWriteTable.FileName);
  VLen := FCommitted;
  VLen.Committed := FWriteStream.Size;
  Inc(VLen.Rows, FPending);
  WriteLen(FWriteTable, VLen);
  FCommitted := VLen;
  FPending := 0;
  FRolledBack := False;
end;

procedure TCsvDriver.RollbackBatch;
begin
  if FWriter = nil then
    Exit;
  FreeAndNil(FWriter); { writes the buffered rows; the cut below removes them with everything else uncommitted }
  FWriteStream.Size := FCommitted.Committed;
  FWriteStream.Seek(0, soEnd);
  FlushHandle(FWriteStream, FWriteTable.FileName);
  FWriter := TPipeModCsvWriter.Create(FWriteStream, False);
  FPending := 0;
  FRolledBack := True;
end;

procedure TCsvDriver.EndWrite;
var
  VTable: TCsvTable;
  VFinish: Boolean;
begin
  if FWriteTable = nil then
    Exit;
  if FPending > 0 then
    RollbackBatch; { uncommitted rows never stay }
  VTable := FWriteTable;
  VFinish := not FRolledBack;
  try
    FreeAndNil(FWriter);
    FreeAndNil(FWriteStream);
  finally
    FWriteTable := nil;
    FWriteColumns := nil;
    FreeAndNil(FWriter);
    FreeAndNil(FWriteStream);
  end;
  if VFinish then
    FinishTable(VTable);
end;

{ After a completed table: reads the file back and records rows + the chain in export.json with the batching of the
  standalone export (batch_rows, max_batch_bytes, inline_blob defaults), so that `import --from <this folder>`
  verifies it. A count that differs from the committed rows is E_CHECKSUM. }
procedure TCsvDriver.FinishTable(const pTable: TCsvTable);
var
  VReader: TPipeModCsvReader;
  VFields: TArray<TPipeModCsvField>;
  VRow: TPipeModRow;
  VBatch: TPipeModBatchWriter;
  VChain: TPipeModChain;
  VRows, VBatches: Int64;
  VLen: TCsvLen;

  procedure Flush;
  begin
    PmSendBatch(nil, VBatch, VChain);
    Inc(VBatches);
    VBatch.Start(VBatch.Batch + 1);
  end;

begin
  TryReadLen(pTable, VLen);
  VReader := OpenReader(pTable);
  VReader.StreamBase64Fields(BlobFields(pTable.Columns), StreamMinChars(PM_DEFAULT_INLINE_BLOB));
  VBatch := TPipeModBatchWriter.Create(pTable.Columns);
  VChain := TPipeModChain.Create(pTable.Name);
  try
    VRows := 0;
    VBatches := 0;
    SetLength(VRow, Length(pTable.Columns));
    while VReader.ReadRecord(VFields) do
    begin
      for var i := 0 to High(VFields) do
        VRow[i] := PmValueOfCsv(pTable.Columns[i], VFields[i]);
      if not VBatch.AddRow(VRow) then
      begin
        Flush;
        VBatch.AddRow(VRow);
      end;
      Inc(VRows);
      if (Integer(VBatch.RowCount) >= PM_DEFAULT_BATCH_ROWS) or (VBatch.Size >= PM_DEFAULT_MAX_BATCH_BYTES) or
        VBatch.LastRowHadBlobRef then
        Flush;
    end;
    if VBatch.RowCount > 0 then
      Flush;
    if VRows <> VLen.Rows then
      raise CsvError(E_CHECKSUM, Format('%s: %d row(s) committed, %d read back from %s', [PmAscii(pTable.Name),
        VLen.Rows, VRows, PmAscii(pTable.FileName)])).At(pTable.Name, '', -1, -1);
    SetPair(pTable.Entry, KEY_ROWS, TJSONNumber.Create(VRows));
    SetPair(pTable.Entry, KEY_BATCHES, TJSONNumber.Create(VBatches));
    SetPair(pTable.Entry, KEY_CHAIN, TJSONString.Create(VChain.Hex));
    SetPair(pTable.Entry, KEY_BATCH_ROWS, TJSONNumber.Create(PM_DEFAULT_BATCH_ROWS));
    SetPair(pTable.Entry, KEY_MAX_BATCH_BYTES, TJSONNumber.Create(PM_DEFAULT_MAX_BATCH_BYTES));
    SetPair(pTable.Entry, KEY_INLINE_BLOB, TJSONNumber.Create(PM_DEFAULT_INLINE_BLOB));
    SaveExport;
  finally
    VChain.Free;
    VBatch.Free;
    VReader.Free;
  end;
end;

procedure TCsvDriver.Truncate(const pTable: string);
var
  VTable: TCsvTable;
  VLen: TCsvLen;
  VStream: TFileStream;
begin
  if not FWrite then
    raise CsvError(E_READ_ONLY, 'the connection was opened for read').At(pTable, '', -1, -1);
  if FWriteTable <> nil then
    raise CsvError(E_PROTOCOL, Format('truncate of %s while a write is open', [PmAscii(pTable)]));
  VTable := RequireTable(pTable);
  if not TryReadLen(VTable, VLen) then
    raise CsvError(E_NO_TABLE, Format('%s was not written by this job', [PmAscii(pTable)])).At(pTable, '', -1, -1);
  VStream := TFileStream.Create(FilePath(VTable), fmOpenReadWrite or fmShareDenyWrite);
  try
    VStream.Size := VLen.Header;
    FlushHandle(VStream, VTable.FileName);
  finally
    VStream.Free;
  end;
  VLen.Committed := VLen.Header;
  VLen.Rows := 0;
  WriteLen(VTable, VLen);
  for var VKey in [KEY_BATCHES, KEY_CHAIN] do
    VTable.Entry.RemovePair(VKey).Free;
  SetPair(VTable.Entry, KEY_ROWS, TJSONNumber.Create(0));
  SaveExport;
end;

procedure TCsvDriver.Close;
begin
  EndRead;
  if FWriteTable <> nil then
  begin
    RollbackBatch;
    EndWrite;
  end;
end;

function CsvDriverFactory: TPipeModDriverFactory;
begin
  Result :=
    function(const pContext: IPipeModContext): IPipeModDriver
    begin
      Result := TCsvDriver.Create(pContext);
    end;
end;

end.
