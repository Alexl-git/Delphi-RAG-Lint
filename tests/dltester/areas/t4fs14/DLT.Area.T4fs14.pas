unit DLT.Area.T4fs14;  // dl:ok unit-used-by-no-unit@c202 -- REVIEWED 2026-12-09 DTEST4F: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4fs14": DLTester twins of runners of DTEST4F slice 14 (1.68/1.69), unioned from helpers h1 (flow/RCG4/index-resume/helper-edges/FTS/overload/stale-library), h2 (index-database runners on scratch fixture DBs read with FireDAC SQLite) and h3 (index/info/refs runners on `sql --json` and a hand SQLite writer). Twinned lists: TWINNED-h1/h2/h3.txt (union TWINNED.txt) in this folder.</summary>
/// <remarks>Check-for-check twins (PARITY gate). The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call is spawned from the private engine on scratch fixtures; no twin touches a real DB or the platform library (a TT3s5bLib scratch copy only), nor runs dcc, msbuild, python, node or VS Code. Category t4fs14.</remarks>

interface

implementation

uses
  DLT.T4fs14.FlowOutArgRules,
  DLT.T4fs14.V167Rcg4Rules,
  DLT.T4fs14.IndexResumePerFile,
  DLT.T4fs14.HelperMethodEdges,
  DLT.T4fs14.FtsTargetedPatch,
  DLT.T4fs14.OverloadImplShape,
  DLT.T4fs14.IndexStaleLibraryGuard,
  DLT.T4fs14.HelperEdges,
  DLT.T4fs14.ImplHeaderTypeRefs,
  DLT.T4fs14.NestedRoutineRefs,
  DLT.T4fs14.IndexPrune,
  DLT.T4fs14.GenericTypeRefRefs,
  DLT.T4fs14.V156Conq,
  DLT.T4fs14.InitDependencyFacts,
  DLT.T4fs14.IndexStampFastPath,
  DLT.T4fs14.FreshDbNotes,
  DLT.T4fs14.InfoVerb,
  DLT.T4fs14.IndexPathRelative,
  DLT.T4fs14.MemberAccessRefs,
  DLT.T4fs14.IndexHalfreadGuard;

end.
