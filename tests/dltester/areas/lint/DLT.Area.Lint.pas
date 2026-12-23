unit DLT.Area.Lint;  // dl:ok unit-used-by-no-unit@4103 -- REVIEWED 2026-12-03 DTEST1a: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "lint": the twin of tests\lint\run_lint_tests.ps1 (DTEST1a).</summary>
/// <remarks>The old runner stays until the twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.Lint.Fixtures,  // dl:ok unused-unit-in-uses@4e58 -- REVIEWED 2026-12-03 DTEST1a: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Lint.ConfigStrings,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-04 IB-A: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Lint.StyleDefaults25,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 STYLEDEFAULTS25: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Lint.Defaults168;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-10 DEFAULTS168: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
