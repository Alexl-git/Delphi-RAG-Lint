unit DLT.V220x2.Receivers;

/// <summary>2.2 rows X2-X4: three classes of call / member-access sites the resolver left unbound or ambiguous
/// although the compiler decides them. X3: a namespace segment of a dotted unit name (`X2.Lib` in
/// `X2.Lib.Strs.X2Cmp`) is no member of anything -- it is bound as external_kind 'namespace' to the dotted name.
/// X4: `System.Length` / `System.FillChar` are compiler intrinsics -- external_kind 'intrinsic',
/// target `System.@intrinsic.Name`. X2: a string argument (a literal or a `+` concatenation with one) picks the
/// one string-typed overload over `array of Char` / `Char`.</summary>
/// <remarks>Fixture tests\fixtures\v220x2 (uX2Use calls into X2.Lib.Strs and uX2Enc). X2a/X2b/X3a/X3b/X4a/X4b are
/// RED on resolver 2.0.0. Controls: C1 (`X2.Lib.Strs.X2Cmp` binds before and after), C2 (a Char variable picks
/// the Char overload before and after). Since 2.12 the order of the compiler decides N2a (string before AnsiString)
/// and N2b (string before Variant). Negatives: N3 (a record field named like a namespace segment stays the
/// field), N4 (`System.NotAnIntrinsicX2` stays unbound). Category v220x2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Namespace segments, System intrinsics and string-argument overloads (2.2 rows X2-X4).</summary>
  [TestFixture]
  [Category('v220x2')]
  TDLV220x2ReceiversTest = class
  strict private
    FWork: string;
    FDb: string;
    function Ext(pLine: Integer; const pName, pKind: string): string;
    function Edge(pLine: Integer; const pName: string): string;
  public
    /// <summary>Indexes tests\fixtures\v220x2 into a scratch DB.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>X3a `X2.Lib` in `X2.Lib.Strs.X2Cmp(..)`: namespace, target X2.Lib.</summary>
    [Test] procedure X3aNamespacePrefixSegment;
    /// <summary>X3b `X2.Lib.Strs`: namespace, target the whole unit name.</summary>
    [Test] procedure X3bWholeUnitSegment;
    /// <summary>C1 CONTROL the routine after the unit name binds certain, before and after.</summary>
    [Test] procedure C1UnitQualifiedRoutineStillBinds;
    /// <summary>N3 NEGATIVE `Rec.Lib` (a record field) is not a namespace segment.</summary>
    [Test] procedure N3RecordFieldIsNoNamespace;
    /// <summary>X4a `System.Length(N)`: call and member-access are the intrinsic.</summary>
    [Test] procedure X4aSystemLengthIntrinsic;
    /// <summary>X4b `System.FillChar(..)`: the intrinsic.</summary>
    [Test] procedure X4bSystemFillCharIntrinsic;
    /// <summary>N4 NEGATIVE `System.NotAnIntrinsicX2(N)` is in no catalogue: stays unbound.</summary>
    [Test] procedure N4UnknownSystemNameStaysUnbound;
    /// <summary>X2a `E.GetBytes('A=' + N + '|')`: certain, the string overload.</summary>
    [Test] procedure X2aConcatPicksStringOverload;
    /// <summary>X2b `E.GetBytes('abc')`: certain, the string overload.</summary>
    [Test] procedure X2bLiteralPicksStringOverload;
    /// <summary>C2 CONTROL `E.GetBytes(Ch)`: certain, the Char overload.</summary>
    [Test] procedure C2CharVariablePicksCharOverload;
    /// <summary>N2a `E.Put('a' + N)` with string and AnsiString overloads: string, as dcc32 and dcc64 take it.</summary>
    [Test] procedure N2aStringBeforeAnsiString;
    /// <summary>N2b `E.Take('b' + N)` with a Variant overload: string, as dcc32 and dcc64 take it.</summary>
    [Test] procedure N2bStringBeforeVariant;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

const
  LINE_UNITCALL = 25;
  LINE_CONCAT   = 26;
  LINE_LITERAL  = 27;
  LINE_CHARVAR  = 28;
  LINE_PUT      = 29;
  LINE_TAKE     = 30;
  LINE_LENGTH   = 31;
  LINE_FILLCHAR = 32;
  LINE_RECLIB   = 33;
  LINE_UNKNOWN  = 34;
  SIG_STRING    = '(const S: string): Integer';

