unit DLT.Area.T5as2;  // dl:ok unit-used-by-no-unit@fb36 -- REVIEWED 2026-12-07 DTEST5A: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t5as2": DLTester twins of PowerShell runners (DTEST5A slice 2, 1.68: tests\autodoc run_doc_p3_* decay .. provenance). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T5as2.Decay,  // dl:ok unused-unit-in-uses@ab56 -- REVIEWED 2026-12-07 DTEST5A: area manifest: the unit is linked for its initialization-time fixture registration
  DLT.T5as2.DecayRouting,  // dl:ok unused-unit-in-uses@be7c -- REVIEWED 2026-12-07 DTEST5A: area manifest: the unit is linked for its initialization-time fixture registration
  DLT.T5as2.DriftFixable,  // dl:ok unused-unit-in-uses@24e4 -- REVIEWED 2026-12-07 DTEST5A: area manifest: the unit is linked for its initialization-time fixture registration
  DLT.T5as2.EmptyTags,  // dl:ok unused-unit-in-uses@46d2 -- REVIEWED 2026-12-07 DTEST5A: area manifest: the unit is linked for its initialization-time fixture registration
  DLT.T5as2.Guards,  // dl:ok unused-unit-in-uses@5c3e -- REVIEWED 2026-12-07 DTEST5A: area manifest: the unit is linked for its initialization-time fixture registration
  DLT.T5as2.HarvestBoundary,  // dl:ok unused-unit-in-uses@56e3 -- REVIEWED 2026-12-07 DTEST5A: area manifest: the unit is linked for its initialization-time fixture registration
  DLT.T5as2.HarvestDrift,  // dl:ok unused-unit-in-uses@e082 -- REVIEWED 2026-12-07 DTEST5A: area manifest: the unit is linked for its initialization-time fixture registration
  DLT.T5as2.HarvestImpl,  // dl:ok unused-unit-in-uses@b7ba -- REVIEWED 2026-12-07 DTEST5A: area manifest: the unit is linked for its initialization-time fixture registration
  DLT.T5as2.HarvestScan,  // dl:ok unused-unit-in-uses@0d92 -- REVIEWED 2026-12-07 DTEST5A: area manifest: the unit is linked for its initialization-time fixture registration
  DLT.T5as2.IdempotentEdgecases,  // dl:ok unused-unit-in-uses@fe0f -- REVIEWED 2026-12-07 DTEST5A: area manifest: the unit is linked for its initialization-time fixture registration
  DLT.T5as2.MarkedEdit,  // dl:ok unused-unit-in-uses@a314 -- REVIEWED 2026-12-07 DTEST5A: area manifest: the unit is linked for its initialization-time fixture registration
  DLT.T5as2.MarkedProseSurvives,  // dl:ok unused-unit-in-uses@859d -- REVIEWED 2026-12-07 DTEST5A: area manifest: the unit is linked for its initialization-time fixture registration
  DLT.T5as2.ParamStructure,  // dl:ok unused-unit-in-uses@4b7f -- REVIEWED 2026-12-07 DTEST5A: area manifest: the unit is linked for its initialization-time fixture registration
  DLT.T5as2.Provenance;  // dl:ok unused-unit-in-uses@fed9 -- REVIEWED 2026-12-07 DTEST5A: area manifest: the unit is linked for its initialization-time fixture registration

end.
