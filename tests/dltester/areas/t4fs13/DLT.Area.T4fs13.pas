unit DLT.Area.T4fs13;  // dl:ok unit-used-by-no-unit@c202 -- REVIEWED 2026-12-09 DTEST4F: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4fs13": DLTester twins of runners of DTEST4F slice 13 helper h1 (1.68/1.69; real-DB / python / node runners redesigned onto scratch fixture DBs under the strict parity gate). Twinned list: TWINNED-h1.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery. Every engine call is spawned; no twin touches a real DB or runs dcc, msbuild, python, node or VS Code.</remarks>

interface

implementation

uses
  DLT.T4fs13.V152UnwithRows,
  DLT.T4fs13.RfLintFalsePositives,
  DLT.T4fs13.RedundantCastMultiLibrary,
  DLT.T4fs13.TypeatIndexFirst,
  DLT.T4fs13.V1523WorkdirCleanup,
  DLT.T4fs13.ProptreeProgress,
  DLT.T4fs13.V156ConqE2e;

end.
