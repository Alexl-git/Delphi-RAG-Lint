#Requires -Version 7.3
<#
  run_fieldrepo_regen_plan.ps1 -- builds and runs the regeneration planner tests (lane v164 RG-A, SPEC-db-regeneration
  sections 3, 4, 5.3 and 8 run_fieldrepo_regen_plan / _changes: tests\fieldrepo\regen\plan\RegenPlanTests.dpr): plan files,
  determinism, ASCII + CRLF, plan hash, change ids, BLOCKED data loss, selection, load map, repository round trip,
  plan directory. Pure: no Firebird; a scratch SQLite repository only.
  A MISSING Delphi toolchain or test exe is a FAIL.

  Parameters:
    -Repo       repo root (default: two levels above this script)
    -SkipBuild  run the exe already on disk
#>
[CmdletBinding()]
param([string]$Repo = '',
      [switch]$SkipBuild)
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib\FirebirdEmbed.ps1')
Write-Host '== fieldrepo regen plan tests ==' -ForegroundColor Cyan
$bat = Join-Path $Repo 'build\_build_fieldrepo_regenplan_tests_local.bat'
$bin = Join-Path $Repo 'tests\fieldrepo\regen\plan\RegenPlanTests.exe'
$work = Join-Path ([IO.Path]::GetTempPath()) ('drag-lint-fieldrepo-regenplan-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
$saved = @($env:FIREBIRD, $env:DL_TEST_FB_EMBED)
try {
  if (-not $SkipBuild) {
    if (-not (Test-Path -LiteralPath $bat)) { Write-Host "FIELDREPO REGEN PLAN: FAIL -- build script missing: $bat" -ForegroundColor Red; exit 1 }
    $blog = Join-Path $work 'build.log'
    Start-Process -FilePath cmd.exe -ArgumentList (('/c ' + [char]34 + [char]34 + $bat + [char]34 + ' > ' + [char]34 + $blog + [char]34 + ' 2>&1' + [char]34)) -Wait -NoNewWindow
    $bl = Get-Content -LiteralPath $blog -Raw
    if (($bl -notmatch 'BUILD_EXITCODE=0') -or ($bl -match '\[dcc\w*\] Error|: error ')) {
      Write-Host $bl
      Write-Host 'FIELDREPO REGEN PLAN: FAIL -- the test runner did not build' -ForegroundColor Red
      exit 1
    }
  }
  if (-not (Test-Path -LiteralPath $bin)) { Write-Host "FIELDREPO REGEN PLAN: FAIL -- test exe not found: $bin" -ForegroundColor Red; exit 1 }
  $embed = New-FirebirdEmbed (Join-Path $work 'fb')
  $env:DL_TEST_FB_EMBED = $embed
  if ($embed) { $env:FIREBIRD = $embed }
  $log = Join-Path $work 'run.log'
  & { $ErrorActionPreference = 'Continue'; & $bin *> $log }
  $code = $LASTEXITCODE
  $sum = Select-String -LiteralPath $log -Pattern '^SUMMARY ' | Select-Object -Last 1
  Select-String -LiteralPath $log -Pattern '^FAIL|^SKIP' | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red }
  $skips = @(Select-String -LiteralPath $log -Pattern '^SKIP')
  if (($skips.Count -gt 0) -and $embed) { Write-Host 'FIELDREPO REGEN PLAN: FAIL -- the live section was skipped although Firebird 4 is here' -ForegroundColor Red; exit 1 }
  if ($skips.Count -gt 1) { Write-Host 'FIELDREPO REGEN PLAN: FAIL -- unexpected SKIP lines' -ForegroundColor Red; exit 1 }
  if (-not $sum) { Write-Host 'FIELDREPO REGEN PLAN: FAIL -- no SUMMARY line (the runner crashed)' -ForegroundColor Red; exit 1 }
  Write-Host "  $($sum.Line)"
  if (($code -ne 0) -or ($sum.Line -notmatch 'fail=0\b')) { Write-Host 'FIELDREPO REGEN PLAN: FAIL' -ForegroundColor Red; exit 1 }
  Write-Host 'FIELDREPO REGEN PLAN: PASS' -ForegroundColor Green
  exit 0
} finally {
  $env:FIREBIRD = $saved[0]
  $env:DL_TEST_FB_EMBED = $saved[1]
  try { [IO.Directory]::Delete($work, $true) } catch { Write-Host "note: scratch folder kept: $work" }
}
