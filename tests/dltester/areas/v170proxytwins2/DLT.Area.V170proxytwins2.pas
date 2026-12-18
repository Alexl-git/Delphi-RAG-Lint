unit DLT.Area.V170proxytwins2;

/// <summary>Area manifest "v170proxytwins2": DLTester twins of run_lsp_proxy_relay_guard, run_lsp_proxy_trace_guard, run_lsp_switch_guard and
/// run_v165_LSPB_proxy_standdown, built on the session kit common\DLT.LspProxy and the area v170proxytwins context.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only the files under its area folder, this manifest
/// included.</remarks>

interface

implementation

uses
  DLT.V170proxytwins2.Relay,
  DLT.V170proxytwins2.Trace,
  DLT.V170proxytwins2.Switch,
  DLT.V170proxytwins2.Standdown;

end.
