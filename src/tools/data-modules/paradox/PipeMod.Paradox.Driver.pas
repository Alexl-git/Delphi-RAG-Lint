unit PipeMod.Paradox.Driver;

{ drag-lint 1.67 lane PIPEMOD-PDX (SPEC-PIPEMOD section 8.2): the driver of dl-data-paradox.exe -- Paradox tables
  through an installed BDE, READ-ONLY as a kind (S8). Win32 only: Bde.DBTables does not exist for Win64.

  * BDE is required on the machine and is never installed, configured or written to by this module (idapi.cfg is
    untouched). Open probes HKLM\SOFTWARE\Borland\Database Engine (the 32-bit view) for DLLPATH and idapi32.dll and
    refuses with E_DRIVER_MISSING naming the key and the path it probed.
  * One private TSession per connection; PrivateDir and NetFileDir live inside job.tmp_dir (S10); conn "netdir"
    overrides NetFileDir for a directory other applications hold open (in this Windows session it needs "other-bde"). Without a job.tmp_dir (the standalone CLI) the
    driver makes its own folder under the system temp folder and deletes it at Close.
  * Tables = *.db in conn "directory" (no recursion), opened ReadOnly, Exclusive = False; no Pack, restructure,
    AddIndex, EmptyTable or BatchMove is linked in. No snapshot: the directory must not be written to during a read.
  * Order: the primary index (or a secondary index whose fields equal order_by exactly); a keyless table in physical
    order; any other order_by is E_UNSUPPORTED. skip_rows is emulated by the skeleton (no skip-rows cap).
  * Text: Alpha and Memo bytes are read RAW (Transliterate off) and decoded from the table's language-driver code page
    (or conn "codepage" / "langdriver") to UTF-16; a byte that does not map is E_TEXT_ENCODING with table, column and
    row. Money: dec, scale 4 when the stored double is exactly a 4-decimal value, else the shortest decimal that reads
    back to the same double (never a lost digit). BCD: dec from the native TBcd. Date / time / timestamp from the
    native BDE values (days, milliseconds), never through a TDateTime.
  * Formatted Memo is delivered as raw bytes (wire blob) with warning W_FMTMEMO_RAW; Binary / Graphic / OLE as raw
    bytes as BDE returns them, streamed (blob-stream). Memo is decoded whole (Paradox memos are text of a single code
    page; the 32-bit bound is one row's memo).
  * Other BDE programs: refused, before and during a read (PipeMod.Paradox.Guard says why), unless "other-bde" is
    "allow". Every read ends with a comparison of the rows read and the record count of the table; this driver has no
    filter and no range, so the two must agree. }

interface

uses
  System.SysUtils,
  DRagLint.PipeMod.Driver,
  PipeMod.Paradox.Guard;

const
  /// <summary>The kind of this module (dl-data-paradox.exe).</summary>
  PDX_KIND = 'paradox';
  /// <summary>The BDE registry key under HKLM, as a 32-bit process reads it (Windows maps it to WOW6432Node).</summary>
  PDX_BDE_KEY = 'SOFTWARE\Borland\Database Engine';
  /// <summary>Warning code: a Formatted Memo column is delivered as raw bytes (its format is not text).</summary>
  PDX_W_FMTMEMO_RAW = 'W_FMTMEMO_RAW';
  /// <summary>Warning code: a Money value had more than 4 decimals and travels as its shortest exact decimal.</summary>
  PDX_W_MONEY_SCALE = 'W_MONEY_SCALE';
  /// <summary>Warning code: BDE refused the conn password (format); protected tables will be E_OPEN.</summary>
  PDX_W_PASSWORD = 'W_PASSWORD_REFUSED'; // dl:ok hardcoded-credential@67e0 -- a warning CODE, not a secret

  /// <summary>Error code: the BDE ended the table or a BLOB early; the number of rows or bytes is not the stored one.</summary>
  PDX_E_SHORT_READ = 'E_SHORT_READ';
  /// <summary>Warning code: the record count of the table changed while it was read; rows may be missing.</summary>
  PDX_W_TABLE_CHANGED = 'W_TABLE_CHANGED';

type
  /// <summary>How the driver is run.</summary>
  TPdxOptions = record
    /// <summary>Registry key under HKLM that must name the BDE.</summary>
    BdeKey: string;
    /// <summary>'allow' or 'refuse' for other BDE programs; '' = what the connection says, else refuse.</summary>
    OtherBde: string;
    /// <summary>Longest wait for another run of this module, in milliseconds.</summary>
    WaitMs: Cardinal;
    /// <summary>Called with the name of each table whose read stopped before its end; may be nil.</summary>
    OnPartial: TProc<string>;
    /// <summary>The installed BDE, no other BDE programs, a wait of 45 s.</summary>
    /// <returns>The options.</returns>
    class function Standard: TPdxOptions; static;
  end;

/// <summary>The driver factory of the Paradox module, with options.</summary>
/// <param name="pOptions">How the driver is run.</param>
/// <returns>The factory (one driver per call).</returns>
function ParadoxDriverFactory(const pOptions: TPdxOptions): TPipeModDriverFactory; overload;

/// <summary>The driver factory of the Paradox module, with standard options.</summary>
/// <param name="pBdeKey">Registry key under HKLM that must name the BDE (DLLPATH value); a test passes a key that does
/// not exist to prove the E_DRIVER_MISSING refusal.</param>
/// <returns>The factory (one driver per call).</returns>
function ParadoxDriverFactory(const pBdeKey: string = PDX_BDE_KEY): TPipeModDriverFactory; overload;

implementation

uses
  DRagLint.Core.DirWalk,
  Winapi.Windows,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.Win.Registry,
  System.Generics.Collections,
  System.Generics.Defaults,
  Data.DB,
  Data.FmtBcd,
  Bde,
  Bde.DBTables,
  DRagLint.PipeMod.Protocol,
  DRagLint.PipeMod.Wire,
  PipeMod.Paradox.ShortDir;

const
  BDE_DLL = 'idapi32.dll';
  BDE_DLLPATH = 'DLLPATH';
  TABLE_EXT = '.db';
  CONN_DIRECTORY = 'directory';
  CONN_PASSWORD = 'password'; // the NAME of the conn key, not a secret
  CONN_LANGDRIVER = 'langdriver';
  CONN_CODEPAGE = 'codepage';
  CONN_NETDIR = 'netdir';
  CONN_OTHER_BDE = 'other-bde';
  OTHER_BDE_NAMES: array[TPdxOtherBde] of string = ('refuse', 'allow');
  STANDARD_WAIT_MS = 45_000;
  SESSION_PREFIX = 'DLDataPdx';
  NET_SUBDIR = 'bde-net';
  OWN_TMP_PREFIX = 'dl-data-paradox-';
  MS_PER_DAY = 86_400_000;
  UNITS_PER_MS = 10;
  MONEY_SCALE = 4;
  MONEY_PRECISION = 19;
  MONEY_LIMIT = 9.0E14;
  FLOAT_MIN_DIGITS = 15;
  FLOAT_MAX_DIGITS = 17;
  CAP_LIST: array[0..4] of string = (PM_CAP_READ, PM_CAP_ORDER_BY, PM_CAP_COUNT_EXACT, PM_CAP_BLOB_STREAM,
    PM_CAP_FIELD_META);

type
  /// <summary>How one delivered column is read from its TField.</summary>
  TPdxValueKind = (pvUnsupported, pvText, pvFloat, pvMoney, pvBcd, pvSmall, pvInt, pvDate, pvTime, pvStamp, pvBool,
    pvMemo, pvBlob, pvBytes);

  TPdxColumn = record
    Info: TPipeModColumn;
    Field: TField;
    Kind: TPdxValueKind;
    MoneyWarned: Boolean;
  end;

  TPdxBlob = class;

  /// <summary>The one BDE blob stream open at a time. BDE refuses a read ("BLOB not opened") on a blob of a record
  /// once another blob of the same record was opened after it (probed 2026-12-05), so a row's blobs open lazily, one
  /// at a time, and a blob reopened after another one continues at its own position.</summary>
  TPdxBlobSlot = class
  private
    FCurrent: TPdxBlob;
  public
    /// <summary>The blob whose stream is open now (nil = none).</summary>
    property Current: TPdxBlob read FCurrent write FCurrent;
  end;

  /// <summary>A blob of the current row, opened on its first Read; Release (at the next ReadRow / EndRead) ends it.</summary>
  TPdxBlob = class(TInterfacedObject, IPipeModBlob)
  private
    FField: TField;
    FSlot: TPdxBlobSlot;
    FStream: TStream;
    FGuard: TPdxBdeGuard;
    FTableName: string;
    FSize: Int64;
    FPos: Int64;
  public
    constructor Create(const pField: TField; const pSlot: TPdxBlobSlot; const pGuard: TPdxBdeGuard; const pTable: string;
      pSize: Int64);
    destructor Destroy; override;
    procedure CloseStream;
    procedure Release;
    function Size: Int64;
    function Read(var pBuffer; pCount: Integer): Integer;
  end;

  TParadoxDriver = class(TInterfacedObject, IPipeModDriver, IPipeModFieldMeta) // dl:ok god-class@3ba3, high-response@3ba3 -- IPipeModDriver alone has 17 methods (the protocol verbs); the rest are the value readers of one BDE cursor
  private
    FContext: IPipeModContext;
    FOptions: TPdxOptions;
    FGuard: TPdxBdeGuard;
    FSession: TSession;
    FDirectory: string;
    FTmpDir: string;
    FOwnTmpDir: Boolean;
    FShortDir: string;
    FCodepage: Integer;
    FLangDriver: string;
    FLdCodepages: TDictionary<string, Integer>;
    FTable: TTable;
    FTableName: string;
    FColumns: TArray<TPdxColumn>;
    FStarted: Boolean;
    FRow: Int64;
    FCountBefore: Int64;
    FFinished: Boolean;
    FRowBlobs: TArray<IPipeModBlob>;
    FBlobSlot: TPdxBlobSlot;
    procedure SessionPassword(Sender: TObject; var pContinue: Boolean);
    procedure RequireOpen;
    function TableName(const pTable: string): string;
    function OpenTable(const pTable: string): TTable;
    function LdCodepage(const pDriver: string): Integer;
    function TableCodepage(const pTable: TTable; out pDriver: string): Integer;
    function KeyOf(const pTable: TTable): TArray<string>;
    function ColumnOf(const pField: TField; const pKey: TArray<string>; pCodepage: Integer;
      const pDriver: string; out pKind: TPdxValueKind): TPipeModColumn;
    function ValueOf(pIndex: Integer): TPipeModValue;
    function TextOf(const pColumn: TPdxColumn; const pBytes: TBytes; pCount: Integer): string;
    procedure ApplyOrder(const pTable: TTable; const pOrderBy: TArray<string>);
    function OtherBdeMode(const pConn: TJSONObject): TPdxOtherBde;
    procedure NextRow;
    procedure CheckRowCount;
    procedure ReleaseRowBlobs;
    procedure CloseRead;
    procedure DropOwnTmpDir;
    procedure DropFolder(const pDir: string);
  public
    constructor Create(const pContext: IPipeModContext; const pOptions: TPdxOptions);
    destructor Destroy; override;
    function Kind: string;
    function Caps: TArray<string>;
    function Info: TPipeModDriverInfo;
    function Open(const pConn: TJSONObject; pWrite: Boolean; const pJob: TPipeModJob): TPipeModOpenInfo;
    function ListTables: TArray<TPipeModTable>;
    function Describe(const pTable: string): TPipeModTableInfo;
    { IPipeModFieldMeta (revision 2): label / source only; the .VAL validity checks are a later slice }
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

function ReadOnlyKind: EPipeModUnsupported;
begin
  Result := EPipeModUnsupported.Create('paradox is a read-only kind (S8): no write-new, no truncate');
end;

{ '' when the BDE is installed; otherwise the refusal text naming the key and the path probed. Never loads the BDE. }
function PdxProbeBde(const pBdeKey: string; out pDll: string): string;
var
  VReg: TRegistry;
  VPaths: string;
begin
  pDll := '';
  VReg := TRegistry.Create(KEY_READ);
  try
    VReg.RootKey := HKEY_LOCAL_MACHINE;
    if not VReg.OpenKeyReadOnly(pBdeKey) then
      Exit(Format('BDE is not installed: registry key HKLM\%s not found (32-bit view; on 64-bit Windows ' +
        'HKLM\SOFTWARE\WOW6432Node\...)', [pBdeKey]));
    VPaths := if VReg.ValueExists(BDE_DLLPATH) then VReg.ReadString(BDE_DLLPATH) else '';
  finally
    VReg.Free;
  end;
  for var VDir in VPaths.Split([';'], TStringSplitOptions.ExcludeEmpty) do
    if TFile.Exists(TPath.Combine(Trim(VDir), BDE_DLL)) then
    begin
      pDll := TPath.Combine(Trim(VDir), BDE_DLL);
      Exit('');
    end;
  Result := Format('BDE is not installed: %s not found in "%s" (HKLM\%s value %s)',
    [BDE_DLL, VPaths, pBdeKey, BDE_DLLPATH]);
end;

{ TPdxBlob }

constructor TPdxBlob.Create(const pField: TField; const pSlot: TPdxBlobSlot; const pGuard: TPdxBdeGuard; const pTable: string;
  pSize: Int64);
begin
  inherited Create;
  FGuard := pGuard;
  FTableName := pTable;
  FField := pField;
  FSlot := pSlot;
  FSize := pSize;
end;

destructor TPdxBlob.Destroy;
begin
  Release;
  inherited;
end;

procedure TPdxBlob.CloseStream;
begin
  FreeAndNil(FStream);
end;

procedure TPdxBlob.Release;
begin
  CloseStream;
  if (FSlot <> nil) and (FSlot.Current = Self) then
    FSlot.Current := nil;
  FField := nil;
  FSlot := nil;
end;

function TPdxBlob.Size: Int64;
begin
  Result := FSize;
end;

function TPdxBlob.Read(var pBuffer; pCount: Integer): Integer;
begin
  if FField = nil then
    raise EPipeModError.CreateCode(E_INTERNAL, 'paradox blob read after its row was left');
  if FStream = nil then
  begin
    if (FSlot.Current <> nil) and (FSlot.Current <> Self) then
      FSlot.Current.CloseStream;
    FSlot.Current := Self;
    FStream := FField.DataSet.CreateBlobStream(FField, bmRead);
    FStream.Position := FPos;
  end;
  Result := FStream.Read(pBuffer, pCount);
  Inc(FPos, Result);
  FGuard.Check(FTableName, -1, FPos >= FSize);
  if (Result <= 0) and (pCount > 0) and (FPos < FSize) then
    raise EPipeModError.CreateCode(PDX_E_SHORT_READ, Format('paradox: %s.%s: the BDE ended a BLOB of %d bytes after %d',
      [PmAscii(FTableName), PmAscii(FField.FieldName), FSize, FPos])).At(FTableName, FField.FieldName, -1, -1);
end;

{ TPdxOptions }

class function TPdxOptions.Standard: TPdxOptions;
begin
  Result := Default(TPdxOptions);
  Result.BdeKey := PDX_BDE_KEY;
  Result.WaitMs := STANDARD_WAIT_MS;
end;

{ TParadoxDriver }

constructor TParadoxDriver.Create(const pContext: IPipeModContext; const pOptions: TPdxOptions);
begin
  inherited Create;
  FContext := pContext;
  FOptions := pOptions;
  FLdCodepages := TDictionary<string, Integer>.Create;
  FBlobSlot := TPdxBlobSlot.Create;
end;

destructor TParadoxDriver.Destroy;
begin
  Close;
  FBlobSlot.Free;
  FLdCodepages.Free;
  inherited;
end;

function TParadoxDriver.Kind: string;
begin
  Result := PDX_KIND;
end;

function TParadoxDriver.Caps: TArray<string>;
begin
  SetLength(Result, Length(CAP_LIST));
  for var i := 0 to High(CAP_LIST) do
    Result[i] := CAP_LIST[i];
end;

function TParadoxDriver.Info: TPipeModDriverInfo;
var
  VDll: string;
  VVersion: Cardinal;
begin
  Result := Default(TPipeModDriverInfo);
  Result.Name := 'BDE';
  if PdxProbeBde(FOptions.BdeKey, VDll) = '' then
  begin
    VVersion := GetFileVersion(VDll);
    if VVersion <> Cardinal(-1) then
      Result.Version := Format('%d.%d', [LongRec(VVersion).Hi, LongRec(VVersion).Lo]);
  end;
end;

procedure TParadoxDriver.SessionPassword(Sender: TObject; var pContinue: Boolean);
begin
  // never a prompt: a module has no user. Without conn "password" a protected table is refused by BDE (E_OPEN).
  pContinue := False;
end;

procedure TParadoxDriver.RequireOpen;
begin
  if FSession = nil then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'paradox: no open connection');
