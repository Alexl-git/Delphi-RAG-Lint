unit DLT.T2n1.IntStageResumeGuard;

/// <summary>Twin of run_v158_INT_stage_resume_guard.ps1: build\stage-engine.ps1 resumes the engine hold it wrote, on the recovery path only (a static text check of the script).</summary>
/// <remarks>Same expectations as the runner: the real script passes, the same check on a mutant text (the resume call renamed away) must FAIL (positive control). Category t2n1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_v158_INT_stage_resume_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t2n1')]
  TDLT2n1IntStageResumeGuardTest = class
  public
    /// <summary>stage-engine.ps1 calls Resume-EngineHold on the recovery path only and ide-release --resume exists.</summary>
    [Test] procedure ResumeOnRecoveryPathOnly;
    /// <summary>The same check on a mutant without the call must fail, so the check can fail.</summary>
    [Test] procedure PositiveControlMutantFails;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

const
  CallName = 'Resume-EngineHold';

/// <summary>The runner's Test-Resume on a script text.</summary>
function ResumeOk(const pText: string): Boolean;
begin
  var Ordinary: TMatch:= TRegEx.Match(pText, 'if \(Try-Copy\) \{[^}]*\}');
  var Recovery: TMatch:= TRegEx.Match(pText, 'staged after recovery[\s\S]{0,200}?exit 0');
  Result:= TRegEx.IsMatch(pText, 'ide-release --resume', [roIgnoreCase]) and Recovery.Success
    and TRegEx.IsMatch(Recovery.Value, CallName, [roIgnoreCase]) and Ordinary.Success
    and not TRegEx.IsMatch(Ordinary.Value, CallName, [roIgnoreCase]);
end;

procedure TDLT2n1IntStageResumeGuardTest.ResumeOnRecoveryPathOnly;
begin
  Assert.IsTrue(ResumeOk(TFile.ReadAllText(TDLPaths.Repo('build\stage-engine.ps1'))), 'stage-engine does not resume the hold on the recovery path only');
end;

procedure TDLT2n1IntStageResumeGuardTest.PositiveControlMutantFails;
begin
  var Mutant: string:= TFile.ReadAllText(TDLPaths.Repo('build\stage-engine.ps1')).Replace(CallName, 'Noop-EngineHold');
  Assert.IsFalse(ResumeOk(Mutant), 'positive control: the mutant passed');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2n1IntStageResumeGuardTest);

end.
