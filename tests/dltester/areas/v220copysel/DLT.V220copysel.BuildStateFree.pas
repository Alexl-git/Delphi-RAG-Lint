unit DLT.V220copysel.BuildStateFree;

/// <summary>2.2 COPYSEL: which library units `index --project` copies into a project index (cond-select)
/// must be a function of the sources, the project files, the defines and the library only -- never of
/// build output (.dcu, .exe, .res left by msbuild) or of file times.</summary>
/// <remarks>The fixture: a private library whose unit CopyLib.pas reads CopyLib.inc, and a project P1
/// whose PROJ_X define makes CopyLib's active code differ from the library's (one copy). The same
/// fixture is indexed clean, then again after a simulated build: .dcu / .exe / .res files beside the
/// sources and every source and include touched (a newer mtime, same bytes). The copy rows are compared
/// by path, library, library fingerprint and symbols (copied_at_unix is a clock, not a selection).
/// The seed cache is off (DRAGLINT_COND_SEED=0); LOCALAPPDATA and the Studio registry are private for
/// the run and restored.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Copy selection before and after a simulated build; a changed include is still stale.</summary>
  [TestFixture]
  [Category('v220copysel')]
  TDLV220CopySelBuildStateFreeTest = class
  strict private
    FFx       : TC4Fx;
    FRoot     : string;
    FLib      : string;
    FClean    : string;
    FBuilt    : string;
    FIncr     : string;
    FBuiltLog : string;
    FIncrLog  : string;
    FOldLocal : string;
    FOldReg   : string;
    FOldSeed  : string;
    function Index(const pDb: string; const pExtra: array of string): string;
    function CopyRows(const pDb: string): string;
    procedure SimulateBuild;
  public
    /// <summary>Builds the library, a clean index, then simulates a build and indexes again (fresh and
    /// incremental over the clean index).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Restores the environment and frees the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Control: the clean index holds exactly the CopyLib copy.</summary>
    [Test] procedure C1_CleanIndexHoldsTheCopy;
    /// <summary>A fresh index after the simulated build keeps the same copy rows.</summary>
    [Test] procedure B1_FreshIndexAfterBuildEqualsClean;
    /// <summary>An incremental index of the clean DB after the simulated build keeps the same copy rows.</summary>
    [Test] procedure B2_IncrementalAfterBuildEqualsClean;
    /// <summary>Touched-but-unchanged files are not called library-stale.</summary>
    [Test] procedure B3_TouchedFilesAreNotStale;
    /// <summary>Positive control: an include whose CONTENT changed since the library parse is stale and
    /// is not copied.</summary>
    [Test] procedure P1_ChangedIncludeIsStale;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fS10.Common;

const
  LocalEnv = 'LOCALAPPDATA';
  SeedEnv  = 'DRAGLINT_COND_SEED';
  RegEnv   = 'DRAGLINT_TEST_BDS_REGISTRY';
  CopyUnit = 'copylib.pas';
  StaleTag = 'library-stale';
  TouchMinutes = 10;
  CopyRowsSql = 'SELECT lower(f.path), lower(pc.library_db), pc.library_fp, pc.symbols ' +
    'FROM project_copies pc JOIN files f ON f.id = pc.file_id ORDER BY 1';

procedure TDLV220CopySelBuildStateFreeTest.SetupFixture;
begin
  FFx  := TC4Fx.Create('v220-copysel');
  FRoot:= TPath.Combine(FFx.Work, 'fx');
  FFx.CopyFixture('tests\dltester\areas\v220copysel\fixtures', 'fx');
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
  FClean:= TPath.Combine(FFx.Work, 'p1-clean.sqlite');
  Index(FClean, []);
  FIncr:= TPath.Combine(FFx.Work, 'p1-incr.sqlite');
  TFile.Copy(FClean, FIncr, True);
  SimulateBuild;
  FBuilt:= TPath.Combine(FFx.Work, 'p1-built.sqlite');
  FBuiltLog:= Index(FBuilt, []);
  FIncrLog := Index(FIncr, []);
end;

procedure TDLV220CopySelBuildStateFreeTest.TearDownFixture;
begin
  SetEnvironmentVariable(LocalEnv, if FOldLocal = '' then nil else PChar(FOldLocal));
  SetEnvironmentVariable(RegEnv, if FOldReg = '' then nil else PChar(FOldReg));
  SetEnvironmentVariable(SeedEnv, if FOldSeed = '' then nil else PChar(FOldSeed));
  FFx.Free;
