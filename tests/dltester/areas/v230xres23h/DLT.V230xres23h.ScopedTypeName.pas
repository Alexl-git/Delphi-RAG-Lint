unit DLT.V230xres23h.ScopedTypeName;

/// <summary>2.3 row XRES23H. A head type name that the project declares too (`TArray`: Spring.TArray in ORM3 CLIENT)
/// is the type the site's scope names: the declaring unit used LAST wins (Delphi). When that is a library unit
/// (System.Generics.Collections), the library answers -- a visible library helper of it (ArrayHelper.TArrayHelper)
/// hides its members, else the type's own member; when it is the PROJECT unit, the project answers and the library
/// helper of the RTL type never applies.</summary>
/// <remarks>Fixture tests\fixtures\v230xres23h-lib (project index with the platform library DB, read only).
/// Fixture tests\fixtures\v230xres23h-tie: no project TArray, two library ones (Spring, RTL) -- the unit used last.
/// Controls: HC1 (project TArray in scope binds the project member), T3. Negatives: TN1, HN1 (project TArray in scope: the
/// RTL helper's Add stays unbound), HN2 (no declaration anywhere). Category v230xres23h.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>A project-declared type name versus the library type in scope at the site (2.3 row XRES23H).</summary>
  [TestFixture]
  [Category('v230xres23h')]
  TDLV230xres23hTest = class
  strict private
    FWork: string;
    FDb: string;
    FDbTie: string;
    FSetupError: string;
    function Site(const pDb, pUnit: string; pLine: Integer; const pName, pKind: string): string;
  public
    /// <summary>Indexes the fixture into a scratch DB with the platform library DB (read only).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>H1 `TArray.Add&lt;Integer&gt;` with the RTL TArray in scope: ArrayHelper.TArrayHelper.Add.</summary>
    [Test] procedure H1LibraryHelperOfScopedLibraryType;
    /// <summary>H2 `TArray.Contains&lt;Integer&gt;`: the helper hides the RTL TArray.Contains -- the helper's.</summary>
    [Test] procedure H2LibraryHelperHidesTypeMember;
    /// <summary>H3 `TArray.Sort&lt;Integer&gt;`: no helper declares it -- the RTL TArray.Sort.</summary>
    [Test] procedure H3ScopedLibraryTypeOwnMember;
    /// <summary>HN2 NEGATIVE `TArray.NoSuch&lt;Integer&gt;`: neither the helper nor TArray declares it.</summary>
    [Test] procedure HN2UndeclaredStaysUnbound;
    /// <summary>HC1 CONTROL `TArray.Own` with the project TArray in scope: XrhOwnArr.TArray.Own, certain.</summary>
    [Test] procedure HC1ProjectTypeInScopeBindsProject;
    /// <summary>HN1 NEGATIVE `TArray.Add&lt;Integer&gt;` with the project TArray in scope: unbound (the helper is the RTL
    /// type's, not the project's).</summary>
    [Test] procedure HN1ProjectTypeInScopeIgnoresLibraryHelper;
    /// <summary>T1 (ORM3 Blueprint4 shape, no project TArray) Spring then System.Generics.Collections used:
    /// `TArray.Add&lt;Integer&gt;` is ArrayHelper.TArrayHelper.Add.</summary>
    [Test] procedure T1LibraryTieUsedLastWins;
    /// <summary>T2 same site: `TArray.Contains&lt;Integer&gt;` is the helper's (it hides the RTL TArray.Contains).</summary>
    [Test] procedure T2LibraryTieHelperHidesMember;
    /// <summary>T3 CONTROL Spring used last: `TArray.Contains&lt;Integer&gt;` is Spring.TArray.Contains -- the RTL
    /// TArray's helper does not help Spring.TArray.</summary>
    [Test] procedure T3SpringUsedLastBindsSpring;
    /// <summary>TN1 NEGATIVE Spring used last: `TArray.Add&lt;Integer&gt;` stays unbound (Spring.TArray declares no
    /// Add; the helper is the RTL type's).</summary>
    [Test] procedure TN1SpringUsedLastIgnoresRtlHelper;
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
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-21 XRES23H: the platform library DB lives at this fixed machine path (as v230xres23d); read only
  MSG_LEN = 900;
  UNIT_LIB = 'XrhLibScope.pas';
  UNIT_OWN = 'XrhOwnScope.pas';
  UNIT_TIE_GEN = 'XrhTieGen.pas';
  UNIT_TIE_SPRING = 'XrhTieSpring.pas';
  LINE_TIE_FIRST = 22;
  LINE_TIE_SECOND = 23;
  LINE_ADD = 22;
  LINE_CONTAINS = 23;
  LINE_SORT = 24;
  LINE_NOSUCH = 25;
  LINE_OWN = 22;
  LINE_OWN_ADD = 23;
  KIND_CALL = 'call';
  KIND_MEMBER = 'member-access';
  HELPER = 'ArrayHelper.TArrayHelper.';
  NO_EDGE = '|-|-';
  UNBOUND = '-' + NO_EDGE;

