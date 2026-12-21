unit DLT.Area.V220docrefresh;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 DOCREFRESH: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v220docrefresh": `document --apply --only-stale` refreshes managed blocks in place.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V220docrefresh.OnlyStale;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 DOCREFRESH: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.