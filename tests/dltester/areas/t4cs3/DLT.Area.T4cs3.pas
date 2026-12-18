unit DLT.Area.T4cs3;  // dl:ok unit-used-by-no-unit@cfca -- REVIEWED 2026-12-06 DTEST4C: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4cs3": DLTester twins of PowerShell runners (DTEST4C slice 3, 1.69). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). The twins spawn the hermetic lane engine on scratch fixtures; no twin runs dcc or msbuild and none touches a real or library database.</remarks>

interface

implementation

uses
  DLT.T4cs3.DataflowFacts,
  DLT.T4cs3.HardcodedPathSink,
  DLT.T4cs3.HardcodedPathStage2,
  DLT.T4cs3.IndexResolveOnly,
  DLT.T4cs3.IndexResolveOnlyScopeErrorGuard,
  DLT.T4cs3.IndexScopeEviction,
  DLT.T4cs3.IndexScopeListingCap,
  DLT.T4cs3.IndexStageMarkers,
  DLT.T4cs3.IndexTargetCompilerBadToken,
  DLT.T4cs3.IndexTwoWritersFk,
  DLT.T4cs3.IndexUtcStamps,
  DLT.T4cs3.IndexWalkProgress,
  DLT.T4cs3.LoneCrLineAccounting,
  DLT.T4cs3.MarkerMalformedAdvisesEveryForm,
  DLT.T4cs3.MarkerMetricScope,
  DLT.T4cs3.MarkerRulesDir,
  DLT.T4cs3.MarkerUnusedOptinGatedRules,
  DLT.T4cs3.MarkerUnusedProjectScope,
  DLT.T4cs3.NoManifestWarning,
  DLT.T4cs3.OverwriteBeforeReadInterfaceRelease,
  DLT.T4cs3.OverwriteBeforeReadPretry;

end.
