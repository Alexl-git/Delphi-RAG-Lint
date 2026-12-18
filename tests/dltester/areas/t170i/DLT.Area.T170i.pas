unit DLT.Area.T170i;  // dl:ok unit-used-by-no-unit@a248 -- REVIEWED 2026-12-18 IDXTWINS: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <remarks>Check-for-check twins: every assertion label of the runner (tests\dltester\parity\labels) is mapped by PARITY.tsv to a twin test and each twin has a RED row. No twin touches a real database; engine calls are spawned processes.</remarks>

interface

implementation

uses
  DLT.T170i.LibPlatform,
  DLT.T170i.LibShare,
  DLT.T170i.ProjectClosure,
  DLT.T170i.TargetBdsLibPath,
  DLT.T170i.FpBatch2;

end.