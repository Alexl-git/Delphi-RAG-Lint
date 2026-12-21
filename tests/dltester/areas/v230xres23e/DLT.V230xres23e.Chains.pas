unit DLT.V230xres23e.Chains;

/// <summary>2.3 lane XRES23E (LSPSTATS targets 1 and 2): a receiver that is a result chain -- a value of an
/// ANONYMOUS pointer type dereferenced and subscripted (`Tbl^[I].Bump`, `Tbl: ^TTbl`), a `with` member routine
/// called with arguments (`with H do Find('c').Touch`) -- and an inline var inferred from such a chain or from a
/// literal (`var S := 'abc'`, `var N := 22`) binds its member.</summary>
/// <remarks>Fixture tests\fixtures\v230xres23e (project only, directory index, no library). K* / V* are RED on
/// the base (44314c77d); C* are positive controls (bound before and after); N* negative controls stay unbound: a
/// one-character literal (a Char, not a string), a literal outside the Integer range, a with routine nothing
/// declares. Category v230xres23e.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Result-chain receivers and inline vars inferred from chains and literals.</summary>
  [TestFixture]
  [Category('v230xres23e')]
  TDLV230xres23eChainsTest = class
  strict private
    FWork: string;
    FDb: string;
    function Bound(pLine: Integer; const pName: string): string;
  public
    /// <summary>Indexes the fixture directory.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>K1 `X23eTbl^[I].Bump` with `X23eTbl: ^TX23eTbl`: the pointee array's element.</summary>
    [Test] procedure K1AnonymousPointerSubscript;
    /// <summary>K2 `with H do Find('c').Touch` / `Pick(1, 2).Touch`: the with routine's declared result.</summary>
    [Test] procedure K2WithRoutineCalledWithArgs;
    /// <summary>V1 `var V1:= X23eTbl^[I]; V1.Bump`: the var takes the element type.</summary>
    [Test] procedure V1InlineVarFromPointerSubscript;
    /// <summary>V2 `var V2:= X23eTbl^[2].Ac; V2.Twice`: a field of the element, then the Integer helper.</summary>
    [Test] procedure V2InlineVarFromElementField;
    /// <summary>V3 `var V3:= 'abc'; V3.Len`: a string literal is a string.</summary>
    [Test] procedure V3InlineVarFromStringLiteral;
    /// <summary>V4 `var V4:= 22; V4.Twice`: a decimal literal in range is an Integer.</summary>
    [Test] procedure V4InlineVarFromIntegerLiteral;
    /// <summary>C1 CONTROL `X23ePTbl^[I].Bump` (named pointer type) and `X23eMake().Find('b').Touch`.</summary>
    [Test] procedure C1NamedPointerAndCallChainControl;
    /// <summary>N1 NEGATIVE `var V5:= 'a'; V5.Len`: a one-character literal is a Char -- no string helper.</summary>
    [Test] procedure N1OneCharLiteralIsNoString;
    /// <summary>N2 NEGATIVE `var V6:= 3000000000; V6.Twice`: outside the Integer range -- no Integer helper.</summary>
    [Test] procedure N2LiteralOutOfIntegerRange;
    /// <summary>N3 NEGATIVE `with H do Missing('d').Touch`: nothing declares Missing -- Touch stays unbound.</summary>
    [Test] procedure N3UndeclaredWithRoutine;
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
  USE_UNIT = 'uX23eUse.pas';
  { fixture lines (tests\fixtures\v230xres23e\uX23eUse.pas) }
  LN_ANON_PTR = 19;
  LN_NAMED_PTR = 20;
  LN_WITH_FIND = 21;
  LN_WITH_PICK = 22;
  LN_CALL_CHAIN = 23;
  LN_V1_USE = 25;
  LN_V2_USE = 27;
  LN_V3_USE = 29;
  LN_V4_USE = 31;
  LN_V5_USE = 33;
  LN_V6_USE = 35;
  LN_MISSING = 36;

{ the symbol a call / member-access ref named pName on the line binds; a bound ref wins when the name has several
  refs on the line; '' when none binds }
