unit DLT.Area.T2a3;  // dl:ok unit-used-by-no-unit@922e -- REVIEWED 2026-12-03 DTEST2a: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t2a3": DLTester twins of PowerShell runners (DTEST2a helper 3). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T2a3.Butterfly,  // dl:ok unused-unit-in-uses@aeb4 -- REVIEWED 2026-12-03 DTEST2a: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2a3.CalleeGraphOutputs,  // dl:ok unused-unit-in-uses@c573 -- REVIEWED 2026-12-03 DTEST2a: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2a3.CallsPassNoSavepoint,  // dl:ok unused-unit-in-uses@e641 -- REVIEWED 2026-12-03 DTEST2a: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2a3.CapReporting,  // dl:ok unused-unit-in-uses@b93e -- REVIEWED 2026-12-03 DTEST2a: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2a3.CaseDataflow,  // dl:ok unused-unit-in-uses@3b8e -- REVIEWED 2026-12-03 DTEST2a: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2a3.CheckInitFields,  // dl:ok unused-unit-in-uses@aa33 -- REVIEWED 2026-12-03 DTEST2a: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2a3.CheckInitHandlers,  // dl:ok unused-unit-in-uses@c2ae -- REVIEWED 2026-12-18 TESTCONVX: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2a3.CheckInitIntra,  // dl:ok unused-unit-in-uses@5573 -- REVIEWED 2026-12-03 DTEST2a: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2a3.CheckInitMemberwrite,  // dl:ok unused-unit-in-uses@b570 -- REVIEWED 2026-12-03 DTEST2a: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2a3.CheckInitReceiver,  // dl:ok unused-unit-in-uses@6e9e -- REVIEWED 2026-12-03 DTEST2a: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2a3.CheckInitRoots,  // dl:ok unused-unit-in-uses@4af7 -- REVIEWED 2026-12-03 DTEST2a: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2a3.CheckInitSurface,  // dl:ok unused-unit-in-uses@3992 -- REVIEWED 2026-12-03 DTEST2a: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2a3.CheckInitVerdicts,  // dl:ok unused-unit-in-uses@4a99 -- REVIEWED 2026-12-03 DTEST2a: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2a3.CircularUsesDetail,  // dl:ok unused-unit-in-uses@69f5 -- REVIEWED 2026-12-03 DTEST2a: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2a3.CircularUsesMessage,  // dl:ok unused-unit-in-uses@e514 -- REVIEWED 2026-12-03 DTEST2a: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2a3.Hb;  // dl:ok unused-unit-in-uses@e00d -- REVIEWED 2026-12-03 DTEST2a: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.