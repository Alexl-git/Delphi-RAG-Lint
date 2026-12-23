unit DLT.Area.T170ag;  // dl:ok unit-used-by-no-unit@c202 -- REVIEWED 2026-12-18 TESTCONVAG: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t170ag": DLTester twins of the run_cyclefix_* runners of chunk 013 (TESTCONVAG, 1.70.1). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>Every engine call runs in-process on scratch DBs under TC4Fx (TDLWorkDir); the platform library DB is only passed as --library-db (read only, stamp compared). Compiles, where a runner builds, go through DLT.T4e.Dcc.</remarks>

interface

implementation

uses
  DLT.T170ag.CycleExamples,
  DLT.T170ag.CyclePlanSplit,
  DLT.T170ag.CyclefixB1MemberwriteDcc,
  DLT.T170ag.CyclefixB4d,
  DLT.T170ag.CyclefixB4dDcc,
  DLT.T170ag.CyclefixC1Guarded,
  DLT.T170ag.CyclefixC7Typecast,
  DLT.T170ag.CyclefixClassref,
  DLT.T170ag.CyclefixCtorinvDcc,
  DLT.T170ag.CyclefixCompileGate,
  DLT.T170ag.CyclefixCycStringLiteral,
  DLT.T170ag.CyclefixCtorw4Default,
  DLT.T170ag.CyclefixCtorwideDcc,
  DLT.T170ag.CyclefixCtorinvDefault;

end.
