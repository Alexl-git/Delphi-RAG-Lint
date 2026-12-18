unit DLT.Area.T4fs4;  // dl:ok unit-used-by-no-unit@223d -- REVIEWED 2026-12-08 DTEST4F: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4fs4": DLTester twins of the lsp stdio guard runners that were blocked by the lsp protocol, a spawned private engine copy with its own manifest, or a scratch library-shaped DB (DTEST4F slice 4, 1.68/1.69): the guards listed in TWINNED.txt.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call is spawned (DLTESTER_ENGINE_EXE); lsp sessions are scripted stdin-from-file (DLT.T4f.Common); no twin touches a real DB, runs dcc or msbuild, or starts python or node.</remarks>

interface

implementation

uses
  DLT.T4fs4.LspC10FeatureParseGuard,
  DLT.T4fs4.LspLibraryMarginGuard,
  DLT.T4fs4.LspLibraryPrivateOutdir,
  DLT.T4fs4.LspLiveBufferGuard,
  DLT.T4fs4.LspLooseOpenScalingGuard,
  DLT.T4fs4.LspMissingUsesCodeActionGuard,
  DLT.T4fs4.LspPreprocessGuard,
  DLT.T4fs4.LspProxyLifecycleGuard,
  DLT.T4fs4.LspPublishRespectsDefaults,
  DLT.T4fs4.LspReaderGuard,
  DLT.T4fs4.LspRemoveUnusedImportsCodeActionGuard,
  DLT.T4fs4.LspRenameGuard,
  DLT.T4fs4.LspSemanticTokensGuard,
  DLT.T4fs4.LspSemanticTokensLoneCrGuard,
  DLT.T4fs4.LspProxyNoticesGuard,
  DLT.T4fs4.LspProxyPreprocessGuard,
  DLT.T4fs4.LspStdoutHygiene,
  DLT.T4fs4.LspTargetCompilerGuard,
  DLT.T4fs4.LspTypeDefinitionGuard,
  DLT.T4fs4.LspTypeHierarchyGuard,
  DLT.T4fs4.LspUnownedLabelGuard,
  DLT.T4fs4.LspSwitchParamsGuard,
  DLT.T4fs4.LspSwitchVscodeGuard;

end.
