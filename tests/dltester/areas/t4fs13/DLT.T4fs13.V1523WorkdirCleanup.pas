unit DLT.T4fs13.V1523WorkdirCleanup;

/// <summary>A script runner leaves no work folder behind (a library copy in one was 3.4 GB). W3 the battery deletes the folders drag-lint-*-pid of a runner that ended, not those of another process. W4 a real one, the pack guard (a DLTester fixture since 2.9, before that run_pack_vcruntime_guard.ps1), runs in a child tester and leaves no library copy and no work folder. W5 controls: a planted runner that makes a library copy and does not clean up is red and its file is named; the same runner with a cleanup is green.</summary>
/// <remarks>From run_v1523_workdir_cleanup.ps1 (1.52.3). W3 calls TDLBTree.RemoveRunnerTemp in this process; W4 runs this tester as a child, W5 scripts in pwsh children. Scratch folders are TC4Fx folders. Category t4fs13.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1523_workdir_cleanup.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs13')]
  TDLT4fs13V1523WorkdirCleanupTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S13WorkdirCleanupCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLB.Tree,
  DLT.Process,
  DLT.T2i1.Common,
  DLT.Temp;

const
  IdW3 = 'W3 sweep removes the dead runner pid dir (count 1), not another pid';
  IdW4 = 'W4 real runner ran (PASS or SKIP) and left no new library-copy.sqlite';
  IdW5Leak = 'W5 CONTROL a runner that leaves its library-copy folder is red';
  IdW5Clean = 'W5 CONTROL the same runner with its cleanup call is green';
  FakePidBase = 2000000000;  // dl:ok unreadable-literal@0005 -- REVIEWED 2026-12-09 DTEST4F: fake PID base value mirrors the runner constant
  FakePidSpan = 99999;

procedure NewPlanted(const pPath: string);
begin
  TDirectory.CreateDirectory(pPath);
  TFile.WriteAllText(TPath.Combine(pPath, 'library-copy.sqlite'), 'x');
  TFile.WriteAllText(TPath.Combine(pPath, 'notes.txt'), 'n');
end;

{ The runner's %TEMP%\drag-lint-*\library-copy.sqlite listing, over the run's tmp folder (the TEMP of every spawned child). }
function LibCopies: TArray<string>;
begin
  Result:= nil;
  var Tmp: string:= TPath.Combine(TDLTemp.Run.Root, 'tmp');
  if not TDirectory.Exists(Tmp) then
    Exit;
  for var D: string in TDirectory.GetDirectories(Tmp, 'drag-lint-*') do
    for var F: string in TDirectory.GetFiles(D, 'library-copy.sqlite') do
      Result:= Result + [F];
end;

function Contains(const pList: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pItem) then
      Exit(True);
end;

type
  { what one runner left behind }
  TRunnerVerdict = record
    Clean: Boolean;
    Detail: string;
  end;

