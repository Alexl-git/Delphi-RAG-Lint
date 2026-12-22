unit DLT.Area.V230xres23k;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 XRES23K: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v230xres23k": a project type of a library type's name is the one in scope only by
/// Delphi's uses order (Spring4D's Spring.Comparers TComparer beside System.Generics.Defaults).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V230xres23k.TypeShadow;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 XRES23K: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.