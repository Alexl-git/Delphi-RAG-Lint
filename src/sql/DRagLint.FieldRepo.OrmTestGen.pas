unit DRagLint.FieldRepo.OrmTestGen;

{ drag-lint 1.66 lane ORMT2-C (ORM redo T11): `repo gen-orm-tests` -- one DUnitX test unit per table that sends a
  filled Tmc<T> through the BinWrite / BinRead pair `repo gen-orm` writes (DB-RAD regions 18 / 19) and compares the
  two objects column by column. It is built on the seam of ORMT2-A: TOrmGenerator.BinFields lists the columns in
  wire order with their TOrmBinKind, so a generated test covers exactly the columns region 19 streams. The test
  reaches the protected BinWrite / BinRead through a class of its own (Tmc<T>Access = class(Tmc<T>)), so it runs
  against the hand-written prototype of ORM3 uFOLDERS / uINSPRSLT as well as against the generated pair. }

interface

uses
  System.Classes,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.OrmGen;  // dl:ok uses-global-census@d22d -- REVIEWED 2026-12-04 INT-166: ORMT2-C -- the test generator names the same u<T> units, so it reads OrmGen's own file-prefix constant instead of a copy

/// <summary>Plans repo gen-orm-tests: one DUnitX unit Test.BinRoundTrip.&lt;T&gt;.pas per table in pTestsDir.
/// Each unit fills every stored column of Tmc&lt;T&gt; (a value of its own per column, characters above 127 in
/// strings and lists), writes the object with BinWrite, reads it into a second object with BinRead and compares the
/// two column by column; its FirstDiff names the first column that differs. Tests: FilledRoundTrip (equal, whole
/// stream read), DefaultsOverwriteFilled (an object at its Initialize defaults read over a filled one),
/// TruncatedStreamRaises (a stream one byte short raises) and FirstDiffNamesEachColumn (the control: each column
/// changed on its own is the one FirstDiff names). A table without a stored column gets one test,
/// NoStoredColumnStreamsNothing.</summary>
/// <param name="pRepo">Open repository; only read.</param>
/// <param name="pTestsDir">Folder the test units are planned in (the verb checks that it exists).</param>
/// <param name="pTables">Table names as stored; empty = every table of the repository.</param>
/// <param name="pSkipped">Receives '&lt;file&gt;: column &lt;C&gt; has no Binary form (VAR_TYPE &lt;V&gt;); ...' for a table
/// with a column region 19 cannot stream (its u unit does not compile either); no unit is planned for that table.</param>
/// <returns>One entry per planned unit, new, changed or unchanged against the file on disk (OrmPlanFile).</returns>
/// <exception cref="EOrmGenError">A name in pTables is not a table of the repository.</exception>
/// <remarks>
/// The unit names the registry enumerations' unit MSCTYPES (as gen-orm does) when the table has an enumeration
/// column, uMicBinaryStream and u&lt;T&gt;; it is 7-bit ASCII. An enumeration is filled with its High value and changed to its
/// Low value by the control, so a one-value enumeration fails FirstDiffNamesEachColumn.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DataServiceGen.PlanVerb (DRagLint.FieldRepo.DataServiceGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.OrmGen.CheckedTables, DRagLint.FieldRepo.OrmGen.OrmPlanFile, DRagLint.FieldRepo.OrmGen.TOrmGenerator.BinFields, DRagLint.FieldRepo.OrmGen.TOrmGenerator.Create, DRagLint.FieldRepo.OrmGen.TOrmGenerator.LoadTable, DRagLint.FieldRepo.OrmTestGen.GenerateOrmBinTest, Format</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.CheckedTables"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.OrmPlanFile"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.BinFields"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.Create"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.LoadTable"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlanGenOrmTests(pRepo: TFDConnection; const pTestsDir: string; const pTables: TArray<string>;
  pSkipped: TStrings): TArray<TOrmFileChange>;

implementation

uses
  System.SysUtils,
  System.IOUtils;

