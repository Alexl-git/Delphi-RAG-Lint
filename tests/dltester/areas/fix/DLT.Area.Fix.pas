unit DLT.Area.Fix;  // dl:ok unit-used-by-no-unit@3041 -- REVIEWED 2026-12-03 DTEST1b: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "fix": DLTester twins of tests\autofix, tests\refactor and tests\heritage runners (DTEST1b).</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).
/// The twinned runners are listed in tests\dltester\areas\fix\TWINNED.txt.</remarks>

interface

implementation

uses
  DLT.Fix.Ancestry,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.AppliedAccounting,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.Declines,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.ExtractMethod,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.FindUnit,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.FixSingle,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.Fixtures,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.FixUnit,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.Heritage,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.MissingDocFix,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.OverlapDeferred,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.Project,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.RespectsConfig,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.RiskyTag,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.SafeDelete,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.SarifNote,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.StoreFixes,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.TypeAware,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.TypeCat,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.UnusedLocal,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.V151WidScmFixers,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.VirtCtor;  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.