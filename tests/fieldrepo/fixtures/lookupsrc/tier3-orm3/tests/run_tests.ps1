<#
  run_tests.ps1 -- runs DLLookupCacheTests.exe (LOOKUP-ORM3-S.1, drag-lint 1.62) on a PRIVATE embedded Firebird 4:
  copies client + engine of the installed Firebird 4 into <work>\fb with `Providers = Engine13` (local files only:
  no server, no alias, no network database reachable) and lets the test create its own fixture database in <work>.
  Build first (Win64 Debug): msbuild /t:Build /p:Config=Debug /p:Platform=Win64 DLLookupCacheTests.dproj
  Exit code = the test's exit code (number of failed checks).
#>
param([string]$Work = (Join-Path $PSScriptRoot 'Win64\Debug\run'))
$ErrorActionPreference = 'Stop'
$exe = Join-Path $PSScriptRoot 'Win64\Debug\EXE\DLLookupCacheTests.exe'
if (-not (Test-Path -LiteralPath $exe)) { Write-Output "SKIP: $exe is not built; this fixture file builds only inside the generated ORM3 tree -- run tests\autotest\run_fieldrepo_lookup_orm3_cache.ps1, which builds and runs it"; exit 77 }
$src = @('C:\Firebird\Firebird_4_0', 'C:\Program Files\Firebird\Firebird_4_0') |
  Where-Object { Test-Path -LiteralPath (Join-Path $_ 'plugins\engine13.dll') } | Select-Object -First 1
if (-not $src) { Write-Output 'FAIL: no Firebird 4 installed'; exit 1 }
$fb = Join-Path $Work 'fb'
foreach ($d in @($fb, "$fb\plugins", "$fb\intl", "$fb\tzdata")) { [IO.Directory]::CreateDirectory($d) | Out-Null }
foreach ($n in 'fbclient.dll', 'firebird.msg', 'ib_util.dll', 'plugins.conf') { Copy-Item -LiteralPath "$src\$n" -Destination $fb -Force }
Get-ChildItem -LiteralPath $src -File | Where-Object { $_.Name -match '^(icu|msvcp|vcruntime|zlib)' } |
  ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $fb -Force }
Copy-Item -LiteralPath "$src\plugins\engine13.dll" -Destination "$fb\plugins" -Force
Copy-Item -Path "$src\intl\*" -Destination "$fb\intl" -Force
Copy-Item -Path "$src\tzdata\*" -Destination "$fb\tzdata" -Force
[IO.File]::WriteAllText("$fb\firebird.conf", "Providers = Engine13`r`nServerMode = Super`r`nDefaultDbCachePages = 256`r`n")
[IO.File]::WriteAllText("$fb\databases.conf", '')
$saved = $env:FIREBIRD
$env:FIREBIRD = $fb
try { & $exe $fb $Work; $code = $LASTEXITCODE } finally { $env:FIREBIRD = $saved }
exit $code