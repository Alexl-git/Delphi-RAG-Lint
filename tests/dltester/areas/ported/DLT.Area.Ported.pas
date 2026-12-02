unit DLT.Area.Ported;  // dl:ok unit-used-by-no-unit@3041 -- REVIEWED 2026-12-02 DTEST0: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "ported": the DTEST0 proof twins of existing PowerShell
/// runners (one fixture class per replaced runner).</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery
/// (PLAN-DTEST 4.2 rule 5). DTEST.1 slices put their twins in their own area folders.</remarks>

interface

implementation

uses
  DLT.Ported.DocCap,  // dl:ok unused-unit-in-uses@30b4 -- REVIEWED 2026-12-02 DTEST0: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Ported.AmbiguousLongReceiver,  // dl:ok unused-unit-in-uses@42c8 -- REVIEWED 2026-12-02 DTEST0: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Ported.RuleLoadParallel;  // dl:ok unused-unit-in-uses@ac3b -- REVIEWED 2026-12-02 DTEST0: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
