unit DLT.Area.V230xres23h;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 XRES23H: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v230xres23h": a type name the project ALSO declares (`TArray`) is the type in scope at the
/// site; a visible library helper of that type answers its members.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V230xres23h.ScopedTypeName;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 XRES23H: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
