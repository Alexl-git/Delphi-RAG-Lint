unit DLT.V170fp170.Facts;

/// <summary>1.70 lane FP170, item K4 (queue row "ESysInfo.dwBuildNumber-like false matches for declared types"):
/// with no candidate in scope, a type name was bound to the one project type of that name anywhere -- even one
/// declared in another unit's implementation section, and even when a library unit the file uses declares the
/// name (dxCore's TOSVersionInfoExW bound ESysInfo's private copy and wrote init_deps dxCore -> ESysInfo).</summary>
/// <remarks>Fixture tests\fixtures\v170\fp170\k4: lib\ is indexed as the library, proj\ against it; in-process
/// engine. Item C3: fixture tests\fixtures\v170\fp170\c3, a conditional copy indexed under two .dpr uses lists.
/// P* = controls green before the lane, X* = the contract (RED before the lane). Category v170fp170.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>K4: name-only type matches against implementation-section and library-shadowed types.</summary>
  [TestFixture]
  [Category('v170fp170')]
  TDLV170NameOnlyTypeTest = class
  strict private
    FFx: TC4Fx;
    FTypes: TTwinRows;
    FDeps: TTwinRows;
    function TypeOf(const pName: string): string;
    function DepsOf(const pUnit: string): string;
  public
    /// <summary>Indexes lib\ as the library and proj\ against it; reads the static type of each global and init_deps.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1: a unit that uses Eur (listed after LibWin) types TVerInfo as Eur's and depends on Eur.</summary>
    [Test] procedure K4_P1_UsedUnitWins;
    /// <summary>P2: a name only Eur's interface declares, no library either, keeps the one global match (K2 P3).</summary>
    [Test] procedure K4_P2_OneGlobalMatchKept;
    /// <summary>X1: TVerInfo in a unit that uses LibWin, not Eur, is not Eur.TVerInfo; init_deps names no Eur.</summary>
    [Test] procedure K4_X1_LibraryTypeBeatsUnusedUnit;
    /// <summary>X2: THidden, declared only in Eur's implementation section, binds nothing; init_deps names no Eur.</summary>
    [Test] procedure K4_X2_ImplementationTypeInvisible;
  end;

  /// <summary>C3: a conditional library copy binds the same whatever the program's .dpr uses lists (the 114 edges
  /// System.SysUtils's copy bound in CircularDemo, whose .dpr names System.SysUtils, and not in Shop).</summary>
  [TestFixture]
  [Category('v170fp170')]
  TDLV170CopyDprTest = class
  strict private
    FFx: TC4Fx;
    FCopies: array[Boolean] of Integer;
    FSize: array[Boolean] of string;
    FCondLine: array[Boolean] of string;
  public
    /// <summary>Indexes lib\ as the library, then proj\ (its .dpr lists CMain only) and a second copy whose .dpr
    /// lists LibStr first; reads the copy's S.Size member access in both.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Instrument: both project indexes hold LibStr as a conditional copy.</summary>
    [Test] procedure C3_P1_CopyMade;
    /// <summary>P2: with LibStr in the .dpr the copy's S.Size binds the helper property (green before the lane).</summary>
    [Test] procedure C3_P2_DprNamesUnit;
    /// <summary>X1: without it the copy binds the same -- a unit sees its own helper whatever the program lists.</summary>
    [Test] procedure C3_X1_SameWithoutDpr;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 FP170: FireDAC registers its definitions in the unit's initialization
  FireDAC.Stan.Async,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 FP170: FireDAC async executor, registered in the unit's initialization
  FireDAC.Phys.SQLite,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 FP170: FireDAC SQLite driver, registered in the unit's initialization
  FireDAC.DApt;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 FP170: FireDAC data adapter, registered in the unit's initialization

const
  FIXTURE  = 'tests\fixtures\v170\fp170\k4';
  FIXTURE_C3 = 'tests\fixtures\v170\fp170\c3';
  TAIL_CHARS = 400;   { how much of the index output a failed copy check shows }
  SIZE_BOUND = 'LibStr.TStrHelp.Size>LibStr.TStrHelp.GetSize';
  LIB_DB   = 'lib.sqlite';
  NO_ROW   = '(no row)';
  SQL_TYPES = 'SELECT r.name_text AS n, t.type_qname AS ty, COALESCE(s.qualified_name, '''') AS sym FROM refs r ' +
    'JOIN ref_types t ON t.ref_id = r.id LEFT JOIN symbols s ON s.id = t.type_symbol_id ' +
    'WHERE r.kind IN (''read'', ''write'') AND r.name_text LIKE ''G%''';
  SQL_DEPS = 'SELECT u.name AS u, d.target_unit AS t FROM init_deps d JOIN symbols u ON u.id = d.unit_symbol_id ' +
    'ORDER BY u.name, d.target_unit';

{ TDLV170NameOnlyTypeTest }

procedure TDLV170NameOnlyTypeTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v170fp170');
  FFx.CopyFixture(FIXTURE);
  TTwinKit.Eng(FFx, ['index', FFx.P('lib'), '--db', FFx.P(LIB_DB), '--library-db', 'none']);
  TTwinKit.Eng(FFx, ['index', FFx.P('proj'), '--db', FFx.Db, '--library-db', FFx.P(LIB_DB)]);
  FTypes:= TTwinKit.Sql(FFx, FFx.Db, SQL_TYPES);
  FDeps := TTwinKit.Sql(FFx, FFx.Db, SQL_DEPS);
