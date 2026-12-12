unit DLT.Area.Idx169;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-11 EXT169-CFG: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "idx169": tests of the 1.69 lane EXT169-CFG (index --all vs index
/// --project fingerprint agreement on .dpr-root sections; --no-user-defaults engine isolation).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.Idx169.DprAllProjectAgree,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-11 EXT169-CFG: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Idx169.NoUserDefaults;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-11 EXT169-CFG: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