end;

function TParadoxDriver.OtherBdeMode(const pConn: TJSONObject): TPdxOtherBde;
begin
  var VText: string := if FOptions.OtherBde <> '' then FOptions.OtherBde else PmStr(pConn, CONN_OTHER_BDE);
  if VText = '' then
    Exit(obRefuse);
  for Result := Low(TPdxOtherBde) to High(TPdxOtherBde) do
    if SameText(VText, OTHER_BDE_NAMES[Result]) then
      Exit;
  raise EPipeModError.CreateCode(E_OPEN, Format('paradox: other-bde is "allow" or "refuse", not "%s"', [PmAscii(VText)]));
end;

function TParadoxDriver.Open(const pConn: TJSONObject; pWrite: Boolean; const pJob: TPipeModJob): TPipeModOpenInfo;
var
  VDll, VMissing, VNetDir, VPassword: string;
begin
  if pWrite then
    raise EPipeModError.CreateCode(E_READ_ONLY, 'paradox is a read-only kind (S8): open write-new refused');
  if FSession <> nil then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'paradox: the connection is already open');
  VMissing := PdxProbeBde(FOptions.BdeKey, VDll);
  if VMissing <> '' then
    raise EPipeModError.CreateCode(E_DRIVER_MISSING, VMissing);
  FDirectory := PmStr(pConn, CONN_DIRECTORY);
  if FDirectory = '' then
    raise EPipeModError.CreateCode(E_OPEN, 'paradox conn has no "directory"');
  FDirectory := ExcludeTrailingPathDelimiter(TPath.GetFullPath(FDirectory));
  if not TDirectory.Exists(FDirectory) then
    raise EPipeModError.CreateCode(E_OPEN, Format('paradox directory not found: %s', [PmAscii(FDirectory)]));
  FLangDriver := PmStr(pConn, CONN_LANGDRIVER);
  FCodepage := PmInt32(pConn, CONN_CODEPAGE, 0);
  VNetDir := PmStr(pConn, CONN_NETDIR);
  VPassword := PmStr(pConn, CONN_PASSWORD);
  if (VNetDir <> '') and not TDirectory.Exists(VNetDir) then
    raise EPipeModError.CreateCode(E_OPEN, Format('paradox netdir not found: %s', [PmAscii(VNetDir)]));
  if Length(ExcludeTrailingPathDelimiter(VNetDir)) > BDE_DIR_MAX then
    raise EPipeModError.CreateCode(E_OPEN, Format('paradox netdir is longer than %d characters, the BDE cannot use it: %s',
      [BDE_DIR_MAX, PmAscii(VNetDir)]));
  FreeAndNil(FGuard);
  FGuard := TPdxBdeGuard.Create(FContext, OtherBdeMode(pConn));
  try
    FGuard.Enter(FOptions.WaitMs);
  except
    FreeAndNil(FGuard);
    raise;
  end;
  FOwnTmpDir := pJob.TmpDir = '';
  FTmpDir := if FOwnTmpDir then TPath.Combine(TPath.GetTempPath, OWN_TMP_PREFIX + TGUID.NewGuid.ToString)
    else pJob.TmpDir;
  CreateFolderIfMissing(FTmpDir);  { the own temp folder exists while the connection is open, wherever the BDE works }
  var VWorkDir: string := FTmpDir;
  if Length(TPath.Combine(FTmpDir, PRIVATE_SUBDIR)) > BDE_DIR_MAX then
  begin
    FShortDir := ShortBdeDir;
    SweepShortBdeDirs(ExtractFileDir(FShortDir)); { what a killed module left there }
    VWorkDir := FShortDir;
  end;
  CreateFolderIfMissing(TPath.Combine(VWorkDir, PRIVATE_SUBDIR));
  if VNetDir = '' then
  begin
    VNetDir := TPath.Combine(VWorkDir, NET_SUBDIR);
    CreateFolderIfMissing(VNetDir);
  end;
  FSession := TSession.Create(nil);
  try
    FSession.SessionName := SESSION_PREFIX + TGUID.NewGuid.ToString;
    FSession.PrivateDir := TPath.Combine(VWorkDir, PRIVATE_SUBDIR);
    FSession.NetFileDir := VNetDir;
    FSession.OnPassword := SessionPassword;
    FSession.Open; // the session lives from Open to Close of the connection (Close frees it); the except below frees it on a failed open
  except
    on E: Exception do
    begin
      FreeAndNil(FSession);
      FreeAndNil(FGuard);
      DropOwnTmpDir;
      Exception.RaiseOuterException(EPipeModError.CreateCode(E_OPEN, 'paradox: the BDE session did not open (see native)')
        .WithNative(E.Message));
    end;
  end;
  try
    FGuard.Watch;
  except
    Close;
    raise;
  end;
  if VPassword <> '' then
    try
      FSession.AddPassword(VPassword);
    except // dl:ok try-except-swallowed@61a9 -- not swallowed: reported as warning W_PASSWORD_REFUSED below
      on E: Exception do
        // the password only serves protected tables: the connection stays usable, each protected table is E_OPEN
        FContext.Warning(PDX_W_PASSWORD, 'paradox: BDE refused the conn "password" (a Paradox password has at most ' +
          '15 characters); password-protected tables will not open', '', '');
    end;
  FContext.Log(Format('paradox: BDE %s, directory %s; no snapshot -- the directory must not be written to while ' +
    'it is read', [VDll, FDirectory]));
  Result := Default(TPipeModOpenInfo);
  Result.ReadOnly := True;
  Result.Server := FDirectory;
