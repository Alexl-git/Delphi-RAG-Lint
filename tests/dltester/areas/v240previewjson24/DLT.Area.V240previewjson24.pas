unit DLT.Area.V240previewjson24;

/// <summary>Area manifest "v240previewjson24": lint-all --fix --preview-json (refactor-preview/1 with the fix tiers in
/// its notes) and the in-process with-statement fixer (its after-proof must run the engine exe, not the tester).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): the lane that owns the area edits only the files under its folder.</remarks>

interface

implementation

uses
  DLT.V240previewjson24.Preview;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 PREVIEWJSON24: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
