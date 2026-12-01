#Requires -Version 7.3
<#
  run_fieldrepo_lookup_orm3_compile.ps1 -- the ORM3 lookup generators (1.62 lanes LOOKUP-ORM3-S.2 / LOOKUP-ORM3-C.2): builds and runs
  tests\fieldrepo\LookupOrm3Tests.dpr (byte parity of the generated uDLLookupCache_SERVER.PAS and uDLLookupLayer_ORM3_CLIENT.PAS
  with the fixture tier3-orm3 = ORM3 SERVER hg 5dd7d9957308 / CLIENT hg 72cf2930cb82, and with the live ORM3 files when the tree is
  present; the DESTTABLE list reader), then COMPILES the generated units with dcc through the fixture's test projects:
    client half: DLLookupLayerTests.dproj on the generated client unit, built AND run (exit code = failed checks).
    server half: DLLookupCacheTests.dproj on the generated server unit, built (the run is run_fieldrepo_lookup_orm3_cache.ps1).
  Everything is built in a work folder under %TEMP% (the ORM3 trees are read, never written). At most 3 dcc run machine-wide: the
  script counts before every build and waits (10 min, 3 times) while 3 run.

  A MISSING Delphi toolchain, a build error or a test failure is a FAIL here, never a skip. Exit 0 only when every step passes.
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
$work = Join-Path $env:TEMP "drag-lint-v162-orm3gen-$PID"
function Fail([string]$why) { Write-Host "FIELDREPO LOOKUP ORM3 COMPILE: FAIL -- $why" -ForegroundColor Red; exit 1 }
function Wait-DccSlot {
  for ($i = 0; $i -lt 3; $i++) {
    if (@(Get-Process dcc32, dcc64 -ErrorAction SilentlyContinue).Count -lt 3) { return }
    Start-Sleep -Seconds 600
  }
  Fail 'three dcc processes ran for 30 minutes (machine-wide limit); not started'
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
  Write-Host '== v162 LOOKUP-ORM3-S.2 / C.2: ORM3 lookup generators ==' -ForegroundColor Cyan
  # 1. the generator test project
  $bin = Join-Path $Repo 'tests\fieldrepo\LookupOrm3Tests.exe'
  Invoke-Bat 'build-gen' @('@echo off', ('call "' + (Join-Path $Repo 'build\_build_fieldrepo_lookuporm3_tests_local.bat') + '"'))
  foreach ($dllDir in @((Join-Path $Repo 'third_party\dll-win64'), 'C:\Projects\Delphi-RAG-lint\third_party\dll-win64')) {
    if (Test-Path -LiteralPath (Join-Path $dllDir 'sqlite3.dll')) {
      foreach ($d in 'sqlite3.dll','tree-sitter.dll','tree-sitter-delphi13.dll','tree-sitter-dfm.dll') { Copy-Item -LiteralPath (Join-Path $dllDir $d) -Destination (Split-Path $bin) -Force }
      break
    }
  }
  $log = Join-Path $work 'gen-run.log'
  & { $ErrorActionPreference = 'Continue'; & $bin *> $log }
  $code = $LASTEXITCODE
  Select-String -LiteralPath $log -Pattern '^FAIL' | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red }
  $sum = Select-String -LiteralPath $log -Pattern '^SUMMARY ' | Select-Object -Last 1
  if (-not $sum) { Fail 'LookupOrm3Tests printed no SUMMARY line (crashed)' }
  Write-Host "  $($sum.Line)"
  if (($code -ne 0) -or ($sum.Line -notmatch 'fail=0\b')) { Fail 'LookupOrm3Tests reports failures' }
  # 2. emit the generated units and lay them out as the ORM3 test projects expect (CLIENT\ and SERVER\ folders)
  & $bin --emit (Join-Path $work 'gen') | Out-Null
  foreach ($f in 'gen\CLIENT\uDLLookupLayer_ORM3_CLIENT.PAS', 'gen\CLIENT\DLLookupLayerIntf.pas', 'gen\SERVER\uDLLookupCache_SERVER.PAS') {
    if (-not (Test-Path -LiteralPath (Join-Path $work $f))) { Fail "--emit did not write $f" }
  }
  $cl = Join-Path $work 'CLIENT\Tests\DLLookupLayer'
  $sv = Join-Path $work 'SERVER\Tests\DLLookupCache'
  New-Item -ItemType Directory -Path $cl, $sv -Force | Out-Null
  Copy-Item (Join-Path $work 'gen\CLIENT\*') (Join-Path $work 'CLIENT') -Force
  Copy-Item (Join-Path $work 'gen\SERVER\*') (Join-Path $work 'SERVER') -Force
  Copy-Item (Join-Path $Orm3 'SERVER\uDatasetsDef.pas') (Join-Path $work 'SERVER') -Force
  Copy-Item (Join-Path $fx 'tests\DLLookupLayerTests.dpr'), (Join-Path $fx 'tests\DLLookupLayerTests.dproj') $cl -Force
  Copy-Item (Join-Path $fx 'tests\DLLookupCacheTests.dpr'), (Join-Path $fx 'tests\DLLookupCacheTests.dproj') $sv -Force
  # the committed units next to the generated ones (uPipeClientConnection ...) come from the ORM3 CLIENT / SERVER folders
  $p = Join-Path $cl 'DLLookupLayerTests.dproj'
  [IO.File]::WriteAllText($p, ([IO.File]::ReadAllText($p).Replace('<DCC_UnitSearchPath>..\..;', "<DCC_UnitSearchPath>..\..;$Orm3\CLIENT;")), [Text.Encoding]::ASCII)
  $p = Join-Path $sv 'DLLookupCacheTests.dproj'
  [IO.File]::WriteAllText($p, ([IO.File]::ReadAllText($p).Replace('..\..\..\COMMON', "$Orm3\COMMON")), [Text.Encoding]::ASCII)
  # 3. client half: build + run
  Invoke-Bat 'build-client' @('@echo off', ('call "' + $rsvars + '"'), ('cd /D "' + $cl + '"'),
    'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal DLLookupLayerTests.dproj', 'echo BUILD_EXITCODE=%errorlevel%')
  $out = & { $ErrorActionPreference = 'Continue'; & (Join-Path $cl 'Win64\Debug\EXE\DLLookupLayerTests.exe') 2>&1 }
  $ccode = $LASTEXITCODE
  $out | Where-Object { $_ -match '^FAIL' } | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
  $csum = $out | Where-Object { $_ -match '^DLLookupLayerTests: ' } | Select-Object -Last 1
  if (-not $csum) { Fail 'DLLookupLayerTests (generated client unit) printed no summary line' }
  Write-Host "  client: $csum"
  if (($ccode -ne 0) -or ($csum -notmatch ' 0 failed')) { Fail 'DLLookupLayerTests fails on the generated client unit' }
  # 4. server half: build (the run is run_fieldrepo_lookup_orm3_cache.ps1)
  Invoke-Bat 'build-server' @('@echo off', ('call "' + $rsvars + '"'), ('cd /D "' + $sv + '"'),
    'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal DLLookupCacheTests.dproj', 'echo BUILD_EXITCODE=%errorlevel%')
  if (-not (Test-Path -LiteralPath (Join-Path $sv 'Win64\Debug\EXE\DLLookupCacheTests.exe'))) { Fail 'the generated server unit built no test exe' }
  Write-Host '  server: generated uDLLookupCache_SERVER.PAS compiled (DLLookupCacheTests.exe built)'
  Write-Host 'FIELDREPO LOOKUP ORM3 COMPILE: PASS' -ForegroundColor Green
  exit 0
} finally {
  if (Test-Path -LiteralPath $work) { [IO.Directory]::Delete($work, $true) }
}
