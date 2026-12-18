unit DLT.Area.T170k;  // dl:ok unit-used-by-no-unit@a249 -- REVIEWED 2026-12-18 TESTCONVK: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t170k": DLTester twins of the slowest PowerShell runners of tests\autotest whose name starts with a-l, ranks 61-72 (TESTCONVK, 1.70). Twinned list: TWINNED.txt in this folder; label maps: PARITY.tsv and RED.tsv.</summary>
/// <remarks>Check-for-check twins: every assertion label of the runner (tests\dltester\parity\labels) is mapped by PARITY.tsv to a twin test and each twin has a RED row. No twin touches a real database; engine calls are spawned processes.</remarks>

interface

implementation

uses
  DLT.T170k.LintAllInfersProject,
  DLT.T170k.IndexProjectScope,
  DLT.T170k.ForwardDeclShadow;

end.
