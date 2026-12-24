unit DLT.T4fs13.V1523WorkdirCleanup;

/// <summary>Twin of run_v1523_workdir_cleanup.ps1 (1.52.3 TESTS-ENV (c)): runners must not leave the 3.4 GB library-copy.sqlite behind. W1 Remove-WorkDir -Keep removes library-copy.sqlite but keeps the rest of the dir; W2 Remove-WorkDir (no -Keep) removes the whole dir; W3 Remove-RunnerTempDirs removes drag-lint-*-pid (with its library-copy.sqlite) and leaves other pids alone; W4 a real runner that dot-sources the lib (run_pack_vcruntime_guard.ps1, a PS-KEEP script, given a scratch folder under %TEMP%\drag-lint-*) exits 0, leaves no NEW library-copy.sqlite there and removes its scratch folder (the sample was run_cyclefix_dryrun.ps1 until PS26-05).</summary>
/// <remarks>Twin of run_v1523_workdir_cleanup.ps1; 4 checks as the runner (1:1, same labels). The functions under test are PowerShell (tests\autotest\lib\WorkDirCleanup.ps1), so each arm spawns a pwsh child that dot-sources the lib; W4 spawns the sample runner with a scratch folder under the run's tmp. Scratch folders are TC4Fx folders. Category t4fs13.</remarks>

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
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.Temp;

const
  IdW1 = 'W1 -Keep drops library-copy.sqlite, keeps the rest';
  IdW2 = 'W2 plain Remove-WorkDir removes the dir';
  IdW3 = 'W3 sweep removes the dead runner pid dir (count 1), not another pid';
  IdW4 = 'W4 real runner ran (PASS or SKIP) and left no new library-copy.sqlite';
  FakePidBase = 2000000000;  // dl:ok unreadable-literal@0005 -- REVIEWED 2026-12-09 DTEST4F: fake PID base value mirrors the runner constant
  FakePidSpan = 99999;

procedure NewPlanted(const pPath: string);
begin
  TDirectory.CreateDirectory(pPath);
  TFile.WriteAllText(TPath.Combine(pPath, 'library-copy.sqlite'), 'x');
  TFile.WriteAllText(TPath.Combine(pPath, 'notes.txt'), 'n');
end;

{ Runs a pwsh child that dot-sources the lib then runs pBody. }
function PsRun(const pWork, pName, pBody: string): TDLProcResult;
begin
  var Script: string:= TPath.Combine(pWork, pName);
  TFile.WriteAllText(Script, '. ''' + TDLPaths.Repo('tests\autotest\lib\WorkDirCleanup.ps1') + ''''#13#10 + pBody + #13#10, TEncoding.ASCII);
  Result:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', Script], pWork);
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

procedure TDLT4fs13V1523WorkdirCleanupTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs13-wdc');
  try
    var Base: string:= Fx.P('base');
    var Fake: Integer:= FakePidBase + Random(FakePidSpan);
    var K: string:= TPath.Combine(Base, 'keep');
    NewPlanted(K);
    PsRun(Fx.Work, 'w1.ps1', 'Remove-WorkDir ''' + K + ''' -Keep');
    FRec.Add(IdW1, (not TFile.Exists(TPath.Combine(K, 'library-copy.sqlite'))) and TFile.Exists(TPath.Combine(K, 'notes.txt')));
    var D: string:= TPath.Combine(Base, 'del');
    NewPlanted(D);
    PsRun(Fx.Work, 'w2.ps1', 'Remove-WorkDir ''' + D + '''');
    FRec.Add(IdW2, not TDirectory.Exists(D));
    var Mine: string:= TPath.Combine(Base, 'drag-lint-cyclefix-x-' + IntToStr(Fake));
    var Other: string:= TPath.Combine(Base, 'drag-lint-cyclefix-x-' + IntToStr(Fake + 1));
    NewPlanted(Mine);
    NewPlanted(Other);
    var R3: TDLProcResult:= PsRun(Fx.Work, 'w3.ps1', '$n = Remove-RunnerTempDirs -ProcId ' + IntToStr(Fake) + ' -Roots @(''' + Base + ''')'#13#10'Write-Output ("n=" + $n)');
    var M: TMatch:= TRegEx.Match(R3.StdOut, 'n=(\d+)');
    var N: Integer:= (if M.Success then StrToInt(M.Groups[1].Value) else -1);
    FRec.Add(IdW3, (N = 1) and (not TDirectory.Exists(Mine)) and TDirectory.Exists(Other), 'n=' + IntToStr(N));

    var Before: TArray<string>:= LibCopies;
    var Scratch4: string:= TPath.Combine(TPath.Combine(TDLTemp.Run.Root, 'tmp'), 'drag-lint-w4-pack-' + IntToStr(Fake));
    var R4: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', TDLPaths.Repo('tests\autotest\run_pack_vcruntime_guard.ps1'), '-Scratch', Scratch4], Fx.Work);
    var After: TArray<string>:= LibCopies;
    var NewOnes: string:= '';
    for var A: string in After do
      if not Contains(Before, A) then
        NewOnes:= NewOnes + A + ';';
    FRec.Add(IdW4, (R4.ExitCode = 0) and (NewOnes = '') and (not TDirectory.Exists(Scratch4)), 'exit=' + IntToStr(R4.ExitCode) + ' new=' + NewOnes + ' scratch=' + BoolToStr(TDirectory.Exists(Scratch4), True));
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
  TC4Registry.Add('T1S13WorkdirCleanupCheck', [IdW1, IdW2, IdW3, IdW4]);
  TDUnitX.RegisterTestFixture(TDLT4fs13V1523WorkdirCleanupTest);

end.
