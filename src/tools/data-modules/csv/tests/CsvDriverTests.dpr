program CsvDriverTests;

{$APPTYPE CONSOLE}

{ drag-lint 1.67 lane PIPEMOD-CSV (SPEC-PIPEMOD sections 4, 8.3, 10): in-process tests of the dl-data-csv driver --
  seed folders without export.json (every column text), typed folders written through write-new (every wire type),
  the S1 read-only and S2 job-owned rules, one batch = one transaction (commit, rollback, crash recovery), truncate,
  cancel, the standalone CLI (export -> import --new -> export round trip) and the protocol loop over memory streams.
  Output: PASS / FAIL lines, then "SUMMARY pass=N fail=M"; exit 0 only when fail=0 and at least one check ran.
  Arg 1: a NEW scratch root (created, deleted at the end). }

uses
  DRagLint.Core.DirWalk in '..\..\..\..\core\DRagLint.Core.DirWalk.pas',
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.IOUtils,
  System.Hash,
  System.Generics.Collections,
  DRagLint.PipeMod.Protocol in '..\..\..\..\pipemod\DRagLint.PipeMod.Protocol.pas',
  DRagLint.PipeMod.Wire in '..\..\..\..\pipemod\DRagLint.PipeMod.Wire.pas',
  DRagLint.PipeMod.Driver in '..\..\..\..\pipemod\DRagLint.PipeMod.Driver.pas',
  DRagLint.PipeMod.CsvText in '..\..\..\..\pipemod\DRagLint.PipeMod.CsvText.pas',
  DRagLint.PipeMod.ModuleMain in '..\..\..\..\pipemod\DRagLint.PipeMod.ModuleMain.pas',
  PipeMod.Csv.Driver in '..\PipeMod.Csv.Driver.pas',
  DRagLint.Core.Model in '..\..\..\..\core\DRagLint.Core.Model.pas',
  DRagLint.Core.PageHint in '..\..\..\..\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\..\..\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\..\..\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FormText in '..\..\..\..\core\DRagLint.Core.FormText.pas',
  DRagLint.Core.ThreadEnd in '..\..\..\..\core\DRagLint.Core.ThreadEnd.pas';

const
  CRLF = #13#10;
  BIG_BLOB = 70_000;
  BLOB_MOD = 251;
  TX_FIRST = 10;
  TX_SECOND = 5;
  TX_LOST = 5;
  CANCEL_ROWS = 3000;
  TORN = '"99","torn';
  { fixture values (expected values are literals here, never read through the module under test) }
  SEED_ROWS = 3;
  SEED_COLUMNS = 3;
  CSV_CAPS = 'blob-stream count-exact field-meta read truncate write-new';
  TYPED_ROWS = 3;
  BLOB_COLUMN = 14;
  CHAIN_HEX_LEN = 64;
  NO_ROW = -2;
  DAY_2021 = 738_000;
  LAST_TIME_UNIT = 863_999_999;
  SOME_TIME_UNITS = 12_345_678;
  TEN_HOURS_UNITS = 360_000_000;
  ZONE_UNITS = 5;
  F32_VALUE = 1.5;
  F64_VALUE = 0.1;
  F32_EDGE = 3.25;
  F64_EDGE = 1E300;
  DEC_TEXT = '-12345.678901234567890123';
  PROTO_ROWS = 3;
  PROTO_BATCHES = 2;
  PROTO_COUNTS = '3 0';

type
  TTestContext = class(TInterfacedObject, IPipeModContext)
  private
    FCancelFlag: Boolean;
    FWarnings: Integer;
  public
    procedure Warning(const pCode, pMsg, pTable, pColumn: string);
    procedure Log(const pMsg: string);
    function Cancelled: Boolean;
    property CancelFlag: Boolean read FCancelFlag write FCancelFlag;
    property Warnings: Integer read FWarnings;
  end;

var
  GPass, GFail: Integer;
  GRoot: string;

procedure TTestContext.Warning(const pCode, pMsg, pTable, pColumn: string);
begin
  Inc(FWarnings);
end;

procedure TTestContext.Log(const pMsg: string);
begin
  { the tests read no log lines }
end;

function TTestContext.Cancelled: Boolean;
begin
  Result := CancelFlag;
end;

procedure Check(const pName: string; pOk: Boolean; const pDetail: string = '');
begin
  if pOk then
  begin
    Inc(GPass);
    Writeln('PASS ', pName);
  end
  else
  begin
    Inc(GFail);
    Writeln('FAIL ', pName, ' ', pDetail);
  end;
end;

function Dir(const pName: string): string;
begin
  Result := TPath.Combine(GRoot, pName);
end;

procedure PutText(const pPath, pText: string);
begin
  TDirectory.CreateDirectory(TPath.GetDirectoryName(pPath));
  TFile.WriteAllBytes(pPath, TEncoding.UTF8.GetBytes(pText));
end;

function NewDriver(const pContext: IPipeModContext = nil): IPipeModDriver;
begin
  Result := CsvDriverFactory()(if pContext <> nil then pContext else TTestContext.Create as IPipeModContext);
end;

