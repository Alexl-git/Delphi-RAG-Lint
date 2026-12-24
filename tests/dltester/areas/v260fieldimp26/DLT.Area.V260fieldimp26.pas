unit DLT.Area.V260fieldimp26;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 v260 FIELDIMP26: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v260fieldimp26": field import text sizes and generator report, Excel write conformance.</summary>
/// <remarks>Owner: lane FIELDIMP26 (2.6). Needs dl-data-fake.exe built (src\tools\data-modules\fake) and
/// src\tools\data-modules\excel + tests\pipemod on the tester's search path.</remarks>

interface

implementation

uses
  DLT.V260fieldimp26.TextSize,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 v260 FIELDIMP26: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V260fieldimp26.ExcelWrite;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 v260 FIELDIMP26: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
