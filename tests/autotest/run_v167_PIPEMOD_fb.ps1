#Requires -Version 7.3
<#
  run_v167_PIPEMOD_fb.ps1 -- lane v167 PIPEMOD-FB (SPEC-PIPEMOD 8.1, 10): builds dl-data-firebird.exe and
  tests\pipemod\firebird\PipeModFirebirdTests.dpr, then runs them on a PRIVATE embedded Firebird 4 (lib\FirebirdEmbed.ps1;
  no server): F = the module through the real protocol (caps, list, describe, count, ordered read with skip, cancel of
  an abandoned read, the S2 write gate WITH its positive control, zero-length / NULL BLOBs, VARCHAR NONE, E_ROW rolls back
  one batch, truncate, a write on a read connection refused, the exe's own hello); T = T-FB-PARITY (one source built
  in-engine and --via-modules through the exe: verify 0 on both, every loaded table's module checksum equal; POSITIVE
  CONTROL: one changed value must make the checksums differ; the two build times are printed).
  The runner fails when a control line is missing or fewer checks passed than expected. Exit 77 = SKIP (no Firebird 4
  on this machine); a missing toolchain or exe is a FAIL.

  Parameters:
    -Repo       repo root (default: two levels above this script)
    -SkipBuild  run the exes already on disk
#>
[CmdletBinding()]
param([string]$Repo = '',
      [switch]$SkipBuild)
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib\FirebirdEmbed.ps1')
Write-Host '== v167 PIPEMOD-FB dl-data-firebird + T-FB-PARITY ==' -ForegroundColor Cyan
$builds = @(
  @{ Bat = (Join-Path $Repo 'src\tools\data-modules\firebird\build_firebird.bat'); Name = 'dl-data-firebird.exe' },
  @{ Bat = (Join-Path $Repo 'tests\pipemod\firebird\build_pipemod_fb_tests.bat'); Name = 'PipeModFirebirdTests.exe' })
$module = Join-Path $Repo 'src\tools\data-modules\firebird\Win64\Debug\dl-data-firebird.exe'
$bin = Join-Path $Repo 'tests\pipemod\firebird\PipeModFirebirdTests.exe'
$expectedPass = 25
$controls = @('PASS F8a ', 'PASS F8b ', 'PASS F8c ', 'PASS F9 ', 'PASS F10b ', 'PASS F13 ', 'PASS T1 ', 'PASS T2 ', 'PASS T3 ', 'PASS T5 ',
  'PASS T4 POSITIVE CONTROL')
$work = Join-Path ([IO.Path]::GetTempPath()) ('drag-lint-v167-pmfb-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
$saved = @($env:FIREBIRD, $env:DL_TEST_FB_EMBED, $env:DL_TEST_FB_MODULE)
try {
  if (-not $SkipBuild) {
    foreach ($b in $builds) {
      if (-not (Test-Path -LiteralPath $b.Bat)) { Write-Host "V167 PIPEMOD-FB: FAIL -- build script missing: $($b.Bat)" -ForegroundColor Red; exit 1 }
      $blog = Join-Path $work ($b.Name + '.build.log')
      Start-Process -FilePath cmd.exe -ArgumentList (('/c ' + [char]34 + [char]34 + $b.Bat + [char]34 + ' > ' + [char]34 + $blog + [char]34 + ' 2>&1' + [char]34)) -Wait -NoNewWindow
      $bl = Get-Content -LiteralPath $blog -Raw
      if (($bl -notmatch 'BUILD_EXITCODE=0') -or ($bl -match '\[dcc\w*\] Error|: error |Fatal: | Error: ')) {
        $bl -split "`n" | Where-Object { $_ -match 'Error|Fatal|BUILD_EXITCODE' } | Select-Object -First 20 | ForEach-Object { Write-Host "  $_" }
        Write-Host "V167 PIPEMOD-FB: FAIL -- $($b.Name) did not build" -ForegroundColor Red
        exit 1
      }
    }
  }
  foreach ($p in @($module, $bin)) {
    if (-not (Test-Path -LiteralPath $p)) { Write-Host "V167 PIPEMOD-FB: FAIL -- not found: $p" -ForegroundColor Red; exit 1 }
  }
  $embed = New-FirebirdEmbed (Join-Path $work 'fb')
  if (-not $embed) { Write-Host 'V167 PIPEMOD-FB: SKIP -- no Firebird 4 on this machine' -ForegroundColor Yellow; exit 77 }
  $env:DL_TEST_FB_EMBED = $embed
  $env:FIREBIRD = $embed
  $env:DL_TEST_FB_MODULE = $module
  $log = Join-Path $work 'run.log'
  & { $ErrorActionPreference = 'Continue'; & $bin *> $log }
  $code = $LASTEXITCODE
  $sum = Select-String -LiteralPath $log -Pattern '^SUMMARY ' | Select-Object -Last 1
  Select-String -LiteralPath $log -Pattern '^FAIL|^SKIP' | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red }
  Select-String -LiteralPath $log -Pattern '^INFO ' | ForEach-Object { Write-Host "  $($_.Line)" }
  if (@(Select-String -LiteralPath $log -Pattern '^SKIP').Count -gt 0) { Write-Host 'V167 PIPEMOD-FB: FAIL -- a section was skipped although Firebird 4 and the module are here' -ForegroundColor Red; exit 1 }
  if (-not $sum) { Write-Host 'V167 PIPEMOD-FB: FAIL -- no SUMMARY line (the runner crashed)' -ForegroundColor Red; exit 1 }
  Write-Host "  $($sum.Line)"
  if (($code -ne 0) -or ($sum.Line -notmatch 'fail=0\b')) { Write-Host 'V167 PIPEMOD-FB: FAIL' -ForegroundColor Red; exit 1 }
  $text = Get-Content -LiteralPath $log -Raw
  foreach ($c in $controls) {
    if (-not $text.Contains($c)) { Write-Host "V167 PIPEMOD-FB: FAIL -- control line missing: $c" -ForegroundColor Red; exit 1 }
  }
  $passes = @(Select-String -LiteralPath $log -Pattern '^PASS ').Count
  if ($passes -lt $expectedPass) { Write-Host "V167 PIPEMOD-FB: FAIL -- only $passes PASS line(s), expected $expectedPass" -ForegroundColor Red; exit 1 }
  $left = @(Get-Process dl-data-firebird -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $module })
  if ($left.Count -gt 0) { Write-Host "V167 PIPEMOD-FB: FAIL -- $($left.Count) dl-data-firebird process(es) outlived the tests" -ForegroundColor Red; exit 1 }
  Write-Host 'V167 PIPEMOD-FB: PASS' -ForegroundColor Green
  exit 0
} finally {
  $env:FIREBIRD = $saved[0]
  $env:DL_TEST_FB_EMBED = $saved[1]
  $env:DL_TEST_FB_MODULE = $saved[2]
  try { [IO.Directory]::Delete($work, $true) } catch { Write-Host "note: scratch folder kept: $work" }
}
