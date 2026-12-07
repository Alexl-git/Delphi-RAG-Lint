unit DLT.Area.T4ds1b;  // dl:ok unit-used-by-no-unit@d721 -- REVIEWED 2026-12-06 DTEST4D: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4ds1b": DLTester twins of PowerShell runners (DTEST4D slice 1b, 1.69). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery. Every engine call of these twins is a spawned engine; no twin runs dcc or msbuild.</remarks>

interface

implementation

uses
  DLT.T4ds1b.ConvertApplyDry,
  DLT.T4ds1b.ConvertApplyRemainders,
  DLT.T4ds1b.ConvertApplyWrite,
  DLT.T4ds1b.ConvertGlyphStrip,
  DLT.T4ds1b.EngineHeartbeatGuard;

end.
