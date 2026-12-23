unit DLT.Area.Ps2408;  // dl:ok unit-used-by-no-unit@3d15 -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-08: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "ps2408": DLTester twins of the four tests\plugin PowerShell runners (run_codelens_cache_lru, run_codelens_exceptions, run_cli_async, run_convert_request_writer) plus the proof rows (PARITY / RED / TWINNED) of the runners PS24-08 retired. Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The twins build a test .dpr with the gated dcc64 and run it; nothing else is spawned.</remarks>

interface

implementation

uses
  DLT.Ps2408.CodeLensCacheLru,
  DLT.Ps2408.CodeLensExceptions,
  DLT.Ps2408.CliAsync,
  DLT.Ps2408.ConvertRequestWriter;

end.
