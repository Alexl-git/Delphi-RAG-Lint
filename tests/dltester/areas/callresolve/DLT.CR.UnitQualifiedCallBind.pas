unit DLT.CR.UnitQualifiedCallBind;

/// <summary>A unit-qualified routine call (`Qual.Lib.DoIt`, `uQualHelp.DoIt`, an own-unit `uQualUse.Helper`)
/// binds to the routine of the named unit with ONE certain edge; arity picks the overload; a typed local
/// that shadows the unit name wins; a missing routine, an untyped shadow and an undecided `with` bind
/// nothing.</summary>
/// <remarks>Twin of tests\callresolve\run_unit_qualified_call_bind.ps1. The old runner has 5 Check lines
/// executing 11 times (6 positive cases, overload arity, typed shadow, 3 negatives); this twin makes 11
/// tests, one per executed check (11 checks -> 11 tests). Fixtures\unitqual. Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_unit_qualified_call_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrUnitQualifiedCallBindTest = class
  strict private
    FWork: string;
    FDb: string;
    FUse: TArray<string>;
    function LineOf(const pMarker: string): Integer;
    function EdgesAt(pLine: Integer; const pName: string): TArray<TArray<string>>;
  public
    /// <summary>Indexes the fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>check 1: exactly one certain edge to the target, and refs.symbol_id equals the edge target.</summary>
    /// <param name="pMarker">Marker comment of the fixture line.</param>
    /// <param name="pName">Call name.</param>
    /// <param name="pTarget">Expected qualified name.</param>
    [Test]
    [TestCase('POS-CALL', 'POS-CALL,DoIt,Qual.Lib.DoIt')]
    [TestCase('POS-FUNC', 'POS-FUNC,Twice,Qual.Lib.Twice')]
    [TestCase('POS-PARENLESS', 'POS-PARENLESS,Ready,Qual.Lib.Ready')]
    [TestCase('POS-OVERLOAD', 'POS-OVERLOAD,Over,Qual.Lib.Over')]
    [TestCase('POS-OWN-UNIT', 'POS-OWN-UNIT,Helper,uQualUse.Helper')]
    [TestCase('POS-SIMPLE-UNIT', 'POS-SIMPLE-UNIT,DoIt,uQualHelp.DoIt')]
    procedure CertainEdge(const pMarker, pName, pTarget: string);
    /// <summary>check 2: POS-OVERLOAD arity picks the (A, B) overload.</summary>
    [Test] procedure OverloadArityPicksAB;
    /// <summary>check 3: SHADOW-TYPED the local of type TLocal wins -> TLocal.DoIt.</summary>
    [Test] procedure TypedShadowWins;
    /// <summary>check 4: no edge and no refs.symbol_id.</summary>
    /// <param name="pMarker">Marker comment of the fixture line.</param>
    /// <param name="pName">Call name.</param>
    [Test]
    [TestCase('NEG-MISSING', 'NEG-MISSING,Missing')]
    [TestCase('NEG-SHADOW-UNTYPED', 'NEG-SHADOW-UNTYPED,DoIt')]
    [TestCase('NEG-WITH-UNDECIDED', 'NEG-WITH-UNDECIDED,DoIt')]
    procedure BindsNothing(const pMarker, pName: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Json,
  DLT.WorkDir;

function TDLCrUnitQualifiedCallBindTest.LineOf(const pMarker: string): Integer;
begin
  Result:= -1;
  var Hits: Integer:= 0;
  for var I: Integer:= 0 to High(FUse) do
    if FUse[I].Contains('// ' + pMarker) then
    begin
      Inc(Hits);
      Result:= I + 1;
    end;
  if Hits <> 1 then
    raise EInvalidOpException.Create('marker ''' + pMarker + ''' found ' + IntToStr(Hits) + ' times in the fixture');
end;

function TDLCrUnitQualifiedCallBindTest.EdgesAt(pLine: Integer; const pName: string): TArray<TArray<string>>;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT r.id, r.kind, r.symbol_id, ce.target_symbol_id AS tid, ce.confidence AS conf, t.qualified_name AS tq, t.signature AS tsig ' +
    'FROM refs r JOIN files f ON f.id = r.file_id JOIN call_edges ce ON ce.ref_id = r.id JOIN symbols t ON t.id = ce.target_symbol_id ' +
    'WHERE f.path LIKE ''%uQualUse.pas'' AND r.start_line = ' + IntToStr(pLine) + ' AND r.name_text = ''' + pName + '''');
  Result:= nil;
  for var I: Integer:= 0 to R.RowCount - 1 do
    Result:= Result + [[R.Cell(I, 'tq'), R.Cell(I, 'conf'), R.Cell(I, 'kind'), R.Cell(I, 'symbol_id'), R.Cell(I, 'tid'), R.Cell(I, 'tsig')]];
end;

procedure TDLCrUnitQualifiedCallBindTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('unitqual', ['unitqual\Qual.Lib.pas', 'unitqual\uQualHelp.pas', 'unitqual\uQualUse.pas'], Src);
  FDb:= TPath.Combine(FWork, 'unitqual.sqlite');
  TCR.Index(Src, FDb, FWork);
  FUse:= TFile.ReadAllLines(TPath.Combine(Src, 'uQualUse.pas'));
end;

procedure TDLCrUnitQualifiedCallBindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrUnitQualifiedCallBindTest.CertainEdge(const pMarker, pName, pTarget: string);
begin
  var R: TArray<TArray<string>>:= EdgesAt(LineOf(pMarker), pName);
  Assert.IsTrue(Length(R) = 1, pMarker + ' edges');
  Assert.IsTrue((R[0][0] = pTarget) and (R[0][1] = 'certain') and (R[0][3] = R[0][4]),
    'tq=' + R[0][0] + ' conf=' + R[0][1] + ' kind=' + R[0][2] + ' sid=' + R[0][3]);
end;

procedure TDLCrUnitQualifiedCallBindTest.OverloadArityPicksAB;
begin
  var R: TArray<TArray<string>>:= EdgesAt(LineOf('POS-OVERLOAD'), 'Over');
  Assert.IsTrue(Length(R) = 1, 'edges');
  Assert.IsTrue(R[0][5].Contains('A, B'), 'sig=' + R[0][5]);
end;

procedure TDLCrUnitQualifiedCallBindTest.TypedShadowWins;
begin
  var R: TArray<TArray<string>>:= EdgesAt(LineOf('SHADOW-TYPED'), 'DoIt');
  Assert.IsTrue(Length(R) = 1, 'edges');
  Assert.IsTrue(R[0][0].EndsWith('TLocal.DoIt'), 'tq=' + R[0][0]);
end;

procedure TDLCrUnitQualifiedCallBindTest.BindsNothing(const pMarker, pName: string);
begin
  var Ln: Integer:= LineOf(pMarker);
  var E: TArray<TArray<string>>:= EdgesAt(Ln, pName);
  var S: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT r.symbol_id AS sid FROM refs r JOIN files f ON f.id = r.file_id WHERE f.path LIKE ''%uQualUse.pas'' ' +
    'AND r.start_line = ' + IntToStr(Ln) + ' AND r.name_text = ''' + pName + ''' AND r.symbol_id IS NOT NULL');
  Assert.IsTrue((Length(E) = 0) and (S.RowCount = 0), 'edges=' + IntToStr(Length(E)) + ' bound=' + IntToStr(S.RowCount));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrUnitQualifiedCallBindTest);

end.
