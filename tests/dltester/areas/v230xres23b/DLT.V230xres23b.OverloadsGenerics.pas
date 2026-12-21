unit DLT.V230xres23b.OverloadsGenerics;

/// <summary>2.3 row XRES23B. X1: an own-unit `overload` routine does not hide a used unit's `overload` routines of
/// the name -- Delphi ranks them as ONE set -- so a bare call is picked from the merged set (`XrbPut('a', 2)` in
/// XrbB binds XrbA's two-argument overload). X8: a member reached through a LIBRARY generic instance whose
/// argument is the site's own type parameter (`TComparer&lt;T&gt;.Default.Compare` inside TXrbSet&lt;T&gt;) binds the
/// member of the generic declaration (System.Generics.Defaults.IComparer.Compare).</summary>
/// <remarks>Fixtures tests\fixtures\v230xres23b (directory index) and tests\fixtures\v230xres23b-lib (project index
/// with the platform library DB, read only). RED on the base b55e42c21: A1 A2 B1 B2. Controls (green before and
/// after): AC1 (a string literal still picks the own one-argument overload, certain), AC2 (a project generic with
/// the site's parameter already binds), BC1 (a concrete `TComparer&lt;Integer&gt;`), BC2 (a cast `IEqualityComparer&lt;T&gt;(X)`).
/// Negatives: AN1 (an own routine WITHOUT `overload` hides the used unit's), AN2 (a used routine without `overload`
/// does not join), A2 (two one-argument overloads and a Variant argument: the tie is marked ambiguous, never
/// certain), BN1 (a member the generic declaration lacks stays unbound), BN2 (a member of the bare parameter `T`
/// stays unbound). Category v230xres23b.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Cross-unit overload sets and generic instances of the site's own parameter (2.3 row XRES23B).</summary>
  [TestFixture]
  [Category('v230xres23b')]
  TDLV230xres23bTest = class
  strict private
    FWork: string;
    FDb: string;
    FLibDb: string;
    FSetupError: string;
    function Site(const pDb, pFile: string; pLine: Integer; const pName, pKind: string): string;
  public
    /// <summary>Indexes both fixtures into scratch DBs (the library one read only).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A1 `XrbPut('a', 2)` in XrbB: the used unit's two-argument overload, certain.</summary>
    [Test] procedure A1UsedUnitOverloadJoinsTheSet;
    /// <summary>A2 `XrbPut(V)` (Variant) fits the own and the used one-argument overloads: ambiguous.</summary>
    [Test] procedure A2TieAcrossUnitsIsAmbiguous;
    /// <summary>AC1 CONTROL `XrbPut('own')`: the own string overload, certain.</summary>
    [Test] procedure AC1OwnOverloadStillWins;
    /// <summary>AC2 CONTROL `TXrbBox&lt;T&gt;.Default.Compare` on a project generic binds IXrbCmp.Compare.</summary>
    [Test] procedure AC2ProjectGenericOfSiteParamBinds;
    /// <summary>AN1 NEGATIVE XrbC's own XrbSolo has no `overload`: it hides XrbA's.</summary>
    [Test] procedure AN1NonOverloadOwnRoutineHides;
    /// <summary>AN2 NEGATIVE XrbA's XrbBare has no `overload`: it does not join XrbB's set.</summary>
    [Test] procedure AN2NonOverloadUsedRoutineStaysOut;
    /// <summary>B1 `TComparer&lt;T&gt;.Default.Compare`: System.Generics.Defaults.IComparer.Compare.</summary>
    [Test] procedure B1ComparerDefaultOfSiteParamBinds;
    /// <summary>B2 `TEqualityComparer&lt;T&gt;.Default.GetHashCode`: IEqualityComparer.GetHashCode.</summary>
    [Test] procedure B2EqualityComparerDefaultOfSiteParamBinds;
    /// <summary>BC1 CONTROL `TComparer&lt;Integer&gt;.Default.Compare` binds IComparer.Compare.</summary>
    [Test] procedure BC1ConcreteInstanceBinds;
    /// <summary>BC2 CONTROL the cast `IEqualityComparer&lt;T&gt;(FEq).Equals` binds IEqualityComparer.Equals.</summary>
    [Test] procedure BC2CastOfSiteParamBinds;
    /// <summary>BN1 NEGATIVE `TComparer&lt;T&gt;.Default.NoSuchMember` stays unbound.</summary>
    [Test] procedure BN1UndeclaredMemberStaysUnbound;
    /// <summary>BN2 NEGATIVE `L.First.ToString` (First answers the bare T) stays unbound.</summary>
    [Test] procedure BN2BareParameterMemberStaysUnbound;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

const
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-21 XRES23B: the platform library DB lives at this fixed machine path (as v220x8); read only
  MSG_LEN = 900;
  UNIT_B = 'XrbB.pas';
  UNIT_LIB = 'XrbLibCases.pas';
  LINE_PUT2 = 26;
  LINE_PUTOWN = 27;
  LINE_PUTVAR = 28;
  LINE_BARE = 29;
  LINE_SOLO = 21;
  LINE_BOX = 37;
  LINE_CMP = 24;
  LINE_HASH = 25;
  LINE_CMPINT = 26;
  LINE_CAST = 27;
  LINE_NOSUCH = 28;
  LINE_BARET = 30;
  GD = 'System.Generics.Defaults.';
  NO_EDGE = '|-|-';
  UNBOUND = '-' + NO_EDGE;

