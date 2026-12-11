unit DLT.Area.Idx1682;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-10 IDX: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "idx1682": tests of the 1.68.2 lane IDX (index --all vs index --project
/// fingerprint agreement).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.Idx1682.AllProjectAgree;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-10 IDX: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
