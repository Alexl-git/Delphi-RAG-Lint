unit PipeMod.ConfFixture.Paradox;

{ drag-lint 1.67 lane PIPEMOD-PDX (SPEC-PIPEMOD sections 7 and 8.2): the conformance-suite descriptor of
  dl-data-paradox -- which tables the module must show and the EXPECTED VALUE of every cell, as literals of the test
  (the same literals PdxTests.dpr checks in process; never read back through the module under test).

  It plugs into PIPEMOD-CONF's suite (tests\pipemod\PipeMod.ConfFixtures.pas, TPmConfFixture): PipeModConformance
  --kind paradox --exe <dl-data-paradox.exe> needs one line in that dpr (INT-167 row in the PDX catalog-rows.txt).
  Pure Delphi, no BDE: the suite exe may be Win64. Prepare copies the committed tables (all but PASSWD, whose password
  the suite's C-CRED canary would replace) and, when the Win32 helper PdxTests.exe is given, generates BIGBLOB (B
  frames) and BIG (cancel / memory) with it; without the helper those tables are absent and their checks are
  reported as skipped by name. Test-only. }

interface

uses
  System.SysUtils,
  System.JSON,
  PipeMod.ConfFixtures;

type
  /// <summary>The descriptor of the generated Paradox fixture (tests\pipemod\fixtures\paradox\tables).</summary>
  /// <remarks>Owned by the caller of the suite. Prepare is called once with a new folder.</remarks>
  TPmConfParadoxFixture = class(TPmConfFixture)
  private
    FSource: string;
    FHelper: string;
    FBigRows: Int64;
    FDir: string;
  public
    /// <summary>Creates the descriptor.</summary>
    /// <param name="pSource">The committed fixture folder (tests\pipemod\fixtures\paradox\tables).</param>
    /// <param name="pHelper">PdxTests.exe (Win32, BDE) that generates BIGBLOB and BIG; '' = neither table.</param>
    /// <param name="pBigRows">Rows of BIG (0 = no BIG table).</param>
    constructor Create(const pSource, pHelper: string; pBigRows: Int64);
    /// <summary>Copies the fixture (without PASSWD) into pDir and generates BIGBLOB / BIG with the helper.</summary>
    /// <param name="pDir">A new folder.</param>
    /// <exception cref="EInOutError">The helper failed.</exception>
    procedure Prepare(const pDir: string); override;
    /// <summary>The read conn of the prepared folder.</summary>
    /// <returns>A new object.</returns>
    function ReadConn: TJSONObject; override;
    /// <summary>A conn on pDir (paradox is read-only; the suite skips the write groups by the caps).</summary>
    /// <param name="pDir">The folder.</param>
    /// <returns>A new object.</returns>
    function WriteConn(const pDir: string): TJSONObject; override;
    /// <summary>A conn on pDir.</summary>
    /// <param name="pDir">The folder.</param>
    /// <returns>A new object.</returns>
    function ReadBackConn(const pDir: string): TJSONObject; override;
    /// <summary>A conn on a folder that does not exist (open = E_OPEN).</summary>
    /// <param name="pPath">The missing path.</param>
    /// <returns>A new object.</returns>
    function BadOpenConn(const pPath: string): TJSONObject; override;
    /// <summary>Every file of the prepared folder (C-RO hashes them before and after).</summary>
    /// <returns>Absolute paths.</returns>
    function FixtureFiles: TArray<string>; override;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  DRagLint.PipeMod.Protocol,
  DRagLint.PipeMod.Wire;

const
  KIND_TABLE = 'table';
  BLOB_STEP = 31;
  BLOB_OFFSET = 7;
  BLOB_MODULUS = 251;
  BLOB_BIG = 5 * 1024 * 1024;
  BLOB_SECOND = 70_000;
  BLOB_INLINE_EDGE = 65_536;
  BIG_DIVISOR = 4;
  HELPER_WAIT_MS = 3_600_000;

function Col(const pName: string; pWire: TPipeModWireType; pKey: Boolean = False): TPipeModColumn;
begin
  Result := PmConfColumn(pName, pWire, pKey);
  // Paradox marks no field required unless a validity check says so -- a key field included
  Result.Nullable := True;
