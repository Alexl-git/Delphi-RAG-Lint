unit DLT.Area.D2b1;  // dl:ok unit-used-by-no-unit@ea49 -- REVIEWED 2026-12-04 DLINT: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "d2b1": DLTester twins of PowerShell runners (DTEST2b helper 1). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.D2b1.DcFp152b,  // dl:ok unused-unit-in-uses@d983 -- REVIEWED 2026-12-03 DTEST2b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.D2b1.DeadStoreOverwrittenInTry,  // dl:ok unused-unit-in-uses@dc6a -- REVIEWED 2026-12-03 DTEST2b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.D2b1.DeepExprStack,  // dl:ok unused-unit-in-uses@a13e -- REVIEWED 2026-12-18 TESTCONVAK: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.D2b1.DeepNestingElseForms,  // dl:ok unused-unit-in-uses@5715 -- REVIEWED 2026-12-03 DTEST2b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.D2b1.DefasgnGenMemo,  // dl:ok unused-unit-in-uses@07be -- REVIEWED 2026-12-03 DTEST2b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.D2b1.DefaultSectionVisibility,  // dl:ok unused-unit-in-uses@6bbf -- REVIEWED 2026-12-03 DTEST2b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.D2b1.DepsReport,  // dl:ok unused-unit-in-uses@3182 -- REVIEWED 2026-12-03 DTEST2b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.D2b1.DerefCallReceiverRefs,  // dl:ok unused-unit-in-uses@2b67 -- REVIEWED 2026-12-03 DTEST2b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.D2b1.DescendantsAliasHop,  // dl:ok unused-unit-in-uses@fc26 -- REVIEWED 2026-12-03 DTEST2b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.D2b1.DfmEventBindingEncoding,  // dl:ok unused-unit-in-uses@6ec8 -- REVIEWED 2026-12-03 DTEST2b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.D2b1.DfmEventHandlerMissing,  // dl:ok unused-unit-in-uses@ca39 -- REVIEWED 2026-12-03 DTEST2b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.D2b1.DfmNonasciiIdentifier,  // dl:ok unused-unit-in-uses@a277 -- REVIEWED 2026-12-03 DTEST2b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.D2b1.DfmObjectTypeIsSearchable,  // dl:ok unused-unit-in-uses@7eef -- REVIEWED 2026-12-03 DTEST2b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.D2b1.DfmPasswordEditUnmasked,  // dl:ok unused-unit-in-uses@b773 -- REVIEWED 2026-12-03 DTEST2b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.D2b1.DfmPropAllValueKinds;  // dl:ok unused-unit-in-uses@89c7 -- REVIEWED 2026-12-03 DTEST2b: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
