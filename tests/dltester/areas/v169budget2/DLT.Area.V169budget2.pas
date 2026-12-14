unit DLT.Area.V169budget2;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-14 BUDGET2: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v169budget2": tests of the 1.69 lane BUDGET2 (query-in-loop, field-could-be-local and
/// onchange-assigns-own-control fit the per-rule time budget on a big unit instead of being cut by it).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V169budget2.Rules;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-14 BUDGET2: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
