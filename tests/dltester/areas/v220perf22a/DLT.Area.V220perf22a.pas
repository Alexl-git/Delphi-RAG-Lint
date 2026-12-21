unit DLT.Area.V220perf22a;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 PERF22A: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v220perf22a": tests of the 2.2 lane PERF22A (lint-all speed leftovers).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V220perf22a.RaiseNameMemo,  // dl:ok unused-unit-in-uses@8fea -- REVIEWED 2026-12-21 PERF22A: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V220perf22a.RefQuery,  // dl:ok unused-unit-in-uses@ea86 -- REVIEWED 2026-12-21 PERF22A: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V220perf22a.ClassRelations;  // dl:ok unused-unit-in-uses@c45a -- REVIEWED 2026-12-21 PERF22A: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.