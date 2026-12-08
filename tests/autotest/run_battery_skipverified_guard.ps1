<#
  run_battery_skipverified_guard.ps1 -- 1.67 TWINVERIFY. tests\run_battery.ps1 -SkipVerified <file> leaves out every
  runner the file lists (the runners whose Delphi twin was proven GREEN beside a GREEN runner on the same engine)
  and prints how many it skipped; without the switch the selection is unchanged.
  POSITIVE CONTROL: the same -List run WITHOUT the switch lists both planted runners, so their absence under the
  switch is the switch's doing, not an enumeration that never saw them.
  Usage: pwsh -File run_battery_skipverified_guard.ps1   Exit 0 = pass, 1 = fail.
#>
$ErrorActionPreference = 'Stop'
$script:fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { Write-Host "  PASS  $Name" } else { Write-Host "  FAIL  $Name  $Detail" -ForegroundColor Red; $script:fail++ }
}
$battery = Join-Path $PSScriptRoot '..\run_battery.ps1'
$repo    = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$a = 'tests/autotest/run_battery_logcount_guard.ps1'
$b = 'tests/autotest/run_battery_pwsh7_guard.ps1'
function Invoke-BatteryList([string[]]$Extra) {
  $out = @(& { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -NonInteractive -File $battery -List @Extra 2>&1 | ForEach-Object { "$_" } })
  return [pscustomobject]@{ Code = $LASTEXITCODE; Lines = $out }
}
function Get-Listed($r) { @($r.Lines | Where-Object { $_ -match '^tests/.+\.ps1$' }) }

$work = Join-Path ([IO.Path]::GetTempPath()) ('dl-skipverified-' + [guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Force -Path $work)
try {
  $base = Invoke-BatteryList @()
  $baseListed = Get-Listed $base
  Check 'positive control: -List without the switch lists both planted runners' (($baseListed -contains $a) -and ($baseListed -contains $b)) "listed=$($baseListed.Count)"
  Check 'default run prints no skipped-by-twin line' (-not ($base.Lines -match 'skipped \d+ runner')) ''

  # one absolute Windows path, one repo-relative path, a comment, a blank line and a runner that does not exist
  $f = Join-Path $work 'VERIFIED.txt'
  $abs = Join-Path $repo ($a -replace '/', '\')
  [IO.File]::WriteAllText($f, "# proven twins`r`n$abs`r`n`r`n$b`r`ntests/autotest/run_no_such_runner_xyz.ps1`r`n")
  $skip = Invoke-BatteryList @('-SkipVerified', $f)
  $skipListed = Get-Listed $skip
  Check '-SkipVerified exits 0' ($skip.Code -eq 0) "exit=$($skip.Code)"
  Check '-SkipVerified drops the runner named by an absolute path' (-not ($skipListed -contains $a)) ''
  Check '-SkipVerified drops the runner named by a relative path' (-not ($skipListed -contains $b)) ''
  Check '-SkipVerified keeps every other runner' ($skipListed.Count -eq ($baseListed.Count - 2)) "base=$($baseListed.Count) skip=$($skipListed.Count)"
  $line = @($skip.Lines -match 'SkipVerified.*skipped 2 runner')
  Check '-SkipVerified prints how many it skipped (2)' ($line.Count -eq 1) (($skip.Lines -match 'SkipVerified') -join ' | ')
  Check '-SkipVerified reports the listed runner it could not find (1)' (@($skip.Lines -match 'not found.*: 1\b').Count -eq 1) (($skip.Lines -match 'not found') -join ' | ')

  $miss = Invoke-BatteryList @('-SkipVerified', (Join-Path $work 'nope.txt'))
  Check 'a missing -SkipVerified file is an error (exit 2), never a silent full run' ($miss.Code -eq 2) "exit=$($miss.Code)"
} finally { [IO.Directory]::Delete($work, $true) }
if ($script:fail -gt 0) { Write-Host "BATTERY SKIPVERIFIED GUARD: FAIL ($script:fail)" -ForegroundColor Red; exit 1 }
Write-Host 'BATTERY SKIPVERIFIED GUARD: PASS'
exit 0