{ external target|edge confidence|edge target qname -- or '<n refs>' when the site is not unique. }
function TDLV230xres23bTest.Site(const pDb, pFile: string; pLine: Integer; const pName, pKind: string): string;
begin
  var R: TDLSqlResult:= TCR.Sql(pDb, FWork,
    'SELECT COALESCE(r.external_target,''-'') AS et, COALESCE(ce.confidence,''-'') AS c, ' +
    'COALESCE(t.qualified_name,''-'') AS tq FROM refs r JOIN files f ON f.id=r.file_id ' +
    'LEFT JOIN call_edges ce ON ce.ref_id=r.id LEFT JOIN symbols t ON t.id=ce.target_symbol_id ' +
    'WHERE f.path LIKE ''%\' + pFile + ''' AND r.start_line=' + IntToStr(pLine) +
    ' AND r.name_text=''' + pName + ''' AND r.kind=''' + pKind + '''');
  if R.RowCount <> 1 then Exit('<' + IntToStr(R.RowCount) + ' refs>');
  Result:= R.Cell(0, 'et') + '|' + R.Cell(0, 'c') + '|' + R.Cell(0, 'tq');
end;

procedure TDLV230xres23bTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v230xres23b');
  FDb:= TPath.Combine(FWork, 'x1.sqlite');
  FLibDb:= TPath.Combine(FWork, 'x8.sqlite');
  Assert.AreEqual(0, TCR.Index(TDLPaths.Repo('tests\fixtures\v230xres23b'), FDb, FWork).ExitCode, 'index exit');
  var Ix: TDLRunResult:= TDLEngine.Run(['index', '--project', TDLPaths.Repo('tests\fixtures\v230xres23b-lib\XrbLib.dpr'),
    '--db', FLibDb, '--library-db', LIBRARY_DB], FWork);
  if not TFile.Exists(FLibDb) then
    FSetupError:= 'library index made no db: ' + Copy(Ix.StdOut + Ix.StdErr, 1, MSG_LEN);
end;

procedure TDLV230xres23bTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV230xres23bTest.A1UsedUnitOverloadJoinsTheSet;
begin
  var E: string:= Site(FDb, UNIT_B, LINE_PUT2, 'XrbPut', 'call');
  Assert.AreEqual('-|certain|XrbA.XrbPut', E, 'XrbPut(''a'', 2)');
end;

procedure TDLV230xres23bTest.A2TieAcrossUnitsIsAmbiguous;
begin
  var E: string:= Site(FDb, UNIT_B, LINE_PUTVAR, 'XrbPut', 'call');
  Assert.IsTrue(E.StartsWith('-|ambiguous|'), 'XrbPut(V)=' + E);
end;

procedure TDLV230xres23bTest.AC1OwnOverloadStillWins;
begin
  var E: string:= Site(FDb, UNIT_B, LINE_PUTOWN, 'XrbPut', 'call');
  Assert.AreEqual('-|certain|XrbB.XrbPut', E, 'XrbPut(''own'')');
end;

procedure TDLV230xres23bTest.AC2ProjectGenericOfSiteParamBinds;
begin
  var E: string:= Site(FDb, 'XrbGen.pas', LINE_BOX, 'Compare', 'call');
  Assert.AreEqual('-|certain|XrbGen.IXrbCmp.Compare', E, 'TXrbBox<T>.Default.Compare');
end;

procedure TDLV230xres23bTest.AN1NonOverloadOwnRoutineHides;
begin
  var E: string:= Site(FDb, 'XrbC.pas', LINE_SOLO, 'XrbSolo', 'call');
  Assert.AreEqual('-|certain|XrbC.XrbSolo', E, 'XrbSolo(''c'', 4)');
end;

procedure TDLV230xres23bTest.AN2NonOverloadUsedRoutineStaysOut;
begin
  var E: string:= Site(FDb, UNIT_B, LINE_BARE, 'XrbBare', 'call');
  Assert.AreEqual('-|certain|XrbB.XrbBare', E, 'XrbBare(''b'', 3)');
end;

procedure TDLV230xres23bTest.B1ComparerDefaultOfSiteParamBinds;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(GD + 'IComparer.Compare' + NO_EDGE, Site(FLibDb, UNIT_LIB, LINE_CMP, 'Compare', 'call'), 'Compare');
end;

procedure TDLV230xres23bTest.B2EqualityComparerDefaultOfSiteParamBinds;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(GD + 'IEqualityComparer.GetHashCode' + NO_EDGE,
    Site(FLibDb, UNIT_LIB, LINE_HASH, 'GetHashCode', 'call'), 'GetHashCode');
end;

procedure TDLV230xres23bTest.BC1ConcreteInstanceBinds;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(GD + 'IComparer.Compare' + NO_EDGE, Site(FLibDb, UNIT_LIB, LINE_CMPINT, 'Compare', 'call'), 'Compare');
end;

procedure TDLV230xres23bTest.BC2CastOfSiteParamBinds;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(GD + 'IEqualityComparer.Equals' + NO_EDGE, Site(FLibDb, UNIT_LIB, LINE_CAST, 'Equals', 'call'), 'Equals');
end;

procedure TDLV230xres23bTest.BN1UndeclaredMemberStaysUnbound;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(UNBOUND, Site(FLibDb, UNIT_LIB, LINE_NOSUCH, 'NoSuchMember', 'call'), 'NoSuchMember');
end;

procedure TDLV230xres23bTest.BN2BareParameterMemberStaysUnbound;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(UNBOUND, Site(FLibDb, UNIT_LIB, LINE_BARET, 'ToString', 'member-access'), 'ToString');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230xres23bTest);
end.