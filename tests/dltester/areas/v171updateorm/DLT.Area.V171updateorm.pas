unit DLT.Area.V171updateorm;

/// <summary>Area manifest "v171updateorm": tests of the 1.71 lane UPDATEORM (what a real repo update-orm run over existing units got wrong).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only the files under its area folder.</remarks>

interface

implementation

uses
  DLT.V171updateorm.UsesComments,
  DLT.V171updateorm.Preserve,
  DLT.V171updateorm.CleanUses,  // dl:ok unused-unit-in-uses@8393 -- area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V171updateorm.UsesRefresh,  // dl:ok unused-unit-in-uses@e977 -- REVIEWED 2026-12-20 UPDATEORM: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V171updateorm.StreamPair,
  DLT.V171updateorm.SetColumn;  // dl:ok unused-unit-in-uses@3d63 -- REVIEWED 2026-12-20 UPDATEORM: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
