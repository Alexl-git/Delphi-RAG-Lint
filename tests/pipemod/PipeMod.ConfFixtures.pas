unit PipeMod.ConfFixtures;

{ drag-lint 1.67 lane PIPEMOD-CONF (SPEC-PIPEMOD section 7): the fixture descriptors of the conformance suite -- which
  tables a module must show, their columns (wire type, key, nullable) and the EXPECTED VALUE of every cell, written
  here as literals / formulas of the test, never read back through the module under test (house lesson: a check that
  compares a module with itself proves nothing).
  * TPmConfFakeFixture: the generated fixture of dl-data-fake (formulas of the PipeMod.FakeDriver header, re-derived
    here independently).
  * TPmConfCsvFixture: a folder the suite WRITES (Prepare) in the seed dialect + export.json, with literal expected
    values: every wire type the CSV text forms carry, NULL vs "" vs zero-length blob, quotes / commas / line breaks /
    UTF-8 planes inside fields, a 5 MiB blob, a loose (untyped) file, an empty table and a big generated table.
  Plus the write sample every write-new kind must take and give back. Test-only. }

interface

uses
  System.SysUtils,
  System.JSON,
  DRagLint.PipeMod.Protocol,
  DRagLint.PipeMod.Wire;

type
  /// <summary>Expected value of a cell: pRow is 1-based, pColumn 0-based.</summary>
  TPmConfExpected = reference to function(pRow: Int64; pColumn: Integer): TPipeModValue;

  /// <summary>One table the module must show.</summary>
  TPmConfTableSpec = record
    /// <summary>Table name.</summary>
    Name: string;
    /// <summary>list-tables kind ('table', 'file', ...).</summary>
    Kind: string;
    /// <summary>Columns in describe order: Name, Wire, Key and Nullable are asserted.</summary>
    Columns: TArray<TPipeModColumn>;
    /// <summary>Primary key column names.</summary>
    Key: TArray<string>;
    /// <summary>Rows.</summary>
    Rows: Int64;
    /// <summary>Expected values (nil = not value-checked).</summary>
    Expected: TPmConfExpected;
    /// <summary>True: C-READ reads the table whole and compares every cell.</summary>
    CheckAll: Boolean;
  end;

  /// <summary>A fixture descriptor: what one kind's module must show, and how to connect it.</summary>
  /// <remarks>Owned by the caller of the suite; Prepare is called once before the suite runs.</remarks>
  TPmConfFixture = class abstract
  protected
    FTables: TArray<TPmConfTableSpec>;
    FKind: string;
    FKeyedTable: string;
    FBlobTable: string;
    FHugeBlobTable: string;
    FBigTable: string;
    FNoKeyTable: string;
    FEmptyTable: string;
    FUnsupportedTable: string;
  public
    /// <summary>Creates the fixture's files (if any) under a folder of the suite's scratch.</summary>
    /// <param name="pDir">A new folder.</param>
    procedure Prepare(const pDir: string); virtual;
    /// <summary>The conn object of a read connection to the fixture.</summary>
    /// <returns>A new object.</returns>
    function ReadConn: TJSONObject; virtual; abstract;
    /// <summary>The conn object of a write-new connection to a target folder.</summary>
    /// <param name="pDir">The target folder.</param>
    /// <returns>A new object.</returns>
    function WriteConn(const pDir: string): TJSONObject; virtual; abstract;
    /// <summary>The conn object that reads a written target back (its tables only).</summary>
    /// <param name="pDir">The target folder.</param>
    /// <returns>A new object.</returns>
    function ReadBackConn(const pDir: string): TJSONObject; virtual; abstract;
    /// <summary>A conn object whose open must fail with E_OPEN (a path that does not exist).</summary>
    /// <param name="pPath">The missing path.</param>
    /// <returns>A new object.</returns>
    function BadOpenConn(const pPath: string): TJSONObject; virtual; abstract;
    /// <summary>Files C-RO hashes before and after the suite (empty = generated in memory).</summary>
    /// <returns>Absolute paths.</returns>
    function FixtureFiles: TArray<string>; virtual;
    /// <summary>Conn members (JSON object text) that make the target refuse the write session's row pRow (0-based)
    /// with E_ROW; '' when the kind has no refusable row.</summary>
    /// <param name="pRow">Row index of the write session.</param>
    /// <returns>The JSON text or ''.</returns>
    function RowRefusalConn(pRow: Integer): string; virtual;
    /// <summary>Warning codes the SPEC prescribes for this kind's export (exit 1 = done with warnings, SPEC 6): an export
    /// that ends with exit 1 passes C-CLI only when every warning it printed is one of these.</summary>
    /// <returns>By kind: paradox W_FMTMEMO_RAW (8.2: Formatted Memo as raw bytes), excel W_MIXED_COLUMN (8.4); none
    /// for the others. A descriptor may override it.</returns>
    function ExpectedWarnings: TArray<string>; virtual;
    /// <summary>Warning codes the kind documents for its import --new of the exported tables: an import that ends with
    /// exit 1 passes only when every warning it printed is one of these.</summary>
    /// <returns>excel W_PRECISION_TEXT (its fixture has an integer beyond 2^53); none for the others.</returns>
    function ExpectedImportWarnings: TArray<string>; virtual;
    /// <summary>Tables C-CLI exports and imports again.</summary>
    /// <returns>The keyed table, then the blob and the empty table when the kind has them.</returns>
    function CliTables: TArray<string>; virtual;
    /// <summary>True when the import of pTable changes a value's type by design (ExpectedImportWarnings), so its chain
    /// cannot equal the exported one; C-CLI then compares the row count only.</summary>
    /// <param name="pTable">A name of CliTables.</param>
    /// <returns>False for every table unless a descriptor overrides it.</returns>
    function ImportChangesTypes(const pTable: string): Boolean; virtual;
    /// <summary>Columns of the table the write groups write. A kind whose target refuses a type of the common sample
    /// (excel: blob) overrides the four sample functions; the wire types must be the ones it reads back.</summary>
    /// <returns>PmConfSampleColumns.</returns>
    function SampleColumns: TArray<TPipeModColumn>; virtual;
    /// <summary>Rows of SampleColumns; at least 7 (three batches of two and a rest).</summary>
    /// <returns>PmConfSampleRows.</returns>
    function SampleRows: TArray<TPipeModRow>; virtual;
    /// <summary>Columns of the written table without a key.</summary>
    /// <returns>PmConfNoKeyColumns.</returns>
    function NoKeyColumns: TArray<TPipeModColumn>; virtual;
    /// <summary>Rows of NoKeyColumns.</summary>
    /// <returns>PmConfNoKeyRows.</returns>
    function NoKeyRows: TArray<TPipeModRow>; virtual;  // dl:ok virtual-never-overridden@a68f -- REVIEWED 2026-12-24 v260 FIELDIMP26: overridable with NoKeyColumns: a kind that changes the types needs both
    /// <summary>Spec of a table.</summary>
    /// <param name="pName">Table.</param>
    /// <returns>The spec.</returns>
    /// <exception cref="EArgumentException">The fixture has no such table (a suite bug).</exception>
    function Table(const pName: string): TPmConfTableSpec;
    /// <summary>Every table of the fixture.</summary>
    property Tables: TArray<TPmConfTableSpec> read FTables;
    /// <summary>The module kind this fixture is for.</summary>
    property Kind: string read FKind;
    /// <summary>The keyed table every read check uses (small, every value checked).</summary>
    property KeyedTable: string read FKeyedTable write FKeyedTable;
    /// <summary>Table with blob values above the inline limit ('' = none).</summary>
    property BlobTable: string read FBlobTable write FBlobTable;
    /// <summary>Table with ONE blob larger than the C-MEM bound ('' = none): a module that holds a blob whole
    /// cannot pass C-MEM on it (v167 TAILS167B B2).</summary>
    property HugeBlobTable: string read FHugeBlobTable write FHugeBlobTable;
    /// <summary>Big table for cancel and memory checks ('' = none).</summary>
    property BigTable: string read FBigTable write FBigTable;
    /// <summary>Table without a key ('' = none).</summary>
    property NoKeyTable: string read FNoKeyTable write FNoKeyTable;
    /// <summary>Table without rows ('' = none).</summary>
    property EmptyTable: string read FEmptyTable write FEmptyTable;
    /// <summary>Table with a column whose type has no wire type ('' = none).</summary>
    property UnsupportedTable: string read FUnsupportedTable write FUnsupportedTable;
  end;

  /// <summary>The generated fixture of dl-data-fake.</summary>
  TPmConfFakeFixture = class(TPmConfFixture)
  private
    FHugeRows: Int64;
  public
    /// <summary>Creates the descriptor.</summary>
    /// <param name="pHugeRows">Rows of HUGE (the fake's huge_rows switch; 32000000 = about 3.3 GB).</param>
    constructor Create(pHugeRows: Int64);
    /// <inheritdoc/>
    function ReadConn: TJSONObject; override;
    /// <inheritdoc/>
    function WriteConn(const pDir: string): TJSONObject; override;
    /// <inheritdoc/>
    function ReadBackConn(const pDir: string): TJSONObject; override;
    /// <inheritdoc/>
    function BadOpenConn(const pPath: string): TJSONObject; override;
    /// <inheritdoc/>
    function RowRefusalConn(pRow: Integer): string; override;
  end;

  /// <summary>A CSV folder the suite writes (seed dialect + export.json).</summary>
  TPmConfCsvFixture = class(TPmConfFixture)
  private
    FDir: string;
    FBigRows: Int64;
  public
    /// <summary>Creates the descriptor.</summary>
    /// <param name="pBigRows">Rows of the generated BIG table.</param>
    constructor Create(pBigRows: Int64);
    /// <summary>Writes TYPES.csv, NOKEY.csv, EMPTY.csv, BIGBLOB.csv, HUGEBLOB.csv, BIG.csv and export.json.</summary>
    /// <param name="pDir">A new folder.</param>
    procedure Prepare(const pDir: string); override;
    /// <inheritdoc/>
    function ReadConn: TJSONObject; override;
    /// <inheritdoc/>
    function WriteConn(const pDir: string): TJSONObject; override;
    /// <inheritdoc/>
    function ReadBackConn(const pDir: string): TJSONObject; override;
    /// <inheritdoc/>
    function BadOpenConn(const pPath: string): TJSONObject; override;
    /// <inheritdoc/>
    function FixtureFiles: TArray<string>; override;
  end;

