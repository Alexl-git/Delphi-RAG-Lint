unit DLT.Area.T2n1;  // dl:ok unit-used-by-no-unit@a231 -- REVIEWED 2026-12-04 DTEST2n: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t2n1": DLTester twins of PowerShell runners (DTEST2n, 1.66: run_v156_UIM .. run_v160_FRREAD_cli). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T2n1.IntStageResumeGuard,  // dl:ok unused-unit-in-uses@4fa4 -- REVIEWED 2026-12-04 DTEST2n: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures
  DLT.T2n1.Frread,
  DLT.T2n1.Frmenu,
  DLT.T2n1.Lintcli,
  DLT.T2n1.FpNoise,
  DLT.T2n1.FpOrm3,
  DLT.T2n1.ResolvePurityChain,
  DLT.T2n1.Vcs1,
  DLT.T2n1.RcWorktreePeers,
  DLT.T2n1.Viewer,
  DLT.T2n1.Wikigen,
  DLT.T2n1.W2frameGuard,
  DLT.T2n1.HoldOwners;

end.
