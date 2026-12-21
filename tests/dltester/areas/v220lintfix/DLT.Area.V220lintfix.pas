unit DLT.Area.V220lintfix;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 LINTFIX22: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v220lintfix": `lint-all --rule X --fix --apply` applies only rule X's edits.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V220lintfix.RuleFilter;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 LINTFIX22: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
