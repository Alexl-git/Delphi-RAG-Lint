unit DLT.Area.V250nondet25;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 NONDET25: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v250nondet25": tests of the 2.5 lane NONDET25 (lint-all output does not depend on how
/// busy the machine is: only an explicitly configured per-rule budget applies in lint-all).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V250nondet25.Budget;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 NONDET25: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
