<#
  run_charts_tests.ps1 -- build and run tests\charts\ChartsTests.dpr (DUnitX) with dcc64.

  WHAT IT COVERS. The engine-side charts units under src\charts (diff core, report
  adapters, compare, renderers). Engine units need the CLI's unit search path and
  namespaces (FireDAC, Storage, TreeSitter) and the tree-sitter DLLs beside the exe:
  both come from tests\autotest\lib\CliBuildPaths.ps1, which READS them from
  src\cli\drag-lint.dproj so this list cannot drift from the CLI's.

  Usage: pwsh -File tests\charts\run_charts_tests.ps1 [-Filter <fixture name prefix>]
         e.g. -Filter ChartsTests.Diff  (DUnitX TNameFilter: prefix of the fixture's full name)
  Exit:  0 pass, 1 test failure, 2 build failure or crash.
#>
[CmdletBinding()]
param(
  [string]$Dpr     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-charts-tests-$PID",
  [string]$Filter  = '',
  # 1.67 TAILS167: the engine no longer falls back to this machine's Graphviz unzip (SHARED_DOT_DEFAULT is now
  # %ProgramFiles%\Graphviz), so the dot tests get it through DRAGLINT_DOT like every other charts runner.
  [string]$Dot     = 'C:\Projects\GraphWiz\Graphviz-16.1.0-win64\bin\dot.exe'
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Dpr) { $Dpr = "$PSScriptRoot\ChartsTests.dpr" }
try {
$ErrorActionPreference = 'Stop'
$Pushed = $false
. (Join-Path $PSScriptRoot '..\autotest\lib\CliBuildPaths.ps1')

if (-not (Test-Path $Dpr)) { Write-Host "FATAL: dpr not found: $Dpr" -ForegroundColor Red; exit 2 }
$Dpr     = (Resolve-Path $Dpr).Path
$DprDir  = Split-Path $Dpr -Parent
$DprName = Split-Path $Dpr -Leaf

# The fixtures are found by walking UP from the cwd (GetCurrentDir), so the cwd has to be inside the repo:
# from any other cwd 69 checks failed on a missing fixture folder (wave 150 G8). Anchor on the script.
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
Push-Location $RepoRoot
$Pushed = $true

$rs = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat'
if (-not (Test-Path $rs)) { Write-Host "FATAL: rsvars not found: $rs" -ForegroundColor Red; exit 2 }

if (Test-Path $WorkDir) { Remove-Item -Recurse -Force $WorkDir }
$DcuDir = Join-Path $WorkDir 'dcu'
New-Item -ItemType Directory $DcuDir -Force | Out-Null

# DUnitX ships with RAD Studio as precompiled units under lib\win64\release. It goes INTO the
# one -U list (a second -U switch would replace the CLI's list, not extend it).
$DunitxLib = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\lib\win64\release'
$cli = Get-CliDcc64Args
$uArg = '-U"{0}"' -f ((@($DunitxLib) + $cli.SearchDirs) -join ';')
$bat = Join-Path $WorkDir 'build.bat'
$lines = @(
  '@echo off',
  ('call "{0}"' -f $rs),
  ('cd /d "{0}"' -f $DprDir),
  ('dcc64 -B -NU"{1}" -E"{0}" {3} {4} {2}' -f $WorkDir, $DcuDir, $DprName, $uArg, $cli.NSArg),
  'echo BUILD_EXITCODE=%ERRORLEVEL%'
)
[IO.File]::WriteAllText($bat, (($lines -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)

$buildLog = Join-Path $WorkDir 'build.log'
$null = Start-Process cmd.exe -ArgumentList '/c', "`"$bat`"" `
       -RedirectStandardOutput $buildLog -RedirectStandardError "$buildLog.err" `
       -NoNewWindow -Wait -PassThru; $null = $null.Handle
$buildOut = Get-Content $buildLog -Raw
if ($buildOut -notmatch 'BUILD_EXITCODE=0') {
  Write-Host 'FATAL: compile failed' -ForegroundColor Red
  Write-Host $buildOut
  exit 2
}

$exe = Join-Path $WorkDir ([IO.Path]::GetFileNameWithoutExtension($DprName) + '.exe')
if (-not (Test-Path $exe)) { Write-Host "FATAL: exe not produced: $exe" -ForegroundColor Red; exit 2 }
$null = Copy-TreeSitterDlls -Dest $WorkDir

$runArgs = @()
if ((-not $env:DRAGLINT_DOT) -and (Test-Path -LiteralPath $Dot)) { $env:DRAGLINT_DOT = $Dot }
if ($Filter) { $runArgs = @('--filter', $Filter) }
$out = & { $ErrorActionPreference = 'Continue'; & $exe @runArgs 2>&1 | ForEach-Object { "$_" } } | Out-String
$rc  = $LASTEXITCODE
Write-Host $out.TrimEnd()
if ($rc -ne 0) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }
if ($out -notmatch '(\d+) passed, 0 failed') {
  # A run that printed nothing would otherwise sail through on exit 0.
  Write-Host 'FAIL: no pass/fail summary in output' -ForegroundColor Red; exit 1
}
if ([int]$Matches[1] -eq 0) {
  # A filter that matched no fixture would otherwise report '0 passed, 0 failed' as success.
  Write-Host 'FAIL: no test ran' -ForegroundColor Red; exit 1
}
Write-Host 'PASS' -ForegroundColor Green
exit 0
} catch {
  Write-Host "FATAL: $($_.Exception.Message)" -ForegroundColor Red
  exit 2
} finally {
  if ($Pushed) { Pop-Location }
  # this run's scratch is $PID-suffixed; remove it so per-run folders do not pile up in TEMP.
  if (Test-Path -LiteralPath $WorkDir) { Remove-Item -LiteralPath $WorkDir -Recurse -Force -ErrorAction SilentlyContinue }
}
