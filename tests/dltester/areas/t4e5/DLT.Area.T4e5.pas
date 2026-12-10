unit DLT.Area.T4e5;  // dl:ok unit-used-by-no-unit@f599 -- REVIEWED 2026-12-08 DTEST4E-LINT: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4e5": DLTester twins of runners the compiler-blocker scan flagged by mistake (DTEST4E sub-slice 5: dcc / msbuild only in comments, in fixture .dproj XML or in build scripts read as text). Twinned list: TWINNED.txt in this folder; skipped runners: skipped.lst.</summary>
/// <remarks>One twin (V1521Smalls, item uses-fix) does reach a compiler through the engine; that call goes through DLT.T4e.Dcc (machine-wide gate, max 3 dcc). The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T4e5.ConvertLinkClassScope,
  DLT.T4e5.CyclefixB4,
  DLT.T4e5.FormsmapMultidb,
  DLT.T4e5.IfdefUndefinedSymbol,
  DLT.T4e5.IndexAllProjectVersion,
  DLT.T4e5.IndexStageListFactsInherited,
  DLT.T4e5.LintProjectScope,
  DLT.T4e5.PlatformDivergentDefine,
  DLT.T4e5.PpDirectives,
  DLT.T4e5.ReconcileApplyRefusesInc,
  DLT.T4e5.ReconcileApplyWritesRelativePaths,
  DLT.T4e5.SharedUnitScope,
  DLT.T4e5.UnitNotInDprQualified,
  DLT.T4e5.UsesFixJsonAndOnly,
  DLT.T4e5.V1511ExtRefs,
  DLT.T4e5.V1521Smalls;

end.