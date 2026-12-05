unit DLT.Area.T2m1;  // dl:ok unit-used-by-no-unit@2045 -- REVIEWED 2026-12-04 DTEST2m: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t2m1": DLTester twins of PowerShell runners (DTEST2m, 1.66: run_v156_MEMB .. run_v156_TSN). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T2m1.Memb,
  DLT.T2m1.Ooa1,
  DLT.T2m1.Ooa2,
  DLT.T2m1.Oob1,
  DLT.T2m1.Met1,
  DLT.T2m1.Nitsp,
  DLT.T2m1.Nitsx,
  DLT.T2m1.Oob2,
  DLT.T2m1.Ruless,
  DLT.T2m1.Qe2,
  DLT.T2m1.Rf1,
  DLT.T2m1.Rf2SwallowServiceHint,
  DLT.T2m1.Sbom1,
  DLT.T2m1.Taint1,
  DLT.T2m1.Taint2,
  DLT.T2m1.ThrR,
  DLT.T2m1.Tsn;

end.