unit DLT.Area.Ps2607b;  // dl:ok unit-used-by-no-unit@8895 -- REVIEWED 2026-12-24 SELFLZ26: area manifest, listed by the tester program only

/// <summary>Area manifest "ps2607b": DLTester twins of run_hover_callers_scope_guard.ps1 and run_pp_profile_in_guard.ps1 (PS26-07B, 2.6). Twinned list: TWINNED.txt in this folder; label maps: PARITY.tsv and RED.tsv.</summary>
/// <remarks>Check-for-check twins: every assertion label the runners print (tests\dltester\parity\labels) is mapped by PARITY.tsv to a twin test and each twin has a RED row. No twin touches a real database.</remarks>

interface

implementation

uses
  DLT.Ps2607b.HoverCallersScope,
  DLT.Ps2607b.PpProfileIn;

end.