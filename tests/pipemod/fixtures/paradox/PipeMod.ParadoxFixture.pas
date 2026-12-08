unit PipeMod.ParadoxFixture;

{ drag-lint 1.67 lane PIPEMOD-PDX (SPEC-PIPEMOD section 8.2 "Fixture"): makes the generated Paradox table set of the
  conformance suite. TEST CODE ONLY -- linked into PdxTests.exe (`--make-fixture <dir>`, `--make-big <dir> <rows>`),
  never into dl-data-paradox.exe. It is the only place in the PIPEMOD track that WRITES Paradox tables, and it writes
  only into a NEW folder it is given (a lane scratch folder or the committed fixture folder, regenerated on purpose).

  The set (every value is a literal here AND, independently, in PdxTests.dpr -- the test never reads its expectations
  through the module under test):
  * ALLTYPES  -- language driver ANSIINTL (cp1252); key ID (Autoincrement); secondary index A_LONG on A_LONG (a single-field Paradox index is named after its field); one
                 column of every Paradox 7 type; row 1 every value set, row 2 every value NULL, row 3 edge values.
  * KEYLESS   -- no key; three rows in a physical order that is NOT sorted (c, a, b).
  * PASSWD    -- master password PDX_FIXTURE_PASSWORD (a fixture literal, not a secret).
  * CP866     -- language driver cyrr (cp866): Cyrillic alpha and memo bytes.
  * CP1252    -- language driver ANSIINTL (cp1252): bytes that differ between cp1252 and Latin-1 / cp437.
  * EMPTY     -- keyed, no rows.
  The BIG table of C-MEM (keyless, ID / NAME / N) is made by PdxMakeBig at test time and never committed. }

interface

uses
  System.SysUtils;

const
  /// <summary>Master password of the PASSWD fixture table (a test literal, not a credential).</summary>
  PDX_FIXTURE_PASSWORD = 'Fixture-Pw-1'; // dl:ok hardcoded-credential@b578 -- the documented password of a generated test table, not a secret

/// <summary>Creates the fixture table set in a new or empty folder.</summary>
/// <param name="pDir">Target folder; created when missing; must hold no *.db file.</param>
/// <param name="pTmpDir">Folder for the BDE private / net files of this run (created when missing).</param>
/// <exception cref="EArgumentException">The folder already holds a table.</exception>
/// <exception cref="EDatabaseError">BDE refuses a step (the message names the column).</exception>
procedure PdxMakeFixture(const pDir, pTmpDir: string);

/// <summary>Creates the keyless BIG table (ID Long, NAME Alpha 16, N Number) with pRows rows for C-MEM.</summary>
/// <param name="pDir">Target folder; created when missing; must not hold BIG.DB.</param>
/// <param name="pTmpDir">Folder for the BDE private / net files of this run.</param>
/// <param name="pRows">Rows to append (row i: ID = i, NAME = 'row' + i, N = i / 4).</param>
procedure PdxMakeBig(const pDir, pTmpDir: string; pRows: Integer);

/// <summary>Creates the keyed BIGBLOB table (ID Long key, DATA Binary, DATA2 Binary) whose blobs travel as B frames:
/// row 1 DATA 5 MiB + DATA2 70,000 bytes (two referenced blobs of ONE row), row 2 DATA NULL + DATA2 one byte 7,
/// row 3 DATA exactly 65,536 bytes (the inline limit) + DATA2 NULL. Blob byte i = (i * 31 + 7) mod 251.</summary>
/// <param name="pDir">Target folder; created when missing; must not hold BIGBLOB.DB.</param>
/// <param name="pTmpDir">Folder for the BDE private / net files of this run.</param>
procedure PdxMakeBlob(const pDir, pTmpDir: string);

/// <summary>Plays "another application": opens one table EXCLUSIVELY with its own BDE session (net file in pNetDir),
/// writes pReadyFile, holds the table for pMilliseconds, then closes. Used to prove the module's E_OPEN refusals.</summary>
/// <param name="pDir">The table folder (a scratch copy).</param>
/// <param name="pNetDir">NetFileDir of the holding session (created when missing).</param>
/// <param name="pTable">Table name.</param>
/// <param name="pReadyFile">Written once the table is held.</param>
/// <param name="pMilliseconds">How long to hold it.</param>
procedure PdxHoldExclusive(const pDir, pNetDir, pTable, pReadyFile: string; pMilliseconds: Integer);

