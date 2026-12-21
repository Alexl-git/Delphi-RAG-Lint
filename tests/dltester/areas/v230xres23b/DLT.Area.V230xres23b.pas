unit DLT.Area.V230xres23b;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 XRES23B: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v230xres23b": cross-unit overload sets and library generic instances whose argument is
/// the site's own type parameter.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V230xres23b.OverloadsGenerics;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 XRES23B: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.