unit DLT.Area.T4fs2;  // dl:ok unit-used-by-no-unit@223d -- REVIEWED 2026-12-08 DTEST4F: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4fs2": DLTester twins of 20 runners that were blocked by the lsp stdio protocol, the MCP serve protocol, python or a
/// scratch real-DB shape (DTEST4F slice 2, 1.68/1.69): the hover / implementors / index / lsp guards listed in TWINNED.txt.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call is spawned (DLTESTER_ENGINE_EXE); lsp / serve sessions are scripted stdin-from-file (DLT.T4f.Common); no twin touches a real DB, runs dcc or msbuild, or starts python.</remarks>

interface

implementation

uses
  DLT.T4fs2.HoverCrossdbUsesGuard,
  DLT.T4fs2.HoverDocDirectives,
  DLT.T4fs2.HoverImplementors,
  DLT.T4fs2.HoverInheritedPropType,
  DLT.T4fs2.HoverInterfaceImplementors,
  DLT.T4fs2.HoverMemberGuard,
  DLT.T4fs2.HoverMemberOverloadGuard,
  DLT.T4fs2.ImplementorsGuard,
  DLT.T4fs2.IndexFillPropTypes,
  DLT.T4fs2.IndexIncValueDefines,
  DLT.T4fs2.IndexPathCasing,
  DLT.T4fs2.IndexRebuildRecompile,
  DLT.T4fs2.IndexScalingGuard,
  DLT.T4fs2.IndexWalCheckpointed,
  DLT.T4fs2.LintLibraryUnitProjectRulesGuard,
  DLT.T4fs2.LspActiveStoresGuard,
  DLT.T4fs2.LspC9PreprocessGuard,
  DLT.T4fs2.LspCallHierarchyGuard,
  DLT.T4fs2.LspCallerCountsGuard,
  DLT.T4fs2.LspCallerCountsPerfGuard,
  DLT.T4fs2.LspClearDiagsGuard;

end.
