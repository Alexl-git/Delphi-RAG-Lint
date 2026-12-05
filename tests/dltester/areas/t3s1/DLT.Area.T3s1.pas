unit DLT.Area.T3s1;  // dl:ok unit-used-by-no-unit@7b13 -- REVIEWED 2026-12-05 DTEST3: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t3s1": DLTester twins of PowerShell runners (DTEST3 slice 1, 1.67: run_v161_perf_heavy_init .. run_v163_FOLDRES_libreceivers). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call of these twins is a spawned engine (DLT.T3s1.Common).</remarks>

interface

implementation

uses
  DLT.T3s1.PerfHeavyInit,
  DLT.T3s1.FpWith2,
  DLT.T3s1.FpWith2b,
  DLT.T3s1.FpWith2c,
  DLT.T3s1.Perf3DocdriftMemo,
  DLT.T3s1.Perf3FaninScope,
  DLT.T3s1.Perf3PtwScope,
  DLT.T3s1.RevfixA,
  DLT.T3s1.Fpdoc,
  DLT.T3s1.Inheritdoc,
  DLT.T3s1.Perf3Libskip,
  DLT.T3s1.Fr3menu,
  DLT.T3s1.Orm3FillCaption,
  DLT.T3s1.Fr3Describe,
  DLT.T3s1.FoldresLibreceivers,
  DLT.T3s1.FoldFlow,
  DLT.T3s1.Sbomvex,
  DLT.T3s1.Owedfix;

end.