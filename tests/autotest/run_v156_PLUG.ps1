# Acceptance runner for lane PLUG (1.56): the IDE panel's "new only" filter (G-55) and live routine metrics (G-54).
#
# Usage: run_v156_PLUG.ps1 -Exe <drag-lint.exe> [-ExpectRed] [-Scratch <dir>]
#   -ExpectRed : the tree is the BASE tree; tests\PlugPanelTests.dpr must FAIL to compile (F1026: the plain units
#                DragLint.Plugin.NewFindings / DragLint.Plugin.LiveMetrics do not exist). Exit 0 = the RED is real.
#
# Steps: copy tests\fixtures\v156\PLUG\PlugFix.pas under -Scratch, index it into a scratch DB, write the CLI baseline
# with `lint <file> --write-baseline`, read the first finding (rule, start_line) from `lint --json`, save the
# `metrics --level routine --in <file> --top 0 --json` answer, build PlugPanelTests.dpr with dcc64 and run it.
# POSITIVE CONTROLS (inside the test program): the baselined finding must be DROPPED while a same-line finding of
# another rule is KEPT (a no-op filter fails); the same rows without a baseline are all kept; the real metrics answer
# must give Classify cyclomatic > 1 and pick Inner, not Outer, on Inner's first line.
param(
  [Parameter(Mandatory)][string]$Exe,
  [switch]$ExpectRed,
  [string]$Scratch = ''
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if (-not $Scratch) { $Scratch = Join-Path $env:TEMP "plug-run-$PID" }
$Scratch = [IO.Path]::GetFullPath($Scratch)
$src = Join-Path $Scratch 'src'
[IO.Directory]::CreateDirectory($src) | Out-Null
$dcu = Join-Path $Scratch 'dcu'
[IO.Directory]::CreateDirectory($dcu) | Out-Null

$fixture = Join-Path $src 'PlugFix.pas'
[IO.File]::Copy((Join-Path $repo 'tests\fixtures\v156\PLUG\PlugFix.pas'), $fixture, $true)
$db = Join-Path $Scratch 'plug.sqlite'
foreach ($f in @($db, "$db-wal", "$db-shm")) { if ([IO.File]::Exists($f)) { [IO.File]::Delete($f) } }
$baseline = Join-Path $Scratch 'lint-baseline.json'
$metrics = Join-Path $Scratch 'metrics.json'

$ErrorActionPreference = 'Continue'
& { $ErrorActionPreference = 'Continue'; & $Exe index $src --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
if ($LASTEXITCODE -ne 0) { Write-Host "FATAL: index exit $LASTEXITCODE" -ForegroundColor Red; exit 2 }
& { $ErrorActionPreference = 'Continue'; & $Exe lint $fixture --db $db --write-baseline $baseline 2>&1 | ForEach-Object { "$_" } } | Out-Null
$lintJson = (& { $ErrorActionPreference = 'Continue'; & $Exe lint $fixture --db $db --json 2>$null }) | Out-String
$metricsOut = (& { $ErrorActionPreference = 'Continue'; & $Exe metrics --db $db --level routine --in $fixture --top 0 --json 2>$null }) | Out-String
$ErrorActionPreference = 'Stop'
[IO.File]::WriteAllText($metrics, $metricsOut, (New-Object Text.UTF8Encoding($false)))
if (-not [IO.File]::Exists($baseline)) { Write-Host 'FATAL: the engine wrote no baseline' -ForegroundColor Red; exit 2 }
$findings = @($lintJson | ConvertFrom-Json | ForEach-Object { $_ })
$first = $findings | Where-Object { $_.rule -ne 'unused-public-symbol' } | Select-Object -First 1
if (-not $first) { Write-Host 'FATAL: the fixture produced no line finding' -ForegroundColor Red; exit 2 }
Write-Host ("engine: first finding {0} at line {1}; baseline {2}" -f $first.rule, $first.start_line, $baseline)

$rs = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat'
$plug = Join-Path $repo 'src\delphi-plugin'
$units = @('src\core', 'src\lint', 'src\delphi-plugin') | ForEach-Object { Join-Path $repo $_ }
$bat = Join-Path $Scratch 'build.bat'
$lines = @(
  '@echo off',
  ('call "{0}"' -f $rs),
  ('cd /d "{0}"' -f (Join-Path $repo 'tests')),
  ('dcc64 -B -Q -E"{0}" -N0"{1}" -U"{2}" -NSSystem;Winapi PlugPanelTests.dpr' -f $Scratch, $dcu, ($units -join ';')),
  'echo BUILD_EXITCODE=%ERRORLEVEL%'
)
[IO.File]::WriteAllText($bat, (($lines -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
$buildLog = Join-Path $Scratch 'build.log'
$p = Start-Process cmd.exe -ArgumentList '/c', "`"$bat`"" -RedirectStandardOutput $buildLog -RedirectStandardError "$buildLog.err" -NoNewWindow -PassThru
$null = $p.Handle
try { $p.PriorityClass = 'BelowNormal' } catch { }
$p.WaitForExit()
$buildOut = [IO.File]::ReadAllText($buildLog)
$built = $buildOut -match 'BUILD_EXITCODE=0'

if ($ExpectRed) {
  if ($built) { Write-Host 'RED NOT SHOWN: PlugPanelTests compiled on the base tree' -ForegroundColor Red; exit 1 }
  ($buildOut -split "`r?`n") | Where-Object { $_ -match 'Fatal|Error' } | Select-Object -First 3 | ForEach-Object { Write-Host $_ }
  Write-Host 'RED shown (the plain units are missing)' -ForegroundColor Yellow
  exit 0
}
if (-not $built) {
  Write-Host 'FATAL: compile failed' -ForegroundColor Red
  ($buildOut -split "`r?`n") | Where-Object { $_ -match 'Error|Fatal|BUILD_EXITCODE' } | ForEach-Object { Write-Host $_ }
  exit 2
}
$testExe = Join-Path $Scratch 'PlugPanelTests.exe'
$ErrorActionPreference = 'Continue'
$out = (& { $ErrorActionPreference = 'Continue'; & $testExe $fixture $baseline $metrics $first.rule $first.start_line 2>&1 | ForEach-Object { "$_" } }) | Out-String
$rc = $LASTEXITCODE
$ErrorActionPreference = 'Stop'
Write-Host $out.TrimEnd()
if ($rc -ne 0 -or $out -notmatch '(\d+) passed, 0 failed') { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'PASS' -ForegroundColor Green
exit 0
