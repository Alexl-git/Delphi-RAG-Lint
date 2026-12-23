unit DLT.Area.V240xlsxw24;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-22 v240 XLSXW24: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v240xlsxw24": Excel write (spec 2026-12-22-field-import-excel-write-design.md section 6) --
/// the writer core, the write-new target and the excel driver's write caps.</summary>
/// <remarks>Owner: lane XLSXW24 (2.4). Needs src\tools\data-modules\excel on the tester's search path (D02) and two
/// lines in DLTester1.dpr.</remarks>

interface

implementation

uses
  DLT.V240xlsxw24.ExcelWrite;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-22 v240 XLSXW24: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.