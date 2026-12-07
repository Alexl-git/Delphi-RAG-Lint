unit DLT.Area.T5cs2;

/// <summary>Area manifest "t5cs2": DLTester twins of PowerShell runners (DTEST5C slice 2, 1.69). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Engine calls are spawned engines (DLT.T3s1.Common TT3); the runner-compiled console test programs are linked into DLTester1 (the DLTester build is the shared compiler gate) and run in-process.</remarks>

interface

implementation

uses
  DLT.T5cs2.BuildLocal,  // dl:ok unused-unit-in-uses@c2e8 -- REVIEWED 2026-12-07 DTEST5C-LINT: area manifest by design: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T5cs2.EnumHelperCli,  // dl:ok unused-unit-in-uses@0cfb -- REVIEWED 2026-12-07 DTEST5C-LINT: area manifest by design: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T5cs2.EnumHelperTests,  // dl:ok unused-unit-in-uses@27a6 -- REVIEWED 2026-12-07 DTEST5C-LINT: area manifest by design: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T5cs2.ExtractMethod,  // dl:ok unused-unit-in-uses@38b8 -- REVIEWED 2026-12-07 DTEST5C-LINT: area manifest by design: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T5cs2.LegacyCliFixtures,  // dl:ok unused-unit-in-uses@9f45 -- REVIEWED 2026-12-07 DTEST5C-LINT: area manifest by design: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T5cs2.ProjectChecks,  // dl:ok unused-unit-in-uses@feb5 -- REVIEWED 2026-12-07 DTEST5C-LINT: area manifest by design: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T5cs2.Profile,  // dl:ok unused-unit-in-uses@d436 -- REVIEWED 2026-12-07 DTEST5C-LINT: area manifest by design: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T5cs2.ReviewMarker,  // dl:ok unused-unit-in-uses@b914 -- REVIEWED 2026-12-07 DTEST5C-LINT: area manifest by design: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T5cs2.RuleCatalog,  // dl:ok unused-unit-in-uses@13ce -- REVIEWED 2026-12-07 DTEST5C-LINT: area manifest by design: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T5cs2.Sarif,  // dl:ok unused-unit-in-uses@91d1 -- REVIEWED 2026-12-07 DTEST5C-LINT: area manifest by design: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T5cs2.SearchParse,  // dl:ok unused-unit-in-uses@d8e4 -- REVIEWED 2026-12-07 DTEST5C-LINT: area manifest by design: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T5cs2.SyntaxCount,  // dl:ok unused-unit-in-uses@3ca9 -- REVIEWED 2026-12-07 DTEST5C-LINT: area manifest by design: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T5cs2.TextEdit,  // dl:ok unused-unit-in-uses@153a -- REVIEWED 2026-12-07 DTEST5C-LINT: area manifest by design: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T5cs2.Tolerance;  // dl:ok unused-unit-in-uses@c1e2 -- REVIEWED 2026-12-07 DTEST5C-LINT: area manifest by design: linked for the unit's initialization (DUnitX fixture registration)

end.
