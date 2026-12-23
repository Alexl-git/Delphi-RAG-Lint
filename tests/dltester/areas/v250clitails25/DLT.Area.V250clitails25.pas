unit DLT.Area.V250clitails25;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 v250 CLITAILS25: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v250clitails25": outline on a missing file ends cleanly, and lint --fix --apply leaves no backup litter after a write that built.</summary>
/// <remarks>Owner: lane CLITAILS25 (2.5). Spawned hermetic / white-box engine on scratch folders.</remarks>

interface

implementation

uses
  DLT.V250clitails25.Outline,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 v250 CLITAILS25: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V250clitails25.LintFix;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 v250 CLITAILS25: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
