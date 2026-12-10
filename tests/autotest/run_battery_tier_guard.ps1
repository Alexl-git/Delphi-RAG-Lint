<#
  run_battery_tier_guard.ps1 -- 1.68 BATTSPLIT. The battery runs in two tiers (tests\battery-tiers.tsv, read by
  tests\run_battery.ps1 -Tier release|weekly|all). Nothing may be lost in the split:
    T1  every run_*.ps1 the battery enumerates has exactly one row in the manifest, with tier release|weekly and a
        reason; no row names a runner that no longer exists; neither tier is empty.
    T2  POSITIVE CONTROLS on the same check: a planted unlisted runner, a duplicate row, a bad tier, a stale row and
        an all-release manifest (empty weekly tier) are each REPORTED -- so T1's "clean" is not a check that cannot fail.
    T3  the driver: -List -Tier release and -List -Tier weekly are disjoint and together equal -List -Tier all; the
        release list equals the manifest's release rows; the default (no -Tier) is the release tier; the header
        prints the tier and how many runners it skipped.
    T4  -Include with no -Tier still selects a WEEKLY runner (the caller named it); -Include with -Tier release does not.
  Fix for an unlisted runner: pwsh -File tests\autotest\battery_tiers_build.ps1 -AddMissing
  Usage: pwsh -File run_battery_tier_guard.ps1   Exit 0 = pass, 1 = fail.
#>
$ErrorActionPreference = 'Stop'
$script:fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { Write-Host "  PASS  $Name" } else { Write-Host "  FAIL  $Name  $Detail" -ForegroundColor Red; $script:fail++ }
}
. (Join-Path $PSScriptRoot 'lib\BatteryTier.ps1')
$repo     = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$battery  = Join-Path $repo 'tests\run_battery.ps1'
$manifest = Join-Path $repo 'tests\battery-tiers.tsv'