const
  { the unit (and file) name of a test: prefix + the table identifier + extension }
  TEST_UNIT_PREFIX = 'Test.BinRoundTrip.';
  TEST_FILE_EXT = '.pas';
  { the units a test names besides u<T>: the registry enumerations (gen-orm names the same unit) and the ORM3 binary
    writer / reader }
  TEST_ENUM_UNIT = 'MSCTYPES';
  TEST_BIN_UNIT = 'uMicBinaryStream';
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
  { the control: the statement that moves column %0:s of B off its filled value (to zero / empty); %1:s = the
    enumeration type }
  CHANGE_STMT: array [TOrmBinKind] of string = ('B.%0:s:= 0;', 'B.%0:s:= 0;', 'B.%0:s:= 0;', 'B.%0:s:= 0;',
    'B.%0:s:= False;', 'B.%0:s:= 0;', 'B.%0:s:= 0;', 'B.%0:s:= '''';', 'B.%0:s.Clear;', 'B.%0:s:= NullSQLTimeStamp;',
    'B.%0:s:= NullSQLTimeStampOffset;', 'B.%0:s:= NullBcd;', 'B.%0:s:= nil;', 'B.%0:s.Clear;', 'B.%0:s.Assign(nil);',
    'B.%0:s:= Low(%1:s);', '');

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

{ the implementation uses clause: what the fills and comparisons of these kinds call }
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
  AddLines(pLines, ['  ' + TEST_BIN_UNIT + ',', '  ' + ORM_PAS_PREFIX + pIdent + ';', '']);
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

{ Fill and FirstDiff of a table with stored columns }
procedure AddFillAndDiff(pLines: TStrings; const pFields: TArray<TOrmBinField>; const pClass: string);
var
  I: Integer;
begin
  AddLines(pLines, ['{ the fixture: every stored column off its zero / empty value, each column with a value of its own (a BinRead',
    '  that swaps two columns of one type is caught); strings and lists hold characters above 127 }',
    Format('procedure Fill(pObj: %s);', [pClass]), 'begin']);
  for I:= 0 to High(pFields) do
    AddFill(pLines, pFields[I], I);
  AddLines(pLines, ['end;', '', '{ the first column, in BinWrite order, whose values differ; '''' when all are equal }',
    Format('function FirstDiff(pA, pB: %s): string;', [pClass]), 'begin', '  Result:= '''';']);
  for I:= 0 to High(pFields) do
    pLines.Add(Format('  Note(Result, %s, ''%s'');', [Format(SAME_EXPR[pFields[I].Kind], [pFields[I].Name]), pFields[I].Name]));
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

{ the head of a test method: A, B and S created, the try opened }
procedure AddTestHead(pLines: TStrings; const pTest, pClass, pName: string; pStream, pDiff: Boolean);
begin
  AddLines(pLines, [Format('procedure %s.%s;', [pTest, pName]), 'var', Format('  A, B: %s;', [pClass])]);
  if pStream then
    pLines.Add('  S: TMemoryStream;');
  if pDiff then
    pLines.Add('  Diff: string;');
  AddLines(pLines, ['begin', Format('  A:= %s.Create(nil);', [pClass]), Format('  B:= %s.Create(nil);', [pClass])]);
  if pStream then
    pLines.Add('  S:= TMemoryStream.Create;');
  pLines.Add('  try');
end;

{ the tail of a test method: everything freed }
procedure AddTestTail(pLines: TStrings; pStream: Boolean);
begin
  pLines.Add('  finally');
  if pStream then
    pLines.Add('    S.Free;');
  AddLines(pLines, ['    B.Free;', '    A.Free;', '  end;', 'end;', '']);
end;

{ the four tests of a table with stored columns }
procedure AddColumnTests(pLines: TStrings; const pFields: TArray<TOrmBinField>; const pTest, pClass: string);
const
  CHECK_EQUAL: array [0 .. 2] of string = ('    Diff:= FirstDiff(A, B);',
    '    Assert.AreEqual('''', Diff, ''first column that differs: '' + Diff);',
    '    Assert.AreEqual(S.Size, S.Position, ''BinRead leaves bytes of the stream unread'');');
var
  I: Integer;
