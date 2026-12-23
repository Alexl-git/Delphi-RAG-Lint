unit DLT.V240x6num24.OwnSetOrder;

/// <summary>2.4 row X6NUM24: a bare call in a unit that declares its OWN `overload` routine of the name, where two
/// USED units declare the name too. Delphi ranks the own set together with the used units' routines the compiler
/// can SEE: walking the uses clause from the LAST unit back, each unit whose routines all carry `overload` joins,
/// and the first unit with a plain routine of the name stops the walk -- that plain routine is hidden behind the own
/// set and hides every earlier unit (dcc64 proof, DESIGN.md section 4: uProbeOwn compiles, uProbeA / uProbeB do not).
/// The base merged every used unit's `overload` routine regardless of uses order, so `P1(1)` with
/// `uses X6nA, X6nB` bound X6nA.P1 (overload, Integer) although X6nB.P1 (no `overload`, listed later) cuts it off.</summary>
/// <remarks>Fixture tests\fixtures\v240x6num24. RED on the base (v2.3.0): X1 X2 (bind X6nA.P1) and X3 (binds
/// X6nA.P2 certain although an unresolved later unit may cut it off). X4 (green before and after, but RED on the
/// first cut of the fix, which made every unresolved later unit undecided): a cut that cannot change the pick stays
/// certain. Controls (green before and after): P1 (B
/// listed first: A is the latest, its `overload` routine joins), P2 (both used units carry `overload`: numeric
/// ranking still picks A's exact Integer over B's Int64), P3 (no own routine: rung 2 already follows uses order),
/// C1 / C2 (qualified calls are unchanged). X1 / X2 expect the OWN routine, as dcc64 binds it (13.2, 2026-12-22).
/// Category v240x6num24.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Uses order decides which used-unit routines join an own-unit overload set (2.4 row X6NUM24).</summary>
  [TestFixture]
  [Category('v240x6num24')]
  TDLV240x6num24OwnSetOrderTest = class
  strict private
    FWork: string;
    FDb: string;
    function Bound(const pFile: string; pLine: Integer; const pName: string): string;
  public
    /// <summary>Indexes tests\fixtures\v240x6num24 into a scratch DB.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>X1 `P1(1)` in a plain routine, own P1(Double) overload, `uses X6nA, X6nB`: X6nB.P1 (the later unit,
    /// no `overload`) is hidden behind the own set and cuts X6nA.P1 off, so the own P1(Double) is the only
    /// candidate.</summary>
    [Test] procedure X1LaterUnitHidesEarlierOverload;
    /// <summary>X2 the same call inside a method of a class (rung 4 path instead of the unit-typed rung 3).</summary>
    [Test] procedure X2LaterUnitHidesEarlierOverloadInMethod;
    /// <summary>X3 `P2(1)` with `uses X6nA, X6nB, Missing.Kit`: the unresolved later unit may declare P2 without
    /// `overload` and hide both -- undecided, never certain.</summary>
    [Test] procedure X3UnresolvedLaterUnitIsUndecided;
    /// <summary>X4 `P2(1, 2)` with `uses X6nA, X6nB, Missing.Kit` and an own two-argument P2: the unresolved unit
    /// may cut the used P2 routines off, but they take one argument, so the pick is the own P2 either way --
    /// certain, not undecided (positive control for X3).</summary>
    [Test] procedure X4UnresolvedCutThatCannotChangeThePickIsDecided;
    /// <summary>P1 `uses X6nB, X6nA`: X6nA is the latest, its `overload` P1 joins the own set and wins.</summary>
    [Test] procedure P1LatestOverloadUnitJoins;
    /// <summary>P2 `P2(1)`, both used units `overload`: the exact Integer of X6nA beats X6nB's Int64.</summary>
    [Test] procedure P2NumericRankingInsideKeptSet;
    /// <summary>P3 no own routine: `P1(1)` binds X6nB.P1 (rung 2, uses order).</summary>
    [Test] procedure P3NoOwnRoutineLaterUnitWins;
    /// <summary>C1 `X6nA.P1(1)` qualified: X6nA.P1.</summary>
    [Test] procedure C1QualifiedEarlierUnchanged;
    /// <summary>C2 `X6nB.P1(1)` qualified: X6nB.P1.</summary>
    [Test] procedure C2QualifiedLaterUnchanged;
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
  UNIT_SET   = 'uOwnSet.pas';
  UNIT_METH  = 'uOwnMeth.pas';
  UNIT_MISS  = 'uOwnMissing.pas';
  UNIT_MISS2 = 'uOwnMissSame.pas';
  UNIT_SWAP  = 'uOwnSwap.pas';
  UNIT_ALL   = 'uOwnAll.pas';
  UNIT_NOOWN = 'uNoOwn.pas';
  LINE_CALL  = 19;
  LINE_QUALA = 20;
  LINE_QUALB = 21;
  LINE_METH  = 22;
  LINE_NOOWN = 14;
  OWN_SET_P1 = 'uOwnSet.P1|certain';
  OWN_METH_P1= 'uOwnMeth.P1|certain';
  B_P1       = 'X6nB.P1|certain';
  A_P1       = 'X6nA.P1|certain';
  A_P2       = 'X6nA.P2|certain';
  NONE       = '-|';

