unit DLT.V169store.E4w;

/// <summary>1.69 EXT169-STORE2 row E4W (STORE half): the library-read stream also offers an unbound
/// receiver-less WRITE, so an implicit-Self write of a LIBRARY ancestor member (Tag := 2,
/// FLibField := 3, the two-level Tag := 7) gets refs.external_target like the read of it does.</summary>
/// <remarks>Contract: C:\TEMP\claude\lanes\v168\EXT169-PREP\CONTRACT.txt row E4W (runner
/// run_v169_EXT_E4W.ps1, checks P1-P7 / X1-X4). Fixture tests\fixtures\v169\e4w: lib\E4Lib.pas indexed
/// as a library DB, proj\ indexed with --library-db. P1-P3 are the positive controls (reads and the
/// typed-receiver write stay bound). X3 (Self.Tag := 4, EXT169-PIN): a `Self.` receiver reaches the
/// enclosing class's library ancestor members like an unqualified name does, and ONLY them (a library
/// unit-level name behind `Self.` stays unbound). The H1 rule (a pass without a library store
/// keeps the last library targets) holds by construction: ResolveLibraryReadRefs exits before its
/// clear. No test here: a no-library re-index that re-parses E4Leaf drops its read targets as well,
/// so a fixture-level H1 check is order/timing dependent. Category v169store.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Write refs of library ancestor members on the e4w fixture.</summary>
  [TestFixture]
  [Category('v169store')]
  TDLV169StoreE4wTest = class
  strict private
    FDir  : string;
    FDb   : string;
    FLibDb: string;
    function Ext(const pKind, pName: string; pLine: Integer): string;
  public
    /// <summary>Indexes the library and the project once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1-P3: a library member READ through implicit Self and a typed-receiver write stay bound.</summary>
    [Test] procedure P1_P3_Controls;
    /// <summary>X1/X2/X4: implicit-Self writes of a library (grand-)ancestor member are bound.</summary>
    [Test] procedure X1_X2_X4_ImplicitSelfWrites;
    /// <summary>X3: Self.Tag := 4 binds the library ancestor property; Self.LibGlobal := 8 (a library
    /// unit-level variable, no member of that name) stays unbound.</summary>
    [Test] procedure X3_SelfDotWrite;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Variants,
  DRagLint.Core.Interfaces,
  DRagLint.Storage.SQLite,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE = 'tests\fixtures\v169\e4w';
  TAG     = 'E4Lib.TLibBase.Tag';
  LIBFLD  = 'E4Lib.TLibBase.FLibField';
  { E4Leaf.pas lines (contract row E4W) }
  L_READ_FLD  = 24;
  L_MID       = 26;
  L_X4        = 28;
  L_TYPED_TAG = 36;
  L_READ_TAG  = 39;
  L_X1        = 40;
  L_X2        = 41;
  L_X3        = 42;
  L_X3_GLOBAL = 43;

procedure TDLV169StoreE4wTest.SetupFixture;
var
  R: TDLRunResult;
begin
  FDir:= TDLWorkDir.New('v169store-e4w');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FDir, 'fx'));
  FLibDb:= TPath.Combine(FDir, 'lib.sqlite');
  FDb   := TPath.Combine(FDir, 'proj.sqlite');
  R:= TDLEngine.Run(['index', TPath.Combine(FDir, 'fx\lib'), '--db', FLibDb, '--library-db', 'none'], FDir);
  Assert.IsTrue(TFile.Exists(FLibDb), 'library index built no DB: ' + R.Both);
  R:= TDLEngine.Run(['index', TPath.Combine(FDir, 'fx\proj'), '--db', FDb, '--library-db', FLibDb], FDir);
  Assert.IsTrue(TFile.Exists(FDb), 'project index built no DB: ' + R.Both);
end;

procedure TDLV169StoreE4wTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV169StoreE4wTest.Ext(const pKind, pName: string; pLine: Integer): string;
begin
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(FDb, True);
  { one row expected: a second one shows as two targets joined by '|' }
  Result:= VarToStrDef((Store as TSQLiteSymbolStore).GetConnection.ExecSQLScalar(Format(
    'SELECT group_concat(COALESCE(r.external_target, ''<null>''), ''|'') FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE f.path LIKE ''%%E4Leaf.pas'' AND r.kind = ''%s'' AND r.name_text = ''%s'' AND r.start_line = %d',
    [pKind, pName, pLine])), '<no row>');
end;

procedure TDLV169StoreE4wTest.P1_P3_Controls;
begin
  Assert.AreEqual(LIBFLD, Ext('read', 'FLibField', L_READ_FLD), 'P1 implicit-Self read, library grand-ancestor field');
  Assert.AreEqual(TAG, Ext('read', 'Tag', L_READ_TAG), 'P2 implicit-Self read, library ancestor property');
  Assert.AreEqual(TAG, Ext('member-access', 'Tag', L_TYPED_TAG), 'P3 O.Tag := 5');
end;

procedure TDLV169StoreE4wTest.X1_X2_X4_ImplicitSelfWrites;
begin
  Assert.AreEqual(TAG, Ext('write', 'Tag', L_X1), 'X1 Tag := 2');
  Assert.AreEqual(LIBFLD, Ext('write', 'FLibField', L_X2), 'X2 FLibField := 3');
  Assert.AreEqual(TAG, Ext('write', 'Tag', L_X4), 'X4 Tag := 7 via TE4Mid');
  Assert.AreEqual('<null>', Ext('write', 'FMid', L_MID), 'project-ancestor write is not a library target');
end;

procedure TDLV169StoreE4wTest.X3_SelfDotWrite;
begin
  Assert.AreEqual(TAG, Ext('write', 'Tag', L_X3), 'X3 Self.Tag := 4');
  Assert.AreEqual('<null>', Ext('write', 'LibGlobal', L_X3_GLOBAL), 'Self.LibGlobal: a unit-level name is no member');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169StoreE4wTest);

end.
