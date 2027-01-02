unit DLT.Area.Dlbattery;  // dl:ok unit-used-by-no-unit@71c4 -- REVIEWED 2026-12-24 PSINFRA26: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "dlbattery": the test driver DLBattery.exe (tests\dltester\battery).</summary>
/// <remarks>Its units DLB.* are linked into the tester and tested white-box; DLT.Dlbattery.Run starts the exe on a scratch tree.</remarks>

interface

implementation

uses
  DLT.Dlbattery.Checks,
  DLT.Dlbattery.Units,
  DLT.Dlbattery.Inputs,
  DLT.Dlbattery.ELog,
  DLT.Dlbattery.Harvest,
  DLT.Dlbattery.MachineData,
  DLT.Dlbattery.Rules,
  DLT.Dlbattery.Stop,
  DLT.Dlbattery.Reds,
  DLT.Dlbattery.Build,
  DLT.Dlbattery.Parts,
  DLT.Dlbattery.Prepare,
  DLT.Dlbattery.WorkFolders,
  DLT.Dlbattery.Run;

end.
