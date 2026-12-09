unit DLT.Area.T4fs12;  // dl:ok unit-used-by-no-unit@c202 -- REVIEWED 2026-12-09 DTEST4F: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4fs12": DLTester twins of runners of DTEST4F slice 12 (1.68/1.69, under the parity gate): cycles / library / index runners that carried a real library DB or a manifest-bearing engine copy, redesigned onto scratch copies. Twinned list: TWINNED-h1.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call is a spawned process on a scratch DB or a scratch copy of the library; no twin opens a real DB, runs python, node or VS Code.</remarks>

interface

implementation

uses
  DLT.T4fs12.CyclefixRefusalReasons,
  DLT.T4fs12.CyclesPlanLibraryPlatform,
  DLT.T4fs12.CyclesPlanPartbSpeed,
  DLT.T4fs12.ForwardDeclShadow,
  DLT.T4fs12.HoverQnameRowOrder,
  DLT.T4fs12.IndexAllLibraryFirst,
  DLT.T4fs12.IndexProjectNodbSiblingGuard;

end.