{ refs.symbol_id qname|edge confidence -- or '<n refs>' when the site is not unique. }
function TDLV240x6num24OwnSetOrderTest.Bound(const pFile: string; pLine: Integer; const pName: string): string;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COALESCE(s.qualified_name,''-'') AS sq, COALESCE(ce.confidence,''-'') AS c ' +
    'FROM refs r JOIN files f ON f.id=r.file_id ' +
    'LEFT JOIN symbols s ON s.id=r.symbol_id LEFT JOIN call_edges ce ON ce.ref_id=r.id ' +
    'WHERE f.path LIKE ''%\' + pFile + ''' AND r.start_line=' + IntToStr(pLine) +
    ' AND r.name_text=''' + pName + ''' AND r.kind=''call''');
  if R.RowCount <> 1 then Exit('<' + IntToStr(R.RowCount) + ' refs>');
  Result:= R.Cell(0, 'sq') + '|' + R.Cell(0, 'c');
end;

procedure TDLV240x6num24OwnSetOrderTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v240x6num24');
  FDb:= TPath.Combine(FWork, 'v240x6num24.sqlite');
  Assert.AreEqual(0, TCR.Index(TDLPaths.Repo('tests\fixtures\v240x6num24'), FDb, FWork).ExitCode, 'index exit');
end;

procedure TDLV240x6num24OwnSetOrderTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV240x6num24OwnSetOrderTest.X1LaterUnitHidesEarlierOverload;
begin
  Assert.AreEqual(OWN_SET_P1, Bound(UNIT_SET, LINE_CALL, 'P1'));
end;

procedure TDLV240x6num24OwnSetOrderTest.X2LaterUnitHidesEarlierOverloadInMethod;
begin
  Assert.AreEqual(OWN_METH_P1, Bound(UNIT_METH, LINE_METH, 'P1'));
end;

procedure TDLV240x6num24OwnSetOrderTest.X3UnresolvedLaterUnitIsUndecided;
begin
  var E: string:= Bound(UNIT_MISS, LINE_CALL, 'P2');
  Assert.IsTrue(E.StartsWith(NONE), 'P2=' + E);
end;

procedure TDLV240x6num24OwnSetOrderTest.X4UnresolvedCutThatCannotChangeThePickIsDecided;
begin
  Assert.AreEqual('uOwnMissSame.P2|certain', Bound(UNIT_MISS2, LINE_CALL, 'P2'));
end;

procedure TDLV240x6num24OwnSetOrderTest.P1LatestOverloadUnitJoins;
begin
  Assert.AreEqual(A_P1, Bound(UNIT_SWAP, LINE_CALL, 'P1'));
end;

procedure TDLV240x6num24OwnSetOrderTest.P2NumericRankingInsideKeptSet;
begin
  Assert.AreEqual(A_P2, Bound(UNIT_ALL, LINE_CALL, 'P2'));
end;

procedure TDLV240x6num24OwnSetOrderTest.P3NoOwnRoutineLaterUnitWins;
begin
  Assert.AreEqual(B_P1, Bound(UNIT_NOOWN, LINE_NOOWN, 'P1'));
end;

procedure TDLV240x6num24OwnSetOrderTest.C1QualifiedEarlierUnchanged;
begin
  Assert.AreEqual(A_P1, Bound(UNIT_SET, LINE_QUALA, 'P1'));
end;

procedure TDLV240x6num24OwnSetOrderTest.C2QualifiedLaterUnchanged;
begin
  Assert.AreEqual(B_P1, Bound(UNIT_SET, LINE_QUALB, 'P1'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240x6num24OwnSetOrderTest);

end.
