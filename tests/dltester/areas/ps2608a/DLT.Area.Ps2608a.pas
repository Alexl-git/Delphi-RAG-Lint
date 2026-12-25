unit DLT.Area.Ps2608a;  // dl:ok unit-used-by-no-unit@5188 -- REVIEWED 2026-12-24 SELFLZ26: area manifest, listed by the tester program only

/// <summary>Area manifest "ps2608a": DLTester twins of run_verify_index_guard.ps1 and run_pipemod_layout_guard.ps1 (PS26-08A, 2.6). Twinned list: TWINNED.txt in this folder; label maps: PARITY.tsv and RED.tsv.</summary>
/// <remarks>Check-for-check twins: every assertion label the runners print (tests\dltester\parity\labels) is mapped by PARITY.tsv to a twin test and each twin has a RED row. No twin touches a real database.</remarks>

interface

implementation

uses
  DLT.Ps2608a.VerifyIndex,
  DLT.Ps2608a.PipemodLayout;

end.
