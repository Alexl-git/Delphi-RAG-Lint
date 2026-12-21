unit DLT.T5as4.CrossdbExternalTarget;

/// <summary>Twin of run_crossdb_external_target.ps1: a call into ANOTHER index is recorded by qualified name on refs.external_target (schema v21): empty without --library-db, xdb_lib.TJsonThing.Create with it, nothing for a type no index declares, never beside a local call edge.</summary>
/// <remarks>Fixtures tests\callresolve\fixtures\xdb\xdb_lib.pas (indexed alone as the library) and xdb_app.pas (indexed twice: control run without, then with --library-db). 8 runner checks -> 8 tests, 1:1 (ids c1..c8). The twin's library DB is the fixture library built in its own scratch folder (never the real library DB). Every engine call is spawned. Category t5as4.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: the unit is outside the lane index
  DLT.T2c4.Common;

type
  /// <summary>run_crossdb_external_target.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as4')]
  TDLT5as4CrossdbExternalTargetTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds the library, the control index and the cross-DB index once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('library index built', 'c1')]
    [TestCase('app index built (control run)', 'c2')]
    [TestCase('CONTROL: without --library-db, external_target is EMPTY', 'c3')]
    [TestCase('app index built (cross-DB run)', 'c4')]
    [TestCase('the library db is reported as opened', 'c5')]
    [TestCase('RESOLVED BY NAME: external_target = xdb_lib.TJsonThing.Create', 'c6')]
    [TestCase('FP-CONSERVATIVE: a type no index declares gets NO external_target', 'c7')]
    [TestCase('no ref carries BOTH a local edge and an external_target', 'c8')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Json,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T5as4.Common;

const
  FIXTURE_DIR = 'tests\callresolve\fixtures\xdb';
  EXT_QUERY = 'SELECT external_target AS ext FROM refs WHERE kind=''call'' AND name_text=''Create'' COLLATE NOCASE';

/// <summary>Get-Ext: the external_target of the first call of Create; '' when no row or NULL.</summary>
function GetExt(const pDb, pWork: string): string;
begin
  var R: TDLSqlResult:= TT4.Sql(pDb, pWork, EXT_QUERY);
  Result:= '';
  if R.RowCount > 0 then
    Result:= R.Cell(0, 'ext');
end;

procedure TDLT5as4CrossdbExternalTargetTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Work: string:= TDLWorkDir.New('t5xdb');
  var LibDir: string:= TPath.Combine(Work, 'lib');
  var AppDir: string:= TPath.Combine(Work, 'app');
  TDirectory.CreateDirectory(LibDir);
  TDirectory.CreateDirectory(AppDir);
  TDLWorkDir.CopyInto(TDLPaths.Repo(TPath.Combine(FIXTURE_DIR, 'xdb_lib.pas')), LibDir);
  TDLWorkDir.CopyInto(TDLPaths.Repo(TPath.Combine(FIXTURE_DIR, 'xdb_app.pas')), AppDir);
  var LibDb: string:= TPath.Combine(Work, 'lib.sqlite');
  var AppDb: string:= TPath.Combine(Work, 'app.sqlite');
  FRec.Add('c1', TT4.Spawn(['index', LibDir, '--db', LibDb], Work).ExitCode = 0);
  FRec.Add('c2', TT4.Spawn(['index', AppDir, '--db', AppDb], Work).ExitCode = 0);
  var Ctl: string:= GetExt(AppDb, Work);
  FRec.Add('c3', Ctl = '', 'got=''' + Ctl + '''');
  TFile.Delete(AppDb);
  var R: TDLProcResult:= TT4.Spawn(['index', AppDir, '--db', AppDb, '--library-db', LibDb], Work);
  FRec.Add('c4', R.ExitCode = 0, R.Both);
  FRec.Add('c5', R.Both.ToLower.Contains('library-db'), R.Both);
  var Ext: string:= GetExt(AppDb, Work);
  FRec.Add('c6', SameText(Ext, 'xdb_lib.TJsonThing.Create'), 'got=''' + Ext + '''');
  var Calls: TDLSqlResult:= TT4.Sql(AppDb, Work, 'SELECT r.name_text AS n, r.receiver_text AS rt, r.external_target AS ext FROM refs r WHERE r.kind=''call''');
  var Leak: Boolean:= False;
  for var I: Integer:= 0 to Calls.RowCount - 1 do
    if SameText(Calls.Cell(I, 'rt'), 'TNeverDeclared') and (Calls.Cell(I, 'ext') <> '') then
      Leak:= True;
  FRec.Add('c7', not Leak, 'a type no index declares got an external_target');
  var Both: TDLSqlResult:= TT4.Sql(AppDb, Work, 'SELECT count(*) AS n FROM refs r JOIN call_edges e ON e.ref_id=r.id WHERE r.external_target IS NOT NULL');
  var BothN: string:= '';
  if Both.RowCount > 0 then
    BothN:= Both.Cell(0, 'n');
  FRec.Add('c8', BothN = '0', 'got=''' + BothN + '''');
end;

procedure TDLT5as4CrossdbExternalTargetTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as4CrossdbExternalTargetTest.Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as4CrossdbExternalTargetTest);

end.
