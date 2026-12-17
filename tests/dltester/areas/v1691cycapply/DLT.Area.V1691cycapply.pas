unit DLT.Area.V1691cycapply;

/// <summary>Area manifest "v1691cycapply": 1.69.1 CYCAPPLY -- `cycles --fix --apply` against a project whose library is pending,
/// the dry run's file list, and what the plugin reloads after a run that wrote files.</summary>
/// <remarks>The engine tests spawn the engine and build the Shop demo; they SKIP without rsvars. No PowerShell.</remarks>

interface

implementation

uses
  DLT.V1691cycapply.Engine,  // dl:ok unused-unit-in-uses@337f -- REVIEWED 2026-12-16 v1691 INT: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V1691cycapply.Plugin;  // dl:ok unused-unit-in-uses@0bb3 -- REVIEWED 2026-12-16 v1691 INT: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.