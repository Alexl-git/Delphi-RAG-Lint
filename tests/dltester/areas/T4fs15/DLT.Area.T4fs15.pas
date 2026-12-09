unit DLT.Area.T4fs15;

/// <summary>Area manifest "T4fs15": DLTester twins of runners of DTEST4F slice 15 helper h2 (1.68/1.69; the python / real-DB / VS Code runners, found to need only the engine and its scratch DB). Twinned list: TWINNED-h2.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call is spawned on scratch fixtures; no twin touches a real database, runs dcc, msbuild, python, node or VS Code. The lane owner unions the h1 / h2 / h3 manifests.</remarks>

interface

implementation

uses
  DLT.T4fs15.StageStallGuard,
  DLT.T4fs15.ReftypeRefs,
  DLT.T4fs15.SelfFieldRefs,
  DLT.T4fs15.PurityEmit,
  DLT.T4fs15.UbaTypedMethodModes,
  DLT.T4fs15.ProptreeAncestryBridge;

end.