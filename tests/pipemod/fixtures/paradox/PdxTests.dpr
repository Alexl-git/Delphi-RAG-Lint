program PdxTests;

{$APPTYPE CONSOLE}

{ drag-lint 1.67 lane PIPEMOD-PDX: in-process tests of the Paradox data module driver (SPEC-PIPEMOD 8.2) -- Win32
  only (BDE). Every expected value below is a LITERAL (SPEC section 7: the descriptor is the oracle, never a second
  read through the module under test); PipeMod.ParadoxFixture writes the same literals independently.

  PdxTests.exe --run <fixture copy> <tmp root>     runs every check on a COPY of the fixture (never the committed set)
  PdxTests.exe --make-fixture <dir> <tmp dir>      makes the generated fixture set (test-only helper mode)
  PdxTests.exe --make-big <dir> <tmp dir> <rows>   makes the keyless BIG table of C-MEM
  PdxTests.exe --make-blob <dir> <tmp dir>         makes the BIGBLOB table (5 MiB + 70,000-byte blobs in one row)
  PdxTests.exe --hold <dir> <netdir> <table> <ready file> <ms>   holds a table EXCLUSIVELY (another application)
  Output: one PASS / FAIL line per check, then "SUMMARY pass=N fail=M"; exit 0 only when fail = 0 and pass > 0. }

uses
  DRagLint.Core.DirWalk in '..\..\..\..\src\core\DRagLint.Core.DirWalk.pas',
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.JSON,
  System.Generics.Collections,
  DRagLint.PipeMod.Protocol in '..\..\..\..\src\pipemod\DRagLint.PipeMod.Protocol.pas',
  DRagLint.PipeMod.Wire in '..\..\..\..\src\pipemod\DRagLint.PipeMod.Wire.pas',
  DRagLint.PipeMod.Driver in '..\..\..\..\src\pipemod\DRagLint.PipeMod.Driver.pas',
  PipeMod.Paradox.Driver in '..\..\..\..\src\tools\data-modules\paradox\PipeMod.Paradox.Driver.pas',
  PipeMod.ParadoxFixture in 'PipeMod.ParadoxFixture.pas';

type
  TTestContext = class(TInterfacedObject, IPipeModContext)
  private
    FWarnings: TList<string>;
    FLines: TList<string>;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Warning(const pCode, pMsg, pTable, pColumn: string);
    procedure Log(const pMsg: string);
    function Cancelled: Boolean;
    property Warnings: TList<string> read FWarnings;
    property Lines: TList<string> read FLines;
  end;

  TReadResult = record
    Columns: TArray<TPipeModColumn>;
    Rows: TArray<TPipeModRow>;
  end;

const
  /// <summary>The edge Number of ALLTYPES row 3, rounded to a double once (an untyped -1.5E300 is an Extended on Win32).</summary>
  NUMBER_EDGE: Double = -1.5E300;

var
  GPass, GFail: Integer;
  GFixture, GTmpRoot: string;

constructor TTestContext.Create;
begin
  inherited Create;
  FWarnings := TList<string>.Create;
  FLines := TList<string>.Create;
end;

destructor TTestContext.Destroy;
begin
  FLines.Free;
  FWarnings.Free;
  inherited;
end;

procedure TTestContext.Warning(const pCode, pMsg, pTable, pColumn: string);
begin
  Warnings.Add(pCode + ' ' + pTable + '.' + pColumn);
end;

procedure TTestContext.Log(const pMsg: string);
begin
  Lines.Add(pMsg);
end;

function TTestContext.Cancelled: Boolean;
begin
  Result := False;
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

procedure ExpectCode(const pName, pCode: string; const pProc: TProc);
begin
  try
    pProc;
    Check(pName, False, 'no error, expected ' + pCode);
  except
    on E: EPipeModError do
      Check(pName, E.Code = pCode, 'got ' + E.Code + ': ' + E.Message);
    on E: Exception do
      Check(pName, False, 'got ' + E.ClassName + ': ' + E.Message);
  end;
end;

