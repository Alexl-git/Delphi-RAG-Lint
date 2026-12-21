unit DLT.V210tailsd.ResolveOnlyScope;

/// <summary>2.1 TAILS21D: what `index --project .. --resolve-only` says about scope and about stale files.
/// A conditional library copy is in the project's scope, so resolve-only must not call it "outside this
/// project's compile closure" (nor stamp it into out_of_closure_count); a file it withholds because its
/// source changed is named on the WITHHELD line.</summary>
/// <remarks>The fixture is v170libspeed's: a private library and a project (P1) whose build holds one
/// conditional copy of a library unit, plus a project (PX) built here that once used a unit in a folder no
/// closure file lives in (the positive control: a real out-of-closure row is still reported).
/// LOCALAPPDATA, DRAGLINT_COND_SEED and DRAGLINT_TEST_BDS_REGISTRY are private for the run and restored.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Resolve-only keeps copies in scope and names its withheld files.</summary>
  [TestFixture]
  [Category('v210tailsd')]
  TDLV210ResolveOnlyScopeTest = class
  strict private
    FFx      : TC4Fx;
    FRoot    : string;
    FLib     : string;
    FFresh   : string;
    FOldLocal: string;
    FOldReg  : string;
    FOldSeed : string;
    function Index(const pProject, pDb: string; const pExtra: array of string): string;
    function MetaOutOfClosure(const pDb: string): string;
  public
    /// <summary>Builds the private library and a fresh index of P1.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Restores the environment and frees the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Control: the fresh index holds the copy and calls nothing out of closure.</summary>
    [Test] procedure C1_FreshIndexHoldsTheCopy;
    /// <summary>Resolve-only on the fresh index does not report the copy as outside the closure.</summary>
    [Test] procedure S1_ResolveOnlyKeepsTheCopyInScope;
    /// <summary>Positive control: a unit the project no longer uses, outside every eviction root, is still
    /// reported by resolve-only.</summary>
    [Test] procedure S2_RealOutOfClosureFileIsStillReported;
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
  LocalEnv     = 'LOCALAPPDATA';
  SeedEnv      = 'DRAGLINT_COND_SEED';
  RegEnv       = 'DRAGLINT_TEST_BDS_REGISTRY';
  CopyUnit     = 'seedlib.pas';
  OutsideText  = 'outside this project''s compile closure';
  WithheldText = 'WITHHELD';
  PxWithExtra  = 'program PX;'#13#10'uses'#13#10'  SeedLib,'#13#10'  PxExtra in ''..\pxextra\PxExtra.pas'';'#13#10 +
                 'begin'#13#10'  PxExtraRun;'#13#10'end.'#13#10;
  PxWithout    = 'program PX;'#13#10'uses'#13#10'  SeedLib;'#13#10'begin'#13#10'end.'#13#10;
  PxExtraUnit  = 'unit PxExtra;'#13#10'interface'#13#10'procedure PxExtraRun;'#13#10'implementation'#13#10 +
                 'procedure PxExtraRun;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;

procedure TDLV210ResolveOnlyScopeTest.SetupFixture;
begin
  FFx  := TC4Fx.Create('v210-tailsd');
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
  Index(TPath.Combine(FRoot, 'p1\P1.dproj'), FFresh, []);
end;

procedure TDLV210ResolveOnlyScopeTest.TearDownFixture;
begin
  SetEnvironmentVariable(LocalEnv, if FOldLocal = '' then nil else PChar(FOldLocal));
  SetEnvironmentVariable(RegEnv, if FOldReg = '' then nil else PChar(FOldReg));
  SetEnvironmentVariable(SeedEnv, if FOldSeed = '' then nil else PChar(FOldSeed));
  FFx.Free;
end;

{ One `index --project <pProject>` run against the private library; pExtra = --resolve-only. }
function TDLV210ResolveOnlyScopeTest.Index(const pProject, pDb: string; const pExtra: array of string): string;
begin
  var Args: TArray<string>:= ['index', '--project', pProject, '--db', TT4fDb.Guard(pDb), '--library-db', FLib];
  for var A: string in pExtra do Args:= Args + [A];
  var R: TDLProcResult:= TT4S10.Eng(Args, FRoot);
  Result:= R.Both;
  Assert.AreEqual(0, R.ExitCode, Result);
end;

{ The out_of_closure_count stamp the freshness note reads; '' when absent. }
function TDLV210ResolveOnlyScopeTest.MetaOutOfClosure(const pDb: string): string;
begin
  var Rows: TArray<TArray<string>>:= TT4S10.SqlRows(pDb, 'SELECT value FROM schema_meta WHERE key = ''out_of_closure_count''', FRoot);
  Result:= if Length(Rows) = 0 then '' else Rows[0][0];
