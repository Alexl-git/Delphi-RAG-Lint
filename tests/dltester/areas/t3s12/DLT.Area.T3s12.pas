unit DLT.Area.T3s12;  // dl:ok unit-used-by-no-unit@f453 -- REVIEWED 2026-12-06 DTEST3: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t3s12": DLTester twin of run_with_fix_after_proof.ps1 (DTEST3 slice 12, 1.67; the runner passes the real platform library DB as --library-db, so the twin uses the ONE per-process scratch copy of DLT.T3s5b.Common TT3s5bLib). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runner stays until the twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). The real library DB is never given to an engine; the engine call is a spawned hermetic engine (DLT.T3s1.Common TT3.Go); no twin runs dcc or msbuild.</remarks>

interface

implementation

uses
  DLT.T3s12.WithFixAfterProof;

end.