function Conn(const pPairs: array of string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('directory', GFixture);
  for var i := 0 to Length(pPairs) div 2 - 1 do
    if pPairs[2 * i] = 'codepage' then
      Result.AddPair(pPairs[2 * i], TJSONNumber.Create(StrToInt(pPairs[2 * i + 1])))
    else
      Result.AddPair(pPairs[2 * i], pPairs[2 * i + 1]);
end;

function JobIn(const pTmpDir: string): TPipeModJob;
begin
  Result := Default(TPipeModJob);
  Result.Id := 'pdx-test';
  Result.TmpDir := pTmpDir;
end;

function NewDriver(out pContext: TTestContext; const pKey: string = PDX_BDE_KEY): IPipeModDriver;
var
  VContext: IPipeModContext;
begin
  pContext := TTestContext.Create;
  VContext := pContext;
  Result := ParadoxDriverFactory(pKey)(VContext);
end;

function OpenDriver(out pContext: TTestContext; const pPairs: array of string): IPipeModDriver;
var
  VConn: TJSONObject;
begin
  Result := NewDriver(pContext);
  VConn := Conn(pPairs);
  try
    Result.Open(VConn, False, JobIn(TPath.Combine(GTmpRoot, 'job')));
  finally
    VConn.Free;
  end;
end;

{ Reads a whole table; blob values are materialised into AsBytes before the next ReadRow (their stream ends there). }
function ReadAll(const pDriver: IPipeModDriver; const pTable: string; const pOrderBy: TArray<string> = nil;
  const pColumns: TArray<string> = nil): TReadResult;
var
  VRequest: TPipeModRead;
  VRow: TPipeModRow;
  VColumn: TPipeModReadColumn;
begin
  VRequest := PmDefaultRead(pTable);
  VRequest.OrderBy := pOrderBy;
  for var VName in pColumns do
  begin
    VColumn.Name := VName;
    VColumn.Expr := '';
    VRequest.Columns := VRequest.Columns + [VColumn];
  end;
  Result := Default(TReadResult);
  pDriver.BeginRead(VRequest, Result.Columns);
  try
    while pDriver.ReadRow(VRow) do
    begin
      for var i := 0 to High(VRow) do
        if VRow[i].Blob <> nil then
        begin
          VRow[i].AsBytes := PmBlobBytes(VRow[i].Blob);
          VRow[i].Blob := nil;
        end;
      Result.Rows := Result.Rows + [VRow];
    end;
  finally
    pDriver.EndRead;
  end;
end;

function Hex(const pBytes: TBytes): string;
begin
  Result := '';
  for var VByte in pBytes do
    Result := Result + IntToHex(VByte, 2); // dl:ok concat-in-loop@fb03 -- test diagnostics of at most 256 bytes
end;

function Seq(pCount, pStart: Integer): TBytes;
begin
  SetLength(Result, pCount);
  for var i := 0 to pCount - 1 do
    Result[i] := Byte((pStart + i) mod 256);
end;

function Utf8(const pText: string): TBytes;
begin
  Result := TEncoding.UTF8.GetBytes(pText);
end;

procedure CheckText(const pName: string; const pValue: TPipeModValue; const pExpected: string);
begin
  Check(pName, (not pValue.IsNull) and (pValue.AsText = pExpected), 'got "' + pValue.AsText + '" null=' +
    BoolToStr(pValue.IsNull, True));
end;

procedure CheckInt(const pName: string; const pValue: TPipeModValue; pExpected: Int64);
begin
  Check(pName, (not pValue.IsNull) and (pValue.AsInt = pExpected), 'got ' + IntToStr(pValue.AsInt) + ' null=' +
    BoolToStr(pValue.IsNull, True));
end;

procedure CheckBytes(const pName: string; const pValue: TPipeModValue; const pExpected: TBytes);
begin
  Check(pName, (not pValue.IsNull) and (Hex(pValue.AsBytes) = Hex(pExpected)), 'got ' + Hex(pValue.AsBytes) +
    ' null=' + BoolToStr(pValue.IsNull, True));
end;

procedure CheckStamp(const pName: string; const pValue: TPipeModValue; pDays: Int32; pUnits: Cardinal);
begin
  Check(pName, (not pValue.IsNull) and (pValue.Days = pDays) and (pValue.TimeUnits = pUnits),
    Format('got days=%d units=%d', [pValue.Days, pValue.TimeUnits]));
end;

{ ---- the checks ---- }

procedure TestKindAndCaps;
var
  VContext: TTestContext;
  VDriver: IPipeModDriver;
  VCaps: string;
begin
  VDriver := NewDriver(VContext);
  Check('T01 kind = paradox', VDriver.Kind = 'paradox', VDriver.Kind);
  VCaps := string.Join(',', VDriver.Caps);
  Check('T01 caps = read,order-by,count-exact,blob-stream,field-meta (no write-new, no snapshot, no skip-rows)',
    VCaps = 'read,order-by,count-exact,blob-stream,field-meta', VCaps);
  Check('T01 driver name BDE with a version', (VDriver.Info.Name = 'BDE') and (VDriver.Info.Version <> ''),
    VDriver.Info.Name + ' ' + VDriver.Info.Version);
end;

procedure TestRefusals;
var
  VContext: TTestContext;
  VDriver: IPipeModDriver;
begin
  VDriver := NewDriver(VContext);
  ExpectCode('T02 open write-new = E_READ_ONLY', E_READ_ONLY,
    procedure
    var
      VConn: TJSONObject;
    begin
      VConn := Conn([]);
      try
        VDriver.Open(VConn, True, JobIn(''));
      finally
        VConn.Free;
      end;
    end);
  ExpectCode('T02 BeginWrite = E_UNSUPPORTED (EPipeModUnsupported)', E_UNSUPPORTED,
    procedure
    begin
      VDriver.BeginWrite(Default(TPipeModWrite));
    end);
  ExpectCode('T02 Truncate = E_UNSUPPORTED', E_UNSUPPORTED,
    procedure
    begin
      VDriver.Truncate('ALLTYPES');
    end);
  VDriver := NewDriver(VContext, 'SOFTWARE\DragLint\NoSuchBde-PdxTests');
  ExpectCode('T03 BDE missing (probe key absent) = E_DRIVER_MISSING', E_DRIVER_MISSING,
    procedure
    var
      VConn: TJSONObject;
    begin
      VConn := Conn([]);
      try
        VDriver.Open(VConn, False, JobIn(''));
      finally
        VConn.Free;
      end;
    end);
end;

procedure TestOpenRefusals;
var
  VContext: TTestContext;
  VDriver: IPipeModDriver;
begin
  VDriver := NewDriver(VContext);
  ExpectCode('T04 conn without directory = E_OPEN', E_OPEN,
    procedure
    var
      VConn: TJSONObject;
    begin
      VConn := TJSONObject.Create;
      try
        VDriver.Open(VConn, False, JobIn(''));
      finally
        VConn.Free;
      end;
    end);
  ExpectCode('T04 missing directory = E_OPEN', E_OPEN,
    procedure
    var
      VConn: TJSONObject;
    begin
      VConn := TJSONObject.Create;
      try
        VConn.AddPair('directory', TPath.Combine(GTmpRoot, 'no-such-dir'));
        VDriver.Open(VConn, False, JobIn(''));
      finally
        VConn.Free;
      end;
    end);
end;

procedure TestListAndDescribe;
var
  VContext: TTestContext;
  VDriver: IPipeModDriver;
  VNames, VWires: string;
  VInfo: TPipeModTableInfo;
begin
  VDriver := OpenDriver(VContext, []);
  VNames := '';
  for var VTable in VDriver.ListTables do
    VNames := VNames + VTable.Name + '/' + VTable.Kind + ' ';
  Check('T05 list-tables = the six fixture tables, sorted, kind table',
    VNames = 'ALLTYPES/table CP1252/table CP866/table EMPTY/table KEYLESS/table PASSWD/table ', VNames);
  VInfo := VDriver.Describe('ALLTYPES');
  VNames := '';
  VWires := '';
  for var VColumn in VInfo.Columns do
  begin
    VNames := VNames + VColumn.Name + ' ';
    VWires := VWires + PmWireName(VColumn.Wire) + ' ';
  end;
  Check('T06 ALLTYPES column names', VNames = 'ID A_ALPHA A_NUMBER A_MONEY A_SHORT A_LONG A_BCD A_DATE A_TIME A_TS ' +
    'A_BOOL A_MEMO A_FMEMO A_BIN A_GRAPHIC A_OLE A_BYTES ', VNames);
  Check('T06 ALLTYPES wire types (8.2 table)', VWires = 'i32 text f64 dec i16 i32 dec date time ts bool memo blob ' +
    'blob blob blob bytes ', VWires);
  Check('T06 ALLTYPES key = ID, rows = 3', (string.Join(',', VInfo.Key) = 'ID') and (VInfo.Rows = 3),
    string.Join(',', VInfo.Key) + ' rows=' + IntToStr(VInfo.Rows));
  Check('T06 ID is key + identity, native Autoincrement', VInfo.Columns[0].Key and VInfo.Columns[0].Identity and
    (VInfo.Columns[0].Native = 'Autoincrement'), VInfo.Columns[0].Native);
  Check('T06 A_ALPHA size 20, codepage 1252, charset ANSIINTL, not key', (VInfo.Columns[1].Size = 20) and
    (VInfo.Columns[1].Codepage = 1252) and SameText(VInfo.Columns[1].Charset, 'ANSIINTL') and
    not VInfo.Columns[1].Key, Format('%d %d %s', [VInfo.Columns[1].Size, VInfo.Columns[1].Codepage,
    VInfo.Columns[1].Charset]));
  Check('T06 A_MONEY dec scale 4', (VInfo.Columns[3].Scale = 4) and (VInfo.Columns[3].Native = 'Money'),
    VInfo.Columns[3].Native);
  Check('T06 A_BCD precision 32 scale 4', (VInfo.Columns[6].Precision = 32) and (VInfo.Columns[6].Scale = 4),
    Format('%d,%d %s', [VInfo.Columns[6].Precision, VInfo.Columns[6].Scale, VInfo.Columns[6].Native]));
  Check('T06 natives Memo / Formatted Memo / Binary', (VInfo.Columns[11].Native = 'Memo') and
    (VInfo.Columns[12].Native = 'Formatted Memo') and (VInfo.Columns[13].Native = 'Binary'), VInfo.Columns[12].Native);
  Check('T06 natives Graphic / OLE / Bytes(8)', (VInfo.Columns[14].Native = 'Graphic') and
    (VInfo.Columns[15].Native = 'OLE') and (VInfo.Columns[16].Native = 'Bytes(8)') and (VInfo.Columns[16].Size = 8),
    VInfo.Columns[16].Native);
  VInfo := VDriver.Describe('KEYLESS');
  Check('T07 KEYLESS has no key, 3 rows', (VInfo.Key = nil) and (VInfo.Rows = 3), IntToStr(VInfo.Rows));
  ExpectCode('T07 describe NOPE = E_NO_TABLE', E_NO_TABLE,
    procedure
    begin
      VDriver.Describe('NOPE');
    end);
  ExpectCode('T07 describe ..\ALLTYPES = E_NO_TABLE (no path outside the directory)', E_NO_TABLE,
    procedure
    begin
      VDriver.Describe('..\ALLTYPES');
    end);
  Check('T17 count ALLTYPES 3, KEYLESS 3, EMPTY 0', (VDriver.Count('ALLTYPES') = 3) and
    (VDriver.Count('KEYLESS') = 3) and (VDriver.Count('EMPTY') = 0));
  VDriver.Close;
end;

procedure TestAllTypes;
var
  VContext: TTestContext;
  VDriver: IPipeModDriver;
  VRead: TReadResult;
  VRow: TPipeModRow;
  VNulls: Integer;
begin
  VDriver := OpenDriver(VContext, []);
  VRead := ReadAll(VDriver, 'ALLTYPES');
  Check('T08 ALLTYPES 3 rows, 17 columns', (Length(VRead.Rows) = 3) and (Length(VRead.Columns) = 17),
    IntToStr(Length(VRead.Rows)));
  if Length(VRead.Rows) <> 3 then
    Exit;
  VRow := VRead.Rows[0];
  CheckInt('T08 r1 ID', VRow[0], 1);
  CheckText('T08 r1 A_ALPHA cp1252 e-acute', VRow[1], 'Alpha' + #$00E9 + ' x');
  Check('T08 r1 A_NUMBER 3.25', (not VRow[2].IsNull) and (VRow[2].AsFloat = 3.25), // dl:ok float-equality-comparison@c497 -- 3.25 is exact in binary; the read must be bit-exact
    FloatToStr(VRow[2].AsFloat, TFormatSettings.Invariant));
  CheckText('T08 r1 A_MONEY 12.3400', VRow[3], '12.3400');
  CheckInt('T08 r1 A_SHORT', VRow[4], -123);
  CheckInt('T08 r1 A_LONG', VRow[5], 123_456_789);
  CheckText('T08 r1 A_BCD', VRow[6], '1234.5678');
  CheckStamp('T08 r1 A_DATE 2024-02-29', VRow[7], 738_944, 0);
  CheckStamp('T08 r1 A_TIME 13:45:30.250', VRow[8], 0, 495_302_500);
  CheckStamp('T08 r1 A_TS 1999-12-31 23:59:59.500', VRow[9], 730_118, 863_995_000);
  CheckInt('T08 r1 A_BOOL true', VRow[10], 1);
  CheckBytes('T08 r1 A_MEMO utf-8', VRow[11], Utf8('memo line 1'#13#10'line 2 ' + #$00E9));
  CheckBytes('T08 r1 A_FMEMO raw', VRow[12], TEncoding.ASCII.GetBytes('{\rtf1 fixture}'));
  CheckBytes('T08 r1 A_BIN 0..255', VRow[13], Seq(256, 0));
  CheckBytes('T08 r1 A_GRAPHIC raw', VRow[14], TEncoding.ASCII.GetBytes('BM') + Seq(30, 1));
  CheckBytes('T08 r1 A_OLE raw', VRow[15], Seq(16, $A0));
  CheckBytes('T08 r1 A_BYTES', VRow[16], Seq(8, 1));
  VRow := VRead.Rows[1];
  CheckInt('T08 r2 ID', VRow[0], 2);
  VNulls := 0;
  for var i := 1 to High(VRow) do
    if VRow[i].IsNull then
      Inc(VNulls);
  Check('T08 r2 every column but ID is NULL', VNulls = 16, IntToStr(VNulls));
  VRow := VRead.Rows[2];
  CheckInt('T08 r3 ID', VRow[0], 3);
  CheckText('T08 r3 A_ALPHA full width', VRow[1], StringOfChar('Z', 20));
  Check('T08 r3 A_NUMBER -1.5E300 (the double, bit-exact)', (not VRow[2].IsNull) and (VRow[2].AsFloat = NUMBER_EDGE), // dl:ok float-equality-comparison@0a5b -- the stored double must come back bit-exact
    FloatToStr(VRow[2].AsFloat, TFormatSettings.Invariant));
  CheckText('T08 r3 A_MONEY -0.0100', VRow[3], '-0.0100');
  CheckInt('T08 r3 A_SHORT max', VRow[4], 32767);
  CheckInt('T08 r3 A_LONG -2147483647', VRow[5], -2_147_483_647);
  CheckText('T08 r3 A_BCD -0.0001', VRow[6], '-0.0001');
  CheckStamp('T08 r3 A_DATE 1900-01-01', VRow[7], 693_595, 0);
  CheckStamp('T08 r3 A_TIME 00:00:01', VRow[8], 0, 10000);
  CheckStamp('T08 r3 A_TS 2038-01-19 03:14:08', VRow[9], 744_017, 116_480_000);
  CheckInt('T08 r3 A_BOOL false', VRow[10], 0);
  Check('T08 r3 A_MEMO written empty reads as NULL (BDE stores no empty memo)', VRow[11].IsNull,
    'null=' + BoolToStr(VRow[11].IsNull, True) + ' len=' + IntToStr(Length(VRow[11].AsBytes)));
  CheckBytes('T08 r3 A_BIN one zero byte', VRow[13], [0]);
  CheckBytes('T08 r3 A_BYTES all FF', VRow[16], [$FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF]);
  Check('T21 exactly one W_FMTMEMO_RAW warning for the read', (VContext.Warnings.Count = 1) and
    (VContext.Warnings[0] = 'W_FMTMEMO_RAW ALLTYPES.A_FMEMO'), string.Join('|', VContext.Warnings.ToArray));
  VDriver.Close;
end;

procedure TestOrder;
var
  VContext: TTestContext;
  VDriver: IPipeModDriver;
  VRead: TReadResult;
  VIds: string;
begin
  VDriver := OpenDriver(VContext, []);
  VRead := ReadAll(VDriver, 'KEYLESS');
  VIds := '';
  for var VRow in VRead.Rows do
    VIds := VIds + VRow[0].AsText; // dl:ok concat-in-loop@a4bf -- three rows
  Check('T09 KEYLESS in physical order c,a,b', VIds = 'cab', VIds);
  ExpectCode('T09 KEYLESS order_by N (no index) = E_UNSUPPORTED', E_UNSUPPORTED,
    procedure
    begin
      ReadAll(VDriver, 'KEYLESS', ['N']);
    end);
  VRead := ReadAll(VDriver, 'ALLTYPES', ['A_LONG'], ['ID']);
  VIds := '';
  for var VRow in VRead.Rows do
    VIds := VIds + IntToStr(VRow[0].AsInt); // dl:ok concat-in-loop@eb61 -- three rows
  Check('T10 ALLTYPES order_by A_LONG uses the secondary index A_LONG: blank first, then ascending (2,3,1)', VIds = '231', VIds);
  VRead := ReadAll(VDriver, 'ALLTYPES', ['ID'], ['ID']);
  VIds := '';
  for var VRow in VRead.Rows do
    VIds := VIds + IntToStr(VRow[0].AsInt); // dl:ok concat-in-loop@eb61 -- three rows
  Check('T11 ALLTYPES order_by ID = primary order (1,2,3)', VIds = '123', VIds);
  VRead := ReadAll(VDriver, 'ALLTYPES', nil, ['A_LONG', 'ID']);
  Check('T18 a column subset is delivered in request order', (Length(VRead.Columns) = 2) and
    (VRead.Columns[0].Name = 'A_LONG') and (VRead.Rows[0][0].AsInt = 123_456_789) and (VRead.Rows[0][1].AsInt = 1));
  ExpectCode('T18 unknown column = E_NO_COLUMN', E_NO_COLUMN,
    procedure
    begin
      ReadAll(VDriver, 'ALLTYPES', nil, ['NOPE']);
    end);
  VRead := ReadAll(VDriver, 'EMPTY');
  Check('T16 EMPTY reads 0 rows', Length(VRead.Rows) = 0, IntToStr(Length(VRead.Rows)));
  VDriver.Close;
end;

procedure TestEncodings;
var
  VContext: TTestContext;
  VDriver: IPipeModDriver;
  VRead: TReadResult;
begin
  VDriver := OpenDriver(VContext, []);
  VRead := ReadAll(VDriver, 'CP866');
  Check('T12 CP866 columns codepage 866, charset cyrr', (Length(VRead.Columns) = 3) and
    (VRead.Columns[1].Codepage = 866) and SameText(VRead.Columns[1].Charset, 'cyrr') and
    (VRead.Columns[2].Codepage = 866));
  if Length(VRead.Rows) = 2 then
  begin
    CheckText('T12 CP866 alpha -> Cyrillic', VRead.Rows[0][1], #$041F#$0440#$0438#$0432#$0435#$0442' '#$043C#$0438#$0440);
    CheckBytes('T12 CP866 memo -> UTF-8 of U+0401 U+0436', VRead.Rows[0][2], [$D0, $81, $D0, $B6]);
    CheckText('T12 CP866 ASCII row', VRead.Rows[1][1], 'plain');
    Check('T12 CP866 NULL memo', VRead.Rows[1][2].IsNull);
  end
  else
    Check('T12 CP866 2 rows', False, IntToStr(Length(VRead.Rows)));
  VRead := ReadAll(VDriver, 'CP1252');
  if Length(VRead.Rows) = 1 then
    CheckText('T13 CP1252 alpha (e-acute, euro, sharp s)', VRead.Rows[0][1],
      'caf' + #$00E9 + ' ' + #$20AC + '5 Stra' + #$00DF + 'e')
  else
    Check('T13 CP1252 1 row', False, IntToStr(Length(VRead.Rows)));
  VDriver.Close;
  VDriver := OpenDriver(VContext, ['codepage', '932']);
  ExpectCode('T14 an unmappable byte (cp1252 data read as cp932) = E_TEXT_ENCODING', E_TEXT_ENCODING,
    procedure
    begin
      ReadAll(VDriver, 'CP1252');
    end);
  VDriver.Close;
  VDriver := OpenDriver(VContext, ['langdriver', 'cyrr']);
  VRead := ReadAll(VDriver, 'CP1252');
  Check('T14 conn langdriver overrides the table''s driver', (VRead.Columns[1].Codepage = 866) and
    (Length(VRead.Rows) = 1) and (Copy(VRead.Rows[0][1].AsText, 1, 4) = 'caf' + #$0449),
    IntToStr(VRead.Columns[1].Codepage));
  VDriver.Close;
  VDriver := OpenDriver(VContext, ['langdriver', 'NO-SUCH-LD']);
  ExpectCode('T14 an unknown language driver without codepage = E_TEXT_ENCODING', E_TEXT_ENCODING,
    procedure
    begin
      ReadAll(VDriver, 'CP1252');
    end);
  VDriver.Close;
end;

procedure TestPassword;
var
  VContext: TTestContext;
  VDriver: IPipeModDriver;
  VRead: TReadResult;
begin
  VDriver := OpenDriver(VContext, []);
  ExpectCode('T15 PASSWD without password = E_OPEN (no prompt)', E_OPEN,
    procedure
    begin
      VDriver.Describe('PASSWD');
    end);
  VDriver.Close;
  VDriver := OpenDriver(VContext, ['password', PDX_FIXTURE_PASSWORD]);
  VRead := ReadAll(VDriver, 'PASSWD');
  Check('T15 PASSWD with the master password reads 2 rows', (Length(VRead.Rows) = 2) and
    (VRead.Rows[1][1].AsText = 'secret two'), IntToStr(Length(VRead.Rows)));
  VDriver.Close;
  VDriver := OpenDriver(VContext, ['password', StringOfChar('x', 16)]);
  Check('T15 a password BDE refuses (16 characters): the open goes on with W_PASSWORD_REFUSED',
    (VContext.Warnings.Count = 1) and VContext.Warnings[0].StartsWith('W_PASSWORD_REFUSED'),
    string.Join('|', VContext.Warnings.ToArray));
  Check('T15 ... unprotected tables still read', VDriver.Count('KEYLESS') = 3);
  ExpectCode('T15 ... and the protected table is E_OPEN', E_OPEN,
    procedure
    begin
      VDriver.Describe('PASSWD');
    end);
  VDriver.Close;
end;

procedure TestBlobRelease;
var
  VContext: TTestContext;
  VDriver: IPipeModDriver;
  VColumns: TArray<TPipeModColumn>;
  VRow: TPipeModRow;
  VBlob: IPipeModBlob;
  VByte: Byte;
begin
  VDriver := OpenDriver(VContext, []);
  VDriver.BeginRead(PmDefaultRead('ALLTYPES'), VColumns);
  try
    VDriver.ReadRow(VRow);
    VBlob := VRow[13].Blob;
    Check('T22 A_BIN streams (blob-stream) with its size known', (VBlob <> nil) and (VBlob.Size = 256));
    VDriver.ReadRow(VRow);
    ExpectCode('T22 a blob of a left row cannot be read', E_INTERNAL,
      procedure
      begin
        VBlob.Read(VByte, 1);
      end);
  finally
    VDriver.EndRead;
  end;
  VDriver.Close;
end;

procedure TestTmpDirs;
var
  VContext: TTestContext;
  VDriver: IPipeModDriver;
  VBefore: Integer;
  VConn: TJSONObject;
begin
  VDriver := OpenDriver(VContext, []);
  ReadAll(VDriver, 'KEYLESS');
  VDriver.Close;
  Check('T20 BDE net file is inside job.tmp_dir', TFile.Exists(TPath.Combine(GTmpRoot, 'job\bde-net\PDOXUSRS.NET')));
  VBefore := Length(TDirectory.GetDirectories(TPath.GetTempPath, 'dl-data-paradox-*'));
  VDriver := NewDriver(VContext);
  VConn := Conn([]);
  try
    VDriver.Open(VConn, False, JobIn(''));
  finally
    VConn.Free;
  end;
  Check('T20 without job.tmp_dir the driver makes its own temp folder',
    Length(TDirectory.GetDirectories(TPath.GetTempPath, 'dl-data-paradox-*')) = VBefore + 1);
  ReadAll(VDriver, 'KEYLESS');
  VDriver.Close;
  Check('T20 ... and deletes it at Close', Length(TDirectory.GetDirectories(TPath.GetTempPath, 'dl-data-paradox-*')) =
    VBefore);
end;

function HashTree(const pDir: string): string;
var
  VFiles: TArray<string>;
begin
  VFiles := TDirectory.GetFiles(pDir);
  TArray.Sort<string>(VFiles);
  Result := '';
  for var VFile in VFiles do
    Result := Result + TPath.GetFileName(VFile) + '=' + THashSHA2.GetHashStringFromFile(VFile) + #10;
end;

procedure RunAll;
var
  VBefore, VAfter: string;
begin
  VBefore := HashTree(GFixture);
  Check('T00 the fixture copy holds tables', VBefore.Contains('ALLTYPES.DB='));
  TestKindAndCaps;
  TestRefusals;
  TestOpenRefusals;
  TestListAndDescribe;
  TestAllTypes;
  TestOrder;
  TestEncodings;
  TestPassword;
  TestBlobRelease;
  TestTmpDirs;
  VAfter := HashTree(GFixture);
  Check('T19 C-RO: every fixture file has the same SHA-256 after the run and no file came or went',
    VAfter = VBefore, #10'before:'#10 + VBefore + 'after:'#10 + VAfter);
end;

begin
  try
    if (ParamCount >= 3) and SameText(ParamStr(1), '--make-fixture') then
      PdxMakeFixture(ParamStr(2), ParamStr(3))
    else if (ParamCount >= 4) and SameText(ParamStr(1), '--make-big') then
      PdxMakeBig(ParamStr(2), ParamStr(3), StrToInt(ParamStr(4)))
    else if (ParamCount >= 3) and SameText(ParamStr(1), '--make-blob') then
      PdxMakeBlob(ParamStr(2), ParamStr(3))
    else if (ParamCount >= 6) and SameText(ParamStr(1), '--hold') then
      PdxHoldExclusive(ParamStr(2), ParamStr(3), ParamStr(4), ParamStr(5), StrToInt(ParamStr(6)))
    else if (ParamCount >= 3) and SameText(ParamStr(1), '--run') then
    begin
      GFixture := TPath.GetFullPath(ParamStr(2));
      GTmpRoot := TPath.GetFullPath(ParamStr(3));
      TDirectory.CreateDirectory(GTmpRoot);
      RunAll;
      Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
      ExitCode := if (GFail = 0) and (GPass > 0) then 0 else 1;
    end
    else
    begin
      Writeln('usage: PdxTests --run <fixture copy> <tmp root> | --make-fixture <dir> <tmp> | --make-big <dir> <tmp> <rows> | --make-blob <dir> <tmp>');
      ExitCode := 2;
    end;
  except
    on E: Exception do
    begin
      if E is EPipeModError then
        Writeln('FAIL unhandled ', EPipeModError(E).Code, ' ', E.Message, ' native=', EPipeModError(E).Native)
      else
        Writeln('FAIL unhandled ', E.ClassName, ': ', E.Message);
      Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail + 1]));
      ExitCode := 1;
    end;
  end;
end.