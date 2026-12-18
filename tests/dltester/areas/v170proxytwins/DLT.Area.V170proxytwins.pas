unit DLT.Area.V170proxytwins;

/// <summary>Area manifest "v170proxytwins": DLTester twins of the lsp --proxy merge runners (run_lsp_proxy_merge_definition,
/// _completion, _navigation, _hover and run_lsp_proxy_stub_modes_guard), built on the shared session kit common\DLT.LspProxy.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V170proxytwins.MergeCompletion,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 PROXYTWINS: area manifest: fixture registration
  DLT.V170proxytwins.MergeNavigation,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 PROXYTWINS: area manifest: fixture registration
  DLT.V170proxytwins.MergeHover,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 PROXYTWINS: area manifest: fixture registration
  DLT.V170proxytwins.StubModes,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 PROXYTWINS: area manifest: fixture registration
  DLT.V170proxytwins.MergeDefinition;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 PROXYTWINS: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.