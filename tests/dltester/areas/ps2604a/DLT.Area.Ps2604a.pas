unit DLT.Area.Ps2604a;  // dl:ok unit-used-by-no-unit@115a -- REVIEWED 2026-12-24 PS26-04A / INTPS26: an area manifest is linked by DLTester1.dpr only, by design; its uses clause registers the twins

/// <summary>Area manifest "ps2604a": DLTester twins of run_backlog_index_guard.ps1 and run_battery_jobs_guard.ps1 (PS26-04A, 2.6). Twinned list: TWINNED.txt in this folder; label maps: PARITY.tsv and RED.tsv.</summary>
/// <remarks>Check-for-check twins: every assertion label the runners print (tests\dltester\parity\labels) is mapped by PARITY.tsv to a twin test and each twin has a RED row. No twin runs drag-lint.exe, opens a database or writes into the tree under test.</remarks>

interface

implementation

uses
  DLT.Ps2604a.BacklogIndexGuard,
  DLT.Ps2604a.BatteryJobsGuard;

end.
