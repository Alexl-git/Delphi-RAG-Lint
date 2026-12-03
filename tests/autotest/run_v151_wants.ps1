<#
  run_v151_wants.ps1 -- builds and runs tests\V151WantsTests.dpr (lane FIX165 item 4): TV151ProjectCtx.Wants honours the config
  (--disable / --enable) and the run's rule filter (RuleKept), not only --rule. Positive controls W5, W8 (the other rules stay
  wanted). A missing toolchain or test exe is a FAIL.
  Parameters: -Repo repo root (default: two levels above this script), -SkipBuild run the exe already on disk.
#>
[CmdletBinding()]
param([string]$Repo = '',
      [switch]$SkipBuild)
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
$ErrorActionPreference = 'Stop'
Write-Host '== v151 Wants tests ==' -ForegroundColor Cyan
$bat = Join-Path $Repo 'build\_build_v151_wants_tests_local.bat'
$bin = Join-Path $Repo 'tests\V151WantsTests.exe'
$work = Join-Path ([IO.Path]::GetTempPath()) ('drag-lint-v151wants-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
try {
  if (-not $SkipBuild) {
    if (-not (Test-Path -LiteralPath $bat)) { Write-Host "V151 WANTS: FAIL -- build script missing: $bat" -ForegroundColor Red; exit 1 }
    $blog = Join-Path $work 'build.log'
    Start-Process -FilePath cmd.exe -ArgumentList (('/c ' + [char]34 + [char]34 + $bat + [char]34 + ' > ' + [char]34 + $blog + [char]34 + ' 2>&1' + [char]34)) -Wait -NoNewWindow
    $bl = Get-Content -LiteralPath $blog -Raw
    if (($bl -notmatch 'BUILD_EXITCODE=0') -or ($bl -match '\[dcc\w*\] Error|: error ')) { Write-Host $bl; Write-Host 'V151 WANTS: FAIL -- the test runner did not build' -ForegroundColor Red; exit 1 }
  }
  if (-not (Test-Path -LiteralPath $bin)) { Write-Host "V151 WANTS: FAIL -- test exe not found: $bin" -ForegroundColor Red; exit 1 }
  $log = Join-Path $work 'run.log'
  & { $ErrorActionPreference = 'Continue'; & $bin *> $log }
  $code = $LASTEXITCODE
  Select-String -LiteralPath $log -Pattern '^FAIL' | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red }
  $sum = Select-String -LiteralPath $log -Pattern '^SUMMARY ' | Select-Object -Last 1
  if (-not $sum) { Write-Host 'V151 WANTS: FAIL -- no SUMMARY line (the runner crashed)' -ForegroundColor Red; exit 1 }
  Write-Host "  $($sum.Line)"
  if (($code -ne 0) -or ($sum.Line -notmatch 'fail=0\b')) { Write-Host 'V151 WANTS: FAIL' -ForegroundColor Red; exit 1 }
  Write-Host 'V151 WANTS: PASS' -ForegroundColor Green
  exit 0
} finally {
  try { [IO.Directory]::Delete($work, $true) } catch { Write-Host "note: scratch folder kept: $work" }
}