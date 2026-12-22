unit DLT.Area.V230xres23i;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 XRES23I: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v230xres23i": an inline var typed from a value of a NAMED pointer type keeps the pointer
/// type, so a dereference of the var binds.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V230xres23i.NamedPtr;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 XRES23I: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.