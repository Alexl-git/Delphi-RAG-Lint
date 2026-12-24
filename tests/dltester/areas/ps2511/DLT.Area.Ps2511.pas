unit DLT.Area.Ps2511;  // dl:ok unit-used-by-no-unit@dfa6 -- REVIEWED 2026-12-23 PS25-11: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "ps2511": DLTester twins of PowerShell runners retired in 2.5 lane PS25-11 (run_uses_fix_forced_library_unit). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The twin spawns a hermetic engine (DLT.T3s1.Common) and needs DL_PS2511_LIBDB, a private copy of the Win64 platform library DB; without it every check passes as SKIP.</remarks>

interface

implementation

uses
  DLT.Ps2511.UsesFixForcedLibraryUnit;

end.