function TDLV220x2ReceiversTest.Ext(pLine: Integer; const pName, pKind: string): string;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COALESCE(r.external_kind,''-'') AS ek, COALESCE(r.external_target,''-'') AS et, ' +
    'COALESCE(r.symbol_id,0) AS sid FROM refs r JOIN files f ON f.id=r.file_id ' +
    'WHERE f.path LIKE ''%\uX2Use.pas'' AND r.start_line=' + IntToStr(pLine) +
    ' AND r.name_text=''' + pName + ''' AND r.kind=''' + pKind + '''');
  if R.RowCount <> 1 then Exit('<' + IntToStr(R.RowCount) + ' refs>');
  Result:= R.Cell(0, 'ek') + '|' + R.Cell(0, 'et') + '|' + (if R.Cell(0, 'sid') = '0' then 'nosym' else 'sym');
end;

function TDLV220x2ReceiversTest.Edge(pLine: Integer; const pName: string): string;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COALESCE(ce.confidence,''-'') AS c, COALESCE(s.signature,''-'') AS sig ' +
    'FROM refs r JOIN files f ON f.id=r.file_id LEFT JOIN call_edges ce ON ce.ref_id=r.id ' +
    'LEFT JOIN symbols s ON s.id=ce.target_symbol_id ' +
    'WHERE f.path LIKE ''%\uX2Use.pas'' AND r.start_line=' + IntToStr(pLine) +
    ' AND r.name_text=''' + pName + ''' AND r.kind=''call''');
  if R.RowCount <> 1 then Exit('<' + IntToStr(R.RowCount) + ' refs>');
  Result:= R.Cell(0, 'c') + '|' + R.Cell(0, 'sig');
end;

procedure TDLV220x2ReceiversTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v220x2');
  FDb:= TPath.Combine(FWork, 'v220x2.sqlite');
  Assert.AreEqual(0, TCR.Index(TDLPaths.Repo('tests\fixtures\v220x2'), FDb, FWork).ExitCode, 'index exit');
end;

procedure TDLV220x2ReceiversTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV220x2ReceiversTest.X3aNamespacePrefixSegment;
begin
  var E: string:= Ext(LINE_UNITCALL, 'Lib', 'member-access');
  Assert.IsTrue(E = 'namespace|X2.Lib|nosym', 'Lib=' + E);
end;

procedure TDLV220x2ReceiversTest.X3bWholeUnitSegment;
begin
  var E: string:= Ext(LINE_UNITCALL, 'Strs', 'member-access');
  Assert.IsTrue(E = 'namespace|X2.Lib.Strs|nosym', 'Strs=' + E);
end;

procedure TDLV220x2ReceiversTest.C1UnitQualifiedRoutineStillBinds;
begin
  var E: string:= Edge(LINE_UNITCALL, 'X2Cmp');
  Assert.IsTrue(E = 'certain|(A, B: Integer): Integer', 'X2Cmp=' + E);
end;

procedure TDLV220x2ReceiversTest.N3RecordFieldIsNoNamespace;
begin
  var E: string:= Ext(LINE_RECLIB, 'Lib', 'member-access');
  Assert.IsTrue(E = '-|-|sym', 'Rec.Lib=' + E);
end;

procedure TDLV220x2ReceiversTest.X4aSystemLengthIntrinsic;
begin
  var E: string:= Ext(LINE_LENGTH, 'Length', 'call');
  Assert.IsTrue(E = 'intrinsic|System.@intrinsic.Length|nosym', 'call=' + E);
  E:= Ext(LINE_LENGTH, 'Length', 'member-access');
  Assert.IsTrue(E = 'intrinsic|System.@intrinsic.Length|nosym', 'member-access=' + E);
end;

procedure TDLV220x2ReceiversTest.X4bSystemFillCharIntrinsic;
begin
  var E: string:= Ext(LINE_FILLCHAR, 'FillChar', 'call');
  Assert.IsTrue(E = 'intrinsic|System.@intrinsic.FillChar|nosym', 'call=' + E);
end;

procedure TDLV220x2ReceiversTest.N4UnknownSystemNameStaysUnbound;
begin
  var E: string:= Ext(LINE_UNKNOWN, 'NotAnIntrinsicX2', 'call');
  Assert.IsTrue(E = '-|-|nosym', 'call=' + E);
end;

procedure TDLV220x2ReceiversTest.X2aConcatPicksStringOverload;
begin
  var E: string:= Edge(LINE_CONCAT, 'GetBytes');
  Assert.IsTrue(E = 'certain|' + SIG_STRING, 'edge=' + E);
end;

procedure TDLV220x2ReceiversTest.X2bLiteralPicksStringOverload;
begin
  var E: string:= Edge(LINE_LITERAL, 'GetBytes');
  Assert.IsTrue(E = 'certain|' + SIG_STRING, 'edge=' + E);
end;

procedure TDLV220x2ReceiversTest.C2CharVariablePicksCharOverload;
begin
  var E: string:= Edge(LINE_CHARVAR, 'GetBytes');
  Assert.IsTrue(E = 'certain|(const C: Char): Integer', 'edge=' + E);
end;

procedure TDLV220x2ReceiversTest.N2aStringBeforeAnsiString;
begin
  var E: string:= Edge(LINE_PUT, 'Put');
  Assert.IsTrue(E.StartsWith('certain|(const S: string)'), 'edge=' + E);
end;

procedure TDLV220x2ReceiversTest.N2bStringBeforeVariant;
begin
  var E: string:= Edge(LINE_TAKE, 'Take');
  Assert.IsTrue(E.StartsWith('certain|(const S: string)'), 'edge=' + E);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220x2ReceiversTest);

end.
