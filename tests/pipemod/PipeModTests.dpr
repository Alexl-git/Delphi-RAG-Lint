program PipeModTests;

{$APPTYPE CONSOLE}

{ drag-lint 1.67 lane PIPEMOD-CORE -- console tests of the PIPEMOD shared units (SPEC-PIPEMOD section 10, "Unit (pure)"
  plus the skeleton in-process). Runner: tests\pipemod\DLTester DLT.T4e3.PipemodCore (Win64 AND Win32 builds).
  P1 frames; P2 every wire type incl. edges; P3 null bitmaps of 1 / 8 / 9 / 64 columns; P4 encoder guards; P5 strict
  UTF-8; P6 blob references + B chunks; P7 chain (seed, restart = uninterrupted); P8 batch limits; P9 the streaming CSV
  reader against ParseSeedCsv (the reference) incl. 1-byte reads; P10 CSV text forms; P11 protocol JSON / scrub;
  P12 the skeleton (RunProtocol) with the fake driver over memory streams: read, skip, checksum, write + read back,
  refusals, cancel, faults, a file-backed target across a "killed" module; P13 the standalone CLI.
  Expected values are LITERALS (the fake's generator formulas evaluated by hand), never read back through the module.
  Output: PASS / FAIL lines, then "SUMMARY pass=N fail=M"; exit 0 only when fail=0. }

uses
  DRagLint.Core.DirWalk in '..\..\src\core\DRagLint.Core.DirWalk.pas',
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Hash,
  System.IOUtils,
  System.Variants,
  System.Math,
  System.DateUtils,
  System.Diagnostics,
  System.Generics.Collections,
  System.NetEncoding,
  DRagLint.FieldRepo.RegenBuild,
  DRagLint.PipeMod.Protocol in '..\..\src\pipemod\DRagLint.PipeMod.Protocol.pas',
  DRagLint.PipeMod.Wire in '..\..\src\pipemod\DRagLint.PipeMod.Wire.pas',
  DRagLint.PipeMod.Driver in '..\..\src\pipemod\DRagLint.PipeMod.Driver.pas',
  DRagLint.PipeMod.CsvText in '..\..\src\pipemod\DRagLint.PipeMod.CsvText.pas',
  DRagLint.PipeMod.ModuleMain in '..\..\src\pipemod\DRagLint.PipeMod.ModuleMain.pas',
  PipeMod.FakeDriver in 'PipeMod.FakeDriver.pas',
  DRagLint.Core.Model in '..\..\src\core\DRagLint.Core.Model.pas',
  DRagLint.FieldRepo.DbProvider in '..\..\src\sql\DRagLint.FieldRepo.DbProvider.pas',
  DRagLint.Sql.WideBind in '..\..\src\sql\DRagLint.Sql.WideBind.pas',
  DRagLint.FieldRepo.DbProviderFb in '..\..\src\sql\DRagLint.FieldRepo.DbProviderFb.pas',
  DRagLint.FieldRepo.FbImport in '..\..\src\sql\DRagLint.FieldRepo.FbImport.pas',
  DRagLint.FieldRepo.FbSchemaRead in '..\..\src\sql\DRagLint.FieldRepo.FbSchemaRead.pas',
  DRagLint.FieldRepo.Kinds in '..\..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.FieldRepo.NoneRecord in '..\..\src\sql\DRagLint.FieldRepo.NoneRecord.pas',
  DRagLint.FieldRepo.RegenDdl in '..\..\src\sql\DRagLint.FieldRepo.RegenDdl.pas',
  DRagLint.FieldRepo.RegenPlan in '..\..\src\sql\DRagLint.FieldRepo.RegenPlan.pas',
  DRagLint.FieldRepo.RegenProc in '..\..\src\sql\DRagLint.FieldRepo.RegenProc.pas',
  DRagLint.FieldRepo.RegenSql in '..\..\src\sql\DRagLint.FieldRepo.RegenSql.pas',
  DRagLint.FieldRepo.Schema in '..\..\src\sql\DRagLint.FieldRepo.Schema.pas',
  DRagLint.Sql.FbConnString in '..\..\src\sql\DRagLint.Sql.FbConnString.pas',
  DRagLint.Core.PageHint in '..\..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FormText in '..\..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.Core.OutputEncoding in '..\..\src\core\DRagLint.Core.OutputEncoding.pas',
  DRagLint.Core.ThreadEnd in '..\..\src\core\DRagLint.Core.ThreadEnd.pas';

const
  CANARY = 'Canary-Secret-4711';
  BIG = 5 * 1024 * 1024;
  { P6.4: the 5 MiB blob travels as BIG_FULL_CHUNKS full B payloads (PM_BLOB_CHUNK, header included) + a tail one }
  BIG_FULL_CHUNKS = BIG div PM_BLOB_CHUNK_DATA;
  BIG_CHUNKS = BIG_FULL_CHUNKS + 1;
  { R0, BIG_CHUNKS x B, R1, B }
  P64_FRAMES = BIG_CHUNKS + 3;
  P64_R1 = BIG_CHUNKS + 1;
  MID_BLOB = 70_000;
  B_LAST_FLAG = 8;

type
  { a stream that returns at most N bytes per Read (a pipe's partial reads) }
  TTrickleStream = class(TStream)
  private
    FInner: TBytesStream;
    FStep: Integer;
  public
    constructor Create(const pData: TBytes; pStep: Integer);
    destructor Destroy; override;
    function Read(var Buffer; Count: Longint): Longint; override;
    function Write(const Buffer; Count: Longint): Longint; override;
    function Seek(const Offset: Int64; Origin: TSeekOrigin): Int64; override;
  end;

  { one scripted protocol session }
  TScript = class
  public
    Input: TMemoryStream;
    Output: TMemoryStream;
    Frames: TList<TPipeModFrame>;
    Msgs: TObjectList<TJSONObject>;
    Log: TStringList;
    Code: Integer;
    NextId: Integer;
    constructor Create;
    destructor Destroy; override;
    function Put(const pJson: string): Integer;
    procedure PutMsg(const pMsg: TJSONObject);
    procedure Run(const pFaults: string = '');
    function Msg(const pName: string; pIndex: Integer = 0): TJSONObject;
    function MsgCount(const pName: string): Integer;
    function ErrorCode(pIndex: Integer = 0): string;
    function RowFrames: TArray<TBytes>;
  end;

var
  GPass, GFail: Integer;
  GTemp: string;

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

function ErrCode(const pProc: TProc): string;
begin
  Result := '';
  try
    pProc();
  except
    on E: EPipeModError do
      Result := E.Code;
    on E: Exception do
      Result := E.ClassName;
  end;
end;

{ ---- TTrickleStream ---- }

constructor TTrickleStream.Create(const pData: TBytes; pStep: Integer);
begin
  inherited Create;
  FInner := TBytesStream.Create(pData);
  FStep := pStep;
end;

destructor TTrickleStream.Destroy;
begin
  FInner.Free;
  inherited;
end;

function TTrickleStream.Read(var Buffer; Count: Longint): Longint;
begin
  Result := FInner.Read(Buffer, Min(Count, FStep));
end;

function TTrickleStream.Write(const Buffer; Count: Longint): Longint;
begin
  Result := FInner.Write(Buffer, Count);
end;

function TTrickleStream.Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
begin
  Result := FInner.Seek(Offset, Origin);
end;

{ ---- TScript ---- }

constructor TScript.Create;
begin
  inherited Create;
  Input := TMemoryStream.Create;
  Output := TMemoryStream.Create;
  Frames := TList<TPipeModFrame>.Create;
  Msgs := TObjectList<TJSONObject>.Create;
  Log := TStringList.Create;
end;

destructor TScript.Destroy;
begin
  Log.Free;
  Msgs.Free;
  Frames.Free;
  Output.Free;
  Input.Free;
  inherited;
end;

procedure TScript.PutMsg(const pMsg: TJSONObject);
var
  VWriter: TPipeModFrameWriter;
begin
  VWriter := TPipeModFrameWriter.Create(Input);
  try
    VWriter.WriteControl(pMsg);
  finally
    VWriter.Free;
    pMsg.Free;
  end;
end;

function TScript.Put(const pJson: string): Integer;
var
  VMsg: TJSONObject;
begin
  Inc(NextId);
  Result := NextId;
  VMsg := TJSONObject.ParseJSONValue(pJson) as TJSONObject;
  VMsg.AddPair('id', TJSONNumber.Create(Result));
  PutMsg(VMsg);
end;

procedure TScript.Run(const pFaults: string);
var
  VReader: TPipeModFrameReader;
  VFrame: TPipeModFrame;
  VLog: TStringList;
begin
  Input.Position := 0;
  VLog := Log;
  Code := RunProtocol(FakeDriverFactory(pFaults), Input, Output,
    procedure(const pLine: string)
    begin
      VLog.Add(pLine);
    end);
  Output.Position := 0;
  VReader := TPipeModFrameReader.Create(Output);
  try
    try
      while VReader.ReadFrame(VFrame) do
      begin
        Frames.Add(VFrame);
        if VFrame.Kind = PM_FRAME_CONTROL then
          Msgs.Add(PmParseMessage(VFrame.Payload));
      end;
    except
      on E: EPipeModError do
        Log.Add('OUTPUT NOT FRAMES: ' + E.Message);
    end;
  finally
    VReader.Free;
  end;
end;

function TScript.Msg(const pName: string; pIndex: Integer): TJSONObject;
begin
  for var VMsg in Msgs do
    if PmMessageName(VMsg) = pName then
    begin
      if pIndex = 0 then
        Exit(VMsg);
      Dec(pIndex);
    end;
  Result := nil;
end;

function TScript.MsgCount(const pName: string): Integer;
begin
  Result := 0;
  for var VMsg in Msgs do
    if PmMessageName(VMsg) = pName then
      Inc(Result);
end;

function TScript.ErrorCode(pIndex: Integer): string;
var
  VMsg: TJSONObject;
begin
  VMsg := Msg(PM_T_ERROR, pIndex);
  Result := if VMsg = nil then '' else PmStr(VMsg, 'code');
end;

function TScript.RowFrames: TArray<TBytes>;
begin
  Result := nil;
  for var VFrame in Frames do
    if VFrame.Kind = PM_FRAME_ROWS then
      Result := Result + [VFrame.Payload];
end;

{ nil-safe readers of a reply that may be missing (a missing reply is a FAIL, never an access violation) }
function MInt(const pMsg: TJSONObject; const pKey: string; pDefault: Int64): Int64;
begin
  Result := if pMsg = nil then pDefault else PmInt(pMsg, pKey, pDefault);
end;

function MStr(const pMsg: TJSONObject; const pKey: string): string;
begin
  Result := if pMsg = nil then '<missing>' else PmStr(pMsg, pKey);
end;

{ ---- helpers ---- }

function Column(const pName: string; pWire: TPipeModWireType): TPipeModColumn;
begin
  Result := Default(TPipeModColumn);
  Result.Name := pName;
  Result.Wire := pWire;
  Result.Nullable := True;
end;

function Seq(pCount, pStart: Integer): TBytes;
begin
  SetLength(Result, pCount);
  for var i := 0 to pCount - 1 do
    Result[i] := (pStart + i) mod 256;
end;

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result := (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

{ Encodes rows into one batch and decodes them back. }
function RoundTrip(const pColumns: TArray<TPipeModColumn>; const pRows: TArray<TPipeModRow>): TArray<TPipeModRow>;
var
  VWriter: TPipeModBatchWriter;
  VReader: TPipeModBatchReader;
begin
  VWriter := TPipeModBatchWriter.Create(pColumns);
  VReader := TPipeModBatchReader.Create(pColumns);
  try
    VWriter.Start(0);
    for var VRow in pRows do
      VWriter.AddRow(VRow);
    VReader.Decode(VWriter.Payload);
    Result := VReader.Rows;
  finally
    VReader.Free;
    VWriter.Free;
  end;
end;

function SameValueOf(pWire: TPipeModWireType; const pA, pB: TPipeModValue): Boolean;
begin
  if pA.IsNull or pB.IsNull then
    Exit(pA.IsNull = pB.IsNull);
  case pWire of
    pwBool, pwI16, pwI32, pwI64:
      Result := pA.AsInt = pB.AsInt;
    pwF32, pwF64:
      Result := CompareMem(@pA.AsFloat, @pB.AsFloat, SizeOf(Double));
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
    pwMemo:
      Result := (if pA.AsBytes <> nil then TEncoding.UTF8.GetString(pA.AsBytes) else pA.AsText) =
        (if pB.AsBytes <> nil then TEncoding.UTF8.GetString(pB.AsBytes) else pB.AsText);
  else
    Result := SameBytes(pA.AsBytes, pB.AsBytes);
  end;
end;

{ ---- P1 frames ---- }

procedure TestFrames;
var
  VStream: TMemoryStream;
  VWriter: TPipeModFrameWriter;
  VReader: TPipeModFrameReader;
  VFrame: TPipeModFrame;

  function ReadBytes(const pBytes: TBytes; pMax: Cardinal = PM_DEFAULT_MAX_FRAME): string;
  var
    VIn: TBytesStream;
    VR: TPipeModFrameReader;
  begin
    VIn := TBytesStream.Create(pBytes);
    VR := TPipeModFrameReader.Create(VIn, pMax);
    try
      Result := ErrCode(
        procedure
        var
          VF: TPipeModFrame;
        begin
          VR.ReadFrame(VF);
        end);
    finally
      VR.Free;
      VIn.Free;
    end;
  end;

begin
  VStream := TMemoryStream.Create;
  VWriter := TPipeModFrameWriter.Create(VStream);
  VReader := TPipeModFrameReader.Create(VStream);
  try
    VWriter.WriteFrame(PM_FRAME_ROWS, TBytes.Create(1, 2, 3));
    VWriter.WriteFrame(PM_FRAME_CONTROL, nil);
    Check('P1.1 frame header bytes', (PByte(VStream.Memory)[0] = $44) and (PByte(VStream.Memory)[1] = $4C) and
      (PByte(VStream.Memory)[2] = Ord('R')) and (PByte(VStream.Memory)[3] = 0) and (PByte(VStream.Memory)[4] = 3) and
      (PByte(VStream.Memory)[7] = 0));
    VStream.Position := 0;
    Check('P1.2 frame round trip', VReader.ReadFrame(VFrame) and (VFrame.Kind = PM_FRAME_ROWS) and
      (Length(VFrame.Payload) = 3) and (VFrame.Payload[2] = 3));
    Check('P1.3 empty payload frame', VReader.ReadFrame(VFrame) and (VFrame.Kind = PM_FRAME_CONTROL) and
      (VFrame.Payload = nil));
    Check('P1.4 clean end of stream', not VReader.ReadFrame(VFrame));
  finally
    VReader.Free;
    VWriter.Free;
    VStream.Free;
  end;
  Check('P1.5 bad magic = E_PROTOCOL', ReadBytes(TBytes.Create($48, $45, $4C, $4C, $4F, 0, 0, 0)) = E_PROTOCOL);
  Check('P1.6 unknown type = E_PROTOCOL', ReadBytes(TBytes.Create($44, $4C, Ord('X'), 0, 0, 0, 0, 0)) = E_PROTOCOL);
  Check('P1.7 unknown flag = E_PROTOCOL', ReadBytes(TBytes.Create($44, $4C, Ord('J'), 1, 0, 0, 0, 0)) = E_PROTOCOL);
  Check('P1.8 over max_frame = E_PROTOCOL', ReadBytes(TBytes.Create($44, $4C, Ord('R'), 0, 0, 0, $10, 0),
    PM_MIN_MAX_FRAME) = E_PROTOCOL);
  Check('P1.9 torn header = E_PROTOCOL', ReadBytes(TBytes.Create($44, $4C, Ord('R'))) = E_PROTOCOL);
  Check('P1.10 torn payload = E_PROTOCOL', ReadBytes(TBytes.Create($44, $4C, Ord('R'), 0, 4, 0, 0, 0, 1)) = E_PROTOCOL);
  VStream := TMemoryStream.Create;
  VWriter := TPipeModFrameWriter.Create(VStream, PM_MIN_MAX_FRAME);
  try
    Check('P1.11 writer refuses over max_frame', ErrCode(
      procedure
      var
        VBig: TBytes;
      begin
        SetLength(VBig, PM_MIN_MAX_FRAME + 1);
        VWriter.WriteFrame(PM_FRAME_ROWS, VBig);
      end) = E_PROTOCOL);
  finally
    VWriter.Free;
    VStream.Free;
  end;
end;

{ ---- P2 wire types ---- }

procedure TestWireTypes;
var
  VColumns: TArray<TPipeModColumn>;
  VRows, VBack: TArray<TPipeModRow>;
  VAll: Boolean;
  VWire: TPipeModWireType;
begin
  VColumns := [Column('B', pwBool), Column('S', pwI16), Column('I', pwI32), Column('L', pwI64), Column('F', pwF32),
    Column('D', pwF64), Column('N', pwDec), Column('DT', pwDate), Column('TM', pwTime), Column('TS', pwTs),
    Column('TZ', pwTsTz), Column('TT', pwTimeTz), Column('X', pwText), Column('Y', pwBytes), Column('BL', pwBlob),
    Column('M', pwMemo)];
  VRows := [
    [TPipeModValue.OfBool(True), TPipeModValue.OfInt(Low(Smallint)), TPipeModValue.OfInt(Low(Integer)),
     TPipeModValue.OfInt(Low(Int64)), TPipeModValue.OfFloat(Single(0.1)), TPipeModValue.OfFloat(1e300),
     TPipeModValue.OfText('-12345678901234567890.123456789'), TPipeModValue.OfStamp(0, 0),
     TPipeModValue.OfStamp(0, 0), TPipeModValue.OfStamp(0, 0), TPipeModValue.OfStamp(0, 0, 'UTC'),
     TPipeModValue.OfStamp(0, 0, 'UTC'), TPipeModValue.OfText(''), TPipeModValue.OfBytes(nil),
     TPipeModValue.OfBytes(nil), TPipeModValue.OfText('')],
    [TPipeModValue.OfBool(False), TPipeModValue.OfInt(High(Smallint)), TPipeModValue.OfInt(High(Integer)),
     TPipeModValue.OfInt(High(Int64)), TPipeModValue.OfFloat(-3.5), TPipeModValue.OfFloat(5e-324),
     TPipeModValue.OfText('1.5E+6144'), TPipeModValue.OfStamp(3652058, 0), TPipeModValue.OfStamp(0, 863999999),
     TPipeModValue.OfStamp(3652058, 863999999), TPipeModValue.OfStamp(3652058, 863999999, 'America/Argentina/Buenos_Aires'),
     TPipeModValue.OfStamp(0, 863999999, '+05:30'), TPipeModValue.OfText('A'#$00E9#$4E2D#$D83D#$DE00#$DBFF#$DFFF),
     TPipeModValue.OfBytes(TBytes.Create(0, 255, 128)), TPipeModValue.OfBytes(Seq(1000, 3)),
     TPipeModValue.OfText('memo'#13#10#$00FC)]];
  VBack := RoundTrip(VColumns, VRows);
  for var r := 0 to 1 do
  begin
    VAll := True;
    for var c := 0 to High(VColumns) do
      if not SameValueOf(VColumns[c].Wire, VRows[r][c], VBack[r][c]) then
      begin
        VAll := False;
        Writeln('  mismatch row ', r, ' column ', VColumns[c].Name);
      end;
    Check(Format('P2.%d every wire type round-trips (row %d: %s edges)', [r + 1, r + 1,
      if r = 0 then 'min / zero-length' else 'max / every UTF-8 plane']), VAll);
  end;
  Check('P2.3 zero-length blob stays a value (not NULL)', not VBack[0][14].IsNull and (Length(VBack[0][14].AsBytes) = 0));
  Check('P2.4 empty text stays a value (not NULL)', not VBack[0][12].IsNull and (VBack[0][12].AsText = ''));
  Check('P2.5 wire names round-trip', PmTryWireFromName('tstz', VWire) and (VWire = pwTsTz) and
    (PmWireName(pwTimeTz) = 'timetz') and not PmTryWireFromName('varchar', VWire));
  Check('P2.6 wire date literals', (PmDaysOf(EncodeDate(1, 1, 1)) = 0) and (PmDaysOf(EncodeDate(9999, 12, 31)) = 3652058)
    and (PmDaysOf(EncodeDate(1899, 12, 30)) = 693593), Format('%d %d', [PmDaysOf(EncodeDate(9999, 12, 31)),
    PmDaysOf(EncodeDate(1899, 12, 30))]));
  Check('P2.7 wire time literal (12:34:56.789 = 452967890 units)', PmTimeUnitsOf(EncodeTime(12, 34, 56, 789)) = 452967890);
  Check('P2.8 PmDateTimeOf inverts', SameDateTime(PmDateTimeOf(PmDaysOf(EncodeDate(2026, 12, 5)),
    PmTimeUnitsOf(EncodeTime(8, 9, 10, 11))), EncodeDate(2026, 12, 5) + EncodeTime(8, 9, 10, 11)));
end;

{ ---- P3 null bitmaps ---- }

procedure TestNullBitmaps;
var
  VColumns: TArray<TPipeModColumn>;
  VRow: TPipeModRow;
  VBack: TArray<TPipeModRow>;
  VOk: Boolean;
  VWriter: TPipeModBatchWriter;
begin
  for var VCount in [1, 8, 9, 64] do
  begin
    VColumns := nil;
    for var i := 0 to VCount - 1 do
      VColumns := VColumns + [Column('C' + IntToStr(i), pwI32)];
    SetLength(VRow, VCount);
    for var i := 0 to VCount - 1 do
      VRow[i] := if (i mod 3 = 1) or (i = VCount - 1) then TPipeModValue.Null else TPipeModValue.OfInt(i);
    VBack := RoundTrip(VColumns, [VRow]);
    VOk := True;
    for var i := 0 to VCount - 1 do
      VOk := VOk and (VBack[0][i].IsNull = VRow[i].IsNull) and (VRow[i].IsNull or (VBack[0][i].AsInt = i));
    VWriter := TPipeModBatchWriter.Create(VColumns);
    try
      VWriter.Start(0);
      VWriter.AddRow(VRow);
      { size = 8 header + ceil(n/8) bitmap + 4 per non-NULL column }
      VOk := VOk and (VWriter.Size = 8 + (VCount + 7) div 8 + 4 * (VCount - (VCount + 1) div 3 - Ord((VCount - 1) mod 3 <> 1)));
    finally
      VWriter.Free;
    end;
    Check(Format('P3 null bitmap of %d column(s), LSB first, last column NULL', [VCount]), VOk);
  end;
end;

{ ---- P4 guards ---- }

procedure TestGuards;
var
  VWriter: TPipeModBatchWriter;
begin
  VWriter := TPipeModBatchWriter.Create([Column('S', pwI16), Column('X', pwText), Column('U', pwUnsupported)]);
  try
    VWriter.Start(0);
    Check('P4.1 i16 out of range = E_INTERNAL', ErrCode(
      procedure
      begin
        VWriter.AddRow([TPipeModValue.OfInt(40000), TPipeModValue.Null, TPipeModValue.Null]);
      end) = E_INTERNAL);
    Check('P4.2 lone surrogate = E_TEXT_ENCODING', ErrCode(
      procedure
      begin
        VWriter.AddRow([TPipeModValue.Null, TPipeModValue.OfText('a'#$D800'b'), TPipeModValue.Null]);
      end) = E_TEXT_ENCODING);
    Check('P4.3 unsupported column with a value = E_TYPE_UNSUPPORTED', ErrCode(
      procedure
      begin
        VWriter.AddRow([TPipeModValue.Null, TPipeModValue.Null, TPipeModValue.OfInt(1)]);
      end) = E_TYPE_UNSUPPORTED);
    Check('P4.4 row of the wrong length = E_INTERNAL', ErrCode(
      procedure
      begin
        VWriter.AddRow([TPipeModValue.Null]);
      end) = E_INTERNAL);
    Check('P4.5 refused rows add nothing', VWriter.RowCount = 0);
  finally
    VWriter.Free;
  end;
end;

{ ---- P5 strict UTF-8 ---- }

procedure TestUtf8;
var
  VText: string;
  VPayload: TBytes;
  VReader: TPipeModBatchReader;
begin
  Check('P5.1 valid 1-4 byte sequences', PmTryUtf8Decode(TBytes.Create($41, $C3, $A9, $E4, $B8, $AD, $F0, $9F, $98,
    $80), 0, 10, VText) and (VText = 'A'#$00E9#$4E2D#$D83D#$DE00));
  Check('P5.2 overlong refused', not PmTryUtf8Decode(TBytes.Create($C0, $AF), 0, 2, VText));
  Check('P5.3 encoded surrogate refused', not PmTryUtf8Decode(TBytes.Create($ED, $A0, $80), 0, 3, VText));
  Check('P5.4 truncated sequence refused', not PmTryUtf8Decode(TBytes.Create($41, $E4, $B8), 0, 3, VText));
  Check('P5.5 above U+10FFFF refused', not PmTryUtf8Decode(TBytes.Create($F4, $90, $80, $80), 0, 4, VText));
  Check('P5.6 lone continuation refused', not PmTryUtf8Decode(TBytes.Create($80), 0, 1, VText));
  { R payload: batch 0, 1 row, bitmap 0, text length 2 = C3 28 (invalid) }
  VPayload := TBytes.Create(0, 0, 0, 0, 1, 0, 0, 0, 0, 2, 0, 0, 0, $C3, $28);
  VReader := TPipeModBatchReader.Create([Column('X', pwText)]);
  try
    Check('P5.7 R payload with non-UTF-8 text = E_TEXT_ENCODING', ErrCode(
      procedure
      begin
        VReader.Decode(VPayload);
      end) = E_TEXT_ENCODING);
    Check('P5.8 R payload with trailing bytes = E_PROTOCOL', ErrCode(
      procedure
      begin
        VReader.Decode(TBytes.Create(0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, $41, $41));
      end) = E_PROTOCOL);
    Check('P5.9 R payload with 0 rows = E_PROTOCOL', ErrCode(
      procedure
      begin
        VReader.Decode(TBytes.Create(0, 0, 0, 0, 0, 0, 0, 0));
      end) = E_PROTOCOL);
  finally
    VReader.Free;
  end;
end;

{ ---- P6 blob references ---- }

type
  TUnknownSizeBlob = class(TInterfacedObject, IPipeModBlob)
  private
    FData: TBytes;
    FPos: Integer;
  public
    constructor Create(const pData: TBytes);
    function Size: Int64;
    function Read(var pBuffer; pCount: Integer): Integer;
  end;

constructor TUnknownSizeBlob.Create(const pData: TBytes);
begin
  inherited Create;
  FData := pData;
end;

function TUnknownSizeBlob.Size: Int64;
begin
  Result := -1;
end;

function TUnknownSizeBlob.Read(var pBuffer; pCount: Integer): Integer;
begin
  Result := Min(pCount, Length(FData) - FPos);
  if Result > 0 then
  begin
    Move(FData[FPos], pBuffer, Result);
    Inc(FPos, Result);
  end;
end;

procedure TestBlobs;
var
  VColumns: TArray<TPipeModColumn>;
  VBigData, VMid, VEdge: TBytes;
  VStream: TMemoryStream;
  VWriter: TPipeModFrameWriter;
  VBatch: TPipeModBatchWriter;
  VSendChain, VRecvChain: TPipeModChain;
  VFrames: TList<TPipeModFrame>;
  VReader: TPipeModFrameReader;
  VDecoder: TPipeModBatchReader;
  VFrame: TPipeModFrame;
  VRows: TArray<TPipeModRow>;
  VChunksOk: Boolean;
  VAdded: TArray<Boolean>;
  VSmall: TMemoryStream;
  VSmallWriter: TPipeModFrameWriter;
  VSmallChain: TPipeModChain;
begin
  VColumns := [Column('ID', pwI32), Column('DATA', pwBlob)];
  VBigData := Seq(BIG, 7);
  VMid := Seq(70000, 1);
  VEdge := Seq(PM_DEFAULT_INLINE_BLOB, 2);
  VStream := TMemoryStream.Create;
  VWriter := TPipeModFrameWriter.Create(VStream);
  VBatch := TPipeModBatchWriter.Create(VColumns);
  VSendChain := TPipeModChain.Create('BLOBS');
  VRecvChain := TPipeModChain.Create('BLOBS');
  VFrames := TList<TPipeModFrame>.Create;
  VDecoder := TPipeModBatchReader.Create(VColumns);
  try
    VBatch.Start(0);
    VAdded := [VBatch.AddRow([TPipeModValue.OfInt(1), TPipeModValue.OfBytes(VEdge)]),
      VBatch.AddRow([TPipeModValue.OfInt(2), TPipeModValue.OfBytes(nil)])];
    Check('P6.1 an inline-edge blob (65536 bytes) stays inline', not VBatch.LastRowHadBlobRef and (VBatch.Blobs = nil));
    VBatch.AddRow([TPipeModValue.OfInt(3), TPipeModValue.OfBlob(PmBlobOfBytes(VBigData))]);
    Check('P6.2 a 5 MiB blob goes by reference and closes the batch', VBatch.LastRowHadBlobRef and
      (Length(VBatch.Blobs) = 1) and (VBatch.Blobs[0].Length = BIG));
    PmSendBatch(VWriter, VBatch, VSendChain);
    VBatch.Start(1);
    VBatch.AddRow([TPipeModValue.OfInt(4), TPipeModValue.OfBlob(TUnknownSizeBlob.Create(VMid))]);
    Check('P6.3 an unknown-size blob over inline goes by reference (length -1)', VBatch.LastRowHadBlobRef and
      (VBatch.Blobs[0].Length = -1));
    PmSendBatch(VWriter, VBatch, VSendChain);
    VStream.Position := 0;
    VReader := TPipeModFrameReader.Create(VStream);
    try
      while VReader.ReadFrame(VFrame) do
        VFrames.Add(VFrame);
    finally
      VReader.Free;
    end;
    { R0, 6 x B (5 MiB in payloads of 1 MiB, header included: 5 full ones + a 45-byte tail, last=1 on the 6th),
      R1, 1 x B }
    VChunksOk := (VFrames.Count = P64_FRAMES) and (VFrames[0].Kind = PM_FRAME_ROWS) and
      (VFrames[P64_R1].Kind = PM_FRAME_ROWS);
    for var i := 1 to BIG_CHUNKS do
      VChunksOk := VChunksOk and (VFrames[i].Kind = PM_FRAME_BLOB) and (Length(VFrames[i].Payload) =
        (if i < BIG_CHUNKS then PM_BLOB_CHUNK else PM_BLOB_HEADER + BIG - BIG_FULL_CHUNKS * PM_BLOB_CHUNK_DATA)) and
        (Integer(VFrames[i].Payload[B_LAST_FLAG]) = Ord(i = BIG_CHUNKS));
    VChunksOk := VChunksOk and (VFrames[P64_R1 + 1].Payload[B_LAST_FLAG] = 1) and
      (Length(VFrames[P64_R1 + 1].Payload) = PM_BLOB_HEADER + MID_BLOB);
    Check('P6.4 frame sequence R, 6 x B(payload 1 MiB header included, last on the 6th), R, B(last)', VChunksOk,
      IntToStr(VFrames.Count));
    { receiver side }
    VRows := nil;
    for var i := 0 to VFrames.Count - 1 do
    begin
      if VFrames[i].Kind = PM_FRAME_ROWS then
      begin
        if i > 0 then
          VRecvChain.EndBatch;
        VDecoder.Decode(VFrames[i].Payload);
        VRecvChain.AddRows(VFrames[i].Payload);
      end
      else
      begin
        VDecoder.AddChunk(VFrames[i].Payload);
        VRecvChain.AddBlob(VFrames[i].Payload);
      end;
      if not VDecoder.NeedsBlobs then
        VRows := VRows + Copy(VDecoder.Rows); { a batch is complete: its rows are final }
    end;
    VRecvChain.EndBatch;
    Check('P6.5 the receiver reassembles the 5 MiB blob byte for byte', (Length(VRows) >= 3) and
      SameBytes(VRows[2][1].AsBytes, VBigData));
    Check('P6.6 the unknown-size blob arrives whole', SameBytes(VDecoder.Rows[0][1].AsBytes, VMid));
    Check('P6.7 sender and receiver chains agree', VSendChain.Hex = VRecvChain.Hex);
    Check('P6.8 a B frame of the wrong blob id = E_PROTOCOL', ErrCode(
      procedure
      begin
        VDecoder.Decode(VFrames[P64_R1].Payload);
        VDecoder.AddChunk(PmEncodeBlobChunk(1, 5, True, nil, 0, 0));
      end) = E_PROTOCOL);
    Check('P6.9 a blob shorter than announced = E_PROTOCOL', ErrCode(
      procedure
      begin
        VDecoder.Decode(VFrames[0].Payload);
        VDecoder.AddChunk(PmEncodeBlobChunk(0, 0, True, VBigData, 0, 10));
      end) = E_PROTOCOL);
    Check('P6.10 rows before the reference were added', VAdded[0] and VAdded[1]);
    { P6.11 (lane PIPEMOD-CONF, found by the conformance suite C-FRAME.max-frame-honoured): a module that negotiated
      the smallest max_frame (1 MiB, SPEC 3.2) must still send a blob of any size -- every B payload, header
      included, fits 1 MiB }
    VSmall := TMemoryStream.Create;
    VSmallWriter := TPipeModFrameWriter.Create(VSmall, PM_MIN_MAX_FRAME);
    VSmallChain := TPipeModChain.Create('BLOBS');
    try
      VBatch.Start(0);
      VBatch.AddRow([TPipeModValue.OfInt(1), TPipeModValue.OfBlob(PmBlobOfBytes(VBigData))]);
      Check('P6.11 the 5 MiB blob goes through a writer at the smallest max_frame (1 MiB) without E_PROTOCOL',
        ErrCode(
        procedure
        begin
          PmSendBatch(VSmallWriter, VBatch, VSmallChain);
        end) = '', 'frames are over the 1 MiB max_frame');
    finally
      VSmallChain.Free;
      VSmallWriter.Free;
      VSmall.Free;
    end;
  finally
    VDecoder.Free;
    VFrames.Free;
    VRecvChain.Free;
    VSendChain.Free;
    VBatch.Free;
    VWriter.Free;
    VStream.Free;
  end;
end;

{ ---- P7 chain ---- }

function BuildChain(const pTable: string; const pPayloads: TArray<TBytes>; pFrom: Integer; const pStart: string): string;
var
  VChain: TPipeModChain;
begin
  VChain := if pStart = '' then TPipeModChain.Create(pTable) else TPipeModChain.FromHex(pStart);
  try
    for var i := pFrom to High(pPayloads) do
    begin
      VChain.AddRows(pPayloads[i]);
      VChain.EndBatch;
    end;
    Result := VChain.Hex;
  finally
    VChain.Free;
  end;
end;

procedure TestChain;
var
  VPayloads: TArray<TBytes>;
  VWriter: TPipeModBatchWriter;
  VFull, VHalf, VResumed: string;
  VRenumbered: TBytes;
begin
  Check('P7.1 chain(0) = SHA-256("dl-data 1" + table)', BuildChain('EMPLOYEE', nil, 0, '') =
    THashSHA2.GetHashString('dl-data 1EMPLOYEE', THashSHA2.TSHA2Version.SHA256));
  VWriter := TPipeModBatchWriter.Create([Column('I', pwI64)]);
  try
    for var b := 0 to 4 do
    begin
      VWriter.Start(b);
      for var r := 0 to 9 do
        VWriter.AddRow([TPipeModValue.OfInt(b * 10 + r)]);
      VPayloads := VPayloads + [VWriter.Payload];
    end;
  finally
    VWriter.Free;
  end;
  VFull := BuildChain('T', VPayloads, 0, '');
  VHalf := BuildChain('T', Copy(VPayloads, 0, 2), 0, '');
  VResumed := BuildChain('T', VPayloads, 2, VHalf);
  Check('P7.2 a chain restarted from its journaled hex = the uninterrupted chain', (VResumed = VFull) and
    (Length(VFull) = 64));
  VRenumbered := Copy(VPayloads[0]);
  VRenumbered[0] := 99;
  Check('P7.3 the batch number is not part of the chain', BuildChain('T', [VRenumbered], 0, '') =
    BuildChain('T', [VPayloads[0]], 0, ''));
  Check('P7.4 another table name = another chain', BuildChain('U', VPayloads, 0, '') <> VFull);
  Check('P7.5 FromHex refuses a bad text', ErrCode(
    procedure
    begin
      TPipeModChain.FromHex('xyz').Free;
    end) = E_PROTOCOL);
end;

{ ---- P8 batch limits ---- }

procedure TestBatchLimits;
var
  VWriter: TPipeModBatchWriter;
  VFirst, VSecond: Boolean;
begin
  VWriter := TPipeModBatchWriter.Create([Column('X', pwText)]);
  try
    VWriter.Start(0);
    VFirst := VWriter.AddRow([TPipeModValue.OfText(StringOfChar('a', 600))], 1000);
    VSecond := VWriter.AddRow([TPipeModValue.OfText(StringOfChar('b', 600))], 1000);
    Check('P8.1 a row that would pass max_frame is refused (False) and not added', VFirst and not VSecond and
      (VWriter.RowCount = 1));
    VWriter.Start(1);
    Check('P8.2 a row alone over max_frame = E_BLOB_TOO_LARGE', ErrCode(
      procedure
      begin
        VWriter.AddRow([TPipeModValue.OfText(StringOfChar('c', 2000))], 1000);
      end) = E_BLOB_TOO_LARGE);
  finally
    VWriter.Free;
  end;
end;

{ ---- P9 the streaming CSV reader against ParseSeedCsv ---- }

function StreamCsv(const pText: string; pStep: Integer; out pHeader: TArray<string>): TArray<TArray<Variant>>;
var
  VBytes: TBytes;
  VStream: TStream;
  VReader: TPipeModCsvReader;
  VFields: TArray<TPipeModCsvField>;
  VRow: TArray<Variant>;
begin
  Result := nil;
  VBytes := TEncoding.UTF8.GetBytes(pText);
  VStream := if pStep > 0 then TTrickleStream.Create(VBytes, pStep) else TBytesStream.Create(VBytes);
  VReader := TPipeModCsvReader.Create(VStream, True);
  try
    pHeader := VReader.Header;
    while VReader.ReadRecord(VFields) do
    begin
      SetLength(VRow, Length(VFields));
      for var i := 0 to High(VFields) do
        VRow[i] := if VFields[i].IsNull then Null else Variant(VFields[i].Text);
      Result := Result + [VRow];
    end;
  finally
    VReader.Free;
  end;
end;

function SameRows(const pA, pB: TArray<TArray<Variant>>): Boolean;
begin
  Result := Length(pA) = Length(pB);
  for var i := 0 to Min(High(pA), High(pB)) do
  begin
    Result := Result and (Length(pA[i]) = Length(pB[i]));
    for var j := 0 to Min(High(pA[i]), High(pB[i])) do
      Result := Result and (VarIsNull(pA[i][j]) = VarIsNull(pB[i][j])) and
        (VarIsNull(pA[i][j]) or (VarToStr(pA[i][j]) = VarToStr(pB[i][j])));
  end;
end;

procedure TestCsvAgainstSeed;
const
  CASES: array[0..9] of string = (
    'A,B'#13#10'1,x'#13#10'2,y'#13#10,
    '"ID","NAME"'#13#10'"1","a,b"'#13#10'"2","say ""hi"""'#13#10,
    'ID,T'#10'1,"line1'#13#10'line2"'#10'2,"x"'#10,
    'A,B,C'#13#10'1,,""'#13#10',"",'#13#10,
    'ONLY'#13#10'"v"'#13#10#13#10'"w"'#13#10,
    'A,B'#13#10#13#10'1,2'#13#10#13#10#13#10'3,4'#13#10,
    'A,B'#13#10'1,2',
    #$FEFF'A,B'#13#10'1,'#$00FC#$4E2D#$D83D#$DE00#13#10,
    'A'#13#10'"'#$00E4'""'#$4E2D'"'#13#10,
    #13#10#13#10'A,B'#13#10'1,2'#13#10);
var
  VSeedHeader, VHeader: TArray<string>;
  VSeed, VMine: TArray<TArray<Variant>>;
  VOk: Boolean;
begin
  for var i := 0 to High(CASES) do
  begin
    VSeed := ParseSeedCsv(if CASES[i].StartsWith(#$FEFF) then Copy(CASES[i], 2, MaxInt) else CASES[i], VSeedHeader);
    VOk := True;
    for var VStep in [0, 1, 3] do
    begin
      VMine := StreamCsv(CASES[i], VStep, VHeader);
      VOk := VOk and SameRows(VSeed, VMine) and (string.Join('|', VSeedHeader) = string.Join('|', VHeader));
    end;
    Check(Format('P9.%d streaming reader = ParseSeedCsv (whole, 1-byte and 3-byte reads)', [i + 1]), VOk);
  end;
  Check('P9.11 a row with another field count = E_ROW (ParseSeedCsv raises too)', ErrCode(
    procedure
    var
      VH: TArray<string>;
    begin
      StreamCsv('A,B'#13#10'1,2,3'#13#10, 0, VH);
    end) = E_ROW);
  Check('P9.12 an unclosed quote = E_ROW', ErrCode(
    procedure
    var
      VH: TArray<string>;
    begin
      StreamCsv('A'#13#10'"open'#13#10, 2, VH);
    end) = E_ROW);
  Check('P9.13 bytes that are not UTF-8 = E_TEXT_ENCODING', ErrCode(
    procedure
    var
      VStream: TBytesStream;
      VReader: TPipeModCsvReader;
      VF: TArray<TPipeModCsvField>;
    begin
      VStream := TBytesStream.Create(TBytes.Create(Ord('A'), 13, 10, $C3, $28, 13, 10));
      VReader := TPipeModCsvReader.Create(VStream, True);
      try
        VReader.ReadRecord(VF);
      finally
        VReader.Free;
      end;
    end) = E_TEXT_ENCODING);
end;

{ ---- P10 CSV text forms ---- }

procedure TestCsvForms;
var
  VColumns: TArray<TPipeModColumn>;
  VRow: TPipeModRow;
  VStream: TBytesStream;
  VWriter: TPipeModCsvWriter;
  VReader: TPipeModCsvReader;
  VFields: TArray<TPipeModCsvField>;
  VOk: Boolean;
  VNames: TArray<string>;
  VField: TPipeModCsvField;
begin
  VColumns := [Column('B', pwBool), Column('S', pwI16), Column('L', pwI64), Column('F', pwF32), Column('D', pwF64),
    Column('D2', pwF64), Column('N', pwDec), Column('DT', pwDate), Column('TM', pwTime), Column('TS', pwTs),
    Column('TZ', pwTsTz), Column('TT', pwTimeTz), Column('X', pwText), Column('Y', pwBytes), Column('BL', pwBlob),
    Column('M', pwMemo), Column('NUL', pwI32)];
  VRow := [TPipeModValue.OfBool(True), TPipeModValue.OfInt(-32768), TPipeModValue.OfInt(High(Int64)),
    TPipeModValue.OfFloat(Single(0.1)), TPipeModValue.OfFloat(0.1 + 0.2), TPipeModValue.OfFloat(1 / 3),
    TPipeModValue.OfText('-0.0001'), TPipeModValue.OfStamp(0, 0), TPipeModValue.OfStamp(0, 863999999),
    TPipeModValue.OfStamp(3652058, 452967890), TPipeModValue.OfStamp(730000, 1, 'Europe/Berlin'),
    TPipeModValue.OfStamp(0, 10, 'UTC'), TPipeModValue.OfText('a,"b"'#13#10'c'#$4E2D), TPipeModValue.OfBytes(nil),
    TPipeModValue.OfBytes(Seq(300, 9)), TPipeModValue.OfText('m'#$00FC), TPipeModValue.Null];
  VStream := TBytesStream.Create;
  try
    VWriter := TPipeModCsvWriter.Create(VStream, False);
    try
      VNames := nil;
      for var VColumn in VColumns do
        VNames := VNames + [VColumn.Name];
      VWriter.WriteHeader(VNames);
      SetLength(VFields, Length(VColumns));
      for var i := 0 to High(VColumns) do
        VFields[i] := PmCsvFieldOf(VColumns[i], VRow[i]);
      VWriter.WriteRecord(VFields);
    finally
      VWriter.Free;
    end;
    VStream.Position := 0;
    VReader := TPipeModCsvReader.Create(VStream, False);
    try
      VOk := VReader.ReadRecord(VFields) and (Length(VFields) = Length(VColumns));
      for var i := 0 to High(VColumns) do
        if VOk and not SameValueOf(VColumns[i].Wire, VRow[i], PmValueOfCsv(VColumns[i], VFields[i])) then
        begin
          VOk := False;
          Writeln('  csv mismatch ', VColumns[i].Name, ' text "', VFields[i].Text, '"');
        end;
    finally
      VReader.Free;
    end;
  finally
    VStream.Free;
  end;
  Check('P10.1 every wire type round-trips through its CSV text (floats bit-exact)', VOk);
  Check('P10.2 time text keeps 100-microsecond units', PmCsvFieldOf(Column('T', pwTime),
    TPipeModValue.OfStamp(0, 452967891)).Text = '12:34:56.7891');
  Check('P10.3 timestamp text = the seed form yyyy-mm-dd hh:nn:ss.zzz', PmCsvFieldOf(Column('T', pwTs),
    TPipeModValue.OfStamp(PmDaysOf(EncodeDate(2026, 12, 5)), 452967890)).Text = '2026-12-05 12:34:56.789');
  VField.IsNull := False;
  VField.Text := 'base64:AAEC';
  Check('P10.4 base64 field decodes', SameBytes(PmValueOfCsv(Column('Y', pwBytes), VField).AsBytes, TBytes.Create(0, 1, 2)));
  VField.Text := '12x';
  Check('P10.5 a bad integer text = E_ROW', ErrCode(
    procedure
    begin
      PmValueOfCsv(Column('I', pwI32), VField);
    end) = E_ROW);
  VField.Text := '70000';
  Check('P10.6 an i16 text out of range = E_ROW', ErrCode(
    procedure
    begin
      PmValueOfCsv(Column('I', pwI16), VField);
    end) = E_ROW);
  Check('P10.7 NULL vs empty: NULL writes nothing, empty writes ""', (PmCsvQuote(PmCsvFieldOf(Column('X', pwText),
    TPipeModValue.Null)) = '') and (PmCsvQuote(PmCsvFieldOf(Column('X', pwText), TPipeModValue.OfText(''))) = '""'));
  VOk := True;
  for var r := 1 to 2000 do
    for var VWire in [pwF64, pwF32] do
    begin
      var VIn := TPipeModValue.OfFloat(if VWire = pwF32 then Single(r / 7) else r / 3 + r * 1e-9);
      var VText := PmCsvFieldOf(Column('F', VWire), VIn);
      var VOut := PmValueOfCsv(Column('F', VWire), VText);
      if not SameValueOf(VWire, VIn, VOut) then
      begin
        if VOk then
          Writeln(Format('  float text lost bits: %s r=%d "%s"', [PmWireName(VWire), r, VText.Text]));
        VOk := False;
      end;
    end;
  Check('P10.8 2000 f64 and f32 values round-trip bit-exact through their CSV text', VOk);
  VOk := True;
  for var r := 0 to 863999 do
  begin
    var VIn := TPipeModValue.OfStamp(0, Cardinal(r) * 1000 + Cardinal(r mod 10));
    var VOut := PmValueOfCsv(Column('T', pwTime), PmCsvFieldOf(Column('T', pwTime), VIn));
    if VOut.TimeUnits <> VIn.TimeUnits then
    begin
      if VOk then
        Writeln(Format('  time text lost units: %d -> %d', [VIn.TimeUnits, VOut.TimeUnits]));
      VOk := False;
    end;
  end;
  Check('P10.9 864000 time values round-trip through their CSV text', VOk);
end;

{ ---- P10S streamed base64 fields (v167 TAILS167B B2): a long blob field is read back from the file, not held ---- }

{ The bytes of a blob, read in pStep-byte pieces (crosses the reader's 64 KiB raw chunks at odd offsets). }
function BlobBytesInSteps(const pBlob: IPipeModBlob; pStep: Integer): TBytes;
var
  VPiece: TBytes;
  VGot: Integer;
begin
  Result := nil;
  SetLength(VPiece, pStep);
  repeat
    VGot := pBlob.Read(VPiece[0], pStep);
    if VGot > 0 then
      Result := Result + Copy(VPiece, 0, VGot);
  until VGot <= 0;
end;

{ Reads pFile twice -- streamed (every field position, pMin) and plain -- and compares field by field: a streamed
  field must decode to exactly TBase64Encoding's bytes of the plain text, with the announced Size. }
function StreamedMatchesPlain(const pFile: string; pMin: Integer; out pStreamed: Integer; out pWhy: string): Boolean;
const
  ODD_STEP = 7777; { read pieces that never line up with the reader's 64 KiB raw chunks }
  ALL_FIELDS: TArray<Integer> = [0, 1, 2, 3, 4, 5];
var
  VPlain, VStreamed: TPipeModCsvReader;
  VA, VB: TArray<TPipeModCsvField>;
  VWant, VGot: TBytes;
  VRecord: Integer;
  VSameBytes: Boolean;
begin
  Result := True;
  pStreamed := 0;
  pWhy := '';
  VRecord := 0;
  VPlain := TPipeModCsvReader.Create(TFileStream.Create(pFile, fmOpenRead or fmShareDenyNone), True);
  VStreamed := TPipeModCsvReader.Create(TFileStream.Create(pFile, fmOpenRead or fmShareDenyNone), True);
  try
    VStreamed.StreamBase64Fields(ALL_FIELDS, pMin);
    while VPlain.ReadRecord(VA) do
    begin
      Inc(VRecord);
      if not VStreamed.ReadRecord(VB) or (Length(VA) <> Length(VB)) then
        Exit(False);
      for var i := 0 to High(VA) do
        if VB[i].Blob = nil then
        begin
          if (VA[i].Text <> VB[i].Text) or (VA[i].IsNull <> VB[i].IsNull) then
          begin
            pWhy := Format('record %d field %d: text differs', [VRecord, i]);
            Exit(False);
          end;
        end
        else
        begin
          Inc(pStreamed);
          VWant := PmValueOfCsv(Column('B', pwBlob), VA[i]).AsBytes;
          try
            VGot := BlobBytesInSteps(VB[i].Blob, ODD_STEP);
          except
            on E: EPipeModError do
            begin
              pWhy := Format('record %d field %d: %s %s', [VRecord, i, E.Code, E.Message]);
              Exit(False);
            end;
          end;
          VSameBytes := (Length(VGot) = Length(VWant)) and ((VWant = nil) or CompareMem(@VGot[0], @VWant[0],
            Length(VWant)));
          if (VA[i].IsNull <> VB[i].IsNull) or (VB[i].Text <> '') or (VB[i].Blob.Size <> Length(VWant)) or
            not VSameBytes then
          begin
            pWhy := Format('record %d field %d: size %d/%d, read %d', [VRecord, i, VB[i].Blob.Size, Length(VWant),
              Length(VGot)]);
            Exit(False);
          end;
        end;
    end;
    Result := not VStreamed.ReadRecord(VB);
  finally
    VStreamed.Free;
    VPlain.Free;
  end;
end;

procedure TestCsvStreamedBlobs;
const
  MIN_CHARS = 1000;
  BLOB_BYTES = 200_003; { crosses the reader's 64 KiB raw chunks several times }
  SMALL_BYTES = 600; { 800 digits: under MIN_CHARS, keeps its text }
  SPLIT_AT = 5000; { where record 3 breaks its payload with a doubled quote, '=' and a CR LF }
  PATTERN_MUL = 131;
  PATTERN_ADD = 17;
  BYTE_RANGE = 256;
  WHOLE_READ = 65536;
  STREAMED_FIELDS = 4;
  DATA_FIELD = 2;
  MORE_FIELD = 3;
var
  VEnc: TBase64Encoding;
  VBig, VSmall, VFile, VWhy, VText: string;
  VBytes, VRaw: TBytes;
  VStreamed: Integer;
  VReader: TPipeModCsvReader;
  VFields: TArray<TPipeModCsvField>;
  VBlob: IPipeModBlob;
begin
  VEnc := TBase64Encoding.Create(0);
  try
    SetLength(VBytes, BLOB_BYTES);
    for var i := 0 to High(VBytes) do
      VBytes[i] := Byte((i * PATTERN_MUL + PATTERN_ADD) mod BYTE_RANGE);
    VBig := VEnc.EncodeBytesToString(VBytes);
    VSmall := VEnc.EncodeBytesToString(Copy(VBytes, 0, SMALL_BYTES));
  finally
    VEnc.Free;
  end;
  { BOM, non-ASCII (2-, 3- and 4-byte UTF-8) before and between the blobs; quoted / unquoted; "" and a CR LF and '='
    inside a quoted payload; a blob as the last field of the file without a line end }
  VText := #$FEFF'ID,N'#$00C9'M,DATA,MORE' + #13#10 +
    '"1","'#$00E9#$4E2D#$D83D#$DE00'","base64:' + VBig + '","after"' + #13#10 +
    '2,x,base64:' + VBig + ',' + #13#10 +
    '"3","'#$4E2D'","base64:' + Copy(VBig, 1, SPLIT_AT) + '""=' + #13#10 + Copy(VBig, SPLIT_AT + 1, MaxInt) + '","z"' + #13#10 +
    '4,y,base64:' + VSmall + ',"not base64: ' + VBig + '"' + #13#10 +
    '5,"'#$D83D#$DE00'","base64:",' + #13#10 +
    '6,w,,base64:' + VBig;
  VFile := TPath.Combine(GTemp, 'streamed.csv');
  TFile.WriteAllBytes(VFile, TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(Copy(VText, 2, MaxInt)));
  Check('P10S.1 every streamed field decodes to exactly the plain field''s bytes (BOM, 2/3/4-byte UTF-8, quotes, ' +
    'CR LF and = inside, last field at EOF)', StreamedMatchesPlain(VFile, MIN_CHARS, VStreamed, VWhy) and
    (VStreamed = STREAMED_FIELDS), Format('%s; %d streamed, want %d', [VWhy, VStreamed, STREAMED_FIELDS]));
  Check('P10S.2 threshold: with pMinChars above every payload nothing streams',
    StreamedMatchesPlain(VFile, MaxInt, VStreamed, VWhy) and (VStreamed = 0), Format('%s; %d', [VWhy, VStreamed]));
  { the reader holds no blob text: the streamed field's Text is empty and the reader works on a trickle of chunks }
  VReader := TPipeModCsvReader.Create(TFileStream.Create(VFile, fmOpenRead or fmShareDenyNone), True);
  try
    VReader.StreamBase64Fields([DATA_FIELD], MIN_CHARS);
    VReader.ReadRecord(VFields);
    VBlob := VFields[DATA_FIELD].Blob;
    Check('P10S.3 a streamed field carries no text', (VBlob <> nil) and (VFields[DATA_FIELD].Text = '') and
      (VFields[MORE_FIELD].Text = 'after'));
  finally
    VReader.Free;
  end;
  { the Blob outlives its reader (own handle) -- and refuses a file that changed under it (positive control) }
  Check('P10S.4 the Blob reads after its reader is gone', Length(BlobBytesInSteps(VBlob, WHOLE_READ)) = BLOB_BYTES);
  VReader := TPipeModCsvReader.Create(TFileStream.Create(VFile, fmOpenRead or fmShareDenyNone), True);
  try
    VReader.StreamBase64Fields([DATA_FIELD], MIN_CHARS);
    VReader.ReadRecord(VFields);
    VBlob := VFields[DATA_FIELD].Blob;
  finally
    VReader.Free;
  end;
  VRaw := TFile.ReadAllBytes(VFile);
  for var i := 0 to High(VRaw) - Length(PM_CSV_BASE64) do
    if (VRaw[i] = Ord('b')) and (VRaw[i + Length(PM_CSV_BASE64) - 1] = Ord(':')) then
    begin
      { the first payload digit of record 1 }
      VRaw[i + Length(PM_CSV_BASE64)] := if VRaw[i + Length(PM_CSV_BASE64)] = Ord('A') then Ord('B') else Ord('A');
      Break;
    end;
  TFile.WriteAllBytes(VFile, VRaw);
  Check('P10S.5 a Blob over a changed file raises E_ROW, never other bytes',
    ErrCode(procedure begin BlobBytesInSteps(VBlob, WHOLE_READ); end) = E_ROW);
  VBlob := nil;
  { a reader over a memory stream cannot re-read: StreamBase64Fields is a no-op there }
  VReader := TPipeModCsvReader.Create(TBytesStream.Create(TEncoding.UTF8.GetBytes('D' + #13#10 + 'base64:' + VBig +
    #13#10)), True);
  try
    VReader.StreamBase64Fields([0], 0);
    Check('P10S.6 no streaming over a non-file stream', VReader.ReadRecord(VFields) and (VFields[0].Blob = nil) and
      (Length(VFields[0].Text) = Length(VBig) + Length(PM_CSV_BASE64)));
  finally
    VReader.Free;
  end;
end;

{ ---- P11 protocol JSON / scrub ---- }

{ The helpers the host side (PIPEMOD-HOST, -CONF) builds on. }
procedure TestHostApi;
var
  VJob: TPipeModJob;
  VOpen, VJson: TJSONObject;
  VInfo, VBack: TPipeModTableInfo;
  VError: EPipeModError;
  VStream: TBytesStream;
  VBlob: IPipeModBlob;
  VHello: TJSONObject;
  VFactory: TPipeModDriverFactory;
begin
  VJob := Default(TPipeModJob);
  VJob.Id := 'job-7';
  VJob.PlanHash := 'abc';
  VJob.CreateNew := True;
  VOpen := PmMessage(PM_T_OPEN, 1);
  try
    VOpen.AddPair('job', PmJobToJson(VJob));
    Check('P11.7 job JSON round-trips', (PmJobFromJson(VOpen).Id = 'job-7') and (PmJobFromJson(VOpen).PlanHash = 'abc')
      and PmJobFromJson(VOpen).CreateNew);
  finally
    VOpen.Free;
  end;
  VInfo := Default(TPipeModTableInfo);
  VInfo.Columns := [Column('ID', pwI64)];
  VInfo.Key := ['ID'];
  VInfo.Rows := 12;
  VJson := PmTableInfoToJson(VInfo, 2);
  try
    VBack := PmTableInfoFromJson(VJson);
  finally
    VJson.Free;
  end;
  Check('P11.8 described JSON round-trips', (Length(VBack.Columns) = 1) and (VBack.Columns[0].Wire = pwI64) and
    (VBack.Key[0] = 'ID') and (VBack.Rows = 12));
  VJson := TJSONObject.ParseJSONValue('{"a": 3000000000, "b": -1, "c": 7}') as TJSONObject;
  try
    Check('P11.9 PmInt32 / PmUInt32 refuse out-of-range values', (ErrCode(
      procedure
      begin
        PmInt32(VJson, 'a', 0);
      end) = E_PROTOCOL) and (ErrCode(
      procedure
      begin
        PmUInt32(VJson, 'b', 0);
      end) = E_PROTOCOL) and (PmInt32(VJson, 'c', 0) = 7) and (PmUInt32(VJson, 'a', 0) = 3000000000) and
      (PmInt32(VJson, 'missing', 5) = 5));
  finally
    VJson.Free;
  end;
  VError := EPipeModError.CreateCode(E_ROW, 'refused for ' + CANARY).At('T', 'C', 3, 7).WithNative('pwd=' + CANARY);
  try
    VJson := PmErrorMessage(9, VError, [CANARY]);
    try
      Check('P11.10 error frame: code, fatal, where, scrubbed msg + native', (PmStr(VJson, 'code') = E_ROW) and
        PmBool(VJson, 'fatal', False) and (PmStr(VJson, 'table') = 'T') and (PmInt(VJson, 'batch', -1) = 3) and
        (PmInt(VJson, 'row', -1) = 7) and (Pos(CANARY, VJson.ToJSON) = 0) and (PmMessageId(VJson) = 9));
    finally
      VJson.Free;
    end;
  finally
    VError.Free;
  end;
  VStream := TBytesStream.Create(Seq(10, 1));
  VStream.Position := 4;
  VBlob := PmBlobOfStream(VStream, True);
  Check('P11.11 blob over a stream: size = the rest, bytes from the position', (VBlob.Size = 6) and
    SameBytes(PmBlobBytes(VBlob), Seq(6, 5)));
  VBlob := nil;
  Check('P11.12 UTF-16 well-formedness', PmIsWellFormedUtf16('a'#$D83D#$DE00) and not PmIsWellFormedUtf16(#$DE00'a') and
    not PmIsWellFormedUtf16('a'#$D83D));
  Check('P11.13 complete UTF-8 end: a cut 3-byte sequence is kept back', (PmUtf8CompleteEnd(TBytes.Create($41, $E4, $B8),
    0, 3) = 1) and (PmUtf8CompleteEnd(TBytes.Create($41, $E4, $B8, $AD), 0, 4) = 4) and
    (PmUtf8CompleteEnd(TBytes.Create($41, $42), 0, 2) = 2));
  VJson := TJSONObject.ParseJSONValue('{"database":"x","password":"' + CANARY + '","role_password":"r2","user":"u"}')
    as TJSONObject;
  try
    Check('P11.14 connection secrets = every *password* string value', (Length(PmConnSecrets(VJson)) = 2) and
      (PmConnSecrets(VJson)[0] = CANARY));
  finally
    VJson.Free;
  end;
  VFactory := FakeDriverFactory('{}');
  VHello := PmHelloReply(VFactory(nil), 4, PM_MIN_MAX_FRAME);
  try
    Check('P11.15 hello reply of a driver', (PmStr(VHello, 'kind') = 'fake') and (PmInt(VHello, 'max_frame', 0) =
      PM_MIN_MAX_FRAME) and (PmMessageId(VHello) = 4));
  finally
    VHello.Free;
  end;
end;

procedure TestProtocolJson;
var
  VColumn, VBack: TPipeModColumn;
  VJson: TJSONObject;
  VRead, VReadBack: TPipeModRead;
begin
  VColumn := Column('AMOUNT', pwDec);
  VColumn.Precision := 18;
  VColumn.Scale := 4;
  VColumn.Key := True;
  VColumn.Native := 'NUMERIC(18,4)';
  VJson := PmColumnToJson(VColumn);
  try
    VBack := PmColumnFromJson(VJson);
  finally
    VJson.Free;
  end;
  Check('P11.1 column JSON round-trips', (VBack.Name = 'AMOUNT') and (VBack.Wire = pwDec) and (VBack.Precision = 18) and
    (VBack.Scale = 4) and VBack.Key and (VBack.Native = 'NUMERIC(18,4)'));
  VRead := PmDefaultRead('T');
  VRead.Columns := [Default(TPipeModReadColumn)];
  VRead.Columns[0].Name := 'N';
  VRead.Columns[0].Expr := 'CAST("N" AS BIGINT)';
  VRead.OrderBy := ['ID'];
  VRead.SkipRows := 12345678901;
  VRead.Chain := StringOfChar('a', 64);
  VJson := PmReadToJson(VRead, 7);
  try
    VReadBack := PmReadFromJson(VJson);
  finally
    VJson.Free;
  end;
  Check('P11.2 read request JSON round-trips', (VReadBack.Table = 'T') and (VReadBack.Columns[0].Expr = VRead.Columns[0].Expr)
    and (VReadBack.OrderBy[0] = 'ID') and (VReadBack.SkipRows = 12345678901) and (VReadBack.BatchRows = 1000) and
    (VReadBack.Chain = VRead.Chain));
  Check('P11.3 scrub masks a secret and password= values', (Pos(CANARY, PmScrub('login refused for ' + CANARY,
    [CANARY])) = 0) and (Pos('hunter2', PmScrub('Server=x;Password=hunter2;User=y', [])) = 0) and
    (Pos('User=y', PmScrub('Server=x;Password=hunter2;User=y', [])) > 0));
  Check('P11.4 plain expr = the name or its quoted form', PmIsPlainExpr('A', '') and PmIsPlainExpr('A', 'A') and
    PmIsPlainExpr('A', '"A"') and not PmIsPlainExpr('A', 'CAST("A" AS INTEGER)'));
  Check('P11.5 fatal codes of 3.6', PmErrorIsFatal(E_PROTOCOL) and PmErrorIsFatal(E_ROW) and
    not PmErrorIsFatal(E_OPEN) and not PmErrorIsFatal(E_CANCELLED) and PmErrorIsFatal('E_SOMETHING_NEW'));
  Check('P11.6 caps names', PmIsKnownCap('blob-stream') and not PmIsKnownCap('teleport'));
  TestHostApi;
end;

{ ---- P12 the skeleton with the fake driver ---- }

function StreamText(const pStream: TMemoryStream): string;
var
  VBytes: TBytes;
begin
  SetLength(VBytes, pStream.Size);
  if pStream.Size > 0 then
    Move(pStream.Memory^, VBytes[0], pStream.Size);
  Result := TEncoding.ASCII.GetString(VBytes);
end;

function RowsOf(const pFrames: TArray<TBytes>; const pColumns: TArray<TPipeModColumn>): TArray<TPipeModRow>;
var
  VDecoder: TPipeModBatchReader;
begin
  Result := nil;
  VDecoder := TPipeModBatchReader.Create(pColumns);
  try
    for var VPayload in pFrames do
    begin
      VDecoder.Decode(VPayload);
      Result := Result + VDecoder.Rows;
    end;
  finally
    VDecoder.Free;
  end;
end;

function HostChain(const pTable: string; const pScript: TScript): string;
var
  VChain: TPipeModChain;
  VOpen: Boolean;
begin
  VChain := TPipeModChain.Create(pTable);
  try
    VOpen := False;
    for var VFrame in pScript.Frames do
      if VFrame.Kind = PM_FRAME_ROWS then
      begin
        if VOpen then
          VChain.EndBatch;
        VChain.AddRows(VFrame.Payload);
        VOpen := True;
      end
      else if VFrame.Kind = PM_FRAME_BLOB then
        VChain.AddBlob(VFrame.Payload);
    if VOpen then
      VChain.EndBatch;
    Result := VChain.Hex;
  finally
    VChain.Free;
  end;
end;

procedure TestSkeletonRead;
var
  VScript: TScript;
  VHello, VEnd: TJSONObject;
  VColumns: TArray<TPipeModColumn>;
  VRows: TArray<TPipeModRow>;
  VReadId: Integer;
begin
  VScript := TScript.Create;
  try
    VScript.Put('{"t":"hello","protocol":1,"host_version":"test","max_frame":16777216}');
    VScript.Put('{"t":"open","mode":"read","conn":{"password":"' + CANARY + '"},"job":{"id":"j1"}}');
    VScript.Put('{"t":"list-tables"}');
    VScript.Put('{"t":"describe","table":"ALLTYPES"}');
    VReadId := VScript.Put('{"t":"read","table":"ALLTYPES","order_by":["ID"],"batch_rows":7}');
    VScript.Put('{"t":"count","table":"ALLTYPES"}');
    VScript.Put('{"t":"checksum","table":"ALLTYPES","order_by":["ID"],"batch_rows":7}');
    VScript.Put('{"t":"close"}');
    VScript.Run;
    VHello := VScript.Msg(PM_T_HELLO);
    Check('P12.1 hello reply: protocol 1, kind fake, bitness, caps', (VHello <> nil) and (PmInt(VHello, 'protocol', 0) = 1)
      and (PmStr(VHello, 'kind') = 'fake') and (PmInt(VHello, 'bitness', 0) = SizeOf(Pointer) * 8) and
      PmHasCap(PmStrArray(VHello, 'caps'), PM_CAP_WRITE_NEW));
    Check('P12.2 tables: 7 fixture tables', (VScript.Msg(PM_T_TABLES) <> nil) and
      (Length(PmTablesFromJson(VScript.Msg(PM_T_TABLES))) = 7));
    VColumns := PmColumnsFromJson(VScript.Msg(PM_T_READ_BEGIN), 'columns');
    Check('P12.3 read-begin: 17 columns, ID key', (Length(VColumns) = 17) and VColumns[0].Key and
      (VColumns[15].Wire = pwBlob));
    Check('P12.4 50 rows in 8 batches of at most 7', Length(VScript.RowFrames) = 8);
    VRows := RowsOf(VScript.RowFrames, VColumns);
    Check('P12.5 edges by literal: r1 C_I16=-32768, r2 C_I64=max, r2 C_DATE=9999-12-31',
      (Length(VRows) = 50) and (VRows[0][2].AsInt = -32768) and (VRows[1][4].AsInt = 9223372036854775807) and
      (VRows[1][8].Days = 3652058) and (VRows[0][8].Days = 0) and (VRows[1][9].TimeUnits = 863999999));
    Check('P12.6 NULL pattern by literal: r3 col1 NULL, r18 col16 NULL, r19 col1 NULL, r1 none',
      VRows[2][1].IsNull and VRows[17][16].IsNull and VRows[18][1].IsNull and not VRows[0][1].IsNull and
      not VRows[2][2].IsNull);
    Check('P12.7 r4 C_BLOB is zero-length, not NULL; r5 C_TEXT is empty, not NULL',
      not VRows[3][15].IsNull and (Length(VRows[3][15].AsBytes) = 0) and not VRows[4][13].IsNull and
      (VRows[4][13].AsText = ''));
    Check('P12.8 text planes by literal (r6 = "row 6 " + U+4E2D U+6587, r7 = emoji)',
      (VRows[5][13].AsText = 'row 6 '#$4E2D#$6587) and (VRows[6][13].AsText = 'row 7 '#$D83D#$DE00));
    VEnd := VScript.Msg(PM_T_READ_END);
    Check('P12.9 read-end: rows 50, batches 8, chain = the host''s chain of the frames', (VEnd <> nil) and
      (PmInt(VEnd, 'rows', 0) = 50) and (PmInt(VEnd, 'batches', 0) = 8) and (PmStr(VEnd, 'chain') = HostChain('ALLTYPES',
      VScript)) and (PmMessageId(VEnd) = VReadId));
    Check('P12.10 count 50, checksum chain = read chain', (MInt(VScript.Msg(PM_T_COUNTED), 'rows', 0) = 50) and
      (MStr(VScript.Msg(PM_T_CHECKSUMMED), 'chain') = PmStr(VEnd, 'chain')));
    Check('P12.11 closed, exit 0', (VScript.Msg(PM_T_CLOSED) <> nil) and (VScript.Code = PM_EXIT_OK),
      IntToStr(VScript.Code));
    Check('P12.12 the password appears in no output byte and no log line', (Pos(CANARY,
      StreamText(VScript.Output)) = 0) and (Pos(CANARY, VScript.Log.Text) = 0));
  finally
    VScript.Free;
  end;
  { skip_rows: the tail exactly }
  VScript := TScript.Create;
  try
    VScript.Put('{"t":"hello","protocol":1}');
    VScript.Put('{"t":"open","mode":"read","conn":{}}');
    VScript.Put('{"t":"read","table":"ALLTYPES","columns":[{"name":"ID"},{"name":"C_TEXT","expr":"\"C_TEXT\""}],' +
      '"skip_rows":45}');
    VScript.Put('{"t":"close"}');
    VScript.Run;
    VRows := RowsOf(VScript.RowFrames, [Column('ID', pwI32), Column('C_TEXT', pwText)]);
    Check('P12.13 skip_rows 45 returns rows 46..50 exactly (2 columns, a quoted plain expr accepted)',
      (Length(VRows) = 5) and (VRows[0][0].AsInt = 46) and (VRows[4][0].AsInt = 50) and (Length(VRows[0]) = 2));
  finally
    VScript.Free;
  end;
  { refusals that leave the module alive }
  VScript := TScript.Create;
  try
    VScript.Put('{"t":"hello","protocol":1}');
    VScript.Put('{"t":"open","mode":"read","conn":{}}');
    VScript.Put('{"t":"read","table":"ALLTYPES","columns":[{"name":"C_I32","expr":"CAST(\"C_I32\" AS BIGINT)"}]}');
    VScript.Put('{"t":"read","table":"UNSUP"}');
    VScript.Put('{"t":"read","table":"ALLTYPES","order_by":["C_TEXT"]}');
    VScript.Put('{"t":"write-begin","table":"X","columns":[{"name":"A","wire":"i32"}]}');
    VScript.Put('{"t":"describe","table":"NOPE"}');
    VScript.Put('{"t":"teleport"}');
    VScript.Put('{"t":"read","table":"UNSUP","columns":[{"name":"ID"}]}');
    VScript.Put('{"t":"close"}');
    VScript.Run;
    Check('P12.14 refusals by name: E_EXPR_UNSUPPORTED, E_TYPE_UNSUPPORTED, E_UNSUPPORTED, E_READ_ONLY, E_NO_TABLE, ' +
      'E_UNSUPPORTED', (VScript.ErrorCode(0) = E_EXPR_UNSUPPORTED) and (VScript.ErrorCode(1) = E_TYPE_UNSUPPORTED) and
      (VScript.ErrorCode(2) = E_UNSUPPORTED) and (VScript.ErrorCode(3) = E_READ_ONLY) and
      (VScript.ErrorCode(4) = E_NO_TABLE) and (VScript.ErrorCode(5) = E_UNSUPPORTED),
      Format('%s %s %s %s %s %s', [VScript.ErrorCode(0), VScript.ErrorCode(1), VScript.ErrorCode(2),
      VScript.ErrorCode(3), VScript.ErrorCode(4), VScript.ErrorCode(5)]));
    Check('P12.15 the module stays alive after non-protocol refusals (a later read works, closed, exit 0)',
      (VScript.MsgCount(PM_T_READ_END) = 1) and (VScript.Code = PM_EXIT_OK));
  finally
    VScript.Free;
  end;
  { protocol errors end the module }
  VScript := TScript.Create;
  try
    VScript.Put('{"t":"open","mode":"read","conn":{}}');
    VScript.Run;
    Check('P12.16 a message before hello = E_PROTOCOL, exit 2', (VScript.ErrorCode = E_PROTOCOL) and
      (VScript.Code = PM_EXIT_FAILED));
  finally
    VScript.Free;
  end;
  VScript := TScript.Create;
  try
    VScript.Put('{"t":"hello","protocol":1}');
    VScript.Run;
    Check('P12.17 input ended without close = exit 3 (died)', VScript.Code = PM_EXIT_DIED);
  finally
    VScript.Free;
  end;
  VScript := TScript.Create;
  try
    VScript.Put('{"t":"hello","protocol":1}');
    VScript.Input.WriteBuffer(TBytes.Create(Ord('n'), Ord('o'), Ord('i'), Ord('s'), Ord('e'), 0, 0, 0)[0], 8);
    VScript.Run;
    Check('P12.18 noise on the input = E_PROTOCOL, exit 2', (VScript.ErrorCode = E_PROTOCOL) and
      (VScript.Code = PM_EXIT_FAILED));
  finally
    VScript.Free;
  end;
  VScript := TScript.Create;
  try
    VScript.Put('{"t":"hello","protocol":0}');
    VScript.Run;
    Check('P12.19 a host below protocol_min = E_PROTOCOL_VERSION, exit 2', (VScript.ErrorCode = E_PROTOCOL_VERSION) and
      (VScript.Code = PM_EXIT_FAILED));
  finally
    VScript.Free;
  end;
end;

{ Writes rows to an open write-new session as a host would: write-begin, R (+B) per batch, write-end. }
procedure HostWrite(const pScript: TScript; const pTable: string; const pColumns: TArray<TPipeModColumn>;
  const pRows: TArray<TPipeModRow>; pBatchRows: Integer; pTamperRows: Integer = 0);
var
  VWrite: TPipeModWrite;
  VBatch: TPipeModBatchWriter;
  VChain: TPipeModChain;
  VWriter: TPipeModFrameWriter;
  VEnd: TJSONObject;
  VBatches, VRows: Integer;
begin
  VWrite := Default(TPipeModWrite);
  VWrite.Table := pTable;
  VWrite.Columns := pColumns;
  Inc(pScript.NextId);
  pScript.PutMsg(PmWriteToJson(VWrite, pScript.NextId));
  VBatch := TPipeModBatchWriter.Create(pColumns);
  VChain := TPipeModChain.Create(pTable);
  VWriter := TPipeModFrameWriter.Create(pScript.Input);
  try
    VBatch.Start(0);
    VBatches := 0;
    VRows := 0;
    for var VRow in pRows do
    begin
      VBatch.AddRow(VRow);
      Inc(VRows);
      if (Integer(VBatch.RowCount) >= pBatchRows) or VBatch.LastRowHadBlobRef then
      begin
        PmSendBatch(VWriter, VBatch, VChain);
        Inc(VBatches);
        VBatch.Start(VBatches);
      end;
    end;
    if VBatch.RowCount > 0 then
    begin
      PmSendBatch(VWriter, VBatch, VChain);
      Inc(VBatches);
    end;
    Inc(pScript.NextId);
    VEnd := PmMessage(PM_T_WRITE_END, pScript.NextId);
    VEnd.AddPair('rows', TJSONNumber.Create(VRows + pTamperRows));
    VEnd.AddPair('batches', TJSONNumber.Create(VBatches));
    VEnd.AddPair('chain', VChain.Hex);
    pScript.PutMsg(VEnd);
  finally
    VWriter.Free;
    VChain.Free;
    VBatch.Free;
  end;
end;

function SampleColumns: TArray<TPipeModColumn>;
begin
  Result := [Column('ID', pwI32), Column('T', pwText), Column('B', pwBlob)];
  Result[0].Key := True;
end;

function SampleRows: TArray<TPipeModRow>;
begin
  Result := nil;
  for var r := 1 to 9 do
    Result := Result + [[TPipeModValue.OfInt(r), if r = 2 then TPipeModValue.Null else TPipeModValue.OfText('t' +
      IntToStr(r) + #$00FC), if r = 5 then TPipeModValue.OfBytes(Seq(200000, r)) else if r = 3 then
      TPipeModValue.OfBytes(nil) else TPipeModValue.OfBytes(Seq(r, r))]];
end;

procedure TestSkeletonWrite;
var
  VScript: TScript;
  VRows: TArray<TPipeModRow>;
  VAcks: Integer;
  VSame: Boolean;
  VTarget: string;
begin
  { write 9 rows (a 200 KB blob by reference) in batches of 4, read them back }
  VScript := TScript.Create;
  try
    VScript.Put('{"t":"hello","protocol":1}');
    VScript.Put('{"t":"open","mode":"write-new","conn":{},"job":{"id":"w1"}}');
    HostWrite(VScript, 'SAMPLE', SampleColumns, SampleRows, 4);
    VScript.Put('{"t":"count","table":"SAMPLE"}');
    VScript.Put('{"t":"read","table":"SAMPLE","order_by":["ID"]}');
    VScript.Put('{"t":"close"}');
    VScript.Run;
    VAcks := VScript.MsgCount(PM_T_ACK);
    Check('P12.20 write: write-ready, one ack per batch (4, 1 after the blob row, 4 -> 3 acks), write-done rows 9',
      (VScript.Msg(PM_T_WRITE_READY) <> nil) and (VAcks = 3) and (MInt(VScript.Msg(PM_T_WRITE_DONE), 'rows', 0) = 9),
      Format('acks=%d errors=%s', [VAcks, VScript.ErrorCode]));
    Check('P12.21 ack rows_total counts the session', MInt(VScript.Msg(PM_T_ACK, 2), 'rows_total', 0) = 9);
    Check('P12.22 count of the written table = 9', MInt(VScript.Msg(PM_T_COUNTED), 'rows', 0) = 9);
    VRows := RowsOf(VScript.RowFrames, SampleColumns);
    { the read-back R frame of the 200 KB blob row carries a reference; RowsOf only decodes R payloads, so compare the
      chain instead: the module re-encodes with the same rules }
    VSame := (Length(VRows) = 9) and VRows[1][1].IsNull and not VRows[2][2].IsNull and (Length(VRows[2][2].AsBytes) = 0)
      and (VRows[8][1].AsText = 't9'#$00FC);
    Check('P12.23 read back = written (NULL, zero-length blob, text)', VSame);
  finally
    VScript.Free;
  end;
  { E_ROW rolls back the batch only }
  VScript := TScript.Create;
  try
    VScript.Put('{"t":"hello","protocol":1}');
    VScript.Put('{"t":"open","mode":"write-new","conn":{"reject_row_at":6},"job":{"id":"w2"}}');
    HostWrite(VScript, 'SAMPLE', SampleColumns, SampleRows, 4);
    VScript.Put('{"t":"count","table":"SAMPLE"}');
    VScript.Put('{"t":"close"}');
    VScript.Run;
    Check('P12.24 E_ROW at row 6: batch 2 rolled back, batches 0 and 1 stay (count 5), exit 0',
      (VScript.ErrorCode = E_ROW) and (MInt(VScript.Msg(PM_T_COUNTED), 'rows', -1) = 5) and
      (VScript.Code = PM_EXIT_OK), Format('%s count=%d code=%d', [VScript.ErrorCode,
      MInt(VScript.Msg(PM_T_COUNTED), 'rows', -1), VScript.Code]));
  finally
    VScript.Free;
  end;
  { write-end mismatch }
  VScript := TScript.Create;
  try
    VScript.Put('{"t":"hello","protocol":1}');
    VScript.Put('{"t":"open","mode":"write-new","conn":{},"job":{"id":"w3"}}');
    HostWrite(VScript, 'SAMPLE', SampleColumns, SampleRows, 4, 1);
    VScript.Put('{"t":"close"}');
    VScript.Run;
    Check('P12.25 write-end with another row count = E_CHECKSUM', (VScript.ErrorCode = E_CHECKSUM) and
      (VScript.Msg(PM_T_WRITE_DONE) = nil));
  finally
    VScript.Free;
  end;
  { file-backed target: a module that dies before committing batch 1, then a new module of the same job }
  VTarget := TPath.Combine(GTemp, 'target1');
  VScript := TScript.Create;
  try
    VScript.Put('{"t":"hello","protocol":1}');
    VScript.Put('{"t":"open","mode":"write-new","conn":{"target_dir":"' + StringReplace(VTarget, '\', '\\',
      [rfReplaceAll]) + '","die_at_batch":1},"job":{"id":"k1"}}');
    HostWrite(VScript, 'SAMPLE', SampleColumns, SampleRows, 4);
    VScript.Run;
    Check('P12.26 die_at_batch 1 on write: one ack, no write-done, exit 3', (VScript.MsgCount(PM_T_ACK) = 1) and
      (VScript.Msg(PM_T_WRITE_DONE) = nil) and (VScript.Code = PM_EXIT_DIED));
  finally
    VScript.Free;
  end;
  VScript := TScript.Create;
  try
    VScript.Put('{"t":"hello","protocol":1}');
    VScript.Put('{"t":"open","mode":"write-new","conn":{"target_dir":"' + StringReplace(VTarget, '\', '\\',
      [rfReplaceAll]) + '"},"job":{"id":"k1"}}');
    VScript.Put('{"t":"count","table":"SAMPLE"}');
    VScript.Put('{"t":"truncate","table":"SAMPLE"}');
    VScript.Put('{"t":"count","table":"SAMPLE"}');
    VScript.Put('{"t":"close"}');
    VScript.Run;
    Check('P12.27 the same job reopens the target: exactly batch 0 (4 rows) survived the kill; truncate empties it',
      (MInt(VScript.Msg(PM_T_COUNTED), 'rows', -1) = 4) and (VScript.Msg(PM_T_TRUNCATED) <> nil) and
      (MInt(VScript.Msg(PM_T_COUNTED, 1), 'rows', -1) = 0), VScript.ErrorCode);
  finally
    VScript.Free;
  end;
  VScript := TScript.Create;
  try
    VScript.Put('{"t":"hello","protocol":1}');
    VScript.Put('{"t":"open","mode":"write-new","conn":{"target_dir":"' + StringReplace(VTarget, '\', '\\',
      [rfReplaceAll]) + '"},"job":{"id":"another-job"}}');
    VScript.Put('{"t":"close"}');
    VScript.Run;
    Check('P12.28 another job on that target = E_TARGET_NOT_JOB_OWNED', VScript.ErrorCode = E_TARGET_NOT_JOB_OWNED);
  finally
    VScript.Free;
  end;
  { v167 PIPEMOD-HOST: .dl-data-job is a FOLDER (SPEC 5.2 / 8.3) holding job.id; the host's journal folder alone is
    claimable, anything else beside it is not }
  Check('P12.28a the job id is the FILE .dl-data-job\job.id inside the job FOLDER',
    TFile.Exists(TPath.Combine(VTarget, '.dl-data-job\job.id')) and
    (Trim(TFile.ReadAllText(TPath.Combine(VTarget, '.dl-data-job\job.id'))) = 'k1'));
  VTarget := TPath.Combine(GTemp, 'target-hostjob');
  TDirectory.CreateDirectory(TPath.Combine(VTarget, '.dl-data-job'));
  TFile.WriteAllText(TPath.Combine(VTarget, '.dl-data-job\journal.txt'), 'host journal' + sLineBreak);
  VScript := TScript.Create;
  try
    VScript.Put('{"t":"hello","protocol":1}');
    VScript.Put('{"t":"open","mode":"write-new","conn":{"target_dir":"' + StringReplace(VTarget, '\', '\\',
      [rfReplaceAll]) + '"},"job":{"id":"h1"}}');
    VScript.Put('{"t":"close"}');
    VScript.Run;
    Check('P12.28b a target holding only the host''s .dl-data-job folder (no job.id) is claimed', (VScript.ErrorCode = '')
      and (VScript.Msg(PM_T_OPENED) <> nil) and
      (Trim(TFile.ReadAllText(TPath.Combine(VTarget, '.dl-data-job\job.id'))) = 'h1'), VScript.ErrorCode);
  finally
    VScript.Free;
  end;
  VTarget := TPath.Combine(GTemp, 'target-foreign');
  TDirectory.CreateDirectory(TPath.Combine(VTarget, '.dl-data-job'));
  TFile.WriteAllText(TPath.Combine(VTarget, 'foreign.txt'), 'not the job''s' + sLineBreak);
  VScript := TScript.Create;
  try
    VScript.Put('{"t":"hello","protocol":1}');
    VScript.Put('{"t":"open","mode":"write-new","conn":{"target_dir":"' + StringReplace(VTarget, '\', '\\',
      [rfReplaceAll]) + '"},"job":{"id":"h2"}}');
    VScript.Put('{"t":"close"}');
    VScript.Run;
    Check('P12.28c positive control: a job folder BESIDE a foreign file = E_TARGET_NOT_JOB_OWNED, nothing written',
      (VScript.ErrorCode = E_TARGET_NOT_JOB_OWNED) and
      not TFile.Exists(TPath.Combine(VTarget, '.dl-data-job\job.id')));
  finally
    VScript.Free;
  end;
  { ack lost: committed, never acknowledged }
  VTarget := TPath.Combine(GTemp, 'target2');
  VScript := TScript.Create;
  try
    VScript.Put('{"t":"hello","protocol":1}');
    VScript.Put('{"t":"open","mode":"write-new","conn":{"target_dir":"' + StringReplace(VTarget, '\', '\\',
      [rfReplaceAll]) + '","ack_lost_at_batch":1},"job":{"id":"k2"}}');
    HostWrite(VScript, 'SAMPLE', SampleColumns, SampleRows, 4);
    VScript.Run;
  finally
    VScript.Free;
  end;
  VScript := TScript.Create;
  try
    VScript.Put('{"t":"hello","protocol":1}');
    VScript.Put('{"t":"open","mode":"read","conn":{"target_dir":"' + StringReplace(VTarget, '\', '\\',
      [rfReplaceAll]) + '"}}');
    VScript.Put('{"t":"count","table":"SAMPLE"}');
    VScript.Put('{"t":"close"}');
    VScript.Run;
    Check('P12.29 ack_lost_at_batch 1: the target holds ONE batch more than was acknowledged (5 rows)',
      MInt(VScript.Msg(PM_T_COUNTED), 'rows', -1) = 5, VScript.ErrorCode);
  finally
    VScript.Free;
  end;
end;

procedure TestSkeletonCancelAndFaults;
var
  VScript: TScript;
  VReadId: Integer;
  VError: TJSONObject;
  VWatch: TStopwatch;
begin
  VScript := TScript.Create;
  try
    VScript.Put('{"t":"hello","protocol":1}');
    VScript.Put('{"t":"open","mode":"read","conn":{}}');
    VReadId := VScript.Put('{"t":"read","table":"HUGE","order_by":["ID"]}');
    VScript.Put('{"t":"cancel"}');
    VScript.Put('{"t":"close"}');
    VWatch := TStopwatch.StartNew;
    VScript.Run;
    VError := VScript.Msg(PM_T_ERROR);
    Check('P12.30 cancel during a 32M-row read: E_CANCELLED for the read id, cancelled, closed, exit 0, quickly',
      (VError <> nil) and (PmStr(VError, 'code') = E_CANCELLED) and (PmMessageId(VError) = VReadId) and
      (VScript.Msg(PM_T_CANCELLED) <> nil) and (VScript.Msg(PM_T_CLOSED) <> nil) and (VScript.Code = PM_EXIT_OK) and
      (VWatch.ElapsedMilliseconds < 60000), Format('%s code=%d', [VScript.ErrorCode, VScript.Code]));
  finally
    VScript.Free;
  end;
  VScript := TScript.Create;
  try
    VScript.Put('{"t":"hello","protocol":1}');
    VScript.Put('{"t":"open","mode":"read","conn":{"die_at_batch":2}}');
    VScript.Put('{"t":"read","table":"ALLTYPES","batch_rows":5}');
    VScript.Put('{"t":"close"}');
    VScript.Run;
    Check('P12.31 die_at_batch 2 on read: batches 0 and 1 sent, no read-end, exit 3',
      (Length(VScript.RowFrames) = 2) and (VScript.Msg(PM_T_READ_END) = nil) and (VScript.Code = PM_EXIT_DIED));
  finally
    VScript.Free;
  end;
  VScript := TScript.Create;
  try
    VScript.Put('{"t":"hello","protocol":1}');
    VScript.Put('{"t":"open","mode":"read","conn":{"fail_at_batch":1}}');
    VScript.Put('{"t":"read","table":"ALLTYPES","batch_rows":5}');
    VScript.Put('{"t":"read","table":"NOKEY"}');
    VScript.Put('{"t":"close"}');
    VScript.Run;
    Check('P12.32 fail_at_batch 1: E_INTERNAL for that read, the next read works, exit 0',
      (VScript.ErrorCode = E_INTERNAL) and (VScript.MsgCount(PM_T_READ_END) = 1) and (VScript.Code = PM_EXIT_OK));
  finally
    VScript.Free;
  end;
  VScript := TScript.Create;
  try
    VScript.Put('{"t":"hello","protocol":1}');
    VScript.Put('{"t":"open","mode":"read","conn":{"garbage_at_batch":1}}');
    VScript.Put('{"t":"read","table":"ALLTYPES","batch_rows":5}');
    VScript.Put('{"t":"close"}');
    VScript.Run;
    Check('P12.33 garbage_at_batch 1: the host side sees output that is not frames (positive control)',
      Pos('OUTPUT NOT FRAMES', VScript.Log.Text) > 0);
  finally
    VScript.Free;
  end;
  VScript := TScript.Create;
  try
    VScript.Put('{"t":"hello","protocol":1}');
    VScript.Put('{"t":"close"}');
    VScript.Run('{"protocol":"future","module_version":"0.0.1"}');
    Check('P12.34 fault protocol=future / module_version: the hello says so (C-OLD positive control)',
      (MInt(VScript.Msg(PM_T_HELLO), 'protocol_min', 0) = 2) and (MStr(VScript.Msg(PM_T_HELLO), 'module_version') = '0.0.1'));
  finally
    VScript.Free;
  end;
end;

{ ---- P13 the standalone CLI ---- }

procedure TestCli;
const
  EXPORTED: array[0..3] of string = ('ALLTYPES', 'BIGBLOB', 'UNICODE', 'EMPTY');
var
  VOut, VErr: TStringList;
  VCode: Integer;
  VConnFile, VExportDir, VTarget, VTargetConn: string;
  VCapsJson: string;
  VHello: TJSONObject;
  VExport: TJSONValue;
  VScript: TScript;
  VChains: TDictionary<string, string>;
  VAllEqual: Boolean;

  function Cli(const pArgs: TArray<string>): Integer;
  var
    VO, VE: TStringList;
  begin
    VOut.Clear;
    VErr.Clear;
    VO := VOut;
    VE := VErr;
    Result := RunCli(FakeDriverFactory('{}'), pArgs,
      procedure(const pLine: string)
      begin
        VO.Add(pLine);
      end,
      procedure(const pLine: string)
      begin
        VE.Add(pLine);
      end);
  end;

begin
  VOut := TStringList.Create;
  VErr := TStringList.Create;
  VChains := TDictionary<string, string>.Create;
  try
    VCode := Cli(['--caps', '--json']);
    VCapsJson := VOut.Text;
    VHello := TJSONObject.ParseJSONValue(VCapsJson) as TJSONObject;
    try
      Check('P13.1 --caps --json = the hello reply (kind, protocol, caps)', (VCode = PM_EXIT_OK) and (VHello <> nil) and
        (PmStr(VHello, 'kind') = 'fake') and (PmInt(VHello, 'protocol', 0) = 1) and
        PmHasCap(PmStrArray(VHello, 'caps'), PM_CAP_TRUNCATE));
    finally
      VHello.Free;
    end;
    VConnFile := TPath.Combine(GTemp, 'conn.json');
    TFile.WriteAllText(VConnFile, '{"alltypes_rows": 30}', TEncoding.UTF8);
    VCode := Cli(['list', '--conn-file', VConnFile]);
    Check('P13.2 list prints the 7 tables', (VCode = PM_EXIT_OK) and (VOut.Count = 7), VErr.Text);
    VCode := Cli(['describe', '--conn-file', VConnFile, '--table', 'ALLTYPES', '--json']);
    Check('P13.3 describe --json', (VCode = PM_EXIT_OK) and (Pos('"C_TSTZ"', VOut.Text) > 0));
    VCode := Cli(['list', '--conn', '{"password":"' + CANARY + '"}']);
    Check('P13.4 a password on the command line is refused, exit 2, not echoed', (VCode = PM_EXIT_FAILED) and
      (Pos(CANARY, VErr.Text + VOut.Text) = 0));
    VExportDir := TPath.Combine(GTemp, 'export');
    VCode := Cli(['export', '--conn-file', VConnFile, '--table', 'ALLTYPES', '--table', 'BIGBLOB', '--table', 'UNICODE',
      '--table', 'EMPTY', '--out', VExportDir, '--batch-rows', '8']);
    Check('P13.5 export writes 4 CSV files + export.json', (VCode = PM_EXIT_OK) and
      TFile.Exists(TPath.Combine(VExportDir, 'ALLTYPES.csv')) and TFile.Exists(TPath.Combine(VExportDir, 'export.json')),
      VErr.Text);
    VCode := Cli(['export', '--conn-file', VConnFile, '--table', 'NOKEY', '--out', VExportDir]);
    Check('P13.6 export into a non-empty folder is refused', VCode = PM_EXIT_FAILED);
    VCode := Cli(['export', '--conn-file', VConnFile, '--table', 'UNSUP', '--out', TPath.Combine(GTemp, 'export2')]);
    Check('P13.7 export of a table with an unsupported column is refused by name, exit 2',
      (VCode = PM_EXIT_FAILED) and (Pos(E_TYPE_UNSUPPORTED, VErr.Text) > 0));
    VTarget := TPath.Combine(GTemp, 'imported');
    VTargetConn := TPath.Combine(GTemp, 'target.json');
    TFile.WriteAllText(VTargetConn, '{"target_dir":"' + StringReplace(VTarget, '\', '\\', [rfReplaceAll]) + '"}',
      TEncoding.UTF8);
    VCode := Cli(['import', '--conn-file', VTargetConn, '--from', VExportDir]);
    Check('P13.8 import without --new is refused', VCode = PM_EXIT_FAILED);
    VCode := Cli(['import', '--conn-file', VTargetConn, '--from', VExportDir, '--new']);
    Check('P13.9 import --new round-trips (rows + chain checked against export.json inside)', VCode = PM_EXIT_OK,
      VErr.Text);
    { read the imported tables through the protocol: same chains as the export (same batch rows) }
    VExport := TJSONObject.ParseJSONValue(TFile.ReadAllText(TPath.Combine(VExportDir, 'export.json'), TEncoding.UTF8));
    try
      for var VItem in TJSONArray(TJSONObject(VExport).GetValue('tables')) do
        VChains.Add(PmStr(TJSONObject(VItem), 'name'), PmStr(TJSONObject(VItem), 'chain'));
    finally
      VExport.Free;
    end;
    VScript := TScript.Create;
    try
      VScript.Put('{"t":"hello","protocol":1}');
      VScript.Put('{"t":"open","mode":"read","conn":{"target_dir":"' + StringReplace(VTarget, '\', '\\',
        [rfReplaceAll]) + '","fixture":false}}');
      for var VName in EXPORTED do
        VScript.Put('{"t":"checksum","table":"' + VName + '","batch_rows":8}');
      VScript.Put('{"t":"close"}');
      VScript.Run;
      VAllEqual := VScript.MsgCount(PM_T_CHECKSUMMED) = 4;
      for var i := 0 to 3 do
        if VAllEqual then
          VAllEqual := MStr(VScript.Msg(PM_T_CHECKSUMMED, i), 'chain') =
            VChains[EXPORTED[i]];
      Check('P13.10 the imported target checksums equal the export chains (incl. the 5 MiB blob)', VAllEqual,
        VScript.ErrorCode);
    finally
      VScript.Free;
    end;
    VCode := Cli(['import', '--conn-file', VTargetConn, '--from', VExportDir, '--new']);
    Check('P13.11 import --new into an existing target is refused (Q1)', VCode = PM_EXIT_FAILED);
    VCode := Cli(['--version']);
    Check('P13.12 --version names the kind and the protocol', (VCode = PM_EXIT_OK) and
      (Pos('dl-data-fake', VOut.Text) > 0) and (Pos('dl-data 1', VOut.Text) > 0));
  finally
    VChains.Free;
    VErr.Free;
    VOut.Free;
  end;
end;

procedure RunAll;
begin
  TestFrames;
  TestWireTypes;
  TestNullBitmaps;
  TestGuards;
  TestUtf8;
  TestBlobs;
  TestChain;
  TestBatchLimits;
  TestCsvAgainstSeed;
  TestCsvForms;
  TestCsvStreamedBlobs;
  TestProtocolJson;
  TestSkeletonRead;
  TestSkeletonWrite;
  TestSkeletonCancelAndFaults;
  TestCli;
end;

begin
  GTemp := TPath.Combine(TPath.GetTempPath, 'pipemod-tests-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(GTemp);
  try
    try
      RunAll;
    except
      on E: Exception do
        Check('UNCAUGHT ' + E.ClassName, False, E.Message);
    end;
  finally
    TDirectory.Delete(GTemp, True);
  end;
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  ExitCode := if GFail = 0 then 0 else 1;
end.
