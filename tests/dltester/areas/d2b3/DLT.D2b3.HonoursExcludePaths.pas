unit DLT.D2b3.HonoursExcludePaths;

/// <summary>All three document entry points refuse a file matched by exclude_paths (run_doc_honours_exclude_paths.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_honours_exclude_paths.ps1 (8 tests, same expectations). Category d2b3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>A vendored unit inside ownRoots but excluded by drag-lint-lint.json stays byte-identical.</summary>
  [TestFixture]
  [Category('d2b3')]
  TDLD2b3HonoursExcludePathsTest = class
  strict private
    FWork: string;
    FInIndex: Boolean;
    FProjSame: Boolean;
    FProjOut: string;
    FUnitSame: Boolean;
    FUnitOut: string;
    FAllSame: Boolean;
    FThirdSame: Boolean;
    FAppText: string;
  public
    /// <summary>Stages the repo, runs the document entry points once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>uVendor is indexed (so excluding it is a real decision).</summary>
    [Test] procedure VendorIsIndexed;
    /// <summary>document --project: vendored file byte-identical.</summary>
    [Test] procedure ProjectByteIdentical;
    /// <summary>document --project: says so, rather than dropping it silently.</summary>
    [Test] procedure ProjectSaysSkipped;
    /// <summary>document --unit: vendored file byte-identical.</summary>
    [Test] procedure UnitByteIdentical;
    /// <summary>document --unit: names the skipped file.</summary>
    [Test] procedure UnitSaysSkipped;
    /// <summary>document-all: vendored file byte-identical.</summary>
    [Test] procedure DocumentAllByteIdentical;
    /// <summary>--document-third-party still does NOT defeat exclude_paths.</summary>
    [Test] procedure ThirdPartyFlagKeepsExclusion;
    /// <summary>CONTROL: uApp.pas received engine output (the documenter works).</summary>
    [Test] procedure ControlOwnFileDocumented;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Doc1.Util,
  DLT.Engine,
  DLT.WorkDir;

const
  CVendor = '''
unit uVendor;
interface
function ts_query_cursor_new(const AName: string): Integer;
implementation
function ts_query_cursor_new(const AName: string): Integer;
begin
  Result := Length(AName);
end;
end.
''';
  CApp = '''
unit uApp;
interface
uses uVendor;
function AppDo(const AName: string): Integer;
implementation
function AppDo(const AName: string): Integer;
begin
  Result := ts_query_cursor_new(AName);
end;
end.
''';
  CDpr = '''
program App;
uses
  uApp in 'uApp.pas',
  uVendor in '..\third_party\uVendor.pas';
begin
  Writeln(AppDo('x'));
end.
''';

procedure TDLD2b3HonoursExcludePathsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('d2b3exclude');
  var Repo: string:= FWork + '\repo';
  var App: string:= Repo + '\app';
  var Vendor: string:= Repo + '\third_party';
  var Drag: string:= App + '\_D-RAG';
  TDirectory.CreateDirectory(Drag);
  TDirectory.CreateDirectory(Vendor);
  TD1.Put(Vendor + '\uVendor.pas', CVendor);
  TD1.Put(App + '\uApp.pas', CApp);
  TD1.Put(App + '\App.dpr', CDpr);
  TD1.Put(Drag + '\drag-lint-project.json', '{ "ownRoots": [".."] }');
  var Cfg: string:= Repo + '\drag-lint-lint.json';
  TD1.Put(Cfg, '{ "exclude_paths": ["*\\third_party\\*"] }');
  var Db: string:= Drag + '\app.sqlite';
  var Proj: string:= App + '\App.dpr';
  var VFile: string:= Vendor + '\uVendor.pas';
  TDLEngine.Run(['index', Repo, '--db', Db], Repo);
  var Before: string:= TD1.Get(VFile);
  var Files: string:= TD1.Spawn(['selftest', 'files', '--db', Db], Repo).Both;
  FInIndex:= TD1.M(Files, 'uVendor\.pas');
  if not FInIndex then
    FInIndex:= TD1.M(TD1.Spawn(['query', '--name', 'ts_query_cursor_new', '--db', Db], Repo).Both, 'ts_query_cursor_new');
  FProjOut:= TD1.Spawn(['document', '--project', Proj, '--db', Db, '--config', Cfg, '--apply', '--no-backup'], Repo).Both;
  FProjSame:= TD1.Get(VFile) = Before;
  FUnitOut:= TD1.Spawn(['document', '--unit', VFile, '--db', Db, '--config', Cfg, '--apply', '--no-backup'], Repo).Both;
  FUnitSame:= TD1.Get(VFile) = Before;
  TD1.Spawn(['document-all', '--db', Db, '--config', Cfg, '--apply', '--no-backup'], Repo);
  FAllSame:= TD1.Get(VFile) = Before;
  TD1.Spawn(['document', '--project', Proj, '--document-third-party', '--db', Db, '--config', Cfg, '--apply', '--no-backup'], Repo);
  FThirdSame:= TD1.Get(VFile) = Before;
  FAppText:= TD1.Get(App + '\uApp.pas');
end;

procedure TDLD2b3HonoursExcludePathsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b3HonoursExcludePathsTest.VendorIsIndexed;
begin
  Assert.IsTrue(FInIndex, 'uVendor not indexed: every assertion below would be vacuous');
end;

procedure TDLD2b3HonoursExcludePathsTest.ProjectByteIdentical;
begin
  Assert.IsTrue(FProjSame, 'vendored file changed');
end;

procedure TDLD2b3HonoursExcludePathsTest.ProjectSaysSkipped;
begin
  Assert.IsTrue(TD1.M(FProjOut, 'skipped by exclude_paths'), FProjOut);
end;

procedure TDLD2b3HonoursExcludePathsTest.UnitByteIdentical;
begin
  Assert.IsTrue(FUnitSame, 'vendored file changed');
end;

procedure TDLD2b3HonoursExcludePathsTest.UnitSaysSkipped;
begin
  Assert.IsTrue(TD1.M(FUnitOut, 'skipped by exclude_paths'), FUnitOut);
end;

procedure TDLD2b3HonoursExcludePathsTest.DocumentAllByteIdentical;
begin
  Assert.IsTrue(FAllSame, 'vendored file changed');
end;

procedure TDLD2b3HonoursExcludePathsTest.ThirdPartyFlagKeepsExclusion;
begin
  Assert.IsTrue(FThirdSame, 'vendored file changed');
end;

procedure TDLD2b3HonoursExcludePathsTest.ControlOwnFileDocumented;
begin
  Assert.IsTrue(TD1.M(FAppText, 'drag-lint:auto'), 'uApp.pas has no engine block: the byte-identical checks prove nothing');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b3HonoursExcludePathsTest);

end.
