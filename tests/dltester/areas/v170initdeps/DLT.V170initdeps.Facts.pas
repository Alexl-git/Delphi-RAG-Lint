unit DLT.V170initdeps.Facts;

/// <summary>1.70 lane INITDEPS (row from lane FP170): an initialization-section reference that only the
/// platform library resolves (refs.external_target, the qualified library name) wrote the init_deps '?' row
/// ("facts incomplete") instead of naming the library unit. It now names the unit -- the LONGEST dotted
/// prefix of the qualified name that a store declares as a unit -- and a type or unit name read as the
/// receiver of such a bound member names the same unit. A name nobody declares keeps the '?' row.</summary>
/// <remarks>Fixture tests\fixtures\v170\initdeps: lib\ (the dotted unit Lib.Sys.Api) is indexed as the
/// library, proj\ against it; in-process engine. P* = controls green before the lane, X* = the contract
/// (RED before the lane). Category v170initdeps.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>init_deps rows of initialization sections that reach library declarations.</summary>
  [TestFixture]
  [Category('v170initdeps')]
  TDLV170InitDepsLibraryTest = class
  strict private
    FFx: TC4Fx;
    FDeps: TTwinRows;
    function DepsOf(const pUnit: string): string;
  public
    /// <summary>Indexes lib\ as the library and proj\ against it; reads init_deps.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1 (positive control): a call to a name nobody declares keeps the '?' row.</summary>
    [Test] procedure P1_UnknownNameKeepsQuestionMark;
    /// <summary>X1: a call bound only in the library names the dotted library unit, not '?'.</summary>
    [Test] procedure X1_LibraryCallNamesUnit;
    /// <summary>X2: TApi.Hello -- the bound member AND its receiver type name the library unit; no '?'.</summary>
    [Test] procedure X2_LibraryMemberAndReceiverNameUnit;
    /// <summary>X3: a library call next to an unknown name gives both rows: '?' and the library unit.</summary>
    [Test] procedure X3_MixedKeepsBoth;
  end;

implementation

uses
  System.SysUtils,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 INITDEPS: FireDAC registers its definitions in the unit's initialization
  FireDAC.Stan.Async,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 INITDEPS: FireDAC async executor, registered in the unit's initialization
  FireDAC.Phys.SQLite,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 INITDEPS: FireDAC SQLite driver, registered in the unit's initialization
  FireDAC.DApt;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 INITDEPS: FireDAC data adapter, registered in the unit's initialization

const
  FIXTURE  = 'tests\fixtures\v170\initdeps';
  LIB_DB   = 'lib.sqlite';
  LIB_UNIT = 'Lib.Sys.Api';
  SQL_DEPS = 'SELECT u.name AS u, d.target_unit AS t FROM init_deps d JOIN symbols u ON u.id = d.unit_symbol_id ' +
    'ORDER BY u.name, d.target_unit';

{ TDLV170InitDepsLibraryTest }

procedure TDLV170InitDepsLibraryTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v170initdeps');
  FFx.CopyFixture(FIXTURE);
  TTwinKit.Eng(FFx, ['index', FFx.P('lib'), '--db', FFx.P(LIB_DB), '--library-db', 'none']);
  TTwinKit.Eng(FFx, ['index', FFx.P('proj'), '--db', FFx.Db, '--library-db', FFx.P(LIB_DB)]);
  FDeps:= TTwinKit.Sql(FFx, FFx.Db, SQL_DEPS);
end;

procedure TDLV170InitDepsLibraryTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

{ The units pUnit's initialization depends on, comma-separated, in target order. }
function TDLV170InitDepsLibraryTest.DepsOf(const pUnit: string): string;
begin
  var Names: TArray<string>:= [];
  for var R: Integer in FDeps.Idx(['u', pUnit]) do
    Names:= Names + [FDeps.Cell(R, 't')];
  Result:= string.Join(',', Names);
end;

procedure TDLV170InitDepsLibraryTest.P1_UnknownNameKeepsQuestionMark;
begin
  Assert.AreEqual('?', DepsOf('Unknown'));
end;

procedure TDLV170InitDepsLibraryTest.X1_LibraryCallNamesUnit;
begin
  Assert.AreEqual(LIB_UNIT, DepsOf('CallsLib'));
end;

procedure TDLV170InitDepsLibraryTest.X2_LibraryMemberAndReceiverNameUnit;
begin
  Assert.AreEqual(LIB_UNIT, DepsOf('MemberLib'));
end;

procedure TDLV170InitDepsLibraryTest.X3_MixedKeepsBoth;
begin
  Assert.AreEqual('?,' + LIB_UNIT, DepsOf('Mixed'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170InitDepsLibraryTest);

end.