end;

procedure TDLV210ResolveOnlyScopeTest.C1_FreshIndexHoldsTheCopy;
begin
  var Rows: TArray<TArray<string>>:= TT4S10.SqlRows(FFresh,
    'SELECT lower(f.path) FROM project_copies pc JOIN files f ON f.id = pc.file_id', FRoot);
  Assert.AreEqual(1, Integer(Length(Rows)), 'the fixture project must hold one copy');
  Assert.IsTrue(Rows[0][0].EndsWith(CopyUnit), Rows[0][0]);
  Assert.AreEqual('0', MetaOutOfClosure(FFresh), 'a full index counts the copy in scope');
end;

procedure TDLV210ResolveOnlyScopeTest.S1_ResolveOnlyKeepsTheCopyInScope;
begin
  var Db: string:= TPath.Combine(FFx.Work, 'p1-ro.sqlite');
  TFile.Copy(FFresh, Db, True);
  var Log: string:= Index(TPath.Combine(FRoot, 'p1\P1.dproj'), Db, ['--resolve-only']);
  Assert.Contains(Log, 'Resolve-only: skipping the walk');
  Assert.DoesNotContain(Log, OutsideText, 'a conditional copy is in the project''s scope');
  Assert.AreEqual('0', MetaOutOfClosure(Db), 'resolve-only must not stamp the copy as out of closure');
end;

procedure TDLV210ResolveOnlyScopeTest.S2_RealOutOfClosureFileIsStillReported;
begin
  var PxDir: string:= TPath.Combine(FRoot, 'px');
  TDirectory.CreateDirectory(PxDir);
  TDirectory.CreateDirectory(TPath.Combine(FRoot, 'pxextra'));
  TFile.WriteAllText(TPath.Combine(FRoot, 'pxextra\PxExtra.pas'), PxExtraUnit, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(PxDir, 'PX.dproj'),
    TFile.ReadAllText(TPath.Combine(FRoot, 'p1\P1.dproj')).Replace('P1.dpr', 'PX.dpr'), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(PxDir, 'PX.dpr'), PxWithExtra, TEncoding.ASCII);
  var Proj: string:= TPath.Combine(PxDir, 'PX.dproj');
  var Db  : string:= TPath.Combine(FFx.Work, 'px.sqlite');
  Index(Proj, Db, []);
  Assert.AreEqual(1, Integer(Length(TT4S10.SqlRows(Db,
    'SELECT 1 FROM files WHERE lower(path) LIKE ''%pxextra.pas''', FRoot))), 'the control must index PxExtra');
  { PX stops using PxExtra: its folder holds no closure file, so no eviction root covers it }
  TFile.WriteAllText(TPath.Combine(PxDir, 'PX.dpr'), PxWithout, TEncoding.ASCII);
  Index(Proj, Db, []);
  var Log: string:= Index(Proj, Db, ['--resolve-only']);
  Assert.Contains(Log, OutsideText, 'a real out-of-closure row must still be reported');
  Assert.Contains(Log.ToLower, 'pxextra.pas');
  Assert.DoesNotContain(Log.ToLower, CopyUnit, 'the copy is not among them');
  Assert.AreEqual('1', MetaOutOfClosure(Db));
end;

procedure TDLV210ResolveOnlyScopeTest.W1_WithheldLineNamesTheFile;
begin
  var Db : string:= TPath.Combine(FFx.Work, 'p1-withheld.sqlite');
  var Dpr: string:= TPath.Combine(FRoot, 'p1\P1.dpr');
  TFile.Copy(FFresh, Db, True);
  var Orig: string:= TFile.ReadAllText(Dpr);
  try
    TFile.WriteAllText(Dpr, Orig + '{ edited after the parse }'#13#10, TEncoding.ASCII);
    var Log: string:= Index(TPath.Combine(FRoot, 'p1\P1.dproj'), Db, ['--resolve-only']);
    var Line: string:= '';
    for var L: string in Log.Split([#10]) do
      if L.Contains(WithheldText) then Line:= L;
    Assert.IsTrue(Line <> '', 'control: an edited file must be withheld' + #10 + Log);
    Assert.Contains(Line, 'P1.dpr', 'the WITHHELD line must name the file');
  finally
    TFile.WriteAllText(Dpr, Orig, TEncoding.ASCII);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210ResolveOnlyScopeTest);

end.
