unit DLT.Area.T5cs2;  // dl:ok unit-used-by-no-unit@d721 -- REVIEWED 2026-12-07 DTEST5C: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t5cs2": DLTester twins of PowerShell runners (DTEST5C slice 2, 1.69). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Engine calls are spawned engines (DLT.T3s1.Common TT3); the runner-compiled console test programs are linked into DLTester1 (the DLTester build is the shared compiler gate) and run in-process.</remarks>

interface

implementation

uses
  DLT.T5cs2.BuildLocal,
  DLT.T5cs2.EnumHelperCli,
  DLT.T5cs2.EnumHelperTests,
  DLT.T5cs2.ExtractMethod,
  DLT.T5cs2.LegacyCliFixtures,
  DLT.T5cs2.ProjectChecks,
  DLT.T5cs2.Profile,
  DLT.T5cs2.ReviewMarker,
  DLT.T5cs2.RuleCatalog,
  DLT.T5cs2.Sarif,
  DLT.T5cs2.SearchParse,
  DLT.T5cs2.SyntaxCount,
  DLT.T5cs2.TextEdit,
  DLT.T5cs2.Tolerance;

end.
