#Requires -Version 7.3
<#
  run_v165_RG_B.ps1 -- builds and runs the regen-build tests (lane v165 RG-B, RG-PUMP; SPEC-db-regeneration sections 4,
  5 and 8: tests\fieldrepo\regen\build\RegenBuildTests.dpr): the pure plan-directory reader, SQL split, refusals,
  journal, seed CSV and the row pump over fakes; then on a PRIVATE embedded Firebird 4 (lib\FirebirdEmbed.ps1; no
  server): a source from tests\fieldrepo\regen\verify\source.sql, a plan, dry run, the build with every row count equal
  and verify 0 findings, the refusals, the POSITIVE CONTROLS (a sink that loses a row, a sink that changes a value --
  each must make the build fail), --discard, a selected drop-column, a seed table, the source unchanged.
  The runner itself fails when a positive control line is missing or fewer checks passed than expected, so a test that
  stops checking cannot pass. A MISSING toolchain or test exe is a FAIL; the only allowed SKIP is the live section L on
  a machine without Firebird 4.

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
Write-Host '== v165 RG-B regen-build tests ==' -ForegroundColor Cyan
$bat = Join-Path $Repo 'build\_build_fieldrepo_regenbuild_tests_local.bat'
$bin = Join-Path $Repo 'tests\fieldrepo\regen\build\RegenBuildTests.exe'
$expectedPass = 55
$controls = @('PASS L16 POSITIVE CONTROL', 'PASS L20 POSITIVE CONTROL', 'PASS L9 ', 'PASS L14 ', 'PASS L25 ', 'PASS L26 ', 'PASS L28 ', 'PASS L29 ', 'PASS L30 ')
$work = Join-Path ([IO.Path]::GetTempPath()) ('drag-lint-v165-rgb-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
$saved = @($env:FIREBIRD, $env:DL_TEST_FB_EMBED)
try {
  if (-not $SkipBuild) {
    if (-not (Test-Path -LiteralPath $bat)) { Write-Host "V165 RG-B: FAIL -- build script missing: $bat" -ForegroundColor Red; exit 1 }
    $blog = Join-Path $work 'build.log'
    Start-Process -FilePath cmd.exe -ArgumentList (('/c ' + [char]34 + [char]34 + $bat + [char]34 + ' > ' + [char]34 + $blog + [char]34 + ' 2>&1' + [char]34)) -Wait -NoNewWindow
    $bl = Get-Content -LiteralPath $blog -Raw
    if (($bl -notmatch 'BUILD_EXITCODE=0') -or ($bl -match '\[dcc\w*\] Error|: error |Fatal: ')) {
      $bl -split "`n" | Where-Object { $_ -match 'Error|Fatal|BUILD_EXITCODE' } | Select-Object -First 20 | ForEach-Object { Write-Host "  $_" }
      Write-Host 'V165 RG-B: FAIL -- the test runner did not build' -ForegroundColor Red
      exit 1
    }
  }
  if (-not (Test-Path -LiteralPath $bin)) { Write-Host "V165 RG-B: FAIL -- test exe not found: $bin" -ForegroundColor Red; exit 1 }
  $embed = New-FirebirdEmbed (Join-Path $work 'fb')
  $env:DL_TEST_FB_EMBED = $embed
  if ($embed) { $env:FIREBIRD = $embed }
  $log = Join-Path $work 'run.log'
  & { $ErrorActionPreference = 'Continue'; & $bin *> $log }
  $code = $LASTEXITCODE
  $sum = Select-String -LiteralPath $log -Pattern '^SUMMARY ' | Select-Object -Last 1
  Select-String -LiteralPath $log -Pattern '^FAIL|^SKIP' | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red }
  $skips = @(Select-String -LiteralPath $log -Pattern '^SKIP')
  if (($skips.Count -gt 0) -and $embed) { Write-Host 'V165 RG-B: FAIL -- the live section was skipped although Firebird 4 is here' -ForegroundColor Red; exit 1 }
  if (-not $sum) { Write-Host 'V165 RG-B: FAIL -- no SUMMARY line (the runner crashed)' -ForegroundColor Red; exit 1 }
  Write-Host "  $($sum.Line)"
  if (($code -ne 0) -or ($sum.Line -notmatch 'fail=0\b')) { Write-Host 'V165 RG-B: FAIL' -ForegroundColor Red; exit 1 }
  if ($embed) {
    $text = Get-Content -LiteralPath $log -Raw
    foreach ($c in $controls) {
      if (-not $text.Contains($c)) { Write-Host "V165 RG-B: FAIL -- positive control / refusal line missing: $c" -ForegroundColor Red; exit 1 }
    }
    $passes = @(Select-String -LiteralPath $log -Pattern '^PASS ').Count
    if ($passes -lt $expectedPass) { Write-Host "V165 RG-B: FAIL -- only $passes PASS line(s), expected $expectedPass" -ForegroundColor Red; exit 1 }
  }
  Write-Host 'V165 RG-B: PASS' -ForegroundColor Green
  exit 0
} finally {
  $env:FIREBIRD = $saved[0]
  $env:DL_TEST_FB_EMBED = $saved[1]
  try { [IO.Directory]::Delete($work, $true) } catch { Write-Host "note: scratch folder kept: $work" }
}
