unit DLT.V210idxdiff.RebuildEqualsFresh;

/// <summary>2.1 IDXDIFF: `index --project .. --rebuild` over an EXISTING database must build the index a
/// fresh database path builds, and `--resolve-only` on a copy of a finished index must re-derive the edges
/// that index holds.</summary>
/// <remarks>The fixture is v170libspeed's: a private library and a project (P1) whose build holds one
/// conditional copy of a library unit. Every comparison is by path and name, never by row id (a rebuild
/// numbers its rows after the cleared ones). The seed cache is off (DRAGLINT_COND_SEED=0) so a fresh
/// index and a rebuild take the same parse path. LOCALAPPDATA is private for the run and restored.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Rebuild-over-existing = fresh; resolve-only = the resolve pass of a full index.</summary>
  [TestFixture]
  [Category('v210idxdiff')]
  TDLV210RebuildEqualsFreshTest = class
  strict private
    FFx      : TC4Fx;
    FRoot    : string;
    FLib     : string;
    FFresh   : string;
    FOldLocal: string;
    FOldReg  : string;
    FOldSeed : string;
    function Index(const pDb: string; const pExtra: array of string): string;
    procedure SameIndex(const pExpected, pActual: string);
  public
    /// <summary>Builds the private library and a fresh index of P1.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Restores the environment and frees the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Control: the fresh index holds the copy (a test that cannot see a copy proves nothing).</summary>
    [Test] procedure C1_FreshIndexHoldsTheCopy;
    /// <summary>--rebuild over the finished index keeps the copy and equals the fresh index.</summary>
    [Test] procedure R1_RebuildOverExistingKeepsTheCopy;
    /// <summary>A second --rebuild over the rebuilt index is still equal (no state leaks run to run).</summary>
    [Test] procedure R2_SecondRebuildIsEqual;
    /// <summary>--resolve-only on a copy of the fresh index re-derives the same rows.</summary>
    [Test] procedure O1_ResolveOnlyEqualsFresh;
    /// <summary>--resolve-only does not list the conditional copies as out-of-closure rows to drop.</summary>
    [Test] procedure O2_ResolveOnlyDoesNotCallCopiesOutsideTheClosure;
    /// <summary>The WITHHELD line names the file whose source changed since the parse.</summary>
    [Test] procedure W1_WithheldLineNamesTheFile;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fS10.Common;

