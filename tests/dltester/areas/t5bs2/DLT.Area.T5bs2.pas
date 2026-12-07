unit DLT.Area.T5bs2;  // dl:ok unit-used-by-no-unit@7b13 -- REVIEWED 2026-12-06 DTEST5B: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t5bs2": DLTester twins of the tests\lint-project PowerShell runners (DTEST5B slice 2, 1.68). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery. Every engine call of these twins is a spawned engine (DLT.T5bs2.Common).</remarks>

interface

implementation

uses
  DLT.T5bs2.ConvertSelectionEditorWiring,
  DLT.T5bs2.DocDriftExceptionFps,
  DLT.T5bs2.IdentifierCaseMismatch,
  DLT.T5bs2.InitOrderHazard,
  DLT.T5bs2.LhTypes,
  DLT.T5bs2.ManagedClass,
  DLT.T5bs2.ObjleakInterproc,
  DLT.T5bs2.ParameterTypeTooWide,
  DLT.T5bs2.PurityRules,
  DLT.T5bs2.QueryOracle,
  DLT.T5bs2.ReadNeverAssigned,
  DLT.T5bs2.RttiUnavailable,
  DLT.T5bs2.UnusedEnumValue,
  DLT.T5bs2.UnusedGlobal,
  DLT.T5bs2.UnusedPrivate;

end.
