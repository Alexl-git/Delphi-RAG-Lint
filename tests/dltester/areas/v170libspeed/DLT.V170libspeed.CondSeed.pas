unit DLT.V170libspeed.CondSeed;

/// <summary>1.70 LIBSPEED: a new project index takes the finished rows of its conditional library copies from a
/// seed (DRagLint.Project.CondSeed); the index must be the one a run without the seed builds, row for row.</summary>
/// <remarks>Three projects over one private library, every index built twice: with the seed cache and with
/// DRAGLINT_COND_SEED=0. LOCALAPPDATA is private for the run and restored.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The seed cache and the kind-filtered lookup.</summary>
  [TestFixture]
  [Category('v170libspeed')]
  TDLV170CondSeedTest = class
  strict private
    FFx       : TC4Fx;
    FRoot     : string;
    FLib      : string;
    FOldLocal : string;
    FOldReg   : string;
    function Index(const pProj, pTag: string; pSeed: Boolean; out pDb: string): string;
    procedure SameRows(const pWith, pWithout: string);
  public
    /// <summary>Builds the private library and the seed (project P1).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Restores the environment and frees the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The first run writes the seed and its index equals a run with the cache off.</summary>
    [Test] procedure S1_FirstRunSavesTheSeed;
    /// <summary>The second new index of the project takes the rows, scopes its calls pass, and is equal.</summary>
    [Test] procedure S2_SecondNewIndexIsEqual;
    /// <summary>Another project whose routine, variable and override share names with the copy: adopted, equal.</summary>
    [Test] procedure S3_OtherProjectIsEqual;
    /// <summary>A project type a copy can reach: the parse is reused, every call resolved again, equal.</summary>
    [Test] procedure S4_ReachableTypeResolvesAgain;
    /// <summary>A damaged seed is refused and the run works as without one.</summary>
    [Test] procedure S5_DamagedSeedIsRefused;
    /// <summary>An edit after a seeded index: the incremental run equals the one on a plain index.</summary>
    [Test] procedure S6_IncrementalAfterSeedIsEqual;
    /// <summary>FindSymbolsByNameOfKinds = the unfiltered lookups minus the other kinds, for every name.</summary>
    [Test] procedure K1_KindFilterEqualsFilteredRows;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Winapi.Windows,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Storage.SQLite,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fS10.Common;

const
  LocalEnv = 'LOCALAPPDATA';
  SeedEnv  = 'DRAGLINT_COND_SEED';
  RegEnv   = 'DRAGLINT_TEST_BDS_REGISTRY';
  FromSeed = 'cond-seed: the copies'' rows come from';
  { every table a copy has rows in, the derived ones included; files without its two clocks }
  { v210 TAILS21B: files.size holds -(size + 1) for a stamp taken in the second the file was written (2.1 STAMPHASH, an
    'unsettled' stamp); which of two runs sees it depends on the clock, so the dump decodes it (S6 flaked 955 vs -956). }
  Dumps: array[0..24] of string = ('SELECT id, path, mtime_unix, sha256, language, CASE WHEN size < 0 THEN -size - 1 ELSE size END AS size, framework FROM files ORDER BY id',
    'SELECT * FROM symbols ORDER BY id', 'SELECT * FROM refs ORDER BY id', 'SELECT * FROM call_edges ORDER BY ref_id',
    'SELECT * FROM member_accesses ORDER BY ref_id', 'SELECT * FROM ref_types ORDER BY ref_id',
    'SELECT * FROM ref_receivers ORDER BY ref_id', 'SELECT * FROM symbol_facts ORDER BY symbol_id',
    'SELECT * FROM symbol_extras ORDER BY symbol_id', 'SELECT rowid, * FROM data_flows ORDER BY rowid',
    'SELECT * FROM unit_uses ORDER BY id', 'SELECT rowid, * FROM type_ancestors ORDER BY rowid',
    'SELECT * FROM dispatch_edges ORDER BY 1, 2', 'SELECT * FROM init_deps ORDER BY 1, 2', 'SELECT * FROM indirect_edges ORDER BY id',
    'SELECT * FROM call_arg_counts ORDER BY 1, 2, 3', 'SELECT * FROM file_conditionals ORDER BY 1, 2', 'SELECT * FROM file_build ORDER BY 1',
    'SELECT rowid, * FROM pp_directives ORDER BY rowid', 'SELECT rowid, * FROM pp_regions ORDER BY rowid',
    'SELECT * FROM alias_slots ORDER BY 1, 2', 'SELECT * FROM symbol_search ORDER BY 1', 'SELECT * FROM symbol_trigrams ORDER BY 1, 2',
    'SELECT file_id, library_db, symbols FROM project_copies ORDER BY 1',
    'SELECT key, value FROM schema_meta WHERE key LIKE ''file%'' OR key = ''purity_inputs'' ORDER BY 1');

