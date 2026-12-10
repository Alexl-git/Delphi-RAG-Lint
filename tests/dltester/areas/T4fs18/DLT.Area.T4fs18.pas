unit DLT.Area.T4fs18;  // dl:ok unit-used-by-no-unit@c202 -- REVIEWED 2026-12-09 DTEST4F: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "T4fs18": DLTester twins of runners of DTEST4F slice 18 (1.68, under the parity gate), helper 3: the 1.56 runners run_v156_EXTB2_exc, _G24R, _G47, _G51, _GLYPH and _HB4 that carried a base-engine arm, a spawned control runner or a real DB. Twinned list: TWINNED-h3.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call is a spawned process on a scratch DB; no twin touches a real DB, runs dcc, msbuild, python, node or VS Code. The lane owner unions the manifests of the helpers.</remarks>

interface

implementation

uses
  DLT.T4fs18.V156ExtB2Exc,
  DLT.T4fs18.V156G24R,
  DLT.T4fs18.V156G47,
  DLT.T4fs18.V156G51,
  DLT.T4fs18.V156Glyph,
  DLT.T4fs18.V156Hb4;

end.