unit DLT.Area.Ps2508;  // dl:ok unit-used-by-no-unit@7e07 -- REVIEWED 2026-12-23 PS25-08: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "ps2508": DLTester twins of four PowerShell runners (run_v166_DTEST_HYG_progress, run_v166_DTEST_HYG_results, run_v166_DTEST_HYG_temp_growth, run_v166_TAILS_runner_default_exe) plus their proof rows (PARITY / RED / TWINNED). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The three HYG twins run this very exe as a sandboxed child (DLT.Ps2508.Sandbox) over the hyg categories, never over ps2508 itself; the TAILS twin runs the PowerShell helper RunnerDefaultExe.ps1 in a pwsh child (PWSH-SPAWN-ALLOWED.txt).</remarks>

interface

implementation

uses
  DLT.Ps2508.HygProgress,
  DLT.Ps2508.HygResults,
  DLT.Ps2508.HygTempGrowth,
  DLT.Ps2508.TailsDefaultExe;

end.
