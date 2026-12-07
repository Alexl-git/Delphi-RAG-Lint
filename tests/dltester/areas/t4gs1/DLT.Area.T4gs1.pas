unit DLT.Area.T4gs1;

/// <summary>Area manifest "t4gs1": DLTester twins of PowerShell runners (DTEST4G slice 1, 1.68: raise_handle_types .. sql_quoted_identifier (7 runners reassigned from DTEST4B s3)). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T4gs1.RaiseHandleTypes,
  DLT.T4gs1.ReconcileAppliedOutcome,
  DLT.T4gs1.ReconcileOnlySelection,
  DLT.T4gs1.RoutineLocalDecls,
  DLT.T4gs1.ScopedCallsWithLibraryGuard,
  DLT.T4gs1.SqlDollarIdentifier,
  DLT.T4gs1.SqlQuotedIdentifier;

end.
