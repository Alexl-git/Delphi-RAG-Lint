unit DLT.Area.T4fs13;  // dl:ok unit-used-by-no-unit@0000 -- REVIEWED 2026-12-09 DTEST4F: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4fs13": DLTester twins of runners of DTEST4F slice 13 (1.68/1.69, under the parity gate), helper h3: the purity-shallow, decl-contains, framework-preference, name-like, resolve-dbs-missing-path, shipped-docs private-paths and unit-uses-targets runners that read a real or library DB or a python/DlSqlite helper, redesigned onto scratch fixtures and scratch copies. Twinned list: TWINNED-h3.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call is a spawned process on a scratch DB or a scratch copy of a library; no twin opens a real DB or runs python, node or VS Code.</remarks>

interface

implementation

uses
  DLT.T4fs13.PurityShallowLibrary,
  DLT.T4fs13.QueryDeclContains,
  DLT.T4fs13.QueryFrameworkPreference,
  DLT.T4fs13.QueryNameLike,
  DLT.T4fs13.ResolveDbsMissingPath,
  DLT.T4fs13.ShippedDocsPrivatePathsGuard,
  DLT.T4fs13.UnitUsesTargets;

end.