const
  LocalEnv = 'LOCALAPPDATA';
  SeedEnv  = 'DRAGLINT_COND_SEED';
  RegEnv   = 'DRAGLINT_TEST_BDS_REGISTRY';
  CopyUnit = 'seedlib.pas';
  { id-free projections of every row family a copy or the calls pass writes }
  Dumps: array[0..7] of string = (
    'SELECT lower(path), sha256 FROM files ORDER BY 1',
    'SELECT lower(f.path), pc.library_db, pc.symbols FROM project_copies pc JOIN files f ON f.id = pc.file_id ORDER BY 1',
    'SELECT lower(f.path), s.qualified_name, s.kind, s.start_line FROM symbols s JOIN files f ON f.id = s.file_id ORDER BY 1, 2, 3, 4',
    'SELECT lower(f.path), r.start_line, r.start_col, r.kind, r.name_text, COALESCE(r.external_target, '''') ' +
      'FROM refs r JOIN files f ON f.id = r.file_id ORDER BY 1, 2, 3, 4, 5',
    'SELECT lower(f.path), r.start_line, r.start_col, r.name_text, t.qualified_name, e.confidence, COALESCE(e.edge_kind, '''') ' +
      'FROM call_edges e JOIN refs r ON r.id = e.ref_id JOIN files f ON f.id = r.file_id JOIN symbols t ON t.id = e.target_symbol_id ' +
      'ORDER BY 1, 2, 3, 5',
    'SELECT lower(f.path), u.unit_name FROM unit_uses u JOIN files f ON f.id = u.file_id ORDER BY 1, 2',
    'SELECT s.qualified_name, COALESCE(sf.effect_free, -1), COALESCE(sf.effect_summary, '''') ' +
      'FROM symbol_facts sf JOIN symbols s ON s.id = sf.symbol_id ORDER BY 1, 2, 3',
    'SELECT COUNT(*) FROM call_edges');

procedure TDLV210RebuildEqualsFreshTest.SetupFixture;
begin
  FFx  := TC4Fx.Create('v210-idxdiff');
  FRoot:= TPath.Combine(FFx.Work, 'fx');
  FFx.CopyFixture('tests\dltester\areas\v170libspeed\fixtures', 'fx');
  FOldLocal:= GetEnvironmentVariable(LocalEnv);
  var Local: string:= TPath.Combine(FFx.Work, 'local');
  TDirectory.CreateDirectory(Local);
  SetEnvironmentVariable(LocalEnv, PChar(Local));
  FOldSeed:= GetEnvironmentVariable(SeedEnv);
  SetEnvironmentVariable(SeedEnv, '0');
  { lib\ is the Studio's library path: its units are a library's, not the project's }
  FOldReg:= GetEnvironmentVariable(RegEnv);
  var Reg    : string:= TPath.Combine(FFx.Work, 'bds-registry.json');
  var LibPath: string:= '{"Search Path":"' + TPath.Combine(FRoot, 'lib').Replace('\', '\\') + '","Browsing Path":""}';
  TFile.WriteAllText(Reg, '{"37.0":{"RootDir":"C:\\NoStudio","Library":{"Win32":' + LibPath + ',"Win64":' + LibPath +
    '},"Environment Variables":{}}}', TEncoding.ASCII);
  SetEnvironmentVariable(RegEnv, PChar(Reg));
  FLib:= TPath.Combine(FFx.Work, 'library.sqlite');
  var R: TDLProcResult:= TT4S10.Eng(['index', TPath.Combine(FRoot, 'lib'), '--db', TT4fDb.Guard(FLib), '--platform', 'Win32'], FRoot);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  FFresh:= TPath.Combine(FFx.Work, 'p1-fresh.sqlite');
  Index(FFresh, []);
end;

procedure TDLV210RebuildEqualsFreshTest.TearDownFixture;
begin
  SetEnvironmentVariable(LocalEnv, if FOldLocal = '' then nil else PChar(FOldLocal));
  SetEnvironmentVariable(RegEnv, if FOldReg = '' then nil else PChar(FOldReg));
  SetEnvironmentVariable(SeedEnv, if FOldSeed = '' then nil else PChar(FOldSeed));
  FFx.Free;
end;

{ One `index --project P1` run against the private library; pExtra = --rebuild / --resolve-only. }
function TDLV210RebuildEqualsFreshTest.Index(const pDb: string; const pExtra: array of string): string;
begin
  var Args: TArray<string>:= ['index', '--project', TPath.Combine(FRoot, 'p1\P1.dproj'), '--db', TT4fDb.Guard(pDb),
    '--library-db', FLib];
  for var A: string in pExtra do Args:= Args + [A];
  var R: TDLProcResult:= TT4S10.Eng(Args, FRoot);
  Result:= R.Both;
  Assert.AreEqual(0, R.ExitCode, Result);
end;

procedure TDLV210RebuildEqualsFreshTest.SameIndex(const pExpected, pActual: string);

  function Text(const pRows: TArray<TArray<string>>): string;
  begin
    var Lines: TArray<string>:= nil;
    for var R: TArray<string> in pRows do Lines:= Lines + [string.Join('|', R)];
    Result:= string.Join(#10, Lines);
  end;

begin
  var Filled: Integer:= 0;
  for var Q: string in Dumps do
  begin
    var A: string:= Text(TT4S10.SqlRows(pActual, Q, FRoot));
    var E: string:= Text(TT4S10.SqlRows(pExpected, Q, FRoot));
    Assert.AreEqual(E, A, False, Q);
    if E <> '' then Inc(Filled);
  end;
  Assert.IsTrue(Filled > Length(Dumps) div 2, 'most dumps must hold rows, or the comparison says nothing');
end;

procedure TDLV210RebuildEqualsFreshTest.C1_FreshIndexHoldsTheCopy;
begin
  var Rows: TArray<TArray<string>>:= TT4S10.SqlRows(FFresh,
    'SELECT lower(f.path) FROM project_copies pc JOIN files f ON f.id = pc.file_id', FRoot);
  Assert.AreEqual(1, Integer(Length(Rows)), 'the fixture project must hold one copy');
  Assert.IsTrue(Rows[0][0].EndsWith(CopyUnit), Rows[0][0]);
  Assert.IsTrue(TT4S10.SqlRows(FFresh, 'SELECT COUNT(*) FROM call_edges', FRoot)[0][0].ToInteger > 0, 'the fixture must hold edges');
end;

procedure TDLV210RebuildEqualsFreshTest.R1_RebuildOverExistingKeepsTheCopy;
begin
  var Db: string:= TPath.Combine(FFx.Work, 'p1-rebuild.sqlite');
  TFile.Copy(FFresh, Db, True);
  var Log: string:= Index(Db, ['--rebuild']);
  Assert.Contains(Log, '--rebuild: cleared', 'the run must have cleared an existing index');
  Assert.Contains(Log, 'copies=1', 'a rebuild must select the copy again');
  SameIndex(FFresh, Db);
end;

procedure TDLV210RebuildEqualsFreshTest.R2_SecondRebuildIsEqual;
begin
  var Db: string:= TPath.Combine(FFx.Work, 'p1-rebuild2.sqlite');
  TFile.Copy(FFresh, Db, True);
  Index(Db, ['--rebuild']);
  var Log: string:= Index(Db, ['--rebuild']);
  Assert.Contains(Log, 'copies=1', 'a second rebuild must select the copy again');
  SameIndex(FFresh, Db);
end;

procedure TDLV210RebuildEqualsFreshTest.O1_ResolveOnlyEqualsFresh;
begin
  var Db: string:= TPath.Combine(FFx.Work, 'p1-ro.sqlite');
  TFile.Copy(FFresh, Db, True);
  var Log: string:= Index(Db, ['--resolve-only']);
  Assert.Contains(Log, 'Resolve-only: skipping the walk');
  SameIndex(FFresh, Db);
end;

procedure TDLV210RebuildEqualsFreshTest.O2_ResolveOnlyDoesNotCallCopiesOutsideTheClosure;
begin
  var Db: string:= TPath.Combine(FFx.Work, 'p1-ro2.sqlite');
  TFile.Copy(FFresh, Db, True);
  var Log: string:= Index(Db, ['--resolve-only']);
  Assert.IsFalse(Log.Contains('outside this project'), 'a conditional copy is meant to be there: ' + Log);
  Assert.IsFalse(Log.Contains('pass --rebuild to drop'), Log);
end;

procedure TDLV210RebuildEqualsFreshTest.W1_WithheldLineNamesTheFile;
begin
  var Db: string:= TPath.Combine(FFx.Work, 'p1-w1.sqlite');
  TFile.Copy(FFresh, Db, True);
  var Dpr : string:= TPath.Combine(FRoot, 'p1\P1.dpr');
  var Orig: string:= TFile.ReadAllText(Dpr, TEncoding.ASCII);
  TFile.WriteAllText(Dpr, '{ edited after the parse }' + #13#10 + Orig, TEncoding.ASCII);
  try
    var Log: string:= Index(Db, ['--resolve-only']);
    Assert.Contains(Log, 'WITHHELD', 'the edited file must be withheld (positive control)');
    var Line: string:= '';
    for var L: string in Log.Split([#10]) do
      if L.Contains('WITHHELD') then Line:= L;
    Assert.Contains(Line.ToLower, 'p1.dpr', 'the WITHHELD line must name the file: ' + Line);
  finally
    TFile.WriteAllText(Dpr, Orig, TEncoding.ASCII);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210RebuildEqualsFreshTest);

end.
