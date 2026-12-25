unit DLT.Area.V220d02;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 v220 D02: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v220d02": the Excel reader core (SPEC-PIPEMOD 8.4) on the generated .xlsx fixtures.
/// </summary>
/// <remarks>Owner: lane D02 (2.2). Needs tests\pipemod and src\tools\data-modules\excel on the tester's search path
/// (DLBattery.exe build) and one line in DLTester1.dpr.</remarks>

interface

implementation

uses
  XlsxReaderTests;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 v220 D02: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.