function Conn(const pDir: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('directory', pDir);
end;

function Job(const pId: string; pCreateNew: Boolean = False): TPipeModJob;
begin
  Result := Default(TPipeModJob);
  Result.Id := pId;
  Result.CreateNew := pCreateNew;
end;

{ Opens and frees pConn (callers pass a fresh object); '' or the error code. The caller closes the driver. }
function TryOpen(const pDriver: IPipeModDriver; const pConn: TJSONObject; pWrite: Boolean;
  const pJob: TPipeModJob): string;
begin
  try
    try
      pDriver.Open(pConn, pWrite, pJob); // dl:ok dataset-open-without-close@f9cc -- REVIEWED 2026-12-05 v167 PIPEMOD-CSV: a driver open, not a dataset; the calling test closes or releases the driver
      Result := '';
    except
      on E: EPipeModError do
        Result := E.Code;
      on E: Exception do
        Result := E.ClassName + ' ' + E.Message;
    end;
  finally
    pConn.Free; // dl:ok free-of-parameter@e5e1 -- REVIEWED 2026-12-05 v167 PIPEMOD-CSV: TryOpen takes ownership by contract, every caller passes a fresh Conn(...)
  end;
end;

function CodeOf(const pProc: TProc): string;
begin
  try
    pProc();
    Result := '';
  except
    on E: EPipeModError do
      Result := E.Code;
    on E: Exception do
      Result := E.ClassName + ' ' + E.Message;
  end;
end;

function Col(const pName: string; pWire: TPipeModWireType; pKey: Boolean = False): TPipeModColumn;
begin
  Result := Default(TPipeModColumn);
  Result.Name := pName;
  Result.Wire := pWire;
  Result.Nullable := not pKey;
  Result.Key := pKey;
end;

{ Every row of the read. A blob that came back as a stream (Blob set: TPipeModValue allows AsBytes OR Blob, and a
  driver hands a stream out for a blob above the request's InlineBlob) is read into AsBytes at once, because
  IPipeModDriver.ReadRow keeps a stream valid only until the next ReadRow / EndRead. pStreamed counts those values
  (v167 REDFIX-167: since TAILS167B B2 the CSV driver streams a long base64 blob field). }
function ReadAll(const pDriver: IPipeModDriver; const pRequest: TPipeModRead;
  out pColumns: TArray<TPipeModColumn>; out pStreamed: Integer): TArray<TPipeModRow>; overload;
var
  VRow, VCopy: TPipeModRow;
begin
  Result := nil;
  pStreamed := 0;
  pDriver.BeginRead(pRequest, pColumns);
  try
    while pDriver.ReadRow(VRow) do
    begin
      VCopy := Copy(VRow);
      for var i := 0 to High(VCopy) do
        if VCopy[i].Blob <> nil then
        begin
          VCopy[i] := TPipeModValue.OfBytes(PmBlobBytes(VCopy[i].Blob));
          Inc(pStreamed);
        end;
      Result := Result + [VCopy];
    end;
  finally
    pDriver.EndRead;
  end;
end;

function ReadAll(const pDriver: IPipeModDriver; const pRequest: TPipeModRead;
  out pColumns: TArray<TPipeModColumn>): TArray<TPipeModRow>; overload;
var
  VStreamed: Integer;
begin
  Result := ReadAll(pDriver, pRequest, pColumns, VStreamed);
end;

function DirDigest(const pDir: string): string;
var
  VFiles: TArray<string>;
begin
  Result := '';
  if not TDirectory.Exists(pDir) then
    Exit('<none>');
  VFiles := TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories);
  TArray.Sort<string>(VFiles);
  for var VFile in VFiles do
    Result := Result + ExtractRelativePath(IncludeTrailingPathDelimiter(pDir), VFile) + '=' +
      THashSHA2.GetHashStringFromFile(VFile) + ';';
  for var VSub in TDirectory.GetDirectories(pDir, '*', TSearchOption.soAllDirectories) do
    Result := Result + 'dir:' + ExtractRelativePath(IncludeTrailingPathDelimiter(pDir), VSub) + ';';
end;

function MemoText(const pValue: TPipeModValue): string;
begin
  Result := if pValue.AsBytes <> nil then TEncoding.UTF8.GetString(pValue.AsBytes) else pValue.AsText;
end;

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result := (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

function SameSingle(pA, pB: Double): Boolean;
var
  VA, VB: Single;
begin
  VA := pA;
  VB := pB;
  Result := VA = VB; // dl:ok float-equality-comparison@6a9c -- REVIEWED 2026-12-05 v167 PIPEMOD-CSV: bit-exact round trip is the property under test; an epsilon would accept a lossy text form
end;

function SameVal(const pColumn: TPipeModColumn; const pA, pB: TPipeModValue): Boolean;
begin
  if pA.IsNull or pB.IsNull then
    Exit(pA.IsNull = pB.IsNull);
  case pColumn.Wire of
    pwBool, pwI16, pwI32, pwI64:
      Result := pA.AsInt = pB.AsInt;
    pwF32:
      Result := SameSingle(pA.AsFloat, pB.AsFloat);
    pwF64:
      Result := pA.AsFloat = pB.AsFloat;
    pwDec, pwText:
      Result := pA.AsText = pB.AsText;
    pwDate:
      Result := pA.Days = pB.Days;
    pwTime:
      Result := pA.TimeUnits = pB.TimeUnits;
    pwTs:
      Result := (pA.Days = pB.Days) and (pA.TimeUnits = pB.TimeUnits);
    pwTsTz:
      Result := (pA.Days = pB.Days) and (pA.TimeUnits = pB.TimeUnits) and (pA.Zone = pB.Zone);
    pwTimeTz:
      Result := (pA.TimeUnits = pB.TimeUnits) and (pA.Zone = pB.Zone);
    pwBytes, pwBlob:
      Result := SameBytes(pA.AsBytes, pB.AsBytes);
    pwMemo:
      Result := MemoText(pA) = MemoText(pB);
  else
    Result := False;
  end;
end;

function TextOf(const pValue: TPipeModValue): string;
begin
  Result := if pValue.IsNull then '<null>' else pValue.AsText;
end;

function JsonFile(const pPath: string): TJSONObject;
begin
  Result := TJSONObject.ParseJSONValue(TFile.ReadAllText(pPath, TEncoding.UTF8)) as TJSONObject;
end;

function TableEntry(const pRoot: TJSONObject; const pName: string): TJSONObject;
begin
  Result := nil;
  for var VItem in pRoot.GetValue('tables') as TJSONArray do
    if SameText(PmStr(VItem as TJSONObject, 'name'), pName) then
      Exit(TJSONObject(VItem));
end;

{ ---- caps ---- }

procedure TestCaps;
var
  VDriver: IPipeModDriver;
  VCaps: TArray<string>;
  VKnown: Boolean;
begin
  VDriver := NewDriver;
  Check('C1.1 kind is csv', VDriver.Kind = CSV_KIND, VDriver.Kind);
  VCaps := Copy(VDriver.Caps);
  TArray.Sort<string>(VCaps);
  Check('C1.2 caps of 8.3', string.Join(' ', VCaps) = CSV_CAPS, string.Join(' ', VCaps));
  VKnown := True;
  for var VCap in VCaps do
    VKnown := VKnown and PmIsKnownCap(VCap);
  Check('C1.3 every cap is a known name', VKnown);
  Check('C1.4 no order-by / skip-rows / expr-sql / snapshot', not PmHasCap(VCaps, PM_CAP_ORDER_BY) and
    not PmHasCap(VCaps, PM_CAP_SKIP_ROWS) and not PmHasCap(VCaps, PM_CAP_EXPR_SQL) and
    not PmHasCap(VCaps, PM_CAP_SNAPSHOT));
  Check('C1.5 no expr dialect', VDriver.Info.Dialect = '');
end;

{ ---- seed folder (no export.json) ---- }

procedure MakeSeed(const pDir: string);
begin
  PutText(TPath.Combine(pDir, 'A.csv'), 'ID,NAME,NOTE' + CRLF + '1,"Ann","x, y"' + CRLF + '2,,""' + CRLF +
    '3,"multi' + CRLF + 'line","q""uote"' + CRLF);
  PutText(TPath.Combine(pDir, 'b.csv'), 'K' + CRLF + '"v1"' + CRLF + CRLF + '"v3"' + CRLF);
  PutText(TPath.Combine(pDir, 'notes.txt'), 'not a table');
  PutText(TPath.Combine(pDir, 'c.csvx'), 'X' + CRLF + '1' + CRLF);
end;

procedure TestSeedRead;
var
  VDir, VBefore: string;
  VDriver: IPipeModDriver;
  VTables: TArray<TPipeModTable>;
  VInfo: TPipeModTableInfo;
  VRows: TArray<TPipeModRow>;
  VColumns: TArray<TPipeModColumn>;
  VRequest: TPipeModRead;
  VAllText: Boolean;
begin
  VDir := Dir('seed');
  MakeSeed(VDir);
  VBefore := DirDigest(VDir);
  VDriver := NewDriver;
  Check('S1.1 open read on a seed folder', TryOpen(VDriver, Conn(VDir), False, Job('')) = '');
  VTables := VDriver.ListTables;
  Check('S1.2 tables = the *.csv files, sorted, nothing else', (Length(VTables) = 2) and (VTables[0].Name = 'A') and
    (VTables[1].Name = 'b'), IntToStr(Length(VTables)));
  Check('S1.3 table kind file, rows unknown', (Length(VTables) = 2) and (VTables[0].Kind = 'file') and
    (VTables[0].Rows = -1));
  VInfo := VDriver.Describe('a');
  VAllText := Length(VInfo.Columns) = SEED_COLUMNS;
  for var VColumn in VInfo.Columns do
    VAllText := VAllText and (VColumn.Wire = pwText) and VColumn.Nullable;
  Check('S1.4 describe: header names, every column text (no export.json)', VAllText and (VInfo.Columns[0].Name = 'ID')
    and (VInfo.Columns[2].Name = 'NOTE') and (VInfo.Key = nil));
  Check('S1.5 count = data records (quoted line break inside)', VDriver.Count('A') = SEED_ROWS);
  VRows := ReadAll(VDriver, PmDefaultRead('A'), VColumns);
  Check('S1.6 three rows, three columns', (Length(VRows) = SEED_ROWS) and (Length(VColumns) = SEED_COLUMNS));
  if Length(VRows) = SEED_ROWS then
  begin
    Check('S1.7 quoted separator kept', TextOf(VRows[0][2]) = 'x, y', TextOf(VRows[0][2]));
    Check('S1.8 empty unquoted = NULL, "" = empty string', VRows[1][1].IsNull and not VRows[1][2].IsNull and
      (VRows[1][2].AsText = ''));
    Check('S1.9 quoted line break and doubled quote', (TextOf(VRows[2][1]) = 'multi' + CRLF + 'line') and
      (TextOf(VRows[2][2]) = 'q"uote'), TextOf(VRows[2][1]));
  end;
  VRequest := PmDefaultRead('A');
  VRequest.Columns := [Default(TPipeModReadColumn), Default(TPipeModReadColumn)];
  VRequest.Columns[0].Name := 'NOTE';
  VRequest.Columns[1].Name := 'id';
  VRows := ReadAll(VDriver, VRequest, VColumns);
  Check('S1.10 requested columns in requested order', (Length(VColumns) = 2) and (VColumns[0].Name = 'NOTE') and
    (Length(VRows) = SEED_ROWS) and (TextOf(VRows[0][1]) = '1') and (TextOf(VRows[0][0]) = 'x, y'));
  VRows := ReadAll(VDriver, PmDefaultRead('B'), VColumns);
  Check('S1.11 one-column file: an empty line is a NULL row', (Length(VRows) = SEED_ROWS) and VRows[1][0].IsNull and
    (TextOf(VRows[2][0]) = 'v3'), IntToStr(Length(VRows)));
  VRequest.Columns[1].Name := 'NOPE';
  Check('S1.12 unknown column = E_NO_COLUMN', CodeOf(
    procedure
    var
      VCols: TArray<TPipeModColumn>;
    begin
      ReadAll(VDriver, VRequest, VCols);
    end) = E_NO_COLUMN);
  Check('S1.13 unknown table = E_NO_TABLE', CodeOf(
    procedure
    begin
      VDriver.Describe('Z');
    end) = E_NO_TABLE);
  Check('S1.14 c.csvx is not a table', CodeOf(
    procedure
    begin
      VDriver.Count('c');
    end) = E_NO_TABLE);
  Check('S1.15 write on a read connection = E_READ_ONLY', CodeOf(
    procedure
    var
      VWrite: TPipeModWrite;
    begin
      VWrite := Default(TPipeModWrite);
      VWrite.Table := 'A';
      VWrite.Columns := [Col('ID', pwText)];
      VDriver.BeginWrite(VWrite);
    end) = E_READ_ONLY);
  Check('S1.16 truncate on a read connection = E_READ_ONLY', CodeOf(
    procedure
    begin
      VDriver.Truncate('A');
    end) = E_READ_ONLY);
  VDriver.Close;
  Check('S1.17 S1: the folder is byte-identical after every read verb', DirDigest(VDir) = VBefore);
end;

{ revision 2, cap field-meta (field-import spec section 5): label = header text, table_meta.label = file name without
  .csv, source = the file path; a loose file is scanned once: max_chars = the longest value in characters, NULL and ''
  count 0; the folder is byte-for-byte unchanged. }
procedure TestFieldMeta;
var
  VDir, VBefore: string;
  VDriver: IPipeModDriver;
  VMeta: TPipeModTableMeta;
  VFieldMeta: IPipeModFieldMeta;
begin
  VDir := Dir('meta');
  MakeSeed(VDir);
  VBefore := DirDigest(VDir);
  VDriver := NewDriver;
  Check('M1.1 open read', TryOpen(VDriver, Conn(VDir), False, Job('')) = '');
  Check('M1.2 the driver implements IPipeModFieldMeta', Supports(VDriver, IPipeModFieldMeta, VFieldMeta));
  if VFieldMeta = nil then
    Exit;
  VMeta := VFieldMeta.DescribeMeta('A');
  Check('M1.3 one meta per column, labels = the header', (Length(VMeta.Columns) = 3) and
    (VMeta.Columns[0].SourceLabel = 'ID') and (VMeta.Columns[1].SourceLabel = 'NAME') and
    (VMeta.Columns[2].SourceLabel = 'NOTE'), IntToStr(Length(VMeta.Columns)));
  Check('M1.4 table label = file name without .csv, source = the file', (VMeta.TableLabel = 'A') and
    SameText(VMeta.Source, TPath.Combine(VDir, 'A.csv')), VMeta.TableLabel + ' ' + VMeta.Source);
  Check('M1.5 max_chars over the 3 rows (multi CR LF line = 11, x, y = 4, q"uote = 6)', (Length(VMeta.Columns) = 3) and
    (VMeta.Columns[0].MaxChars = 1) and (VMeta.Columns[1].MaxChars = 11) and (VMeta.Columns[2].MaxChars = 6) and
    (VMeta.Columns[0].ScannedRows = 3), Format('%d %d %d rows %d', [VMeta.Columns[0].MaxChars,
    VMeta.Columns[1].MaxChars, VMeta.Columns[2].MaxChars, VMeta.Columns[0].ScannedRows]));
  Check('M1.6 no key is invented (display_format / width / default absent)', (VMeta.Columns[1].DisplayFormat = '') and
    (VMeta.Columns[1].DisplayWidth = -1) and (VMeta.Columns[1].DefaultText = ''));
  VDriver.Close;
  Check('M1.7 the folder is unchanged after the meta scan (S1)', DirDigest(VDir) = VBefore);
end;

procedure TestSeedOptions;
var
  VDir: string;
  VDriver: IPipeModDriver;
  VInfo: TPipeModTableInfo;
  VRows: TArray<TPipeModRow>;
  VColumns: TArray<TPipeModColumn>;
  VConn: TJSONObject;
begin
  VDir := Dir('options');
  PutText(TPath.Combine(VDir, 'S.csv'), 'P;Q' + CRLF + '"a;b";c' + CRLF);
  VDriver := NewDriver;
  VConn := Conn(VDir);
  VConn.AddPair('separator', ';');
  Check('S2.1 separator ";" opens', TryOpen(VDriver, VConn, False, Job('')) = '');
  VRows := ReadAll(VDriver, PmDefaultRead('S'), VColumns);
  Check('S2.2 separator ";" splits fields', (Length(VColumns) = 2) and (Length(VRows) = 1) and
    (TextOf(VRows[0][0]) = 'a;b') and (TextOf(VRows[0][1]) = 'c'));
  VDriver.Close;

  VDir := Dir('noheader');
  PutText(TPath.Combine(VDir, 'H.csv'), '1,2,3' + CRLF + '4,,6' + CRLF);
  VDriver := NewDriver;
  VConn := Conn(VDir);
  VConn.AddPair('header', TJSONBool.Create(False));
  Check('S2.3 header false opens', TryOpen(VDriver, VConn, False, Job('')) = '');
  VInfo := VDriver.Describe('H');
  Check('S2.4 header false: columns c1..cN', (Length(VInfo.Columns) = SEED_COLUMNS) and (VInfo.Columns[0].Name = 'c1') and
    (VInfo.Columns[2].Name = 'c3'));
  VRows := ReadAll(VDriver, PmDefaultRead('H'), VColumns);
  Check('S2.5 header false: the first line is data', (Length(VRows) = 2) and (TextOf(VRows[0][0]) = '1') and
    VRows[1][1].IsNull);
  VDriver.Close;

  VConn := Conn(VDir);
  VConn.AddPair('encoding', 'latin1');
  Check('S2.6 encoding other than UTF-8 = E_OPEN', TryOpen(NewDriver, VConn, False, Job('')) = E_OPEN);
  Check('S2.7 missing directory = E_OPEN', TryOpen(NewDriver, Conn(Dir('missing')), False, Job('')) = E_OPEN);
  Check('S2.8 no directory key = E_OPEN', TryOpen(NewDriver, TJSONObject.Create, False, Job('')) = E_OPEN);
  VConn := Conn(VDir);
  VConn.AddPair('separator', ';;');
  Check('S2.9 a separator of two characters = E_OPEN', TryOpen(NewDriver, VConn, False, Job('')) = E_OPEN);
  Check('S2.10 missing directory created nothing', not TDirectory.Exists(Dir('missing')));
end;

procedure TestRowErrors;
var
  VDir: string;
  VDriver: IPipeModDriver;
  VRow: TPipeModRow;
  VColumns: TArray<TPipeModColumn>;
  VCode, VTable: string;
  VAt: Int64;
begin
  VDir := Dir('bad');
  PutText(TPath.Combine(VDir, 'bad.csv'), 'X,Y' + CRLF + '1,2' + CRLF + '3' + CRLF);
  PutText(TPath.Combine(VDir, 'open.csv'), 'X' + CRLF + '"never closed' + CRLF);
  VDriver := NewDriver;
  TryOpen(VDriver, Conn(VDir), False, Job(''));
  VDriver.BeginRead(PmDefaultRead('bad'), VColumns);
  try
    Check('S3.1 first record reads', VDriver.ReadRow(VRow));
    VCode := '';
    VAt := NO_ROW;
    try
      VDriver.ReadRow(VRow);
    except
      on E: EPipeModError do
      begin
        VCode := E.Code;
        VTable := E.Table;
        VAt := E.Row;
      end;
    end;
    Check('S3.2 a short record = E_ROW naming table and row', (VCode = E_ROW) and (VTable = 'bad') and (VAt = 1),
      Format('%s %s %d', [VCode, VTable, VAt]));
  finally
    VDriver.EndRead;
  end;
  Check('S3.3 an unclosed quote = E_ROW', CodeOf(
    procedure
    begin
      VDriver.Count('open');
    end) = E_ROW);
  VDriver.Close;
end;

procedure TestCancelCount;
var
  VDir: string;
  VText: TStringBuilder;
  VContext: TTestContext;
  VContextRef: IPipeModContext;
  VDriver: IPipeModDriver;
begin
  VDir := Dir('cancel');
  VText := TStringBuilder.Create;
  try
    VText.Append('N' + CRLF);
    for var i := 1 to CANCEL_ROWS do
      VText.Append(IntToStr(i) + CRLF);
    PutText(TPath.Combine(VDir, 'N.csv'), VText.ToString);
  finally
    VText.Free;
  end;
  VContext := TTestContext.Create;
  VContextRef := VContext;
  VDriver := NewDriver(VContextRef);
  TryOpen(VDriver, Conn(VDir), False, Job(''));
  Check('S4.1 count of a 3000 row file', VDriver.Count('N') = CANCEL_ROWS);
  VContext.CancelFlag := True;
  Check('S4.2 count sees cancel = E_CANCELLED', CodeOf(
    procedure
    begin
      VDriver.Count('N');
    end) = E_CANCELLED);
  VDriver.Close;
end;

{ ---- write-new ---- }

function AllTypeColumns: TArray<TPipeModColumn>;
begin
  Result := [Col('ID', pwI32, True), Col('B', pwBool), Col('I16', pwI16), Col('I64', pwI64), Col('F32', pwF32),
    Col('F64', pwF64), Col('D', pwDec), Col('DT', pwDate), Col('TM', pwTime), Col('TS', pwTs), Col('TZ', pwTsTz),
    Col('TT', pwTimeTz), Col('TX', pwText), Col('BY', pwBytes), Col('BL', pwBlob), Col('ME', pwMemo)];
end;

function AllTypeRows: TArray<TPipeModRow>;
var
  VBig: TBytes;
  VNull: TPipeModRow;
begin
  SetLength(VBig, BIG_BLOB);
  for var i := 0 to High(VBig) do
    VBig[i] := i mod BLOB_MOD;
  SetLength(VNull, Length(AllTypeColumns));
  for var i := 1 to High(VNull) do
    VNull[i] := TPipeModValue.Null;
  VNull[0] := TPipeModValue.OfInt(2);
  Result := [
    [TPipeModValue.OfInt(1), TPipeModValue.OfBool(True), TPipeModValue.OfInt(Low(Smallint)),
     TPipeModValue.OfInt(Low(Int64)), TPipeModValue.OfFloat(F32_VALUE), TPipeModValue.OfFloat(F64_VALUE),
     TPipeModValue.OfText(DEC_TEXT), TPipeModValue.OfStamp(DAY_2021, 0),
     TPipeModValue.OfStamp(0, LAST_TIME_UNIT), TPipeModValue.OfStamp(1, SOME_TIME_UNITS),
     TPipeModValue.OfStamp(DAY_2021, ZONE_UNITS, 'Europe/Berlin'), TPipeModValue.OfStamp(0, TEN_HOURS_UNITS, 'UTC'),
     TPipeModValue.OfText('a,"b"' + CRLF + 'c ' + #$00E9 + ' ' + #$D83D#$DE00),
     TPipeModValue.OfBytes(TBytes.Create(0, 1, High(Byte))), TPipeModValue.OfBytes(VBig),
     TPipeModValue.OfText('memo ' + #$00FC + CRLF + 'line 2')],
    VNull,
    [TPipeModValue.OfInt(TYPED_ROWS), TPipeModValue.OfBool(False), TPipeModValue.OfInt(0), TPipeModValue.OfInt(High(Int64)),
     TPipeModValue.OfFloat(F32_EDGE), TPipeModValue.OfFloat(F64_EDGE), TPipeModValue.OfText('0'),
     TPipeModValue.OfStamp(0, 0), TPipeModValue.OfStamp(0, 1), TPipeModValue.OfStamp(0, 0),
     TPipeModValue.OfStamp(1, 1, 'UTC'), TPipeModValue.OfStamp(0, 1, 'UTC'), TPipeModValue.OfText(''),
     TPipeModValue.OfBytes(nil), TPipeModValue.OfBytes(nil), TPipeModValue.OfText('')]];
end;

procedure WriteTable(const pDriver: IPipeModDriver; const pTable: string; const pColumns: TArray<TPipeModColumn>;
  const pRows: TArray<TPipeModRow>);
var
  VWrite: TPipeModWrite;
begin
  VWrite := Default(TPipeModWrite);
  VWrite.Table := pTable;
  VWrite.Columns := pColumns;
  pDriver.BeginWrite(VWrite);
  try
    for var VRow in pRows do
      pDriver.WriteRow(VRow);
    pDriver.CommitBatch;
  finally
    pDriver.EndWrite;
  end;
end;

function IntRows(pFirst, pCount: Integer): TArray<TPipeModRow>;
begin
  Result := nil;
  for var i := pFirst to pFirst + pCount - 1 do
    Result := Result + [[TPipeModValue.OfInt(i), TPipeModValue.OfText('row ' + IntToStr(i))]];
end;

procedure TestWriteTypes;
var
  VDir: string;
  VDriver: IPipeModDriver;
  VInfo: TPipeModTableInfo;
  VRows, VWritten: TArray<TPipeModRow>;
  VColumns, VExpected: TArray<TPipeModColumn>;
  VSameTypes, VSameRows: Boolean;
  VRoot, VEntry: TJSONObject;
  VDetail: string;
  VStreamed: Integer;
  VChanged: TBytes;
begin
  VDir := Dir('typed');
  VExpected := AllTypeColumns;
  VWritten := AllTypeRows;
  VDriver := NewDriver;
  Check('W1.1 open write-new on a new folder', TryOpen(VDriver, Conn(VDir), True, Job('job-1')) = '');
  WriteTable(VDriver, 'ALL', VExpected, VWritten);
  VDriver.Close;
  Check('W1.2 job folder names the job', TFile.Exists(TPath.Combine(TPath.Combine(VDir, CSV_JOB_DIR),
    CSV_JOB_ID_FILE)) and (Trim(TFile.ReadAllText(TPath.Combine(TPath.Combine(VDir, CSV_JOB_DIR), CSV_JOB_ID_FILE)))
    = 'job-1'));
  Check('W1.3 committed length recorded', TFile.Exists(TPath.Combine(TPath.Combine(VDir, CSV_JOB_DIR),
    'ALL.csv.len')));
  Check('W1.4 export.json written', TFile.Exists(TPath.Combine(VDir, PM_EXPORT_JSON)));
  if TFile.Exists(TPath.Combine(VDir, PM_EXPORT_JSON)) then
  begin
    VRoot := JsonFile(TPath.Combine(VDir, PM_EXPORT_JSON));
    try
      VEntry := TableEntry(VRoot, 'ALL');
      Check('W1.5 export.json: format, rows, chain, key', (PmStr(VRoot, 'format') = PM_EXPORT_FORMAT) and
        (VEntry <> nil) and (PmInt(VEntry, 'rows', -1) = TYPED_ROWS) and (Length(PmStr(VEntry, 'chain')) = CHAIN_HEX_LEN) and
        (string.Join(',', PmStrArray(VEntry, 'key')) = 'ID'));
    finally
      VRoot.Free;
    end;
  end;
  VDriver := NewDriver;
  Check('W1.6 the written folder opens for read', TryOpen(VDriver, Conn(VDir), False, Job('')) = '');
  VInfo := VDriver.Describe('ALL');
  VSameTypes := Length(VInfo.Columns) = Length(VExpected);
  if VSameTypes then
    for var i := 0 to High(VExpected) do
      VSameTypes := VSameTypes and (VInfo.Columns[i].Name = VExpected[i].Name) and
        (VInfo.Columns[i].Wire = VExpected[i].Wire);
  Check('W1.7 describe restores every wire type from export.json', VSameTypes);
  Check('W1.8 describe restores the key', string.Join(',', VInfo.Key) = 'ID');
  VRows := ReadAll(VDriver, PmDefaultRead('ALL'), VColumns, VStreamed);
  VSameRows := Length(VRows) = Length(VWritten);
  VDetail := '';
  if VSameRows then
    for var r := 0 to High(VRows) do // dl:ok index-possibly-out-of-range@b014 -- REVIEWED 2026-12-05 v167 PIPEMOD-CSV: inside "if VSameRows", which is Length(VRows) = Length(VWritten)
      for var c := 0 to High(VExpected) do
        if not SameVal(VExpected[c], VRows[r][c], VWritten[r][c]) then
        begin
          VSameRows := False;
          VDetail := VDetail + Format('r%d.%s ', [r, VExpected[c].Name]); // dl:ok concat-in-loop@6332 -- REVIEWED 2026-12-05 v167 PIPEMOD-CSV: failure detail only, a handful of items
        end;
  Check('W1.9 read back = written, every wire type, NULL / empty / zero-length / big blob', VSameRows, VDetail);
  Check('W1.10 zero-length blob is a value, not NULL', (Length(VRows) = TYPED_ROWS) and not VRows[2][BLOB_COLUMN].IsNull and
    (Length(VRows[2][BLOB_COLUMN].AsBytes) = 0));
  Check('W1.11 the big blob (above InlineBlob) comes back as a stream, every other value whole', VStreamed = 1,
    Format('%d streamed value(s)', [VStreamed]));
  VChanged := Copy(VWritten[0][BLOB_COLUMN].AsBytes);
  if Length(VChanged) > 0 then
    VChanged[High(VChanged)] := not VChanged[High(VChanged)];
  Check('W1.12 POSITIVE CONTROL: the W1.9 comparison sees one changed byte at the end of the big blob',
    (Length(VRows) = TYPED_ROWS) and (Length(VChanged) = BIG_BLOB) and
    not SameVal(VExpected[BLOB_COLUMN], VRows[0][BLOB_COLUMN], TPipeModValue.OfBytes(VChanged)));
  VDriver.Close;
end;

procedure TestOwnership;
var
  VDir, VBefore, VTyped: string;
  VDriver: IPipeModDriver;
  VConn: TJSONObject;
begin
  VDir := Dir('foreign');
  PutText(TPath.Combine(VDir, 'x.txt'), 'someone else''s file');
  VBefore := DirDigest(VDir);
  Check('O1.1 S2: a non-empty foreign folder = E_TARGET_NOT_JOB_OWNED',
    TryOpen(NewDriver, Conn(VDir), True, Job('job-2')) = E_TARGET_NOT_JOB_OWNED);
  Check('O1.2 S2: nothing written into the refused folder', DirDigest(VDir) = VBefore);
  VTyped := Dir('typed');
  VBefore := DirDigest(VTyped);
  Check('O1.3 S2: a folder owned by another job = E_TARGET_NOT_JOB_OWNED',
    TryOpen(NewDriver, Conn(VTyped), True, Job('job-2')) = E_TARGET_NOT_JOB_OWNED);
  Check('O1.4 Q1: create-new on an existing target = E_TARGET_NOT_JOB_OWNED',
    TryOpen(NewDriver, Conn(VTyped), True, Job('job-1', True)) = E_TARGET_NOT_JOB_OWNED);
  Check('O1.5 S2: no job id = E_TARGET_NOT_JOB_OWNED',
    TryOpen(NewDriver, Conn(Dir('nojob')), True, Job('')) = E_TARGET_NOT_JOB_OWNED);
  Check('O1.6 refusals wrote nothing', (DirDigest(VTyped) = VBefore) and not TDirectory.Exists(Dir('nojob')));
  VDriver := NewDriver;
  Check('O1.7 the owning job reopens its target (resume)', TryOpen(VDriver, Conn(VTyped), True, Job('job-1')) = '');
  VDriver.Close;
  VDir := Dir('hostjob');
  TDirectory.CreateDirectory(TPath.Combine(VDir, CSV_JOB_DIR));
  PutText(TPath.Combine(TPath.Combine(VDir, CSV_JOB_DIR), 'journal.txt'), 'host journal' + CRLF);
  VDriver := NewDriver;
  Check('O1.8 a folder holding only the host''s job folder is claimed', TryOpen(VDriver, Conn(VDir), True,
    Job('job-3')) = '');
  VDriver.Close;
  Check('O1.9 the claim names the job', Trim(TFile.ReadAllText(TPath.Combine(TPath.Combine(VDir, CSV_JOB_DIR),
    CSV_JOB_ID_FILE))) = 'job-3');
  Check('O1.10 create-new on a folder holding a job folder = refused',
    TryOpen(NewDriver, Conn(VDir), True, Job('job-3', True)) = E_TARGET_NOT_JOB_OWNED);
  VConn := Conn(Dir('sep'));
  VConn.AddPair('separator', ';');
  Check('O1.11 write-new refuses a non-default separator', TryOpen(NewDriver, VConn, True, Job('job-4')) = E_OPEN);
  Check('O1.12 the refused separator created nothing', not TDirectory.Exists(Dir('sep')));
end;

procedure TestTransactions;
var
  VDir, VFile, VLenFile: string;
  VDriver: IPipeModDriver;
  VWrite: TPipeModWrite;
  VRows: TArray<TPipeModRow>;
  VColumns: TArray<TPipeModColumn>;
  VLen: TArray<string>;
  VStream: TFileStream;
  VBytes: TBytes;
begin
  VDir := Dir('tx');
  VFile := TPath.Combine(VDir, 'T.csv');
  VLenFile := TPath.Combine(TPath.Combine(VDir, CSV_JOB_DIR), 'T.csv.len');
  VDriver := NewDriver;
  TryOpen(VDriver, Conn(VDir), True, Job('job-tx'));
  VWrite := Default(TPipeModWrite);
  VWrite.Table := 'T';
  VWrite.Columns := [Col('ID', pwI32, True), Col('S', pwText)];
  VDriver.BeginWrite(VWrite); // dl:ok begin-end-pair-not-in-finally@a2dc -- REVIEWED 2026-12-05 v167 PIPEMOD-CSV: the test drives the write protocol by hand; rollback / close with rows pending are the cases under test
  for var VRow in IntRows(0, TX_FIRST) do
    VDriver.WriteRow(VRow);
  VDriver.CommitBatch;
  for var VRow in IntRows(TX_FIRST, TX_SECOND) do
    VDriver.WriteRow(VRow);
  VDriver.CommitBatch;
  for var VRow in IntRows(TX_FIRST + TX_SECOND, TX_LOST) do
    VDriver.WriteRow(VRow);
  VDriver.RollbackBatch;
  Check('T1.1 rollback: the committed rows only', VDriver.Count('T') = TX_FIRST + TX_SECOND);
  VDriver.CommitBatch;
  Check('T1.2 commit with nothing pending changes nothing', VDriver.Count('T') = TX_FIRST + TX_SECOND);
  for var VRow in IntRows(TX_FIRST + TX_SECOND, TX_LOST) do
    VDriver.WriteRow(VRow);
  VDriver.Close;
  Check('T1.3 close: nothing uncommitted stays', TFile.GetSize(VFile) = StrToInt64(TFile.ReadAllText(VLenFile).Split(
    [' '])[0]));
  { a crash after a commit: torn bytes after the committed length }
  VStream := TFileStream.Create(VFile, fmOpenReadWrite or fmShareDenyWrite);
  try
    VStream.Seek(0, soEnd);
    VBytes := TEncoding.UTF8.GetBytes(TORN);
    VStream.WriteBuffer(VBytes[0], Length(VBytes));
  finally
    VStream.Free;
  end;
  VDriver := NewDriver;
  Check('T1.4 the owning job reopens a torn target', TryOpen(VDriver, Conn(VDir), True, Job('job-tx')) = '');
  VLen := TFile.ReadAllText(VLenFile).Split([' ']);
  Check('T1.5 recovery cuts the file back to the committed length', (Length(VLen) >= 1) and
    (TFile.GetSize(VFile) = StrToInt64(VLen[0])));
  Check('T1.6 recovery: exactly the committed rows', VDriver.Count('T') = TX_FIRST + TX_SECOND);
  VDriver.BeginWrite(VWrite); // dl:ok begin-end-pair-not-in-finally@a2dc -- REVIEWED 2026-12-05 v167 PIPEMOD-CSV: the test drives the write protocol by hand; rollback / close with rows pending are the cases under test
  for var VRow in IntRows(TX_FIRST + TX_SECOND, TX_LOST) do
    VDriver.WriteRow(VRow);
  VDriver.CommitBatch;
  VDriver.EndWrite;
  VRows := ReadAll(VDriver, PmDefaultRead('T'), VColumns);
  Check('T1.7 resume appends after the committed rows', (Length(VRows) = TX_FIRST + TX_SECOND + TX_LOST) and
    (VRows[High(VRows)][0].AsInt = TX_FIRST + TX_SECOND + TX_LOST - 1), IntToStr(Length(VRows)));
  VWrite.Columns := [Col('ID', pwI64, True), Col('S', pwText)];
  Check('T1.8 resume with other columns = E_NO_COLUMN', CodeOf(
    procedure
    begin
      VDriver.BeginWrite(VWrite);
    end) = E_NO_COLUMN);
  VDriver.Close;
end;

procedure TestTruncate;
var
  VDir: string;
  VDriver: IPipeModDriver;
  VWrite: TPipeModWrite;
  VReader: TPipeModCsvReader;
begin
  VDir := Dir('tx');
  VDriver := NewDriver;
  TryOpen(VDriver, Conn(VDir), True, Job('job-tx'));
  VDriver.Truncate('T');
  Check('T2.1 truncate empties the table', VDriver.Count('T') = 0);
  VReader := TPipeModCsvReader.Create(TFileStream.Create(TPath.Combine(VDir, 'T.csv'), fmOpenRead or
    fmShareDenyNone), True);
  try
    Check('T2.2 truncate keeps the header', string.Join(',', VReader.Header) = 'ID,S');
  finally
    VReader.Free;
  end;
  VWrite := Default(TPipeModWrite);
  VWrite.Table := 'T';
  VWrite.Columns := [Col('ID', pwI32, True), Col('S', pwText)];
  VDriver.BeginWrite(VWrite); // dl:ok begin-end-pair-not-in-finally@a2dc -- REVIEWED 2026-12-05 v167 PIPEMOD-CSV: the test drives the write protocol by hand; rollback / close with rows pending are the cases under test
  for var VRow in IntRows(0, 2) do
    VDriver.WriteRow(VRow);
  VDriver.CommitBatch;
  VDriver.EndWrite;
  Check('T2.3 rows written after truncate', VDriver.Count('T') = 2);
  Check('T2.4 truncate of an unknown table = E_NO_TABLE', CodeOf(
    procedure
    begin
      VDriver.Truncate('NOPE');
    end) = E_NO_TABLE);
  VDriver.Close;
end;

{ ---- standalone CLI ---- }

function Cli(const pArgs: TArray<string>; out pText: string): Integer;
var
  VLines: TStringBuilder;
begin
  VLines := TStringBuilder.Create;
  try
    Result := RunCli(CsvDriverFactory(), pArgs,
      procedure(const pLine: string)
      begin
        VLines.AppendLine(pLine);
      end,
      procedure(const pLine: string)
      begin
        VLines.AppendLine('ERR ' + pLine);
      end);
    pText := VLines.ToString;
  finally
    VLines.Free;
  end;
end;

function ConnFile(const pName, pDir: string): string;
var
  VConn: TJSONObject;
begin
  Result := Dir(pName + '.conn.json');
  VConn := Conn(pDir);
  try
    PutText(Result, VConn.ToJSON);
  finally
    VConn.Free;
  end;
end;

function SameChains(const pA, pB: string): Boolean;
var
  VA, VB: TJSONObject;
  VEntry: TJSONObject;
begin
  VA := JsonFile(TPath.Combine(pA, PM_EXPORT_JSON));
  VB := JsonFile(TPath.Combine(pB, PM_EXPORT_JSON));
  try
    Result := (VA.GetValue('tables') as TJSONArray).Count = (VB.GetValue('tables') as TJSONArray).Count;
    for var VItem in VA.GetValue('tables') as TJSONArray do
    begin
      VEntry := TableEntry(VB, PmStr(VItem as TJSONObject, 'name'));
      Result := Result and (VEntry <> nil) and (PmStr(VEntry, 'chain') = PmStr(TJSONObject(VItem), 'chain')) and
        (PmInt(VEntry, 'rows', -1) = PmInt(TJSONObject(VItem), 'rows', -2));
    end;
  finally
    VA.Free;
    VB.Free;
  end;
end;

procedure TestCli;
var
  VText, VSeed: string;
  VCode: Integer;
begin
  VCode := Cli(['--caps', '--json'], VText);
  Check('L1.1 --caps --json names the kind', (VCode = PM_EXIT_OK) and VText.Contains('"kind":"csv"'), VText);
  VSeed := Dir('cliseed');
  PutText(TPath.Combine(VSeed, 'A.csv'), 'ID,NAME' + CRLF + '1,"Ann"' + CRLF + '2,' + CRLF);
  VCode := Cli(['list', '--conn-file', ConnFile('cliseed', VSeed)], VText);
  Check('L1.2 list', (VCode = PM_EXIT_OK) and VText.Contains('A'#9'file'), VText);
  VCode := Cli(['export', '--conn-file', ConnFile('cliseed', VSeed), '--out', Dir('out1')], VText);
  Check('L1.3 export of a seed folder', (VCode = PM_EXIT_OK) and TFile.Exists(TPath.Combine(Dir('out1'),
    PM_EXPORT_JSON)), VText);
  VCode := Cli(['import', '--conn-file', ConnFile('imp1', Dir('imp1')), '--from', Dir('out1')], VText);
  Check('L1.4 import without --new is refused', VCode = PM_EXIT_FAILED, VText);
  VCode := Cli(['import', '--conn-file', ConnFile('imp1', Dir('imp1')), '--from', Dir('out1'), '--new'], VText);
  Check('L1.5 import --new into a new folder', VCode = PM_EXIT_OK, VText);
  VCode := Cli(['export', '--conn-file', ConnFile('imp1', Dir('imp1')), '--out', Dir('out2')], VText);
  Check('L1.6 re-export of the imported folder', VCode = PM_EXIT_OK, VText);
  Check('L1.7 round trip: rows and chains equal', (VCode = PM_EXIT_OK) and SameChains(Dir('out1'), Dir('out2')));
  VCode := Cli(['import', '--conn-file', ConnFile('imp1', Dir('imp1')), '--from', Dir('out1'), '--new'], VText);
  Check('L1.8 import --new into an existing target is refused (Q1)', VCode = PM_EXIT_FAILED, VText);
  { the typed folder written through write-new: its own export.json must import and re-export identically }
  VCode := Cli(['export', '--conn-file', ConnFile('typed', Dir('typed')), '--out', Dir('out3')], VText);
  Check('L1.9 export of a typed folder', VCode = PM_EXIT_OK, VText);
  VCode := Cli(['import', '--conn-file', ConnFile('imp3', Dir('imp3')), '--from', Dir('typed'), '--new'], VText);
  Check('L1.10 import --new straight from a write-new folder (its export.json chain holds)', VCode = PM_EXIT_OK,
    VText);
  VCode := Cli(['export', '--conn-file', ConnFile('imp3', Dir('imp3')), '--out', Dir('out4')], VText);
  Check('L1.11 typed round trip: rows and chains equal', (VCode = PM_EXIT_OK) and SameChains(Dir('out3'),
    Dir('out4')), VText);
end;

{ ---- protocol loop ---- }

function NextId(var pId: Int64): Int64;
begin
  Inc(pId);
  Result := pId;
end;

procedure SendMsg(const pWriter: TPipeModFrameWriter; const pMsg: TJSONObject);
begin
  try
    pWriter.WriteControl(pMsg);
  finally
    pMsg.Free; // dl:ok free-of-parameter@bb89 -- REVIEWED 2026-12-05 v167 PIPEMOD-CSV: SendMsg takes ownership by contract, every caller passes a fresh message
  end;
end;

procedure TestProtocol;
var
  VIn, VOut: TMemoryStream;
  VWriter: TPipeModFrameWriter;
  VReader: TPipeModFrameReader;
  VFrame: TPipeModFrame;
  VMsg: TJSONObject;
  VWrite: TPipeModWrite;
  VBatch: TPipeModBatchWriter;
  VChain: TPipeModChain;
  VDecoder: TPipeModBatchReader;
  VNames: TArray<string>;
  VId: Int64;
  VCode: Integer;
  VRows: TArray<TPipeModRow>;
  VCounts: string;
  VWriteDone: Int64;
begin
  VIn := TMemoryStream.Create;
  VOut := TMemoryStream.Create;
  VWriter := TPipeModFrameWriter.Create(VIn);
  VWrite := Default(TPipeModWrite);
  VWrite.Table := 'W';
  VWrite.Columns := [Col('ID', pwI32, True), Col('S', pwText)];
  VBatch := TPipeModBatchWriter.Create(VWrite.Columns);
  VChain := TPipeModChain.Create('W');
  VDecoder := nil;
  try
    VId := 0;
    VMsg := PmMessage(PM_T_HELLO, NextId(VId));
    VMsg.AddPair('protocol', TJSONNumber.Create(PM_PROTOCOL));
    SendMsg(VWriter, VMsg);
    VMsg := PmMessage(PM_T_OPEN, NextId(VId));
    VMsg.AddPair('mode', PM_CAP_WRITE_NEW);
    VMsg.AddPair('conn', Conn(Dir('proto')));
    VMsg.AddPair('job', PmJobToJson(Job('job-proto')));
    SendMsg(VWriter, VMsg);
    SendMsg(VWriter, PmWriteToJson(VWrite, NextId(VId)));
    VBatch.Start(0);
    VBatch.AddRow([TPipeModValue.OfInt(1), TPipeModValue.OfText('a')]);
    VBatch.AddRow([TPipeModValue.OfInt(2), TPipeModValue.Null]);
    PmSendBatch(VWriter, VBatch, VChain);
    VBatch.Start(1);
    VBatch.AddRow([TPipeModValue.OfInt(PROTO_ROWS), TPipeModValue.OfText('c')]);
    PmSendBatch(VWriter, VBatch, VChain);
    VMsg := PmMessage(PM_T_WRITE_END, NextId(VId));
    VMsg.AddPair('rows', TJSONNumber.Create(PROTO_ROWS));
    VMsg.AddPair('batches', TJSONNumber.Create(PROTO_BATCHES));
    VMsg.AddPair('chain', VChain.Hex);
    SendMsg(VWriter, VMsg);
    VMsg := PmMessage(PM_T_COUNT, NextId(VId));
    VMsg.AddPair('table', 'W');
    SendMsg(VWriter, VMsg);
    SendMsg(VWriter, PmReadToJson(PmDefaultRead('W'), NextId(VId)));
    VMsg := PmMessage(PM_T_TRUNCATE, NextId(VId));
    VMsg.AddPair('table', 'W');
    SendMsg(VWriter, VMsg);
    VMsg := PmMessage(PM_T_COUNT, NextId(VId));
    VMsg.AddPair('table', 'W');
    SendMsg(VWriter, VMsg);
    SendMsg(VWriter, PmMessage(PM_T_CLOSE, NextId(VId)));
    VIn.Position := 0;
    VCode := RunProtocol(CsvDriverFactory(), VIn, VOut, nil);
    Check('P1.1 protocol loop ends with exit 0', VCode = PM_EXIT_OK, IntToStr(VCode));
    VOut.Position := 0;
    VReader := TPipeModFrameReader.Create(VOut);
    try
      VNames := nil;
      VCounts := '';
      VWriteDone := -1;
      while VReader.ReadFrame(VFrame) do
        if VFrame.Kind = PM_FRAME_CONTROL then
        begin
          VMsg := PmParseMessage(VFrame.Payload);
          try
            VNames := VNames + [PmMessageName(VMsg)];
            if PmMessageName(VMsg) = PM_T_COUNTED then
              VCounts := VCounts + IntToStr(PmInt(VMsg, 'rows', -1)) + ' ';
            if PmMessageName(VMsg) = PM_T_WRITE_DONE then
              VWriteDone := PmInt(VMsg, 'rows', -1);
            if PmMessageName(VMsg) = PM_T_READ_BEGIN then
              VDecoder := TPipeModBatchReader.Create(PmColumnsFromJson(VMsg, 'columns'));
            if PmMessageName(VMsg) = PM_T_ERROR then
              VNames := VNames + ['(' + PmStr(VMsg, 'code') + ': ' + PmStr(VMsg, 'msg') + ')'];
          finally
            VMsg.Free;
          end;
        end
        else if (VFrame.Kind = PM_FRAME_ROWS) and (VDecoder <> nil) then
        begin
          VDecoder.Decode(VFrame.Payload);
          VRows := VRows + VDecoder.Rows;
          VNames := VNames + ['R'];
        end;
    finally
      VReader.Free;
    end;
    Check('P1.2 replies in protocol order', string.Join(' ', VNames) = 'hello opened write-ready ack ack write-done ' +
      'counted read-begin R read-end truncated counted closed', string.Join(' ', VNames));
    Check('P1.3 write-done and counts', (VWriteDone = PROTO_ROWS) and (Trim(VCounts) = PROTO_COUNTS), VCounts);
    Check('P1.4 rows read back over the wire', (Length(VRows) = PROTO_ROWS) and (VRows[0][0].AsInt = 1) and
      (VRows[1][1].IsNull) and (VRows[2][1].AsText = 'c'));
  finally
    VDecoder.Free;
    VChain.Free;
    VBatch.Free;
    VWriter.Free;
    VOut.Free;
    VIn.Free;
  end;
end;

procedure Run(const pName: string; const pProc: TProc);
begin
  try
    pProc();
  except
    on E: Exception do
      Check('UNCAUGHT in ' + pName + ' ' + E.ClassName, False, E.Message);
  end;
end;

begin
  GRoot := if ParamCount >= 1 then ParamStr(1) else TPath.Combine(TPath.GetTempPath, 'dl-csv-tests-' +
    IntToStr(GetCurrentProcessId));
  GRoot := TPath.GetFullPath(GRoot);
  if TDirectory.Exists(GRoot) then
    TDirectory.Delete(GRoot, True);
  TDirectory.CreateDirectory(GRoot);
  try
    Run('caps', TestCaps);
    Run('seed', TestSeedRead);
    Run('field meta', TestFieldMeta);
    Run('options', TestSeedOptions);
    Run('row errors', TestRowErrors);
    Run('cancel', TestCancelCount);
    Run('write types', TestWriteTypes);
    Run('ownership', TestOwnership);
    Run('transactions', TestTransactions);
    Run('truncate', TestTruncate);
    Run('cli', TestCli);
    Run('protocol', TestProtocol);
  finally
    TDirectory.Delete(GRoot, True);
  end;
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  ExitCode := if (GFail = 0) and (GPass > 0) then 0 else 1;
end.
