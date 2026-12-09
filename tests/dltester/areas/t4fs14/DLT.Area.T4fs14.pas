unit DLT.Area.T4fs14;  // dl:ok unit-used-by-no-unit@c202 -- REVIEWED 2026-12-09 DTEST4F: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4fs14": DLTester twins of runners of DTEST4F slice 14, helper h2 (1.68/1.69; index-database runners redesigned onto scratch fixture DBs read with FireDAC SQLite instead of the runners' sqlite3.dll). Twinned list: TWINNED-h2.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call is spawned or run through the DLT engine seam; no twin touches a real DB, runs dcc, msbuild, python, node or VS Code.</remarks>

interface

implementation

uses
  DLT.T4fs14.HelperEdges,
  DLT.T4fs14.ImplHeaderTypeRefs,
  DLT.T4fs14.NestedRoutineRefs,
  DLT.T4fs14.IndexPrune,
  DLT.T4fs14.GenericTypeRefRefs,
  DLT.T4fs14.V156Conq;

end.