end;

{ One `index --project P1` run against the private library. }
function TDLV220CopySelBuildStateFreeTest.Index(const pDb: string; const pExtra: array of string): string;
begin
  var Args: TArray<string>:= ['index', '--project', TPath.Combine(FRoot, 'p1\P1.dproj'), '--db', TT4fDb.Guard(pDb),
    '--library-db', FLib];
  for var A: string in pExtra do Args:= Args + [A];
  var R: TDLProcResult:= TT4S10.Eng(Args, FRoot);
  Result:= R.Both;
  Assert.AreEqual(0, R.ExitCode, Result);
end;

function TDLV220CopySelBuildStateFreeTest.CopyRows(const pDb: string): string;
begin
  var Lines: TArray<string>:= nil;
  for var Row: TArray<string> in TT4S10.SqlRows(pDb, CopyRowsSql, FRoot) do Lines:= Lines + [string.Join('|', Row)];
  Result:= string.Join(#10, Lines);
end;

{ What msbuild and the tools around it leave: compiled units and the exe beside the sources, and newer
  file times on sources and includes whose bytes did not change. }
procedure TDLV220CopySelBuildStateFreeTest.SimulateBuild;
begin
  var OutDir: string:= TPath.Combine(FRoot, 'p1\Win32\Debug');
  TDirectory.CreateDirectory(OutDir);
  for var N: string in ['CopyLib.dcu', 'P1.exe'] do
    TFile.WriteAllText(TPath.Combine(OutDir, N), 'build output', TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FRoot, 'lib\CopyLib.dcu'), 'build output', TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FRoot, 'p1\P1.res'), 'build output', TEncoding.ASCII);
  var Later: TDateTime:= IncMinute(Now, TouchMinutes);
  for var F: string in TDirectory.GetFiles(FRoot, '*.*', TSearchOption.soAllDirectories) do
    TFile.SetLastWriteTime(F, Later);
end;

procedure TDLV220CopySelBuildStateFreeTest.C1_CleanIndexHoldsTheCopy;
begin
  var Rows: string:= CopyRows(FClean);
  Assert.AreEqual(1, Integer(Length(Rows.Split([#10]))), 'the fixture project must hold one copy: ' + Rows);
  Assert.Contains(Rows, CopyUnit, Rows);
end;

procedure TDLV220CopySelBuildStateFreeTest.B1_FreshIndexAfterBuildEqualsClean;
begin
  Assert.AreEqual(CopyRows(FClean), CopyRows(FBuilt), False, 'fresh index after the build: ' + FBuiltLog);
end;

procedure TDLV220CopySelBuildStateFreeTest.B2_IncrementalAfterBuildEqualsClean;
begin
  Assert.AreEqual(CopyRows(FClean), CopyRows(FIncr), False, 'incremental index after the build: ' + FIncrLog);
end;

procedure TDLV220CopySelBuildStateFreeTest.B3_TouchedFilesAreNotStale;
begin
  Assert.IsFalse(FBuiltLog.Contains(StaleTag), FBuiltLog);
  Assert.IsFalse(FIncrLog.Contains(StaleTag), FIncrLog);
end;

procedure TDLV220CopySelBuildStateFreeTest.P1_ChangedIncludeIsStale;
begin
  var Inc_: string:= TPath.Combine(FRoot, 'lib\CopyLib.inc');
  var Orig: string:= TFile.ReadAllText(Inc_, TEncoding.ASCII);
  TFile.WriteAllText(Inc_, '{ edited after the library parse: COPYSEL_INC is no longer defined }' + #13#10, TEncoding.ASCII);
  try
    var Db : string:= TPath.Combine(FFx.Work, 'p1-stale.sqlite');
    var Log: string:= Index(Db, []);
    Assert.Contains(Log, StaleTag, 'a changed include must be named library-stale: ' + Log);
    Assert.AreEqual('', CopyRows(Db), 'a stale library unit is never copied');
  finally
    TFile.WriteAllText(Inc_, Orig, TEncoding.ASCII);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220CopySelBuildStateFreeTest);

end.
