unit DLT.Area.T170a;  // dl:ok unit-used-by-no-unit@a248 -- REVIEWED 2026-12-18 TESTCONVA: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t170a": DLTester twins of the slowest PowerShell runners of tests\autotest whose name starts with a-l (TESTCONVA, 1.70). Twinned list: TWINNED.txt in this folder; label maps: PARITY.tsv and RED.tsv.</summary>
/// <remarks>Check-for-check twins: every assertion label of the runner (tests\dltester\parity\labels) is mapped by PARITY.tsv to a twin test and each twin has a RED row. No twin touches a real database; engine calls are spawned processes.</remarks>

interface

implementation

uses
  DLT.T170a.LibraryFresh,
  DLT.T170a.LintDisablePrunes,
  DLT.T170a.LspProjectCreatedMidSession,
  DLT.T170a.LspC15ServerFixes,
  DLT.T170a.FlowInlineVardef;

end.
