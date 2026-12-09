unit DLT.Area.T4fs13;  // dl:ok unit-used-by-no-unit@c202 -- REVIEWED 2026-12-09 DTEST4F: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4fs13": DLTester twins of runners of DTEST4F slice 13 (1.68/1.69, under the strict parity gate): real-DB / library-DB / python / node runners redesigned onto scratch fixture DBs and scratch copies. Helpers h1, h2 and h3; twinned lists: TWINNED-h1.txt, TWINNED-h2.txt, TWINNED-h3.txt (unioned in TWINNED.txt) in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call is a spawned process on a scratch DB or a scratch copy of the library; no twin opens a real DB or runs python, node or VS Code.</remarks>

interface

implementation

uses
  DLT.T4fs13.V152UnwithRows,
  DLT.T4fs13.RfLintFalsePositives,
  DLT.T4fs13.RedundantCastMultiLibrary,
  DLT.T4fs13.TypeatIndexFirst,
  DLT.T4fs13.V1523WorkdirCleanup,
  DLT.T4fs13.ProptreeProgress,
  DLT.T4fs13.V156ConqE2e,
  DLT.T4fs13.QnameRowOrder,
  DLT.T4fs13.ResolveDbsLibraryContract,
  DLT.T4fs13.RulesFixDefaultOn,
  DLT.T4fs13.UnwithDiskProof,
  DLT.T4fs13.UsesPaddedName,
  DLT.T4fs13.V1523CliRetest,
  DLT.T4fs13.PurityShallowLibrary,
  DLT.T4fs13.QueryDeclContains,
  DLT.T4fs13.QueryFrameworkPreference,
  DLT.T4fs13.QueryNameLike,
  DLT.T4fs13.ResolveDbsMissingPath,
  DLT.T4fs13.ShippedDocsPrivatePathsGuard,
  DLT.T4fs13.UnitUsesTargets;

end.