# T1 -- the real tree
Check 'T1 manifest exists' (Test-Path -LiteralPath $manifest -PathType Leaf) $manifest
$rows = Read-BatteryTierManifest $manifest
$runners = @(Get-ChildItem -LiteralPath (Join-Path $repo 'tests') -Recurse -Filter 'run_*.ps1' -File |
  ForEach-Object { $_.FullName.Substring($repo.Length + 1).Replace('\', '/') } | Where-Object { $_ -ne 'tests/run_battery.ps1' })
$problems = Test-BatteryTierManifest $runners $rows
Check ('T1 every runner in exactly one tier ({0} runners, {1} rows)' -f $runners.Count, $rows.Count) ($problems.Count -eq 0) (($problems | Select-Object -First 10) -join ' | ')
$rel = @($rows | Where-Object Tier -eq 'release'); $wk = @($rows | Where-Object Tier -eq 'weekly')
Check ('T1 weekly tier not empty ({0})' -f $wk.Count) ($wk.Count -gt 0) ''
Check ('T1 release tier not empty ({0})' -f $rel.Count) ($rel.Count -gt 0) ''

# T2 -- positive controls: each planted defect must be reported
$planted = 'tests/autotest/run_planted_new_runner_xyz.ps1'
$p = Test-BatteryTierManifest ($runners + $planted) $rows
Check 'T2 an unlisted new runner is reported' (@($p -match [regex]::Escape("unlisted runner (no tier): $planted")).Count -eq 1) ($p -join ' | ')
$p = Test-BatteryTierManifest $runners ($rows + $rows[0])
Check 'T2 a runner listed twice is reported' (@($p -match '^listed twice').Count -eq 1) ($p -join ' | ')
$bad = [pscustomobject]@{ Runner = $rows[0].Runner; Tier = 'nightly'; Reason = 'x'; Seconds = -1 }
$p = Test-BatteryTierManifest $runners (@($bad) + @($rows | Select-Object -Skip 1))
Check 'T2 a tier other than release|weekly is reported' (@($p -match "^bad tier 'nightly'").Count -eq 1) ($p -join ' | ')
$stale = [pscustomobject]@{ Runner = 'tests/autotest/run_gone_xyz.ps1'; Tier = 'release'; Reason = 'x'; Seconds = -1 }
$p = Test-BatteryTierManifest $runners ($rows + $stale)
Check 'T2 a stale row is reported' (@($p -match '^stale row').Count -eq 1) ($p -join ' | ')
$allRel = @($rows | ForEach-Object { [pscustomobject]@{ Runner = $_.Runner; Tier = 'release'; Reason = $_.Reason; Seconds = $_.Seconds } })
$p = Test-BatteryTierManifest $runners $allRel
Check 'T2 an empty weekly tier is reported' (@($p -match '^weekly tier is empty').Count -eq 1) ($p -join ' | ')

# T3 -- the driver
function Invoke-BatteryList([string[]]$Extra) {
  $out = @(& { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -NonInteractive -File $battery -List @Extra 2>&1 | ForEach-Object { "$_" } })
  return [pscustomobject]@{ Code = $LASTEXITCODE; Lines = $out; Listed = @($out | Where-Object { $_ -match '^tests/.+\.ps1$' }) }
}
$lRel = Invoke-BatteryList @('-Tier', 'release')
$lWk  = Invoke-BatteryList @('-Tier', 'weekly')
$lAll = Invoke-BatteryList @('-Tier', 'all')
$lDef = Invoke-BatteryList @()
Check 'T3 -List -Tier release|weekly|all exit 0' (($lRel.Code -eq 0) -and ($lWk.Code -eq 0) -and ($lAll.Code -eq 0)) "rel=$($lRel.Code) wk=$($lWk.Code) all=$($lAll.Code)"
$overlap = @($lRel.Listed | Where-Object { $lWk.Listed -contains $_ })
Check 'T3 release and weekly lists are disjoint' ($overlap.Count -eq 0) (($overlap | Select-Object -First 5) -join ', ')
Check ('T3 release + weekly = all ({0} + {1} = {2})' -f $lRel.Listed.Count, $lWk.Listed.Count, $lAll.Listed.Count) (($lRel.Listed.Count + $lWk.Listed.Count) -eq $lAll.Listed.Count) ''
$relSet = @{}; foreach ($r in $rel) { $relSet[$r.Runner.ToLowerInvariant()] = $true }
$notRel = @($lRel.Listed | Where-Object { -not $relSet.ContainsKey($_.ToLowerInvariant()) })
Check 'T3 every runner -Tier release lists is a release row' ($notRel.Count -eq 0) (($notRel | Select-Object -First 5) -join ', ')
Check 'T3 the default tier is release' (($lDef.Listed -join '|') -eq ($lRel.Listed -join '|')) "default=$($lDef.Listed.Count) release=$($lRel.Listed.Count)"
Check 'T3 the header prints the tier and the count it skipped' (@($lRel.Lines -match ('-Tier release : runners skipped by tier = {0} ' -f $lWk.Listed.Count)).Count -eq 1) (($lRel.Lines -match 'Tier') -join ' | ')

# T4 -- -Include names a weekly runner
$w1 = ($wk | Where-Object { $lAll.Listed -contains $_.Runner } | Select-Object -First 1).Runner
$inc  = Invoke-BatteryList @('-Include', $w1)
$incR = Invoke-BatteryList @('-Include', $w1, '-Tier', 'release')
Check "T4 -Include without -Tier selects the weekly runner $w1" ($inc.Listed -contains $w1) "code=$($inc.Code) listed=$($inc.Listed.Count)"
Check 'T4 -Include with -Tier release leaves it out (refuses an empty selection, exit 2)' (($incR.Code -eq 2) -and -not ($incR.Listed -contains $w1)) "code=$($incR.Code)"

if ($script:fail -gt 0) { Write-Host "BATTERY TIER GUARD: FAIL ($script:fail)" -ForegroundColor Red; exit 1 }
Write-Host 'BATTERY TIER GUARD: PASS'
exit 0
