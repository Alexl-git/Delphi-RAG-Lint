#Requires -Version 7.3
# dl:serial: builds a Win64 server project with msbuild/dcc; under -Jobs the build failed (1.62 battery, passed serially) -- one dcc build at a time
<#
  run_fieldrepo_lookup_orm3_cache.ps1 -- the ORM3 server lookup cache run test on the GENERATED unit (1.62 lane LOOKUP-ORM3-S.2):
  LookupOrm3Tests.exe --emit writes uDLLookupCache_SERVER.PAS from a 16-table fixture repository; the fixture's copy of S.1's
  DLLookupCacheTests (SERVER hg 5dd7d9957308, Tests\DLLookupCache) is built against it and run on a PRIVATE embedded Firebird 4
  (the fixture's run_tests.ps1: local engine copy, own database, no server, no network). Exit 0 only when the test reports 0 failed.
  The ORM3 trees are read, never written; everything is built under %TEMP%. Needs run_fieldrepo_lookup_orm3_compile.ps1's build
  of LookupOrm3Tests.exe (this script builds it when missing). At most 3 dcc machine-wide: counted before every build.

  Parameters:
    -Repo   repo root (default: two levels above this script)
#>
[CmdletBinding()]
param([string]$Repo = '')
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
$ErrorActionPreference = 'Stop'
$Orm3 = 'C:\Projects\DB\ORM3'
$rsvars = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat'
$fx = Join-Path $Repo 'tests\fieldrepo\fixtures\lookupsrc\tier3-orm3'
$work = Join-Path $env:TEMP "drag-lint-v162-orm3cache-$PID"
function Fail([string]$why) { Write-Host "FIELDREPO LOOKUP ORM3 CACHE: FAIL -- $why" -ForegroundColor Red; exit 1 }
function Wait-DccSlot {
  # Poll every 10 s for at most 5 min. The old 3 x 600 s sleep outlasted the battery's runner budget
  # (600 s, 1200 s under -Jobs): on a busy box the runner was killed as a TIMEOUT before it said why.
  for ($i = 0; $i -lt 30; $i++) {
    if (@(Get-Process dcc32, dcc64 -ErrorAction SilentlyContinue).Count -lt 3) { return }
    Start-Sleep -Seconds 10
  }
  Fail 'three dcc processes ran for 5 minutes (machine-wide limit); not started'
}
function Invoke-Bat([string]$name, [string[]]$lines) {
  $bat = Join-Path $work "$name.bat"
  $log = Join-Path $work "$name.log"
  [IO.File]::WriteAllText($bat, (($lines -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
  Wait-DccSlot
  Start-Process -FilePath cmd.exe -ArgumentList (('/c ' + [char]34 + [char]34 + $bat + [char]34 + ' > ' + [char]34 + $log + [char]34 + ' 2>&1' + [char]34)) -Wait -NoNewWindow
  $t = Get-Content -LiteralPath $log -Raw
  if (($t -notmatch 'BUILD_EXITCODE=0') -or ($t -match '\[dcc\w*\] Error|: error ')) { Fail "$name did not build (log: $log)" }
}
New-Item -ItemType Directory -Path $work -Force | Out-Null
try {
  Write-Host '== v162 LOOKUP-ORM3-S.2: ORM3 server cache run test on the generated unit ==' -ForegroundColor Cyan
  $bin = Join-Path $Repo 'tests\fieldrepo\LookupOrm3Tests.exe'
  Invoke-Bat 'build-gen' @('@echo off', ('call "' + (Join-Path $Repo 'build\_build_fieldrepo_lookuporm3_tests_local.bat') + '"'))
  foreach ($dllDir in @(Join-Path $Repo 'third_party\dll-win64')) {  # this tree's tracked DLLs, never the main checkout's
    if (Test-Path -LiteralPath (Join-Path $dllDir 'sqlite3.dll')) {
      foreach ($d in 'sqlite3.dll','tree-sitter.dll','tree-sitter-delphi13.dll','tree-sitter-dfm.dll') { Copy-Item -LiteralPath (Join-Path $dllDir $d) -Destination (Split-Path $bin) -Force }
      break
    }
  }
  & $bin --emit (Join-Path $work 'gen') | Out-Null
  if (-not (Test-Path -LiteralPath (Join-Path $work 'gen\SERVER\uDLLookupCache_SERVER.PAS'))) { Fail '--emit did not write the server unit' }
  $sv = Join-Path $work 'SERVER\Tests\DLLookupCache'
  New-Item -ItemType Directory -Path $sv -Force | Out-Null
  Copy-Item (Join-Path $work 'gen\SERVER\*') (Join-Path $work 'SERVER') -Force
  Copy-Item (Join-Path $Orm3 'SERVER\uDatasetsDef.pas') (Join-Path $work 'SERVER') -Force
  foreach ($n in 'DLLookupCacheTests.dpr', 'DLLookupCacheTests.dproj') { Copy-Item (Join-Path $fx "tests\$n") $sv -Force }
  Copy-Item (Join-Path $fx 'tests\run_tests.ps1') $sv -Force
  $p = Join-Path $sv 'DLLookupCacheTests.dproj'
  [IO.File]::WriteAllText($p, ([IO.File]::ReadAllText($p).Replace('..\..\..\COMMON', "$Orm3\COMMON")), [Text.Encoding]::ASCII)
  Invoke-Bat 'build-server' @('@echo off', ('call "' + $rsvars + '"'), ('cd /D "' + $sv + '"'),
    'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal DLLookupCacheTests.dproj', 'echo BUILD_EXITCODE=%errorlevel%')
  $log = Join-Path $work 'run.log'
  & { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -File (Join-Path $sv 'run_tests.ps1') *> $log }
  $code = $LASTEXITCODE
  Select-String -LiteralPath $log -Pattern '^FAIL' | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red }
  $sum = Select-String -LiteralPath $log -Pattern '^DLLookupCacheTests: ' | Select-Object -Last 1
  if (-not $sum) { Fail "DLLookupCacheTests printed no summary line (log: $log)" }
  Write-Host "  $($sum.Line)"
  if (($code -ne 0) -or ($sum.Line -notmatch ' 0 failed')) { Fail 'DLLookupCacheTests fails on the generated server unit' }
  Write-Host 'FIELDREPO LOOKUP ORM3 CACHE: PASS' -ForegroundColor Green
  exit 0
} finally {
  if (Test-Path -LiteralPath $work) { [IO.Directory]::Delete($work, $true) }
}
