unit DLT.Area.Pipemod;  // dl:ok unit-used-by-no-unit@5753 -- REVIEWED 2026-12-07 INT-MERGE2: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "pipemod": linking this unit registers every fixture of the area (each test unit registers
/// itself in its initialization).</summary>
/// <remarks>Owner: lane PIPEMOD-CONF (1.67). The area needs tests\pipemod and src\pipemod on the tester's search path
/// and one line in a DLTesterN.dpr (both INT: catalog-rows.txt of the lane).</remarks>

interface

implementation

uses
  DLT.Pipemod.ExportWhole,
  DLT.Pipemod.Conformance;  // dl:ok unused-unit-in-uses@02db -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
