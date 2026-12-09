unit DLT.Area.T4fs13;  // dl:ok unit-used-by-no-unit@c202 -- REVIEWED 2026-12-09 DTEST4F: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4fs13": DLTester twins of runners of DTEST4F slice 13 (1.68/1.69, under the parity gate): the resolve-dbs / qname / padded-name / unwith / rules-fix / CLI-retest runners that carried a real library DB or a manifest-bearing engine copy, redesigned onto scratch fixtures and scratch copies. Helper 2's units; the lane owner unions the manifests.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call is a spawned process on a scratch DB or a scratch copy of the library; no twin opens a real DB or runs python, node or VS Code.</remarks>

interface

implementation

uses
  DLT.T4fs13.QnameRowOrder,
  DLT.T4fs13.ResolveDbsLibraryContract,
  DLT.T4fs13.RulesFixDefaultOn,
  DLT.T4fs13.UnwithDiskProof,
  DLT.T4fs13.UsesPaddedName,
  DLT.T4fs13.V1523CliRetest;

end.
