unit DLT.Area.V169renamefix;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-15 RENAME-FIX: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v169renamefix": tests of the 1.69 lane RENAME-FIX.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V169renamefix.RefactorMenu,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-15 RENAME-FIX: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169renamefix.Target;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-15 RENAME-FIX: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