end;

function TParadoxDriver.ListTables: TArray<TPipeModTable>;
var
  VFiles: TArray<string>;
  VTable: TPipeModTable;
begin
  RequireOpen;
  Result := nil;
  VFiles := TDirectory.GetFiles(FDirectory, '*' + TABLE_EXT, TSearchOption.soTopDirectoryOnly);
  TArray.Sort<string>(VFiles, TIStringComparer.Ordinal);
  for var VFile in VFiles do
    if SameText(TPath.GetExtension(VFile), TABLE_EXT) then
    begin
      VTable.Name := TPath.GetFileNameWithoutExtension(VFile);
      VTable.Kind := 'table';
      VTable.Rows := -1;
      Result := Result + [VTable];
    end;
end;

function TParadoxDriver.TableName(const pTable: string): string;
var
  VFile: string;
begin
  RequireOpen;
  if (pTable = '') or (pTable.IndexOfAny(['\', '/', ':']) >= 0) then
    raise EPipeModError.CreateCode(E_NO_TABLE, Format('paradox: no table %s', [PmAscii(pTable)])).At(pTable, '', -1, -1);
  VFile := TPath.Combine(FDirectory, if SameText(TPath.GetExtension(pTable), TABLE_EXT) then pTable
    else pTable + TABLE_EXT);
  if not TFile.Exists(VFile) then
    raise EPipeModError.CreateCode(E_NO_TABLE, Format('paradox: no table %s in %s', [PmAscii(pTable),
      PmAscii(FDirectory)])).At(pTable, '', -1, -1);
  Result := TPath.GetFileName(VFile);
end;

function TParadoxDriver.OpenTable(const pTable: string): TTable;
begin
  Result := TTable.Create(nil);
  try
    Result.SessionName := FSession.SessionName;
    Result.DatabaseName := FDirectory;
    Result.TableName := TableName(pTable);
    Result.TableType := ttParadox;
    Result.ReadOnly := True;
    Result.Exclusive := False;
    try
      Result.Open; // returns the OPEN table: every caller frees it in its finally; the outer except frees it on a failed open
    except
      on E: EPipeModError do
        raise;
      on E: Exception do
        Exception.RaiseOuterException(EPipeModError.CreateCode(E_OPEN, Format('paradox: cannot open table %s (see native)', [PmAscii(pTable)]))
          .At(pTable, '', -1, -1).WithNative(E.Message));
    end;
  except
    Result.Free;
    raise;
  end;
end;

function TParadoxDriver.LdCodepage(const pDriver: string): Integer;
var
  VCursor: hDBICur;
  VLd: LDDesc;
begin
  if FLdCodepages.Count = 0 then
  begin
    Check(DbiOpenLdList(VCursor));
    try
      while DbiGetNextRecord(VCursor, dbiNOLOCK, @VLd, nil) = DBIERR_NONE do
        // the first entry of a name wins (BDE lists 'ascii' twice: Paradox cp437, then a Japanese cp932 one)
        FLdCodepages.TryAdd(UpperCase(string(AnsiString(VLd.szName))), VLd.iCodePage);
    finally
      DbiCloseCursor(VCursor);
    end;
  end;
  if not FLdCodepages.TryGetValue(UpperCase(pDriver), Result) then
    Result := 0;
end;

function TParadoxDriver.TableCodepage(const pTable: TTable; out pDriver: string): Integer;
var
  VProps: CURProps;
begin
  Check(DbiGetCursorProps(pTable.Handle, VProps));
  pDriver := string(AnsiString(VProps.szLangDriver));
  if FLangDriver <> '' then
    pDriver := FLangDriver;
  Result := if FCodepage <> 0 then FCodepage else LdCodepage(pDriver);
end;

function TParadoxDriver.KeyOf(const pTable: TTable): TArray<string>;
begin
  Result := nil;
  pTable.IndexDefs.Update;
  for var i := 0 to pTable.IndexDefs.Count - 1 do  // dl:ok index-loop-to-for-in@ec2f -- a for-in loop over a collection yields TCollectionItem and would need a cast
    if ixPrimary in pTable.IndexDefs[i].Options then
      Exit(pTable.IndexDefs[i].Fields.Split([';'], TStringSplitOptions.ExcludeEmpty));
end;

function NativeName(const pField: TField): string;
begin
  case pField.DataType of
    ftString, ftFixedChar: Result := Format('Alpha(%d)', [pField.Size]);
    ftFloat: Result := 'Number';
    ftCurrency: Result := 'Money';
    ftBCD, ftFMTBcd: Result := Format('BCD(%d,%d)', [TFieldDef(pField.DataSet.FieldDefs.Find(pField.FieldName)).Precision,
      pField.Size]);
    ftSmallint: Result := 'Short';
    ftInteger: Result := 'Long Integer';
    ftAutoInc: Result := 'Autoincrement';
    ftDate: Result := 'Date';
    ftTime: Result := 'Time';
    ftDateTime, ftTimeStamp: Result := 'Timestamp';
    ftBoolean: Result := 'Logical';
    ftMemo, ftWideMemo: Result := 'Memo';
    ftFmtMemo: Result := 'Formatted Memo';
    ftBlob: Result := 'Binary';
    ftGraphic: Result := 'Graphic';
    ftParadoxOle, ftDBaseOle: Result := 'OLE';
    ftBytes, ftVarBytes: Result := Format('Bytes(%d)', [pField.Size]);
  else
    Result := FieldTypeNames[pField.DataType];
  end;
end;

function KindOf(pType: TFieldType): TPdxValueKind;
begin
  case pType of
    ftString, ftFixedChar: Result := pvText;
    ftFloat: Result := pvFloat;
    ftCurrency: Result := pvMoney;
    ftBCD, ftFMTBcd: Result := pvBcd;
    ftSmallint: Result := pvSmall;
    ftInteger, ftWord, ftAutoInc: Result := pvInt;
    ftDate: Result := pvDate;
    ftTime: Result := pvTime;
    ftDateTime, ftTimeStamp: Result := pvStamp;
    ftBoolean: Result := pvBool;
    ftMemo, ftWideMemo: Result := pvMemo;
    ftFmtMemo, ftBlob, ftGraphic, ftParadoxOle, ftDBaseOle, ftTypedBinary: Result := pvBlob;
    ftBytes, ftVarBytes: Result := pvBytes;
  else
    Result := pvUnsupported;
  end;
end;

function TParadoxDriver.ColumnOf(const pField: TField; const pKey: TArray<string>; pCodepage: Integer;
  const pDriver: string; out pKind: TPdxValueKind): TPipeModColumn;
const
  WIRES: array[TPdxValueKind] of TPipeModWireType = (pwUnsupported, pwText, pwF64, pwDec, pwDec, pwI16, pwI32,
    pwDate, pwTime, pwTs, pwBool, pwMemo, pwBlob, pwBytes);
var
  VDef: TFieldDef;
begin
  pKind := KindOf(pField.DataType);
  Result := Default(TPipeModColumn);
  Result.Name := pField.FieldName;
  Result.Wire := WIRES[pKind];
  Result.Native := NativeName(pField);
  VDef := pField.DataSet.FieldDefs.Find(pField.FieldName);
  Result.Nullable := not VDef.Required;
  Result.Identity := pField.DataType = ftAutoInc;
  for var VName in pKey do
    if SameText(VName, pField.FieldName) then
      Result.Key := True;
  case pKind of
    pvText, pvMemo:
      begin
        Result.Size := if pKind = pvText then pField.Size else 0;
        Result.Charset := pDriver;
        Result.Codepage := pCodepage;
      end;
    pvMoney:
      begin
        Result.Precision := MONEY_PRECISION;
        Result.Scale := MONEY_SCALE;
      end;
    pvBcd:
      begin
        Result.Precision := VDef.Precision;
        Result.Scale := pField.Size;
      end;
    pvBytes:
      Result.Size := pField.Size;
  end;
end;

function TParadoxDriver.Describe(const pTable: string): TPipeModTableInfo;
var
  VTable: TTable;
  VKind: TPdxValueKind;
  VDriver: string;
  VCodepage: Integer;
begin
  VTable := OpenTable(pTable);
  try
    Result := Default(TPipeModTableInfo);
    Result.Key := KeyOf(VTable);
    VCodepage := TableCodepage(VTable, VDriver);
    for var i := 0 to VTable.FieldCount - 1 do
      Result.Columns := Result.Columns + [ColumnOf(VTable.Fields[i], Result.Key, VCodepage, VDriver, VKind)];
    Result.Rows := VTable.RecordCount;
    FGuard.Check(pTable, -1, True);
  finally
    VTable.Free;
  end;
end;

{ revision 2, cap field-meta: label = the field name as BDE gives it, table_meta.label = the file name without .db,
  source = <dir>\<file>.db (never the password). The type facts are those of Describe; no scan, no .VAL keys. }
function TParadoxDriver.DescribeMeta(const pTable: string): TPipeModTableMeta;
var
  VFile: string;
begin
  VFile := TableName(pTable);
  Result := Default(TPipeModTableMeta);
  Result.Info := Describe(pTable);
  Result.TableLabel := TPath.GetFileNameWithoutExtension(VFile);
  Result.Source := TPath.Combine(FDirectory, VFile);
  SetLength(Result.Columns, Length(Result.Info.Columns));
  for var i := 0 to High(Result.Columns) do
  begin
    Result.Columns[i] := TPipeModColumnMeta.Empty;
    Result.Columns[i].SourceLabel := Result.Info.Columns[i].Name;
  end;
end;

function TParadoxDriver.Count(const pTable: string): Int64;
var
  VTable: TTable;
begin
  VTable := OpenTable(pTable);
  try
    Result := VTable.RecordCount;
    FGuard.Check(pTable, -1, True);
  finally
    VTable.Free;
  end;
end;

procedure TParadoxDriver.ApplyOrder(const pTable: TTable; const pOrderBy: TArray<string>);
var
  VWanted: string;
begin
  if pOrderBy = nil then
    Exit;
  VWanted := string.Join(';', pOrderBy);
  if SameText(VWanted, string.Join(';', KeyOf(pTable))) then
    Exit;
  for var i := 0 to pTable.IndexDefs.Count - 1 do  // dl:ok index-loop-to-for-in@ec2f -- a for-in loop over a collection yields TCollectionItem and would need a cast
    if SameText(pTable.IndexDefs[i].Fields, VWanted) and (ixDescending not in pTable.IndexDefs[i].Options) and
      (ixExpression not in pTable.IndexDefs[i].Options) then
    begin
      pTable.IndexName := pTable.IndexDefs[i].Name;
      Exit;
    end;
  raise EPipeModError.CreateCode(E_UNSUPPORTED, Format('paradox: no index of %s has exactly the fields %s ' +
    '(order_by needs the primary key or an ascending index)', [PmAscii(FTableName), PmAscii(VWanted)]))
    .At(FTableName, '', -1, -1);
end;

procedure TParadoxDriver.BeginRead(const pRequest: TPipeModRead; out pColumns: TArray<TPipeModColumn>);
var
  VKey: TArray<string>;
  VDriver: string;
  VCodepage: Integer;
  VField: TField;
  VColumn: TPdxColumn;
  VFmtWarned: Boolean;
begin
  CloseRead;
  FTable := OpenTable(pRequest.Table);
  try
    FTableName := pRequest.Table;
    VKey := KeyOf(FTable);
    VCodepage := TableCodepage(FTable, VDriver);
    ApplyOrder(FTable, pRequest.OrderBy);
    FColumns := nil;
    if pRequest.Columns = nil then
      for var i := 0 to FTable.FieldCount - 1 do
      begin
        VColumn.Field := FTable.Fields[i];
        VColumn.Info := ColumnOf(VColumn.Field, VKey, VCodepage, VDriver, VColumn.Kind);
        FColumns := FColumns + [VColumn];
      end
    else
      for var VWanted in pRequest.Columns do
      begin
        VField := FTable.FindField(VWanted.Name);
        if VField = nil then
          raise EPipeModError.CreateCode(E_NO_COLUMN, Format('paradox: table %s has no column %s',
            [PmAscii(FTableName), PmAscii(VWanted.Name)])).At(FTableName, VWanted.Name, -1, -1);
        VColumn.Field := VField;
        VColumn.Info := ColumnOf(VField, VKey, VCodepage, VDriver, VColumn.Kind);
        VColumn.Info.Name := VWanted.Name;
        FColumns := FColumns + [VColumn];
      end;
    VFmtWarned := False;
    SetLength(pColumns, Length(FColumns));
    for var i := 0 to High(FColumns) do
    begin
      pColumns[i] := FColumns[i].Info;
      FColumns[i].MoneyWarned := False;
      if FColumns[i].Field is TStringField then
        TStringField(FColumns[i].Field).Transliterate := False
      else if FColumns[i].Field is TBlobField then
        TBlobField(FColumns[i].Field).Transliterate := False;
      if (FColumns[i].Field.DataType = ftFmtMemo) and not VFmtWarned then
      begin
        FContext.Warning(PDX_W_FMTMEMO_RAW, Format('paradox: Formatted Memo %s.%s is delivered as raw bytes (blob): ' +
          'the format is not text', [PmAscii(FTableName), PmAscii(FColumns[i].Info.Name)]), FTableName,
          FColumns[i].Info.Name);
        VFmtWarned := True;
      end;
    end;
    // switching the index of an open table keeps the CURRENT record: start at the first row of the new order
    FTable.First;
    FStarted := False;
    FFinished := False;
    FRow := -1;
    FCountBefore := FTable.RecordCount;
  except
    CloseRead;
    raise;
  end;
end;

function TParadoxDriver.TextOf(const pColumn: TPdxColumn; const pBytes: TBytes; pCount: Integer): string;
var
  VLength: Integer;
begin
  if pCount = 0 then
    Exit('');
  if pColumn.Info.Codepage = 0 then
    raise EPipeModError.CreateCode(E_TEXT_ENCODING, Format('paradox: %s.%s: language driver "%s" has no known code ' +
      'page -- pass "codepage" in conn', [PmAscii(FTableName), PmAscii(pColumn.Info.Name),
      PmAscii(pColumn.Info.Charset)])).At(FTableName, pColumn.Info.Name, -1, FRow);
  VLength := MultiByteToWideChar(pColumn.Info.Codepage, MB_ERR_INVALID_CHARS, PAnsiChar(@pBytes[0]), pCount, nil, 0);
  if VLength = 0 then
    raise EPipeModError.CreateCode(E_TEXT_ENCODING, Format('paradox: %s.%s row %d: a byte does not map from code ' +
      'page %d', [PmAscii(FTableName), PmAscii(pColumn.Info.Name), FRow, pColumn.Info.Codepage]))
      .At(FTableName, pColumn.Info.Name, -1, FRow);
  SetLength(Result, VLength);
  MultiByteToWideChar(pColumn.Info.Codepage, MB_ERR_INVALID_CHARS, PAnsiChar(@pBytes[0]), pCount, PWideChar(Result),
    VLength);
end;

function ShortestFloat(pValue: Double): string;
begin
  for var VDigits := FLOAT_MIN_DIGITS to FLOAT_MAX_DIGITS do
  begin
    Result := FloatToStrF(pValue, ffGeneral, VDigits, 0, TFormatSettings.Invariant);
    if StrToFloat(Result, TFormatSettings.Invariant) = pValue then // dl:ok float-equality-comparison@1871 -- the bit-exact round trip IS the test
      Exit;
  end;
end;

function TParadoxDriver.ValueOf(pIndex: Integer): TPipeModValue;
var
  VField: TField;
  VBuffer: TValueBuffer;
  VCount: Integer;
  VStream: TStream;
  VBlob: IPipeModBlob;
  VMoney, VBack: Double;  // dl:ok money-as-float@4b9a -- the BDE hands a money field over as Double; the value goes to Currency at once and the way back is compared
  VCurrency: Currency;
  VMs: Int64;
begin
  VField := FColumns[pIndex].Field;
  if VField.IsNull then
    Exit(TPipeModValue.Null);
  case FColumns[pIndex].Kind of
    pvText:
      begin
        SetLength(VBuffer, VField.DataSize);
        VField.GetData(VBuffer, True);
        VCount := 0;
        while (VCount < Length(VBuffer)) and (VBuffer[VCount] <> 0) do
          Inc(VCount);
        Result := TPipeModValue.OfText(TextOf(FColumns[pIndex], VBuffer, VCount));
      end;
    pvFloat:
      Result := TPipeModValue.OfFloat(VField.AsFloat);
    pvMoney:
      begin
        VMoney := VField.AsFloat;
        if Abs(VMoney) < MONEY_LIMIT then
        begin
          VCurrency := VMoney;
          VBack := VCurrency;
          // exact on purpose: the 4-decimal form is used only when it reads back to the very same double
          if VBack = VMoney then // dl:ok float-equality-comparison@aca6 -- bit-exact round trip is the test
            Exit(TPipeModValue.OfText(CurrToStrF(VCurrency, ffFixed, MONEY_SCALE, TFormatSettings.Invariant)));
        end;
        if not FColumns[pIndex].MoneyWarned then
        begin
          FContext.Warning(PDX_W_MONEY_SCALE, Format('paradox: %s.%s holds a Money value with more than %d decimals; ' +
            'it travels as its shortest exact decimal', [PmAscii(FTableName), PmAscii(FColumns[pIndex].Info.Name),
            MONEY_SCALE]), FTableName, FColumns[pIndex].Info.Name);
          FColumns[pIndex].MoneyWarned := True;
        end;
        Result := TPipeModValue.OfText(ShortestFloat(VMoney));
      end;
    pvBcd:
      begin
        SetLength(VBuffer, SizeOf(TBcd));
        VField.GetData(VBuffer, True);
        Result := TPipeModValue.OfText(BcdToStr(PBcd(@VBuffer[0])^, TFormatSettings.Invariant));
      end;
    pvSmall, pvInt:
      Result := TPipeModValue.OfInt(VField.AsInteger);
    pvDate:
      begin
        SetLength(VBuffer, SizeOf(Integer));
        VField.GetData(VBuffer, True);
        // native BDE date = days since 0001-01-01 PLUS ONE (TDateTimeRec.Date)
        Result := TPipeModValue.OfStamp(PInteger(@VBuffer[0])^ - 1, 0);
      end;
    pvTime:
      begin
        SetLength(VBuffer, SizeOf(Integer));
        VField.GetData(VBuffer, True);
        Result := TPipeModValue.OfStamp(0, Cardinal(PInteger(@VBuffer[0])^) * UNITS_PER_MS);
      end;
    pvStamp:
      begin
        SetLength(VBuffer, SizeOf(Double));
        VField.GetData(VBuffer, True);
        // native BDE timestamp = milliseconds since 0001-01-01 PLUS ONE DAY (TDateTimeRec.DateTime)
        VMs := Round(PDouble(@VBuffer[0])^);
        Result := TPipeModValue.OfStamp(VMs div MS_PER_DAY - 1, Cardinal(VMs mod MS_PER_DAY) * UNITS_PER_MS);
      end;
    pvBool:
      Result := TPipeModValue.OfBool(VField.AsBoolean);
    pvMemo:
      begin
        VStream := VField.DataSet.CreateBlobStream(VField, bmRead);
        try
          SetLength(VBuffer, VStream.Size);
          if Length(VBuffer) > 0 then
            VStream.ReadBuffer(VBuffer[0], Length(VBuffer));
        finally
          VStream.Free;
        end;
        Result := TPipeModValue.OfBytes(TEncoding.UTF8.GetBytes(TextOf(FColumns[pIndex], VBuffer, Length(VBuffer))));
      end;
    pvBlob:
      begin
        VStream := VField.DataSet.CreateBlobStream(VField, bmRead);
        try
          VBlob := TPdxBlob.Create(VField, FBlobSlot, FGuard, FTableName, VStream.Size);
        finally
          VStream.Free;
        end;
        FRowBlobs := FRowBlobs + [VBlob];
        Result := TPipeModValue.OfBlob(VBlob);
      end;
    pvBytes:
      begin
        SetLength(VBuffer, VField.DataSize);
        VField.GetData(VBuffer, True);
        Result := TPipeModValue.OfBytes(VBuffer);
      end;
  else
    raise EPipeModError.CreateCode(E_TYPE_UNSUPPORTED, Format('paradox: %s.%s: type %s has no wire type',
      [PmAscii(FTableName), PmAscii(FColumns[pIndex].Info.Name), PmAscii(FColumns[pIndex].Info.Native)]))
      .At(FTableName, FColumns[pIndex].Info.Name, -1, FRow);
  end;
end;

procedure TParadoxDriver.ReleaseRowBlobs;
begin
  for var VBlob in FRowBlobs do
    (VBlob as TPdxBlob).Release;
  FRowBlobs := nil;
end;

procedure TParadoxDriver.NextRow;
begin
  if not FStarted then
  begin
    FStarted := True;
    Exit;
  end;
  try
    FTable.Next;
  except
    on E: Exception do
    begin
      FGuard.Check(FTableName, FRow, True); // names the cause when another program is it
      Exception.RaiseOuterException(EPipeModError.CreateCode(E_INTERNAL, Format('paradox: %s: the BDE stopped after row %d ' +
        '(see native)', [PmAscii(FTableName), FRow])).At(FTableName, '', -1, FRow).WithNative(E.Message));
    end;
  end;
end;

{ The BDE said "end of table": is it? A table that others write to may have a new count; then the rows read must lie
  between the two counts, and the reader is told. }
procedure TParadoxDriver.CheckRowCount;
var
  VAfter, VRead: Int64;
begin
  VAfter := FTable.RecordCount;
  VRead := FRow + 1;
  if (VRead = FCountBefore) and (VRead = VAfter) then
    Exit;
  if (FCountBefore = VAfter) or (VRead < Min(FCountBefore, VAfter)) or (VRead > Max(FCountBefore, VAfter)) then
    raise EPipeModError.CreateCode(PDX_E_SHORT_READ, Format('paradox: %s: %d row(s) read, but the table has %d (%d at ' +
      'the start of the read)', [PmAscii(FTableName), VRead, VAfter, FCountBefore])).At(FTableName, '', -1, FRow);
  FContext.Warning(PDX_W_TABLE_CHANGED, Format('paradox: %s was changed while it was read: %d row(s) at the start, %d at ' +
    'the end, %d read; rows may be missing', [PmAscii(FTableName), FCountBefore, VAfter, VRead]), FTableName, '');
end;

function TParadoxDriver.ReadRow(out pRow: TPipeModRow): Boolean;
begin
  pRow := nil;
  ReleaseRowBlobs;
  if FTable = nil then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'paradox: ReadRow without BeginRead');
  NextRow;
  if FTable.Eof then
  begin
    FGuard.Check(FTableName, FRow, True);
    CheckRowCount;
    FFinished := True;
    Exit(False);
  end;
  Inc(FRow);
  SetLength(pRow, Length(FColumns));
  for var i := 0 to High(FColumns) do
    try
      pRow[i] := ValueOf(i);
    except
      on E: EPipeModError do
        raise;
      on E: Exception do
        Exception.RaiseOuterException(EPipeModError.CreateCode(E_INTERNAL, Format('paradox: %s.%s row %d: BDE refused the value (see native)',
          [PmAscii(FTableName), PmAscii(FColumns[i].Info.Name), FRow])).At(FTableName, FColumns[i].Info.Name, -1, FRow)
          .WithNative(E.Message));
    end;
  FGuard.Check(FTableName, FRow, False);
  Result := True;
end;

procedure TParadoxDriver.CloseRead;
begin
  ReleaseRowBlobs;
  FColumns := nil;
  if (FTable <> nil) and not FFinished and Assigned(FOptions.OnPartial) then
    FOptions.OnPartial(FTableName);
  FreeAndNil(FTable);
end;

procedure TParadoxDriver.EndRead;
begin
  CloseRead;
end;

procedure TParadoxDriver.BeginWrite(const pRequest: TPipeModWrite);
begin
  raise ReadOnlyKind;
end;

procedure TParadoxDriver.WriteRow(const pRow: TPipeModRow);
begin
  raise ReadOnlyKind;
end;

procedure TParadoxDriver.CommitBatch;
begin
  raise ReadOnlyKind;
end;

procedure TParadoxDriver.RollbackBatch;
begin
  raise ReadOnlyKind;
end;

procedure TParadoxDriver.EndWrite;
begin
  // nothing to roll back: a read-only kind never started a write
end;

procedure TParadoxDriver.Truncate(const pTable: string);
begin
  raise ReadOnlyKind;
end;

procedure TParadoxDriver.DropFolder(const pDir: string);
begin
  if (pDir <> '') and TDirectory.Exists(pDir) then
    try
      TDirectory.Delete(pDir, True);
    except
      on E: Exception do
        FContext.Log(Format('paradox: could not delete the temp folder %s: %s', [pDir, PmAscii(E.Message)]));
    end;
end;

procedure TParadoxDriver.DropOwnTmpDir;
begin
  if FOwnTmpDir then
    DropFolder(FTmpDir);
  DropFolder(FShortDir);
  FTmpDir := '';
  FShortDir := '';
  FOwnTmpDir := False;
end;

procedure TParadoxDriver.Close;
begin
  CloseRead;
  FreeAndNil(FSession);
  FreeAndNil(FGuard); // after the session: the next run must find the BDE closed
  DropOwnTmpDir;
end;

function ParadoxDriverFactory(const pOptions: TPdxOptions): TPipeModDriverFactory;
var
  VOptions: TPdxOptions;
begin
  VOptions := pOptions;
  Result :=
    function(const pContext: IPipeModContext): IPipeModDriver
    begin
      Result := TParadoxDriver.Create(pContext, VOptions);
    end;
end;

function ParadoxDriverFactory(const pBdeKey: string): TPipeModDriverFactory;
var
  VOptions: TPdxOptions;
begin
  VOptions := TPdxOptions.Standard;
  VOptions.BdeKey := pBdeKey;
  Result := ParadoxDriverFactory(VOptions);
end;

end.
