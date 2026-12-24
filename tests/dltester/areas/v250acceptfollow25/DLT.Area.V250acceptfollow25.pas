unit DLT.Area.V250acceptfollow25;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 ACCEPTFOLLOW25: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v250acceptfollow25": an unresolved used unit does not drop the edge of a call that was
/// only ambiguous.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V250acceptfollow25.AmbiguousCut;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 ACCEPTFOLLOW25: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