procedure TDLV170CondSeedTest.SetupFixture;
var
  Db: string;
begin
  FFx  := TC4Fx.Create('v170-condseed');
  FRoot:= TPath.Combine(FFx.Work, 'fx');
  FFx.CopyFixture('tests\dltester\areas\v170libspeed\fixtures', 'fx');
  FOldLocal:= GetEnvironmentVariable(LocalEnv);
  var Local: string:= TPath.Combine(FFx.Work, 'local');
  TDirectory.CreateDirectory(Local);
  SetEnvironmentVariable(LocalEnv, PChar(Local));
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
  Index('p1', 'setup', True, Db);
end;

procedure TDLV170CondSeedTest.TearDownFixture;
begin
  SetEnvironmentVariable(LocalEnv, if FOldLocal = '' then nil else PChar(FOldLocal));
  SetEnvironmentVariable(RegEnv, if FOldReg = '' then nil else PChar(FOldReg));
  FFx.Free;
end;

{ A new index of pProj (p1..p3), or an incremental run when pTag's database is there already. }
function TDLV170CondSeedTest.Index(const pProj, pTag: string; pSeed: Boolean; out pDb: string): string;
begin
  pDb:= TPath.Combine(FFx.Work, pProj + '-' + pTag + '.sqlite');
  SetEnvironmentVariable(SeedEnv, if pSeed then nil else PChar('0'));
  try
    var R: TDLProcResult:= TT4S10.Eng(['index', '--project', TPath.Combine(FRoot, pProj + '\' + pProj.ToUpper + '.dproj'),
      '--db', TT4fDb.Guard(pDb), '--library-db', FLib], FRoot);
    Result:= R.Both;
    Assert.AreEqual(0, R.ExitCode, Result);
    Assert.Contains(Result, 'copies=1', 'the fixture project must hold one copy');
  finally
    SetEnvironmentVariable(SeedEnv, nil);
  end;
end;

procedure TDLV170CondSeedTest.SameRows(const pWith, pWithout: string);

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
    var A: string:= Text(TT4S10.SqlRows(pWith, Q, FRoot));
    var B: string:= Text(TT4S10.SqlRows(pWithout, Q, FRoot));
    Assert.AreEqual(B, A, False, Q);
    if B <> '' then Inc(Filled);
  end;
  Assert.IsTrue(Filled > Length(Dumps) div 2, 'most dumps must hold rows, or the comparison says nothing');
end;

procedure TDLV170CondSeedTest.S1_FirstRunSavesTheSeed;
var
  Plain: string;
begin
  Assert.AreEqual(1, Integer(Length(TDirectory.GetFiles(TPath.Combine(FFx.Work, 'local\drag-lint\cache'), 'copies-*.seed'))));
  Assert.DoesNotContain(Index('p1', 'plain', False, Plain), 'cond-seed:');
  SameRows(TPath.Combine(FFx.Work, 'p1-setup.sqlite'), Plain);
end;

procedure TDLV170CondSeedTest.S2_SecondNewIndexIsEqual;
var
  Seeded, Plain: string;
begin
  var Log: string:= Index('p1', 'second', True, Seeded);
  Assert.Contains(Log, FromSeed);
  Assert.Contains(Log, 'starting SCOPED pass over 1 changed file(s)');
  Assert.DoesNotContain(Log, 'SeedLib.pas ->', 'the copy must not be parsed');
  Index('p1', 'plain2', False, Plain);
  SameRows(Seeded, Plain);
end;

procedure TDLV170CondSeedTest.S3_OtherProjectIsEqual;
var
  Seeded, Plain: string;
begin
  var Log: string:= Index('p2', 'seeded', True, Seeded);
  Assert.Contains(Log, FromSeed);
  Assert.Contains(Log, 'starting SCOPED pass');
  Index('p2', 'plain', False, Plain);
  SameRows(Seeded, Plain);
end;

procedure TDLV170CondSeedTest.S4_ReachableTypeResolvesAgain;
var
  Seeded, Plain: string;
begin
  var Log: string:= Index('p3', 'seeded', True, Seeded);
  Assert.Contains(Log, FromSeed);
  Assert.Contains(Log, 'parse only');
  Assert.Contains(Log, 'starting WHOLE-DB pass');
  Index('p3', 'plain', False, Plain);
  SameRows(Seeded, Plain);
end;

procedure TDLV170CondSeedTest.S5_DamagedSeedIsRefused;
var
  Seeded, Plain: string;
begin
  var Seed: string:= TDirectory.GetFiles(TPath.Combine(FFx.Work, 'local\drag-lint\cache'), 'copies-*.seed')[0];
  var Good: TBytes:= TFile.ReadAllBytes(Seed);
  TFile.WriteAllText(Seed, 'not a database, and long enough not to be taken for an empty one');
  try
    var Log: string:= Index('p1', 'damaged', True, Seeded);
    Assert.Contains(Log, 'cond-seed: not used (');
    Index('p1', 'plain5', False, Plain);
    SameRows(Seeded, Plain);
  finally
    TFile.WriteAllBytes(Seed, Good);
  end;
end;

procedure TDLV170CondSeedTest.S6_IncrementalAfterSeedIsEqual;
var
  Seeded, Plain: string;
begin
  Index('p2', 'incseed', True, Seeded);
  Index('p2', 'incplain', False, Plain);
  var Src : string:= TPath.Combine(FRoot, 'p2\P2.dpr');
  var Text: string:= TFile.ReadAllText(Src, TEncoding.ASCII);
  TFile.WriteAllText(Src, Text.Replace('  M.Run;', '  M.Run;' + #13#10 + '  Swap2(Total, SeedCount);'), TEncoding.ASCII);
  try
    Index('p2', 'incseed', True, Seeded);
    Index('p2', 'incplain', False, Plain);
    SameRows(Seeded, Plain);
  finally
    TFile.WriteAllText(Src, Text, TEncoding.ASCII);
  end;
end;

procedure TDLV170CondSeedTest.K1_KindFilterEqualsFilteredRows;
const
  Sets: array[0..3] of TSymbolKindFilter = ([skClass, skInterface, skRecord], [skProcedure, skFunction, skMethod], [skParam, skField],
    [skUnit, skVarDecl, skEnum]);

  function Keep(const pRows: TArray<TSymbol>; const pKinds: TSymbolKindFilter): string;
  begin
    Result:= '';
    for var S: TSymbol in pRows do
      if S.Kind in pKinds then Result:= Result + Format('%d %s %s fwd=%d;', [S.Id, S.QualifiedName, S.Signature, S.ForwardLine]);  // dl:ok concat-in-loop@949e -- REVIEWED 2026-12-16 LIBSPEED: at most three rows per name
  end;

begin
  var Store: ISymbolStore:= TSQLiteSymbolStore.CreateReadable(FLib, True);
  var Found: Integer:= 0;
  for var R: TArray<string> in TT4S10.SqlRows(FLib, 'SELECT DISTINCT name FROM symbols', FRoot) do
    for var Nm: string in [R[0], R[0].ToUpper, 'SeedLib.' + R[0], R[0] + '<T>'] do
      for var K: TSymbolKindFilter in Sets do
      begin
        var Any  : string:= Keep(Store.FindSymbolsByNameOfKinds(Nm, K), K);
        var Exact: string:= Keep(Store.FindSymbolsByNameOfKinds(Nm, K, False), K);
        Assert.AreEqual(Keep(Store.FindSymbolsByNameAnyCase(Nm), K), Any, False, Nm);
        Assert.AreEqual(Keep(Store.FindSymbolsByExactName(Nm), K), Exact, False, Nm + ' (exact)');
        Assert.AreEqual(NativeInt(0), NativeInt(Length(Store.FindSymbolsByNameOfKinds(Nm, []))));
        if Any <> '' then Inc(Found);
      end;
  Assert.IsTrue(Found > Length(Sets), 'the lookups must find rows, or the comparison says nothing');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170CondSeedTest);

end.