{ external target|edge confidence|edge target qname -- or '<n refs>' when the site is not unique. }
function TDLV230xres23hTest.Site(const pDb, pUnit: string; pLine: Integer; const pName, pKind: string): string;
begin
  var R: TDLSqlResult:= TCR.Sql(pDb, FWork,
    'SELECT COALESCE(r.external_target,''-'') AS et, COALESCE(ce.confidence,''-'') AS c, ' +
    'COALESCE(t.qualified_name,''-'') AS tq FROM refs r JOIN files f ON f.id=r.file_id ' +
    'LEFT JOIN call_edges ce ON ce.ref_id=r.id LEFT JOIN symbols t ON t.id=ce.target_symbol_id ' +
    'WHERE f.path LIKE ''%\' + pUnit + ''' AND r.start_line=' + IntToStr(pLine) +
    ' AND r.name_text=''' + pName + ''' AND r.kind=''' + pKind + '''');
  if R.RowCount <> 1 then Exit('<' + IntToStr(R.RowCount) + ' refs>');
  Result:= R.Cell(0, 'et') + '|' + R.Cell(0, 'c') + '|' + R.Cell(0, 'tq');
end;

procedure TDLV230xres23hTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v230xres23h');
  FDb:= TPath.Combine(FWork, 'xrh.sqlite');
  var Ix: TDLRunResult:= TDLEngine.Run(['index', '--project', TDLPaths.Repo('tests\fixtures\v230xres23h-lib\XrhLib.dpr'),
    '--db', FDb, '--library-db', LIBRARY_DB], FWork);
  if not TFile.Exists(FDb) then
    FSetupError:= 'library index made no db: ' + Copy(Ix.StdOut + Ix.StdErr, 1, MSG_LEN);
  FDbTie:= TPath.Combine(FWork, 'xrhtie.sqlite');
  var IxTie: TDLRunResult:= TDLEngine.Run(['index', '--project', TDLPaths.Repo('tests\fixtures\v230xres23h-tie\XrhTie.dpr'),
    '--db', FDbTie, '--library-db', LIBRARY_DB], FWork);
  if not TFile.Exists(FDbTie) then
    FSetupError:= FSetupError + 'tie index made no db: ' + Copy(IxTie.StdOut + IxTie.StdErr, 1, MSG_LEN);
end;

procedure TDLV230xres23hTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV230xres23hTest.H1LibraryHelperOfScopedLibraryType;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(HELPER + 'Add' + NO_EDGE, Site(FDb, UNIT_LIB, LINE_ADD, 'Add', KIND_MEMBER), 'TArray.Add<Integer>');
end;

procedure TDLV230xres23hTest.H2LibraryHelperHidesTypeMember;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(HELPER + 'Contains' + NO_EDGE, Site(FDb, UNIT_LIB, LINE_CONTAINS, 'Contains', KIND_MEMBER),
    'TArray.Contains<Integer>');
end;

procedure TDLV230xres23hTest.H3ScopedLibraryTypeOwnMember;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('System.Generics.Collections.TArray.Sort' + NO_EDGE, Site(FDb, UNIT_LIB, LINE_SORT, 'Sort', KIND_MEMBER),
    'TArray.Sort<Integer>');
end;

procedure TDLV230xres23hTest.HN2UndeclaredStaysUnbound;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(UNBOUND, Site(FDb, UNIT_LIB, LINE_NOSUCH, 'NoSuch', KIND_MEMBER), 'TArray.NoSuch<Integer>');
end;

procedure TDLV230xres23hTest.HC1ProjectTypeInScopeBindsProject;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('-|certain|XrhOwnArr.TArray.Own', Site(FDb, UNIT_OWN, LINE_OWN, 'Own', KIND_CALL), 'TArray.Own');
end;

procedure TDLV230xres23hTest.HN1ProjectTypeInScopeIgnoresLibraryHelper;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(UNBOUND, Site(FDb, UNIT_OWN, LINE_OWN_ADD, 'Add', KIND_MEMBER), 'TArray.Add<Integer> (project TArray)');
end;

procedure TDLV230xres23hTest.T1LibraryTieUsedLastWins;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(HELPER + 'Add' + NO_EDGE, Site(FDbTie, UNIT_TIE_GEN, LINE_TIE_FIRST, 'Add', KIND_MEMBER),
    'TArray.Add<Integer> (Generics last)');
end;

procedure TDLV230xres23hTest.T2LibraryTieHelperHidesMember;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(HELPER + 'Contains' + NO_EDGE, Site(FDbTie, UNIT_TIE_GEN, LINE_TIE_SECOND, 'Contains', KIND_MEMBER),
    'TArray.Contains<Integer> (Generics last)');
end;

procedure TDLV230xres23hTest.T3SpringUsedLastBindsSpring;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('Spring.TArray.Contains' + NO_EDGE, Site(FDbTie, UNIT_TIE_SPRING, LINE_TIE_FIRST, 'Contains', KIND_MEMBER),
    'TArray.Contains<Integer> (Spring last)');
end;

procedure TDLV230xres23hTest.TN1SpringUsedLastIgnoresRtlHelper;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(UNBOUND, Site(FDbTie, UNIT_TIE_SPRING, LINE_TIE_SECOND, 'Add', KIND_MEMBER), 'TArray.Add<Integer> (Spring last)');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230xres23hTest);
end.
