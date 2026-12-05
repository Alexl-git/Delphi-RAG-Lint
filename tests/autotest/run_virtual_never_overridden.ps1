# Guard: virtual-never-overridden (gap-rules wave, lane G8, project-wide, hint, OFF by default until 1.66, ON by default since 1.67 DEFAULTS167).
#
# Fixture tests\lint-project\virtual-never-overridden\uV.pas:
#   DrawA virtual, no override anywhere          -> FIRES (line 8)
#   DrawB virtual, overridden by TCircle.DrawB   -> silent (the non-hit)
#   DrawC virtual abstract                       -> silent
#   DrawD dynamic, no override                   -> FIRES (line 11)
#   constructor Create virtual                   -> silent (metaclass construction is invisible to the index)
# ON by default since 1.67 (DEFAULTS167): with no config and no --rule the rule must report exactly the lines the config run reports (8, 11).
# Fix (risky): deletes the `virtual;` / `dynamic;` directive; expected\uV.fixed.pas is hand-written.
# Usage: pwsh -File tests/autotest/run_virtual_never_overridden.ps1 [-Exe <path>]
[CmdletBinding()]
param([string]$Exe = '',
      [string]$WorkDir = "$env:TEMP\drag-lint-g8-vno-$PID")
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\g8-common.ps1"
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
New-Item -ItemType Directory -Force $WorkDir | Out-Null
$rule = 'virtual-never-overridden'
try {
  $fx = New-G8Scratch $rule $WorkDir
  $db = Join-Path $WorkDir 'fx.sqlite'
  $cfg = Join-Path $PSScriptRoot "..\lint-project\$rule\expected\config.json"
  Check 'index exits 0' ((Invoke-G8Index $Exe $fx $db) -eq 0)
  $off = Get-G8Findings $Exe $db $rule -AllRules
  $f = Get-G8Findings $Exe $db $rule @('--config', $cfg)
  Show-G8Findings $f
  $lines = @($f | ForEach-Object { [int]$_.start_line } | Sort-Object)
  Check 'positive: DrawA flagged (line 8)' ($lines -contains 8)
  Check 'positive: DrawD (dynamic) flagged (line 11)' ($lines -contains 11)
  Check 'negative: overridden DrawB, abstract DrawC and virtual constructor silent' ($f.Count -eq 2)
  Check 'severity is hint' (($f.Count -gt 0) -and ($f[0].severity -eq 'hint'))
  # --- fix
  $pas = Join-Path $fx 'uV.pas'
  $want = Join-Path $PSScriptRoot "..\lint-project\$rule\expected\uV.fixed.pas"
  $fixArgs = @('--config', $cfg, '--fix', '--fix-rule', $rule, '--apply', '--no-backup', '--no-compile-gate')   # BK-GATE B23: loose-folder fixture, no project to gate on
  & { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $db --rule $rule @fixArgs 2>&1 | ForEach-Object { "$_" } } | Out-Null
  Check 'fix: result is byte-identical to expected\uV.fixed.pas' (Test-G8BytesEqual $pas $want)
  $before = [IO.File]::ReadAllBytes($pas)
  & { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $db --rule $rule @fixArgs 2>&1 | ForEach-Object { "$_" } } | Out-Null
  Check 'fix: second run leaves the bytes unchanged' ([Linq.Enumerable]::SequenceEqual([byte[]]$before, [byte[]][IO.File]::ReadAllBytes($pas)))
  Check 'fix: reindexed fixed file no longer fires' ((Invoke-G8Index $Exe $fx $db) -eq 0 -and (Get-G8Findings $Exe $db $rule @('--config', $cfg)).Count -eq 0)
  # ON by default since 1.67 (DEFAULTS167): a plain run (no config, no --rule) reports the same two lines as the config run.
  $offLines = @($off | ForEach-Object { [int]$_.start_line } | Sort-Object)
  Check 'ON by default (1.67 DEFAULTS167): no config, no --rule -> same two findings as the config run (8, 11)' ((($offLines -join ',') -eq ($lines -join ',')) -and ($f.Count -eq 2) -and ($offLines.Count -eq 2))
} finally { [IO.Directory]::Delete($WorkDir, $true) }
Write-Host ''
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }