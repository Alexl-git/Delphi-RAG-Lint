#Requires -Version 7.3
<#
  run_v162_GRIDPROP.ps1 -- the Write to Grid diff dialog (drag-lint 1.62 lane GRIDPROP, owner Q162-5 B extended):
  tests\plugin\gridprop\GridPropDiffModelTests.dpr on DragLint.Plugin.GridPropDiff.Model / .Form and the plans of
  DRagLint.FieldRepo.GridWrite (--columns). P10: the DFM text the dialog composes from the ticked hunks equals the bytes
  ApplyGridWrite writes, for every tick combination; the model's tick rules (inserts ticked, property rows not, blocked
  never, requires both ways); the dialog loads its DFM and follows the ticks. The engine side (plans, JSON, the CLI,
  the written form loads) is run_v160_FRWRITE.ps1.

  A MISSING toolchain or test exe is a FAIL, never a skip. Exit 0 only when every case passes.
  Parameters: -Repo (default: two levels above this script)
#>
[CmdletBinding()]
param([string]$Repo = '')
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
$ErrorActionPreference = 'Stop'
Write-Host '== v162 GRIDPROP: the Write to Grid diff dialog ==' -ForegroundColor Cyan
$bat = Join-Path $Repo 'build\_build_plugin_gridprop_tests_local.bat'
$work = Join-Path $env:TEMP "drag-lint-v162-gridprop-$PID"
[IO.Directory]::CreateDirectory($work) | Out-Null
try {
  if (-not (Test-Path -LiteralPath $bat)) { Write-Host "V162 GRIDPROP: FAIL -- build script missing: $bat" -ForegroundColor Red; exit 1 }
  $blog = Join-Path $work 'build.log'
  Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $bat + '" "' + $work + '" > "' + $blog + '" 2>&1"') -Wait -NoNewWindow
  $bl = Get-Content -LiteralPath $blog -Raw
  if (($bl -notmatch 'BUILD_EXITCODE=0') -or ($bl -match '\[dcc\w*\] Error|: error |Fatal:')) { Write-Host "V162 GRIDPROP: FAIL -- the test runner did not build (log: $blog)" -ForegroundColor Red; exit 1 }
  $bin = Join-Path $work 'GridPropDiffModelTests.exe'
  if (-not (Test-Path -LiteralPath $bin)) { Write-Host "V162 GRIDPROP: FAIL -- test exe not found: $bin" -ForegroundColor Red; exit 1 }
  $log = Join-Path $work 'run.log'
  & { $ErrorActionPreference = 'Continue'; & $bin $Repo *> $log }
  $code = $LASTEXITCODE
  Get-Content -LiteralPath $log | ForEach-Object { Write-Host "  $_" -ForegroundColor (@('Green', 'Red')[[int]($_ -match '^FAIL')]) }
  $sum = Select-String -LiteralPath $log -Pattern '^SUMMARY ' | Select-Object -Last 1
  if (@(Select-String -LiteralPath $log -Pattern '^SKIP').Count -gt 0) { Write-Host 'V162 GRIDPROP: FAIL -- a SKIP line' -ForegroundColor Red; exit 1 }
  if (-not $sum) { Write-Host 'V162 GRIDPROP: FAIL -- no SUMMARY line (the runner crashed)' -ForegroundColor Red; exit 1 }
  if (($code -ne 0) -or ($sum.Line -notmatch 'fail=0\b') -or ($sum.Line -notmatch 'pass=(1[5-9]|[2-9]\d)\b')) { Write-Host "V162 GRIDPROP: FAIL ($($sum.Line))" -ForegroundColor Red; exit 1 }
  Write-Host "V162 GRIDPROP: PASS ($($sum.Line))" -ForegroundColor Green
  exit 0
} finally {
  if (Test-Path -LiteralPath $work) { [IO.Directory]::Delete($work, $true) }
}
