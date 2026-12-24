unit DLT.Area.V250ruleconflict25;  // dl:ok unit-used-by-no-unit@746a -- REVIEWED 2026-12-23 INT25-B: area manifest, listed by DLTester1.dpr for its initialization

/// <summary>Area manifest "v250ruleconflict25": opposite style rules (missing-begin-end / redundant-begin-end)
/// leave one clean spelling with every rule on, and rules --json names the rule that stands down.</summary>

interface

implementation

uses
  DLT.V250ruleconflict25.Rules;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 RULECONFLICT25: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
