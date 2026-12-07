unit DLT.Area.T5as1;  // dl:ok unit-used-by-no-unit@0001 -- REVIEWED 2026-12-06 DTEST5A: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t5as1": the twins of the slice-1 runners of DTEST5A (src\tools\data-modules and tests\autodoc).</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery. The twinned runners are listed in tests\dltester\areas\t5as1\TWINNED.txt.</remarks>

interface

implementation

uses
  DLT.T5as1.AdjacentDecls,  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-06 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.T5as1.DocDriftRule,  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-06 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.T5as1.DocExceptionCref,  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-06 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.T5as1.DocExceptionMessage,  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-06 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.T5as1.DocExceptionTransitive,  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-06 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.T5as1.DocExceptionTransitiveWriter,  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-06 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.T5as1.DocExtend,  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-06 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.T5as1.DocOmitEmptyElements,  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-06 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.T5as1.DocOrphanBlock,  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-06 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.T5as1.DocP2Covered,  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-06 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.T5as1.DocDriftWindowMarker,  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-06 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.T5as1.DocFactTerminator,  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-06 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.T5as1.DocP2Hover,  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-06 DTEST5A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.T5as1.Common;  // dl:ok unused-unit-in-uses@0001 -- REVIEWED 2026-12-06 DTEST5A: area manifest: linked so the area builds alone

end.
