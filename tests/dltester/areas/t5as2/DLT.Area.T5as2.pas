unit DLT.Area.T5as2;  // dl:ok unit-used-by-no-unit@t5as -- REVIEWED 2026-12-06 DTEST5A: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t5as2": DLTester twins of PowerShell runners (DTEST5A slice 2, 1.68: tests\autodoc run_doc_p3_* decay .. provenance). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T5as2.Decay,
  DLT.T5as2.DecayRouting,
  DLT.T5as2.DriftFixable,
  DLT.T5as2.EmptyTags,
  DLT.T5as2.Guards,
  DLT.T5as2.HarvestBoundary,
  DLT.T5as2.HarvestDrift,
  DLT.T5as2.HarvestImpl,
  DLT.T5as2.HarvestScan,
  DLT.T5as2.IdempotentEdgecases,
  DLT.T5as2.MarkedEdit,
  DLT.T5as2.MarkedProseSurvives,
  DLT.T5as2.ParamStructure,
  DLT.T5as2.Provenance;

end.
