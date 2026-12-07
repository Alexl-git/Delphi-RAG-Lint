unit DLT.Area.T4bs6;  // dl:ok unit-used-by-no-unit@55dc -- REVIEWED 2026-12-07 INT-MERGE2: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4bs6": DLTester twins of PowerShell runners (DTEST4B slice 6, 1.68): run_v166_ORMN, run_v167_COPYBIND, run_v167_EXT_PARAMCHAIN, run_v167_EXTCATCH_TYU1, run_v167_RCG1_rules, run_v167_RCG2_rules, run_v167_RCG3_rules, run_v167_RCG5, run_v167_RG_D. Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call of these twins is a spawned engine (DLT.T3s1.Common).</remarks>

interface

implementation

uses
  DLT.T4bs6.Copybind,
  DLT.T4bs6.ExtParamchain,
  DLT.T4bs6.ExtcatchTyu1,
  DLT.T4bs6.Ormn,
  DLT.T4bs6.Rcg1Rules,
  DLT.T4bs6.Rcg2Rules,
  DLT.T4bs6.Rcg3Rules,
  DLT.T4bs6.Rcg5,
  DLT.T4bs6.RgD;

end.
