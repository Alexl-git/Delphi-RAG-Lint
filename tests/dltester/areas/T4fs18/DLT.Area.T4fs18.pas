unit DLT.Area.T4fs18;  // dl:ok unit-used-by-no-unit@c202 -- REVIEWED 2026-12-09 DTEST4F: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "T4fs18": DLTester twins of runners of DTEST4F slice 18 (1.68, under the parity gate): vsix / thread-map / format / index-failure / lint-parity / marker runners that carried node, VS Code or a real DB. Twinned list: TWINNED-h1.txt (helper h1) in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call is a spawned process on a scratch DB; no twin touches a real DB, runs dcc, msbuild, python, node or VS Code.</remarks>

interface

implementation

uses
  DLT.T4fs18.VsixMissingCodeGuard,
  DLT.T4fs18.MarkerUnusedInactiveLine,
  DLT.T4fs18.V166Ch2bThreadMap,
  DLT.T4fs18.LintFileProjectRuleParity,
  DLT.T4fs18.IndexFileFailureExit,
  DLT.T4fs18.IndexAllFailedSectionSummary,
  DLT.T4fs18.FormatVerbGuard;

end.
