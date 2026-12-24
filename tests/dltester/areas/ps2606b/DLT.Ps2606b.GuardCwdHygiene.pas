unit DLT.Ps2606b.GuardCwdHygiene;

/// <summary>Twin of the control arm of run_guard_cwd_hygiene.ps1 (150 H1 item 2): a guard must not leave files in its caller's cwd, and the check that finds them must be able to fail. The control writes a throwaway script that drops stray.txt into its cwd (a fresh empty folder), runs it there and requires the leftover scan to list stray.txt, so the scan cannot pass vacuously.</summary>
/// <remarks>PS26-06B reduces the runner to this one check (plan row 2.6): the runner's other checks ran two PowerShell guards (run_lintfix_compilegate.ps1, ergonomics\run_pipeline_tests.ps1) in an empty cwd and watched the repo root for lint-report-*.txt / "1"; both guards were retired in 2.1, so the script judged files that no longer existed. INTPS26 put those checks on the two Delphi twins, with the root watch, in DLT.Hyg.CwdStray (CwdHygieneSubjectsLeaveNoStray, RootWatchFlagsPlantedStrays). The -All sweep and its -Guards / -Jobs / -TimeoutSec / -Exe switches are not ported: they swept the PowerShell runners. The throwaway script is a .cmd (the runner's was a .ps1). Category ps2606b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_guard_cwd_hygiene.ps1 control-arm twin.</summary>
  [TestFixture]  // dl:ok middle-man@e777 -- REVIEWED 2026-12-23 PS26-06B: DUnitX fixture shape: the runner calls SetupFixture, TearDownFixture and the provider test by RTTI, the recorder holds the verdicts
  [Category('ps2606b')]
  TDLPs2606bGuardCwdHygieneTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the control script once and scans its cwd.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1GuardCwdHygieneCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  DLT.T2c4.Common,
  DLT.Process,
  DLT.WorkDir;

const
  ID_CONTROL = 'control: a script writing stray.txt to cwd is detected';
  CONTROL_LIMIT_MS = 60000;

/// <summary>The files below pCwd (recursive, hidden included), as paths relative to it.</summary>
/// <param name="pCwd">The folder the script ran in.</param>
/// <returns>The relative file names; empty when the folder is clean.</returns>
function Leftovers(const pCwd: string): TArray<string>;
begin
  Result:= nil;
  for var F: string in TDirectory.GetFiles(pCwd, '*', TSearchOption.soAllDirectories) do
    Result:= Result + [F.Substring(Length(pCwd) + 1)];
end;

procedure TDLPs2606bGuardCwdHygieneTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1GuardCwdHygieneCheck');
  var Tmp: string:= TDLWorkDir.New('ps2606b-cwd');
  try
    var Cwd: string:= TPath.Combine(Tmp, 'ctl_stray');
    TDirectory.CreateDirectory(Cwd);
    var Script: string:= TPath.Combine(Tmp, 'ctl_stray.cmd');
    TFile.WriteAllText(Script, '@echo x> stray.txt'#13#10, TEncoding.ASCII);
    TDLProcess.Run('cmd.exe', ['/c', Script], Cwd, CONTROL_LIMIT_MS);
    var Left: TArray<string>:= Leftovers(Cwd);
    var Found: Boolean:= False;
    for var L: string in Left do
      if SameText(L, 'stray.txt') then
        Found:= True;
    FRec.Add(ID_CONTROL, Found, string.Join(',', Left));
  finally
    TDLWorkDir.Drop(Tmp);
  end;
end;

procedure TDLPs2606bGuardCwdHygieneTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2606bGuardCwdHygieneTest.T1GuardCwdHygieneCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1GuardCwdHygieneCheck', [ID_CONTROL]);
  TDUnitX.RegisterTestFixture(TDLPs2606bGuardCwdHygieneTest);

end.
