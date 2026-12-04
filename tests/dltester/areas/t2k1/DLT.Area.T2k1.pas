unit DLT.Area.T2k1;  // dl:ok unit-used-by-no-unit@be59 -- REVIEWED 2026-12-03 DTEST2k: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t2k1": DLTester twins of PowerShell runners (DTEST2k, 1.66: run_v156_FIX2A .. run_v156_G24R). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T2k1.Ask,
  DLT.T2k1.Flow,
  DLT.T2k1.Fp;

end.