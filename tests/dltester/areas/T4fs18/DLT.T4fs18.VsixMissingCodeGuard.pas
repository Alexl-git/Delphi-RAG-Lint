unit DLT.T4fs18.VsixMissingCodeGuard;

/// <summary>Twin of run_install_vsix_missing_code_guard.ps1: build\install-vsix-all-profiles.ps1 must FAIL LOUD (exit 1 and a message naming the command, no "SKIP") when the `code` CLI is not on PATH, and a stub CodeCmd that exits 0 makes the same script exit 0 (positive control).</summary>
/// <remarks>Twin of run_install_vsix_missing_code_guard.ps1. 3 checks, 1:1 with the runner. The subject is the PowerShell product script build\install-vsix-all-profiles.ps1 (outside tests\, listed in PWSH-ALLOW.tsv); it runs in a powershell.exe child through TDLProcess with a hard timeout against a scratch user dir and a fake vsix. Category T4fs18.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_install_vsix_missing_code_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs18')]
  TDLT4fs18VsixMissingCodeGuardTest = class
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
    procedure T1S18VsixMissingCodeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process;

procedure TDLT4fs18VsixMissingCodeGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs18-vsixguard');
  try
    var Ps: string:= FileSearch('powershell.exe', GetEnvironmentVariable('PATH'));
    var Script: string:= TDLPaths.Repo('build\install-vsix-all-profiles.ps1');
    TDirectory.CreateDirectory(Fx.P('User'));
    var Vsix: string:= Fx.P('fake.vsix');
    TFile.WriteAllText(Vsix, 'x', TEncoding.ASCII);

    var R: TDLProcResult:= TDLProcess.Run(Ps, ['-NoProfile', '-File', Script, '-Vsix', Vsix, '-UserDir', Fx.P('User'), '-CodeCmd', 'no-such-code-cmd-xyz'], Fx.Work);
    FRec.Add('missing code -> exit 1', R.ExitCode = 1, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add('message names the command',
      TRegEx.IsMatch(R.Both, 'no-such-code-cmd-xyz', [roIgnoreCase]) and not TRegEx.IsMatch(R.Both, 'SKIP', [roIgnoreCase]), R.Both.Trim);

    var Stub: string:= Fx.P('stubcode.cmd');
    TFile.WriteAllText(Stub, '@exit /b 0'#13#10, TEncoding.ASCII);
    R:= TDLProcess.Run(Ps, ['-NoProfile', '-File', Script, '-Vsix', Vsix, '-UserDir', Fx.P('User'), '-CodeCmd', Stub], Fx.Work);
    FRec.Add('positive control: working code -> exit 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs18VsixMissingCodeGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs18VsixMissingCodeGuardTest.T1S18VsixMissingCodeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S18VsixMissingCodeCheck', ['missing code -> exit 1', 'message names the command', 'positive control: working code -> exit 0']);
  TDUnitX.RegisterTestFixture(TDLT4fs18VsixMissingCodeGuardTest);
end.
