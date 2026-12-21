unit DLT.Area.V220d03;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 v220 D03: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v220d03": the Excel data module dl-data-excel (SPEC-PIPEMOD 8.4): the driver over the reader
/// core, in process through the PIPEMOD conformance suite and the standalone CLI.</summary>
/// <remarks>Owner: lane D03 (2.2). Needs tests\pipemod and src\tools\data-modules\excel on the tester's search path
/// (build_dltester.ps1, D02) and one line in DLTester1.dpr.</remarks>

interface

implementation

uses
  DLT.V220d03.ExcelModule;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 v220 D03: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
