unit DLT.T4e3.FieldrepoOrmgenGolden;

/// <summary>Twin of run_fieldrepo_ormgen_golden.ps1 : OrmGenTests.exe (unit checks, built gated), the known-drift positive control (tests\autotest\lib\GoldenDrift.ps1, run in a child pwsh) and, when DL_TEST_FB_CONNECTION and the ORM3 sources exist, the golden comparison over a COPY of ORM3; 5 checks -> 5 tests.</summary>
/// <remarks>Port of run_fieldrepo_ormgen_golden.ps1 (DTEST4E slice 3): every compile goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a check after a fatal red step ("exit" in the runner) is red with "not reached". The engine is the lane's private copy (TDLPaths.EngineExe), always on scratch files. The runner's -RequireParity / -RequireForm / -RepoFile / -Connection / -SkipBuild parameters are not twinned (the battery runs it with none); the connection comes from DL_TEST_FB_CONNECTION only. Without it (or without ORM3) the runner prints SKIP golden and records no check: the twin records the golden test PASS with a "SKIP" detail. Category t4e3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fieldrepo_ormgen_golden.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e3')]
  TDLT4e3FieldrepoOrmgenGoldenTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once and records its checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4e3FieldrepoOrmgenGoldenCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.JSON,
  DLT.Process,
  DLT.Paths,
  DLT.T4e3.Common;

const
  CHECKS: array[0..4] of string = (
    'OrmGenTests builds (gated dcc)',
    'the test exe exists',
    'ORMGEN UNIT: SUMMARY fail=0 and exit 0',
    'ORMGEN DRIFT CONTROL: unlisted and stale drift both fail',
    'ORMGEN GOLDEN: text outside the DB-RAD regions unchanged (or SKIP without a connection / ORM3)');

const  // dl:ok consecutive-declaration-section@f75c -- REVIEWED 2026-12-08 DTEST4E-LINT: test unit: const/type blocks grouped per runner scenario
  ORM3_ROOT = 'C:\Projects\DB\ORM3'; // dl:ok hardcoded-absolute-path@7012 -- REVIEWED 2026-12-08 DTEST4E-LINT: the runner's own default -Orm3 (read-only source copy)

procedure Golden(pSeq: TT4e3Seq; const pBin, pWork: string);
begin
  var Conn: string:= GetEnvironmentVariable('DL_TEST_FB_CONNECTION');
  if Conn = '' then
  begin
    pSeq.Add(True, 'SKIP golden (no -RepoFile and no -Connection / DL_TEST_FB_CONNECTION): the runner records no check');
    Exit;
  end;
  if not TDirectory.Exists(TPath.Combine(ORM3_ROOT, 'COMMON\OBJECTS')) then
  begin
    pSeq.Add(True, 'SKIP golden (ORM3 not found: ' + ORM3_ROOT + '): the runner records no check');
    Exit;
  end;
  var RepoFile: string:= TPath.Combine(pWork, 'dev-import.dlrepo');
  var Imp: TDLProcResult:= TT4e3.RunExe(pBin, ['--import', Conn, RepoFile], pWork);
  if Imp.ExitCode <> 0 then
  begin
    pSeq.Add(False, 'import failed: ' + Imp.StdOut, True);
    Exit;
  end;
  var Subs: TArray<TArray<string>>:= [['OBJECTS', 'COMMON\OBJECTS', '*.PAS'], ['SERVER', 'SERVER', '*_SERVER.PAS'], ['CLIENT', 'CLIENT', '*_CLIENT.PAS']];
  for var S: TArray<string> in Subs do
  begin
    var Dst: string:= TPath.Combine(pWork, S[0]);
    TDirectory.CreateDirectory(Dst);
    for var F: string in TDirectory.GetFiles(TPath.Combine(ORM3_ROOT, S[1]), S[2]) do
      TFile.Copy(F, TPath.Combine(Dst, TPath.GetFileName(F)), True);
  end;
  var Report: string:= TPath.Combine(pWork, 'golden-report.txt');
  var G: TDLProcResult:= TT4e3.RunExe(pBin, ['--golden', RepoFile, TPath.Combine(pWork, 'OBJECTS'), TPath.Combine(pWork, 'SERVER'),
    TPath.Combine(pWork, 'CLIENT'), Report], pWork);
  if not TFile.Exists(Report) then
  begin
    pSeq.Add(False, 'no report');
    Exit;
  end;
  var Sum: string:= TT4e3.LastLine(TFile.ReadAllText(Report), '^GOLDEN ');
  var M: TMatch:= TRegEx.Match(Sum, 'units=(\d+) byte_identical=(\d+) .* outside_changed=(\d+)');
  pSeq.Add(M.Success and (G.ExitCode = 0) and (StrToInt(M.Groups[3].Value) = 0), 'text outside the DB-RAD regions changed (or no summary): ' + Sum);
end;

procedure Run(pSeq: TT4e3Seq; const pWork: string);
begin
  var Bin: string:= TDLPaths.Repo('tests\fieldrepo\OrmGenTests.exe');
  if not TT4e3.Build(pSeq, 'build\_build_fieldrepo_ormgen_tests_local.bat', [], '\[dcc\w*\] Error|: error | Error: ', Bin) then
    Exit;
  if not TT4e3.ExeThere(pSeq, Bin) then
    Exit;
  var U: TDLProcResult:= TT4e3.RunExe(Bin, [], pWork);
  var Sum: string:= TT4e3.LastLine(U.StdOut, '^SUMMARY ');
  pSeq.Add((Sum <> '') and TT4e3.Rx(Sum, 'fail=0$') and (U.ExitCode = 0), Sum + ' exit=' + IntToStr(U.ExitCode) + ' ' + TT4e3.LastLine(U.StdOut, '^FAIL'));
  var Lib: string:= TDLPaths.Repo('tests\autotest\lib\GoldenDrift.ps1');
  var Ctl: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-Command', '. ''' + Lib + '''; exit ([int](-not (Test-GoldenDriftControl)))'], pWork);
  pSeq.Add(Ctl.ExitCode = 0, 'the known-drift comparison cannot fail: ' + Ctl.Both);
  Golden(pSeq, Bin, pWork);
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e3fieldrepoormgengolden');
  var Seq: TT4e3Seq:= TT4e3Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e3FieldrepoOrmgenGoldenTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e3FieldrepoOrmgenGoldenTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e3FieldrepoOrmgenGoldenTest.T4e3FieldrepoOrmgenGoldenCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e3FieldrepoOrmgenGoldenCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e3FieldrepoOrmgenGoldenTest);

end.