unit DLT.Area.Ps2509;  // dl:ok unit-used-by-no-unit@7e09 -- REVIEWED 2026-12-23 PS25-09: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "ps2509": DLTester twins of run_v167_DOTFIX, run_v167_PIPEMOD_host, run_v167_PIPEMOD_cancel and run_pipemod_conformance (exe mode); the proof rows (PARITY / RED / TWINNED) sit beside it.</summary>
/// <remarks>The pipemod twins run against a private engine folder with the fake and csv modules; the conformance twin builds and runs tests\pipemod\PipeModConformance.exe per module kind. Twinned list: TWINNED.txt in this folder.</remarks>

interface

implementation

uses
  DLT.Ps2509.Dotfix,
  DLT.Ps2509.PmKitTests,
  DLT.Ps2509.PipemodHost,
  DLT.Ps2509.PipemodCancel,
  DLT.Ps2509.PipemodConformance;

end.
