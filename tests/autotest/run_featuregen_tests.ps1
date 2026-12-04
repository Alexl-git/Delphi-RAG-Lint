#Requires -Version 7.3
<#
  run_featuregen_tests.ps1 -- builds and runs the featuregen test runner
  (src\tools\featuregen\tests\FeatureGenTests.dpr). It covers what the retired
  PowerShell registry runners (canonical, cli, families, generate, harvest) covered, plus
  the golden parity of the PowerShell products, the check A-E controls and the website set.

  A MISSING engine, Delphi toolchain or test exe is a FAIL here, never a skip. The tests
  need the engine at third_party\dll-win64\drag-lint.exe (they also name it by its
  main-tree path). Exit 0 only when the summary line reports fail=0 and the process exit
  code is 0.

  Parameters:
    -Repo       repo root (default: two levels above this script)
    -SkipBuild  run the exe already on disk
#>
[CmdletBinding()]
param([string]$Repo = '',
      [switch]$SkipBuild,
      [string]$TestExe = '')
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
$ErrorActionPreference = 'Stop'
Write-Host '== featuregen tests ==' -ForegroundColor Cyan
$bat = Join-Path $Repo 'build\_build_featuregen_tests_local.bat'
$bin = Join-Path $Repo 'src\tools\featuregen\tests\FeatureGenTests.exe'
if ($TestExe) { $bin = $TestExe }   # a stub in the runner's own check (FIX165 item 5); the build step is skipped with it
if ($TestExe) { $SkipBuild = [switch]::new($true) }
$work = Join-Path $env:TEMP "drag-lint-featuregen-tests-$PID"
New-Item -ItemType Directory -Path $work -Force | Out-Null
try {
  if (-not $SkipBuild) {
    if (-not (Test-Path -LiteralPath $bat)) { Write-Host "FEATUREGEN TESTS: FAIL -- build script missing: $bat" -ForegroundColor Red; exit 1 }
    $blog = Join-Path $work 'build.log'
    Start-Process -FilePath cmd.exe -ArgumentList (('/c ' + [char]34 + [char]34 + $bat + [char]34 + ' > ' + [char]34 + $blog + [char]34 + ' 2>&1' + [char]34)) -Wait -NoNewWindow
    $bl = Get-Content -LiteralPath $blog -Raw
    if (($bl -notmatch 'BUILD_EXITCODE=0') -or ($bl -match '\[dcc\w*\] Error|: error ')) {
      Write-Host "FEATUREGEN TESTS: FAIL -- the test runner did not build (log: $blog)" -ForegroundColor Red
      exit 1
    }
  }
  if (-not (Test-Path -LiteralPath $bin)) { Write-Host "FEATUREGEN TESTS: FAIL -- test exe not found: $bin" -ForegroundColor Red; exit 1 }
  $log = Join-Path $work 'run.log'
  & { $ErrorActionPreference = 'Continue'; & $bin *> $log }
  $code = $LASTEXITCODE
  $sum = Select-String -LiteralPath $log -Pattern '^SUMMARY ' | Select-Object -Last 1
  Select-String -LiteralPath $log -Pattern '^FAIL|^SKIP' | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red }
  $skips = @(Select-String -LiteralPath $log -Pattern '^SKIP')
  # FIX165 item 5: the live-surface tests need the plugin index, which is gitignored: a fresh worktree has none. Those SKIPs (and only those,
  # reason 'no plugin index at', which the test exe prints only when the index file is absent) are an honest SKIP -- exit 77, the battery's SKIP --
  # and only when everything else passed; any other SKIP is still a FAIL (a skipped parity test is a vanished regression pin).
  $noIndex = @($skips | Where-Object { $_.Line -match '^SKIP \S+ no plugin index at ' })
  $otherSkips = $skips.Count - $noIndex.Count
  if ($otherSkips -gt 0) { Write-Host ("FEATUREGEN TESTS: FAIL -- $otherSkips SKIP line(s) that are not the absent plugin index: a skipped parity test is a vanished regression pin") -ForegroundColor Red; exit 1 }
  if (-not $sum) { Write-Host 'FEATUREGEN TESTS: FAIL -- no SUMMARY line (the runner crashed)' -ForegroundColor Red; exit 1 }
  Write-Host "  $($sum.Line)"
  if (($code -ne 0) -or ($sum.Line -notmatch 'fail=0\b')) { Write-Host 'FEATUREGEN TESTS: FAIL' -ForegroundColor Red; exit 1 }
  if ($noIndex.Count -gt 0) {
    Write-Host "SKIP: $($noIndex.Count) live-surface test(s) skipped -- no plugin index in this tree (gitignored; build it with a reindex of the plugin project); the rest passed" -ForegroundColor Yellow
    exit 77
  }
  Write-Host 'FEATUREGEN TESTS: PASS' -ForegroundColor Green
  exit 0
} finally {
  if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
}