implementation

uses
  System.Classes,
  System.IOUtils,
  Data.DB,
  Data.FmtBcd,
  Bde,
  Bde.DBTables;

const
  LD_CP1252 = 'ANSIINTL';
  LD_CP866 = 'cyrr';
  TABLE_LEVEL = '7';
  OPT_LANGDRIVER = 'LANGDRIVER';
  OPT_LEVEL = 'LEVEL';
  SESSION_PREFIX = 'PdxFixture';
  BLOB_IN_RECORD = 10;
  BCD_PRECISION = 32;
  BCD_SCALE = 4;
  ALPHA_ALLTYPES = 20;
  ALPHA_SHORT = 10;
  ALPHA_TEXT = 30;
  ALPHA_BIG = 16;
  BYTES_SIZE = 8;
  BYTE_RANGE = 256;
  OLE_SIZE = 16;
  GRAPHIC_TAIL = 30;
  BLOB_BIG = 5 * 1024 * 1024;
  BLOB_SECOND = 70_000;
  BLOB_INLINE_EDGE = 65_536;
  BLOB_STEP = 31;
  BLOB_OFFSET = 7;
  BLOB_MODULUS = 251;

type
  TPdxField = record
    Name: AnsiString;
    FldType: Word;
    SubType: Word;
    Units1: SmallInt;
    Units2: SmallInt;
  end;

  TPdxIndex = record
    Name: AnsiString;
    Primary: Boolean;
    Field: Word;
  end;

function Fld(const pName: AnsiString; pType, pSub: Word; pUnits1: SmallInt = 0; pUnits2: SmallInt = 0): TPdxField;
begin
  Result.Name := pName;
  Result.FldType := pType;
  Result.SubType := pSub;
  Result.Units1 := pUnits1;
  Result.Units2 := pUnits2;
end;

function Idx(const pName: AnsiString; pPrimary: Boolean; pField: Word): TPdxIndex;
begin
  Result.Name := pName;
  Result.Primary := pPrimary;
  Result.Field := pField;
end;

procedure PutName(var pDest; pSize: Integer; const pValue: AnsiString);
begin
  FillChar(pDest, pSize, 0);
  if pValue <> '' then
    Move(pValue[1], pDest, Length(pValue));
end;

{ DbiCreateTable with logical field types translated to Paradox, a language driver, level 7 and an optional master
  password -- what TTable.CreateTable cannot set. }
procedure CreatePdxTable(pDb: hDBIDb; const pName, pLangDriver: AnsiString; const pFields: TArray<TPdxField>;
  const pIndexes: TArray<TPdxIndex>; const pPassword: AnsiString);
var
  VLogical, VPhysical: TArray<FLDDesc>;
  VIndexes: TArray<IDXDesc>;
  VDesc: CRTblDesc;
  VOpt: array[0..1] of FLDDesc;
  VOptData: array[0..63] of AnsiChar;
  VOffset: Integer;

  procedure AddOpt(pSlot: Integer; const pOptName, pValue: AnsiString);
  begin
    FillChar(VOpt[pSlot], SizeOf(FLDDesc), 0);
    PutName(VOpt[pSlot].szName, SizeOf(DBINAME), pOptName);
    VOpt[pSlot].iOffset := VOffset;
    VOpt[pSlot].iLen := Length(pValue) + 1;
    Move(pValue[1], VOptData[VOffset], Length(pValue));
    VOptData[VOffset + Length(pValue)] := #0;
    Inc(VOffset, Length(pValue) + 1);
  end;

