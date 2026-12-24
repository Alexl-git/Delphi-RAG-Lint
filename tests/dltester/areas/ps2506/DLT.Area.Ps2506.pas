unit DLT.Area.Ps2506;  // dl:ok unit-used-by-no-unit@2506 -- REVIEWED 2026-12-23 PS25-06: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "ps2506": DLTester twins of two PowerShell runners (PS25-06, 2.5): run_v156_THRS_lock_sites and run_v162_perf3_libskip. Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>Both twins compile their harness with the gated dcc64 (DLT.T4e7.Common) into a scratch folder; the lock-sites twin also spawns the engine (DLTESTER_ENGINE_EXE). The runners are deleted; the old partial twin DLT.T3s1.Perf3Libskip is superseded by the full one here.</remarks>

interface

implementation

uses
  DLT.Ps2506.Perf3Libskip,
  DLT.Ps2506.ThrsLockSites;

end.