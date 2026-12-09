unit DLT.Area.T4fs16;  // dl:ok unit-used-by-no-unit@c202 -- REVIEWED 2026-12-09 DTEST4F: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "T4fs16": DLTester twins of runners of DTEST4F slice S16, helper h2 (1.68/1.69; python / node / VS Code keyword blocked runners redesigned onto scratch fixture DBs, check for check). Twinned list: TWINNED-h2.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery. Every engine call is spawned; the incremental twins also spawn pwsh.exe on tools\measure\index_db_diff.ps1 (PWSH-ALLOW-h2.tsv); no twin touches a real DB, runs dcc, msbuild, python, node or VS Code.</remarks>

interface

implementation

uses
  DLT.T4fs16.Fusage,
  DLT.T4fs16.V156Fb2,
  DLT.T4fs16.V1511Inc2PerHostBindings,
  DLT.T4fs16.UnitLevelCallResolution,
  DLT.T4fs16.FlowSamePredicateGuard,
  DLT.T4fs16.V1522IncrppIncremental,
  DLT.T4fs16.V1523IncrIncremental;

end.
