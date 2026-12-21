unit DLT.Area.V210r22;

/// <summary>Area manifest "v210r22": DL Console slice S5 -- writes confirmation with a revocable permanent yes, the
/// per-flag help coverage guard, UTF-8 output.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only the files under its area
/// folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V210r22.Confirm,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-20: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V210r22.Guards;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-20: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
