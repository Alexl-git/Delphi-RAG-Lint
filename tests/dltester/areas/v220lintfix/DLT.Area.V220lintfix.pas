unit DLT.Area.V220lintfix;

/// <summary>Area manifest "v220lintfix": `lint-all --rule X --fix --apply` applies only rule X's edits.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V220lintfix.RuleFilter;  // dl:ok unused-unit-in-uses@4c0a -- REVIEWED 2026-12-21 LZ22-7: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
