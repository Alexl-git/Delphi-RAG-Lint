<#
  BatteryLogCount.ps1 -- dot-source helper (1.62 TESTINFRA3, DOCDRIFT p3 D4).
  A lane's own battery driver counted fails with a plain `Select-String -Pattern 'FAIL'`, so a runner
  line such as "  PASS  exe alone FAILS (positive control)" read as a failure. tests\run_battery.ps1
  itself judges by exit code and is not affected; this helper is the shared, correct counter for any
  driver that must read a runner log.

  Get-RunnerFailCount -Path <log>
    Counts lines whose FIRST token is the failing verdict: FAIL / FAILED / [FAIL] / ERROR / [ERROR].
    A line that starts with PASS / SKIP / [PASS] never counts, whatever words follow.
#>
function Get-RunnerFailCount {
  [CmdletBinding()] param([Parameter(Mandatory)][string] $Path)
  if (-not (Test-Path -LiteralPath $Path)) { return 0 }
  return @(Get-Content -LiteralPath $Path | Where-Object { $_ -match '^\s*\[?(FAIL|FAILED|ERROR)\]?(\s|:|$)' }).Count
}
