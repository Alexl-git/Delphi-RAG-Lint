unit DLT.Area.T4gs3;  // dl:ok unit-used-by-no-unit@8ac7 -- REVIEWED 2026-12-07 INT-MERGE2: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4gs3": DLTester twins of PowerShell runners (DTEST4G slice 3, 1.68: run_docs_sync_guard and run_flag_verb_map, on a Delphi port of lib\DocsSurfaceHarvest.ps1 + lib\CliFlagVerbMap.ps1). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T4gs3.HarvestParity,
  DLT.T4gs3.RunFlagVerbMap,
  DLT.T4gs3.DocsSyncGuard;

end.
