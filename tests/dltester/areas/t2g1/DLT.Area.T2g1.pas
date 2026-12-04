unit DLT.Area.T2g1;  // dl:ok unit-used-by-no-unit@3041 -- REVIEWED 2026-12-03 DTEST2g: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t2g1": DLTester twins of PowerShell runners (DTEST2g, run_migrate_*, run_misleading_*, run_missing_doc_*, run_multiname_*, run_named_arg_*, run_naming_*, run_nested_call_*). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T2g1.MigrateDbs,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2g: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2g1.MigrateGaps,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2g: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2g1.MigrateReports,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2g: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2g1.MigrateSiteGuard,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2g: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2g1.MigrateV12,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2g: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2g1.MisleadingIndentationIfelse,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2g: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2g1.MissingDocImplSection,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2g: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2g1.MultinameFields,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2g: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2g1.NamedArgOwnership,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2g: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2g1.NamedArgReaders,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2g: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2g1.NamingAutofix,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2g: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2g1.NamingFixStalePosition,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2g: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2g1.NamingPrefixAutofix,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2g: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2g1.NestedCallResolution;  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST2g: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
