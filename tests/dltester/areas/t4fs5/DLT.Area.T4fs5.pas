unit DLT.Area.T4fs5;  // dl:ok unit-used-by-no-unit@c202 -- REVIEWED 2026-12-08 DTEST4F: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4fs5": DLTester twins of runners of DTEST4F slice 5 (1.68/1.69; lsp / serve stdio guards and the real-DB / python / VS Code runners redesigned onto scratch fixture DBs). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call is spawned; stdio sessions use DLT.T4f.Common; no twin touches a real DB, runs dcc, msbuild, python, node or VS Code.</remarks>

interface

implementation

uses
  DLT.T4fs5.LspUsageBucketsGuard,
  DLT.T4fs5.RulesLoaderDedupe,
  DLT.T4fs5.PluginRefreshFindingsQueued,
  DLT.T4fs5.V152BkScopeuiLspRefs,
  DLT.T4fs5.V152FuscopeLspScope,
  DLT.T4fs5.LspUsagesGuard,
  DLT.T4fs5.LspUriEncodingGuard,
  DLT.T4fs5.McpProtocolGuard,
  DLT.T4fs5.QueryCallersSharedGuard,
  DLT.T4fs5.NoDefaultDb,
  DLT.T4fs5.OutlineResolvesFromFile,
  DLT.T4fs5.Refs142Shapes,
  DLT.T4fs5.UnitMissingBoundRefs,
  DLT.T4fs5.ResolveDbsMembershipGuard,
  DLT.T4fs5.OutputEncoding,
  DLT.T4fs5.OutputEncodingWrittenFiles,
  DLT.T4fs5.SqlVerbGuard,
  DLT.T4fs5.TypeRefGapE,
  DLT.T4fs5.RenameOtherPaths,
  DLT.T4fs5.V152Cols,
  DLT.T4fs5.ProjectDbResolve;

end.
