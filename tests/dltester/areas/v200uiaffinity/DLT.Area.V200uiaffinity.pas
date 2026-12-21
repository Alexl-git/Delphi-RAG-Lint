unit DLT.Area.V200uiaffinity;

/// <summary>Area manifest "v200uiaffinity": symbol_facts.ui_affinity does not depend on the walk order.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V200uiaffinity.UiAffinity;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-20 PARSPLIT: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
