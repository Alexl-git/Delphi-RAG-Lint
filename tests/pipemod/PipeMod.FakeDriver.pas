unit PipeMod.FakeDriver;

{ drag-lint 1.67 lane PIPEMOD-CORE (SPEC-PIPEMOD section 7 item 2): TFakeDriver, the deterministic read AND write driver
  behind dl-data-fake.exe (Win64 and Win32) and the in-process conformance half. Test-only: never shipped.

  SOURCE FIXTURE (generated, never held; row number r is 1-based and equals ID):
  * ALLTYPES (key ID, 50 rows by default, conn "alltypes_rows"): ID i32 = r; C_BOOL = odd(r); C_I16 / C_I32 / C_I64 =
    min of the type at r=1, max at r=2, else r*7 / r*1000003 / r*10000000019; C_F32 = r*0.5 (0.1 at r=3);
    C_F64 = r/3 (1e300 at r=1); C_DEC = '[-]<r*12345>.<r mod 10000 as 4 digits>' (negative for odd r); C_DATE days =
    0 (0001-01-01) at r=1, 3652058 (9999-12-31) at r=2, else 730000+r; C_TIME units = 0 at r=1, 863999999 at r=2,
    else (r*1234567) mod 864000000; C_TS = days 730000+r, units (r*7654321) mod 864000000; C_TSTZ = C_TS + zone 'UTC'
    (even r) / 'Europe/Berlin' (odd r); C_TIMETZ = units of C_TS + the same zone; C_TEXT = 'row <r> ' + by r mod 4:
    0 'ascii', 1 U+00E4 U+00F6 U+00FC, 2 U+4E2D U+6587, 3 U+1F600 (and '' at r=5); C_BYTES = r mod 7 bytes, byte i =
    (r+i) mod 256; C_BLOB = r*3 bytes (r+i) mod 256, ZERO-LENGTH (a value, not NULL) at r=4; C_MEMO = 'memo <r>' CR LF
    'line2'. NULL: from r=3 on, column ((r-3) mod 16)+1 of the 16 non-key columns is NULL (so every column is NULL
    once in rows 3..18; rows 1 and 2 hold the edges and no NULL).
  * BIGBLOB (key ID, 5 rows): DATA blob = 5 MiB at r=1 (byte i = (i*31+7) mod 251, a STREAM, never held),
    zero-length at r=2, NULL at r=3, 70000 bytes at r=4, 65536 bytes (the inline edge) at r=5; bytes of r>=4 as r=1.
  * HUGE (key ID, conn "huge_rows", default 32000000 = about 3.3 GB encoded): ID i64 = r; PAD text = 90 x the letter
    chr(ord('a') + r mod 26).
  * UNICODE (key ID, 6 rows): T = 'A', U+00E9, U+4E2D, U+1F600, U+10FFFF, 'A' U+00E9 U+4E2D U+1F600 (rows 1..6).
  * NOKEY (no key, 5 rows): A i32 = r*10; B text = 'n<r>'.
  * EMPTY (key ID, 0 rows).
  * UNSUP (key ID, 2 rows): ID; ARR wire unsupported (native 'ARRAY') -- a read naming ARR is E_TYPE_UNSUPPORTED.
  * FIELDMETA (revision 2, listed only with conn "meta_fixture": true; 3 rows, ID = r, every other value NULL): the
    field-import fixture -- one column per wire type, the names 'Unit price' / 'unit-price' / '1st', and every meta key
    of cap field-meta (FieldMetaColumns). describe with meta on any other fixture table states only label = name.

  TARGET (write-new): an in-memory store, or file-backed when conn "target_dir" is set (it survives a killed module:
  the kill / resume tests). One batch = one appended record + FlushFileBuffers. A write-new target_dir must be new /
  empty, hold nothing but a .dl-data-job FOLDER without job.id (the host's journal folder), or hold
  .dl-data-job\job.id naming this job id (S2: E_TARGET_NOT_JOB_OWNED otherwise; SPEC-PIPEMOD 5.2 / 8.3: the job
  folder is a FOLDER, as in the CSV module). In write-new mode the fixture
  is hidden unless conn "fixture": true; a target table shadows a fixture table of the same name.

  FAULT SWITCHES (conn object, or the JSON in the environment variable DL_DATA_FAKE_FAULTS for the ones that act before
  open): fail_at_batch, die_at_batch, stall_at_batch, garbage_at_batch (read side: before that R frame; write side:
  before that commit -- garbage is read side only), ack_lost_at_batch (after the commit, no ack, the module dies),
  slow_ms (per row), protocol ("old" = protocol 0, "future" = protocol 2), module_version (a hello override),
  hello_ms (waits that long before the hello reply, as a program that starts slowly),
  stdout_noise (bytes that are not a frame before the hello reply), leak_password (writes the password to the
  process stderr, bypassing the skeleton's scrubber -- the C-CRED positive control), reject_row_at (the Nth row of a
  write session, 0-based, raises E_ROW). A read of ALLTYPES only: fail_row_at (the Nth row, 1-based, raises E_ROW),
  crash_row_at (the same with an error that is no module error), fail_end_read (E_ROW when the read is closed).
  Revision 2 switches: no_field_meta (pre-open: field-meta left out of the caps, the interface kept -- the C-HELLO
  control), finish_cap (pre-open: lists finish), meta_drop_column (a FIELDMETA column name left out), meta_garbage_at_column
  (the label of that 0-based FIELDMETA column becomes 'garbage' -- the C-META control), finish_corrupt (finish writes
  one byte more than it hashed -- the C-FINISH control). finish writes target_dir\fake.finished = the .rows files in
  name order. }

interface

uses
  DRagLint.PipeMod.Driver;

const
  /// <summary>Environment variable holding fault switches that act before open (JSON object).</summary>
  FAKE_FAULTS_ENV = 'DL_DATA_FAKE_FAULTS';

/// <summary>The factory of the fake driver.</summary>
/// <param name="pFaults">Fault switches as a JSON object; '' = read FAKE_FAULTS_ENV.</param>
/// <returns>The factory.</returns>
function FakeDriverFactory(const pFaults: string = ''): TPipeModDriverFactory;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.IOUtils,
  System.Math,
  System.Generics.Collections,
  System.Hash,
  DRagLint.Core.Model,
  DRagLint.PipeMod.Protocol,
  DRagLint.PipeMod.Wire,
  DRagLint.PipeMod.ModuleMain;

const
  T_ALLTYPES = 'ALLTYPES';
  T_BIGBLOB = 'BIGBLOB';
  T_HUGE = 'HUGE';
  T_UNICODE = 'UNICODE';
  T_NOKEY = 'NOKEY';
  T_EMPTY = 'EMPTY';
  T_UNSUP = 'UNSUP';
  FIXTURE: array[0..6] of string = (T_ALLTYPES, T_BIGBLOB, T_HUGE, T_UNICODE, T_NOKEY, T_EMPTY, T_UNSUP);
  DEFAULT_ALLTYPES_ROWS = 50;
  DEFAULT_HUGE_ROWS = 32000000;
  BIGBLOB_ROWS = 5;
  UNICODE_ROWS = 6;
  NOKEY_ROWS = 5;
  UNSUP_ROWS = 2;
  BIG_BLOB_BYTES = 5 * 1024 * 1024;
  OVER_INLINE_BYTES = 70000;
  INLINE_EDGE_BYTES = 65536;
  PAD_LEN = 90;
  NULL_FROM_ROW = 3;
  NON_KEY_COLUMNS = 16;
  UNITS_PER_DAY = 864000000;
  LAST_DAY = 3652058;
  BASE_DAY = 730000;
  JOB_DIR = '.dl-data-job';
  JOB_ID_FILE = 'job.id';
  ROWS_EXT = '.rows';
  COLS_EXT = '.cols.json';
  KEY_ID = 'ID';
  { revision 2: the FIELDMETA fixture (conn "meta_fixture": true) and finish }
  T_FIELDMETA = 'FIELDMETA';
  FIELDMETA_LABEL = 'FieldMeta';
  FIELDMETA_ROWS = 3;
  FIELDMETA_FIRST_MAX = 17;
  FIELDMETA_NOTES_MAX = 500;
  FIELDMETA_NAME_SIZE = 40;
  FIELDMETA_NAME_WIDTH = 25;
  FIELDMETA_CODE_SIZE = 3;
  FIELDMETA_RAW_SIZE = 16;
  FIELDMETA_AMOUNT_WIDTH = 14;
  FIELDMETA_PRICE_PRECISION = 12;
  FIELDMETA_PRICE_SCALE = 2;
  FIELDMETA_WIDE_PRECISION = 30;
  FIELDMETA_WIDE_SCALE = 4;
  FINISHED_FILE = 'fake.finished';

type
  { a FIELDMETA column with its meta }
  TFakeMetaCol = record
    Column: TPipeModColumn;
    Meta: TPipeModColumnMeta;
  end;

  TFakeColumnDef = record
    Name: string;
    Wire: TPipeModWireType;
  end;

  { one generated 5 MiB blob, delivered in pieces }
  TFakeBigBlob = class(TInterfacedObject, IPipeModBlob)
  private
    FSize: Int64;
    FPos: Int64;
  public
    constructor Create(pSize: Int64);
    function Size: Int64;
    function Read(var pBuffer; pCount: Integer): Integer;
  end;

  { a written table: committed batches (R payloads with every blob inline) }
  TFakeStoreTable = class
  public
    Columns: TArray<TPipeModColumn>;  // implementation-section record-like holder of the test fake (Inc on Rows needs a field)
    Batches: TList<TBytes>;  // implementation-section record-like holder of the test fake (Inc on Rows needs a field)
    Rows: Int64;  // implementation-section record-like holder of the test fake (Inc on Rows needs a field)
    FilePath: string;  // implementation-section record-like holder of the test fake (Inc on Rows needs a field)
    constructor Create;
    destructor Destroy; override;
  end;

  TFakeDriver = class(TInterfacedObject, IPipeModDriver, IPipeModFaultHooks, IPipeModFieldMeta, IPipeModFinisher)  // dl:ok god-class@60f3, high-response@60f3 -- v167 PIPEMOD-CORE: the fake implements the whole IPipeModDriver + IPipeModFaultHooks surface by design (test double) v167 PIPEMOD-CORE: same as god-class: one test double for the whole driver interface
  private
    FContext: IPipeModContext;
    FFaults: TJSONObject;
    FStore: TObjectDictionary<string, TFakeStoreTable>;
    FTargetDir: string;
    FWrite: Boolean;
    FShowFixture: Boolean;
    FShowMeta: Boolean;
    FOpen: Boolean;
    { read state }
    FReadTable: string;
    FReadColumns: TArray<Integer>;
    FReadDefs: TArray<TPipeModColumn>;
    FReadRow: Int64;
    FReadLast: Int64;
    FReadStore: TFakeStoreTable;
    FReadBatch: Integer;
    FReadBatchRows: TArray<TPipeModRow>;
    FReadBatchPos: Integer;
    FReadDecoder: TPipeModBatchReader;
    { write state }
    FWriteTable: TFakeStoreTable;
    FPending: TPipeModBatchWriter;
    FSessionRows: Int64;
    function Switch(const pName: string; pDefault: Int64): Int64;
    function SwitchText(const pName: string): string;
    function IsFixture(const pTable: string): Boolean;
    function FixtureColumns(const pTable: string): TArray<TPipeModColumn>;
    function FixtureRows(const pTable: string): Int64;
    function FixtureValue(const pTable: string; pColumn: Integer; pRow: Int64): TPipeModValue;
    function StoreTable(const pTable: string): TFakeStoreTable;
    procedure LoadStore;
    function FieldMetaFixture: TArray<TFakeMetaCol>;
    procedure AppendFile(const pTable: TFakeStoreTable; const pPayload: TBytes);
  public
    constructor Create(const pContext: IPipeModContext; const pFaults: string);
    destructor Destroy; override;
    { IPipeModDriver }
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
    { IPipeModFaultHooks }
    procedure AdjustHello(const pHello: TJSONObject);
    function Fault(const pPoint: string; pBatch: Int64): TPipeModFaultAction;
    { IPipeModFieldMeta (revision 2) }
    function DescribeMeta(const pTable: string): TPipeModTableMeta;
    { IPipeModFinisher (revision 2) }
    function Finish: TPipeModFinishInfo;
  end;

function Col(const pName: string; pWire: TPipeModWireType; pKey: Boolean = False): TPipeModColumn;
begin
  Result := Default(TPipeModColumn);
  Result.Name := pName;
  Result.Wire := pWire;
  Result.Native := PmWireName(pWire);
  Result.Key := pKey;
  Result.Nullable := not pKey;
  if pWire = pwUnsupported then
    Result.Native := 'ARRAY';
end;

{ ---- TFakeBigBlob ---- }

constructor TFakeBigBlob.Create(pSize: Int64);
begin
  inherited Create;
  FSize := pSize;
end;

function TFakeBigBlob.Size: Int64;
begin
  Result := FSize;
end;

function TFakeBigBlob.Read(var pBuffer; pCount: Integer): Integer;
var
  VPtr: PByte;
begin
  Result := Min(Int64(pCount), FSize - FPos);
  if Result <= 0 then
    Exit(0);
  VPtr := @pBuffer;
  for var i := 0 to Result - 1 do
    VPtr[i] := ((FPos + i) * 31 + 7) mod 251;
  Inc(FPos, Result);
end;

function BigBlobBytes(pSize: Integer): TBytes;
begin
  SetLength(Result, pSize);
  for var i := 0 to pSize - 1 do
    Result[i] := (Int64(i) * 31 + 7) mod 251;
end;

{ ---- TFakeStoreTable ---- }

constructor TFakeStoreTable.Create;
begin
  inherited Create;
  Batches := TList<TBytes>.Create;
end;

destructor TFakeStoreTable.Destroy;
begin
  Batches.Free;
  inherited;
end;

{ True when a write-new target folder may be claimed by a new job (SPEC-PIPEMOD 5.2 / 8.3, the CSV module's rule): it
  is empty, or it holds nothing but a .dl-data-job FOLDER without job.id -- the host's journal folder, created before
  the sink is opened. }
function TargetIsUnclaimed(const pDir: string): Boolean;
var
  VEntries: TArray<string>;
  VJobDir: string;
begin
  VEntries := TDirectory.GetFileSystemEntries(pDir);
  if Length(VEntries) = 0 then
    Exit(True);
  VJobDir := TPath.Combine(pDir, JOB_DIR);
  Result := (Length(VEntries) = 1) and SameText(VEntries[0], VJobDir) and TDirectory.Exists(VJobDir) and
    not TFile.Exists(TPath.Combine(VJobDir, JOB_ID_FILE));
end;

{ ---- TFakeDriver ---- }

constructor TFakeDriver.Create(const pContext: IPipeModContext; const pFaults: string);
var
  VText: string;
  VValue: TJSONValue;
begin
  inherited Create;
  FContext := pContext;
  FStore := TObjectDictionary<string, TFakeStoreTable>.Create([doOwnsValues]);
  VText := if pFaults <> '' then pFaults else GetEnvironmentVariable(FAKE_FAULTS_ENV);
  VValue := if VText <> '' then TJSONObject.ParseJSONValue(VText) else nil;
  if VValue is TJSONObject then
    FFaults := TJSONObject(VValue)
  else
  begin
    VValue.Free;
    FFaults := TJSONObject.Create;
  end;
end;

destructor TFakeDriver.Destroy;
begin
  FPending.Free;
  FReadDecoder.Free;
  FStore.Free;
  FFaults.Free;
  inherited;
end;

function TFakeDriver.Switch(const pName: string; pDefault: Int64): Int64;
begin
  Result := PmInt(FFaults, pName, pDefault);
end;

function TFakeDriver.SwitchText(const pName: string): string;
begin
  Result := PmStr(FFaults, pName);
end;

function TFakeDriver.Kind: string;
begin
  Result := 'fake';
end;

function TFakeDriver.Caps: TArray<string>;
begin
  Result := [PM_CAP_READ, PM_CAP_WRITE_NEW, PM_CAP_ORDER_BY, PM_CAP_SKIP_ROWS, PM_CAP_SNAPSHOT, PM_CAP_COUNT_EXACT,
    PM_CAP_BLOB_STREAM, PM_CAP_TRUNCATE, PM_CAP_TZ];
  { revision 2: no_field_meta drops the cap but keeps the interface (the C-HELLO positive control); finish is opt-in }
  if not PmBool(FFaults, 'no_field_meta', False) then
    Result := Result + [PM_CAP_FIELD_META];
  if PmBool(FFaults, 'finish_cap', False) then
    Result := Result + [PM_CAP_FINISH];
end;

function TFakeDriver.Info: TPipeModDriverInfo;
begin
  Result := Default(TPipeModDriverInfo);
  Result.Name := 'dl-data-fake generator';
  Result.Version := DRAGLINT_VERSION;
end;

procedure TFakeDriver.AdjustHello(const pHello: TJSONObject);
var
  VProtocol: string;
  VVersion: string;
begin
  Sleep(Switch('hello_ms', 0));
  VProtocol := SwitchText('protocol');
  if (VProtocol = 'old') or (VProtocol = 'future') then
  begin
    pHello.RemovePair('protocol').Free;
    pHello.RemovePair('protocol_min').Free;
    pHello.AddPair('protocol', TJSONNumber.Create(if VProtocol = 'old' then 0 else 2));
    pHello.AddPair('protocol_min', TJSONNumber.Create(if VProtocol = 'old' then 0 else 2));
  end;
  VVersion := SwitchText('module_version');
  if VVersion <> '' then
  begin
    pHello.RemovePair('module_version').Free;
    pHello.AddPair('module_version', VVersion);
  end;
end;

function TFakeDriver.Fault(const pPoint: string; pBatch: Int64): TPipeModFaultAction;
begin
  Result := pfNone;
  if pPoint = 'hello' then
  begin
    if PmBool(FFaults, 'stdout_noise', False) then
      Result := pfGarbage;
    Exit;
  end;
  if pPoint = 'write-ack' then
  begin
    if Switch('ack_lost_at_batch', -1) = pBatch then
      Result := pfLoseAck;
    Exit;
  end;
  if Switch('fail_at_batch', -1) = pBatch then
    Result := pfFail
  else if Switch('die_at_batch', -1) = pBatch then
    Result := pfDie
  else if Switch('stall_at_batch', -1) = pBatch then
    Result := pfStall
  else if (pPoint = 'read-batch') and (Switch('garbage_at_batch', -1) = pBatch) then
    Result := pfGarbage;
end;

function TFakeDriver.Open(const pConn: TJSONObject; pWrite: Boolean; const pJob: TPipeModJob): TPipeModOpenInfo;
var
  VJobFile: string;
  VPassword: string;
  VBytes: TBytes;
  VWritten: DWORD;
begin
  for var VPair in pConn do
  begin
    FFaults.RemovePair(VPair.JsonString.Value).Free;
    FFaults.AddPair(VPair.JsonString.Value, TJSONValue(VPair.JsonValue.Clone));
  end;
  VPassword := PmStr(pConn, 'password');
  if PmBool(pConn, 'leak_password', False) and (VPassword <> '') then
  begin
    { deliberately bypasses the skeleton's scrubber: the C-CRED positive control }
    VBytes := TEncoding.UTF8.GetBytes('fake: connecting with password ' + VPassword + #13#10);
    WriteFile(GetStdHandle(STD_ERROR_HANDLE), VBytes[0], Length(VBytes), VWritten, nil);  // dl:ok ignored-must-use-result@d092 -- REVIEWED 2026-12-05 v167 PIPEMOD-CORE: the deliberate raw password leak of the C-CRED positive control; its outcome is checked by the runner reading stderr
  end;
  FWrite := pWrite;
  FShowFixture := PmBool(pConn, 'fixture', not pWrite);
  FShowMeta := FShowFixture and PmBool(pConn, 'meta_fixture', False);
  FTargetDir := PmStr(pConn, 'target_dir');
  if FTargetDir <> '' then
  begin
    FTargetDir := TPath.GetFullPath(FTargetDir);
    VJobFile := TPath.Combine(TPath.Combine(FTargetDir, JOB_DIR), JOB_ID_FILE);
    if pWrite then
    begin
      if TDirectory.Exists(FTargetDir) and not TargetIsUnclaimed(FTargetDir) then
      begin
        if pJob.CreateNew or not TFile.Exists(VJobFile) or (Trim(TFile.ReadAllText(VJobFile)) <> pJob.Id) then
          raise EPipeModError.CreateCode(E_TARGET_NOT_JOB_OWNED, Format('target_dir %s is not empty and not owned ' +
            'by job %s', [PmAscii(FTargetDir), PmAscii(pJob.Id)]));
      end
      else
      begin
        TDirectory.CreateDirectory(TPath.GetDirectoryName(VJobFile));
        TFile.WriteAllText(VJobFile, pJob.Id, TEncoding.ASCII);
      end;
    end
    else if not TDirectory.Exists(FTargetDir) then
      raise EPipeModError.CreateCode(E_OPEN, Format('target_dir %s does not exist', [PmAscii(FTargetDir)]));
    LoadStore;
  end;
  FOpen := True;
  Result := Default(TPipeModOpenInfo);
  Result.ReadOnly := not pWrite;
  Result.Server := if FTargetDir <> '' then 'fake:' + FTargetDir else 'fake:memory';
  Result.Charset := 'UTF8';
end;

procedure TFakeDriver.LoadStore;
var
  VTable: TFakeStoreTable;
  VName: string;
  VStream: TFileStream;
  VLen: Cardinal;
  VPayload: TBytes;
  VJson: TJSONValue;
  VRows: Cardinal;
begin
  for var VFile in TDirectory.GetFiles(FTargetDir, '*' + COLS_EXT) do
  begin
    VName := TPath.GetFileName(VFile);
    VName := Copy(VName, 1, Length(VName) - Length(COLS_EXT));
    VTable := TFakeStoreTable.Create;
    FStore.AddOrSetValue(VName, VTable);
    VTable.FilePath := TPath.Combine(FTargetDir, VName + ROWS_EXT);
    VJson := TJSONObject.ParseJSONValue(TFile.ReadAllText(VFile, TEncoding.UTF8));
    try
      VTable.Columns := PmColumnsFromJson(VJson as TJSONObject, 'columns');
    finally
      VJson.Free;
    end;
    if not TFile.Exists(VTable.FilePath) then
      Continue;
    VStream := TFileStream.Create(VTable.FilePath, fmOpenRead or fmShareDenyNone);
    try
      while VStream.Read(VLen, SizeOf(VLen)) = SizeOf(VLen) do
      begin
        SetLength(VPayload, VLen);
        if (VLen = 0) or (VStream.Read(VPayload[0], VLen) <> Integer(VLen)) then
          Break; { a torn tail record (killed mid-append) is not committed }
        Move(VPayload[SizeOf(Cardinal)], VRows, SizeOf(VRows));
        VTable.Batches.Add(VPayload);
        Inc(VTable.Rows, VRows);
      end;
    finally
      VStream.Free;
    end;
  end;
end;

procedure TFakeDriver.AppendFile(const pTable: TFakeStoreTable; const pPayload: TBytes);
var
  VStream: TFileStream;
  VLen: Cardinal;
begin
  if pTable.FilePath = '' then
    Exit;
  VStream := TFileStream.Create(pTable.FilePath, (if TFile.Exists(pTable.FilePath) then fmOpenReadWrite else fmCreate) or
    fmShareDenyWrite);
  try
    VStream.Seek(0, soEnd);
    VLen := Length(pPayload);
    VStream.WriteBuffer(VLen, SizeOf(VLen));
    VStream.WriteBuffer(pPayload[0], VLen);
    FlushFileBuffers(VStream.Handle);
  finally
    VStream.Free;
  end;
end;

function TFakeDriver.IsFixture(const pTable: string): Boolean;
begin
  Result := FShowFixture and not FStore.ContainsKey(pTable);
  if Result and FShowMeta and (pTable = T_FIELDMETA) then
    Exit(True);
  if Result then
  begin
    for var VName in FIXTURE do
      if VName = pTable then
        Exit(True);
    Result := False;
  end;
end;

function TFakeDriver.StoreTable(const pTable: string): TFakeStoreTable;
begin
  if not FStore.TryGetValue(pTable, Result) then
    raise EPipeModError.CreateCode(E_NO_TABLE, Format('no table %s', [PmAscii(pTable)])).At(pTable, '', -1, -1);
end;

function TFakeDriver.FixtureColumns(const pTable: string): TArray<TPipeModColumn>;
begin
  if pTable = T_ALLTYPES then
    Result := [Col(KEY_ID, pwI32, True), Col('C_BOOL', pwBool), Col('C_I16', pwI16), Col('C_I32', pwI32),
      Col('C_I64', pwI64), Col('C_F32', pwF32), Col('C_F64', pwF64), Col('C_DEC', pwDec), Col('C_DATE', pwDate),
      Col('C_TIME', pwTime), Col('C_TS', pwTs), Col('C_TSTZ', pwTsTz), Col('C_TIMETZ', pwTimeTz), Col('C_TEXT', pwText),
      Col('C_BYTES', pwBytes), Col('C_BLOB', pwBlob), Col('C_MEMO', pwMemo)]
  else if pTable = T_BIGBLOB then
    Result := [Col(KEY_ID, pwI32, True), Col('DATA', pwBlob)]
  else if pTable = T_HUGE then
    Result := [Col(KEY_ID, pwI64, True), Col('PAD', pwText)]
  else if pTable = T_UNICODE then
    Result := [Col(KEY_ID, pwI32, True), Col('T', pwText)]
  else if pTable = T_NOKEY then
    Result := [Col('A', pwI32), Col('B', pwText)]
  else if pTable = T_EMPTY then
    Result := [Col(KEY_ID, pwI32, True)]
  else if pTable = T_FIELDMETA then
  begin
    Result := nil;
    for var VCol in FieldMetaFixture do
      Result := Result + [VCol.Column];
  end
  else
    Result := [Col(KEY_ID, pwI32, True), Col('ARR', pwUnsupported)];
end;

function TFakeDriver.FixtureRows(const pTable: string): Int64;
begin
  if pTable = T_ALLTYPES then
    Result := Switch('alltypes_rows', DEFAULT_ALLTYPES_ROWS)
  else if pTable = T_BIGBLOB then
    Result := BIGBLOB_ROWS
  else if pTable = T_HUGE then
    Result := Switch('huge_rows', DEFAULT_HUGE_ROWS)
  else if pTable = T_UNICODE then
    Result := UNICODE_ROWS
  else if pTable = T_NOKEY then
    Result := NOKEY_ROWS
  else if pTable = T_EMPTY then
    Result := 0
  else if pTable = T_FIELDMETA then
    Result := FIELDMETA_ROWS
  else
    Result := UNSUP_ROWS;
end;

function Bytes(pCount, pStart: Integer): TBytes;
begin
  SetLength(Result, pCount);
  for var i := 0 to pCount - 1 do
    Result[i] := (pStart + i) mod 256;
end;

{ ALLTYPES row pRow, column pColumn (formulas in the unit header). }
function AllTypesValue(pColumn: Integer; pRow: Int64): TPipeModValue;  // dl:ok cyclomatic-complexity@787b -- REVIEWED 2026-12-05 v167 PIPEMOD-CORE: the ALLTYPES generator table, one branch per fixture column; the unit header documents the same formulas line by line
const
  PLANES: array[0..3] of string = ('ascii', #$00E4#$00F6#$00FC, #$4E2D#$6587, #$D83D#$DE00);
var
  VDays: Int32;
  VUnits: Cardinal;
  VZone: string;
begin
  if (pColumn > 0) and (pRow >= NULL_FROM_ROW) and (((pRow - NULL_FROM_ROW) mod NON_KEY_COLUMNS) + 1 = pColumn) then
    Exit(TPipeModValue.Null);
  VDays := BASE_DAY + pRow;
  VUnits := (pRow * 7654321) mod UNITS_PER_DAY;
  VZone := if Odd(pRow) then 'Europe/Berlin' else 'UTC';
  case pColumn of
    0: Result := TPipeModValue.OfInt(pRow);
    1: Result := TPipeModValue.OfBool(Odd(pRow));
    2: Result := TPipeModValue.OfInt(if pRow = 1 then Low(Smallint) else if pRow = 2 then High(Smallint) else pRow * 7);
    3: Result := TPipeModValue.OfInt(if pRow = 1 then Low(Integer) else if pRow = 2 then High(Integer) else
      pRow * 1000003);
    4: Result := TPipeModValue.OfInt(if pRow = 1 then Low(Int64) else if pRow = 2 then High(Int64) else
      pRow * 10000000019);
    5: Result := TPipeModValue.OfFloat(if pRow = 3 then Single(0.1) else pRow * 0.5);
    6: Result := TPipeModValue.OfFloat(if pRow = 1 then 1e300 else pRow / 3);
    7: Result := TPipeModValue.OfText(Format('%s%d.%.4d', [if Odd(pRow) then '-' else '', pRow * 12345,
      pRow mod 10000]));
    8: Result := TPipeModValue.OfStamp(if pRow = 1 then 0 else if pRow = 2 then LAST_DAY else VDays, 0);
    9: Result := TPipeModValue.OfStamp(0, if pRow = 1 then 0 else if pRow = 2 then UNITS_PER_DAY - 1 else
      Cardinal((pRow * 1234567) mod UNITS_PER_DAY));
    10: Result := TPipeModValue.OfStamp(VDays, VUnits);
    11: Result := TPipeModValue.OfStamp(VDays, VUnits, VZone);
    12: Result := TPipeModValue.OfStamp(0, VUnits, VZone);
    13: Result := TPipeModValue.OfText(if pRow = 5 then '' else Format('row %d %s', [pRow, PLANES[pRow mod 4]]));
    14: Result := TPipeModValue.OfBytes(Bytes(Integer(pRow mod 7), Integer(pRow mod 256)));
    15: Result := TPipeModValue.OfBytes(if pRow = 4 then nil else Bytes(Integer(pRow * 3), Integer(pRow mod 256)));
  else
    Result := TPipeModValue.OfText(Format('memo %d'#13#10'line2', [pRow]));
  end;
end;

function TFakeDriver.FixtureValue(const pTable: string; pColumn: Integer; pRow: Int64): TPipeModValue;
const
  UNICODE_TEXT: array[1..6] of string = ('A', #$00E9, #$4E2D, #$D83D#$DE00, #$DBFF#$DFFF, 'A'#$00E9#$4E2D#$D83D#$DE00);
begin
  if pTable = T_ALLTYPES then
    Result := AllTypesValue(pColumn, pRow)
  else if pTable = T_BIGBLOB then
  begin
    if pColumn = 0 then
      Exit(TPipeModValue.OfInt(pRow));
    case pRow of
      1: Result := TPipeModValue.OfBlob(TFakeBigBlob.Create(BIG_BLOB_BYTES));
      2: Result := TPipeModValue.OfBytes(nil);
      3: Result := TPipeModValue.Null;
      4: Result := TPipeModValue.OfBytes(BigBlobBytes(OVER_INLINE_BYTES));
    else
      Result := TPipeModValue.OfBytes(BigBlobBytes(INLINE_EDGE_BYTES));
    end;
  end
  else if pTable = T_HUGE then
    Result := if pColumn = 0 then TPipeModValue.OfInt(pRow) else
      TPipeModValue.OfText(StringOfChar(Char(Ord('a') + pRow mod 26), PAD_LEN))
  else if pTable = T_UNICODE then
    Result := if pColumn = 0 then TPipeModValue.OfInt(pRow) else TPipeModValue.OfText(UNICODE_TEXT[EnsureRange(pRow, Low(UNICODE_TEXT), High(UNICODE_TEXT))])
  else if pTable = T_NOKEY then
    Result := if pColumn = 0 then TPipeModValue.OfInt(pRow * 10) else TPipeModValue.OfText(Format('n%d', [pRow]))
  else if pTable = T_FIELDMETA then
    Result := if pColumn = 0 then TPipeModValue.OfInt(pRow) else TPipeModValue.Null
  else
    Result := TPipeModValue.OfInt(pRow); { EMPTY has no rows; UNSUP: only ID is ever generated }
end;

function TFakeDriver.ListTables: TArray<TPipeModTable>;
var
  VTable: TPipeModTable;
begin
  Result := nil;
  if FShowFixture then
    for var VName in FIXTURE do
      if not FStore.ContainsKey(VName) then
      begin
        VTable.Name := VName;
        VTable.Kind := 'table';
        VTable.Rows := FixtureRows(VName);
        Result := Result + [VTable];
      end;
  if FShowMeta and not FStore.ContainsKey(T_FIELDMETA) then
  begin
    VTable.Name := T_FIELDMETA;
    VTable.Kind := 'table';
    VTable.Rows := FIELDMETA_ROWS;
    Result := Result + [VTable];
  end;
  for var VPair in FStore do
  begin
    VTable.Name := VPair.Key;
    VTable.Kind := 'table';
    VTable.Rows := VPair.Value.Rows;
    Result := Result + [VTable];
  end;
end;

function TFakeDriver.Describe(const pTable: string): TPipeModTableInfo;
begin
  Result := Default(TPipeModTableInfo);
  if IsFixture(pTable) then
  begin
    Result.Columns := FixtureColumns(pTable);
    Result.Rows := FixtureRows(pTable);
  end
  else
  begin
    Result.Columns := StoreTable(pTable).Columns;
    Result.Rows := StoreTable(pTable).Rows;
  end;
  for var VColumn in Result.Columns do
    if VColumn.Key then
      Result.Key := Result.Key + [VColumn.Name];
end;

function MetaCol(const pName: string; pWire: TPipeModWireType; pSize: Integer = 0; pPrecision: Integer = 0;
  pScale: Integer = 0; const pNative: string = ''): TFakeMetaCol;
begin
  Result.Column := Col(pName, pWire);
  Result.Column.Size := pSize;
  Result.Column.Precision := pPrecision;
  Result.Column.Scale := pScale;
  if pNative <> '' then
    Result.Column.Native := pNative;
  Result.Meta := TPipeModColumnMeta.Empty;
  Result.Meta.SourceLabel := pName;
end;

function ExcelFormat(const pCol: TFakeMetaCol; const pFormat: string; pWidth: Integer = -1): TFakeMetaCol;
begin
  Result := pCol;
  Result.Meta.DisplayFormat := pFormat;
  Result.Meta.FormatDialect := 'excel';
  Result.Meta.DisplayWidth := pWidth;
end;

{ The FIELDMETA fixture (unit header): every wire type, the H8 names, every meta key. }
function FieldMetaColumns: TArray<TFakeMetaCol>;
var
  VId, VFirst, VName, VCode, VNotes: TFakeMetaCol;
begin
  VId := MetaCol(KEY_ID, pwI32);
  VId.Column.Key := True;
  VId.Column.Nullable := False;
  VId.Column.Identity := True;
  VFirst := MetaCol('1st', pwText);
  VFirst.Meta.MaxChars := FIELDMETA_FIRST_MAX;
  VFirst.Meta.ScannedRows := FIELDMETA_ROWS;
  VName := MetaCol('Name', pwText, FIELDMETA_NAME_SIZE);
  VName.Meta.DisplayWidth := FIELDMETA_NAME_WIDTH;
  VName.Meta.DefaultText := 'n/a';
  VCode := MetaCol('Code', pwText, FIELDMETA_CODE_SIZE);
  VCode.Column.Fixed := True;
  VCode.Meta.EditMask := '>LLL';
  VNotes := MetaCol('Notes', pwText);
  VNotes.Meta.MaxChars := FIELDMETA_NOTES_MAX;
  VNotes.Meta.ScannedRows := FIELDMETA_ROWS;
  VNotes.Meta.Description := 'free text';
  Result := [VId, MetaCol('Unit price', pwDec, 0, FIELDMETA_PRICE_PRECISION, FIELDMETA_PRICE_SCALE),
    MetaCol('unit-price', pwF64), VFirst, MetaCol('Flag', pwBool), MetaCol('Small', pwI16), MetaCol('Big', pwI64),
    ExcelFormat(MetaCol('Ratio', pwF32), '0%'), ExcelFormat(MetaCol('Amount', pwDec), '#,##0.00',
    FIELDMETA_AMOUNT_WIDTH), MetaCol('Wide', pwDec, 0, FIELDMETA_WIDE_PRECISION, FIELDMETA_WIDE_SCALE),
    MetaCol('Money', pwDec, 0, FIELDMETA_WIDE_PRECISION, FIELDMETA_WIDE_SCALE, 'Money'), MetaCol('Born', pwDate),
    ExcelFormat(MetaCol('At', pwTime), 'hh:mm'), MetaCol('Stamp', pwTs), MetaCol('StampZ', pwTsTz),
    MetaCol('TimeZ', pwTimeTz), VName, VCode, VNotes, MetaCol('Raw', pwBytes, FIELDMETA_RAW_SIZE),
    MetaCol('Data', pwBlob), MetaCol('Photo', pwBlob, 0, 0, 0, 'Graphic'), MetaCol('Memo', pwMemo)];
end;

function TFakeDriver.FieldMetaFixture: TArray<TFakeMetaCol>;
var
  VDrop: string;
begin
  VDrop := SwitchText('meta_drop_column');
  Result := nil;
  for var VCol in FieldMetaColumns do
    if not SameText(VCol.Column.Name, VDrop) then
      Result := Result + [VCol];
end;

function TFakeDriver.DescribeMeta(const pTable: string): TPipeModTableMeta;
var
  VCols: TArray<TFakeMetaCol>;
  VGarbage: Int64;
begin
  Result := Default(TPipeModTableMeta);
  Result.Info := Describe(pTable);
  Result.TableLabel := pTable;
  Result.Source := 'fake:' + pTable;
  if FShowMeta and (pTable = T_FIELDMETA) then
  begin
    VCols := FieldMetaFixture;
    Result.TableLabel := FIELDMETA_LABEL;
    SetLength(Result.Columns, Length(VCols));
    for var i := 0 to High(VCols) do
      Result.Columns[i] := VCols[i].Meta;
  end
  else
  begin
    SetLength(Result.Columns, Length(Result.Info.Columns));
    for var i := 0 to High(Result.Columns) do
    begin
      Result.Columns[i] := TPipeModColumnMeta.Empty;
      Result.Columns[i].SourceLabel := Result.Info.Columns[i].Name;
    end;
  end;
  VGarbage := Switch('meta_garbage_at_column', -1);
  if (VGarbage >= 0) and (VGarbage <= High(Result.Columns)) then
    Result.Columns[VGarbage].SourceLabel := 'garbage';
end;

{ finish (cap switch finish_cap): the committed .rows files, in name order, concatenated into target_dir\fake.finished;
  finish_corrupt flips one byte of the written file AFTER the hash was taken (the C-FINISH positive control). }
function TFakeDriver.Finish: TPipeModFinishInfo;
var
  VBytes: TBytes;
  VFiles: TArray<string>;
  VHash: THashSHA2;
begin
  if FTargetDir = '' then
    raise EPipeModError.CreateCode(E_UNSUPPORTED, 'fake finish needs a target_dir');
  VBytes := nil;
  VFiles := TDirectory.GetFiles(FTargetDir, '*' + ROWS_EXT);
  TArray.Sort<string>(VFiles);
  for var VFile in VFiles do
    VBytes := VBytes + TFile.ReadAllBytes(VFile);
  Result := Default(TPipeModFinishInfo);
  Result.FileName := TPath.Combine(FTargetDir, FINISHED_FILE);
  Result.Bytes := Length(VBytes);
  VHash := THashSHA2.Create;
  VHash.Update(VBytes);
  Result.Sha256 := VHash.HashAsString;
  if PmBool(FFaults, 'finish_corrupt', False) then
    VBytes := VBytes + [0];
  TFile.WriteAllBytes(Result.FileName, VBytes);
end;

function TFakeDriver.Count(const pTable: string): Int64;
begin
  Result := if IsFixture(pTable) then FixtureRows(pTable) else StoreTable(pTable).Rows;
end;

procedure TFakeDriver.BeginRead(const pRequest: TPipeModRead; out pColumns: TArray<TPipeModColumn>);
var
  VInfo: TPipeModTableInfo;
  VFound: Integer;
begin
  VInfo := Describe(pRequest.Table);
  FReadTable := pRequest.Table;
  FReadStore := if IsFixture(pRequest.Table) then nil else StoreTable(pRequest.Table);
  if (pRequest.OrderBy <> nil) and (string.Join(',', pRequest.OrderBy) <> string.Join(',', VInfo.Key)) then
    raise EPipeModError.CreateCode(E_UNSUPPORTED, Format('the fake orders %s by its key (%s) only',
      [PmAscii(pRequest.Table), string.Join(',', VInfo.Key)])).At(pRequest.Table, '', -1, -1);
  FReadColumns := nil;
  pColumns := nil;
  if pRequest.Columns = nil then
    for var i := 0 to High(VInfo.Columns) do
    begin
      FReadColumns := FReadColumns + [i];
      pColumns := pColumns + [VInfo.Columns[i]];
    end
  else
    for var VWanted in pRequest.Columns do
    begin
      VFound := -1;
      for var i := 0 to High(VInfo.Columns) do
        if SameText(VInfo.Columns[i].Name, VWanted.Name) then
          VFound := i;
      if VFound < 0 then
        raise EPipeModError.CreateCode(E_NO_COLUMN, Format('%s has no column %s', [PmAscii(pRequest.Table),
          PmAscii(VWanted.Name)])).At(pRequest.Table, VWanted.Name, -1, -1);
      FReadColumns := FReadColumns + [VFound];
      pColumns := pColumns + [VInfo.Columns[VFound]];
    end;
  FReadDefs := VInfo.Columns;
  FReadRow := pRequest.SkipRows;
  FReadLast := VInfo.Rows;
  FReadBatch := 0;
  FReadBatchRows := nil;
  FReadBatchPos := 0;
  FreeAndNil(FReadDecoder);
  if FReadStore <> nil then
  begin
    FReadDecoder := TPipeModBatchReader.Create(FReadStore.Columns);
    { skip whole stored batches, then rows }
    while (FReadBatch < FReadStore.Batches.Count) and (FReadRow > 0) do
    begin
      FReadDecoder.Decode(FReadStore.Batches[FReadBatch]);
      if Length(FReadDecoder.Rows) <= FReadRow then
      begin
        Dec(FReadRow, Length(FReadDecoder.Rows));
        Inc(FReadBatch);
      end
      else
      begin
        FReadBatchRows := FReadDecoder.Rows;
        FReadBatchPos := Integer(FReadRow); { less than this batch's row count }
        FReadRow := 0;
        Inc(FReadBatch);
      end;
    end;
  end;
end;

function TFakeDriver.ReadRow(out pRow: TPipeModRow): Boolean;
var
  VSource: TPipeModRow;
begin
  pRow := nil;
  if Switch('slow_ms', 0) > 0 then
    Sleep(Switch('slow_ms', 0));
  if FReadStore <> nil then
  begin
    while FReadBatchPos >= Length(FReadBatchRows) do
    begin
      if FReadBatch >= FReadStore.Batches.Count then
        Exit(False);
      FReadDecoder.Decode(FReadStore.Batches[FReadBatch]);
      FReadBatchRows := FReadDecoder.Rows;
      FReadBatchPos := 0;
      Inc(FReadBatch);
    end;
    VSource := FReadBatchRows[FReadBatchPos];
    Inc(FReadBatchPos);
    SetLength(pRow, Length(FReadColumns));
    for var i := 0 to High(FReadColumns) do
      pRow[i] := VSource[FReadColumns[i]];
    Exit(True);
  end;
  if FReadRow >= FReadLast then
    Exit(False);
  Inc(FReadRow);
  if FReadTable = T_ALLTYPES then
  begin
    if Switch('fail_row_at', 0) = FReadRow then
      raise EPipeModError.CreateCode(E_ROW, 'fail_row_at');
    if Switch('crash_row_at', 0) = FReadRow then
      raise EInvalidOpException.Create('crash_row_at');
  end;
  SetLength(pRow, Length(FReadColumns));
  for var i := 0 to High(FReadColumns) do
    pRow[i] := FixtureValue(FReadTable, FReadColumns[i], FReadRow);
  Result := True;
end;

procedure TFakeDriver.EndRead;
begin
  FReadStore := nil;
  FReadBatchRows := nil;
  FreeAndNil(FReadDecoder);
  if (FReadTable = T_ALLTYPES) and PmBool(FFaults, 'fail_end_read', False) then
  begin
    FReadTable := '';
    raise EPipeModError.CreateCode(E_ROW, 'fail_end_read');
  end;
end;

procedure TFakeDriver.BeginWrite(const pRequest: TPipeModWrite);
var
  VJson: TJSONObject;
begin
  if not FWrite then
    raise EPipeModError.CreateCode(E_READ_ONLY, 'the connection was opened for read');
  if not FStore.TryGetValue(pRequest.Table, FWriteTable) then
  begin
    FWriteTable := TFakeStoreTable.Create;
    FWriteTable.Columns := pRequest.Columns;
    FStore.Add(pRequest.Table, FWriteTable);
    if FTargetDir <> '' then
    begin
      FWriteTable.FilePath := TPath.Combine(FTargetDir, pRequest.Table + ROWS_EXT);
      VJson := TJSONObject.Create;
      try
        VJson.AddPair('columns', PmColumnsToJson(pRequest.Columns));
        TFile.WriteAllText(TPath.Combine(FTargetDir, pRequest.Table + COLS_EXT), VJson.ToJSON, TEncoding.UTF8);
      finally
        VJson.Free;
      end;
    end;
  end
  else if Length(FWriteTable.Columns) <> Length(pRequest.Columns) then
    raise EPipeModError.CreateCode(E_NO_COLUMN, Format('%s exists with %d column(s), the write has %d',
      [PmAscii(pRequest.Table), Length(FWriteTable.Columns), Length(pRequest.Columns)])).At(pRequest.Table, '', -1, -1);
  for var i := 0 to High(pRequest.Columns) do
    if not SameText(FWriteTable.Columns[i].Name, pRequest.Columns[i].Name) or
      (FWriteTable.Columns[i].Wire <> pRequest.Columns[i].Wire) then
      raise EPipeModError.CreateCode(E_NO_COLUMN, Format('%s column %d is %s %s, the write sends %s %s',
        [PmAscii(pRequest.Table), i, PmAscii(FWriteTable.Columns[i].Name), PmWireName(FWriteTable.Columns[i].Wire),
        PmAscii(pRequest.Columns[i].Name), PmWireName(pRequest.Columns[i].Wire)])).At(pRequest.Table,
        pRequest.Columns[i].Name, -1, -1);
  FreeAndNil(FPending);
  FPending := TPipeModBatchWriter.Create(FWriteTable.Columns, MaxInt);
  FPending.Start(FWriteTable.Batches.Count);
  FSessionRows := 0;
end;

procedure TFakeDriver.WriteRow(const pRow: TPipeModRow);
var
  VRow: TPipeModRow;
begin
  if FPending = nil then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'WriteRow outside a write');
  if Switch('slow_ms', 0) > 0 then
    Sleep(Switch('slow_ms', 0));
  if Switch('reject_row_at', -1) = FSessionRows then
    raise EPipeModError.CreateCode(E_ROW, Format('fake: row %d rejected (reject_row_at)', [FSessionRows]));
  VRow := Copy(pRow);
  FPending.AddRow(VRow, MaxInt);
  Inc(FSessionRows);
end;

procedure TFakeDriver.CommitBatch;
var
  VPayload: TBytes;
begin
  if (FPending = nil) or (FPending.RowCount = 0) then
    Exit;
  VPayload := FPending.Payload;
  AppendFile(FWriteTable, VPayload);
  FWriteTable.Batches.Add(VPayload);
  Inc(FWriteTable.Rows, FPending.RowCount);
  FPending.Start(FWriteTable.Batches.Count);
end;

procedure TFakeDriver.RollbackBatch;
begin
  if FPending <> nil then
  begin
    Dec(FSessionRows, FPending.RowCount);
    FPending.Start(FWriteTable.Batches.Count);
  end;
end;

procedure TFakeDriver.EndWrite;
begin
  RollbackBatch;
  FreeAndNil(FPending);
  FWriteTable := nil;
end;

procedure TFakeDriver.Truncate(const pTable: string);
var
  VTable: TFakeStoreTable;
begin
  VTable := StoreTable(pTable);
  VTable.Batches.Clear;
  VTable.Rows := 0;
  if (VTable.FilePath <> '') and TFile.Exists(VTable.FilePath) then
    TFile.WriteAllBytes(VTable.FilePath, nil);
end;

procedure TFakeDriver.Close;
begin
  if FPending <> nil then
    EndWrite;
  FOpen := False;
end;

function FakeDriverFactory(const pFaults: string): TPipeModDriverFactory;
begin
  Result :=
    function(const pContext: IPipeModContext): IPipeModDriver
    begin
      Result := TFakeDriver.Create(pContext, pFaults);
    end;
end;

end.
