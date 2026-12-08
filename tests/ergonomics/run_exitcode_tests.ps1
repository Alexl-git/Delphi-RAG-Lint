# Build + run the --fail-on exit-code policy unit tests (bare dcc64, Win64).
$rs  = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat'
$dir = $PSScriptRoot
# Private DCU dir (-NU): a bare dcc64 writes each unit's DCU beside its source, i.e. under src\, where a battery-parallel run_legacy_cli_fixtures sees it.
New-Item -ItemType Directory -Force (Join-Path $dir '_dcu') | Out-Null
$out = & { $ErrorActionPreference = 'Continue'; cmd /c "call `"$rs`" && cd /d `"$dir`" && dcc64 -B -NU`"$dir\_dcu`" -E`"$dir`" `"$dir\ExitCodeTests.dpr`"" 2>&1 | ForEach-Object { "$_" } }
$err = $out | Select-String -Pattern "\bError\b|E2\d{3}|F2\d{3}|Fatal"
if ($err) { Write-Host "BUILD FAILED:"; $err | Select-Object -First 10; exit 1 }
& "$dir\ExitCodeTests.exe"
$unitPass = $LASTEXITCODE -eq 0

# CLI-level check (v0.81 review Minor: exit code from survivors, not raw
# findings). suppressed_only_fixture.pas trips ONLY 'empty-argument-list',
# which is OFF-by-default (boolean-flag-parameter went ON in 1.67 DEFAULTS167). A bare run must report "0 finding(s)" AND exit 0
# -- proving FinalizeAndOutput derives its --fail-on-absent default from the
# post-ShouldKeep Survivors set (CLI.pas ~4624), not from the raw AFindings
# the caller collected before suppression.
$repo = (Resolve-Path (Join-Path $dir "..\..")).Path
$exe  = Join-Path $repo "third_party\dll-win64\drag-lint.exe"
$fx   = Join-Path $dir "suppressed_only_fixture.pas"
$cliPass = 0; $cliFail = 0
function CliCheck($n, $c) { if ($c) { $script:cliPass++; Write-Host "PASS  $n" } else { $script:cliFail++; Write-Host "FAIL  $n" } }

$bare = & { $ErrorActionPreference = 'Continue'; & $exe lint $fx 2>$null } | Out-String
CliCheck "suppressed-only: bare run prints 0 finding(s)" ($bare -match '0 finding\(s\)')
CliCheck "suppressed-only: bare run exits 0"              ($LASTEXITCODE -eq 0)

$enabled = & { $ErrorActionPreference = 'Continue'; & $exe lint $fx --enable empty-argument-list 2>$null } | Out-String
CliCheck "suppressed-only: --enable makes the rule fire"  ($enabled -match 'empty-argument-list')
CliCheck "suppressed-only: --enable run exits 1"           ($LASTEXITCODE -eq 1)

Write-Host ""
Write-Host "exitcode-cli-tests: $cliPass pass / $cliFail fail / $($cliPass + $cliFail) total"

if (-not $unitPass -or $cliFail -gt 0) { exit 1 } else { exit 0 }
