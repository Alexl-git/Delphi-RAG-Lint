unit DLT.Area.T210c14;  // dl:ok unit-used-by-no-unit@cfca -- REVIEWED 2026-12-20 CONV14: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t210c14": DLTester twins of PowerShell runners that had none (2.1 lane CONV14) plus the proof rows (PARITY / RED / TWINNED) of the runners CONV14 retired. Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The twins build a test .dpr with the gated dcc64 and run it; nothing else is spawned.</remarks>

interface

implementation

uses
  DLT.T210c14.ForinSite,
  DLT.T210c14.ForwardStubPairing;

end.
