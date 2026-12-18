unit DLT.Area.V170bb;  // dl:ok unit-used-by-no-unit@223d -- REVIEWED 2026-12-18 TESTCONVBB: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v170bb": DLTester twins of three lsp guard runners that had none (chunk 034, 1.70.1): run_lsp_per_file_defines_guard
/// (live lsp sessions), run_lsp_proxy_merge_fullrules_guard and run_lsp_proxy_merge_diagnostics_guard (both on the shared proxy session kit
/// common\DLT.LspProxy and the area v170proxytwins context).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V170bb.LspPerFileDefines,
  DLT.V170bb.LspProxyMergeFullrules,
  DLT.V170bb.LspProxyMergeDiagnostics;

end.
