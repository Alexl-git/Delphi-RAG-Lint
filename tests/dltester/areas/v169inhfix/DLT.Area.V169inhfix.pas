unit DLT.Area.V169inhfix;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-14 INHERIT-FIX: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v169inhfix": tests of the 1.69 lane INHERIT-FIX (an unbound bare `inherited;`
/// is no caller of the name it carries).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V169inhfix.Noop;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-14 INHERIT-FIX: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
