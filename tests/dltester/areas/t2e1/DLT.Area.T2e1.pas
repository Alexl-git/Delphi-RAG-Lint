unit DLT.Area.T2e1;  // dl:ok unit-used-by-no-unit@3041 -- REVIEWED 2026-12-03 DTEST2e: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t2e1": DLTester twins of PowerShell runners (DTEST2e). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T2e1.DocumentGluedBlockSkips, // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2e: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2e1.DocumentQnameAllOverloads, // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2e: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2e1.DocumentTwoDeclsOneLine, // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2e: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2e1.DpkProjectTarget, // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2e: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2e1.DprOwnCalls, // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2e: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2e1.DprUsesIgnoresComments, // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2e: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2e1.Ex3LintUsesInclude, // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2e: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2e1.Ex3ProjectFacts, // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2e: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2e1.ExportsClauseRefs, // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2e: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2e1.ExtractorMultiNameFields, // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2e: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2e1.FileIncludesNoReader, // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2e: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2e1.FindCallersJsonOneDocument, // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2e: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2e1.FindCallersNoDuplicateSites, // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2e: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2e1.FunctionResultOwnNameMethod, // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2e: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2e1.FunctionResultWhileTrueExit, // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2e: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2e1.HeavyInitLongReceiver; // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2e: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
