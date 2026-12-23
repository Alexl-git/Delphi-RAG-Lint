unit DLT.Area.Ps2513;  // dl:ok unit-used-by-no-unit@cfca -- REVIEWED 2026-12-23 PS25-13: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "ps2513": the DLTester twin of run_lint_dependent_project_not_recompiled.ps1 plus the proof rows (PARITY / RED / TWINNED) of the four runners PS25-13 retired (the other three twins live in areas t3s1 and t4fs16 and t220psfhelp). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The twin spawns the engine under test and, through it, the Delphi 32-bit compiler (refresh-findings); a missing compiler fails the twin, it never skips.</remarks>

interface

implementation

uses
  DLT.Ps2513.LintDependentProject;

end.
