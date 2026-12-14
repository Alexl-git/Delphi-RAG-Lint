# Guard: lint-all with no platform library must say so on stderr in EVERY output mode (lane FIX165 item 3).
# Before 1.65 the warning was suppressed under --quiet and under --json, so a scripted run silently dropped
# the findings that need library types. stderr never carries the JSON, so the warning is safe in every mode.
# Positive control: --library-db none (the caller says "no library") stays silent.
# Usage: pwsh -File tests/autotest/run_lintall_nolibrary_warning.ps1 [-Exe <path>]
[CmdletBinding()]
param([string]$Exe = '',
      [string]$WorkDir = "$env:TEMP\drag-lint-fix165-nolib-$PID")
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\g8-common.ps1"
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
# 1.66: RunnerDefaultExe now picks this tree's dll-win64, whose drag-lint.json names the platform library -- with it the
# "no platform library" warning is correctly absent, so the guard must drive a copy with NO manifest beside it.
. "$PSScriptRoot\lib\HermeticEngine.ps1"; $Exe = Get-HermeticEngine $Exe   # no machine drag-lint.json
New-Item -ItemType Directory -Force $WorkDir | Out-Null
try {
  $src = Join-Path $WorkDir 'src'
  New-Item -ItemType Directory -Force $src | Out-Null
  $unit = "unit uA;`r`n`r`ninterface`r`n`r`nprocedure P;`r`n`r`nimplementation`r`n`r`nprocedure P;`r`nbegin`r`nend;`r`n`r`nend.`r`n"
  [IO.File]::WriteAllText((Join-Path $src 'uA.pas'), $unit, [Text.Encoding]::ASCII)
  # v169 TAILS-CODE: a receiver whose type the index cannot follow (its unit is not indexed) -- the help's claim
  $unitB = "unit uB;`r`n`r`ninterface`r`n`r`nuses LibDest;`r`n`r`nprocedure Q;`r`n`r`nimplementation`r`n`r`nprocedure Q;`r`nvar`r`n  D: TLogDest;`r`nbegin`r`n  D:= TLogDest.Create;`r`n  D.Open;`r`n  D.Free;`r`nend;`r`n`r`nend.`r`n"
  [IO.File]::WriteAllText((Join-Path $src 'uB.pas'), $unitB, [Text.Encoding]::ASCII)
  $db = Join-Path $WorkDir 'x.sqlite'
  Check 'index exits 0' ((Invoke-G8Index $Exe $src $db) -eq 0)
  function Get-Warnings([string[]]$Extra) {
    $o = & { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $db @Extra 2>&1 | ForEach-Object { "$_" } }
    return @($o | Where-Object { $_ -match 'no platform library for this run' }).Count
  }
  Check 'plain run warns (baseline)' ((Get-Warnings @()) -eq 1)
  Check '--quiet warns' ((Get-Warnings @('--quiet')) -eq 1)
  Check '--json warns' ((Get-Warnings @('--json')) -eq 1)
  Check '--json --quiet warns' ((Get-Warnings @('--json', '--quiet')) -eq 1)
  Check 'control: --library-db none stays silent (--json --quiet)' ((Get-Warnings @('--json', '--quiet', '--library-db', 'none')) -eq 0)
  # v169 TAILS-CODE: the line tells the truth -- an unknown ancestry does not silence every type-aware rule
  $all = & { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $db 2>&1 | ForEach-Object { "$_" } }
  $wl = @($all | Where-Object { $_ -match 'no platform library for this run' }) -join ' '
  Check 'the warning names what still fires (dataset-open-without-close), not that every finding is dropped' (($wl -match 'dataset-open-without-close') -and ($wl -notmatch 'are dropped')) $wl
  Check 'unknown receiver type: dataset-open-without-close still fires without a library' (@($all | Where-Object { $_ -match 'uB\.pas:16:\d+.*dataset-open-without-close' }).Count -eq 1)
} finally { [IO.Directory]::Delete($WorkDir, $true) }
Write-Host ''
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }