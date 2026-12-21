unit DLT.Area.V210lintspeed3b;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-20 N26: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v210lintspeed3b": tests of the 2.1 lane N26 (lint-all speed 3: taint and purity-v2).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V210lintspeed3b.TaintRows;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-20 N26: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.