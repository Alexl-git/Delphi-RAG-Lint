unit DLT.Area.V240fieldimptail24;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-22 v240 FIELDIMPTAIL24: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v240fieldimptail24": the tails of the field-import and Excel-write rows (standalone
/// import finishes its workbook, data modules shows the protocol rev, INT128 NUMERIC types).</summary>
/// <remarks>Owner: lane FIELDIMPTAIL24 (2.4). Needs src\tools\data-modules\excel on the tester's search path.</remarks>

interface

implementation

uses
  DLT.V240fieldimptail24.Tails;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-22 v240 FIELDIMPTAIL24: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
