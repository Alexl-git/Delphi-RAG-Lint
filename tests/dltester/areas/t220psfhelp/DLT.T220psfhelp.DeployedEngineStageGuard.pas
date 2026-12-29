unit DLT.T220psfhelp.DeployedEngineStageGuard;

/// <summary>Preparing a worktree: the engine this tree built is staged into its own third_party\dll-win64 when that holds none, or other bytes; the engine of a main checkout is never touched, no drag-lint.json travels, and the staged engine cannot find the projects of the tracked manifest.</summary>
/// <remarks>From run_deployed_engine_stage_guard.ps1 (GD, wave 148). Scratch trees only; TDLBEngine.StageDeployed runs in this process. Category t220psfhelp.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The engine copy of a worktree.</summary>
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
  DLT.Paths,
  DLT.Process,
  DLB.Engine;

const
  ID_A = 'A staged exe + dll + castlib + rules + yadf2';
  ID_B = 'B CONTROL: an existing deployed exe is left alone';
  ID_C = 'C CONTROL: no build, nothing staged';
  ID_E = 'E worktree: a staged exe that differs from the build is replaced by the build, even when it is NEWER';
  ID_F = 'F CONTROL: worktree with the build already staged -> nothing restaged';
  ID_G1 = 'G1 the build folder''s drag-lint.json is NOT staged';
  ID_G2 = 'G2 worktree restage: exe replaced, the tracked manifest kept aside byte for byte';
  ID_D = 'H --keep-deployed-exe: a different engine in a worktree stays';
  ID_S = 'I worktree: a build stamp written later is staged beside the same exe';
  ID_J1 = 'J1 a staged engine asked for a project of the tracked manifest does not find it';
  ID_J2 = 'J2 CONTROL: with the tracked manifest the same engine finds it';
  ID_J3 = 'J3 preparing again keeps the tracked text';
  ID_J4 = 'J4 CONTROL: the manifest of a main checkout stays as it is';

procedure Put(const pPath, pText: string);
begin
  TDirectory.CreateDirectory(ExtractFilePath(pPath));
  TFile.WriteAllText(pPath, pText, TEncoding.ASCII);
end;

function Txt(const pPath: string): string;
begin
  Result:= if TFile.Exists(pPath) then TFile.ReadAllText(pPath, TEncoding.ASCII) else '<none>';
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
    Put(TPath.Combine(D, 'yadf2\YADF2.exe'), 'formatter');
  end;
  if pDeployed then Put(TPath.Combine(Result, 'third_party\dll-win64\drag-lint.exe'), 'deployed');
end;

