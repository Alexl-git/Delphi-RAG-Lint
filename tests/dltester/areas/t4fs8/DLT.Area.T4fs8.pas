unit DLT.Area.T4fs8;  // dl:ok unit-used-by-no-unit@a248 -- REVIEWED 2026-12-09 DTEST4F: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4fs8": DLTester twins of the runners of DTEST4F slice 8 (1.68/1.69; the lint-all / ownRoots / menu-drift / menu-tree / index-stamp runners that read a real index or a VS Code package contract, redesigned onto scratch fixture DBs). Twinned list: TWINNED.txt in this folder; label maps: PARITY.tsv and RED.tsv.</summary>
/// <remarks>Check-for-check twins: every assertion label of the runner (tests\dltester\parity\labels) is mapped by PARITY.tsv to a twin test and each twin has a RED row. No twin touches a real database; engine calls are spawned processes.</remarks>

interface

implementation

uses
  DLT.T4fs8.IndexNeverDowngrades,
  DLT.T4fs8.IndexNeverDowngradesResolver,
  DLT.T4fs8.InfoIndexNewerThanEngine,
  DLT.T4fs8.JsonErrorStdout,
  DLT.T4fs8.LintallExcludePaths,
  DLT.T4fs8.LintallJsonStdoutClean,
  DLT.T4fs8.LintAllOutputJsonGuard,
  DLT.T4fs8.LintallReportInCwdGuard,
  DLT.T4fs8.LintallUnanchoredNote,
  DLT.T4fs8.LintConfigFileAnchor,
  DLT.T4fs8.LintFileFlowMatchesLintall,
  DLT.T4fs8.LintOwnRoots,
  DLT.T4fs8.LintProjectDbResolution,
  DLT.T4fs8.LintWalkScopeGuard,
  DLT.T4fs8.MarkerUnusedSharedClosure,
  DLT.T4fs8.MenuDriftApp,
  DLT.T4fs8.MenuDriftGuard,
  DLT.T4fs8.MenuTreeDxbar,
  DLT.T4fs8.MigrateDbsKeepsUnmodelledKeys,
  DLT.T4fs8.NoEngineBesideBpl,
  DLT.T4fs8.NoPythonGuard,
  DLT.T4fs8.OwnrootsDefaultNote,
  DLT.T4fs8.OwnrootsExclude;

end.
