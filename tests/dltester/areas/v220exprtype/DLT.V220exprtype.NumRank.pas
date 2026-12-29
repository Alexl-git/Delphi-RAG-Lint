unit DLT.V220exprtype.NumRank;

/// <summary>2.2 lane EXPRTYPE: same-arity overloads that differ by an ORDINAL or FLOAT parameter type, called with
/// an argument whose type is an EXPRESSION (a literal, a sum, a field, a cast, a variable of another integer type).
/// Delphi calls the overload whose parameter type has the smallest range that holds the argument; the resolver
/// types the argument (literal typing, typed locals / fields / function results, + - * div mod, casts) and picks
/// that overload, certain. It stays ambiguous where the ranking is not modelled.</summary>
/// <remarks>Fixture tests\fixtures\v220exprtype. RED on the base (lane/v220-x6 + x5): A1..A10 M1 M2 R1 E1 E2 V1 V2 B1. Controls
/// C1 C2 C3 are certain before and after; negatives N1..N8 stay ambiguous before and after. Category v220exprtype.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Numeric overload ranking by argument expression type (2.2 lane EXPRTYPE).</summary>
  [TestFixture]
  [Category('v220exprtype')]
  TDLV220ExprTypeNumRankTest = class
  strict private
    FWork: string;
    FDb: string;
    function Site(pLine: Integer; const pName: string): string;
  public
    /// <summary>Indexes tests\fixtures\v220exprtype into a scratch DB.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A1 `XStr(5)`: an Integer-range literal picks the Integer overload.</summary>
    [Test] procedure A1IntLiteralPicksInteger;
    /// <summary>A2 `XStr(5000000000)`: a literal past Integer picks Int64.</summary>
    [Test] procedure A2BigLiteralPicksInt64;
    /// <summary>A3 `XStr(I + 1)`, I: Integer: the sum is an Integer.</summary>
    [Test] procedure A3IntegerSumPicksInteger;
    /// <summary>A4 `XStr(J * 2)`, J: Int64: the product is an Int64.</summary>
    [Test] procedure A4Int64ProductPicksInt64;
    /// <summary>A5 `XStr(B)`, B: Byte: the smallest range that holds a Byte is Integer.</summary>
    [Test] procedure A5ByteVarPicksInteger;
    /// <summary>A6 `XStr(R.FCount - 1)`: an Integer field minus a literal.</summary>
    [Test] procedure A6FieldDifferencePicksInteger;
    /// <summary>A7 `XStr((I + 2) * 3)`: brackets and precedence.</summary>
    [Test] procedure A7NestedParensPickInteger;
    /// <summary>A8 `XStr(C)`, C: Cardinal: Integer cannot hold it, Int64 can.</summary>
    [Test] procedure A8CardinalVarPicksInt64;
    /// <summary>A9 `XStr(R.FBig div 2)`: an Int64 field div a literal.</summary>
    [Test] procedure A9Int64DivPicksInt64;
    /// <summary>A10 `XStr(-7)`: a signed literal.</summary>
    [Test] procedure A10NegativeLiteralPicksInteger;
    /// <summary>M1 `XMax(I, 3)`: Integer at both positions.</summary>
    [Test] procedure M1MaxIntegerAndLiteral;
    /// <summary>M2 `XMax(J, I)`: Int64 is the smallest range holding both.</summary>
    [Test] procedure M2MaxInt64AndInteger;
    /// <summary>R1 `XRet(I + 1)`: the Integer overload among Int64, Cardinal, string, Boolean, Variant.</summary>
    [Test] procedure R1RetSumBeatsVariantStringBool;
    /// <summary>C1 CONTROL `XStr(Int64(I))`: a cast, certain before and after.</summary>
    [Test] procedure C1ControlCastIsCertain;
    /// <summary>C2 CONTROL `XStr(I)`: exact variable type, certain before and after.</summary>
    [Test] procedure C2ControlExactIntegerVar;
    /// <summary>C3 CONTROL `XStr(J)`: exact variable type, certain before and after.</summary>
    [Test] procedure C3ControlExactInt64Var;
    /// <summary>N1 NEGATIVE `XMax(D, 1.5)`: a real constant beside a Double -- Double vs Extended is not modelled.</summary>
    [Test] procedure N1FloatLiteralBesideDoubleStays;
    /// <summary>N2 `XRet(B)`: Integer and Cardinal both hold a Byte; dcc32 and dcc64 take Integer.</summary>
    [Test] procedure N2ByteTakesIntegerBeforeCardinal;
    /// <summary>N3 `XByte(5)`: Byte and ShortInt both hold 5; dcc32 and dcc64 take ShortInt.</summary>
    [Test] procedure N3LiteralTakesShortIntBeforeByte;
    /// <summary>N4 NEGATIVE `XStr(I shl 2)`: shl is not typed.</summary>
    [Test] procedure N4ShiftStaysUntyped;
    /// <summary>N5 NEGATIVE `XStr(I + C)`: Integer + Cardinal is not typed.</summary>
    [Test] procedure N5MixedSignStaysUntyped;
    /// <summary>N6 NEGATIVE `XAlias(I + 1)` with (Integer) and (TXTCount = type Integer): a named type is not ranked.</summary>
    [Test] procedure N6NamedTypeStays;
    /// <summary>E1 `XLog(Result)` in an Integer function: Integer among Int64, Pointer, a class, a plain record, TDateTime, string.</summary>
    [Test] procedure E1ResultVariablePicksInteger;
    /// <summary>E2 `XLog(K * 2)`: a class, a record without Implicit, Pointer and string never take a number.</summary>
    [Test] procedure E2ProductAmongNamedTypesPicksInteger;
    /// <summary>V1 `St.Read(W, 4)`, W: Cardinal: the untyped var (not var TBytes), Longint (not NativeInt) for a literal.</summary>
    [Test] procedure V1UntypedVarAndLiteralPickLongint;
    /// <summary>V2 `St.Read(W, SizeOf(W))`: SizeOf is an Integer, Longint is its own type.</summary>
    [Test] procedure V2UntypedVarAndSizeOfPickLongint;
    /// <summary>N7 NEGATIVE `XImp(K + 1)` with (Int64) and (TXTVal, a record with an Implicit operator): operator conversions are not ranked.</summary>
    [Test] procedure N7RecordWithImplicitStays;
    /// <summary>N8 NEGATIVE `XStr(N)`, N: NativeInt: Integer on Win32, Int64 on Win64.</summary>
    [Test] procedure N8NativeIntArgumentStays;
    /// <summary>B1 `XRet(Result)` in a Boolean function: the Boolean overload among Integer, Int64, Cardinal, string, Variant.</summary>
    [Test] procedure B1BooleanResultPicksBoolean;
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
  LINE_A1 = 34;
  LINE_A2 = 35;
  LINE_A3 = 36;
  LINE_A4 = 37;
  LINE_A5 = 38;
  LINE_A6 = 40;
  LINE_A7 = 41;
  LINE_A8 = 43;
  LINE_A9 = 55;
  LINE_A10 = 56;
  LINE_M1 = 44;
  LINE_M2 = 45;
  LINE_R1 = 46;
  LINE_C1 = 39;
  LINE_C2 = 47;
  LINE_C3 = 48;
  LINE_N1 = 49;
  LINE_N2 = 50;
  LINE_N3 = 51;
  LINE_N4 = 52;
  LINE_N5 = 53;
  LINE_N6 = 54;
  LINE_E1 = 62;
  LINE_E2 = 75;
  LINE_V1 = 71;
  LINE_V2 = 72;
  LINE_N7 = 73;
  LINE_N8 = 74;
  LINE_B1 = 81;
  INT_STR   = 'certain|(Value:Integer):string';
  INT64_STR = 'certain|(Value:Int64):string';
  AMBIGUOUS = 'ambiguous';

