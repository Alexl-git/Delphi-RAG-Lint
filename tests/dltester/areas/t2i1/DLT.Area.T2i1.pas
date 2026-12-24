unit DLT.Area.T2i1;  // dl:ok unit-used-by-no-unit@de02 -- REVIEWED 2026-12-03 DTEST2i: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t2i1": DLTester twins of PowerShell runners (DTEST2i, 1.66: run_v153_SLZ-IDXFP .. run_v155_XTABLE). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T2i1.Console,
  DLT.T2i1.Dfm,
  DLT.T2i1.Expr,
  DLT.T2i1.Flow,
  DLT.T2i1.OrmRules,
  DLT.T2i1.OwnFilter,
  DLT.T2i1.RepoBkMsg,
  DLT.T2i1.Schema,
  DLT.T2i1.SlzIdxFp,
  DLT.T2i1.Sql,
  DLT.T2i1.UiCall,
  DLT.T2i1.UpdOrm,
  DLT.T2i1.V155Dfmwrite2,
  DLT.T2i1.V155Gridcol;

end.
