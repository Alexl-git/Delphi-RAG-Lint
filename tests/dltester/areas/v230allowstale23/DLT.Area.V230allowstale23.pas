unit DLT.Area.V230allowstale23;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 ALLOWSTALE23: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v230allowstale23": `allow --fix-rule review-marker-stale` re-hashes a stale dl:ok marker.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V230allowstale23.Rehash;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 ALLOWSTALE23: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
