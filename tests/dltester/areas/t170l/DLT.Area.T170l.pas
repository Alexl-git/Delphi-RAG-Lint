unit DLT.Area.T170l;  // dl:ok unit-used-by-no-unit@400c -- REVIEWED 2026-12-18 TESTCONVL: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t170l": DLTester twins of the slowest PowerShell runners of tests\autotest whose name starts with m-z, ranks 61-72 (TESTCONVL, 1.70). Twinned list: TWINNED.txt in this folder; label maps: PARITY.tsv and RED.tsv.</summary>
/// <remarks>Check-for-check twins: every assertion label of the runner (tests\dltester\parity\labels) is mapped by PARITY.tsv to a twin test and each twin has a RED row. No twin touches a real database; engine calls are spawned processes.</remarks>

interface

implementation

uses
  DLT.T170l.V166Gh31,
  DLT.T170l.V152TailsEng2,
  DLT.T170l.Reconcile,
  DLT.T170l.V165R3aRepoext,
  DLT.T170l.V152BkTailsLsp;

end.