begin
  SetLength(VLogical, Length(pFields));
  SetLength(VPhysical, Length(pFields));
  for var i := 0 to High(pFields) do
  begin
    FillChar(VLogical[i], SizeOf(FLDDesc), 0);
    VLogical[i].iFldNum := i + 1;
    PutName(VLogical[i].szName, SizeOf(DBINAME), pFields[i].Name);
    VLogical[i].iFldType := pFields[i].FldType;
    VLogical[i].iSubType := pFields[i].SubType;
    VLogical[i].iUnits1 := pFields[i].Units1;
    VLogical[i].iUnits2 := pFields[i].Units2;
  end;
  Check(DbiTranslateRecordStructure(nil, Length(pFields), @VLogical[0], szPARADOX, PAnsiChar(pLangDriver),
    @VPhysical[0], False));
  SetLength(VIndexes, Length(pIndexes));
  for var i := 0 to High(pIndexes) do
  begin
    FillChar(VIndexes[i], SizeOf(IDXDesc), 0);
    PutName(VIndexes[i].szName, SizeOf(VIndexes[i].szName), pIndexes[i].Name);
    VIndexes[i].bPrimary := pIndexes[i].Primary;
    VIndexes[i].bUnique := pIndexes[i].Primary;
    VIndexes[i].bMaintained := True;
    VIndexes[i].iFldsInKey := 1;
    VIndexes[i].aiKeyFld[0] := pIndexes[i].Field;
  end;
  FillChar(VDesc, SizeOf(VDesc), 0);
  FillChar(VOptData, SizeOf(VOptData), 0);
  PutName(VDesc.szTblName, SizeOf(VDesc.szTblName), pName);
  PutName(VDesc.szTblType, SizeOf(VDesc.szTblType), szPARADOX);
  VDesc.iFldCount := Length(pFields);
  VDesc.pfldDesc := @VPhysical[0];
  VDesc.iIdxCount := Length(pIndexes);
  if pIndexes <> nil then
    VDesc.pidxDesc := @VIndexes[0];
  if pPassword <> '' then
  begin
    VDesc.bProtected := True;
    PutName(VDesc.szPassword, SizeOf(VDesc.szPassword), pPassword);
  end;
  VOffset := 0;
  AddOpt(0, OPT_LEVEL, TABLE_LEVEL);
  AddOpt(1, OPT_LANGDRIVER, pLangDriver);
  VDesc.iOptParams := 2;
  VDesc.pfldOptParams := @VOpt[0];
  VDesc.pOptData := @VOptData[0];
  Check(DbiCreateTable(pDb, False, VDesc));
end;

procedure PutRaw(pField: TField; const pBytes: TBytes);
var
  VBuffer: TValueBuffer;
begin
  SetLength(VBuffer, pField.DataSize);
  FillChar(VBuffer[0], Length(VBuffer), 0);
  if pBytes <> nil then
    Move(pBytes[0], VBuffer[0], Length(pBytes));
  (pField as TStringField).Transliterate := False;
  pField.SetData(VBuffer);
end;

procedure PutBlob(pField: TField; const pBytes: TBytes);
var
  VStream: TStream;
begin
  if pField is TBlobField then
    TBlobField(pField).Transliterate := False;
  VStream := pField.DataSet.CreateBlobStream(pField, bmWrite);
  try
    if pBytes <> nil then
      VStream.WriteBuffer(pBytes[0], Length(pBytes));
  finally
    VStream.Free;
  end;
end;

{ A BCD value in BDE's native form (precision 32, the field's places). Every TBCDField setter of Delphi 13
  (AsBCD / AsCurrency / AsFloat / AsString) is refused by BDE with "Number is out of range" (probed 2026-12-05);
  only the native, normalised TBcd is accepted. }
procedure PutBcd(pField: TField; const pText: string);
var
  VBcd, VNormal: TBcd;
  VBuffer: TValueBuffer;
begin
  VBcd := StrToBcd(pText, TFormatSettings.Invariant);
  NormalizeBcd(VBcd, VNormal, BCD_PRECISION, pField.Size);
  SetLength(VBuffer, SizeOf(TBcd));
  Move(VNormal, VBuffer[0], SizeOf(TBcd));
  pField.SetData(VBuffer, True);
end;

function PatternBytes(pSize: Integer): TBytes;
begin
  SetLength(Result, pSize);
  for var i := 0 to pSize - 1 do
    Result[i] := Byte((Int64(i) * BLOB_STEP + BLOB_OFFSET) mod BLOB_MODULUS);
end;

function Ascii(const pText: string): TBytes;
begin
  Result := TEncoding.ASCII.GetBytes(pText);
end;

function Seq(pCount, pStart: Integer): TBytes;
begin
  SetLength(Result, pCount);
  for var i := 0 to pCount - 1 do
    Result[i] := Byte((pStart + i) mod BYTE_RANGE);
end;

{ Runs one step of a row; a BDE refusal names the column it came from. }
procedure Step(const pWhat: string; const pProc: TProc);
begin
  try
    pProc;
  except
    on E: Exception do
      raise EDatabaseError.CreateFmt('%s: %s', [pWhat, E.Message]);
  end;