{ edge confidence|target signature without blanks for a certain edge; just the confidence for an ambiguous one;
  '<n refs>' when the call site in uXTUse.pas is not unique. }
function TDLV220ExprTypeNumRankTest.Site(pLine: Integer; const pName: string): string;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COALESCE(ce.confidence,''-'') AS c, COALESCE(REPLACE(t.signature,'' '',''''),''-'') AS sg ' +
    'FROM refs r JOIN files f ON f.id=r.file_id LEFT JOIN call_edges ce ON ce.ref_id=r.id ' +
    'LEFT JOIN symbols t ON t.id=ce.target_symbol_id WHERE f.path LIKE ''%\uXTUse.pas'' AND r.kind=''call'' ' +
    'AND r.start_line=' + IntToStr(pLine) + ' AND r.name_text=''' + pName + '''');
  if R.RowCount <> 1 then Exit('<' + IntToStr(R.RowCount) + ' refs>');
  Result:= if R.Cell(0, 'c') = AMBIGUOUS then AMBIGUOUS else R.Cell(0, 'c') + '|' + R.Cell(0, 'sg');
end;

procedure TDLV220ExprTypeNumRankTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v220exprtype');
  FDb:= TPath.Combine(FWork, 'v220exprtype.sqlite');
  Assert.AreEqual(0, TCR.Index(TDLPaths.Repo('tests\fixtures\v220exprtype'), FDb, FWork).ExitCode, 'index exit');
end;

procedure TDLV220ExprTypeNumRankTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV220ExprTypeNumRankTest.A1IntLiteralPicksInteger;
begin
  var E: string:= Site(LINE_A1, 'XStr');
  Assert.IsTrue(E = INT_STR, 'XStr=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.A2BigLiteralPicksInt64;
begin
  var E: string:= Site(LINE_A2, 'XStr');
  Assert.IsTrue(E = INT64_STR, 'XStr=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.A3IntegerSumPicksInteger;
begin
  var E: string:= Site(LINE_A3, 'XStr');
  Assert.IsTrue(E = INT_STR, 'XStr=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.A4Int64ProductPicksInt64;
begin
  var E: string:= Site(LINE_A4, 'XStr');
  Assert.IsTrue(E = INT64_STR, 'XStr=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.A5ByteVarPicksInteger;
begin
  var E: string:= Site(LINE_A5, 'XStr');
  Assert.IsTrue(E = INT_STR, 'XStr=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.A6FieldDifferencePicksInteger;
begin
  var E: string:= Site(LINE_A6, 'XStr');
  Assert.IsTrue(E = INT_STR, 'XStr=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.A7NestedParensPickInteger;
begin
  var E: string:= Site(LINE_A7, 'XStr');
  Assert.IsTrue(E = INT_STR, 'XStr=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.A8CardinalVarPicksInt64;
begin
  var E: string:= Site(LINE_A8, 'XStr');
  Assert.IsTrue(E = INT64_STR, 'XStr=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.A9Int64DivPicksInt64;
begin
  var E: string:= Site(LINE_A9, 'XStr');
  Assert.IsTrue(E = INT64_STR, 'XStr=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.A10NegativeLiteralPicksInteger;
begin
  var E: string:= Site(LINE_A10, 'XStr');
  Assert.IsTrue(E = INT_STR, 'XStr=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.M1MaxIntegerAndLiteral;
begin
  var E: string:= Site(LINE_M1, 'XMax');
  Assert.IsTrue(E = 'certain|(constA,B:Integer):Integer', 'XMax=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.M2MaxInt64AndInteger;
begin
  var E: string:= Site(LINE_M2, 'XMax');
  Assert.IsTrue(E = 'certain|(constA,B:Int64):Int64', 'XMax=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.R1RetSumBeatsVariantStringBool;
begin
  var E: string:= Site(LINE_R1, 'XRet');
  Assert.IsTrue(E = 'certain|(constA:Integer):Integer', 'XRet=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.C1ControlCastIsCertain;
begin
  var E: string:= Site(LINE_C1, 'XStr');
  Assert.IsTrue(E = INT64_STR, 'XStr=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.C2ControlExactIntegerVar;
begin
  var E: string:= Site(LINE_C2, 'XStr');
  Assert.IsTrue(E = INT_STR, 'XStr=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.C3ControlExactInt64Var;
begin
  var E: string:= Site(LINE_C3, 'XStr');
  Assert.IsTrue(E = INT64_STR, 'XStr=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.N1FloatLiteralBesideDoubleStays;
begin
  var E: string:= Site(LINE_N1, 'XMax');
  Assert.IsTrue(E = AMBIGUOUS, 'XMax=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.N2ByteTakesIntegerBeforeCardinal;
begin
  var E: string:= Site(LINE_N2, 'XRet');
  Assert.IsTrue(E = 'certain|(constA:Integer):Integer', 'XRet=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.N3LiteralTakesShortIntBeforeByte;
begin
  var E: string:= Site(LINE_N3, 'XByte');
  Assert.IsTrue(E = 'certain|(S:ShortInt)', 'XByte=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.N4ShiftStaysUntyped;
begin
  var E: string:= Site(LINE_N4, 'XStr');
  Assert.IsTrue(E = AMBIGUOUS, 'XStr=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.N5MixedSignStaysUntyped;
begin
  var E: string:= Site(LINE_N5, 'XStr');
  Assert.IsTrue(E = AMBIGUOUS, 'XStr=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.N6NamedTypeStays;
begin
  var E: string:= Site(LINE_N6, 'XAlias');
  Assert.IsTrue(E = AMBIGUOUS, 'XAlias=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.E1ResultVariablePicksInteger;
begin
  var E: string:= Site(LINE_E1, 'XLog');
  Assert.IsTrue(E = 'certain|(constA:Integer):Integer', 'XLog=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.E2ProductAmongNamedTypesPicksInteger;
begin
  var E: string:= Site(LINE_E2, 'XLog');
  Assert.IsTrue(E = 'certain|(constA:Integer):Integer', 'XLog=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.V1UntypedVarAndLiteralPickLongint;
begin
  var E: string:= Site(LINE_V1, 'Read');
  Assert.IsTrue(E = 'certain|(varBuffer;Count:Longint):Longint', 'Read=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.V2UntypedVarAndSizeOfPickLongint;
begin
  var E: string:= Site(LINE_V2, 'Read');
  Assert.IsTrue(E = 'certain|(varBuffer;Count:Longint):Longint', 'Read=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.N7RecordWithImplicitStays;
begin
  var E: string:= Site(LINE_N7, 'XImp');
  Assert.IsTrue(E = AMBIGUOUS, 'XImp=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.N8NativeIntArgumentStays;
begin
  var E: string:= Site(LINE_N8, 'XStr');
  Assert.IsTrue(E = AMBIGUOUS, 'XStr=' + E);
end;

procedure TDLV220ExprTypeNumRankTest.B1BooleanResultPicksBoolean;
begin
  var E: string:= Site(LINE_B1, 'XRet');
  Assert.IsTrue(E = 'certain|(constA:Boolean):Boolean', 'XRet=' + E);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220ExprTypeNumRankTest);

end.
