#Requires -Version 7.3
<#
  run_fieldrepo_lookup_layer.ps1 -- builds and runs the tier 3 lookup layer tests (1.62 lane LOOKUP-LAYER: the interface unit is byte-equal to the golden fixture and to ORM3 CLIENT DLLookupLayerIntf.pas, wire line / region, PlanLookupLayer, probe + plan callbacks)
  (tests\fieldrepo\LookupLayerTests.dpr; unit DRagLint.FieldRepo.LookupLayer). No engine needed.

  A MISSING Delphi toolchain or test exe is a FAIL here, never a skip. Exit 0 only when the
  SUMMARY line reports fail=0 and the process exit code is 0.

  Parameters:
    -Repo       repo root (default: two levels above this script)
    -SkipBuild  run the exe already on disk
#>
[CmdletBinding()]
param([string]$Repo = '',
      [switch]$SkipBuild)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
$ErrorActionPreference = 'Stop'
Write-Host '== v162 LOOKUP-LAYER: tier 3 lookup layer tests ==' -ForegroundColor Cyan
$bat = Join-Path $Repo 'build\_build_fieldrepo_lookuplayer_tests_local.bat'
$bin = Join-Path $Repo 'tests\fieldrepo\LookupLayerTests.exe'
$work = Join-Path $env:TEMP "drag-lint-v162-lookuplayer-$PID"
New-Item -ItemType Directory -Path $work -Force | Out-Null
try {
  if (-not $SkipBuild) {
    if (-not (Test-Path -LiteralPath $bat)) { Write-Host "FIELDREPO LOOKUP LAYER: FAIL -- build script missing: $bat" -ForegroundColor Red; exit 1 }
    $blog = Join-Path $work 'build.log'
    Start-Process -FilePath cmd.exe -ArgumentList (('/c ' + [char]34 + [char]34 + $bat + [char]34 + ' > ' + [char]34 + $blog + [char]34 + ' 2>&1' + [char]34)) -Wait -NoNewWindow
    $bl = Get-Content -LiteralPath $blog -Raw
    if (($bl -notmatch 'BUILD_EXITCODE=0') -or ($bl -match '\[dcc\w*\] Error|: error ')) {
      Write-Host "FIELDREPO LOOKUP LAYER: FAIL -- the test runner did not build (log: $blog)" -ForegroundColor Red
      exit 1
    }
  }
  if (-not (Test-Path -LiteralPath $bin)) { Write-Host "FIELDREPO LOOKUP LAYER: FAIL -- test exe not found: $bin" -ForegroundColor Red; exit 1 }
  # the exe links the index units: sqlite + tree-sitter DLLs sit beside it (this checkout's dll-win64, else the main tree's)
  foreach ($dllDir in @((Join-Path $Repo 'third_party\dll-win64'), 'C:\Projects\Delphi-RAG-lint\third_party\dll-win64')) {
    if (Test-Path -LiteralPath (Join-Path $dllDir 'sqlite3.dll')) {
      foreach ($d in 'sqlite3.dll','tree-sitter.dll','tree-sitter-delphi13.dll','tree-sitter-dfm.dll') { Copy-Item -LiteralPath (Join-Path $dllDir $d) -Destination (Split-Path $bin) -Force }
      break
    }
  }
  $log = Join-Path $work 'run.log'
  & { $ErrorActionPreference = 'Continue'; & $bin *> $log }
  $code = $LASTEXITCODE
  $sum = Select-String -LiteralPath $log -Pattern '^SUMMARY ' | Select-Object -Last 1
  Select-String -LiteralPath $log -Pattern '^FAIL|^SKIP' | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red }
  $skips = @(Select-String -LiteralPath $log -Pattern '^SKIP')
  if ($skips.Count -gt 0) { Write-Host ("FIELDREPO LOOKUP LAYER: FAIL -- $($skips.Count) SKIP line(s): a skipped check is a vanished regression pin") -ForegroundColor Red; exit 1 }
  if (-not $sum) { Write-Host 'FIELDREPO LOOKUP LAYER: FAIL -- no SUMMARY line (the runner crashed)' -ForegroundColor Red; exit 1 }
  Write-Host "  $($sum.Line)"
  if (($code -ne 0) -or ($sum.Line -notmatch 'fail=0\b')) { Write-Host 'FIELDREPO LOOKUP LAYER: FAIL' -ForegroundColor Red; exit 1 }
  Write-Host 'FIELDREPO LOOKUP LAYER: PASS' -ForegroundColor Green
  exit 0
} finally {
  if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
}
