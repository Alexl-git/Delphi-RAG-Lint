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
  unchanged, and NULL columns stay NULL through Load and Save. }

interface

uses
  System.Classes,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.OrmGen;  // dl:ok uses-global-census@d22d -- REVIEWED 2026-12-04 INT-166: ORMT2-C -- the test generator names the same u<T> units, so it reads OrmGen's own file-prefix constant instead of a copy

/// <summary>Plans repo gen-orm-tests: per table, one DUnitX unit Test.BinRoundTrip.&lt;T&gt;.pas and, for a table
/// with a key, one unit Test.ServerLoad.&lt;T&gt;.pas, in pTestsDir.
/// Test.BinRoundTrip.&lt;T&gt; exports Fill&lt;T&gt; (every stored column of Tmc&lt;T&gt; gets a value of its own, characters
/// above 127 in strings and lists) and FirstDiff&lt;T&gt; (the first column, in BinWrite order, whose values differ) and
/// holds two fixtures. TBinRoundTrip&lt;T&gt;Tests: FilledRoundTrip (BinWrite -> BinRead equal, whole stream read),
/// DefaultsOverwriteFilled (an object at its Initialize defaults read over a filled one), TruncatedStreamRaises (a
/// stream one byte short raises) and FirstDiffNamesEachColumn (the control: each column changed on its own is the one
/// FirstDiff names). TOrmObject&lt;T&gt;Tests (1.67): MStreamsRoundTrip (Writer -> Reader, regions 10 / 11),
/// ComponentRoundTrip (TStream.WriteComponent -> ReadComponent), AssignCopiesEveryColumn and AssignSharesNoObject
/// (region 4), AssignInterfaceIsDeepCopy (region 5, the Assign overload that takes Imc&lt;T&gt;) and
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
/// <returns>One entry per planned unit, new, changed or unchanged against the file on disk (OrmPlanFile).</returns>
/// <exception cref="EOrmGenError">A name in pTables is not a table of the repository.</exception>
/// <remarks>The units name the registry enumerations' unit MSCTYPES (as gen-orm does) when the table has an enumeration
/// column, uMicBinaryStream, MStreams, i&lt;T&gt; and u&lt;T&gt;; they are 7-bit ASCII. An enumeration is filled with its
/// High value and changed to its Low value by the control, so a one-value enumeration fails FirstDiffNamesEachColumn.
/// Test.ServerLoad.&lt;T&gt; names u&lt;T&gt;_SERVER (repo gen-dataservice) and uOrmTestDb, a unit of the test project that
/// supplies OrmTestThreadStorage: IThreadStorage and OrmTestLog: IABZLoggingSys on a TEST database: the server tests
/// save, update and delete the row of the key Fill&lt;T&gt; sets.</remarks>
function PlanGenOrmTests(pRepo: TFDConnection; const pTestsDir: string; const pTables: TArray<string>;
  pSkipped: TStrings): TArray<TOrmFileChange>;

implementation

uses
  System.SysUtils,
  System.IOUtils;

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
  { the comparison FirstDiff makes for a column of each kind; %0:s = the column }
  SAME_EXPR: array [TOrmBinKind] of string = ('pA.%0:s = pB.%0:s', 'pA.%0:s = pB.%0:s', 'pA.%0:s = pB.%0:s',
    'pA.%0:s = pB.%0:s', 'pA.%0:s = pB.%0:s', 'pA.%0:s = pB.%0:s', 'pA.%0:s = pB.%0:s', 'pA.%0:s = pB.%0:s',
    'pA.%0:s.Text = pB.%0:s.Text', 'SameStamp(pA.%0:s, pB.%0:s)', 'SameStampOffset(pA.%0:s, pB.%0:s)',
    'BcdCompare(pA.%0:s, pB.%0:s) = 0', 'SameBytes(pA.%0:s, pB.%0:s)', 'SameStream(pA.%0:s, pB.%0:s)',
    'SamePicture(pA.%0:s, pB.%0:s)', 'pA.%0:s = pB.%0:s', '');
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

