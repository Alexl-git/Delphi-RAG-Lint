unit DLT.Area.Ps2507;  // dl:ok unit-used-by-no-unit@7e07 -- REVIEWED 2026-12-23 PS25-07: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "ps2507": DLTester twins of three PowerShell runners (run_v1511_CAST_shutdown, run_v1511_CYC_loader_gate, run_v1523_PROXY_shutdown) plus the proof rows (PARITY / RED / TWINNED) of those and of run_v1523_hermetic_selfheal, whose twin DLT.T4bs5.V1523HermeticSelfheal became native in the same slice. Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The shutdown twins stop only the engine run they started on a scratch index; the projects are generated (DLT.Ps2507.Lab); the proxy twin builds the runner's LspStubServer.dpr with the gated dcc64.</remarks>

interface

implementation

uses
  DLT.Ps2507.CastShutdown,
  DLT.Ps2507.CycLoaderGate,
  DLT.Ps2507.ProxyShutdown;

end.