procedure TDLT220psfhelpDeployedEngineStageGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('psfdepstage');
  try
    var Root: string:= Fx.Work;
    var Dd: string;

    var A: string:= NewTree(Root, 'a', True, False);
    var Ra: Boolean:= TDLBEngine.StageDeployed(A, False);
    Dd:= TPath.Combine(A, 'third_party\dll-win64');
    FRec.Add(ID_A, Ra and (Txt(TPath.Combine(Dd, 'drag-lint.exe')) = 'built') and TFile.Exists(TPath.Combine(Dd, 'sqlite3.dll'))
      and TFile.Exists(TPath.Combine(Dd, 'casts.castlib')) and TFile.Exists(TPath.Combine(Dd, 'rules\a.scm')) and (Txt(TPath.Combine(Dd, 'yadf2\YADF2.exe')) = 'formatter'));

    var B: string:= NewTree(Root, 'b', True, True);
    var Rb: Boolean:= TDLBEngine.StageDeployed(B, False);
    FRec.Add(ID_B, (not Rb) and (Txt(TPath.Combine(B, 'third_party\dll-win64\drag-lint.exe')) = 'deployed')
      and not TFile.Exists(TPath.Combine(B, 'third_party\dll-win64\sqlite3.dll')));

    var C: string:= NewTree(Root, 'c', False, False);
    var Rc: Boolean:= TDLBEngine.StageDeployed(C, False);
    FRec.Add(ID_C, (not Rc) and not TDirectory.Exists(TPath.Combine(C, 'third_party\dll-win64')));

    { E (v159 BATT): a WORKTREE (.git is a file) whose dll-win64 holds a DIFFERENT exe that is NEWER than this tree's build. }
    var E: string:= NewTree(Root, 'e', True, True);
    Put(TPath.Combine(E, '.git'), 'gitdir: C:/nowhere/.git/worktrees/e');
    TFile.SetLastWriteTimeUtc(TPath.Combine(E, 'src\cli\Win64\Debug\drag-lint.exe'), IncHour(TTimeZone.Local.ToUniversalTime(Now), -2));
    TFile.SetLastWriteTimeUtc(TPath.Combine(E, 'third_party\dll-win64\drag-lint.exe'), IncHour(TTimeZone.Local.ToUniversalTime(Now), -1));
    var Re: Boolean:= TDLBEngine.StageDeployed(E, False);
    FRec.Add(ID_E, Re and (Txt(TPath.Combine(E, 'third_party\dll-win64\drag-lint.exe')) = 'built'));
    var Re2: Boolean:= TDLBEngine.StageDeployed(E, False);
    FRec.Add(ID_F, not Re2);
    Put(TPath.Combine(E, 'src\cli\Win64\Debug\drag-lint.exe.sources'), 'stamp');
    var Staged: Boolean:= TDLBEngine.StageDeployed(E, False);
    var Again: Boolean:= TDLBEngine.StageDeployed(E, False);
    FRec.Add(ID_S, Staged and not Again and SameStr(Txt(TPath.Combine(E, 'third_party\dll-win64\drag-lint.exe.sources')), 'stamp'));

    var G: string:= NewTree(Root, 'g', True, False);
    Put(TPath.Combine(G, 'src\cli\Win64\Debug\drag-lint.json'), '{"indexes":{"outDir":"C:\\Projects\\.drag-lint"}}');
    var Rg: Boolean:= TDLBEngine.StageDeployed(G, False);
    var Dg: string:= TPath.Combine(G, 'third_party\dll-win64');
    FRec.Add(ID_G1, Rg and TFile.Exists(TPath.Combine(Dg, 'drag-lint.exe')) and not TFile.Exists(TPath.Combine(Dg, 'drag-lint.json')));

    var H: string:= NewTree(Root, 'h', True, True);
    Put(TPath.Combine(H, '.git'), 'gitdir: C:/nowhere/.git/worktrees/h');
    Put(TPath.Combine(H, 'src\cli\Win64\Debug\drag-lint.json'), '{"lane":"build"}');
    Put(TPath.Combine(H, 'third_party\dll-win64\drag-lint.json'), '{"tracked":"yes"}');
    var Rh: Boolean:= TDLBEngine.StageDeployed(H, False);
    FRec.Add(ID_G2, Rh and (Txt(TPath.Combine(H, 'third_party\dll-win64\drag-lint.exe')) = 'built')
      and (Txt(TPath.Combine(H, 'third_party\dll-win64\drag-lint.json.tracked')) = '{"tracked":"yes"}'));

    var K: string:= NewTree(Root, 'k', True, True);
    Put(TPath.Combine(K, '.git'), 'gitdir: C:/nowhere/.git/worktrees/k');
    FRec.Add(ID_D, not TDLBEngine.StageDeployed(K, True) and (Txt(TPath.Combine(K, 'third_party\dll-win64\drag-lint.exe')) = 'deployed'));

    { J: a real engine in a worktree whose tracked manifest names a project outside of it, as the committed one names the main checkout. }
    var Other: string:= TPath.Combine(Root, 'other\App.dpr');
    Put(Other, 'program App;'#13#10'begin'#13#10'end.'#13#10);
    var Named: string:= '{"indexes":{"outDir":"' + Root.Replace('\', '\\') + '\\dbs","sections":[{"name":"Other","include":["' + Other.Replace('\', '\\') + '"]}]}}';
    var J: string:= TPath.Combine(Root, 'j');
    Put(TPath.Combine(J, '.git'), 'gitdir: C:/nowhere/.git/worktrees/j');
    Put(TPath.Combine(J, 'third_party\dll-win64\drag-lint.json'), Named);
    var Engine: string:= TDLPaths.EngineExe;
    var Built: string:= TPath.Combine(J, 'src\cli\Win64\Debug');
    TDirectory.CreateDirectory(Built);
    for var F: string in TDirectory.GetFiles(ExtractFileDir(Engine), '*.dll') do
      TFile.Copy(F, TPath.Combine(Built, ExtractFileName(F)));
    TFile.Copy(Engine, TPath.Combine(Built, 'drag-lint.exe'));
    TDLBEngine.StageDeployed(J, False);
    var Dj: string:= TPath.Combine(J, 'third_party\dll-win64');
    var Kept: string:= TPath.Combine(Dj, 'drag-lint.json.tracked');
    var Plain: TDLProcResult:= TDLProcess.Run(TPath.Combine(Dj, 'drag-lint.exe'), ['resolve-dbs', '--project', Other], Root);
    { 2.8: the refusal names the command that would build App.sqlite, so the name alone is no proof }
    FRec.Add(ID_J1, (Plain.ExitCode <> 0) and Plain.Both.Contains('no manifest section includes') and not Plain.StdOut.Contains('App.sqlite'), Plain.Both);
    var Control: TDLProcResult:= TDLProcess.Run(TPath.Combine(Dj, 'drag-lint.exe'), ['resolve-dbs', '--config', Kept, '--project', Other], Root);
    FRec.Add(ID_J2, (Control.ExitCode = 0) and Control.Both.Contains('App.sqlite'), Control.Both);
    TDLBEngine.StageDeployed(J, False);
    FRec.Add(ID_J3, Txt(Kept) = Named);

    var M: string:= NewTree(Root, 'm', True, True);
    TDirectory.CreateDirectory(TPath.Combine(M, '.git'));
    Put(TPath.Combine(M, 'third_party\dll-win64\drag-lint.json'), Named);
    TDLBEngine.StageDeployed(M, False);
    FRec.Add(ID_J4, (Txt(TPath.Combine(M, 'third_party\dll-win64\drag-lint.json')) = Named)
      and not TFile.Exists(TPath.Combine(M, 'third_party\dll-win64\drag-lint.json.tracked')));
  finally
    Fx.Free;
  end;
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
  TC4Registry.Add('DeployedStageCheck', [ID_A, ID_B, ID_C, ID_E, ID_F, ID_G1, ID_G2, ID_D, ID_S, ID_J1, ID_J2, ID_J3, ID_J4]);
  TDUnitX.RegisterTestFixture(TDLT220psfhelpDeployedEngineStageGuardTest);

end.
