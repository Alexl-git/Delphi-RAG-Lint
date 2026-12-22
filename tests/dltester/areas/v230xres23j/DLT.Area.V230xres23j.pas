unit DLT.Area.V230xres23j;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 XRES23J: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v230xres23j": one helper-scope rule for typed, type-name and built-in receivers, and
/// for-in over an open-array literal.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V230xres23j.HelperScope;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 XRES23J: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.