unit DLT.Area.V230xres23f;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 XRES23F: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v230xres23f": bare calls hidden by a later library-only unit, and same-arity overloads
/// told apart by a Char constant or a dynamic array argument.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V230xres23f.ScopeAndArgs;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 XRES23F: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.