{ The W5 verdict: runs a PowerShell runner with -Scratch pScratch; clean = exit 0, no library-copy.sqlite below pScratch, no new one
  elsewhere below the run's tmp and no scratch folder left. A copy the caller planted in pScratch must be gone too. }
function JudgeRunner(const pScript, pScratch, pWork: string): TRunnerVerdict;
begin
  var Before: TArray<string>:= LibCopies;
  var R: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', pScript, '-Scratch', pScratch], pWork);
  var NewOnes: TArray<string>:= [];
  for var A: string in LibCopies do
    if A.StartsWith(IncludeTrailingPathDelimiter(pScratch), True) or not Contains(Before, A) then
      NewOnes:= NewOnes + [A];
  var Left: Boolean:= TDirectory.Exists(pScratch);
  Result.Clean:= (R.ExitCode = 0) and (Length(NewOnes) = 0) and not Left;
  Result.Detail:= 'exit=' + IntToStr(R.ExitCode) + ' new=' + string.Join(';', NewOnes) + ' scratch=' + BoolToStr(Left, True);
end;

{ The W4 verdict: runs the pack guard in a child tester whose temp folder is pScratch; clean = exit 0, checks passed, no library-copy.sqlite and no
  work folder of the guard below pScratch (the run folder itself goes a moment after the child has ended). }
function JudgePackGuard(const pScratch, pWork: string): TRunnerVerdict;
const
  GUARD = '--run:DLT.V290pszero29.VcRuntime.TDLPz29VcRuntimeTest';
  ENV_TEMP = 'DLTESTER_TEMP';
  ENV_RESULTS = 'DLTESTER_RESULTS';
  RESULTS = 'packguard.tsv';
begin
  TDirectory.CreateDirectory(pScratch);
  var SavedTemp: string:= GetEnvironmentVariable(ENV_TEMP);
  var SavedResults: string:= GetEnvironmentVariable(ENV_RESULTS);
  var R: TDLProcResult;
  TT2i.SetEnv(ENV_TEMP, pScratch);
  TT2i.SetEnv(ENV_RESULTS, TPath.Combine(pWork, RESULTS));
  try
    R:= TDLProcess.Run(ParamStr(0), [GUARD, '--exitbehavior:Continue', '--xmlfile:' + TPath.Combine(pWork, 'packguard.xml')], pWork);
  finally
    TT2i.SetEnv(ENV_TEMP, SavedTemp);
    TT2i.SetEnv(ENV_RESULTS, SavedResults);
  end;
  var Copies: TArray<string>:= TDirectory.GetFiles(pScratch, 'library-copy.sqlite', TSearchOption.soAllDirectories);
  var Left: TArray<string>:= TDirectory.GetDirectories(pScratch, 'pz29vcrt*', TSearchOption.soAllDirectories);
  var Report: string:= TPath.Combine(pWork, RESULTS);
  var Ran: Boolean:= TFile.Exists(Report) and TFile.ReadAllText(Report).Contains(#9'PASS'#9);
  Result.Clean:= (R.ExitCode = 0) and Ran and (Copies = nil) and (Left = nil);
  Result.Detail:= 'exit=' + IntToStr(R.ExitCode) + ' ran=' + BoolToStr(Ran, True) + ' new=' + string.Join(';', Copies + Left);
end;

{ A runner that copies a library into its scratch folder, with or without the cleanup call. }
function PlantedRunner(const pWork, pName: string; pCleans: Boolean): string;
begin
  Result:= TPath.Combine(pWork, pName);
  TFile.WriteAllText(Result, 'param([string]$Scratch)'#13#10 +
    '[void][IO.Directory]::CreateDirectory($Scratch)'#13#10'[IO.File]::WriteAllText((Join-Path $Scratch ''library-copy.sqlite''), ''x'')'#13#10 +
    (if pCleans then '[IO.Directory]::Delete($Scratch, $true)'#13#10 else '') + 'exit 0'#13#10, TEncoding.ASCII);
end;

procedure TDLT4fs13V1523WorkdirCleanupTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs13-wdc');
  try
    var Base: string:= Fx.P('base');
    var Fake: Integer:= FakePidBase + Random(FakePidSpan);
    var Mine: string:= TPath.Combine(Base, 'drag-lint-cyclefix-x-' + IntToStr(Fake));
    var Other: string:= TPath.Combine(Base, 'drag-lint-cyclefix-x-' + IntToStr(Fake + 1));
    NewPlanted(Mine);
    NewPlanted(Other);
    var Locked: TArray<string>;
    var N: Integer:= TDLBTree.RemoveRunnerTemp(Fake, TArray<string>.Create(Base, '', TPath.Combine(Base, 'missing')), Locked);
    FRec.Add(IdW3, (N = 1) and (Length(Locked) = 0) and (not TDirectory.Exists(Mine)) and TDirectory.Exists(Other), 'n=' + IntToStr(N));

    var Tmp: string:= TPath.Combine(TDLTemp.Run.Root, 'tmp');
    var PackDir: string:= TPath.Combine(Tmp, 'drag-lint-w4-pack-' + IntToStr(Fake));
    var Real: TRunnerVerdict:= JudgePackGuard(PackDir, Fx.Work);
    FRec.Add(IdW4, Real.Clean, Real.Detail);
    var LeakDir: string:= TPath.Combine(Tmp, 'drag-lint-w5-leak-' + IntToStr(Fake));
    var Leak: TRunnerVerdict:= JudgeRunner(PlantedRunner(Fx.Work, 'w5leak.ps1', False), LeakDir, Fx.Work);
    FRec.Add(IdW5Leak, (not Leak.Clean) and Leak.Detail.Contains('exit=0 ') and Leak.Detail.Contains(TPath.Combine(LeakDir, 'library-copy.sqlite')), Leak.Detail);
    if TDirectory.Exists(LeakDir) then
      TDirectory.Delete(LeakDir, True);
    var Tidy: TRunnerVerdict:= JudgeRunner(PlantedRunner(Fx.Work, 'w5clean.ps1', True), TPath.Combine(Tmp, 'drag-lint-w5-clean-' + IntToStr(Fake)), Fx.Work);
    FRec.Add(IdW5Clean, Tidy.Clean, Tidy.Detail);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs13V1523WorkdirCleanupTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs13V1523WorkdirCleanupTest.T1S13WorkdirCleanupCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S13WorkdirCleanupCheck', [IdW3, IdW4, IdW5Leak, IdW5Clean]);
  TDUnitX.RegisterTestFixture(TDLT4fs13V1523WorkdirCleanupTest);

end.
