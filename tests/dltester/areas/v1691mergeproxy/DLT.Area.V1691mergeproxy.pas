unit DLT.Area.V1691mergeproxy;

/// <summary>Area manifest "v1691mergeproxy": tests of the 1.69.1 lane MERGEPROXY (drag-lint-switch --delphi really
/// selects the server for Pascal; one text for the engine hold).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V1691mergeproxy.DelphiSwitch,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-16 MERGEPROXY: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V1691mergeproxy.HoldNote;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-16 MERGEPROXY: area manifest: fixture registration

end.
