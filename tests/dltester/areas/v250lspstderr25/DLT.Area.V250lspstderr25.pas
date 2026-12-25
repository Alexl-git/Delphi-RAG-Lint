unit DLT.Area.V250lspstderr25;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-24 INT25: area manifest, listed by the tester program only

/// <summary>Area manifest "v250lspstderr25": the plugin LSP client keeps the engine's stderr off the JSON-RPC stdout
/// pipe and forwards it to the plugin log.</summary>

interface

implementation

uses
  DLT.V250lspstderr25.Inherit,
  DLT.V250lspstderr25.Fixes;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 LSPSTDERR25: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
