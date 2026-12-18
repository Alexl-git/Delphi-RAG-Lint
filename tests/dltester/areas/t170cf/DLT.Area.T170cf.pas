unit DLT.Area.T170cf;  // dl:ok unit-used-by-no-unit@2e73 -- REVIEWED 2026-12-18 TESTCONVCF : area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t170cf": DLTester twins of the PowerShell runners of chunk064 (TESTCONVCF, 1.70) that had no twin: run_v166_R4_rules, run_v166_TAILS_F_lsp, run_v167_DATAMOD2, run_v167_L5_LINTFIX and run_v167_MARKER_FIX. Twinned list: TWINNED.txt in this folder; label maps: PARITY.tsv and RED.tsv.</summary>
/// <remarks>Check-for-check twins: every assertion label of the runner (tests\dltester\parity\labels) is mapped by PARITY.tsv to a twin test and each twin has a RED row. No twin touches a real database; engine calls are spawned or hosted processes.</remarks>

interface

implementation

uses
  DLT.T170cf.V166R4Rules,
  DLT.T170cf.V166TailsFLsp,
  DLT.T170cf.V167Datamod2,
  DLT.T170cf.V167L5Lintfix,
  DLT.T170cf.V167MarkerFix;

end.
