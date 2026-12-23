unit DLT.Area.V240dbcont24;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-22 DBCONT24: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v240dbcont24": `lint &lt;dir&gt;` answers "this index does not hold the file" from one
/// load of the files table per DB, not two scans per file.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V240dbcont24.MissScans;  // dl:ok unused-unit-in-uses@7100 -- REVIEWED 2026-12-22 DBCONT24: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.