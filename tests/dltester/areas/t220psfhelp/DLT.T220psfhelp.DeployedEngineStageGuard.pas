unit DLT.T220psfhelp.DeployedEngineStageGuard;

/// <summary>Twin of run_deployed_engine_stage_guard.ps1 (GD, wave 148, 1.39 #9): Initialize-DeployedEngineStage
/// (tests\autotest\lib\EngineCompanions.ps1, called by prepare_battery.ps1) makes a worktree battery runnable.</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1. Scratch trees only; the real third_party is never touched. The helper runs in a
/// pwsh child per call (owner ruling 2026-12-21, PWSH-SPAWN-ALLOWED.txt); the twin builds the trees, reads the returned
/// boolean and compares the staged bytes. Category t220psfhelp.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_deployed_engine_stage_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t220psfhelp')]
  TDLT220psfhelpDeployedEngineStageGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole guard once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure DeployedStageCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T220psfhelp.Common;

const
  ID_A = 'A staged exe + dll + castlib + rules';
  ID_B = 'B CONTROL: an existing deployed exe is left alone';
  ID_C = 'C CONTROL: no build, nothing staged';
  ID_E = 'E worktree: a staged exe that differs from the build is replaced by the build, even when it is NEWER';
  ID_F = 'F CONTROL: worktree with the build already staged -> nothing restaged';
  ID_G1 = 'G1 the build folder''s drag-lint.json is NOT staged';
  ID_G2 = 'G2 worktree restage: exe replaced, dll-win64 manifest bytes unchanged';
  ID_D = 'D prepare_battery.ps1 calls the stage';

procedure Put(const pPath, pText: string);
begin
  TDirectory.CreateDirectory(ExtractFilePath(pPath));
  TFile.WriteAllText(pPath, pText, TEncoding.ASCII);
end;

function Txt(const pPath: string): string;
begin
  if TFile.Exists(pPath) then Result:= TFile.ReadAllText(pPath, TEncoding.ASCII) else Result:= '<none>';
end;

function NewTree(const pRoot, pName: string; pBuilt, pDeployed: Boolean): string;
begin
  Result:= TPath.Combine(pRoot, pName);
  if pBuilt then
  begin
    var D: string:= TPath.Combine(Result, 'src\cli\Win64\Debug');
    Put(TPath.Combine(D, 'drag-lint.exe'), 'built');
    Put(TPath.Combine(D, 'sqlite3.dll'), 'dll');
    Put(TPath.Combine(D, 'casts.castlib'), 'cast');
    Put(TPath.Combine(D, 'rules\a.scm'), 'r');
  end;
  if pDeployed then Put(TPath.Combine(Result, 'third_party\dll-win64\drag-lint.exe'), 'deployed');
end;

function Stage(const pLib, pRepo: string; out pRet: string): Boolean;
begin
  var R: TDLProcResult:= PsfRunCommand('. ' + PsfQ(pLib) + '; $rc = Initialize-DeployedEngineStage -Repo ' + PsfQ(pRepo) + '; "RET=$rc"');
  pRet:= R.Both;
  Result:= R.Both.Contains('RET=True');
end;

