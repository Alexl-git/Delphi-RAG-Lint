unit DLT.Area.V210lintspeed3c;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-20 N27: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v210lintspeed3c": tests of the 2.1 lane N27 (lint-all speed: doc-drift and ref-type rules).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V210lintspeed3c.RunMemos;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-20 N27: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.