{ the value of a TDate / TTime / TDateTime column }
function DateValue(const pVarType: string; pIndex: Integer): string;
begin
  if SameText(pVarType, 'TDate') then
    Result:= Format('EncodeDate(2026, 1, %d)', [1 + pIndex mod FILL_DAY_SPREAD])
  else if SameText(pVarType, 'TTime') then
    Result:= Format('EncodeTime(13, %d, 5, 0)', [pIndex mod FILL_MINUTE_SPREAD])
  else
    Result:= Format('EncodeDate(2026, 1, %d) + EncodeTime(3, %d, 5, 6)', [1 + pIndex mod FILL_DAY_SPREAD,
      pIndex mod FILL_MINUTE_SPREAD]);
end;

{ the Fill line(s) of column pIndex }
procedure AddFill(pLines: TStrings; const pField: TOrmBinField; pIndex: Integer);
var
  P: string;
begin
  P:= '  pObj.' + pField.Name;
  case pField.Kind of
    obkInt32: pLines.Add(Format('%s:= %d;', [P, FILL_INT32_BASE + pIndex]));
    obkInt64: pLines.Add(Format('%s:= %d;', [P, FILL_INT64_BASE + pIndex]));
    obkSmallInt: pLines.Add(Format('%s:= %d;', [P, FILL_SMALL_BASE - pIndex]));
    obkByte: pLines.Add(Format('%s:= %d;', [P, FILL_BYTE_BASE + pIndex mod FILL_BYTE_SPREAD]));
    obkBoolean: pLines.Add(P + ':= True;');
    obkDouble: pLines.Add(Format('%s:= %d.25;', [P, FILL_DOUBLE_BASE + pIndex]));
    obkDateTime: pLines.Add(Format('%s:= %s;', [P, DateValue(pField.VarType, pIndex)]));
    obkUStr: pLines.Add(Format('%s:= ''%s ''#$00E9#$0416;', [P, pField.Name]));
    obkStrings: pLines.Add(Format('%s.Text:= ''%s''#13#10''second ''#$00E9;', [P, pField.Name]));
    obkTimeStamp: pLines.Add(Format('%s:= DateTimeToSQLTimeStamp(EncodeDate(2025, 7, %d) + EncodeTime(9, 10, 11, 0));',
      [P, 1 + pIndex mod FILL_DAY_SPREAD]));
    obkTimeStampOffset: pLines.Add(Format('%s:= DateTimeToSQLTimeStampOffset(EncodeDate(2024, 2, %d), 2, 30);',
      [P, 1 + pIndex mod FILL_DAY_SPREAD]));
    obkBcd: pLines.Add(Format('%s:= StrToBcd(''%d.678'', TFormatSettings.Invariant);', [P, FILL_BCD_BASE + pIndex]));
    obkBytes: pLines.Add(Format('%s:= TBytes.Create(1, 2, 3, %d);', [P, FILL_BYTES_LAST - pIndex mod FILL_BYTE_SPREAD]));
    obkStream:
      AddLines(pLines, [P + '.Clear;', Format('%s.WriteBuffer(TBytes.Create(9, 8, 7, 6, %d), 5);',
        [P, pIndex mod FILL_STREAM_SPREAD])]);
    obkPicture: pLines.Add(Format('  FillPicture(pObj.%s, %d);', [pField.Name, FILL_PICTURE_WIDTH + pIndex mod FILL_PICTURE_SPREAD]));
    obkEnumByte: pLines.Add(Format('%s:= High(%s);', [P, pField.EnumType]));
  end;
end;

{ the implementation uses clause of the object test unit: what the fills, comparisons and streams of these kinds call;
  u<T> is in the interface clause when the unit exports Fill<T> / FirstDiff<T> }
procedure AddUses(pLines: TStrings; const pFields: TArray<TOrmBinField>; const pIdent: string);
begin
  AddLines(pLines, ['uses']);
  if pFields <> nil then
    pLines.Add('  System.SysUtils,');
  pLines.Add('  System.Classes,');
  if HasKind(pFields, obkBcd) then
    pLines.Add('  Data.FmtBcd,');
  if HasKind(pFields, obkTimeStamp) or HasKind(pFields, obkTimeStampOffset) then
    pLines.Add('  Data.SqlTimSt,');
  if HasKind(pFields, obkPicture) then
    pLines.Add('  Vcl.Graphics,');
  if HasKind(pFields, obkEnumByte) then
    pLines.Add('  ' + TEST_ENUM_UNIT + ',');
  if pFields = nil then
    AddLines(pLines, ['  ' + TEST_BIN_UNIT + ',', '  ' + ORM_PAS_PREFIX + pIdent + ';', ''])
  else
    AddLines(pLines, ['  ' + TEST_MSTREAMS_UNIT + ',', '  ' + ORM_INTF_PREFIX + pIdent + ',', '  ' + TEST_BIN_UNIT + ';', '']);
