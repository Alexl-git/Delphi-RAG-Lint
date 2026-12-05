unit DLT.Area.Fix;  // dl:ok unit-used-by-no-unit@7b25 -- REVIEWED 2026-12-03 DTEST1b: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "fix": DLTester twins of tests\autofix, tests\refactor and tests\heritage runners (DTEST1b).</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).
/// The twinned runners are listed in tests\dltester\areas\fix\TWINNED.txt.</remarks>

interface

implementation

uses
  DLT.Fix.Ancestry,  // dl:ok unused-unit-in-uses@1ae9 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.AppliedAccounting,  // dl:ok unused-unit-in-uses@fd92 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.Declines,  // dl:ok unused-unit-in-uses@4c44 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.ExtractMethod,  // dl:ok unused-unit-in-uses@7286 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.FindUnit,  // dl:ok unused-unit-in-uses@204a -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.FixSingle,  // dl:ok unused-unit-in-uses@8444 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.Fixtures,  // dl:ok unused-unit-in-uses@87e0 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.FixUnit,  // dl:ok unused-unit-in-uses@78ec -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.Heritage,  // dl:ok unused-unit-in-uses@cbf0 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.MissingDocFix,  // dl:ok unused-unit-in-uses@bb98 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.OverlapDeferred,  // dl:ok unused-unit-in-uses@a9d0 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.Project,  // dl:ok unused-unit-in-uses@20f0 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.RespectsConfig,  // dl:ok unused-unit-in-uses@8fef -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.RiskyTag,  // dl:ok unused-unit-in-uses@d811 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.SafeDelete,  // dl:ok unused-unit-in-uses@c8bc -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.SarifNote,  // dl:ok unused-unit-in-uses@a460 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.StoreFixes,  // dl:ok unused-unit-in-uses@20d2 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.TypeAware,  // dl:ok unused-unit-in-uses@1b8a -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.TypeCat,  // dl:ok unused-unit-in-uses@de8a -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.UnusedLocal,  // dl:ok unused-unit-in-uses@2dcf -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.V151WidScmFixers,  // dl:ok unused-unit-in-uses@591c -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.V167AutofixDcc,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-04 v167 AUTOFIX-FIX: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.V167Rcf2,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-05 v167 RC-F2: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Fix.VirtCtor;  // dl:ok unused-unit-in-uses@6e5c -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.