/// <summary>Columns of the write sample (every write-new kind takes them).</summary>
/// <returns>ID i32 key, T text, B blob, D dec, S ts, F f64, M memo.</returns>
function PmConfSampleColumns: TArray<TPipeModColumn>;

/// <summary>Rows of the write sample: 9 rows, a NULL text, a zero-length blob, a 1.5 MiB blob (two B chunks).</summary>
/// <returns>The rows.</returns>
function PmConfSampleRows: TArray<TPipeModRow>;

/// <summary>Columns of the key-less write sample.</summary>
/// <returns>A i32, B text.</returns>
function PmConfNoKeyColumns: TArray<TPipeModColumn>;

/// <summary>Rows of the key-less write sample (7 rows).</summary>
/// <returns>The rows.</returns>
function PmConfNoKeyRows: TArray<TPipeModRow>;

/// <summary>Compares an expected and a delivered value by wire type (NULL vs empty vs zero-length kept apart).</summary>
/// <param name="pWire">The column's wire type.</param>
/// <param name="pExpected">Expected.</param>
/// <param name="pGot">Delivered.</param>
/// <param name="pDetail">Both values as text when they differ.</param>
/// <returns>True when equal.</returns>
function PmConfSameValue(pWire: TPipeModWireType; const pExpected, pGot: TPipeModValue; out pDetail: string): Boolean;