end;

type
  TPdxMaker = class
  private
    FSession: TSession;
    FDatabase: TDatabase;
    function NewTable(const pName: string): TTable;
  public
    constructor Create(const pDir, pTmpDir: string);
    destructor Destroy; override;
    procedure MakeAllTypes;
    procedure MakeKeyless;
    procedure MakePasswd;
    procedure MakeCp866;
    procedure MakeCp1252;
    procedure MakeEmpty;
    procedure MakeBig(pRows: Integer);
    procedure MakeBlob;
  end;

constructor TPdxMaker.Create(const pDir, pTmpDir: string);
var
  VName: string;
begin
  inherited Create;
  TDirectory.CreateDirectory(pDir);
  TDirectory.CreateDirectory(TPath.Combine(pTmpDir, 'priv'));
  TDirectory.CreateDirectory(TPath.Combine(pTmpDir, 'net'));
  VName := SESSION_PREFIX + TGUID.NewGuid.ToString.Substring(1, 8);
  FSession := TSession.Create(nil);
  FSession.SessionName := VName;
  FSession.PrivateDir := TPath.Combine(pTmpDir, 'priv');
  FSession.NetFileDir := TPath.Combine(pTmpDir, 'net');
  FSession.Open; // dl:ok dataset-open-without-close@5486 -- the maker's session lives until Destroy frees it
  FDatabase := TDatabase.Create(nil);
  FDatabase.SessionName := VName;
  FDatabase.DatabaseName := VName + 'Db';
  FDatabase.DriverName := 'STANDARD';
  FDatabase.LoginPrompt := False;
  FDatabase.Params.Values['PATH'] := pDir;
  FDatabase.Open;
end;

destructor TPdxMaker.Destroy;
begin
  FDatabase.Free;
  FSession.Free;
  inherited;
end;

function TPdxMaker.NewTable(const pName: string): TTable;
begin
  Result := TTable.Create(nil);
  Result.SessionName := FSession.SessionName;
  Result.DatabaseName := FDatabase.DatabaseName;
  Result.TableName := pName;
  Result.TableType := ttParadox;
end;

procedure TPdxMaker.MakeAllTypes;
var
  VTable: TTable;