end;

{ the comparison helpers the kinds of pFields need }
procedure AddHelpers(pLines: TStrings; const pFields: TArray<TOrmBinField>);
begin
  AddLines(pLines, ['{ keeps the first column that differs }',
    'procedure Note(var pFirst: string; pSame: Boolean; const pColumn: string);', 'begin',
    '  if (pFirst = '''') and not pSame then', '    pFirst:= pColumn;', 'end;', '']);
  if HasKind(pFields, obkBytes) then
    AddLines(pLines, ['function SameBytes(const pA, pB: TBytes): Boolean;', 'begin',
      '  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));', 'end;', '']);
  if HasKind(pFields, obkStream) or HasKind(pFields, obkPicture) then
    AddLines(pLines, ['function SameStream(pA, pB: TMemoryStream): Boolean;', 'begin',
      '  Result:= (pA.Size = pB.Size) and CompareMem(pA.Memory, pB.Memory, pA.Size);', 'end;', '']);
  { a picture is compared by the bytes TPicture.SaveToStream gives, the form the binary writer sends; an empty graphic
    gives none, as the writer sends none }
  if HasKind(pFields, obkPicture) then
    AddLines(pLines, ['{ a pWidth x 2 bitmap with one red pixel }', 'procedure FillPicture(pPicture: TPicture; pWidth: Integer);',
      'var', '  Bmp: TBitmap;', 'begin', '  Bmp:= TBitmap.Create;', '  try', '    Bmp.SetSize(pWidth, 2);',
      '    Bmp.Canvas.Pixels[0, 0]:= clRed;', '    pPicture.Assign(Bmp);', '  finally', '    Bmp.Free;', '  end;', 'end;', '',
      'function SamePicture(pA, pB: TPicture): Boolean;', 'var', '  BytesA, BytesB: TMemoryStream;', 'begin',
      '  BytesA:= TMemoryStream.Create;', '  BytesB:= TMemoryStream.Create;', '  try',
      '    if (pA.Graphic <> nil) and not pA.Graphic.Empty then', '      pA.SaveToStream(BytesA);',
      '    if (pB.Graphic <> nil) and not pB.Graphic.Empty then', '      pB.SaveToStream(BytesB);',
      '    Result:= SameStream(BytesA, BytesB);', '  finally', '    BytesB.Free;', '    BytesA.Free;', '  end;', 'end;', '']);
  if HasKind(pFields, obkTimeStamp) then
    AddLines(pLines, ['function SameStamp(const pA, pB: TSQLTimeStamp): Boolean;', 'begin',
      '  Result:= (pA.Year = pB.Year) and (pA.Month = pB.Month) and (pA.Day = pB.Day) and (pA.Hour = pB.Hour) and',
      '    (pA.Minute = pB.Minute) and (pA.Second = pB.Second) and (pA.Fractions = pB.Fractions);', 'end;', '']);
  if HasKind(pFields, obkTimeStampOffset) then
    AddLines(pLines, ['function SameStampOffset(const pA, pB: TSQLTimeStampOffset): Boolean;', 'begin',
      '  Result:= (pA.Year = pB.Year) and (pA.Month = pB.Month) and (pA.Day = pB.Day) and (pA.Hour = pB.Hour) and',
      '    (pA.Minute = pB.Minute) and (pA.Second = pB.Second) and (pA.Fractions = pB.Fractions) and',
      '    (pA.TimeZoneHour = pB.TimeZoneHour) and (pA.TimeZoneMinute = pB.TimeZoneMinute);', 'end;', '']);
end;

{ the change statement of column pField on object pObj ('B', 'pObj', ...) }
function ChangeLine(const pField: TOrmBinField; const pObj: string): string;
begin
  Result:= Format(CHANGE_STMT[pField.Kind], [pField.Name, pField.EnumType, pObj]);
end;

{ Fill<T>, FirstDiff<T> (both exported) and Change of a table with stored columns }
procedure AddFillAndDiff(pLines: TStrings; const pFields: TArray<TOrmBinField>; const pClass, pIdent: string);
var
  I: Integer;
begin
  AddLines(pLines, [Format('procedure Fill%s(pObj: %s);', [pIdent, pClass]), 'begin']);
  for I:= 0 to High(pFields) do
    AddFill(pLines, pFields[I], I);
  AddLines(pLines, ['end;', '', Format('function FirstDiff%s(pA, pB: %s): string;', [pIdent, pClass]), 'begin',
    '  Result:= '''';']);
  for I:= 0 to High(pFields) do
    pLines.Add(Format('  Note(Result, %s, ''%s'');', [Format(SAME_EXPR[pFields[I].Kind], [pFields[I].Name]), pFields[I].Name]));
  AddLines(pLines, ['end;', '', '{ moves every stored column of pObj off its filled value (to zero / empty): a copy that shares an',
    '  object with pObj changes with it }', Format('procedure Change(pObj: %s);', [pClass]), 'begin']);
  for I:= 0 to High(pFields) do
    pLines.Add('  ' + ChangeLine(pFields[I], 'pObj'));
  AddLines(pLines, ['end;', '']);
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
procedure AddTestHead(pLines: TStrings; const pTest, pClass, pName, pStream: string; pDiff, pThird: Boolean);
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
procedure AddTestTail(pLines: TStrings; pStream, pThird: Boolean);
begin
  pLines.Add('  finally');
  if pStream then
    pLines.Add('    S.Free;');
  if pThird then
    pLines.Add('    C.Free;');
  AddLines(pLines, ['    B.Free;', '    A.Free;', '  end;', 'end;', '']);
