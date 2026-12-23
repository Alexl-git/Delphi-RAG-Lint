unit DLT.Area.V240ps2405;  // dl:ok unit-used-by-no-unit@4125 -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-05: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v240ps2405": DLTester twins of run_v164_R1_repodfm.ps1 and run_v164_R2_repolookup.ps1 (PS24-05, 2.4). Twinned list: TWINNED.txt in this folder; label maps: PARITY.tsv and RED.tsv.</summary>
/// <remarks>Check-for-check twins: every assertion label of the runner (tests\dltester\parity\labels) is mapped by PARITY.tsv to a twin test and each twin has a RED row. No twin touches a real database; engine calls are spawned processes or the in-process CLI.</remarks>

interface

implementation

uses
  DLT.V240ps2405.V164R1Repodfm,
  DLT.V240ps2405.V164R2Repolookup;

end.
