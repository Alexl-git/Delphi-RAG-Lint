unit DLT.Area.Ps2602b;  // dl:ok unit-used-by-no-unit@5db0 -- REVIEWED 2026-12-24 PS26-02B: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "ps2602b": the DLTester twins of the PowerShell runners run_fb_regen_profile and run_pipemod_paradox, plus their proof rows (PARITY / RED / TWINNED).</summary>
/// <remarks>The Paradox twin is two fixtures (checks; the 2,000,000-row memory check), so the slow one can run as its own process (--run).</remarks>

interface

implementation

uses
  DLT.Ps2602b.BdeGate,
  DLT.Ps2602b.DeepTemp,
  DLT.Ps2602b.FbRegenProfile,
  DLT.Ps2602b.PipemodParadox,
  DLT.Ps2602b.PipemodParadoxMem,
  DLT.Ps2602b.ShortRead;

end.
