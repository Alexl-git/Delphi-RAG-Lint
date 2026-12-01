<#
  run_battery_logcount_guard.ps1 -- 1.62 TESTINFRA3. A PASS line that merely contains the word FAIL
  ("PASS  exe alone FAILS (positive control)") must not count as a failure; a real FAIL line must.
  POSITIVE CONTROL: the old counter (plain 'FAIL' match) is run on the same planted log and MUST
  over-count, which proves the planted log can tell the two counters apart.
  Usage: pwsh -File run_battery_logcount_guard.ps1   Exit 0 = pass, 1 = fail.
#>
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib\BatteryLogCount.ps1')
$script:fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { Write-Host "  PASS  $Name" } else { Write-Host "  FAIL  $Name  $Detail" -ForegroundColor Red; $script:fail++ }
}
$work = Join-Path ([IO.Path]::GetTempPath()) ('dl-logcount-' + [guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Force -Path $work)
try {
  $clean = Join-Path $work 'clean.log'
  [IO.File]::WriteAllText($clean, "  PASS  exe alone FAILS (positive control)`r`n[PASS] x FAILED as planned`r`n  SKIP  FAIL words`r`n")
  $bad = Join-Path $work 'bad.log'
  [IO.File]::WriteAllText($bad, "  PASS  ok`r`n  FAIL  real one`r`n[FAIL] another`r`nFAILED sections (1 of 3)`r`n")
  $old = { param($f) @(Select-String -Path $f -Pattern 'FAIL' -SimpleMatch).Count }
  Check 'positive control: the old plain-text counter over-counts the clean log' ((& $old $clean) -ge 3) ("old=" + (& $old $clean))
  Check 'clean log (PASS lines containing FAIL) counts 0' ((Get-RunnerFailCount -Path $clean) -eq 0) ("got " + (Get-RunnerFailCount -Path $clean))
  Check 'bad log counts the 3 real fail lines' ((Get-RunnerFailCount -Path $bad) -eq 3) ("got " + (Get-RunnerFailCount -Path $bad))
  Check 'missing log counts 0' ((Get-RunnerFailCount -Path (Join-Path $work 'nope.log')) -eq 0)
} finally { [IO.Directory]::Delete($work, $true) }
if ($script:fail -gt 0) { Write-Host "BATTERY LOGCOUNT GUARD: FAIL ($script:fail)" -ForegroundColor Red; exit 1 }
Write-Host 'BATTERY LOGCOUNT GUARD: PASS'
exit 0
