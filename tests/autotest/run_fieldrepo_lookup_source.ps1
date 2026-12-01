#Requires -Version 7.3
<#
  run_fieldrepo_lookup_source.ps1 -- builds and runs the lookup source resolver tests (1.62 lane LOOKUP-RES: search O1-O6, DFM test, code proof, ranking + tie rule, accepted filters, fallback; fixtures of spec section 9 with a fake index)
  (tests\fieldrepo\LookupSourceTests.dpr; unit DRagLint.FieldRepo.LookupSource). No engine needed.

  A MISSING Delphi toolchain or test exe is a FAIL here, never a skip. Exit 0 only when the
  SUMMARY line reports fail=0 and the process exit code is 0.

  Parameters:
    -Repo       repo root (default: two levels above this script)
    -SkipBuild  run the exe already on disk
    -Engine     drag-lint.exe that indexes the fixture tests\fixtures\fieldrepo\lookupsrc\index-basic into a temp DB
                (default: the repo's third_party\dll-win64; lanes pass their private copy)
#>
[CmdletBinding()]
param([string]$Repo = '',
      [string]$Engine = '',
      [switch]$SkipBuild)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
if (-not $Engine) { $Engine = Join-Path $Repo 'third_party\dll-win64\drag-lint.exe' }
$ErrorActionPreference = 'Stop'
Write-Host '== v162 LOOKUP-RES: lookup source resolver tests ==' -ForegroundColor Cyan
$bat = Join-Path $Repo 'build\_build_fieldrepo_lookupsrc_tests_local.bat'
$bin = Join-Path $Repo 'tests\fieldrepo\LookupSourceTests.exe'
$work = Join-Path $env:TEMP "drag-lint-v162-lookupsrc-$PID"
New-Item -ItemType Directory -Path $work -Force | Out-Null
try {
  if (-not $SkipBuild) {
    if (-not (Test-Path -LiteralPath $bat)) { Write-Host "FIELDREPO LOOKUP SOURCE: FAIL -- build script missing: $bat" -ForegroundColor Red; exit 1 }
    $blog = Join-Path $work 'build.log'
    Start-Process -FilePath cmd.exe -ArgumentList (('/c ' + [char]34 + [char]34 + $bat + [char]34 + ' > ' + [char]34 + $blog + [char]34 + ' 2>&1' + [char]34)) -Wait -NoNewWindow
    $bl = Get-Content -LiteralPath $blog -Raw
    if (($bl -notmatch 'BUILD_EXITCODE=0') -or ($bl -match '\[dcc\w*\] Error|: error ')) {
      Write-Host "FIELDREPO LOOKUP SOURCE: FAIL -- the test runner did not build (log: $blog)" -ForegroundColor Red
      exit 1
    }
  }
  if (-not (Test-Path -LiteralPath $bin)) { Write-Host "FIELDREPO LOOKUP SOURCE: FAIL -- test exe not found: $bin" -ForegroundColor Red; exit 1 }
  $fix = Join-Path $Repo 'tests\fixtures\fieldrepo\lookupsrc\index-basic'
  $db = Join-Path $work 'index-basic.sqlite'
  if (-not (Test-Path -LiteralPath $Engine)) { Write-Host "FIELDREPO LOOKUP SOURCE: FAIL -- engine not found: $Engine" -ForegroundColor Red; exit 1 }
  & { $ErrorActionPreference = 'Continue'; & $Engine index --project (Join-Path $fix 'LookupFix.dpr') --db $db *> (Join-Path $work 'index.log') }
  if (-not (Test-Path -LiteralPath $db)) { Write-Host "FIELDREPO LOOKUP SOURCE: FAIL -- the fixture index was not built (log: $work\index.log)" -ForegroundColor Red; exit 1 }
  $log = Join-Path $work 'run.log'
  & { $ErrorActionPreference = 'Continue'; & $bin $db $fix *> $log }
  $code = $LASTEXITCODE
  $sum = Select-String -LiteralPath $log -Pattern '^SUMMARY ' | Select-Object -Last 1
  Select-String -LiteralPath $log -Pattern '^FAIL|^SKIP' | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red }
  $skips = @(Select-String -LiteralPath $log -Pattern '^SKIP')
  if ($skips.Count -gt 0) { Write-Host ("FIELDREPO LOOKUP SOURCE: FAIL -- $($skips.Count) SKIP line(s): a skipped check is a vanished regression pin") -ForegroundColor Red; exit 1 }
  if (-not $sum) { Write-Host 'FIELDREPO LOOKUP SOURCE: FAIL -- no SUMMARY line (the runner crashed)' -ForegroundColor Red; exit 1 }
  Write-Host "  $($sum.Line)"
  if (($code -ne 0) -or ($sum.Line -notmatch 'fail=0\b')) { Write-Host 'FIELDREPO LOOKUP SOURCE: FAIL' -ForegroundColor Red; exit 1 }
  Write-Host 'FIELDREPO LOOKUP SOURCE: PASS' -ForegroundColor Green
  exit 0
} finally {
  if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
}
