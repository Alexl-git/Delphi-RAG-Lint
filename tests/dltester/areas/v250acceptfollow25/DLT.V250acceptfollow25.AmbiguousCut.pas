unit DLT.V250acceptfollow25.AmbiguousCut;

/// <summary>A bare call to an own-unit `overload` set that a used unit's overloads join, with an UNRESOLVED unit
/// listed later that may cut the used ones off. When the whole set gives only an ambiguous pick there is no certain
/// answer for the cut to contradict: the call keeps an ambiguous edge, on the routine the cut set picks for certain.
/// 2.4.0 dropped the edge (JvJCLUtils.DrawTextW calling its PWideChar overload).</summary>
/// <remarks>Fixture tests\fixtures\v250acceptfollow25. RED on 2.4.0: X1 X2 (no edge). dcc64 13.2 runs the PWideChar
/// overload whether the unresolved unit declares the name or not. Controls (green before and after): P1 (a CERTAIN
/// pick the cut changes stays undecided, no edge), C1 / C2 (every unit resolved: ambiguous Draw, certain Pick).
/// Category v250acceptfollow25.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>An unresolved used unit and an ambiguous overload set (2.5 row ACCEPTFOLLOW25).</summary>
  [TestFixture]
  [Category('v250acceptfollow25')]
  TDLV250AmbiguousCutTest = class
  strict private
    FWork: string;
    FDb  : string;
    function Bound(const pUnit, pMarker, pName: string): string;
  public
    /// <summary>Indexes tests\fixtures\v250acceptfollow25 into a scratch DB.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>X1 `Draw(N, PWideChar(T), ..)` in a plain routine: ambiguous edge to the own PWideChar overload.</summary>
    [Test] procedure X1PlainCallKeepsAmbiguousEdge;
    /// <summary>X2 the same call in a method (unit-level rung instead of the unit-typed one).</summary>
    [Test] procedure X2MethodCallKeepsAmbiguousEdge;
    /// <summary>P1 `Pick(1)`: AfUsed's Integer wins for certain, the cut would leave the own Double: no edge.</summary>
    [Test] procedure P1CertainPickChangedByCutStaysUndecided;
    /// <summary>C1 every used unit resolved: the Draw call is an ambiguous edge.</summary>
    [Test] procedure C1ResolvedUsesStayAmbiguous;
    /// <summary>C2 every used unit resolved: Pick(1) binds AfUsed.Pick for certain.</summary>
    [Test] procedure C2ResolvedUsesPickIsCertain;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.CR,
  DLT.Json,
  DLT.Paths,
  DLT.TwinKit,
  DLT.WorkDir;

const
  FIXTURE     = 'tests\fixtures\v250acceptfollow25';
  UNIT_MISS   = 'AfMissing';
  UNIT_KNOWN  = 'AfKnown';
  MARK_PLAIN  = 'PLAINCALL';
  MARK_METHOD = 'METHODCALL';
  MARK_PICK   = 'PICKCALL';
  NAME_DRAW   = 'Draw';
  NAME_PICK   = 'Pick';
  OWN_PCHAR   = 'AfMissing.Draw(N: TNode; T: PWideChar; Len: Integer; Flags: Integer): Integer|ambiguous';
  NO_EDGE     = '-|-';

{ `<target qname><signature>|<confidence>` of the call edge at the marked line, '-|-' without an edge, or
  '<n refs>' when the site is not unique. }
function TDLV250AmbiguousCutTest.Bound(const pUnit, pMarker, pName: string): string;
begin
  var Line: Integer:= TTwinKit.LineOf(TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + pUnit + '.pas')), pMarker);
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COALESCE(s.qualified_name || s.signature,''-'') AS sq, COALESCE(ce.confidence,''-'') AS c ' +
    'FROM refs r JOIN files f ON f.id=r.file_id LEFT JOIN call_edges ce ON ce.ref_id=r.id ' +
    'LEFT JOIN symbols s ON s.id=ce.target_symbol_id ' +
    'WHERE f.path LIKE ''%\' + pUnit + '.pas'' AND r.start_line=' + IntToStr(Line) +  // dl:ok sql-like-leading-wildcard@9c19 -- REVIEWED 2026-12-23 ACCEPTFOLLOW25: a three-file scratch index; the scratch folder in front of the unit name is not fixed
    ' AND r.name_text=''' + pName + ''' AND r.kind=''call''');
  if R.RowCount <> 1 then Exit('<' + IntToStr(R.RowCount) + ' refs>');
  Result:= R.Cell(0, 'sq') + '|' + R.Cell(0, 'c');
end;

procedure TDLV250AmbiguousCutTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v250acceptfollow25');
  FDb  := TPath.Combine(FWork, 'v250acceptfollow25.sqlite');
  Assert.AreEqual(0, TCR.Index(TDLPaths.Repo(FIXTURE), FDb, FWork).ExitCode, 'index exit');
end;

procedure TDLV250AmbiguousCutTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV250AmbiguousCutTest.X1PlainCallKeepsAmbiguousEdge;
begin
  Assert.AreEqual(OWN_PCHAR, Bound(UNIT_MISS, MARK_PLAIN, NAME_DRAW));
end;

procedure TDLV250AmbiguousCutTest.X2MethodCallKeepsAmbiguousEdge;
begin
  Assert.AreEqual(OWN_PCHAR, Bound(UNIT_MISS, MARK_METHOD, NAME_DRAW));
end;

procedure TDLV250AmbiguousCutTest.P1CertainPickChangedByCutStaysUndecided;
begin
  Assert.AreEqual(NO_EDGE, Bound(UNIT_MISS, MARK_PICK, NAME_PICK));
end;

procedure TDLV250AmbiguousCutTest.C1ResolvedUsesStayAmbiguous;
begin
  var E: string:= Bound(UNIT_KNOWN, MARK_PLAIN, NAME_DRAW);
  Assert.IsTrue(E.StartsWith('AfKnown.Draw(') and E.EndsWith('|ambiguous'), E);
end;

procedure TDLV250AmbiguousCutTest.C2ResolvedUsesPickIsCertain;
begin
  Assert.AreEqual('AfUsed.Pick(X: Integer): Integer|certain', Bound(UNIT_KNOWN, MARK_PICK, NAME_PICK));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250AmbiguousCutTest);

end.
