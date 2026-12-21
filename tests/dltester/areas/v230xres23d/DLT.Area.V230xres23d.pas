unit DLT.Area.V230xres23d;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 XRES23D: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v230xres23d": class helper methods called through a type name, for-in over library
/// collections reached by a chain, members through a nested alias to a generic instance.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V230xres23d.HelpersForIn;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 XRES23D: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
