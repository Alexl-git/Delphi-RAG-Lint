unit DLT.Area.T5as4;  // dl:ok unit-used-by-no-unit@0001 -- REVIEWED 2026-12-07 DTEST5A: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t5as4": the twins of the slice-4 runners of DTEST5A (tests\autodoc, tests\autofix and tests\callresolve).</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery. The twinned runners are listed in tests\dltester\areas\t5as4\TWINNED.txt.</remarks>

interface

implementation

uses
  DLT.T5as4.BareCallOwnUses,  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-07 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.T5as4.CrossdbExternalTarget,  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-07 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.T5as4.DocReturnsNestedScope,  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-07 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.T5as4.DocStaleParam,  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-07 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.T5as4.DocUnmarkedBlock,  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-07 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.T5as4.DocXmlEscape,  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-07 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.T5as4.DocrulesCatalog,  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-07 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.T5as4.FindCallersBoundWrites,  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-07 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.T5as4.FixNewrules,  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-07 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.T5as4.FixStaleIndexGuard,  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-07 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.T5as4.FixableCatalog,  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-07 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.T5as4.InlineVarCtorBind;  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-07 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)

end.
