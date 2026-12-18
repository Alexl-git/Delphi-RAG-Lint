unit DLT.Area.T170p;  // dl:ok unit-used-by-no-unit@2045 -- REVIEWED 2026-12-18 TESTCONVP: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "T170p": DLTester twins of PowerShell runners retired in 1.70 (TESTCONVP: run_v167_IGNORE_UTF8, run_v167_decide, run_overview, run_v156_CHB1, run_v1511_ENC_bom_invalid_byte, run_reconcile_project_or_library). Twinned list: TWINNED.txt in this folder.</summary>

interface

implementation

uses
  DLT.T170p.IgnoreUtf8,
  DLT.T170p.Decide167,
  DLT.T170p.Overview,
  DLT.T170p.Chb1,
  DLT.T170p.EncBomInvalidByte,
  DLT.T170p.ReconcileOwnLib;

end.