end;

function TableSpec(const pName: string; const pColumns: TArray<TPipeModColumn>; pRows: Int64;
  const pExpected: TPmConfExpected; pCheckAll: Boolean): TPmConfTableSpec;
begin
  Result := Default(TPmConfTableSpec);
  Result.Name := pName;
  Result.Kind := KIND_TABLE;
  Result.Columns := pColumns;
  for var VColumn in pColumns do
    if VColumn.Key then
      Result.Key := Result.Key + [VColumn.Name];
  Result.Rows := pRows;
  Result.Expected := pExpected;
  Result.CheckAll := pCheckAll;
end;

function Seq(pCount, pStart: Integer): TBytes;
begin
  SetLength(Result, pCount);
  for var i := 0 to pCount - 1 do
    Result[i] := Byte((pStart + i) mod 256);
end;

function Pattern(pSize: Integer): TBytes;
begin
  SetLength(Result, pSize);
  for var i := 0 to pSize - 1 do
    Result[i] := Byte((Int64(i) * BLOB_STEP + BLOB_OFFSET) mod BLOB_MODULUS);
end;

function Utf8(const pText: string): TBytes;
begin
  Result := TEncoding.UTF8.GetBytes(pText);
end;

{ ALLTYPES row 1: every value set }
function AllTypesRow1(pColumn: Integer): TPipeModValue;
begin
  case pColumn of
        1: Result := TPipeModValue.OfText('Alpha' + #$00E9 + ' x');
        2: Result := TPipeModValue.OfFloat(3.25);
        3: Result := TPipeModValue.OfText('12.3400');
        4: Result := TPipeModValue.OfInt(-123);
        5: Result := TPipeModValue.OfInt(123_456_789);
        6: Result := TPipeModValue.OfText('1234.5678');
        7: Result := TPipeModValue.OfStamp(738_944, 0);
        8: Result := TPipeModValue.OfStamp(0, 495_302_500);
        9: Result := TPipeModValue.OfStamp(730_118, 863_995_000);
        10: Result := TPipeModValue.OfBool(True);
        11: Result := TPipeModValue.OfBytes(Utf8('memo line 1'#13#10'line 2 ' + #$00E9));
        12: Result := TPipeModValue.OfBytes(TEncoding.ASCII.GetBytes('{\rtf1 fixture}'));
        13: Result := TPipeModValue.OfBytes(Seq(256, 0));
        14: Result := TPipeModValue.OfBytes(TEncoding.ASCII.GetBytes('BM') + Seq(30, 1));
        15: Result := TPipeModValue.OfBytes(Seq(16, $A0));
      else
        Result := TPipeModValue.OfBytes(Seq(8, 1));
      end;
end;

{ ALLTYPES row 3: edge values }
function AllTypesRow3(pColumn: Integer): TPipeModValue;
const
  NUMBER_EDGE: Double = -1.5E300;
begin
  case pColumn of
        1: Result := TPipeModValue.OfText(StringOfChar('Z', 20));
        2: Result := TPipeModValue.OfFloat(NUMBER_EDGE);
        3: Result := TPipeModValue.OfText('-0.0100');
        4: Result := TPipeModValue.OfInt(32767);
        5: Result := TPipeModValue.OfInt(-2_147_483_647);
        6: Result := TPipeModValue.OfText('-0.0001');
        7: Result := TPipeModValue.OfStamp(693_595, 0);
        8: Result := TPipeModValue.OfStamp(0, 10_000);
        9: Result := TPipeModValue.OfStamp(744_017, 116_480_000);
        10: Result := TPipeModValue.OfBool(False);
        13: Result := TPipeModValue.OfBytes([0]);
        16: Result := TPipeModValue.OfBytes([$FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF]);
      else
        Result := TPipeModValue.Null;
      end;
end;

{ ALLTYPES: the literals of PipeMod.ParadoxFixture / PdxTests (row 2 is NULL but for ID) }
function AllTypesValue(pRow: Int64; pColumn: Integer): TPipeModValue;
begin
  if pColumn = 0 then
    Result := TPipeModValue.OfInt(pRow)
  else if pRow = 1 then
    Result := AllTypesRow1(pColumn)
  else if pRow = 3 then
    Result := AllTypesRow3(pColumn)
  else
    Result := TPipeModValue.Null;
end;

function KeylessValue(pRow: Int64; pColumn: Integer): TPipeModValue;
const
  NAMES: array[1..3] of string = ('c', 'a', 'b');
  NUMBERS: array[1..3] of Integer = (3, 1, 2);
begin
  if (pRow < Low(NAMES)) or (pRow > High(NAMES)) then
    Exit(TPipeModValue.Null);
  Result := if pColumn = 0 then TPipeModValue.OfText(NAMES[pRow]) else TPipeModValue.OfInt(NUMBERS[pRow]);
end;

function Cp866Value(pRow: Int64; pColumn: Integer): TPipeModValue;
begin
  case pColumn of
    0: Result := TPipeModValue.OfInt(pRow);
    1: Result := TPipeModValue.OfText(if pRow = 1 then
         #$041F#$0440#$0438#$0432#$0435#$0442' '#$043C#$0438#$0440 else 'plain');
  else
    if pRow = 1 then
      Result := TPipeModValue.OfBytes([$D0, $81, $D0, $B6])
    else
      Result := TPipeModValue.Null;
  end;
end;

function Cp1252Value(pRow: Int64; pColumn: Integer): TPipeModValue;
begin
  Result := if pColumn = 0 then TPipeModValue.OfInt(pRow)
    else TPipeModValue.OfText('caf' + #$00E9 + ' ' + #$20AC + '5 Stra' + #$00DF + 'e');
end;

function NoRows(pRow: Int64; pColumn: Integer): TPipeModValue;
begin
  Result := TPipeModValue.Null;
end;

function BigBlobValue(pRow: Int64; pColumn: Integer): TPipeModValue;
begin
  if pColumn = 0 then
    Exit(TPipeModValue.OfInt(pRow));
  case pRow * 10 + pColumn of
    11: Result := TPipeModValue.OfBytes(Pattern(BLOB_BIG));
    12: Result := TPipeModValue.OfBytes(Pattern(BLOB_SECOND));
    22: Result := TPipeModValue.OfBytes([BLOB_OFFSET]);
    31: Result := TPipeModValue.OfBytes(Pattern(BLOB_INLINE_EDGE));
  else
    Result := TPipeModValue.Null;
  end;
end;

function BigValue(pRow: Int64; pColumn: Integer): TPipeModValue;
begin
  case pColumn of
    0: Result := TPipeModValue.OfInt(pRow);
    1: Result := TPipeModValue.OfText('row' + IntToStr(pRow));
  else
    Result := TPipeModValue.OfFloat(pRow / BIG_DIVISOR);
  end;
end;

function ConnOn(const pDir: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('directory', pDir);
end;

{ runs the Win32 helper and waits; raises when it does not exit 0 }
procedure RunHelper(const pExe, pArgs: string);
var
  VStartup: TStartupInfo;
  VProcess: TProcessInformation;
  VLine: string;
  VCode: Cardinal;
begin
  VStartup := Default(TStartupInfo);
  VStartup.cb := SizeOf(VStartup);
  VLine := '"' + pExe + '" ' + pArgs;
  UniqueString(VLine);
  // pExe is the suite's own PdxTests.exe (given by the test build), not user input
  if not CreateProcess(PChar(pExe), PChar(VLine), nil, nil, False, CREATE_NO_WINDOW, nil, nil, VStartup, VProcess) then // dl:ok taint-command-injection@8a3c -- test helper exe path from the test build
    raise EInOutError.CreateFmt('cannot start %s: %s', [pExe, SysErrorMessage(GetLastError)]);
  try
    WaitForSingleObject(VProcess.hProcess, HELPER_WAIT_MS);
    if not GetExitCodeProcess(VProcess.hProcess, VCode) or (VCode <> 0) then
      raise EInOutError.CreateFmt('%s %s failed (exit %d)', [pExe, pArgs, VCode]);
  finally
    CloseHandle(VProcess.hThread);
    CloseHandle(VProcess.hProcess);
  end;
end;

constructor TPmConfParadoxFixture.Create(const pSource, pHelper: string; pBigRows: Int64);
var
  VBlob: TPipeModColumn;
begin
  inherited Create;
  FKind := 'paradox';
  FSource := pSource;
  FHelper := pHelper;
  FBigRows := if pHelper = '' then 0 else pBigRows;
  FTables := [
    TableSpec('ALLTYPES', [Col('ID', pwI32, True), Col('A_ALPHA', pwText), Col('A_NUMBER', pwF64),
      Col('A_MONEY', pwDec), Col('A_SHORT', pwI16), Col('A_LONG', pwI32), Col('A_BCD', pwDec), Col('A_DATE', pwDate),
      Col('A_TIME', pwTime), Col('A_TS', pwTs), Col('A_BOOL', pwBool), Col('A_MEMO', pwMemo), Col('A_FMEMO', pwBlob),
      Col('A_BIN', pwBlob), Col('A_GRAPHIC', pwBlob), Col('A_OLE', pwBlob), Col('A_BYTES', pwBytes)], 3,
      AllTypesValue, True),
    TableSpec('CP1252', [Col('ID', pwI16, True), Col('TXT', pwText)], 1, Cp1252Value, True),
    TableSpec('CP866', [Col('ID', pwI16, True), Col('TXT', pwText), Col('M', pwMemo)], 2, Cp866Value, True),
    TableSpec('EMPTY', [Col('ID', pwI32, True), Col('NAME', pwText)], 0, NoRows, True),
    TableSpec('KEYLESS', [Col('NAME', pwText), Col('N', pwI32)], 3, KeylessValue, True)];
  KeyedTable := 'ALLTYPES';
  NoKeyTable := 'KEYLESS';
  EmptyTable := 'EMPTY';
  UnsupportedTable := '';
  BlobTable := '';
  BigTable := '';
  if FHelper <> '' then
  begin
    VBlob := Col('DATA', pwBlob);
    FTables := FTables + [TableSpec('BIGBLOB', [Col('ID', pwI32, True), VBlob, Col('DATA2', pwBlob)], 3,
      BigBlobValue, True)];
    BlobTable := 'BIGBLOB';
  end;
  if FBigRows > 0 then
  begin
    FTables := FTables + [TableSpec('BIG', [Col('ID', pwI32), Col('NAME', pwText), Col('N', pwF64)], FBigRows,
      BigValue, False)];
    BigTable := 'BIG';
  end;
end;

procedure TPmConfParadoxFixture.Prepare(const pDir: string);
var
  VTmp: string;
begin
  FDir := pDir;
  TDirectory.CreateDirectory(pDir);
  for var VFile in TDirectory.GetFiles(FSource) do
    if not SameText(TPath.GetFileNameWithoutExtension(VFile), 'PASSWD') then
      TFile.Copy(VFile, TPath.Combine(pDir, TPath.GetFileName(VFile)));
  if FHelper = '' then
    Exit;
  VTmp := pDir + '-bde';
  RunHelper(FHelper, Format('--make-blob "%s" "%s"', [pDir, VTmp]));
  if FBigRows > 0 then
    RunHelper(FHelper, Format('--make-big "%s" "%s" %d', [pDir, VTmp, FBigRows]));
end;

function TPmConfParadoxFixture.ReadConn: TJSONObject;
begin
  Result := ConnOn(FDir);
end;

function TPmConfParadoxFixture.WriteConn(const pDir: string): TJSONObject;
begin
  Result := ConnOn(pDir);
end;

function TPmConfParadoxFixture.ReadBackConn(const pDir: string): TJSONObject;
begin
  Result := ConnOn(pDir);
end;

function TPmConfParadoxFixture.BadOpenConn(const pPath: string): TJSONObject;
begin
  Result := ConnOn(pPath);
end;

function TPmConfParadoxFixture.FixtureFiles: TArray<string>;
begin
  Result := if FDir = '' then nil else TDirectory.GetFiles(FDir);
end;

end.
