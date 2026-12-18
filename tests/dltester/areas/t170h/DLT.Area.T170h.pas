unit DLT.Area.T170h;  // dl:ok unit-used-by-no-unit@bf53 -- REVIEWED 2026-12-18 TESTCONVH: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t170h": DLTester twins of the slowest PowerShell runners of tests\autotest whose name starts with m-z, ranks 37-48 (TESTCONVH, 1.70). Twinned list: TWINNED.txt in this folder; label maps: PARITY.tsv and RED.tsv.</summary>
/// <remarks>Check-for-check twins: every assertion label of the runner (tests\dltester\parity\labels) is mapped by PARITY.tsv to a twin test and each twin has a RED row. No twin touches a real database; engine calls are spawned processes.</remarks>

interface

implementation

uses
  DLT.T170h.MissingUsesMemo,
  DLT.T170h.McpReadonlyDbGuard;

end.