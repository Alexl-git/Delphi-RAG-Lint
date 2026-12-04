unit DLT.Area.T2d2;  // dl:ok unit-used-by-no-unit@f00c -- REVIEWED 2026-12-04 DLINT: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t2d2": DLTester twins of PowerShell runners (DTEST2d-FINISH). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T2d2.Coverage,  // dl:ok unused-unit-in-uses@8bf8 -- REVIEWED 2026-12-03 DTEST2d: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2d2.CyclefixPpRegionsIdentity;  // dl:ok unused-unit-in-uses@6c38 -- REVIEWED 2026-12-03 DTEST2d: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