begin
  AddTestHead(pLines, pTest, pClass, 'FilledRoundTrip', True, True);
  AddLines(pLines, ['    Fill(A);', '    WriteObj(A, S);', '    S.Position:= 0;', '    ReadObj(B, S);']);
  AddLines(pLines, CHECK_EQUAL);
  AddTestTail(pLines, True);
  AddTestHead(pLines, pTest, pClass, 'DefaultsOverwriteFilled', True, True);
  AddLines(pLines, ['    Fill(B);', '    WriteObj(A, S);', '    S.Position:= 0;', '    ReadObj(B, S);']);
  AddLines(pLines, CHECK_EQUAL);
  AddTestTail(pLines, True);
  AddTestHead(pLines, pTest, pClass, 'TruncatedStreamRaises', True, False);
  AddLines(pLines, ['    Fill(A);', '    WriteObj(A, S);', '    S.Size:= S.Size - 1;', '    S.Position:= 0;',
    '    Assert.WillRaiseAny(', '      procedure', '      begin', '        ReadObj(B, S);', '      end,',
    '      ''BinRead of a stream one byte short'');']);
  AddTestTail(pLines, True);
  AddTestHead(pLines, pTest, pClass, 'FirstDiffNamesEachColumn', False, False);
  AddLines(pLines, ['    Fill(A);', '    Fill(B);', '    Assert.AreEqual('''', FirstDiff(A, B), ''two filled objects differ'');']);
  for I:= 0 to High(pFields) do
  begin
    { B is filled again before every change but the first, so exactly one column differs }
    if I > 0 then
      pLines.Add('    Fill(B);');
    AddLines(pLines, ['    ' + Format(CHANGE_STMT[pFields[I].Kind], [pFields[I].Name, pFields[I].EnumType]),
      Format('    Assert.AreEqual(''%s'', FirstDiff(A, B));', [pFields[I].Name])]);
  end;
  AddTestTail(pLines, False);
end;

{ the one test of a table without a stored column }
procedure AddEmptyTest(pLines: TStrings; const pTest, pClass: string);
begin
  AddTestHead(pLines, pTest, pClass, 'NoStoredColumnStreamsNothing', True, False);
  AddLines(pLines, ['    WriteObj(A, S);', '    Assert.AreEqual(Int64(0), S.Size, ''BinWrite wrote bytes'');',
    '    S.Position:= 0;', '    ReadObj(B, S);', '    Assert.AreEqual(Int64(0), S.Position, ''BinRead read bytes'');']);
  AddTestTail(pLines, True);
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
    '  compared column by column with the object read back; FirstDiff names the first column that differs. }', '',
    'interface', '', 'uses', '  DUnitX.TestFramework;', '', 'type']);
  if pFields = nil then
    AddLines(pLines, [Format('  /// <summary>Round trip of %s through BinWrite / BinRead: the table has no stored column.</summary>',
      [ClassName0]), '  [TestFixture]', Format('  %s = class', [TestClass]), '  public',
      '    /// <summary>BinWrite writes nothing and BinRead reads nothing.</summary>', '    [Test]',
      '    procedure NoStoredColumnStreamsNothing;', '  end;', ''])
  else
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
  AddLines(pLines, ['implementation', '']);
  AddUses(pLines, pFields, Ident);
  AddLines(pLines, ['type', '  { BinWrite / BinRead are protected (TMicObjectBase) }', Format('  %sAccess = class(%s);', [ClassName0,
    ClassName0]), '']);
  if pFields <> nil then
  begin
    AddHelpers(pLines, pFields);
    AddFillAndDiff(pLines, pFields, ClassName0);
  end;
  AddStreamCalls(pLines, ClassName0);
  if pFields = nil then
    AddEmptyTest(pLines, TestClass, ClassName0)
  else
    AddColumnTests(pLines, pFields, TestClass, ClassName0);
  AddLines(pLines, ['initialization', Format('  TDUnitX.RegisterTestFixture(%s);', [TestClass]), '', 'end.']);
end;

function PlanGenOrmTests(pRepo: TFDConnection; const pTestsDir: string; const pTables: TArray<string>;
  pSkipped: TStrings): TArray<TOrmFileChange>;
var
  Gen: TOrmGenerator;
  Lines: TStringList;
  T, FileName, Unstreamed: string;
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
      Gen.LoadTable(T);  // dl:ok query-in-loop@7279 -- REVIEWED 2026-12-04 v166 ORMT2-C: one LoadTable per --table is the generator's unit of work (PlanGenOrm / PlanUpdateOrm load the same way); BinFields is built from the field list LoadTable fills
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
    end;
  finally
    Lines.Free;
    Gen.Free;
  end;
end;

end.
