unit DLT.Area.T220psfhelp;  // dl:ok unit-used-by-no-unit@ba18 -- area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t220psfhelp": DLTester twins of the PowerShell runners that test a PowerShell HELPER script (wave 2.2, lane PSFHELP). The twins spawn the helper (owner ruling 2026-12-21, tests\dltester\parity\PWSH-SPAWN-ALLOWED.txt). Twinned list: TWINNED.txt in this folder.</summary>

interface

implementation

uses
  DLT.T220psfhelp.EncodingGuardPs51Parity,
  DLT.T220psfhelp.EncodingGuardBareCr,
  DLT.T220psfhelp.EngineCompanionsGuard,
  DLT.T220psfhelp.DeployedEngineStageGuard,
  DLT.T220psfhelp.DocsSurfaceHarvestLib,
  DLT.T220psfhelp.ExeStartHintGuard,
  DLT.T220psfhelp.EngineHoldGuard,
  DLT.T220psfhelp.ExeStamp,
  DLT.T220psfhelp.ExeFreshnessGuard,
  DLT.T220psfhelp.EngineCompanionDllsGuard,
  DLT.T220psfhelp.DefaultEngineFallbackGuard,
  DLT.T220psfhelp.ParadoxRunnerGate;

end.
