unit DLT.Area.V230lintdir2;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 LINTDIR2: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v230lintdir2": `lint &lt;dir&gt;` opens each candidate index once.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V230lintdir2.DbOpens;  // dl:ok unused-unit-in-uses@7100 -- REVIEWED 2026-12-21 LZ23-3: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