begin
  CreatePdxTable(FDatabase.Handle, 'ALLTYPES.DB', LD_CP1252, [
    Fld('ID', fldINT32, fldstAUTOINC),
    Fld('A_ALPHA', fldZSTRING, 0, ALPHA_ALLTYPES),
    Fld('A_NUMBER', fldFLOAT, 0),
    Fld('A_MONEY', fldFLOAT, fldstMONEY),
    Fld('A_SHORT', fldINT16, 0),
    Fld('A_LONG', fldINT32, 0),
    Fld('A_BCD', fldBCD, 0, BCD_PRECISION, BCD_SCALE),
    Fld('A_DATE', fldDATE, 0),
    Fld('A_TIME', fldTIME, 0),
    Fld('A_TS', fldTIMESTAMP, 0),
    Fld('A_BOOL', fldBOOL, 0),
    Fld('A_MEMO', fldBLOB, fldstMEMO, BLOB_IN_RECORD),
    Fld('A_FMEMO', fldBLOB, fldstFMTMEMO, BLOB_IN_RECORD),
    Fld('A_BIN', fldBLOB, fldstBINARY, BLOB_IN_RECORD),
    Fld('A_GRAPHIC', fldBLOB, fldstGRAPHIC, BLOB_IN_RECORD),
    Fld('A_OLE', fldBLOB, fldstOLEOBJ, BLOB_IN_RECORD),
    Fld('A_BYTES', fldBYTES, 0, BYTES_SIZE)],
    [Idx('', True, 1), Idx('A_LONG', False, 6)], '');
  VTable := NewTable('ALLTYPES.DB');
  try
    VTable.Open;
    // row 1: every value set
    VTable.Append;
    Step('A_ALPHA', procedure begin PutRaw(VTable.FieldByName('A_ALPHA'), [$41, $6C, $70, $68, $61, $E9, $20, $78]); end);
    Step('A_NUMBER', procedure begin VTable.FieldByName('A_NUMBER').AsFloat := 3.25; end);
    Step('A_MONEY', procedure begin VTable.FieldByName('A_MONEY').AsCurrency := 12.34; end);
    Step('A_SHORT', procedure begin VTable.FieldByName('A_SHORT').AsInteger := -123; end);
    Step('A_LONG', procedure begin VTable.FieldByName('A_LONG').AsInteger := 123_456_789; end);
    Step('A_BCD', procedure begin PutBcd(VTable.FieldByName('A_BCD'), '1234.5678'); end);
    Step('A_DATE', procedure begin VTable.FieldByName('A_DATE').AsDateTime := EncodeDate(2024, 2, 29); end);
    Step('A_TIME', procedure begin VTable.FieldByName('A_TIME').AsDateTime := EncodeTime(13, 45, 30, 250); end);
    Step('A_TS', procedure begin VTable.FieldByName('A_TS').AsDateTime := EncodeDate(1999, 12, 31) + EncodeTime(23, 59, 59, 500); end);
    Step('A_BOOL', procedure begin VTable.FieldByName('A_BOOL').AsBoolean := True; end);
    Step('A_MEMO', procedure begin PutBlob(VTable.FieldByName('A_MEMO'), Ascii('memo line 1'#13#10'line 2 ') + [$E9]); end);
    Step('A_FMEMO', procedure begin PutBlob(VTable.FieldByName('A_FMEMO'), Ascii('{\rtf1 fixture}')); end);
    Step('A_BIN', procedure begin PutBlob(VTable.FieldByName('A_BIN'), Seq(BYTE_RANGE, 0)); end);
    Step('A_GRAPHIC', procedure begin PutBlob(VTable.FieldByName('A_GRAPHIC'), Ascii('BM') + Seq(GRAPHIC_TAIL, 1)); end);
    Step('A_OLE', procedure begin PutBlob(VTable.FieldByName('A_OLE'), Seq(OLE_SIZE, $A0)); end);
    Step('A_BYTES', procedure begin VTable.FieldByName('A_BYTES').SetData(TValueBuffer(Seq(BYTES_SIZE, 1))); end);
    Step('Post', procedure begin VTable.Post; end);
    // row 2: every value NULL
    VTable.Append;
    Step('Post', procedure begin VTable.Post; end);
    // row 3: edge values
    VTable.Append;
    Step('A_ALPHA', procedure begin PutRaw(VTable.FieldByName('A_ALPHA'), Ascii(StringOfChar('Z', ALPHA_ALLTYPES))); end);
    Step('A_NUMBER', procedure begin VTable.FieldByName('A_NUMBER').AsFloat := -1.5E300; end);
    Step('A_MONEY', procedure begin VTable.FieldByName('A_MONEY').AsCurrency := -0.01; end);
    Step('A_SHORT', procedure begin VTable.FieldByName('A_SHORT').AsInteger := High(SmallInt); end);
    Step('A_LONG', procedure begin VTable.FieldByName('A_LONG').AsInteger := -High(Integer); end);
    Step('A_BCD', procedure begin PutBcd(VTable.FieldByName('A_BCD'), '-0.0001'); end);
    Step('A_DATE', procedure begin VTable.FieldByName('A_DATE').AsDateTime := EncodeDate(1900, 1, 1); end);
    Step('A_TIME', procedure begin VTable.FieldByName('A_TIME').AsDateTime := EncodeTime(0, 0, 1, 0); end);
    Step('A_TS', procedure begin VTable.FieldByName('A_TS').AsDateTime := EncodeDate(2038, 1, 19) + EncodeTime(3, 14, 8, 0); end);
    Step('A_BOOL', procedure begin VTable.FieldByName('A_BOOL').AsBoolean := False; end);
    Step('A_MEMO', procedure begin PutBlob(VTable.FieldByName('A_MEMO'), nil); end);
    Step('A_BIN', procedure begin PutBlob(VTable.FieldByName('A_BIN'), [0]); end);
    Step('A_BYTES', procedure begin VTable.FieldByName('A_BYTES').SetData(TValueBuffer(TBytes.Create($FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF))); end);
    Step('Post', procedure begin VTable.Post; end);
    VTable.Close;
  finally
    VTable.Free;
  end;
end;

procedure TPdxMaker.MakeKeyless;
var
  VTable: TTable;
begin
  CreatePdxTable(FDatabase.Handle, 'KEYLESS.DB', LD_CP1252, [
    Fld('NAME', fldZSTRING, 0, ALPHA_SHORT),
    Fld('N', fldINT32, 0)], nil, '');
  VTable := NewTable('KEYLESS.DB');
  try
    VTable.Open;
    VTable.AppendRecord(['c', 3]);
    VTable.AppendRecord(['a', 1]);
    VTable.AppendRecord(['b', 2]);
    VTable.Close;
  finally
    VTable.Free;
  end;
end;

procedure TPdxMaker.MakePasswd;
var
  VTable: TTable;
begin
  CreatePdxTable(FDatabase.Handle, 'PASSWD.DB', LD_CP1252, [
    Fld('ID', fldINT32, 0),
    Fld('NAME', fldZSTRING, 0, ALPHA_SHORT)], [Idx('', True, 1)], PDX_FIXTURE_PASSWORD);
  FSession.AddPassword(PDX_FIXTURE_PASSWORD);
  VTable := NewTable('PASSWD.DB');
  try
    VTable.Open;
    VTable.AppendRecord([1, 'secret one']);
    VTable.AppendRecord([2, 'secret two']);
    VTable.Close;
  finally
    VTable.Free;
    FSession.RemovePassword(PDX_FIXTURE_PASSWORD);
  end;
end;

procedure TPdxMaker.MakeCp866;
var
  VTable: TTable;
begin
  CreatePdxTable(FDatabase.Handle, 'CP866.DB', LD_CP866, [
    Fld('ID', fldINT16, 0),
    Fld('TXT', fldZSTRING, 0, ALPHA_TEXT),
    Fld('M', fldBLOB, fldstMEMO, BLOB_IN_RECORD)], [Idx('', True, 1)], '');
  VTable := NewTable('CP866.DB');
  try
    VTable.Open;
    VTable.Append;
    VTable.FieldByName('ID').AsInteger := 1;
    // "Privet mir" in Cyrillic, cp866 bytes
    PutRaw(VTable.FieldByName('TXT'), [$8F, $E0, $A8, $A2, $A5, $E2, $20, $AC, $A8, $E0]);
    // "Yo zh" (U+0401 U+0436), cp866 bytes
    PutBlob(VTable.FieldByName('M'), [$F0, $A6]);
    VTable.Post;
    VTable.Append;
    VTable.FieldByName('ID').AsInteger := 2;
    PutRaw(VTable.FieldByName('TXT'), Ascii('plain'));
    VTable.Post;
    VTable.Close;
  finally
    VTable.Free;
  end;
end;

procedure TPdxMaker.MakeCp1252;
var
  VTable: TTable;
begin
  CreatePdxTable(FDatabase.Handle, 'CP1252.DB', LD_CP1252, [
    Fld('ID', fldINT16, 0),
    Fld('TXT', fldZSTRING, 0, ALPHA_TEXT)], [Idx('', True, 1)], '');
  VTable := NewTable('CP1252.DB');
  try
    VTable.Open;
    VTable.Append;
    VTable.FieldByName('ID').AsInteger := 1;
    // "cafe" e-acute, space, euro sign, "5 Stra", sharp s, "e"
    PutRaw(VTable.FieldByName('TXT'), Ascii('caf') + [$E9, $20, $80] + Ascii('5 Stra') + [$DF] + Ascii('e'));
    VTable.Post;
    VTable.Close;
  finally
    VTable.Free;
  end;
end;

procedure TPdxMaker.MakeEmpty;
begin
  CreatePdxTable(FDatabase.Handle, 'EMPTY.DB', LD_CP1252, [
    Fld('ID', fldINT32, 0),
    Fld('NAME', fldZSTRING, 0, ALPHA_SHORT)], [Idx('', True, 1)], '');
end;

procedure TPdxMaker.MakeBig(pRows: Integer);
var
  VTable: TTable;
  VId, VName, VN: TField;
begin
  CreatePdxTable(FDatabase.Handle, 'BIG.DB', LD_CP1252, [
    Fld('ID', fldINT32, 0),
    Fld('NAME', fldZSTRING, 0, ALPHA_BIG),
    Fld('N', fldFLOAT, 0)], nil, '');
  VTable := NewTable('BIG.DB');
  try
    VTable.Open;
    VId := VTable.FieldByName('ID');
    VName := VTable.FieldByName('NAME');
    VN := VTable.FieldByName('N');
    for var i := 1 to pRows do
    begin
      VTable.Append;
      VId.AsInteger := i;
      VName.AsString := 'row' + IntToStr(i);
      VN.AsFloat := i / 4;
      VTable.Post;
    end;
    VTable.Close;
  finally
    VTable.Free;
  end;
end;

procedure TPdxMaker.MakeBlob;
var
  VTable: TTable;
begin
  CreatePdxTable(FDatabase.Handle, 'BIGBLOB.DB', LD_CP1252, [
    Fld('ID', fldINT32, 0),
    Fld('DATA', fldBLOB, fldstBINARY, BLOB_IN_RECORD),
    Fld('DATA2', fldBLOB, fldstBINARY, BLOB_IN_RECORD)], [Idx('', True, 1)], '');
  VTable := NewTable('BIGBLOB.DB');
  try
    VTable.Open;
    VTable.Append;
    VTable.FieldByName('ID').AsInteger := 1;
    PutBlob(VTable.FieldByName('DATA'), PatternBytes(BLOB_BIG));
    PutBlob(VTable.FieldByName('DATA2'), PatternBytes(BLOB_SECOND));
    VTable.Post;
    VTable.Append;
    VTable.FieldByName('ID').AsInteger := 2;
    PutBlob(VTable.FieldByName('DATA2'), [BLOB_OFFSET]);
    VTable.Post;
    VTable.Append;
    VTable.FieldByName('ID').AsInteger := 3;
    PutBlob(VTable.FieldByName('DATA'), PatternBytes(BLOB_INLINE_EDGE));
    VTable.Post;
    VTable.Close;
  finally
    VTable.Free;
  end;
end;

procedure PdxMakeBlob(const pDir, pTmpDir: string);
var
  VMaker: TPdxMaker;
begin
  if TFile.Exists(TPath.Combine(pDir, 'BIGBLOB.DB')) then
    raise EArgumentException.CreateFmt('%s already holds BIGBLOB.DB', [pDir]);
  VMaker := TPdxMaker.Create(pDir, pTmpDir);
  try
    VMaker.MakeBlob;
  finally
    VMaker.Free;
  end;
end;

procedure PdxHoldExclusive(const pDir, pNetDir, pTable, pReadyFile: string; pMilliseconds: Integer);
var
  VSession: TSession;
  VTable: TTable;
begin
  TDirectory.CreateDirectory(pNetDir);
  TDirectory.CreateDirectory(pNetDir + '-priv');
  VSession := TSession.Create(nil);
  try
    VSession.SessionName := SESSION_PREFIX + 'Hold';
    VSession.PrivateDir := pNetDir + '-priv';
    VSession.NetFileDir := pNetDir;
    VSession.Open;
    VTable := TTable.Create(nil);
    try
      VTable.SessionName := VSession.SessionName;
      VTable.DatabaseName := pDir;
      VTable.TableName := pTable;
      VTable.TableType := ttParadox;
      VTable.Exclusive := True;
      VTable.Open;
      try
        TFile.WriteAllText(pReadyFile, 'held');
        Sleep(pMilliseconds);
      finally
        VTable.Close;
      end;
    finally
      VTable.Free;
    end;
  finally
    VSession.Free;
  end;
end;

procedure PdxMakeFixture(const pDir, pTmpDir: string);
var
  VMaker: TPdxMaker;
begin
  if TDirectory.Exists(pDir) and (Length(TDirectory.GetFiles(pDir, '*.db')) > 0) then
    raise EArgumentException.CreateFmt('%s already holds tables: the fixture is made into a NEW folder only', [pDir]);
  VMaker := TPdxMaker.Create(pDir, pTmpDir);
  try
    VMaker.MakeAllTypes;
    VMaker.MakeKeyless;
    VMaker.MakePasswd;
    VMaker.MakeCp866;
    VMaker.MakeCp1252;
    VMaker.MakeEmpty;
  finally
    VMaker.Free;
  end;
end;

procedure PdxMakeBig(const pDir, pTmpDir: string; pRows: Integer);
var
  VMaker: TPdxMaker;
begin
  if TFile.Exists(TPath.Combine(pDir, 'BIG.DB')) then
    raise EArgumentException.CreateFmt('%s already holds BIG.DB', [pDir]);
  VMaker := TPdxMaker.Create(pDir, pTmpDir);
  try
    VMaker.MakeBig(pRows);
  finally
    VMaker.Free;
  end;
end;

end.
