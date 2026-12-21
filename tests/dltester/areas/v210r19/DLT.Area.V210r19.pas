unit DLT.Area.V210r19;

/// <summary>Area manifest "v210r19": DL Console Settings tab (plugin option pages shared with the IDE plugin; the
/// revocable "ask before writes" switch).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only the files under its area
/// folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V210r19.SharedStore,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-20: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V210r19.SettingsGui;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-20: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
