unit DLT.Area.T4fs16;  // dl:ok unit-used-by-no-unit@c202 -- REVIEWED 2026-12-09 DTEST4F: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "T4fs16": DLTester twins of runners of DTEST4F slice 16 (helper h1: run_v156_WIKIGEN, run_dfm_reemit, run_v153_GH18_SYMID), check for check.</summary>
/// <remarks>Twinned list: TWINNED-h1.txt in this folder; parity rows PARITY-h1.tsv; RED proofs RED-h1.tsv. No twin touches a real DB; the symbol-id twin spawns the private engine and pwsh (index_db_diff.ps1). Category T4fs16.</remarks>

interface

implementation

uses
  DLT.T4fs16.Wikigen,
  DLT.T4fs16.DfmReemit,
  DLT.T4fs16.Gh18Symid;

end.
