unit DLT.Area.T2d3;  // dl:ok unit-used-by-no-unit@1907 -- REVIEWED 2026-12-04 DLINT: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t2d3": DLTester twins of PowerShell runners (DTEST2d-C, convert_* / cycle_* / cyclefix_*). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T2d3.CyclefixDryrun,  // dl:ok unused-unit-in-uses@5519 -- REVIEWED 2026-12-03 DTEST2d: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2d3.CyclefixEdgeSelection,  // dl:ok unused-unit-in-uses@b273 -- REVIEWED 2026-12-03 DTEST2d: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2d3.CyclefixFixitText,  // dl:ok unused-unit-in-uses@e7e2 -- REVIEWED 2026-12-03 DTEST2d: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2d3.CycleExamplesFresh,  // dl:ok unused-unit-in-uses@da9d -- REVIEWED 2026-12-03 DTEST2d: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2d3.CyclePlanSplitIdentity,  // dl:ok unused-unit-in-uses@adf8 -- REVIEWED 2026-12-03 DTEST2d: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2d3.ConvertScaffoldAssignability,  // dl:ok unused-unit-in-uses@ed77 -- REVIEWED 2026-12-03 DTEST2d: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2d3.ConvertRules,  // dl:ok unused-unit-in-uses@3053 -- REVIEWED 2026-12-03 DTEST2d: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2d3.ConvertCastRealized;  // dl:ok unused-unit-in-uses@c8d9 -- REVIEWED 2026-12-03 DTEST2d: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
