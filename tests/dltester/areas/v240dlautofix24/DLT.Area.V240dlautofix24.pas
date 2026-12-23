unit DLT.Area.V240dlautofix24;

/// <summary>Area manifest "v240dlautofix24": the auto-fix tiers of O-FP10 (certain / possible / suggestion),
/// the reviewable --diff and the fix-safety contract (encoding, idempotence, re-lint zero).</summary>
/// <remarks>Design: docs\lint\DESIGN-autofix-tiers.md. Slicing rule
/// (tests\dltester\README.md): the lane that owns the area edits only the files under its folder.</remarks>

interface

implementation

uses
  DLT.V240dlautofix24.Tiers;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-22 DLAUTOFIX24: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
