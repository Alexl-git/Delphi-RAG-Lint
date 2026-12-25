unit DLT.Area.Ps2606b;  // dl:ok unit-used-by-no-unit@3d1f -- REVIEWED 2026-12-24 SELFLZ26: area manifest, listed by the tester program only

/// <summary>Area manifest "ps2606b": DLTester twins of run_generated_output_current_guard.ps1 and (its control arm) run_guard_cwd_hygiene.ps1 (PS26-06B, 2.6). Twinned list: TWINNED.txt in this folder; label maps: PARITY.tsv and RED.tsv.</summary>
/// <remarks>Check-for-check twins: every assertion label the runners print (tests\dltester\parity\labels) is mapped by PARITY.tsv to a twin test and each twin has a RED row. The generated-output twin reads the tree and writes only a scratch folder; no twin touches a real database.</remarks>

interface

implementation

uses
  DLT.Ps2606b.GeneratedOutputCurrent,
  DLT.Ps2606b.GuardCwdHygiene;

end.
