unit DLT.Area.T4fs19;

/// <summary>Area manifest "T4fs19": DLTester twins of the runners of DTEST4F slice S19 (helpers h1, h2, h3), check for check.</summary>
/// <remarks>Helper h3 twins: run_v156_NITSP, run_v161_SBOMVEX, run_v167_dltester_shards, run_v167_RCP, run_v1511_SCM_rules, run_reviewmarker_yadf_mirror. Twinned list: TWINNED-h3.txt in this folder; parity rows PARITY-h3.tsv; RED proofs RED-h3.tsv. No twin touches a real DB. Category T4fs19.</remarks>

interface

implementation

uses
  DLT.T4fs19.Nitsp,
  DLT.T4fs19.Sbomvex,
  DLT.T4fs19.DltesterShards,
  DLT.T4fs19.Rcp,
  DLT.T4fs19.V1511ScmRules,
  DLT.T4fs19.ReviewmarkerYadfMirror;

end.