unit DLT.Area.T3s5b;  // dl:ok unit-used-by-no-unit@223d -- REVIEWED 2026-12-06 DTEST3: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t3s5b": DLTester twins of the four cyclefix runners that need the platform library DB (DTEST3 slice 5b, 1.67, owner ruling 2026-12-05: run_cyclefix_r2 (PARTIAL), run_cyclefix_w6_rest, run_cyclefix_w6_more (PARTIAL), run_cyclefix_shadow (PARTIAL)). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). The twins share ONE scratch copy of library-Win64.sqlite per DLTester process (DLT.T3s5b.Common TT3s5bLib, run root, deleted at process end); every engine call is a spawned hermetic engine; no twin runs dcc or msbuild.</remarks>

interface

implementation

uses
  DLT.T3s5b.CyclefixR2,
  DLT.T3s5b.CyclefixW6Rest,
  DLT.T3s5b.CyclefixW6More,
  DLT.T3s5b.CyclefixShadow;

end.