/// <summary>A column of a descriptor (also used by the descriptors of other kinds, e.g. the Paradox one).</summary>
/// <param name="pName">Name.</param>
/// <param name="pWire">Wire type.</param>
/// <param name="pKey">Part of the key (then not nullable).</param>
/// <returns>The column.</returns>
function PmConfColumn(const pName: string; pWire: TPipeModWireType; pKey: Boolean = False): TPipeModColumn;  // dl:ok unused-public-symbol@a239 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: public for the other kinds' descriptors (PipeMod.ConfFixture.Paradox on lane/v167-pipemod-pdx calls it)

implementation

uses
  System.Classes,
  System.Math,
  System.IOUtils,
  System.NetEncoding;

const
  BIG_BLOB = 5 * 1024 * 1024;
  OVER_INLINE = 70000;
  INLINE_EDGE = 65536;
  SAMPLE_BLOB = 1536 * 1024;
  { the CSV fixture's HUGEBLOB: 96 MiB, above the 88 MiB C-MEM bound, so only a streamed blob can pass (B2) }
  HUGE_BLOB = 96 * 1024 * 1024;
  { bytes per base64 piece of WriteHugeBlob: a multiple of 3 (the pieces concatenate to one base64 text) and of 251 (the
    period of BigBytes, so every piece is BigBytes(its length) again) }
  HUGE_PIECE = 3 * 251 * 4096;
  PAD_LEN = 90;
  LETTERS = 26;
  BASE_DAY = 730000;
  LAST_DAY = 3_652_058;
  UNITS_PER_DAY = 864_000_000;
  NULL_FROM = 3;
  NON_KEY = 16;
  WRITE_CHUNK = 1024 * 1024;
  CRLF = #13#10;

{ ---- helpers ---- }

function PmConfColumn(const pName: string; pWire: TPipeModWireType; pKey: Boolean): TPipeModColumn;
begin
  Result := Default(TPipeModColumn);
  Result.Name := pName;
  Result.Wire := pWire;
  Result.Native := PmWireName(pWire);
  Result.Key := pKey;
  Result.Nullable := not pKey;
end;

function Seq(pCount, pStart: Integer): TBytes;
begin
  SetLength(Result, pCount);
  for var i := 0 to pCount - 1 do
    Result[i] := (pStart + i) mod 256;  // dl:ok magic-literal@fa4d -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
end;

{ byte i of the fake's big blobs: (i * 31 + 7) mod 251 }
function BigBytes(pSize: Integer): TBytes;
begin
  SetLength(Result, pSize);
  for var i := 0 to pSize - 1 do
    Result[i] := (Int64(i) * 31 + 7) mod 251;  // dl:ok magic-literal@a531, large-magic-number@a531 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
end;

function ValueBytes(const pValue: TPipeModValue; pMemo: Boolean): TBytes;
begin
  if pValue.Blob <> nil then
    Result := PmBlobBytes(pValue.Blob)
  else if (pValue.AsBytes <> nil) or not pMemo then
    Result := pValue.AsBytes
  else
    Result := TEncoding.UTF8.GetBytes(pValue.AsText);
end;

function Show(const pValue: TPipeModValue; pWire: TPipeModWireType): string;
var
  VBytes: TBytes;
begin
  if pValue.IsNull then
    Exit('NULL');
  case pWire of
    pwBool, pwI16, pwI32, pwI64:
      Result := IntToStr(pValue.AsInt);
    pwF32, pwF64:
      Result := FloatToStr(pValue.AsFloat, TFormatSettings.Invariant);
    pwDec, pwText:
      Result := '"' + PmAscii(pValue.AsText) + '" len ' + IntToStr(Length(pValue.AsText));
    pwDate, pwTime, pwTs, pwTsTz, pwTimeTz:
      Result := Format('days %d units %d zone "%s"', [pValue.Days, pValue.TimeUnits, pValue.Zone]);
  else
    begin
      VBytes := ValueBytes(pValue, pWire = pwMemo);
      Result := Format('%d byte(s)', [Length(VBytes)]);
    end;
  end;
end;

function PmConfSameValue(pWire: TPipeModWireType; const pExpected, pGot: TPipeModValue; out pDetail: string): Boolean;
var
  VA, VB: TBytes;
  VSingleA, VSingleB: Single;
  VDoubleA, VDoubleB: Double;
begin
  pDetail := '';
  if pExpected.IsNull or pGot.IsNull then
    Result := pExpected.IsNull = pGot.IsNull
  else
    case pWire of
      pwBool:
        Result := (pExpected.AsInt <> 0) = (pGot.AsInt <> 0);
      pwI16, pwI32, pwI64:
        Result := pExpected.AsInt = pGot.AsInt;
      pwF32:
        begin
          VSingleA := pExpected.AsFloat;
          VSingleB := pGot.AsFloat;
          Result := CompareMem(@VSingleA, @VSingleB, SizeOf(Single));
        end;
      pwF64:
        begin
          VDoubleA := pExpected.AsFloat;
          VDoubleB := pGot.AsFloat;
          Result := CompareMem(@VDoubleA, @VDoubleB, SizeOf(Double));
        end;
      pwDec, pwText:
        Result := pExpected.AsText = pGot.AsText;
      pwDate:
        Result := pExpected.Days = pGot.Days;
      pwTime:
        Result := pExpected.TimeUnits = pGot.TimeUnits;
      pwTs:
        Result := (pExpected.Days = pGot.Days) and (pExpected.TimeUnits = pGot.TimeUnits);
      pwTsTz:
        Result := (pExpected.Days = pGot.Days) and (pExpected.TimeUnits = pGot.TimeUnits) and
          (pExpected.Zone = pGot.Zone);
      pwTimeTz:
        Result := (pExpected.TimeUnits = pGot.TimeUnits) and (pExpected.Zone = pGot.Zone);
      pwBytes, pwBlob, pwMemo:
        begin
          VA := ValueBytes(pExpected, pWire = pwMemo);
          VB := ValueBytes(pGot, pWire = pwMemo);
          Result := (Length(VA) = Length(VB)) and ((Length(VA) = 0) or CompareMem(@VA[0], @VB[0], Length(VA)));
        end;
    else
      Result := False;
    end;
  if not Result then
    pDetail := Format('expected %s, got %s', [Show(pExpected, pWire), Show(pGot, pWire)]);
end;

function Spec(const pName, pKind: string; const pColumns: TArray<TPipeModColumn>; pRows: Int64;
  const pExpected: TPmConfExpected; pCheckAll: Boolean): TPmConfTableSpec;
begin
  Result := Default(TPmConfTableSpec);
  Result.Name := pName;
  Result.Kind := pKind;
  Result.Columns := pColumns;
  for var VColumn in pColumns do
    if VColumn.Key then
      Result.Key := Result.Key + [VColumn.Name];
  Result.Rows := pRows;
  Result.Expected := pExpected;
  Result.CheckAll := pCheckAll;
end;

function ConnOf(const pKey, pValue: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair(pKey, pValue);
end;

{ ---- TPmConfFixture ---- }

procedure TPmConfFixture.Prepare(const pDir: string);
begin
  { generated in memory: nothing to write }
end;

function TPmConfFixture.FixtureFiles: TArray<string>;
begin
  Result := nil;
end;

function TPmConfFixture.RowRefusalConn(pRow: Integer): string;
begin
  Result := '';
end;

function TPmConfFixture.ExpectedWarnings: TArray<string>;
begin
  if FKind = 'paradox' then
    Result := ['W_FMTMEMO_RAW']
  else if FKind = 'excel' then
    Result := ['W_MIXED_COLUMN']
  else
    Result := nil;
end;

function TPmConfFixture.ExpectedImportWarnings: TArray<string>;
begin
  Result := nil;
end;

function TPmConfFixture.CliTables: TArray<string>;
begin
  Result := [KeyedTable];
  if BlobTable <> '' then
    Result := Result + [BlobTable];
  if EmptyTable <> '' then
    Result := Result + [EmptyTable];
end;

function TPmConfFixture.ImportChangesTypes(const pTable: string): Boolean;
begin
  Result := False;
end;

function TPmConfFixture.SampleColumns: TArray<TPipeModColumn>;
begin
  Result := PmConfSampleColumns;
end;

function TPmConfFixture.SampleRows: TArray<TPipeModRow>;
begin
  Result := PmConfSampleRows;
end;

function TPmConfFixture.NoKeyColumns: TArray<TPipeModColumn>;
begin
  Result := PmConfNoKeyColumns;
end;

function TPmConfFixture.NoKeyRows: TArray<TPipeModRow>;
begin
  Result := PmConfNoKeyRows;
end;

function TPmConfFixture.Table(const pName: string): TPmConfTableSpec;
begin
  for var VSpec in FTables do
    if VSpec.Name = pName then
      Exit(VSpec);
  raise EArgumentException.CreateFmt('conformance fixture %s has no table %s', [FKind, pName]);
end;

{ ---- the fake ---- }

{ ALLTYPES, re-derived from the PipeMod.FakeDriver header (the descriptor is the oracle, not the fake's code) }
function FakeAllTypes(pRow: Int64; pColumn: Integer): TPipeModValue;  // dl:ok cyclomatic-complexity@d143 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: one branch per column of the fake's ALLTYPES; mirrors the PipeMod.FakeDriver header line by line
const
  PLANES: array[0..3] of string = ('ascii', #$00E4#$00F6#$00FC, #$4E2D#$6587, #$D83D#$DE00);
var
  VDays: Int32;
  VUnits: Cardinal;
  VZone: string;
begin
  if (pColumn > 0) and (pRow >= NULL_FROM) and (((pRow - NULL_FROM) mod NON_KEY) + 1 = pColumn) then
    Exit(TPipeModValue.Null);
  VDays := BASE_DAY + Int32(pRow);
  VUnits := Cardinal((pRow * 7_654_321) mod UNITS_PER_DAY);  // dl:ok magic-literal@b53d, large-magic-number@b53d -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
  VZone := if Odd(pRow) then 'Europe/Berlin' else 'UTC';
  case pColumn of
    0: Result := TPipeModValue.OfInt(pRow);  // dl:ok case-magic-numbers@da67 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    1: Result := TPipeModValue.OfBool(Odd(pRow));  // dl:ok case-magic-numbers@407c -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    2: Result := TPipeModValue.OfInt(if pRow = 1 then Low(Smallint) else if pRow = 2 then High(Smallint) else pRow * 7);  // dl:ok magic-literal@286d, case-magic-numbers@286d -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    3: Result := TPipeModValue.OfInt(if pRow = 1 then Low(Integer) else if pRow = 2 then High(Integer) else pRow * 1_000_003);  // dl:ok large-magic-number@3094, case-magic-numbers@3094, magic-literal@3094 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    4: Result := TPipeModValue.OfInt(if pRow = 1 then Low(Int64) else if pRow = 2 then High(Int64) else  // dl:ok case-magic-numbers@3a99 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
      pRow * 10_000_000_019);  // dl:ok magic-literal@a058, large-magic-number@a058 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    5: Result := TPipeModValue.OfFloat(if pRow = 3 then Single(0.1) else Single(pRow * 0.5));  // dl:ok magic-literal@3f9f, case-magic-numbers@3f9f -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    6: Result := TPipeModValue.OfFloat(if pRow = 1 then 1e300 else Double(pRow / 3));  // dl:ok magic-literal@fb3b, case-magic-numbers@fb3b -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    7: Result := TPipeModValue.OfText(Format('%s%d.%.4d', [if Odd(pRow) then '-' else '', pRow * 12345,  // dl:ok large-magic-number@276d, case-magic-numbers@276d, magic-literal@276d -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
      pRow mod 10000]));  // dl:ok large-magic-number@3980, magic-literal@3980 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    8: Result := TPipeModValue.OfStamp(if pRow = 1 then 0 else if pRow = 2 then LAST_DAY else VDays, 0);  // dl:ok case-magic-numbers@bb74 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    9: Result := TPipeModValue.OfStamp(0, if pRow = 1 then 0 else if pRow = 2 then UNITS_PER_DAY - 1 else  // dl:ok case-magic-numbers@2493 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
      Cardinal((pRow * 1_234_567) mod UNITS_PER_DAY));  // dl:ok large-magic-number@9cdf, magic-literal@9cdf -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    10: Result := TPipeModValue.OfStamp(VDays, VUnits);  // dl:ok case-magic-numbers@1bb6 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    11: Result := TPipeModValue.OfStamp(VDays, VUnits, VZone);  // dl:ok case-magic-numbers@2e54 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    12: Result := TPipeModValue.OfStamp(0, VUnits, VZone);  // dl:ok case-magic-numbers@9049 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    13: Result := TPipeModValue.OfText(if pRow = 5 then '' else Format('row %d %s', [pRow, PLANES[pRow mod 4]]));  // dl:ok magic-literal@85bd, case-magic-numbers@85bd -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    14: Result := TPipeModValue.OfBytes(Seq(Integer(pRow mod 7), Integer(pRow mod 256)));  // dl:ok magic-literal@7983, case-magic-numbers@7983 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    15: Result := TPipeModValue.OfBytes(if pRow = 4 then nil else Seq(Integer(pRow * 3), Integer(pRow mod 256)));  // dl:ok magic-literal@9ed1, case-magic-numbers@9ed1 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
  else
    Result := TPipeModValue.OfText(Format('memo %d'#13#10'line2', [pRow]));
  end;
end;

function BigBlobValue(pRow: Int64; pColumn: Integer): TPipeModValue;
begin
  if pColumn = 0 then
    Exit(TPipeModValue.OfInt(pRow));
  case pRow of
    1: Result := TPipeModValue.OfBytes(BigBytes(BIG_BLOB));  // dl:ok case-magic-numbers@9d05 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    2: Result := TPipeModValue.OfBytes(nil);  // dl:ok case-magic-numbers@3f05 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    3: Result := TPipeModValue.Null;  // dl:ok case-magic-numbers@9858 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    4: Result := TPipeModValue.OfBytes(BigBytes(OVER_INLINE));  // dl:ok case-magic-numbers@8a6a -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
  else
    Result := TPipeModValue.OfBytes(BigBytes(INLINE_EDGE));
  end;
end;

function HugeValue(pRow: Int64; pColumn: Integer): TPipeModValue;
var
  VPad: string;
begin
  VPad := StringOfChar(Char(Ord('a') + pRow mod LETTERS), PAD_LEN);
  Result := if pColumn = 0 then TPipeModValue.OfInt(pRow) else TPipeModValue.OfText(VPad);
end;

function UnicodeValue(pRow: Int64; pColumn: Integer): TPipeModValue;
const
  TEXTS: array[1..6] of string = ('A', #$00E9, #$4E2D, #$D83D#$DE00, #$DBFF#$DFFF, 'A'#$00E9#$4E2D#$D83D#$DE00);
begin
  if not InRange(pRow, Low(TEXTS), High(TEXTS)) then
    raise EArgumentOutOfRangeException.CreateFmt('UNICODE has no row %d', [pRow]);
  Result := if pColumn = 0 then TPipeModValue.OfInt(pRow) else TPipeModValue.OfText(TEXTS[pRow]);
end;

function NoKeyValue(pRow: Int64; pColumn: Integer): TPipeModValue;
begin
  Result := if pColumn = 0 then TPipeModValue.OfInt(pRow * 10) else TPipeModValue.OfText(Format('n%d', [pRow]));  // dl:ok magic-literal@dfe6 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
end;

constructor TPmConfFakeFixture.Create(pHugeRows: Int64);
begin
  inherited Create;
  FKind := 'fake';
  FHugeRows := pHugeRows;
  FTables := [
    Spec('ALLTYPES', 'table', [PmConfColumn('ID', pwI32, True), PmConfColumn('C_BOOL', pwBool),
      PmConfColumn('C_I16', pwI16), PmConfColumn('C_I32', pwI32), PmConfColumn('C_I64', pwI64),
      PmConfColumn('C_F32', pwF32), PmConfColumn('C_F64', pwF64), PmConfColumn('C_DEC', pwDec),
      PmConfColumn('C_DATE', pwDate), PmConfColumn('C_TIME', pwTime), PmConfColumn('C_TS', pwTs),
      PmConfColumn('C_TSTZ', pwTsTz), PmConfColumn('C_TIMETZ', pwTimeTz), PmConfColumn('C_TEXT', pwText),
      PmConfColumn('C_BYTES', pwBytes), PmConfColumn('C_BLOB', pwBlob), PmConfColumn('C_MEMO', pwMemo)], 50,
      FakeAllTypes, True),
    Spec('BIGBLOB', 'table', [PmConfColumn('ID', pwI32, True), PmConfColumn('DATA', pwBlob)], 5, BigBlobValue, True),
    Spec('HUGE', 'table', [PmConfColumn('ID', pwI64, True), PmConfColumn('PAD', pwText)], pHugeRows, HugeValue, False),
    Spec('UNICODE', 'table', [PmConfColumn('ID', pwI32, True), PmConfColumn('T', pwText)], 6, UnicodeValue, True),
    Spec('NOKEY', 'table', [PmConfColumn('A', pwI32), PmConfColumn('B', pwText)], 5, NoKeyValue, True),
    Spec('EMPTY', 'table', [PmConfColumn('ID', pwI32, True)], 0, NoKeyValue, True),
    Spec('UNSUP', 'table', [PmConfColumn('ID', pwI32, True), PmConfColumn('ARR', pwUnsupported)], 2, nil, False)];
  FKeyedTable := 'ALLTYPES';
  FBlobTable := 'BIGBLOB';
  FBigTable := 'HUGE';
  FNoKeyTable := 'NOKEY';
  FEmptyTable := 'EMPTY';
  FUnsupportedTable := 'UNSUP';
end;

function TPmConfFakeFixture.ReadConn: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('huge_rows', TJSONNumber.Create(FHugeRows));
end;

function TPmConfFakeFixture.WriteConn(const pDir: string): TJSONObject;
begin
  Result := ConnOf('target_dir', pDir);
end;

function TPmConfFakeFixture.ReadBackConn(const pDir: string): TJSONObject;
begin
  Result := ConnOf('target_dir', pDir);
  Result.AddPair('fixture', TJSONBool.Create(False));
end;

function TPmConfFakeFixture.BadOpenConn(const pPath: string): TJSONObject;
begin
  Result := ConnOf('target_dir', pPath);
end;

function TPmConfFakeFixture.RowRefusalConn(pRow: Integer): string;
begin
  Result := Format('{"reject_row_at":%d}', [pRow]);
end;

{ ---- the CSV fixture ---- }

const
  TYPES_HEADER = 'ID,C_BOOL,C_I64,C_F64,C_DEC,C_DATE,C_TIME,C_TS,C_TEXT,C_BYTES,C_BLOB,C_MEMO';

{ the literal rows of TYPES.csv; row 4 is unquoted on purpose, row 3 is NULL in every non-key column }
function TypesCsv: string;
begin
  Result := TYPES_HEADER + CRLF +
    '"1","True","-9223372036854775808","0.5","-12345.6789","0001-01-01","00:00:00.000","2000-02-29 23:59:59.9999",' +
    '"plain","base64:AAEC","base64:","line1' + CRLF + 'line2"' + CRLF +
    '"2","False","9223372036854775807","-2.25","0","9999-12-31","23:59:59.999","1970-01-01 00:00:00.000",' +
    '"with ""quote"", comma","base64:/w==","base64:AQIDBA==",""' + CRLF +
    '"3",,,,,,,,,,,' + CRLF +
    '4,1,0,1024,1E+5,2024-02-29,12:34:56.7891,2024-12-31 12:00:00.5,"'#$00E4#$4E2D#$D83D#$DE00'",base64:,' +
    'base64:AA==,"multi'#10'line"' + CRLF +
    '"5","false","-1","-0.5","-0.001","1999-12-31","01:02:03.004","2000-01-01 00:00:00.000","","base64:AAAA",' +
    '"base64:","x"' + CRLF +
    '"6","TRUE","123456789012","3.5","99999999999999999999999.99999","2000-01-01","00:00:01.000",' +
    '"2000-01-01 00:00:01.000","tab'#9'and;semicolon","base64:AQ==","base64:AQIDBAUGBwgJCg==","emoji '#$D83D#$DE00'"' +
    CRLF;
end;

{ C_BYTES of TYPES.csv: base64 AAEC / /w== / NULL / '' / AAAA / AQ== }
function CsvBytes(pRow: Int64): TBytes;
begin
  case pRow of
    1: Result := TBytes.Create(0, 1, 2);  // dl:ok case-magic-numbers@e30c -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    2: Result := TBytes.Create($FF);  // dl:ok case-magic-numbers@3e0a, magic-literal@3e0a -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    5: Result := TBytes.Create(0, 0, 0);  // dl:ok case-magic-numbers@b132 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    6: Result := TBytes.Create(1);  // dl:ok case-magic-numbers@de07 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
  else
    Result := nil;
  end;
end;

{ C_BLOB of TYPES.csv: '' / AQIDBA== / NULL / AA== / '' / AQIDBAUGBwgJCg== }
function CsvBlob(pRow: Int64): TBytes;
begin
  case pRow of
    2: Result := TBytes.Create(1, 2, 3, 4);  // dl:ok case-magic-numbers@630f, magic-literal@630f -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    4: Result := TBytes.Create(0);  // dl:ok case-magic-numbers@5506 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    6: Result := Seq(10, 1);  // dl:ok case-magic-numbers@ba28, magic-literal@ba28 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
  else
    Result := nil;
  end;
end;

{ expected values of TYPES.csv (days are counted from 0001-01-01 by hand: 1970-01-01 = 719162, 2000-01-01 = 730119) }
function CsvTypes(pRow: Int64; pColumn: Integer): TPipeModValue;
const
  BOOLS: array[1..6] of Boolean = (True, False, False, True, False, True);
  I64S: array[1..6] of Int64 = (Low(Int64), High(Int64), 0, 0, -1, 123_456_789_012);
  F64S: array[1..6] of Double = (0.5, -2.25, 0, 1024, -0.5, 3.5);
  DECS: array[1..6] of string = ('-12345.6789', '0', '', '1E+5', '-0.001', '99999999999999999999999.99999');
  DATES: array[1..6] of Int32 = (0, LAST_DAY, 0, 738944, 730118, 730119);
  TIMES: array[1..6] of Cardinal = (0, 863_999_990, 0, 452_967_891, 37_230_040, 10_000);
  TS_DAYS: array[1..6] of Int32 = (730178, 719162, 0, 739250, 730119, 730119);
  TS_UNITS: array[1..6] of Cardinal = (863_999_999, 0, 0, 432_005_000, 0, 10_000);
  TEXTS: array[1..6] of string = ('plain', 'with "quote", comma', '', #$00E4#$4E2D#$D83D#$DE00, '',
    'tab'#9'and;semicolon');
  MEMOS: array[1..6] of string = ('line1'#13#10'line2', '', '', 'multi'#10'line', 'x', 'emoji '#$D83D#$DE00);
begin
  if not InRange(pRow, Low(BOOLS), High(BOOLS)) then
    raise EArgumentOutOfRangeException.CreateFmt('TYPES has no row %d', [pRow]);
  if pColumn = 0 then
    Exit(TPipeModValue.OfInt(pRow));
  if pRow = 3 then  // dl:ok magic-literal@28ce -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    Exit(TPipeModValue.Null);
  case pColumn of
    1: Result := TPipeModValue.OfBool(BOOLS[pRow]);  // dl:ok case-magic-numbers@5b0a -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    2: Result := TPipeModValue.OfInt(I64S[pRow]);  // dl:ok case-magic-numbers@8174 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    3: Result := TPipeModValue.OfFloat(F64S[pRow]);  // dl:ok case-magic-numbers@69f3 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    4: Result := TPipeModValue.OfText(DECS[pRow]);  // dl:ok case-magic-numbers@1ba6 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    5: Result := TPipeModValue.OfStamp(DATES[pRow], 0);  // dl:ok case-magic-numbers@eaeb -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    6: Result := TPipeModValue.OfStamp(0, TIMES[pRow]);  // dl:ok case-magic-numbers@a353 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    7: Result := TPipeModValue.OfStamp(TS_DAYS[pRow], TS_UNITS[pRow]);  // dl:ok case-magic-numbers@a23f -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    8: Result := TPipeModValue.OfText(TEXTS[pRow]);  // dl:ok case-magic-numbers@8cb3 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    9: Result := TPipeModValue.OfBytes(CsvBytes(pRow));  // dl:ok case-magic-numbers@e8ca -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    10: Result := TPipeModValue.OfBytes(CsvBlob(pRow));  // dl:ok case-magic-numbers@8185 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
  else
    Result := TPipeModValue.OfText(MEMOS[pRow]);
  end;
end;

function CsvNoKey(pRow: Int64; pColumn: Integer): TPipeModValue;
begin
  if pColumn = 0 then
    Exit(TPipeModValue.OfText(IntToStr(pRow * 10)));  // dl:ok magic-literal@b1f2 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
  case pRow of
    3: Result := TPipeModValue.Null;  // dl:ok case-magic-numbers@9858 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    4: Result := TPipeModValue.OfText('');  // dl:ok case-magic-numbers@8d97 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
  else
    Result := TPipeModValue.OfText(Format('n%d', [pRow]));
  end;
end;

function HugeBlobValue(pRow: Int64; pColumn: Integer): TPipeModValue;
begin
  Result := if pColumn = 0 then TPipeModValue.OfInt(pRow) else TPipeModValue.OfBytes(BigBytes(HUGE_BLOB));
end;

function TextColumn(const pName: string): TPipeModColumn;
begin
  Result := PmConfColumn(pName, pwText);
  Result.Nullable := True;
end;

constructor TPmConfCsvFixture.Create(pBigRows: Int64);
begin
  inherited Create;
  FKind := 'csv';
  FBigRows := pBigRows;
  FTables := [
    Spec('TYPES', 'file', [PmConfColumn('ID', pwI32, True), PmConfColumn('C_BOOL', pwBool),
      PmConfColumn('C_I64', pwI64), PmConfColumn('C_F64', pwF64), PmConfColumn('C_DEC', pwDec),
      PmConfColumn('C_DATE', pwDate), PmConfColumn('C_TIME', pwTime), PmConfColumn('C_TS', pwTs),
      PmConfColumn('C_TEXT', pwText), PmConfColumn('C_BYTES', pwBytes), PmConfColumn('C_BLOB', pwBlob),
      PmConfColumn('C_MEMO', pwMemo)], 6, CsvTypes, True),
    Spec('NOKEY', 'file', [TextColumn('A'), TextColumn('B')], 5, CsvNoKey, True),
    Spec('EMPTY', 'file', [PmConfColumn('ID', pwI32, True)], 0, CsvNoKey, True),
    Spec('BIGBLOB', 'file', [PmConfColumn('ID', pwI32, True), PmConfColumn('DATA', pwBlob)], 5, BigBlobValue, True),
    Spec('HUGEBLOB', 'file', [PmConfColumn('ID', pwI32, True), PmConfColumn('DATA', pwBlob)], 1, HugeBlobValue, False),
    Spec('BIG', 'file', [PmConfColumn('ID', pwI64, True), PmConfColumn('PAD', pwText)], pBigRows, HugeValue, False)];
  FKeyedTable := 'TYPES';
  FBlobTable := 'BIGBLOB';
  FHugeBlobTable := 'HUGEBLOB';
  FBigTable := 'BIG';
  FNoKeyTable := 'NOKEY';
  FEmptyTable := 'EMPTY';
  FUnsupportedTable := '';
end;

procedure WriteText(const pPath, pText: string);
var
  VBytes: TBytes;
  VStream: TFileStream;
begin
  VBytes := TEncoding.UTF8.GetBytes(pText);
  VStream := TFileStream.Create(pPath, fmCreate);
  try
    if Length(VBytes) > 0 then
      VStream.WriteBuffer(VBytes[0], Length(VBytes));
  finally
    VStream.Free;
  end;
end;

function Base64Field(const pBytes: TBytes): string;
var
  VEncoding: TBase64Encoding;
begin
  VEncoding := TBase64Encoding.Create(0);
  try
    Result := '"base64:' + VEncoding.EncodeBytesToString(pBytes) + '"';
  finally
    VEncoding.Free;
  end;
end;

{ HUGEBLOB.csv: one row whose blob is BigBytes(HUGE_BLOB), written piece by piece (never whole in the tester) }
procedure WriteHugeBlob(const pPath: string);
var
  VStream: TFileStream;
  VEncoding: TBase64Encoding;
  VPiece, VText: TBytes;
  VDone: Int64;
  VLen: Integer;
begin
  VStream := TFileStream.Create(pPath, fmCreate);
  VEncoding := TBase64Encoding.Create(0);
  try
    VText := TEncoding.ASCII.GetBytes('ID,DATA' + CRLF + '"1","base64:');
    VStream.WriteBuffer(VText[0], Length(VText));
    VDone := 0;
    while VDone < HUGE_BLOB do
    begin
      VLen := Integer(Min(Int64(HUGE_PIECE), HUGE_BLOB - VDone));
      VPiece := BigBytes(VLen);
      VText := VEncoding.Encode(VPiece);
      VStream.WriteBuffer(VText[0], Length(VText));
      Inc(VDone, VLen);
    end;
    VText := TEncoding.ASCII.GetBytes('"' + CRLF);
    VStream.WriteBuffer(VText[0], Length(VText));
  finally
    VEncoding.Free;
    VStream.Free;
  end;
end;

procedure WriteBig(const pPath: string; pRows: Int64);
var
  VStream: TFileStream;
  VBuilder: TStringBuilder;
  VBytes: TBytes;

  procedure Spill;
  begin
    VBytes := TEncoding.UTF8.GetBytes(VBuilder.ToString);
    if Length(VBytes) > 0 then
      VStream.WriteBuffer(VBytes[0], Length(VBytes));
    VBuilder.Clear;
  end;

begin
  VStream := TFileStream.Create(pPath, fmCreate);
  VBuilder := TStringBuilder.Create;
  try
    VBuilder.Append('ID,PAD' + CRLF);
    for var r := 1 to pRows do
    begin
      VBuilder.Append('"').Append(r).Append('","').Append(StringOfChar(Char(Ord('a') + r mod LETTERS), PAD_LEN))
        .Append('"' + CRLF);
      if VBuilder.Length >= WRITE_CHUNK then
        Spill;
    end;
    Spill;
  finally
    VBuilder.Free;
    VStream.Free;
  end;
end;

function ExportEntry(const pSpec: TPmConfTableSpec): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', pSpec.Name);
  Result.AddPair('columns', PmColumnsToJson(pSpec.Columns));
  Result.AddPair('key', PmStrArrayJson(pSpec.Key));
end;

procedure TPmConfCsvFixture.Prepare(const pDir: string);
var
  VRoot: TJSONObject;
  VList: TJSONArray;
begin
  FDir := pDir;
  TDirectory.CreateDirectory(pDir);
  WriteText(TPath.Combine(pDir, 'TYPES.csv'), TypesCsv);
  WriteText(TPath.Combine(pDir, 'NOKEY.csv'), 'A,B' + CRLF + '"10","n1"' + CRLF + '"20","n2"' + CRLF + '"30",' + CRLF +
    '"40",""' + CRLF + '"50","n5"' + CRLF);
  WriteText(TPath.Combine(pDir, 'EMPTY.csv'), 'ID' + CRLF);
  WriteText(TPath.Combine(pDir, 'BIGBLOB.csv'), 'ID,DATA' + CRLF + '"1",' + Base64Field(BigBytes(BIG_BLOB)) + CRLF +
    '"2","base64:"' + CRLF + '"3",' + CRLF + '"4",' + Base64Field(BigBytes(OVER_INLINE)) + CRLF + '"5",' +
    Base64Field(BigBytes(INLINE_EDGE)) + CRLF);
  WriteHugeBlob(TPath.Combine(pDir, 'HUGEBLOB.csv'));
  WriteBig(TPath.Combine(pDir, 'BIG.csv'), FBigRows);
  { export.json types every table except NOKEY (a loose file: every column text) }
  VRoot := TJSONObject.Create;
  try
    VRoot.AddPair('format', 'dl-data export 1');
    VList := TJSONArray.Create;
    VRoot.AddPair('tables', VList);
    for var VSpec in FTables do
      if VSpec.Name <> NoKeyTable then
        VList.AddElement(ExportEntry(VSpec));
    WriteText(TPath.Combine(pDir, 'export.json'), VRoot.ToJSON);
  finally
    VRoot.Free;
  end;
end;

function TPmConfCsvFixture.ReadConn: TJSONObject;
begin
  Result := ConnOf('directory', FDir);
end;

function TPmConfCsvFixture.WriteConn(const pDir: string): TJSONObject;
begin
  Result := ConnOf('directory', pDir);
end;

function TPmConfCsvFixture.ReadBackConn(const pDir: string): TJSONObject;
begin
  Result := ConnOf('directory', pDir);
end;

function TPmConfCsvFixture.BadOpenConn(const pPath: string): TJSONObject;
begin
  Result := ConnOf('directory', pPath);
end;

function TPmConfCsvFixture.FixtureFiles: TArray<string>;
begin
  Result := if FDir = '' then nil else TDirectory.GetFiles(FDir, '*', TSearchOption.soAllDirectories);
end;

{ ---- write samples ---- }

function PmConfSampleColumns: TArray<TPipeModColumn>;
begin
  Result := [PmConfColumn('ID', pwI32, True), PmConfColumn('T', pwText), PmConfColumn('B', pwBlob),
    PmConfColumn('D', pwDec), PmConfColumn('S', pwTs), PmConfColumn('F', pwF64), PmConfColumn('M', pwMemo)];
end;

function PmConfSampleRows: TArray<TPipeModRow>;
var
  VBlob: TPipeModValue;
begin
  Result := nil;
  for var r := 1 to 9 do  // dl:ok magic-literal@05f7 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
  begin
    VBlob := if r = 5 then TPipeModValue.OfBytes(Seq(SAMPLE_BLOB, r)) else if r = 3 then TPipeModValue.OfBytes(nil)  // dl:ok magic-literal@a10a -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
      else TPipeModValue.OfBytes(Seq(r, r));
    Result := Result + [[TPipeModValue.OfInt(r), if r = 2 then TPipeModValue.Null else
      TPipeModValue.OfText('t' + IntToStr(r) + #$00FC), VBlob, TPipeModValue.OfText(Format('%d.%.2d', [r * 100, r])),  // dl:ok magic-literal@7a4e -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
      TPipeModValue.OfStamp(BASE_DAY + r, Cardinal(r) * 10000), TPipeModValue.OfFloat(r * 0.25),  // dl:ok magic-literal@873c, large-magic-number@873c -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
      TPipeModValue.OfText('m' + IntToStr(r) + #13#10'x')]];
  end;
end;

function PmConfNoKeyColumns: TArray<TPipeModColumn>;
begin
  Result := [PmConfColumn('A', pwI32), PmConfColumn('B', pwText)];
end;

function PmConfNoKeyRows: TArray<TPipeModRow>;
begin
  Result := nil;
  for var r := 1 to 7 do  // dl:ok magic-literal@3c3d -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
    Result := Result + [[TPipeModValue.OfInt(r * 11), TPipeModValue.OfText('k' + IntToStr(r))]];  // dl:ok magic-literal@ab8b -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: fixture literal -- the expected value IS the literal (SPEC 7: expected values are literals of the test, never read through the module)
end;

end.
