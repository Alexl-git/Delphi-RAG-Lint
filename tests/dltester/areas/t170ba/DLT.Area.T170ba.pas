unit DLT.Area.T170ba;  // dl:ok unit-used-by-no-unit@a249 -- REVIEWED 2026-12-18 TESTCONVBA: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t170ba": DLTester twins of the PowerShell runners of chunk033 (TESTCONVBA, 1.70): the three lsp context guards without a twin. Twinned list: TWINNED.txt in this folder; label maps: PARITY.tsv and RED.tsv.</summary>
/// <remarks>Check-for-check twins: every assertion label of the runner (tests\dltester\parity\labels) is mapped by PARITY.tsv to a twin test and each twin has a RED row. No twin touches a real database; engine calls are spawned processes.</remarks>

interface

implementation

uses
  DLT.T170ba.LspContextReindexGuard,
  DLT.T170ba.LspContextIsolationGuard,
  DLT.T170ba.LspFileContextGuard;

end.