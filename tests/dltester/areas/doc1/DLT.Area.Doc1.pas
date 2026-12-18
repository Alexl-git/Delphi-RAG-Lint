unit DLT.Area.Doc1;  // dl:ok unit-used-by-no-unit@899c -- REVIEWED 2026-12-03 DTEST1b: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "doc1": the twins of tests\autodoc\run_*.ps1 (DTEST1b).</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery. The twinned runners are listed in tests\dltester\areas\doc1\TWINNED.txt.</remarks>

interface

implementation

uses
  DLT.Doc1.CalledFromTypeFilter,  // dl:ok unused-unit-in-uses@8e03 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.Doc1.CoveredByDispatch,  // dl:ok unused-unit-in-uses@fe45 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.Doc1.CtorBodyless,  // dl:ok unused-unit-in-uses@c053 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.Doc1.Deprecated,  // dl:ok unused-unit-in-uses@dae1 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.Doc1.DocCap,  // dl:ok unused-unit-in-uses@2bbc -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.Doc1.DocDedupe,  // dl:ok unused-unit-in-uses@20aa -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.Doc1.DriftEngine,  // dl:ok unused-unit-in-uses@b249 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.Doc1.DriftFixOverloads,  // dl:ok unused-unit-in-uses@f232 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.Doc1.DriftInputOnly,  // dl:ok unused-unit-in-uses@c48c -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.Doc1.DriftPrivateMember,  // dl:ok unused-unit-in-uses@7975 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.Doc1.ExceptionRaiseShapes,  // dl:ok unused-unit-in-uses@caac -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.Doc1.ExceptionReraiseVar,  // dl:ok unused-unit-in-uses@ec53 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.Doc1.ExceptionTransitiveCaught,  // dl:ok unused-unit-in-uses@8e41 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.Doc1.Fixpoint,
  DLT.Doc1.Generate,  // dl:ok unused-unit-in-uses@a102 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.Doc1.Idempotent,  // dl:ok unused-unit-in-uses@0124 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.Doc1.IdempotentUnit,  // dl:ok unused-unit-in-uses@07b6 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.Doc1.IntrinsicsNotCalls,  // dl:ok unused-unit-in-uses@64b7 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.Doc1.LeafnameLocalvarCollision,  // dl:ok unused-unit-in-uses@2017 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.Doc1.LegacyPureUntouched,  // dl:ok unused-unit-in-uses@09e1 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.Doc1.MalformedRegionHolds,  // dl:ok unused-unit-in-uses@561c -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.Doc1.Multiline,  // dl:ok unused-unit-in-uses@d41d -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.Doc1.NoFabricatedCallers,  // dl:ok unused-unit-in-uses@2820 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.Doc1.P2Complexity,  // dl:ok unused-unit-in-uses@ba8f -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.Doc1.P2Dfm;  // dl:ok unused-unit-in-uses@51a9 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the units initialization (DUnitX fixture registration)

end.
