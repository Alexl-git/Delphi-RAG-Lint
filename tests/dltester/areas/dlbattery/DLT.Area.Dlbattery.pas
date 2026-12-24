unit DLT.Area.Dlbattery;  // dl:ok unit-used-by-no-unit@a8d3 -- REVIEWED 2026-12-24 PSINFRA26: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "dlbattery": the test driver DLBattery.exe (tests\dltester\battery).</summary>
/// <remarks>Its units DLB.* are linked into the tester and tested white-box; DLT.Dlbattery.Run starts the exe on a scratch tree.</remarks>

interface

implementation

uses
  DLT.Dlbattery.Units,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-24 PSINFRA26: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Dlbattery.Inputs,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-24 PSINFRA26: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Dlbattery.Harvest,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-24 PSINFRA26: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Dlbattery.Rules,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-24 PSINFRA26: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Dlbattery.Build,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-24 PSINFRA26: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Dlbattery.Run;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-24 PSINFRA26: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
