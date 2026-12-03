unit DLT.Area.CallResolve;  // dl:ok unit-used-by-no-unit@3041 -- REVIEWED 2026-12-03 DTEST1a: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "callresolve": the twins of tests\callresolve\run_*.ps1 (DTEST1a).</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).
/// The twinned runners are listed in tests\dltester\areas\callresolve\TWINNED.txt.</remarks>

interface

implementation

uses
  DLT.CR.UnitVarArrayHeadBind,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1a: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.CR.CalledFromResolved,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1a: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.CR.ReceiverQualifiedCrossUnit,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1a: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.CR.CallPath,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1a: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.CR.AmbiguousCalls,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1a: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.CR.X4rDprReceiver,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1a: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.CR.GenericConstraintTypeuse,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1a: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.CR.FindCallees,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1a: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.CR.ChainSteppedNoTypeFallback,  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1a: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.CR.ResolveTargets;  // dl:ok unused-unit-in-uses@a1c4 -- REVIEWED 2026-12-03 DTEST1a: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