end;

{ the four Binary tests of a table with stored columns }
procedure AddColumnTests(pLines: TStrings; const pFields: TArray<TOrmBinField>; const pTest, pClass, pIdent: string);
var
  I: Integer;
  CheckEqual: TArray<string>;
begin
  CheckEqual:= [Format('    Diff:= FirstDiff%s(A, B);', [pIdent]), CHECK_EQUAL_MSG,
    '    Assert.AreEqual(S.Size, S.Position, ''BinRead leaves bytes of the stream unread'');'];
  AddTestHead(pLines, pTest, pClass, 'FilledRoundTrip', 'TMemoryStream', True, False);
  AddLines(pLines, [Format('    Fill%s(A);', [pIdent]), '    WriteObj(A, S);', '    S.Position:= 0;', '    ReadObj(B, S);']);
  AddLines(pLines, CheckEqual);
  AddTestTail(pLines, True, False);
  AddTestHead(pLines, pTest, pClass, 'DefaultsOverwriteFilled', 'TMemoryStream', True, False);
  AddLines(pLines, [Format('    Fill%s(B);', [pIdent]), '    WriteObj(A, S);', '    S.Position:= 0;', '    ReadObj(B, S);']);
  AddLines(pLines, CheckEqual);
  AddTestTail(pLines, True, False);
  AddTestHead(pLines, pTest, pClass, 'TruncatedStreamRaises', 'TMemoryStream', False, False);
  AddLines(pLines, [Format('    Fill%s(A);', [pIdent]), '    WriteObj(A, S);', '    S.Size:= S.Size - 1;', '    S.Position:= 0;',
    '    Assert.WillRaiseAny(', '      procedure', '      begin', '        ReadObj(B, S);', '      end,',
    '      ''BinRead of a stream one byte short'');']);
  AddTestTail(pLines, True, False);
  AddTestHead(pLines, pTest, pClass, 'FirstDiffNamesEachColumn', '', False, False);
  AddLines(pLines, [Format('    Fill%s(A);', [pIdent]), Format('    Fill%s(B);', [pIdent]),
    Format('    Assert.AreEqual('''', FirstDiff%s(A, B), ''two filled objects differ'');', [pIdent])]);
  for I:= 0 to High(pFields) do
  begin
    { B is filled again before every change but the first, so exactly one column differs }
    if I > 0 then
      pLines.Add(Format('    Fill%s(B);', [pIdent]));
    AddLines(pLines, ['    ' + ChangeLine(pFields[I], 'B'),
      Format('    Assert.AreEqual(''%s'', FirstDiff%s(A, B));', [pFields[I].Name, pIdent])]);
  end;
  AddTestTail(pLines, False, False);
end;

{ 1.67 ORM167: the six object tests of a table with stored columns (fixture TOrmObject<T>Tests) }
procedure AddObjectTests(pLines: TStrings; const pTest, pClass, pIdent: string);
var
  Diff: string;
begin
  Diff:= Format('    Diff:= FirstDiff%s(A, B);', [pIdent]);
  { MStreams: the Writer / Reader of regions 10 / 11 on a TABZMemoryStream }
  AddTestHead(pLines, pTest, pClass, 'MStreamsRoundTrip', 'TABZMemoryStream', True, False);
  AddLines(pLines, [Format('    Fill%s(A);', [pIdent]), Format('    Assert.IsTrue(%sAccess(A).Writer(S), ''Writer reported a failure'');',
    [pClass]), '    S.Position:= 0;', Format('    Assert.IsTrue(%sAccess(B).Reader(S), ''Reader reported a failure'');', [pClass]),
    Diff, CHECK_EQUAL_MSG, '    Assert.AreEqual(S.Size, S.Position, ''Reader leaves bytes of the stream unread'');']);
  AddTestTail(pLines, True, False);
  { the TComponent stream: the published properties and DefineProperties (regions 2, 16 / 17) }
  AddTestHead(pLines, pTest, pClass, 'ComponentRoundTrip', 'TMemoryStream', True, False);
  AddLines(pLines, [Format('    Fill%s(A);', [pIdent]), '    S.WriteComponent(A);', '    S.Position:= 0;',
    '    S.ReadComponent(B);', Diff, CHECK_EQUAL_MSG]);
  AddTestTail(pLines, True, False);
  { Assign (region 4) }
  AddTestHead(pLines, pTest, pClass, 'AssignCopiesEveryColumn', '', True, False);
  AddLines(pLines, [Format('    Fill%s(A);', [pIdent]), '    B.Assign(TPersistent(A));', Diff,
    '    Assert.AreEqual('''', Diff, ''first column Assign did not copy: '' + Diff);']);
  AddTestTail(pLines, False, False);
  AddTestHead(pLines, pTest, pClass, 'AssignSharesNoObject', '', True, True);
  AddLines(pLines, [Format('    Fill%s(A);', [pIdent]), Format('    Fill%s(C);', [pIdent]), '    B.Assign(TPersistent(A));',
    '    Change(A);', Format('    Diff:= FirstDiff%s(C, B);', [pIdent]),
    '    Assert.AreEqual('''', Diff, ''the copy shares the object of this column with the source: '' + Diff);']);
  AddTestTail(pLines, False, True);
  { the interface Assign (region 5): the objects are owned by Holder, so the interface reference does not free them
    (TMicObjectBase counts references only without a component owner) }
  AddLines(pLines, [Format('procedure %s.AssignInterfaceIsDeepCopy;', [pTest]), 'var', '  Holder: TComponent;',
    Format('  A, B, C: %s;', [pClass]), Format('  Source: Imc%s;', [pIdent]), '  Diff: string;', 'begin',
    '  Holder:= TComponent.Create(nil);', '  try', Format('    A:= %s.Create(Holder);', [pClass]),
    Format('    B:= %s.Create(Holder);', [pClass]), Format('    C:= %s.Create(Holder);', [pClass]),
    Format('    Fill%s(A);', [pIdent]), Format('    Fill%s(C);', [pIdent]), '    Source:= A;', '    B.Assign(Source);',
    '    Source:= nil;', Diff, '    Assert.AreEqual('''', Diff, ''first column the interface Assign did not copy: '' + Diff);',
    '    Change(A);', Format('    Diff:= FirstDiff%s(C, B);', [pIdent]),
    '    Assert.AreEqual('''', Diff, ''the copy shares the object of this column with the source: '' + Diff);',
    '  finally', '    Holder.Free;', '  end;', 'end;', '']);
  { Initialize (region 3): back to what a new object holds }
  AddTestHead(pLines, pTest, pClass, 'InitializeResetsEveryColumn', '', True, False);
  AddLines(pLines, [Format('    Fill%s(A);', [pIdent]), Format('    %sAccess(A).Initialize;', [pClass]), Diff,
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

{ the test unit of table pTable (as stored) over the columns pFields (BinFields, none of kind obkUnknown) }
procedure GenerateOrmBinTest(const pTable: string; const pFields: TArray<TOrmBinField>; pLines: TStrings);
var
  Ident, ClassName0, TestClass: string;
begin
  Ident:= pTable.Replace('$', '_');
  ClassName0:= 'Tmc' + Ident;
  TestClass:= 'TBinRoundTrip' + Ident + 'Tests';
  AddLines(pLines, [Format('unit %s%s;', [TEST_UNIT_PREFIX, Ident]), '',
    '{ Generated by drag-lint `repo gen-orm-tests` (ORM redo T11) from the field repository; regenerate it after a',
    '  column change instead of editing it.',
    Format('  Table %s: a filled %s goes through BinWrite / BinRead (DB-RAD regions 18 / 19 of %s%s) and is', [pTable,
      ClassName0, ORM_PAS_PREFIX, Ident]),
    Format('  compared column by column with the object read back; FirstDiff%s names the first column that differs.', [Ident])]);
  if pFields <> nil then
    AddLines(pLines, [Format('  TOrmObject%sTests: the same object through the MStreams and the Component stream, Assign, the', [Ident]),
      '  interface Assign and Initialize. }'])
  else
    pLines[pLines.Count - 1]:= pLines[pLines.Count - 1] + ' }';
  AddLines(pLines, ['', 'interface', '', 'uses']);
  if pFields = nil then
    pLines.Add('  DUnitX.TestFramework;')
  else
    AddLines(pLines, ['  DUnitX.TestFramework,', Format('  %s%s;', [ORM_PAS_PREFIX, Ident])]);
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
      Format('    /// <summary>FirstDiff%s names each column changed on its own, so the comparison covers every stored column.</summary>', [Ident]),
      '    [Test]', '    procedure FirstDiffNamesEachColumn;', '  end;', '']);
    AddObjectFixtureDecl(pLines, ClassName0, Ident);
    AddLines(pLines, ['/// <summary>Fills every stored column of pObj with a value of its own (strings and lists hold characters',
      '/// above 127); a list, stream or picture is filled in place.</summary>',
      '/// <param name="pObj">The object to fill.</param>', Format('procedure Fill%s(pObj: %s);', [Ident, ClassName0]), '',
      '/// <summary>The first stored column, in BinWrite order, whose values differ.</summary>',
      '/// <param name="pA">One object.</param>', '/// <param name="pB">The other object.</param>',
      '/// <returns>The column name; '''' when every column is equal.</returns>',
      Format('function FirstDiff%s(pA, pB: %s): string;', [Ident, ClassName0]), '']);
  end;
  AddLines(pLines, ['implementation', '']);
  AddUses(pLines, pFields, Ident);
  AddLines(pLines, ['type', '  { BinWrite / BinRead, Writer / Reader and Initialize are protected (TMicObjectBase) }',
    Format('  %sAccess = class(%s);', [ClassName0, ClassName0]), '']);
  if pFields <> nil then
  begin
    AddHelpers(pLines, pFields);
    AddFillAndDiff(pLines, pFields, ClassName0, Ident);
  end;
  AddStreamCalls(pLines, ClassName0);
  if pFields = nil then
    AddEmptyTest(pLines, TestClass, ClassName0)
  else
  begin
    AddColumnTests(pLines, pFields, TestClass, ClassName0, Ident);
    AddObjectTests(pLines, 'TOrmObject' + Ident + 'Tests', ClassName0, Ident);
  end;
  pLines.Add('initialization');
  pLines.Add(Format('  TDUnitX.RegisterTestFixture(%s);', [TestClass]));
  if pFields <> nil then
    pLines.Add(Format('  TDUnitX.RegisterTestFixture(TOrmObject%sTests);', [Ident]));
  AddLines(pLines, ['', 'end.']);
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

{ 1.67 ORM167: the SERVER Load test unit of table pTable (it has a key, every key column of SERVER_KEY_KINDS) }
procedure GenerateServerTest(const pTable: string; const pFields: TArray<TOrmBinField>; pLines: TStrings);
var
  Ident, ClassName0, TestClass, Service, Where, Args, Nulls: string;
  Keys, KeyArgs, NullSets: TArray<string>;
  Field: TOrmBinField;
begin
  Ident:= pTable.Replace('$', '_');
  ClassName0:= 'Tmc' + Ident;
  TestClass:= 'TServerLoad' + Ident + 'Tests';
  Service:= 'TDataService_' + Ident + SERVER_UNIT_SUFFIX;
  Keys:= nil;
  KeyArgs:= nil;
  NullSets:= nil;
  for Field in pFields do
    if Field.Key then
    begin
      Keys:= Keys + [Format('%s = :P%d', [Field.Column, Length(Keys)])];
      KeyArgs:= KeyArgs + ['pObj.' + Field.Name];
    end
    else if not Field.NotNull then
      NullSets:= NullSets + [Field.Column + ' = NULL'];
  Where:= ' WHERE ' + string.Join(' AND ', Keys);
  Args:= string.Join(', ', KeyArgs);
  Nulls:= string.Join(', ', NullSets);
  AddLines(pLines, [Format('unit %s%s;', [SERVER_TEST_UNIT_PREFIX, Ident]), '',
    '{ Generated by drag-lint `repo gen-orm-tests` (ORM redo T11) from the field repository; regenerate it after a',
    '  column change instead of editing it.',
    Format('  Table %s: %s (%s%s%s) against the test database %s hands out.', [pTable, Service, ORM_PAS_PREFIX, Ident,
      SERVER_UNIT_SUFFIX, TEST_DB_UNIT]),
    Format('  These tests WRITE: they save, update and delete the row of the key Fill%s sets -- give %s a test', [Ident, TEST_DB_UNIT]),
    '  database, never a production one. }', '', 'interface', '', 'uses', '  DUnitX.TestFramework;', '', 'type',
    Format('  /// <summary>SERVER Load of %s: a miss, and NULL columns through Load and Save.</summary>', [ClassName0]),
    '  [TestFixture]', Format('  %s = class', [TestClass]), '  public',
    '    /// <summary>Load of a key without a row returns False and leaves every column of the object as it was.</summary>',
    '    [Test]', '    procedure LoadMissLeavesObjectUnchanged;']);
  if Nulls <> '' then
    AddLines(pLines, ['    /// <summary>A row whose nullable columns are NULL still holds NULL in each after Load and Save. Category',
      Format('    /// %s: owner decision H6 (NULL semantics) is open, so a project may exclude it until then.</summary>', [NULL_TEST_CATEGORY]),
      '    [Test]', Format('    [Category(''%s'')]', [NULL_TEST_CATEGORY]), '    procedure NullSurvivesLoadSave;']);
  AddLines(pLines, ['  end;', '', 'implementation', '', 'uses', '  System.Classes,', '  ' + TEST_SERVICE_INTF_UNIT + ',',
    '  ' + TEST_DB_UNIT + ',', Format('  %s%s,', [TEST_UNIT_PREFIX, Ident]), Format('  %s%s,', [ORM_INTF_PREFIX, Ident]),
    Format('  %s%s,', [ORM_PAS_PREFIX, Ident]), Format('  %s%s%s;', [ORM_PAS_PREFIX, Ident, SERVER_UNIT_SUFFIX]), '',
    'const', Format('  { the row of the key Fill%s sets }', [Ident]), Format('  KEY_WHERE = ''%s'';', [Where]), '',
    '{ deletes the row of the key of pObj }', Format('procedure DeleteRow(pObj: %s);', [ClassName0]), 'begin',
    Format('  OrmTestThreadStorage.DataBase.ExecSQL(''DELETE FROM %s'' + KEY_WHERE, [%s]);', [pTable, Args]), 'end;', '']);
  if Nulls <> '' then
    AddLines(pLines, ['{ keeps the first column whose NULL the row of the key of pObj lost }',
      Format('procedure NoteNull(var pFirst: string; pObj: %s; const pColumn: string);', [ClassName0]), 'begin',
      '  if (pFirst = '''') and (OrmTestThreadStorage.DataBase.ExecSQLScalar(',
      Format('    ''SELECT COUNT(*) FROM %s'' + KEY_WHERE + '' AND '' + pColumn + '' IS NULL'', [%s]) <> 1) then', [pTable, Args]),
      '    pFirst:= pColumn;', 'end;', '']);
  AddLines(pLines, [Format('procedure %s.LoadMissLeavesObjectUnchanged;', [TestClass]), 'var', '  Holder: TComponent;',
    Format('  A, Expected: %s;', [ClassName0]), Format('  Service: IDataService<Imc%s>;', [Ident]), '  Diff: string;', 'begin',
    '  Holder:= TComponent.Create(nil);', '  try',
    '    { owned by Holder, so the interface reference Load takes does not free them }',
    Format('    A:= %s.Create(Holder);', [ClassName0]), Format('    Expected:= %s.Create(Holder);', [ClassName0]),
    Format('    Fill%s(A);', [Ident]), Format('    Fill%s(Expected);', [Ident]), '    DeleteRow(A);',
    Format('    Service:= %s.Create(OrmTestThreadStorage, OrmTestLog);', [Service]),
    '    Assert.IsFalse(Service.Load(A), ''Load of a key without a row returned True'');',
    Format('    Diff:= FirstDiff%s(A, Expected);', [Ident]), '    Assert.AreEqual('''', Diff, ''Load of a miss changed column '' + Diff);',
    '  finally', '    Service:= nil;', '    Holder.Free;', '  end;', 'end;', '']);
  if Nulls <> '' then
  begin
    AddLines(pLines, [Format('procedure %s.NullSurvivesLoadSave;', [TestClass]), 'var', '  Holder: TComponent;',
      Format('  A, B: %s;', [ClassName0]), Format('  Service: IDataService<Imc%s>;', [Ident]), '  Lost: string;', 'begin',
      '  Holder:= TComponent.Create(nil);', '  try', Format('    A:= %s.Create(Holder);', [ClassName0]),
      Format('    B:= %s.Create(Holder);', [ClassName0]), Format('    Fill%s(A);', [Ident]), Format('    Fill%s(B);', [Ident]),
      Format('    Service:= %s.Create(OrmTestThreadStorage, OrmTestLog);', [Service]), '    try',
      '      Assert.IsTrue(Service.Save(A), ''Save of the filled row failed'');',
      Format('      OrmTestThreadStorage.DataBase.ExecSQL(''UPDATE %s SET %s'' + KEY_WHERE, [%s]);', [pTable, Nulls,
        Args.Replace('pObj.', 'A.')]),
      '      Assert.IsTrue(Service.Load(B), ''Load of the row failed'');',
      '      Assert.IsTrue(Service.Save(B), ''Save of the loaded row failed'');', '      Lost:= '''';']);
    for Field in pFields do
      if not (Field.Key or Field.NotNull) then
        pLines.Add(Format('      NoteNull(Lost, A, ''%s'');', [Field.Column]));
    AddLines(pLines, ['      Assert.AreEqual('''', Lost, ''Load + Save wrote a value into the NULL column '' + Lost);',
      '    finally', '      DeleteRow(A);', '    end;', '  finally', '    Service:= nil;', '    Holder.Free;', '  end;', 'end;', '']);
  end;
  AddLines(pLines, ['initialization', Format('  TDUnitX.RegisterTestFixture(%s);', [TestClass]), '', 'end.']);
end;

function PlanGenOrmTests(pRepo: TFDConnection; const pTestsDir: string; const pTables: TArray<string>;
  pSkipped: TStrings): TArray<TOrmFileChange>;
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
    for T in CheckedTables(Gen, pTables) do
    begin
      FileName:= TPath.Combine(pTestsDir, TEST_UNIT_PREFIX + T.Replace('$', '_') + TEST_FILE_EXT);
      Gen.LoadTable(T);
      Fields:= Gen.BinFields;
      Unstreamed:= '';
      for Field in Fields do
        if (Field.Kind = obkUnknown) and (Unstreamed = '') then
          Unstreamed:= Format('column %s has no Binary form (VAR_TYPE %s)', [Field.Name, Field.VarType]);
      if Unstreamed <> '' then
      begin
        pSkipped.Add(Format('%s: %s; region 19 of %s%s does not compile either -- give the column a type gen-orm streams',
          [FileName, Unstreamed, ORM_PAS_PREFIX, T.Replace('$', '_')]));
        Continue;
      end;
      Lines.Clear;
      GenerateOrmBinTest(T, Fields, Lines);
      Result:= Result + [OrmPlanFile(FileName, Lines)];
      { 1.67 ORM167: the SERVER Load test of a keyed table }
      FileName:= TPath.Combine(pTestsDir, SERVER_TEST_UNIT_PREFIX + T.Replace('$', '_') + TEST_FILE_EXT);
      Gap:= ServerTestGap(Fields);
      if Gap <> '' then
      begin
        pSkipped.Add(Format('%s: no SERVER Load test: %s', [FileName, Gap]));
        Continue;
      end;
      Lines.Clear;
      GenerateServerTest(T, Fields, Lines);
      Result:= Result + [OrmPlanFile(FileName, Lines)];
    end;
  finally
    Lines.Free;
    Gen.Free;
  end;
end;

end.
