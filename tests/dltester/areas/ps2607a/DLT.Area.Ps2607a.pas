unit DLT.Area.Ps2607a;  // dl:ok unit-used-by-no-unit@081c -- REVIEWED 2026-12-24 SELFLZ26: area manifest, listed by the tester program only

/// <summary>Area manifest "ps2607a": DLTester twins of run_hermetic_engine_guard.ps1 and run_markerless_dproj_platform_guard.ps1 (PS26-07A, 2.6). Twinned list: TWINNED.txt in this folder; label maps: PARITY.tsv and RED.tsv.</summary>
/// <remarks>Check-for-check twins: every assertion label the runners print (tests\dltester\parity\labels) is mapped by PARITY.tsv to a twin test and each twin has a RED row. No twin touches a real database.</remarks>

interface

implementation

uses
  DLT.Ps2607a.HermeticEngineGuard,
  DLT.Ps2607a.MarkerlessDprojPlatform;

end.