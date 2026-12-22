unit DLT.Area.T4cs1;  // dl:ok unit-used-by-no-unit@388d -- REVIEWED 2026-12-06 DTEST4C: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4cs1": DLTester twins of PowerShell runners (DTEST4C slice 1, 1.69). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). The battery-driver twins run pwsh children (the guards test PowerShell scripts); no twin runs dcc or msbuild.</remarks>

interface

implementation

uses
  DLT.T4cs1.BatteryHeartbeatGuard,
  DLT.T4cs1.BatteryLogcountGuard,
  DLT.T4cs1.BatteryPrepareGuard,
  DLT.T4cs1.BatteryPwsh7Guard,
  DLT.T4cs1.BatterySkipVerifiedGuard,
  DLT.T4cs1.BatteryTierGuard,
  DLT.T4cs1.BatteryStderrGuard,
  DLT.T4cs1.BatteryTempGrowthGuard,
  DLT.T4cs1.BatteryTimeoutBudgetGuard,
  DLT.T4cs1.CliFlagAuditHelpSurface,
  DLT.T4cs1.CliNarrowingIsReported,
  DLT.T4cs1.ContextLibraryCalls,
  DLT.T4cs1.CopyTreesitterDllsLocked,
  DLT.T4cs1.DottedLhsUsesScopeGuard,
  DLT.T4cs1.FixUtf8Uses,
  DLT.T4cs1.FollowCyclePlanSelftest;

end.
