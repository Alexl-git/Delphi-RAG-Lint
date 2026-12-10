unit DLT.Area.T4fs3;  // dl:ok unit-used-by-no-unit@c202 -- REVIEWED 2026-12-08 DTEST4F: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4fs3": DLTester twins of runners of DTEST4F slice 3 (1.68/1.69; the lsp stdio guards, blocked by the lsp protocol, a real / library DB or a VS Code profile). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call is spawned; stdio sessions use DLT.T4f.Common; no twin touches a real DB, runs dcc, msbuild, python, node or VS Code.</remarks>

interface

implementation

uses
  DLT.T4fs3.LspCodeLensGuard,
  DLT.T4fs3.LspDocumentHighlightGuard,
  DLT.T4fs3.LspFoldingRangeGuard,
  DLT.T4fs3.LspDocumentSymbolGuard,
  DLT.T4fs3.LspExecuteCommandGuard,
  DLT.T4fs3.LspHoverCalledFromGuard,
  DLT.T4fs3.LspHoverDirectivesNoDocGuard,
  DLT.T4fs3.LspHoverExceptionsGuard,
  DLT.T4fs3.LspHoverViaCallersGuard,
  DLT.T4fs3.LspIdeParityGuard,
  DLT.T4fs3.LspIfSourceconstGuard,
  DLT.T4fs3.LspImplDeclGuard,
  DLT.T4fs3.LspFixCodeActionGuard,
  DLT.T4fs3.LspDlokFilteringGuard,
  DLT.T4fs3.LspLibraryFallbackGuard,
  DLT.T4fs3.LspLibraryFlowTimeoutGuard,
  DLT.T4fs3.LspInlayHintGuard,
  DLT.T4fs3.LspHoverUnindexedFile,
  DLT.T4fs3.LspFeatureRegistryGuard,
  DLT.T4fs3.LspFullRulesGuard;

end.
