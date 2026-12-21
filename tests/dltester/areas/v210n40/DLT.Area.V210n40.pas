unit DLT.Area.V210n40;

/// <summary>Area manifest "v210n40": installed layout v2 is the default in 2.1 (phase 5 flip),
/// DRAGLINT_LAYOUT=v1 is the way back, and a flipped engine that still reads an exe-side
/// drag-lint.json tells the user to run `manifest migrate --apply` without moving anything.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V210n40.LayoutDefault;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-20 N40: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
