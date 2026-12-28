unit DLT.Area.Hyg;  // dl:ok unit-used-by-no-unit@a8d3 -- REVIEWED 2026-12-03 DTEST-HYG: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "hyg": the DLTester temp-hygiene / results / progress self-tests
/// (DTEST-HYG, PLAN-dltester-temp-hygiene-and-progress) and the guard plants (hygplant).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.Hyg.Temp,  // dl:ok unused-unit-in-uses@acb6 -- REVIEWED 2026-12-03 DTEST-HYG: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Hyg.Results,  // dl:ok unused-unit-in-uses@dd08 -- REVIEWED 2026-12-03 DTEST-HYG: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Hyg.Progress,  // dl:ok unused-unit-in-uses@5c77 -- REVIEWED 2026-12-03 DTEST-HYG: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Hyg.StandDown,  // dl:ok unused-unit-in-uses@d8d7 -- REVIEWED 2026-12-04 TAILS166-D: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Hyg.Shards,  // dl:ok unused-unit-in-uses@8f8e -- REVIEWED 2026-12-06 INTFIX-167: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Hyg.CwdStray,  // dl:ok unused-unit-in-uses@c3d1 -- REVIEWED 2026-12-18 CWDGUARD: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Hyg.HostSweep,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 HOSTSWEEP: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Hyg.LineLength,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-26: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Hyg.Style,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-28 TESTS312: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Hyg.Plant;  // dl:ok unused-unit-in-uses@644b -- REVIEWED 2026-12-03 DTEST-HYG: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
