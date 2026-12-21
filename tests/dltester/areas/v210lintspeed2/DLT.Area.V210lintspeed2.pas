unit DLT.Area.V210lintspeed2;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-20 LINTSPEED2: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v210lintspeed2": tests of the 2.1 lane LINTSPEED2 (lint-all project-rules speed).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V210lintspeed2.UnresolvedCalls;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-20 LINTSPEED2: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
