unit DLT.V170blibspeed2.IndexAllSeed;

/// <summary>1.70 LIBSPEED2: `index --all` takes the seed of the conditional library copies too (it had it only for
/// `index --project --library-db`). A new section index bound against the READY platform library adopts the copies'
/// rows and must equal, row for row, a run with the cache off; a library that changed is never answered from the seed.</summary>
/// <remarks>The v170libspeed fixture behind a private manifest (.drag-lint.json in the work folder: a registry-libraries
/// section over lib\ and two libraryResolve project sections). LOCALAPPDATA and the BDS registry fixture are private for
/// the run and restored.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The seed cache on the manifest path.</summary>
  [TestFixture]
  [Category('v170blibspeed2')]
  TDLV170bIndexAllSeedTest = class
  strict private
    FFx      : TC4Fx;
    FRoot    : string;
    FOldLocal: string;
    FOldReg  : string;
    FFirst   : string;
    function All(const pOnly: string; pSeed: Boolean): string;
    function SectionDb(const pName: string): string;
    function NewSection(const pName, pTag: string; pSeed: Boolean; out pLog: string): string;
    procedure SameRows(const pWith, pWithout: string);
  public
    /// <summary>Copies the fixture, writes the manifest and runs index --all once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Restores the environment and frees the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The first index --all writes a seed from a section that parsed its copies.</summary>
    [Test] procedure A1_FirstRunSavesTheSeed;
    /// <summary>A new section index takes the seed, scopes its calls pass, and equals a run with the cache off.</summary>
    [Test] procedure A2_NewSectionIndexIsEqual;
    /// <summary>The library index changed: the old seed is not used.</summary>
    [Test] procedure A3_ChangedLibraryRefusesTheSeed;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.T4fS10.Common;