function TDLV230xres23eChainsTest.Bound(pLine: Integer; const pName: string): string;
begin
  var Q: string:=
    'SELECT MAX(COALESCE((SELECT qualified_name FROM symbols WHERE id=r.symbol_id), r.external_target, '''')) AS b ' +
    'FROM refs r JOIN files f ON f.id=r.file_id WHERE f.path LIKE ''%\' + USE_UNIT + ''' AND r.start_line=' +
    IntToStr(pLine) + ' AND r.name_text=''' + pName + ''' AND r.kind IN (''call'', ''member-access'')';
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork, Q);
  Result:= if R.RowCount = 1 then R.Cell(0, 'b') else '<' + IntToStr(R.RowCount) + ' rows>';
end;

procedure TDLV230xres23eChainsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v230xres23e');
  FDb:= TPath.Combine(FWork, 'v230xres23e.sqlite');
  Assert.AreEqual(0, TCR.Index(TDLPaths.Repo('tests\fixtures\v230xres23e'), FDb, FWork).ExitCode, 'index exit');
end;

procedure TDLV230xres23eChainsTest.TearDownFixture;
begin
  if FWork <> '' then
    TDLWorkDir.Drop(FWork);
end;

procedure TDLV230xres23eChainsTest.K1AnonymousPointerSubscript;
begin
  Assert.AreEqual('uX23eTypes.TX23eRec.Bump', Bound(LN_ANON_PTR, 'Bump'), 'X23eTbl^[I].Bump');
end;

procedure TDLV230xres23eChainsTest.K2WithRoutineCalledWithArgs;
begin
  Assert.AreEqual('uX23eTypes.TX23eItem.Touch', Bound(LN_WITH_FIND, 'Touch'), 'with H do Find(''c'').Touch');
  Assert.AreEqual('uX23eTypes.TX23eItem.Touch', Bound(LN_WITH_PICK, 'Touch'), 'with H do Pick(1, 2).Touch');
end;

procedure TDLV230xres23eChainsTest.V1InlineVarFromPointerSubscript;
begin
  Assert.AreEqual('uX23eTypes.TX23eRec.Bump', Bound(LN_V1_USE, 'Bump'), 'V1.Bump');
end;

procedure TDLV230xres23eChainsTest.V2InlineVarFromElementField;
begin
  Assert.AreEqual('uX23eTypes.TX23eIntHelper.Twice', Bound(LN_V2_USE, 'Twice'), 'V2.Twice');
end;

procedure TDLV230xres23eChainsTest.V3InlineVarFromStringLiteral;
begin
  Assert.AreEqual('uX23eTypes.TX23eStrHelper.Len', Bound(LN_V3_USE, 'Len'), 'V3.Len');
end;

procedure TDLV230xres23eChainsTest.V4InlineVarFromIntegerLiteral;
begin
  Assert.AreEqual('uX23eTypes.TX23eIntHelper.Twice', Bound(LN_V4_USE, 'Twice'), 'V4.Twice');
end;

procedure TDLV230xres23eChainsTest.C1NamedPointerAndCallChainControl;
begin
  Assert.AreEqual('uX23eTypes.TX23eRec.Bump', Bound(LN_NAMED_PTR, 'Bump'), 'X23ePTbl^[I].Bump');
  Assert.AreEqual('uX23eTypes.TX23eItem.Touch', Bound(LN_CALL_CHAIN, 'Touch'), 'X23eMake().Find(''b'').Touch');
end;

procedure TDLV230xres23eChainsTest.N1OneCharLiteralIsNoString;
begin
  Assert.AreEqual('', Bound(LN_V5_USE, 'Len'), 'V5.Len');
end;

procedure TDLV230xres23eChainsTest.N2LiteralOutOfIntegerRange;
begin
  Assert.AreEqual('', Bound(LN_V6_USE, 'Twice'), 'V6.Twice');
end;

procedure TDLV230xres23eChainsTest.N3UndeclaredWithRoutine;
begin
  Assert.AreEqual('', Bound(LN_MISSING, 'Touch'), 'Missing(''d'').Touch');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230xres23eChainsTest);

end.