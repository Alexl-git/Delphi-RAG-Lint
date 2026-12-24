unit DLT.Area.V250workspaceidx25;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 v250 WORKSPACEIDX25: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v250workspaceidx25": workspace index puts each project into its own index and admits scan_dir entries.</summary>
/// <remarks>Owner: lane WORKSPACEIDX25 (2.5). Spawned hermetic engine on a scratch workspace.</remarks>

interface

implementation

uses
  DLT.V250workspaceidx25.Index;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 v250 WORKSPACEIDX25: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
