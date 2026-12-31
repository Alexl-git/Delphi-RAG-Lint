unit DRagLint.FieldRepo.OrmTestGen;

{ drag-lint 1.66 lane ORMT2-C (ORM redo T11): `repo gen-orm-tests` -- one DUnitX test unit per table that sends a
  filled Tmc<T> through the BinWrite / BinRead pair `repo gen-orm` writes (DB-RAD regions 18 / 19) and compares the
  two objects column by column. It is built on the seam of ORMT2-A: TOrmGenerator.BinFields lists the columns in
  wire order with their TOrmBinKind, so a generated test covers exactly the columns region 19 streams. The test
  reaches the protected BinWrite / BinRead through a class of its own (Tmc<T>Access = class(Tmc<T>)), so it runs
  against the hand-written prototype of ORM3 uFOLDERS / uINSPRSLT as well as against the generated pair.
  1.67 lane ORM167 (T11 rest): the same unit also tests the MStreams Writer / Reader (regions 10 / 11), the TComponent
  stream, Assign and the interface Assign (regions 4 / 5: every column, no shared object) and Initialize (region 3);
  a second unit per keyed table, Test.ServerLoad.<T>.pas, tests TDataService_<T>_SERVER.Load: a miss leaves the object
  unchanged, and NULL columns stay NULL through Load and Save.
  1.67 ORM167 (ORMGEN7, lint-clean output): the fixture values are named constants, doubles / timestamps compare bit
  for bit (CompareMem), the SQL of a SERVER test is constant, and the one finding that is right to stay carries an
  emitted dl:ok (a routine of a wide table longer than the method-too-long limit: one or two lines per column).
  2.17: a new unit declares one variable per line; a unit on disk keeps the form it has (HasOldForm). }

interface

uses
  System.Classes,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.DomainBind,
  DRagLint.FieldRepo.OrmGen,
  DRagLint.FieldRepo.OrmStreamForm;

/// <summary>Plans repo gen-orm-tests: per table, one DUnitX unit Test.BinRoundTrip.&lt;T&gt;.pas and, for a table
/// with a key, one unit Test.ServerLoad.&lt;T&gt;.pas, in pTestsDir.
/// Test.BinRoundTrip.&lt;T&gt; holds the fixture class TOrmFixture&lt;T&gt; (Fill: every stored column of Tmc&lt;T&gt; gets a
/// named value of its own, characters above 127 in strings and lists; FirstDiff: the first column, in BinWrite order,
/// whose values differ, doubles and timestamps bit for bit) -- in the interface section when the table also gets a
/// SERVER test, which uses it -- and two fixtures. TBinRoundTrip&lt;T&gt;Tests: FilledRoundTrip (BinWrite -> BinRead
/// equal, whole stream read), DefaultsOverwriteFilled (an object at its Initialize defaults read over a filled one),
/// TruncatedStreamRaises (a stream one byte short raises) and FirstDiffNamesEachColumn (the control: each column
/// changed on its own is the one FirstDiff names). TOrmObject&lt;T&gt;Tests (1.67): MStreamsRoundTrip (Writer -> Reader,
/// regions 10 / 11), ComponentRoundTrip (TStream.WriteComponent -> ReadComponent), AssignCopiesEveryColumn and
/// AssignSharesNoObject (region 4), AssignInterfaceIsDeepCopy (region 5, the Assign overload that takes Imc&lt;T&gt;) and
/// InitializeResetsEveryColumn (region 3). A table without a stored column gets one test, NoStoredColumnStreamsNothing.
/// Test.ServerLoad.&lt;T&gt; (1.67): TServerLoad&lt;T&gt;Tests with LoadMissLeavesObjectUnchanged and, when the table has a
/// nullable column outside the key, NullSurvivesLoadSave (category OrmNull: owner decision H6 is open, so a project can
/// exclude it until then).</summary>
/// <param name="pRepo">Open repository; only read.</param>
/// <param name="pTestsDir">Folder the test units are planned in (the verb checks that it exists).</param>
/// <param name="pTables">Table names as stored; empty = every table of the repository.</param>
/// <param name="pSkipped">Receives '&lt;file&gt;: column &lt;C&gt; has no Binary form (VAR_TYPE &lt;V&gt;); ...' for a table
/// with a column region 19 cannot stream (its u unit does not compile either; no unit is planned for that table), and
/// '&lt;file&gt;: no SERVER Load test: ...' for a table without a key or with a key column of another kind than an
/// integer or a string.</param>
/// <param name="pDomainBinds">Domain bindings of this run; each replaces the saved one of its domain; nil = the saved ones.</param>
/// <param name="pForm">Switches for the form of the generated code (TOrmFormOptions); [] = the form used before the switches.</param>
/// <returns>One entry per planned unit, new, changed or unchanged against the file on disk (OrmPlanFile).</returns>
/// <exception cref="EOrmGenError">A name in pTables is not a table of the repository.</exception>
/// <remarks>
/// A unit that is not on disk declares one variable per line (2.17, rule grouped-declaration) and its NullSurvivesLoadSave is short enough
/// for duplicate-code; a unit on disk in the older form is planned in that form, so generating it again changes nothing. Delete the file to
/// get the new form.
/// The units name the registry enumerations' unit MSCTYPES (as gen-orm does) when the table has an enumeration
/// column, uMicBinaryStream, MStreams, i&lt;T&gt; and u&lt;T&gt;; they are 7-bit ASCII and no line is longer than the
/// SQL wrap width plus its indent. An enumeration is filled with its High value and changed to its Low value by the
/// control, so a one-value enumeration fails FirstDiffNamesEachColumn.
/// Test.ServerLoad.&lt;T&gt; names u&lt;T&gt;_SERVER (repo gen-dataservice) and uOrmTestDb, a unit of the test project that
/// supplies OrmTestThreadStorage: IThreadStorage and OrmTestLog: IABZLoggingSys on a TEST database: the server tests
/// save, update and delete the row of the key TOrmFixture&lt;T&gt;.Fill sets.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DataServiceGen.PlanVerb (DRagLint.FieldRepo.DataServiceGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.DomainBind.LoadDomainBinds, DRagLint.FieldRepo.DomainBind.MergeDomainBinds, DRagLint.FieldRepo.OrmGen.CheckedTables, DRagLint.FieldRepo.OrmGen.OrmPlanFile, DRagLint.FieldRepo.OrmGen.RefuseTable, DRagLint.FieldRepo.OrmGen.TOrmGenerator.BinFields, DRagLint.FieldRepo.OrmGen.TOrmGenerator.Create, DRagLint.FieldRepo.OrmGen.TOrmGenerator.EscapeKeywords, DRagLint.FieldRepo.OrmGen.TOrmGenerator.LoadTable, DRagLint.FieldRepo.OrmGen.TOrmGenerator.SetDomainBinds (+8 more)</para>
/// <seealso cref="DRagLint.FieldRepo.DomainBind.LoadDomainBinds"/>
/// <seealso cref="DRagLint.FieldRepo.DomainBind.MergeDomainBinds"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.CheckedTables"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.OrmPlanFile"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.RefuseTable"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlanGenOrmTests(pRepo: TFDConnection; const pTestsDir: string; const pTables: TArray<string>;
  pSkipped: TStrings; const pDomainBinds: TArray<TOrmDomainBind> = nil; pForm: TOrmFormOptions = []): TArray<TOrmFileChange>;  // dl:ok default-parameter@114f -- REVIEWED 2026-12-24 SELFLZ26: trailing default keeps the callers without domain bindings unchanged

implementation

uses
  DRagLint.FieldRepo.OrmNames,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DRagLint.Core.Encoding,
  DRagLint.Lint.ReviewMarker,
  DRagLint.Lint.RuleCatalog, // dl:unit DRagLint.Lint.RuleCatalog accepted -- the default limit of method-too-long has one source
  DRagLint.Lint.MarkerHash;

