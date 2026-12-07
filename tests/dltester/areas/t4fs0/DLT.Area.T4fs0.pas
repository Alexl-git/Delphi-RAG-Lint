unit DLT.Area.T4fs0;  // dl:ok unit-used-by-no-unit@6ee3 -- REVIEWED 2026-12-07 INT-MERGE2: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4fs0": the shared helpers of the DTEST4F twins (DLT.T4f.Common: scripted and live lsp / serve stdio
/// sessions, the real-DB guard, one-at-a-time scratch DB copies) and their self-tests (1.68/1.69, lane DTEST4F).</summary>
/// <remarks>The t4fsN areas (N &gt;= 1) use DLT.T4f.Common; this area only proves the helpers. No real DB is ever given to an engine.</remarks>

interface

implementation

uses
  DLT.T4fs0.CommonSelfTest;  // dl:ok unused-unit-in-uses@a80a -- REVIEWED 2026-12-06 DTEST4F: area manifest by design: DLTester1.dpr links it so the used unit initialization registers the DUnitX fixture

end.