end;

procedure TDLV170NameOnlyTypeTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

{ '<type text>|<bound type symbol or nothing>' of the one typed use of pName. }
function TDLV170NameOnlyTypeTest.TypeOf(const pName: string): string;
begin
  var R: TArray<Integer>:= FTypes.Idx(['n', pName]);
  Result:= if Length(R) = 1 then FTypes.Cell(R[0], 'ty') + '|' + FTypes.Cell(R[0], 'sym') else NO_ROW;
end;

{ The units pUnit's initialization depends on, comma-separated. }
function TDLV170NameOnlyTypeTest.DepsOf(const pUnit: string): string;
begin
  var Names: TArray<string>:= [];
  for var R: Integer in FDeps.Idx(['u', pUnit]) do
    Names:= Names + [FDeps.Cell(R, 't')];
  Result:= string.Join(',', Names);
end;

procedure TDLV170NameOnlyTypeTest.K4_P1_UsedUnitWins;
begin
  Assert.AreEqual('Eur.TVerInfo|Eur.TVerInfo', TypeOf('GEur'));
  Assert.AreEqual('Eur', DepsOf('UsesEur'));
end;

procedure TDLV170NameOnlyTypeTest.K4_P2_OneGlobalMatchKept;
begin
  Assert.AreEqual('Eur.TOwnOnly|Eur.TOwnOnly', TypeOf('GOwn'));
  Assert.AreEqual('Eur', DepsOf('Plain'));
end;

procedure TDLV170NameOnlyTypeTest.K4_X1_LibraryTypeBeatsUnusedUnit;
begin
  Assert.AreEqual('TVerInfo|', TypeOf('GVer'));
  { 1.70 INITDEPS: the library-bound GVer.dwBuild names LibWin (was '?'); still no Eur. }
  Assert.AreEqual('LibWin', DepsOf('DxLike'), 'init_deps');
end;

procedure TDLV170NameOnlyTypeTest.K4_X2_ImplementationTypeInvisible;
begin
  Assert.AreEqual('THidden|', TypeOf('GHid'));
  Assert.AreEqual('?', DepsOf('NoSee'), 'init_deps');
end;

{ TDLV170CopyDprTest }

procedure TDLV170CopyDprTest.SetupFixture;
const
  SQL_COPIES = 'SELECT COUNT(*) AS n FROM project_copies';
  SQL_SIZE = 'SELECT COALESCE(s.qualified_name, '''') || ''>'' || COALESCE(t.qualified_name, '''') AS b FROM refs r ' +
    'JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN call_edges ce ON ce.ref_id = r.id ' +
    'LEFT JOIN symbols t ON t.id = ce.target_symbol_id WHERE LOWER(f.path) LIKE ''%libstr.pas'' AND r.name_text = ''Size''';
begin
  FFx:= TC4Fx.Create('v170fp170c3');
  FFx.CopyFixture(FIXTURE_C3);
  FFx.CopyFixture(FIXTURE_C3 + '\proj', 'projB');
  var Dpr: string:= FFx.P('projB\ProjC.dpr');
  TFile.WriteAllText(Dpr, TFile.ReadAllText(Dpr).Replace('uses'#13#10'  CMain', 'uses'#13#10'  LibStr,'#13#10'  CMain'), TEncoding.ASCII);
  TTwinKit.Eng(FFx, ['index', FFx.P('lib'), '--db', FFx.P(LIB_DB), '--library-db', 'none']);
  for var B: Boolean in [False, True] do
  begin
    var Dir: string:= if B then 'projB' else 'proj';
    var Db: string:= FFx.P(Dir + '.sqlite');
    var Out: string:= TTwinKit.Eng(FFx, ['index', '--project', FFx.P(Dir + '\ProjC.dproj'), '--db', Db, '--library-db', FFx.P(LIB_DB)]).StdOut;
    var At: Integer:= Out.IndexOf('cond-select');
    FCondLine[B]:= if At < 0 then Out.Substring(Out.Length - Min(Out.Length, TAIL_CHARS)) else Out.Substring(At, Min(Out.Length - At, TAIL_CHARS));
    var C: TTwinRows:= TTwinKit.Sql(FFx, Db, SQL_COPIES);
    FCopies[B]:= if C.Count = 1 then StrToIntDef(C.Cell(0, 'n'), -1) else -1;
    var S: TTwinRows:= TTwinKit.Sql(FFx, Db, SQL_SIZE);
    FSize[B]:= if S.Count = 1 then S.Cell(0, 'b') else NO_ROW;
  end;
end;

procedure TDLV170CopyDprTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV170CopyDprTest.C3_P1_CopyMade;
begin
  Assert.AreEqual(1, FCopies[False], 'proj: ' + FCondLine[False]);
  Assert.AreEqual(1, FCopies[True], 'projB: ' + FCondLine[True]);
end;

procedure TDLV170CopyDprTest.C3_P2_DprNamesUnit;
begin
  Assert.AreEqual(SIZE_BOUND, FSize[True]);
end;

procedure TDLV170CopyDprTest.C3_X1_SameWithoutDpr;
begin
  Assert.AreEqual(SIZE_BOUND, FSize[False]);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170NameOnlyTypeTest);
  TDUnitX.RegisterTestFixture(TDLV170CopyDprTest);

end.