const
  LocalEnv = 'LOCALAPPDATA';
  SeedEnv  = 'DRAGLINT_COND_SEED';
  RegEnv   = 'DRAGLINT_TEST_BDS_REGISTRY';
  FromSeed = 'cond-seed: the copies'' rows come from';
  Saved    = 'cond-seed: saved ';
  { the CondSeed dumps: every table a copy has rows in; files without its two clocks }
  Dumps: array[0..24] of string = ('SELECT id, path, mtime_unix, sha256, language, size, framework FROM files ORDER BY id',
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

procedure TDLV170bIndexAllSeedTest.SetupFixture;
begin
  FFx  := TC4Fx.Create('v170b-allseed');
  FRoot:= TPath.Combine(FFx.Work, 'fx');
  FFx.CopyFixture('tests\dltester\areas\v170libspeed\fixtures', 'fx');
  FOldLocal:= GetEnvironmentVariable(LocalEnv);
  var Local: string:= TPath.Combine(FFx.Work, 'local');
  TDirectory.CreateDirectory(Local);
  SetEnvironmentVariable(LocalEnv, PChar(Local));
  FOldReg:= GetEnvironmentVariable(RegEnv);
  var Reg    : string:= TPath.Combine(FFx.Work, 'bds-registry.json');
  var LibPath: string:= '{"Search Path":"' + TPath.Combine(FRoot, 'lib').Replace('\', '\\') + '","Browsing Path":""}';
  TFile.WriteAllText(Reg, '{"37.0":{"RootDir":"C:\\NoStudio","Library":{"Win32":' + LibPath + ',"Win64":' + LibPath +
    '},"Environment Variables":{}}}', TEncoding.ASCII);
  SetEnvironmentVariable(RegEnv, PChar(Reg));
  TFile.WriteAllText(TPath.Combine(FRoot, '.drag-lint.json'), '{ "indexes": { "outDir": "' +
    TPath.Combine(FFx.Work, 'out').Replace('\', '\\') + '", "sections": [' + #13#10 +
    '  { "name": "Library", "source": "registry-libraries", "platforms": ["Win32"], "include": ["lib"] },' + #13#10 +
    '  { "name": "P1", "include": ["p1\\P1.dproj"], "libraryResolve": true },' + #13#10 +
    '  { "name": "P2", "include": ["p2\\P2.dproj"], "libraryResolve": true } ] } }', TEncoding.ASCII);
  FFirst:= All('', True);
end;

procedure TDLV170bIndexAllSeedTest.TearDownFixture;
begin
  SetEnvironmentVariable(LocalEnv, if FOldLocal = '' then nil else PChar(FOldLocal));
  SetEnvironmentVariable(RegEnv, if FOldReg = '' then nil else PChar(FOldReg));
  SetEnvironmentVariable(SeedEnv, nil);
  FFx.Free;
end;

{ index --all (one section when pOnly is set); the log. }
function TDLV170bIndexAllSeedTest.All(const pOnly: string; pSeed: Boolean): string;
begin
  SetEnvironmentVariable(SeedEnv, if pSeed then nil else PChar('0'));
  try
    var Args: TArray<string>:= ['index', '--all', '--jobs', '1'];
    if pOnly <> '' then Args:= Args + ['--only', pOnly];
    var R: TDLProcResult:= TT4S10.Eng(Args, FRoot);
    Result:= R.Both;
    Assert.AreEqual(0, R.ExitCode, Result);
  finally
    SetEnvironmentVariable(SeedEnv, nil);
  end;
end;

function TDLV170bIndexAllSeedTest.SectionDb(const pName: string): string;
begin
  var Found: TArray<string>:= TDirectory.GetFiles(FFx.Work, pName + '.sqlite', TSearchOption.soAllDirectories);
  Assert.AreEqual(1, Integer(Length(Found)), 'one database of section ' + pName);
  Result:= Found[0];
end;

{ Deletes the section's database, builds it new, and keeps a copy named after pTag. }
function TDLV170bIndexAllSeedTest.NewSection(const pName, pTag: string; pSeed: Boolean; out pLog: string): string;
begin
  var Db: string:= SectionDb(pName);
  for var Ext: string in ['', '-wal', '-shm'] do
    if TFile.Exists(Db + Ext) then TFile.Delete(Db + Ext);
  pLog:= All(pName, pSeed);
  Result:= TPath.Combine(FFx.Work, pName + '-' + pTag + '.sqlite');
  TFile.Copy(Db, Result, True);
end;

procedure TDLV170bIndexAllSeedTest.SameRows(const pWith, pWithout: string);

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

procedure TDLV170bIndexAllSeedTest.A1_FirstRunSavesTheSeed;
begin
  Assert.Contains(FFirst, 'copies=1', 'a section must hold a copy');
  Assert.Contains(FFirst, Saved, 'a section that parsed its copies writes the seed');
  Assert.AreEqual(1, Integer(Length(TDirectory.GetFiles(TPath.Combine(FFx.Work, 'local\drag-lint\cache'), 'copies-*.seed'))));
end;

procedure TDLV170bIndexAllSeedTest.A2_NewSectionIndexIsEqual;
var
  Log, Seeded, Plain: string;
begin
  Seeded:= NewSection('P1', 'seeded', True, Log);
  Assert.Contains(Log, FromSeed);
  Assert.Contains(Log, 'starting SCOPED pass', 'adopted: the calls pass covers the project''s own files');
  Assert.DoesNotContain(Log, 'SeedLib.pas ->', 'the copy must not be parsed');
  Plain:= NewSection('P1', 'plain', False, Log);
  Assert.DoesNotContain(Log, 'cond-seed:');
  SameRows(Seeded, Plain);
end;

procedure TDLV170bIndexAllSeedTest.A3_ChangedLibraryRefusesTheSeed;
var
  Log: string;
begin
  Assert.IsTrue(Length(TDirectory.GetFiles(TPath.Combine(FFx.Work, 'local\drag-lint\cache'), 'copies-*.seed')) > 0,
    'a seed of the old library must be there, or the refusal says nothing');
  var Src : string:= TPath.Combine(FRoot, 'lib\SeedOther.pas');
  var Text: string:= TFile.ReadAllText(Src, TEncoding.ASCII);
  TFile.WriteAllText(Src, Text.Replace('implementation', '{ a library edit }'#13#10'implementation'), TEncoding.ASCII);
  try
    All('Library', True);
    NewSection('P1', 'afterlib', True, Log);
    Assert.DoesNotContain(Log, FromSeed, 'a seed written against the old library must not be taken');
    Assert.Contains(Log, Saved, 'the run parses its copy and writes the seed of the new library');
  finally
    TFile.WriteAllText(Src, Text, TEncoding.ASCII);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170bIndexAllSeedTest);

end.