unit DLT.Area.T4fs9;  // dl:ok unit-used-by-no-unit@c202 -- REVIEWED 2026-12-09 DTEST4F: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4fs9": DLTester twins of runners of DTEST4F slice 9 (1.68/1.69, under the parity gate; helper h1: the engine-contract / node / python / real-DB runners redesigned onto scratch fixture DBs). Twinned list: TWINNED-h1.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call is spawned; no twin touches a real DB, runs dcc, msbuild, python, node or VS Code.</remarks>

interface

implementation

uses
  DLT.T4fs9.PostEditHookGuard,
  DLT.T4fs9.V151NarrowNarrowParam,
  DLT.T4fs9.UsagesJsonAlias,
  DLT.T4fs9.V152BkTailsEng,
  DLT.T4fs9.SharedMarkerUnjudged,
  DLT.T4fs9.ReadonlyVerbs;

end.