const
  { the unit (and file) name of a test: prefix + the table identifier + extension }
  TEST_UNIT_PREFIX = 'Test.BinRoundTrip.';
  SERVER_TEST_UNIT_PREFIX = 'Test.ServerLoad.';
  TEST_FILE_EXT = '.pas';
  { the units a test names besides u<T>: the registry enumerations (gen-orm names the same unit), the ORM3 binary
    writer / reader, the MStreams stream of regions 10 / 11, the interfaces of the data services and the test
    project's own database unit (1.67) }
  TEST_ENUM_UNIT = 'MSCTYPES';
  TEST_BIN_UNIT = 'uMicBinaryStream';
  TEST_MSTREAMS_UNIT = 'MStreams';
  TEST_SERVICE_INTF_UNIT = 'IuMicObject';
  TEST_DB_UNIT = 'uOrmTestDb';
  SERVER_UNIT_SUFFIX = '_SERVER';
  { the category of the NULL test: a project excludes it while owner decision H6 (NULL semantics) is open }
  NULL_TEST_CATEGORY = 'OrmNull';
  { the fixture values. Column pIndex (0-based, BinWrite order) gets BASE + pIndex (SPREAD keeps it in range), so two
    columns of one type never hold the same value and a BinRead that swaps them is caught }
  FILL_INT32_BASE = 1000;
  FILL_INT64_BASE: Int64 = 9_000_000_000;
  FILL_SMALL_BASE = -1000;
  FILL_BYTE_BASE = 200;
  FILL_BYTE_SPREAD = 50;
  FILL_DOUBLE_BASE = 10;
  FILL_BCD_BASE = 12345;
  FILL_DAY_SPREAD = 28;
  FILL_MINUTE_SPREAD = 60;
  FILL_BYTES_LAST = 250;
  FILL_STREAM_SPREAD = 200;
  FILL_PICTURE_WIDTH = 3;
  FILL_PICTURE_SPREAD = 8;
  { a digit group of a long integer literal (1_000_000, the unreadable-literal rule) }
  DIGIT_GROUP = 3;
  { the comparison FirstDiff makes for a column of each kind: True when the two values are the same; %0:s = the column }
  SAME_EXPR: array [TOrmBinKind] of string = ('pA.%0:s = pB.%0:s', 'pA.%0:s = pB.%0:s', 'pA.%0:s = pB.%0:s',
    'pA.%0:s = pB.%0:s', 'pA.%0:s = pB.%0:s', 'SameDouble(pA.%0:s, pB.%0:s)', 'SameDouble(pA.%0:s, pB.%0:s)',
    'pA.%0:s = pB.%0:s', 'pA.%0:s.Text = pB.%0:s.Text', 'SameStamp(pA.%0:s, pB.%0:s)',
    'SameStampOffset(pA.%0:s, pB.%0:s)', 'BcdCompare(pA.%0:s, pB.%0:s) = 0', 'SameBytes(pA.%0:s, pB.%0:s)',
    'SameStream(pA.%0:s, pB.%0:s)', 'SamePicture(pA.%0:s, pB.%0:s)', 'pA.%0:s = pB.%0:s', '');
  { the statement that moves column %0:s of object %2:s off its filled value (to zero / empty); %1:s = the
    enumeration type }
  CHANGE_STMT: array [TOrmBinKind] of string = ('%2:s.%0:s:= 0;', '%2:s.%0:s:= 0;', '%2:s.%0:s:= 0;', '%2:s.%0:s:= 0;',
    '%2:s.%0:s:= False;', '%2:s.%0:s:= 0;', '%2:s.%0:s:= 0;', '%2:s.%0:s:= '''';', '%2:s.%0:s.Clear;',
    '%2:s.%0:s:= NullSQLTimeStamp;', '%2:s.%0:s:= NullSQLTimeStampOffset;', '%2:s.%0:s:= NullBcd;', '%2:s.%0:s:= nil;',
    '%2:s.%0:s.Clear;', '%2:s.%0:s.Assign(nil);', '%2:s.%0:s:= Low(%1:s);', '');
  { the key kinds a SERVER test binds as a Variant parameter }
  SERVER_KEY_KINDS = [obkInt32, obkInt64, obkSmallInt, obkByte, obkUStr];
  { the checks a test makes after an object was read back into B }
  CHECK_EQUAL_MSG = '    Assert.AreEqual('''', Diff, ''first column that differs: '' + Diff);';
  { the most text a wrapped string constant of a generated unit holds per line }
  WRAP_WIDTH = 96;
  { the reasons of the dl:ok markers the generator writes }
  REASON_LONG = 'REVIEWED 2026-12-27 by the drag-lint ORM test generator (gen-orm-tests, 1.67 ORM167): one or two lines per ' +
    'stored column of a wide table, in BinWrite order -- splitting the routine would only hide the column list';

function HasKind(const pFields: TArray<TOrmBinField>; pKind: TOrmBinKind): Boolean;
var
  Field: TOrmBinField;
begin
  Result:= False;
  for Field in pFields do
    if Field.Kind = pKind then
      Exit(True);
end;

procedure AddLines(pLines: TStrings; const pText: array of string);
var
  S: string;
begin
  for S in pText do
    pLines.Add(S);
end;

{ pValue with a '_' between digit groups (9_000_000_001) }
function DigitGroups(pValue: Int64): string;
var
  I: Integer;
begin
  Result:= IntToStr(Abs(pValue));
  I:= Length(Result) - DIGIT_GROUP;
  while I > 0 do
  begin
    Insert('_', Result, I + 1);
    Dec(I, DIGIT_GROUP);
  end;
  if pValue < 0 then
    Result:= '-' + Result;
end;

{ 2.6 ORMBIND26: True when the column's domain gives the property a type of its own (StoredName holds the stored value) }
function IsConverted(const pField: TOrmBinField): Boolean;
begin
  Result:= pField.StoredName <> pField.Name;
end;

{ 2.6 ORMBIND26: the comparison of a column: by its kind; a converted column by its stored value AND the compare routine of its
  domain, a plain one with a routine by that routine alone }
function SameExpr(const pField: TOrmBinField): string;
begin
  Result:= Format(SAME_EXPR[pField.Kind], [pField.StoredName]);
  if pField.SameRef = '' then
    Exit;
  var Bound: string:= Format('%s(pA.%s, pB.%1:s)', [BindRefName(pField.SameRef), pField.Name]);
  Result:= if IsConverted(pField) then Result + ' and ' + Bound else Bound;
end;

{ the ISO 8601 text of the value of a date / time column (TDate, TTime, TDateTime, a timestamp) }
function DateText(const pField: TOrmBinField; pIndex: Integer): string;
begin
  case pField.Kind of
    obkTimeStamp: Result:= Format('2025-07-%.2dT09:10:11', [1 + pIndex mod FILL_DAY_SPREAD]);
    obkTimeStampOffset: Result:= Format('2024-02-%.2dT00:00:00', [1 + pIndex mod FILL_DAY_SPREAD]);
  else
    if SameText(pField.VarType, 'TDate') then
      Result:= Format('2026-01-%.2d', [1 + pIndex mod FILL_DAY_SPREAD])
    else if SameText(pField.VarType, 'TTime') then
      Result:= Format('2026-01-01T13:%.2d:05', [pIndex mod FILL_MINUTE_SPREAD])
    else
      Result:= Format('2026-01-%.2dT03:%.2d:05.006', [1 + pIndex mod FILL_DAY_SPREAD, pIndex mod FILL_MINUTE_SPREAD]);
  end;
end;

{ True when the fixture value of the column is a named constant FIX_<column> }
function HasFixConst(const pField: TOrmBinField): Boolean;
begin
  Result:= pField.Kind in [obkInt32, obkInt64, obkSmallInt, obkByte, obkDouble, obkDateTime, obkTimeStamp,
    obkTimeStampOffset, obkBcd, obkBytes, obkStream, obkPicture];
end;

{ the declaration of FIX_<column>, the fixture value of column pIndex }
function FixConstLine(const pField: TOrmBinField; pIndex: Integer): string;
var
  N: string;
begin
  N:= '  FIX_' + pField.Name;
  case pField.Kind of
    obkInt32: Result:= Format('%s = %d;', [N, FILL_INT32_BASE + pIndex]);
    obkInt64: Result:= Format('%s = %s;', [N, DigitGroups(FILL_INT64_BASE + pIndex)]);
    obkSmallInt: Result:= Format('%s = %d;', [N, FILL_SMALL_BASE - pIndex]);
    obkByte: Result:= Format('%s = %d;', [N, FILL_BYTE_BASE + pIndex mod FILL_BYTE_SPREAD]);
    obkDouble: Result:= Format('%s = %d.25;', [N, FILL_DOUBLE_BASE + pIndex]);
    obkDateTime, obkTimeStamp, obkTimeStampOffset: Result:= Format('%s = ''%s'';', [N, DateText(pField, pIndex)]);
    obkBcd: Result:= Format('%s = ''%d.678'';', [N, FILL_BCD_BASE + pIndex]);
    obkBytes: Result:= Format('%s: TBytes = [1, 2, 3, %d];', [N, FILL_BYTES_LAST - pIndex mod FILL_BYTE_SPREAD]);
    obkStream: Result:= Format('%s: TBytes = [9, 8, 7, 6, %d];', [N, pIndex mod FILL_STREAM_SPREAD]);
    obkPicture: Result:= Format('%s = %d;', [N, FILL_PICTURE_WIDTH + pIndex mod FILL_PICTURE_SPREAD]);
  else
    Result:= '';
  end;
end;

{ the Fill line(s) of a column }
procedure AddFill(pLines: TStrings; const pField: TOrmBinField);
var
  P, F: string;
begin
  P:= '  pObj.' + pField.StoredName;
  F:= 'FIX_' + pField.Name;
  case pField.Kind of
    obkInt32, obkInt64, obkSmallInt, obkByte, obkDouble, obkBytes: pLines.Add(Format('%s:= %s;', [P, F]));
    obkBoolean: pLines.Add(P + ':= True;');
    obkDateTime:
      if SameText(pField.VarType, 'TDate') then
        pLines.Add(Format('%s:= DateOf(ISO8601ToDate(%s));', [P, F]))
      else if SameText(pField.VarType, 'TTime') then
        pLines.Add(Format('%s:= TimeOf(ISO8601ToDate(%s));', [P, F]))
      else
        pLines.Add(Format('%s:= ISO8601ToDate(%s);', [P, F]));
    obkUStr: pLines.Add(Format('%s:= ''%s ''#$00E9#$0416;', [P, pField.Name]));
    obkStrings: pLines.Add(Format('%s.Text:= ''%s''#13#10''second ''#$00E9;', [P, pField.Name]));
    obkTimeStamp: pLines.Add(Format('%s:= DateTimeToSQLTimeStamp(ISO8601ToDate(%s));', [P, F]));
    obkTimeStampOffset: pLines.Add(Format('%s:= DateTimeToSQLTimeStampOffset(ISO8601ToDate(%s), FIX_ZONE_HOUR, ' +
      'FIX_ZONE_MINUTE);', [P, F]));
    obkBcd: pLines.Add(Format('%s:= StrToBcd(%s, TFormatSettings.Invariant);', [P, F]));
    obkStream: AddLines(pLines, [P + '.Clear;', Format('%s.WriteBuffer(%s, Length(%s));', [P, F, F])]);
    obkPicture: pLines.Add(Format('  FillPicture(pObj.%s, %s);', [pField.StoredName, F]));
    obkEnumByte: pLines.Add(Format('%s:= High(%s);', [P, pField.EnumType]));
  end;
end;

{ the implementation uses clause of the object test unit: what the fills, comparisons and streams of these kinds call;
  u<T> is in the interface clause when the unit exports TOrmFixture<T> }
procedure AddUses(pLines: TStrings; const pFields: TArray<TOrmBinField>; const pIdent: string; pExport: Boolean);  // dl:ok boolean-flag-parameter@e851 -- REVIEWED 2026-12-06 INTFIX-167 ITEM2: ORM167 test generator: the flag picks one of two emitted variants of the same fixture text; one body, callers pass the variant; two routines would duplicate the emitter text
begin
  AddLines(pLines, ['uses']);
  if pFields <> nil then
    pLines.Add('  System.SysUtils,');
  pLines.Add('  System.Classes,');
  if HasKind(pFields, obkDateTime) or HasKind(pFields, obkTimeStamp) or HasKind(pFields, obkTimeStampOffset) then
    pLines.Add('  System.DateUtils,');
  if HasKind(pFields, obkBcd) then
    pLines.Add('  Data.FmtBcd,');
  if HasKind(pFields, obkTimeStamp) or HasKind(pFields, obkTimeStampOffset) then
    pLines.Add('  Data.SqlTimSt,');
  if HasKind(pFields, obkPicture) then
    pLines.Add('  Vcl.Graphics,');
  if HasKind(pFields, obkEnumByte) then
    pLines.Add('  ' + TEST_ENUM_UNIT + ',');
  if pFields <> nil then
    AddLines(pLines, ['  ' + TEST_MSTREAMS_UNIT + ',', '  ' + ORM_INTF_PREFIX + pIdent + ',']);
  { 2.6 ORMBIND26: the units of the compare routines }
  for var Field: TOrmBinField in pFields do
    if (Field.SameRef <> '') and (pLines.IndexOf('  ' + BindRefUnit(Field.SameRef) + ',') < 0) then
      pLines.Add('  ' + BindRefUnit(Field.SameRef) + ',');
  if pExport then
    AddLines(pLines, ['  ' + TEST_BIN_UNIT + ';', ''])
  else
    AddLines(pLines, ['  ' + TEST_BIN_UNIT + ',', '  ' + ORM_PAS_PREFIX + pIdent + ';', '']);
end;

{ the comparison helpers the kinds of pFields need }
procedure AddHelpers(pLines: TStrings; const pAllFields: TArray<TOrmBinField>);
begin
  { 2.6 ORMBIND26: a plain column compared by the routine of its domain needs no helper }
  var Compared: TArray<TOrmBinField>:= nil;
  for var Field: TOrmBinField in pAllFields do
    if (Field.SameRef = '') or IsConverted(Field) then
      Compared:= Compared + [Field];
  if HasKind(Compared, obkDouble) or HasKind(Compared, obkDateTime) then
    AddLines(pLines, ['{ bit for bit: a round trip gives back the very value }',
      'function SameDouble(const pA, pB: Double): Boolean;', 'begin',
      '  Result:= CompareMem(@pA, @pB, SizeOf(Double));', 'end;', '']);
  if HasKind(Compared, obkBytes) then
    AddLines(pLines, ['function SameBytes(const pA, pB: TBytes): Boolean;', 'begin',
      '  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));', 'end;', '']);
  if HasKind(Compared, obkStream) or HasKind(Compared, obkPicture) then
    AddLines(pLines, ['function SameStream(pA, pB: TMemoryStream): Boolean;', 'begin',
      '  Result:= (pA.Size = pB.Size) and CompareMem(pA.Memory, pB.Memory, pA.Size);', 'end;', '']);
  { a picture is compared by the bytes TPicture.SaveToStream gives, the form the binary writer sends; an empty graphic
    gives none, as the writer sends none }
  if HasKind(Compared, obkPicture) then
    AddLines(pLines, ['{ a pWidth x PICTURE_HEIGHT bitmap with one red pixel }',
      'procedure FillPicture(pPicture: TPicture; pWidth: Integer);', 'const', '  PICTURE_HEIGHT = 2;', 'var',
      '  Bmp: TBitmap;', 'begin', '  Bmp:= TBitmap.Create;', '  try', '    Bmp.SetSize(pWidth, PICTURE_HEIGHT);',
      '    Bmp.Canvas.Pixels[0, 0]:= clRed;', '    pPicture.Assign(Bmp);', '  finally', '    Bmp.Free;', '  end;', 'end;', '',
      'function SamePicture(pA, pB: TPicture): Boolean;', 'var', '  BytesA, BytesB: TMemoryStream;', 'begin',
      '  BytesA:= TMemoryStream.Create;', '  BytesB:= TMemoryStream.Create;', '  try',
      '    if Assigned(pA.Graphic) and not pA.Graphic.Empty then', '      pA.SaveToStream(BytesA);',
      '    if Assigned(pB.Graphic) and not pB.Graphic.Empty then', '      pB.SaveToStream(BytesB);',
      '    Result:= SameStream(BytesA, BytesB);', '  finally', '    BytesB.Free;', '    BytesA.Free;', '  end;', 'end;', '']);
  { a timestamp record has no padding: its bytes are its fields }
  if HasKind(Compared, obkTimeStamp) then
    AddLines(pLines, ['function SameStamp(const pA, pB: TSQLTimeStamp): Boolean;', 'begin',
      '  Result:= CompareMem(@pA, @pB, SizeOf(TSQLTimeStamp));', 'end;', '']);
  if HasKind(Compared, obkTimeStampOffset) then
    AddLines(pLines, ['{ the same moment, whatever the offsets; the minutes of an offset carry the sign of its hours }',
      'function SameStampOffset(const pA, pB: TSQLTimeStampOffset): Boolean;', '',
      '  function UtcMSecs(const pValue: TSQLTimeStampOffset): Int64;', '  begin', '    if pValue.Year = 0 then', '      Exit(Low(Int64));',
      '    var Zone: Integer:= Abs(pValue.TimeZoneHour) * MinsPerHour + pValue.TimeZoneMinute;', '    if pValue.TimeZoneHour < 0 then',
      '      Zone:= -Zone;', '    Result:= Int64(Trunc(EncodeDate(pValue.Year, pValue.Month, pValue.Day))) * MinsPerDay +',
      '      pValue.Hour * MinsPerHour + pValue.Minute - Zone;',
      '    Result:= (Result * SecsPerMin + pValue.Second) * MSecsPerSec + pValue.Fractions;', '  end;', '', 'begin',
      '  Result:= UtcMSecs(pA) = UtcMSecs(pB);', 'end;', '']);
  if HasKind(pAllFields, obkTimeStampOffset) then
    AddLines(pLines, ['{ the same offset: a round trip keeps it, and the comparison of moments does not see it }',
      'function SameZone(const pA, pB: TSQLTimeStampOffset): Boolean;', 'begin',
      '  Result:= (pA.TimeZoneHour = pB.TimeZoneHour) and (pA.TimeZoneMinute = pB.TimeZoneMinute);', 'end;', '']);
end;

{ 2.6 ORMINST26: the asserts that A and B hold the same offset, one per TIMESTAMP WITH TIME ZONE column }
function ZoneChecks(const pFields: TArray<TOrmBinField>): TArray<string>;
begin
  Result:= nil;
  for var Field: TOrmBinField in pFields do
    if Field.Kind = obkTimeStampOffset then
      Result:= Result + [Format('    Assert.IsTrue(SameZone(A.%0:s, B.%0:s), ''the offset of %0:s differs'');', [Field.StoredName])];
end;

{ the change statement of column pField on object pObj ('B', 'pObj', ...) }
function ChangeLine(const pField: TOrmBinField; const pObj: string): string;
begin
  Result:= Format(CHANGE_STMT[pField.Kind], [pField.StoredName, pField.EnumType, pObj]);
end;

{ marks the routine that starts at line pHeader and ends with the last line but one of pLines (its end; -- a blank line
  follows) with an emitted dl:ok when it is longer than method-too-long allows, which counts from the header line to
  the closing end; -- one or two lines per stored column of a wide table }
procedure MarkLong(pLines: TStrings; pHeader: Integer);
var
  First, Body: Integer;
begin
  { the body is measured from the routine's own begin (a nested routine's begin is indented) to its end; }
  First:= pHeader + 1;
  while (First < pLines.Count) and (pLines[First] <> 'begin') do
    Inc(First);
  Body:= pLines.Count - 1 - First;
  { above the default threshold of the rule the routine carries an emitted dl:ok; method-too-long is a whole-routine metric rule: its hash binds the measured body length (StampMarkers) }
  if Body > DEFAULT_METHOD_TOO_LONG then
    pLines[pHeader]:= pLines[pHeader] + '  // dl:ok method-too-long@%METRIC:' + IntToStr(Body) + '% -- ' + REASON_LONG;
end;

{ the declaration of the fixture class TOrmFixture<T> (interface or implementation section) }
procedure AddFixtureDecl(pLines: TStrings; const pClass, pIdent: string);
begin
  AddLines(pLines, [Format('  /// <summary>The fixture of %s: Fill gives every stored column a value of its own (strings and', [pClass]),
    '  /// lists hold characters above 127), FirstDiff names the first column, in BinWrite order, whose values differ.</summary>',
    Format('  TOrmFixture%s = class', [pIdent]), '  private',
    '    /// <summary>Moves every stored column of pObj off its filled value (to zero / empty).</summary>',
    '    /// <param name="pObj">The object; a copy that shares an object with it changes with it.</param>',
    Format('    class procedure Change(pObj: %s); static;', [pClass]), '  public',
    '    /// <summary>Fills every stored column of pObj; a list, stream or picture is filled in place.</summary>',
    '    /// <param name="pObj">The object to fill.</param>', Format('    class procedure Fill(pObj: %s); static;', [pClass]),
    '    /// <summary>The first stored column, in BinWrite order, whose values differ.</summary>',
    '    /// <param name="pA">One object.</param>', '    /// <param name="pB">The other object.</param>',
    '    /// <returns>The column name; '''' when every column is equal.</returns>',
    Format('    class function FirstDiff(pA, pB: %s): string; static;', [pClass]), '  end;', '']);
end;

{ 1.67 ORM167: the typed constant pName: TArray<string> holding pItems, wrapped into lines of at most WRAP_WIDTH characters }
procedure AddNameArray(pLines: TStrings; const pName: string; const pItems: TArray<string>);
var
  Line: string;
  I: Integer;
begin
  Line:= Format('  %s: TArray<string> = [', [pName]);
  for I:= 0 to High(pItems) do
  begin
    if Length(Line) + Length(pItems[I]) > WRAP_WIDTH then
    begin
      pLines.Add(Line.TrimRight);
      Line:= '    ';
    end;
    Line:= Line + '''' + pItems[I] + '''' + (if I < High(pItems) then ', ' else '];');
  end;
  pLines.Add(Line);
end;

{ the fixture constants and the bodies of TOrmFixture<T> }
procedure AddFixtureBodies(pLines: TStrings; const pFields: TArray<TOrmBinField>; const pClass, pIdent: string);
var
  I, Header: Integer;
  Names: TArray<string>;
begin
  Names:= nil;
  AddLines(pLines, ['const', '  { the fixture: each stored column gets a value of its own (a BinRead that swaps two columns of one type',
    '    is caught) }']);
  for I:= 0 to High(pFields) do
    if HasFixConst(pFields[I]) then
      pLines.Add(FixConstLine(pFields[I], I));
  if HasKind(pFields, obkTimeStampOffset) then
    AddLines(pLines, ['  FIX_ZONE_HOUR = 2;', '  FIX_ZONE_MINUTE = 30;']);
  { the stored columns in BinWrite order: FirstDiff names the first that differs }
  for I:= 0 to High(pFields) do
    Names:= Names + [pFields[I].Name];
  AddNameArray(pLines, 'COLUMN_NAMES', Names);
  { the bodies follow the order of the declaration (method-order): Change, Fill, FirstDiff }
  pLines.Add('');
  Header:= pLines.Count;
  AddLines(pLines, [Format('class procedure TOrmFixture%s.Change(pObj: %s);', [pIdent, pClass]), 'begin']);
  for I:= 0 to High(pFields) do
    pLines.Add('  ' + ChangeLine(pFields[I], 'pObj'));
  AddLines(pLines, ['end;', '']);
  MarkLong(pLines, Header);
  Header:= pLines.Count;
  AddLines(pLines, [Format('class procedure TOrmFixture%s.Fill(pObj: %s);', [pIdent, pClass]), 'begin']);
  for I:= 0 to High(pFields) do
    AddFill(pLines, pFields[I]);
  AddLines(pLines, ['end;', '']);
  MarkLong(pLines, Header);
  Header:= pLines.Count;
  { the first column, in BinWrite order, whose values differ: one comparison per column into Same, then one loop (no
    branch per column, so neither the exit count nor the complexity grows with the table) }
  AddLines(pLines, [Format('class function TOrmFixture%s.FirstDiff(pA, pB: %s): string;', [pIdent, pClass]), 'var',
    '  Same: TArray<Boolean>;', '  I: Integer;', 'begin']);
  for I:= 0 to High(pFields) do
    pLines.Add(Format('%s%s%s', [if I = 0 then '  Same:= [' else '    ', SameExpr(pFields[I]),
      if I < High(pFields) then ',' else '];']));
  AddLines(pLines, ['  Result:= '''';', '  I:= 0;', '  while (Result = '''') and (I <= High(Same)) and (I <= High(COLUMN_NAMES)) do', '  begin',
    '    if not Same[I] then', '      Result:= COLUMN_NAMES[I];', '    Inc(I);', '  end;', 'end;', '']);
  MarkLong(pLines, Header);
end;

{ WriteObj / ReadObj: BinWrite / BinRead through the access class }
procedure AddStreamCalls(pLines: TStrings; const pClass: string);
begin
  AddLines(pLines, [Format('procedure WriteObj(pObj: %s; pStream: TStream);', [pClass]), 'var', '  Writer: TMicBinaryWriter;',
    'begin', '  Writer:= TMicBinaryWriter.Create(pStream);', '  try', Format('    %sAccess(pObj).BinWrite(Writer);', [pClass]),
    '  finally', '    Writer.Free;', '  end;', 'end;', '',
    Format('procedure ReadObj(pObj: %s; pStream: TStream);', [pClass]), 'var', '  Reader: TMicBinaryReader;',
    'begin', '  Reader:= TMicBinaryReader.Create(pStream);', '  try', Format('    %sAccess(pObj).BinRead(Reader);', [pClass]),
    '  finally', '    Reader.Free;', '  end;', 'end;', '']);
end;

{ the head of a test method: A, B (and C) and S (of class pStream, '' = none) created, the try opened }
procedure AddTestHead(pLines: TStrings; const pTest, pClass, pName, pStream: string; pDiff, pThird: Boolean);  // dl:ok boolean-flag-parameter@aa21 -- REVIEWED 2026-12-06 INTFIX-167 ITEM2: ORM167 test generator: the flags pick between emitted variants of the same fixture text; one body, callers pass the variant; two routines would duplicate the emitter text
begin
  AddLines(pLines, [Format('procedure %s.%s;', [pTest, pName]), 'var',
    Format('  A, B%s: %s;', [if pThird then ', C' else '', pClass])]);
  if pStream <> '' then
    pLines.Add(Format('  S: %s;', [pStream]));
  if pDiff then
    pLines.Add('  Diff: string;');
  AddLines(pLines, ['begin', Format('  A:= %s.Create(nil);', [pClass]), Format('  B:= %s.Create(nil);', [pClass])]);
  if pThird then
    pLines.Add(Format('  C:= %s.Create(nil);', [pClass]));
  if pStream <> '' then
    pLines.Add(Format('  S:= %s.Create;', [pStream]));
  pLines.Add('  try');
end;

{ the tail of a test method: everything freed }
procedure AddTestTail(pLines: TStrings; pStream, pThird: Boolean);  // dl:ok boolean-flag-parameter@2ca3 -- REVIEWED 2026-12-06 INTFIX-167 ITEM2: ORM167 test generator: the flags pick between emitted variants of the same fixture text; one body, callers pass the variant; two routines would duplicate the emitter text
begin
  pLines.Add('  finally');
  if pStream then
    pLines.Add('    S.Free;');
  if pThird then
    pLines.Add('    C.Free;');
  AddLines(pLines, ['    B.Free;', '    A.Free;', '  end;', 'end;', '']);
end;

{ the four Binary tests of a table with stored columns }
procedure AddColumnTests(pLines: TStrings; const pFields: TArray<TOrmBinField>; const pTest, pClass, pIdent: string);  // dl:ok data-clump@0bc8 -- REVIEWED 2026-12-06 INTFIX-167 ITEM2: ORM167 test generator: pLines / pIdent / pClass / pTest are the emitter context every Add* helper takes, kept as plain parameters so each helper stays callable alone; a context record is a refactor of its own
var
  I, Header: Integer;
  Fix: string;
  CheckEqual: TArray<string>;
begin
  Fix:= 'TOrmFixture' + pIdent;
  CheckEqual:= [Format('    Diff:= %s.FirstDiff(A, B);', [Fix]), CHECK_EQUAL_MSG,
    '    Assert.AreEqual(S.Size, S.Position, ''BinRead leaves bytes of the stream unread'');'] + ZoneChecks(pFields);
  AddTestHead(pLines, pTest, pClass, 'FilledRoundTrip', 'TMemoryStream', True, False);
  AddLines(pLines, [Format('    %s.Fill(A);', [Fix]), '    WriteObj(A, S);', '    S.Position:= 0;', '    ReadObj(B, S);']);
  AddLines(pLines, CheckEqual);
  AddTestTail(pLines, True, False);
  AddTestHead(pLines, pTest, pClass, 'DefaultsOverwriteFilled', 'TMemoryStream', True, False);
  AddLines(pLines, [Format('    %s.Fill(B);', [Fix]), '    WriteObj(A, S);', '    S.Position:= 0;', '    ReadObj(B, S);']);
  AddLines(pLines, CheckEqual);
  AddTestTail(pLines, True, False);
  AddTestHead(pLines, pTest, pClass, 'TruncatedStreamRaises', 'TMemoryStream', False, False);
  AddLines(pLines, [Format('    %s.Fill(A);', [Fix]), '    WriteObj(A, S);', '    S.Size:= S.Size - 1;', '    S.Position:= 0;',
    '    Assert.WillRaiseAny(', '      procedure', '      begin', '        ReadObj(B, S);', '      end,',
    '      ''BinRead of a stream one byte short'');']);
  AddTestTail(pLines, True, False);
  { the control: Expect checks the column B differs in and fills B again for the next one }
  Header:= pLines.Count;
  AddLines(pLines, [Format('procedure %s.FirstDiffNamesEachColumn;', [pTest]), 'var', Format('  A, B: %s;', [pClass]), '',
    '  { B differs from A in column pColumn only: FirstDiff names it; B is filled again for the next column }',
    '  procedure Expect(const pColumn: string);', '  begin', Format('    Assert.AreEqual(pColumn, %s.FirstDiff(A, B));', [Fix]),
    Format('    %s.Fill(B);', [Fix]), '  end;', '', 'begin', Format('  A:= %s.Create(nil);', [pClass]),
    Format('  B:= %s.Create(nil);', [pClass]), '  try', Format('    %s.Fill(A);', [Fix]), Format('    %s.Fill(B);', [Fix]),
    Format('    Assert.AreEqual('''', %s.FirstDiff(A, B), ''two filled objects differ'');', [Fix])]);
  for I:= 0 to High(pFields) do
    AddLines(pLines, ['    ' + ChangeLine(pFields[I], 'B'), Format('    Expect(''%s'');', [pFields[I].Name])]);
  AddTestTail(pLines, False, False);
  MarkLong(pLines, Header);
end;

{ True = pFile is a test unit in the form before 2.17, which has several names in one variable declaration }
function HasOldForm(const pFile: string): Boolean;
begin
  Result:= TFile.Exists(pFile) and TRegEx.IsMatch(TSourceFile.ReadAllText(pFile, TSourcePage.Machine), '(?m)^  \w+(?:, \w+)+: \w+;\r?$');
end;
{ 2.17: the test of the MStreams form with the stream in a routine of its own, so that this method of two tables is no duplicate-code finding.
  OrmTestWithoutMStreams knows the first line of the routine and its length }
procedure AddMStreamsTest(pLines: TStrings; const pFields: TArray<TOrmBinField>; const pTest, pClass, pFix: string);
begin
  AddLines(pLines, [ORM_MSTREAMS_HELPER, Format('function UnreadAfterMStreams(pFrom, pTo: %s): Int64;', [pClass]), 'var',
    '  S: TABZMemoryStream;', 'begin', '  S:= TABZMemoryStream.Create;', '  try',
    Format('    Assert.IsTrue(%sAccess(pFrom).Writer(S), ''Writer reported a failure'');', [pClass]), '    S.Position:= 0;',
    Format('    Assert.IsTrue(%sAccess(pTo).Reader(S), ''Reader reported a failure'');', [pClass]), '    Result:= S.Size - S.Position;',
    '  finally', '    S.Free;', '  end;', 'end;', '']);
  AddLines(pLines, [Format('procedure %s.MStreamsRoundTrip;', [pTest]), 'var', Format('  A, B: %s;', [pClass]), '  Unread: Int64;',
    '  Diff: string;', 'begin', Format('  A:= %s.Create(nil);', [pClass]), Format('  B:= %s.Create(nil);', [pClass]), '  try',
    Format('    %s.Fill(A);', [pFix]), '    Unread:= UnreadAfterMStreams(A, B);', Format('    Diff:= %s.FirstDiff(A, B);', [pFix]), CHECK_EQUAL_MSG,
    '    Assert.AreEqual(Int64(0), Unread, ''Reader leaves bytes of the stream unread'');']);
  AddLines(pLines, ZoneChecks(pFields));
  AddTestTail(pLines, False, False);
end;

{ 1.67 ORM167: the six object tests of a table with stored columns (fixture TOrmObject<T>Tests); pFile = the file of the unit }
procedure AddObjectTests(pLines: TStrings; const pFile: string; const pFields: TArray<TOrmBinField>; const pTest, pClass, pIdent: string);
var
  Diff, Fix: string;
begin
  Fix:= 'TOrmFixture' + pIdent;
  Diff:= Format('    Diff:= %s.FirstDiff(A, B);', [Fix]);
  { MStreams: the Writer / Reader of regions 10 / 11 on a TABZMemoryStream }
  if HasOldForm(pFile) then
  begin
    AddTestHead(pLines, pTest, pClass, 'MStreamsRoundTrip', 'TABZMemoryStream', True, False);
    AddLines(pLines, [Format('    %s.Fill(A);', [Fix]), Format('    Assert.IsTrue(%sAccess(A).Writer(S), ''Writer reported a failure'');',
      [pClass]), '    S.Position:= 0;', Format('    Assert.IsTrue(%sAccess(B).Reader(S), ''Reader reported a failure'');', [pClass]),
      Diff, CHECK_EQUAL_MSG, '    Assert.AreEqual(S.Size, S.Position, ''Reader leaves bytes of the stream unread'');']);
    AddLines(pLines, ZoneChecks(pFields));
    AddTestTail(pLines, True, False);
  end
  else
    AddMStreamsTest(pLines, pFields, pTest, pClass, Fix);
  { the TComponent stream: the published properties and DefineProperties (regions 2, 16 / 17) }
  AddTestHead(pLines, pTest, pClass, 'ComponentRoundTrip', 'TMemoryStream', True, False);
  AddLines(pLines, [Format('    %s.Fill(A);', [Fix]), '    S.WriteComponent(A);', '    S.Position:= 0;',
    '    S.ReadComponent(B);', Diff, CHECK_EQUAL_MSG]);
  AddLines(pLines, ZoneChecks(pFields));
  AddTestTail(pLines, True, False);
  { Assign (region 4) }
  AddTestHead(pLines, pTest, pClass, 'AssignCopiesEveryColumn', '', True, False);
  AddLines(pLines, [Format('    %s.Fill(A);', [Fix]), '    B.Assign(TPersistent(A));', Diff,
    '    Assert.AreEqual('''', Diff, ''first column Assign did not copy: '' + Diff);']);
  AddLines(pLines, ZoneChecks(pFields));
  AddTestTail(pLines, False, False);
  AddTestHead(pLines, pTest, pClass, 'AssignSharesNoObject', '', True, True);
  AddLines(pLines, [Format('    %s.Fill(A);', [Fix]), Format('    %s.Fill(C);', [Fix]), '    B.Assign(TPersistent(A));',
    Format('    %s.Change(A);', [Fix]), Format('    Diff:= %s.FirstDiff(C, B);', [Fix]),
    '    Assert.AreEqual('''', Diff, ''the copy shares the object of this column with the source: '' + Diff);']);
  AddTestTail(pLines, False, True);
  { the interface Assign (region 5): the objects are owned by Holder, so the interface reference does not free them
    (TMicObjectBase counts references only without a component owner) }
  AddLines(pLines, [Format('procedure %s.AssignInterfaceIsDeepCopy;', [pTest]), 'var', '  Holder: TComponent;',
    Format('  A, B, C: %s;', [pClass]), Format('  Source: Imc%s;', [pIdent]), '  Diff: string;', 'begin',
    '  Holder:= TComponent.Create(nil);', '  try', Format('    A:= %s.Create(Holder);', [pClass]),
    Format('    B:= %s.Create(Holder);', [pClass]), Format('    C:= %s.Create(Holder);', [pClass]),
    Format('    %s.Fill(A);', [Fix]), Format('    %s.Fill(C);', [Fix]), '    Source:= A;', '    B.Assign(Source);',
    '    Source:= nil;', Diff, '    Assert.AreEqual('''', Diff, ''first column the interface Assign did not copy: '' + Diff);',
    Format('    %s.Change(A);', [Fix]), Format('    Diff:= %s.FirstDiff(C, B);', [Fix]),
    '    Assert.AreEqual('''', Diff, ''the copy shares the object of this column with the source: '' + Diff);',
    '  finally', '    Holder.Free;', '  end;', 'end;', '']);
  { Initialize (region 3): back to what a new object holds }
  AddTestHead(pLines, pTest, pClass, 'InitializeResetsEveryColumn', '', True, False);
  AddLines(pLines, [Format('    %s.Fill(A);', [Fix]), Format('    %sAccess(A).Initialize;', [pClass]), Diff,
    '    Assert.AreEqual('''', Diff, ''Initialize left this column off the value of a new object: '' + Diff);']);
  AddTestTail(pLines, False, False);
end;

{ the one test of a table without a stored column }
procedure AddEmptyTest(pLines: TStrings; const pTest, pClass: string);
begin
  AddTestHead(pLines, pTest, pClass, 'NoStoredColumnStreamsNothing', 'TMemoryStream', False, False);
  AddLines(pLines, ['    WriteObj(A, S);', '    Assert.AreEqual(Int64(0), S.Size, ''BinWrite wrote bytes'');',
    '    S.Position:= 0;', '    ReadObj(B, S);', '    Assert.AreEqual(Int64(0), S.Position, ''BinRead read bytes'');']);
  AddTestTail(pLines, True, False);
end;

{ the declaration lines of fixture TOrmObject<T>Tests }
procedure AddObjectFixtureDecl(pLines: TStrings; const pClass, pIdent: string);
begin
  AddLines(pLines, [Format('  /// <summary>The other object contracts of %s: the MStreams and the Component stream, Assign, the', [pClass]),
    '  /// interface Assign and Initialize, each checked column by column with FirstDiff.</summary>', '  [TestFixture]',
    Format('  TOrmObject%sTests = class', [pIdent]), '  public',
    '    /// <summary>A filled object reads back equal through the MStreams Writer / Reader (regions 10 / 11), and Reader',
    '    /// reads the whole stream.</summary>', '    [Test]', '    procedure MStreamsRoundTrip;',
    '    /// <summary>A filled object reads back equal through TStream.WriteComponent / ReadComponent.</summary>',
    '    [Test]', '    procedure ComponentRoundTrip;',
    '    /// <summary>Assign (region 4) copies every column.</summary>', '    [Test]', '    procedure AssignCopiesEveryColumn;',
    '    /// <summary>After Assign the copy keeps its values when every column of the source changes: no list, stream or',
    '    /// picture is shared.</summary>', '    [Test]', '    procedure AssignSharesNoObject;',
    Format('    /// <summary>The Assign that takes an Imc%s (region 5) copies every column and shares no object.</summary>', [pIdent]),
    '    [Test]', '    procedure AssignInterfaceIsDeepCopy;',
    '    /// <summary>Initialize (region 3) puts every column of a filled object back to the value of a new object.</summary>',
    '    [Test]', '    procedure InitializeResetsEveryColumn;', '  end;', '']);
end;

{ replaces the placeholder the generator left in a dl:ok marker with the hash drag-lint expects there, computed over the
  code without the marker as drag-lint allow stamps it: %HASH% = the line window (TReviewMarkers.HashWindow),
  %METRIC:<n>% = a method-too-long review of a body of n lines (MarkerHash.ExpectedHash binds the measured value) }
procedure StampMarkers(pLines: TStrings);
const
  MARKER = '  // dl:ok ';
var
  I, At: Integer;
  Code: TArray<string>;
  Line: string;
  Metric: TMatch;
begin
  Code:= pLines.ToStringArray;
  for I:= 0 to High(Code) do
  begin
    Line:= Code[I];
    At:= Line.IndexOf(MARKER);
    if At < 0 then
      Continue;
    Metric:= TRegEx.Match(Line, '%METRIC:(\d+)%');
    Code[I]:= Line.Substring(0, At);
    if Metric.Success then
      Code[I]:= Line.Replace(Metric.Value, ExpectedHash(Code, 'method-too-long', I + 1, StrToInt(Metric.Groups[1].Value)))
    else if Line.Contains('%HASH%') then
      Code[I]:= Line.Replace('%HASH%', TReviewMarkers.HashWindow(Code, I))
    else
      Code[I]:= Line;
    pLines[I]:= Code[I];
  end;
end;

{ 2.17: one variable per declaration, unless the unit on disk has the older form }
procedure SplitDeclarations(pLines: TStrings; const pFile: string);
var
  I: Integer;
  Name: string;
  Several: TRegEx;
  Declared: TMatch;
  Split: TStringList;
begin
  if HasOldForm(pFile) then
    Exit;
  Several:= TRegEx.Create('^  (\w+(?:, \w+)+)(: \w+;)$');
  Split:= TStringList.Create;
  try
    for I:= 0 to pLines.Count - 1 do
    begin
      Declared:= Several.Match(pLines[I]);
      if Declared.Success then
        for Name in Declared.Groups[1].Value.Split([', ']) do
          Split.Add('  ' + Name + Declared.Groups[2].Value)
      else
        Split.Add(pLines[I]);
    end;
    pLines.Assign(Split);
  finally
    Split.Free;
  end;
end;

{ the test unit of table pTable (as stored) over the columns pFields (BinFields, none of kind obkUnknown); pExport =
  the unit exports TOrmFixture<T> (the table gets a SERVER test that uses it); pFile = its file }
procedure GenerateOrmBinTest(const pTable, pFile: string; const pFields: TArray<TOrmBinField>; pExport, pBinaryOnly: Boolean; pLines: TStrings);  // dl:ok boolean-flag-parameter@e29c -- REVIEWED 2026-12-06 INTFIX-167 ITEM2: ORM167 test generator: the flag picks one of two emitted variants of the same fixture text; one body, callers pass the variant; two routines would duplicate the emitter text
var
  Ident, ClassName0, TestClass: string;
begin
  Ident:= OrmIdentifier(pTable);
  ClassName0:= 'Tmc' + Ident;
  TestClass:= 'TBinRoundTrip' + Ident + 'Tests';
  AddLines(pLines, [Format('unit %s%s;', [TEST_UNIT_PREFIX, Ident]), '',
    '{ Generated by drag-lint `repo gen-orm-tests` (ORM redo T11) from the field repository; regenerate it after a',
    '  column change instead of editing it.',
    Format('  Table %s: a filled %s goes through BinWrite / BinRead (DB-RAD regions 18 / 19 of %s%s) and is', [pTable,
      ClassName0, ORM_PAS_PREFIX, Ident]),
    '  compared column by column with the object read back; FirstDiff names the first column that differs.']);
  if pFields <> nil then
    AddLines(pLines, [Format('  TOrmObject%sTests: the same object through the MStreams and the Component stream, Assign, the', [Ident]),
      '  interface Assign and Initialize. }'])
  else
    pLines[pLines.Count - 1]:= pLines[pLines.Count - 1] + ' }';
  AddLines(pLines, ['', 'interface', '', 'uses']);
  if pExport then
    AddLines(pLines, ['  DUnitX.TestFramework,', Format('  %s%s;', [ORM_PAS_PREFIX, Ident])])
  else
    pLines.Add('  DUnitX.TestFramework;');
  AddLines(pLines, ['', 'type']);
  if pFields = nil then
    AddLines(pLines, [Format('  /// <summary>Round trip of %s through BinWrite / BinRead: the table has no stored column.</summary>',
      [ClassName0]), '  [TestFixture]', Format('  %s = class', [TestClass]), '  public',
      '    /// <summary>BinWrite writes nothing and BinRead reads nothing.</summary>', '    [Test]',
      '    procedure NoStoredColumnStreamsNothing;', '  end;', ''])
  else
  begin
    AddLines(pLines, [Format('  /// <summary>Round trip of %s through BinWrite / BinRead: %d stored column(s), in BinWrite order.</summary>',
      [ClassName0, Length(pFields)]), '  [TestFixture]', Format('  %s = class', [TestClass]), '  public',
      '    /// <summary>A filled object reads back equal, column for column, and BinRead reads the whole stream.</summary>',
      '    [Test]', '    procedure FilledRoundTrip;',
      '    /// <summary>An object at its Initialize defaults reads back equal over a filled one: BinRead sets every column.</summary>',
      '    [Test]', '    procedure DefaultsOverwriteFilled;',
      '    /// <summary>A stream one byte short raises instead of yielding a partly read object.</summary>',
      '    [Test]', '    procedure TruncatedStreamRaises;',
      '    /// <summary>FirstDiff names each column changed on its own, so the comparison covers every stored column.</summary>',
      '    [Test]', '    procedure FirstDiffNamesEachColumn;', '  end;', '']);
    AddObjectFixtureDecl(pLines, ClassName0, Ident);
    if pExport then
      AddFixtureDecl(pLines, ClassName0, Ident);
  end;
  AddLines(pLines, ['implementation', '']);
  AddUses(pLines, pFields, Ident, pExport);
  AddLines(pLines, ['type', '  { BinWrite / BinRead, Writer / Reader and Initialize are protected (TMicObjectBase) }',
    Format('  %sAccess = class(%s);', [ClassName0, ClassName0]), '']);
  if pFields <> nil then
  begin
    if not pExport then
      AddFixtureDecl(pLines, ClassName0, Ident);
    AddHelpers(pLines, pFields);
    AddFixtureBodies(pLines, pFields, ClassName0, Ident);
  end;
  AddStreamCalls(pLines, ClassName0);
  if pFields = nil then
    AddEmptyTest(pLines, TestClass, ClassName0)
  else
  begin
    AddColumnTests(pLines, pFields, TestClass, ClassName0, Ident);
    AddObjectTests(pLines, pFile, pFields, 'TOrmObject' + Ident + 'Tests', ClassName0, Ident);
  end;
  pLines.Add('initialization');
  pLines.Add(Format('  TDUnitX.RegisterTestFixture(%s);', [TestClass]));
  if pFields <> nil then
    pLines.Add(Format('  TDUnitX.RegisterTestFixture(TOrmObject%sTests);', [Ident]));
  AddLines(pLines, ['', 'end.']);
  if pBinaryOnly then
    OrmTestWithoutMStreams(pLines);
end;

{ 1.67 ORM167: why table pFields gets no SERVER Load test ('' = it gets one) }
function ServerTestGap(const pFields: TArray<TOrmBinField>): string;
var
  Field: TOrmBinField;
begin
  Result:= 'the table has no key column';
  for Field in pFields do
    if Field.Key then
    begin
      if Field.Kind not in SERVER_KEY_KINDS then
        Exit(Format('key column %s is not an integer or a string (VAR_TYPE %s)', [Field.Name, Field.VarType]));
      Result:= '';
    end;
end;

{ 1.67 ORM167: the string constant pName = pText (an SQL statement), wrapped after ', ' into lines of at most
  WRAP_WIDTH characters of text (literals only: sql-injection-concat does not fire on such a constant) }
procedure AddSqlConst(pLines: TStrings; const pName, pText: string);
var
  Pieces, Chunks: TArray<string>;
  Chunk: string;
  I: Integer;
begin
  Pieces:= pText.Split([', ']);
  Chunks:= nil;
  Chunk:= '';
  for I:= 0 to High(Pieces) do
  begin
    if (Chunk <> '') and (Length(Chunk) + Length(Pieces[I]) > WRAP_WIDTH) then
    begin
      Chunks:= Chunks + [Chunk];
      Chunk:= '';
    end;
    Chunk:= Chunk + Pieces[I] + (if I < High(Pieces) then ', ' else '');
  end;
  Chunks:= Chunks + [Chunk];
  if Length(Chunks) = 1 then
  begin
    pLines.Add(Format('  %s = ''%s'';', [pName, Chunks[0]]));
    Exit;
  end;
  pLines.Add(Format('  %s = ''%s'' +', [pName, Chunks[0]]));
  for I:= 1 to High(Chunks) do
    pLines.Add(Format('    ''%s''%s', [Chunks[I], if I < High(Chunks) then ' +' else ';']));
end;

{ 1.67 ORM167: the SERVER Load test unit of table pTable (it has a key, every key column of SERVER_KEY_KINDS); pFile = its file }
procedure GenerateServerTest(const pTable, pFile: string; const pFields: TArray<TOrmBinField>; pGenerator: TOrmGenerator; pLines: TStrings);
var
  Ident, ClassName0, TestClass, Service, Fix, Where, Args: string;
  Keys, KeyArgs, NullSets, NullTests, NullNames, Trip: TArray<string>;
  Field: TOrmBinField;
begin
  Ident:= OrmIdentifier(pTable);
  ClassName0:= 'Tmc' + Ident;
  TestClass:= 'TServerLoad' + Ident + 'Tests';
  Service:= 'TDataService_' + Ident + SERVER_UNIT_SUFFIX;
  Fix:= 'TOrmFixture' + Ident;
  Keys:= nil;
  KeyArgs:= nil;
  NullSets:= nil;
  NullTests:= nil;
  NullNames:= nil;
  for Field in pFields do
    if Field.Key then
    begin
      Keys:= Keys + [Format('%s = :P%d', [pGenerator.SqlName(Field.Column), Length(Keys)])];
      KeyArgs:= KeyArgs + ['pObj.' + Field.Name];
    end
    else if not Field.NotNull then
    begin
      NullSets:= NullSets + [pGenerator.SqlName(Field.Column) + ' = NULL'];
      NullTests:= NullTests + [pGenerator.SqlName(Field.Column) + ' IS NULL'];
      NullNames:= NullNames + [Field.Column];
    end;
  Where:= ' WHERE ' + string.Join(' AND ', Keys);
  Args:= string.Join(', ', KeyArgs);
  AddLines(pLines, [Format('unit %s%s;', [SERVER_TEST_UNIT_PREFIX, Ident]), '',
    '{ Generated by drag-lint `repo gen-orm-tests` (ORM redo T11) from the field repository; regenerate it after a',
    '  column change instead of editing it.',
    Format('  Table %s: %s (%s%s%s) against the test database %s hands out.', [pTable, Service, ORM_PAS_PREFIX, Ident,
      SERVER_UNIT_SUFFIX, TEST_DB_UNIT]),
    Format('  These tests WRITE: they save, update and delete the row of the key %s.Fill sets -- give %s a test', [Fix, TEST_DB_UNIT]),
    '  database, never a production one. }', '', 'interface', '', 'uses', '  DUnitX.TestFramework;', '', 'type',
    Format('  /// <summary>SERVER Load of %s: a miss, and NULL columns through Load and Save.</summary>', [ClassName0]),
    '  [TestFixture]', Format('  %s = class', [TestClass]), '  public',
    '    /// <summary>Load of a key without a row returns False and leaves every column of the object as it was.</summary>',
    '    [Test]', '    procedure LoadMissLeavesObjectUnchanged;']);
  if NullSets <> nil then
    AddLines(pLines, ['    /// <summary>A row whose nullable columns are NULL still holds NULL in each after Load and Save. Category',
      Format('    /// %s: owner decision H6 (NULL semantics) is open, so a project may exclude it until then.</summary>', [NULL_TEST_CATEGORY]),
      '    [Test]', Format('    [Category(''%s'')]', [NULL_TEST_CATEGORY]), '    procedure NullSurvivesLoadSave;']);
  AddLines(pLines, ['  end;', '', 'implementation', '', 'uses', '  System.Classes,']);
  if NullSets <> nil then
    pLines.Add('  FireDAC.Comp.Client,');
  AddLines(pLines, ['  ' + TEST_SERVICE_INTF_UNIT + ',', '  ' + TEST_DB_UNIT + ',', Format('  %s%s,', [TEST_UNIT_PREFIX, Ident]),
    Format('  %s%s,', [ORM_INTF_PREFIX, Ident]), Format('  %s%s,', [ORM_PAS_PREFIX, Ident]),
    Format('  %s%s%s;', [ORM_PAS_PREFIX, Ident, SERVER_UNIT_SUFFIX]), '', 'const',
    Format('  { the row of the key %s.Fill sets: SQL_DELETE deletes it; NullSurvivesLoadSave sets the nullable', [Fix]),
    '    columns outside the key NULL (SQL_SET_NULL) and reads which of them still hold NULL (SQL_NULLS: one Boolean',
    '    per name of NULL_COLUMNS) }']);
  AddSqlConst(pLines, 'SQL_DELETE', 'DELETE FROM ' + pGenerator.SqlName(pTable) + Where);
  if NullSets <> nil then
  begin
    AddSqlConst(pLines, 'SQL_SET_NULL', 'UPDATE ' + pGenerator.SqlName(pTable) + ' SET ' + string.Join(', ', NullSets) + Where);
    AddSqlConst(pLines, 'SQL_NULLS', 'SELECT ' + string.Join(', ', NullTests) + ' FROM ' + pGenerator.SqlName(pTable) + Where);
    AddNameArray(pLines, 'NULL_COLUMNS', NullNames);
  end;
  AddLines(pLines, ['', '{ deletes the row of the key of pObj }', Format('procedure DeleteRow(pObj: %s);', [ClassName0]), 'begin',
    Format('  OrmTestThreadStorage.DataBase.ExecSQL(SQL_DELETE, [%s]);', [Args]), 'end;', '']);
  if NullSets <> nil then
    AddLines(pLines, ['{ the first column of NULL_COLUMNS whose NULL the row of the key of pObj lost; '''' when each still holds NULL }',
      Format('function FirstLostNull(pObj: %s): string;', [ClassName0]), 'var', '  Query: TFDQuery;', '  I: Integer;', 'begin',
      '  Result:= '''';', '  Query:= TFDQuery.Create(nil);', '  try', '    Query.Connection:= OrmTestThreadStorage.DataBase;',
      Format('    Query.Open(SQL_NULLS, [%s]);', [Args]), '    for I:= 0 to High(NULL_COLUMNS) do',
      '      if not Query.Fields[I].AsBoolean then', '        Exit(NULL_COLUMNS[I]);', '  finally', '    Query.Free;', '  end;',
      'end;', '']);
  AddLines(pLines, [Format('procedure %s.LoadMissLeavesObjectUnchanged;', [TestClass]), 'var', '  Holder: TComponent;',
    Format('  A, Expected: %s;', [ClassName0]), Format('  Service: IDataService<Imc%s>;', [Ident]), '  Diff: string;', 'begin',
    '  Holder:= TComponent.Create(nil);', '  try',
    '    { owned by Holder, so the interface reference Load takes does not free them }',
    Format('    A:= %s.Create(Holder);', [ClassName0]), Format('    Expected:= %s.Create(Holder);', [ClassName0]),
    Format('    %s.Fill(A);', [Fix]), Format('    %s.Fill(Expected);', [Fix]), '    DeleteRow(A);',
    Format('    Service:= %s.Create(OrmTestThreadStorage, OrmTestLog);', [Service]),
    '    Assert.IsFalse(Service.Load(A), ''Load of a key without a row returned True'');',
    Format('    Diff:= %s.FirstDiff(A, Expected);', [Fix]), '    Assert.AreEqual('''', Diff, ''Load of a miss changed column '' + Diff);',
    '  finally', '    Service:= nil;', '    Holder.Free;', '  end;', 'end;', '']);
  Trip:= ['      Assert.IsTrue(Service.Save(A), ''Save of the filled row failed'');',
    Format('      OrmTestThreadStorage.DataBase.ExecSQL(SQL_SET_NULL, [%s]);', [Args.Replace('pObj.', 'A.')]),
    '      Assert.IsTrue(Service.Load(B), ''Load of the row failed'');',
    '      Assert.IsTrue(Service.Save(B), ''Save of the loaded row failed'');'];
  if (NullSets <> nil) and not HasOldForm(pFile) then
  begin
    { 2.17: a routine of its own, so that this method of two tables is no duplicate-code finding }
    AddLines(pLines, ['{ saves pFilled, sets the nullable columns of its row NULL, loads the row into pLoaded and saves that }',
      Format('procedure SaveNullsAndReload(const pService: IDataService<Imc%s>; pFilled, pLoaded: %s);', [Ident, ClassName0]), 'begin',
      '  Assert.IsTrue(pService.Save(pFilled), ''Save of the filled row failed'');',
      Format('  OrmTestThreadStorage.DataBase.ExecSQL(SQL_SET_NULL, [%s]);', [Args.Replace('pObj.', 'pFilled.')]),
      '  Assert.IsTrue(pService.Load(pLoaded), ''Load of the row failed'');',
      '  Assert.IsTrue(pService.Save(pLoaded), ''Save of the loaded row failed'');', 'end;', '']);
    Trip:= ['      SaveNullsAndReload(Service, A, B);'];
  end;
  if NullSets <> nil then
  begin
    AddLines(pLines, [Format('procedure %s.NullSurvivesLoadSave;', [TestClass]), 'var', '  Holder: TComponent;',
      Format('  A, B: %s;', [ClassName0]), Format('  Service: IDataService<Imc%s>;', [Ident]), '  Lost: string;', 'begin',
      '  Holder:= TComponent.Create(nil);', '  try', Format('    A:= %s.Create(Holder);', [ClassName0]),
      Format('    B:= %s.Create(Holder);', [ClassName0]), Format('    %s.Fill(A);', [Fix]), Format('    %s.Fill(B);', [Fix]),
      Format('    Service:= %s.Create(OrmTestThreadStorage, OrmTestLog);', [Service]), '    try']);
    AddLines(pLines, Trip);
    AddLines(pLines, ['      Lost:= FirstLostNull(A);',
      '      Assert.AreEqual('''', Lost, ''Load + Save wrote a value into the NULL column '' + Lost);',
      '    finally', '      DeleteRow(A);', '    end;', '  finally', '    Service:= nil;', '    Holder.Free;', '  end;', 'end;', '']);
  end;
  AddLines(pLines, ['initialization', Format('  TDUnitX.RegisterTestFixture(%s);', [TestClass]), '', 'end.']);
end;

function PlanGenOrmTests(pRepo: TFDConnection; const pTestsDir: string; const pTables: TArray<string>;
  pSkipped: TStrings; const pDomainBinds: TArray<TOrmDomainBind>; pForm: TOrmFormOptions): TArray<TOrmFileChange>;
var
  Gen: TOrmGenerator;
  Lines: TStringList;
  T, FileName, Unstreamed, Gap: string;
  Fields: TArray<TOrmBinField>;
  Field: TOrmBinField;
begin
  Result:= nil;
  Gen:= TOrmGenerator.Create(pRepo);
  Lines:= TStringList.Create;
  try
    Gen.DomainBinds:= MergeDomainBinds(LoadDomainBinds(pRepo), pDomainBinds);
    for T in CheckedTables(Gen, pTables) do
    begin
      FileName:= TPath.Combine(pTestsDir, TEST_UNIT_PREFIX + OrmIdentifier(T) + TEST_FILE_EXT);
      if RefuseTable(pRepo, T, FileName, pSkipped) then
        Continue;
      Gen.LoadTable(T);
      Fields:= Gen.BinFields;
      Unstreamed:= '';
      for Field in Fields do
        if (Field.Kind = obkUnknown) and (Unstreamed = '') then
          Unstreamed:= Format('column %s has no Binary form (VAR_TYPE %s)', [Field.Name, Field.VarType]);
      if Unstreamed <> '' then
      begin
        pSkipped.Add(Format('%s: %s; region 19 of %s%s does not compile either -- give the column a type gen-orm streams',
          [FileName, Unstreamed, ORM_PAS_PREFIX, OrmIdentifier(T)]));
        Continue;
      end;
      Gap:= ServerTestGap(Fields);
      Lines.Clear;
      GenerateOrmBinTest(T, FileName, Fields, Gap = '', ofoBinaryObjects in pForm, Lines);
      SplitDeclarations(Lines, FileName);
      StampMarkers(Lines);
      Gen.EscapeKeywords(Lines);
      Result:= Result + [OrmPlanFile(FileName, Lines)];
      { 1.67 ORM167: the SERVER Load test of a keyed table }
      FileName:= TPath.Combine(pTestsDir, SERVER_TEST_UNIT_PREFIX + OrmIdentifier(T) + TEST_FILE_EXT);
      if Gap <> '' then
      begin
        pSkipped.Add(Format('%s: no SERVER Load test: %s', [FileName, Gap]));
        Continue;
      end;
      Lines.Clear;
      GenerateServerTest(T, FileName, Fields, Gen, Lines);
      SplitDeclarations(Lines, FileName);
      StampMarkers(Lines);
      Gen.EscapeKeywords(Lines);
      Result:= Result + [OrmPlanFile(FileName, Lines)];
    end;
  finally
    Lines.Free;
    Gen.Free;
  end;
end;

end.
