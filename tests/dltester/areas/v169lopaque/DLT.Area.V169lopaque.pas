unit DLT.Area.V169lopaque;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-13 L-OPAQUE-REST: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v169lopaque": tests of the 1.69 lane L-OPAQUE-REST (parenless project-function
/// initialisers and nested-routine calls of the 1.69 re-parse block).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V169lopaque.DataFlow,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-13 L-OPAQUE-REST: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169lopaque.Rest;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-13 L-OPAQUE-REST: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.