procedure TDLT220psfhelpDeployedEngineStageGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('psfdepstage');
  try
    var Lib: string:= TDLPaths.Repo('tests\autotest\lib\EngineCompanions.ps1');
    var Ret: string;
    var Root: string:= Fx.Work;
    var Dd: string;

    var A: string:= NewTree(Root, 'a', True, False);
    var Ra: Boolean:= Stage(Lib, A, Ret);
    Dd:= TPath.Combine(A, 'third_party\dll-win64');
    FRec.Add(ID_A, Ra and (Txt(TPath.Combine(Dd, 'drag-lint.exe')) = 'built') and TFile.Exists(TPath.Combine(Dd, 'sqlite3.dll'))
      and TFile.Exists(TPath.Combine(Dd, 'casts.castlib')) and TFile.Exists(TPath.Combine(Dd, 'rules\a.scm')), Ret);

    var B: string:= NewTree(Root, 'b', True, True);
    var Rb: Boolean:= Stage(Lib, B, Ret);
    FRec.Add(ID_B, (not Rb) and (Txt(TPath.Combine(B, 'third_party\dll-win64\drag-lint.exe')) = 'deployed')
      and not TFile.Exists(TPath.Combine(B, 'third_party\dll-win64\sqlite3.dll')), Ret);

    var C: string:= NewTree(Root, 'c', False, False);
    var Rc: Boolean:= Stage(Lib, C, Ret);
    FRec.Add(ID_C, (not Rc) and not TDirectory.Exists(TPath.Combine(C, 'third_party\dll-win64')), Ret);

    { E (v159 BATT): a WORKTREE (.git is a file) whose dll-win64 holds a DIFFERENT exe that is NEWER than this tree's build. }
    var E: string:= NewTree(Root, 'e', True, True);
    Put(TPath.Combine(E, '.git'), 'gitdir: C:/nowhere/.git/worktrees/e');
    TFile.SetLastWriteTimeUtc(TPath.Combine(E, 'src\cli\Win64\Debug\drag-lint.exe'), IncHour(TTimeZone.Local.ToUniversalTime(Now), -2));
    TFile.SetLastWriteTimeUtc(TPath.Combine(E, 'third_party\dll-win64\drag-lint.exe'), IncHour(TTimeZone.Local.ToUniversalTime(Now), -1));
    var Re: Boolean:= Stage(Lib, E, Ret);
    FRec.Add(ID_E, Re and (Txt(TPath.Combine(E, 'third_party\dll-win64\drag-lint.exe')) = 'built'), '(returned ' + Ret + ')');
    var Re2: Boolean:= Stage(Lib, E, Ret);
    FRec.Add(ID_F, not Re2, '(returned ' + Ret + ')');

    var G: string:= NewTree(Root, 'g', True, False);
    Put(TPath.Combine(G, 'src\cli\Win64\Debug\drag-lint.json'), '{"indexes":{"outDir":"C:\\Projects\\.drag-lint"}}');
    var Rg: Boolean:= Stage(Lib, G, Ret);
    var Dg: string:= TPath.Combine(G, 'third_party\dll-win64');
    FRec.Add(ID_G1, Rg and TFile.Exists(TPath.Combine(Dg, 'drag-lint.exe')) and not TFile.Exists(TPath.Combine(Dg, 'drag-lint.json')), '(returned ' + Ret + ')');

    var H: string:= NewTree(Root, 'h', True, True);
    Put(TPath.Combine(H, '.git'), 'gitdir: C:/nowhere/.git/worktrees/h');
    Put(TPath.Combine(H, 'src\cli\Win64\Debug\drag-lint.json'), '{"lane":"build"}');
    Put(TPath.Combine(H, 'third_party\dll-win64\drag-lint.json'), '{"tracked":"yes"}');
    var Rh: Boolean:= Stage(Lib, H, Ret);
    FRec.Add(ID_G2, Rh and (Txt(TPath.Combine(H, 'third_party\dll-win64\drag-lint.exe')) = 'built')
      and (Txt(TPath.Combine(H, 'third_party\dll-win64\drag-lint.json')) = '{"tracked":"yes"}'), '(returned ' + Ret + ')');
  finally
    Fx.Free;
  end;
  FRec.Add(ID_D, Txt(TDLPaths.Repo('tests\autotest\prepare_battery.ps1')).Contains('Initialize-DeployedEngineStage'),
    'prepare_battery.ps1 does not call Initialize-DeployedEngineStage');
end;

procedure TDLT220psfhelpDeployedEngineStageGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT220psfhelpDeployedEngineStageGuardTest.DeployedStageCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('DeployedStageCheck', [ID_A, ID_B, ID_C, ID_E, ID_F, ID_G1, ID_G2, ID_D]);
  TDUnitX.RegisterTestFixture(TDLT220psfhelpDeployedEngineStageGuardTest);

end.
