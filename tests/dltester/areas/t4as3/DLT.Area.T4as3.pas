unit DLT.Area.T4as3;  // dl:ok unit-used-by-no-unit@2e4a -- REVIEWED 2026-12-07 INT-MERGE2: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4as3": DLTester twins of PowerShell runners (DTEST4A slice 3, 1.68: run_referenced_never_set_receivers .. run_typemap_inline_vars). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call of these twins is a spawned engine (DLT.T4as3.Common, DLT.T4as1.Common).</remarks>

interface

implementation

uses
  DLT.T4as3.ReferencedNeverSetReceivers,
  DLT.T4as3.ReferencedNeverSetRecordMethods,
  DLT.T4as3.ResolveOnlyStaleStampGuard,
  DLT.T4as3.ResolveReasonText,
  DLT.T4as3.ResolveStaleReceiverGuard,
  DLT.T4as3.ResolveUsesMultidb,
  DLT.T4as3.ReturnsOwnerOrder,
  DLT.T4as3.ReviewMarkerCommentSilencedHandler,
  DLT.T4as3.ReviewMarkerPlaceholderHash,
  DLT.T4as3.ReviewMarkerReasonUnreviewed,
  DLT.T4as3.ReviewMarkerStaleAllRules,
  DLT.T4as3.ReviewMarkerTwoComments,
  DLT.T4as3.Schema,
  DLT.T4as3.SelfMemberReceiver,
  DLT.T4as3.StageBeatSurvivesGuard,
  DLT.T4as3.StageProgressGuard,
  DLT.T4as3.StageStreamCountStepGuard,
  DLT.T4as3.TooManyExitPointsExitValue,
  DLT.T4as3.TypemapInlineVars;

end.
