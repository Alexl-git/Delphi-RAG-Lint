unit DLT.Area.T4e4;  // dl:ok unit-used-by-no-unit@0ec8 -- REVIEWED 2026-12-08 DTEST4E-LINT: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4e4": DLTester twins of runners the compiler-blocker scan flagged by mistake (DTEST4E sub-slice 4: dcc / msbuild only in comments, fixture .dproj XML or build scripts read as text). Twinned list: TWINNED.txt in this folder; skipped runners: skipped.lst.</summary>
/// <remarks>One twin (LintTreeCompileProbe) does start a compiler through lint-tree --compile; it goes through DLT.T4e.Dcc (machine-wide gate, max 3 dcc). The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T4e4.CyclefixF5Field,
  DLT.T4e4.CyclefixRefusalLine,
  DLT.T4e4.CyclesPlanFollowable,
  DLT.T4e4.CyclesSuffixMapping,
  DLT.T4e4.IndexProjectExcludeUnder,
  DLT.T4e4.LintProjectScopeActiveConfigGuard,
  DLT.T4e4.LintTreeCompileProbe,
  DLT.T4e4.PlatformDefaultRulingGuard,
  DLT.T4e4.PpPlatformBuiltinsGuard,
  DLT.T4e4.PpTraceEnv,
  DLT.T4e4.ReconcileBackupName,
  DLT.T4e4.ReconcileDpk,
  DLT.T4e4.ReconcileDprSearchPaths,
  DLT.T4e4.ReleasePackPayloadGuard,
  DLT.T4e4.PeerScanBadRef,
  DLT.T4e4.ReleaseShipsSwitchGuard,
  DLT.T4e4.UnusedPublicSharedUnit,
  DLT.T4e4.UsesClauseAlignedDots,
  DLT.T4e4.V166TailsReconcileDprojDpk,
  DLT.T4e4.V166TailsReconcileStaleReason;

end.