<#
  BatteryTier.ps1 -- 1.68 BATTSPLIT. The battery runs in two tiers:
    release  fast, deterministic checks; the release step runs this tier (tests\run_battery.ps1 -Tier release, the default).
    weekly   slow or environment-bound runners: GUI drivers, runners that need a real project / library DB, python or
             node, load / soak / scaling guards, multi-minute lint-all with extra rules, and every runner whose measured
             wall-clock is at or above the slow threshold. Runs on a schedule (-Tier weekly), never dropped.
  The tier of every runner is DATA: tests\battery-tiers.tsv (runner, tier, reason, seconds). The classifier below is
  rule-based and only GENERATES that file (tests\autotest\battery_tiers_build.ps1); explicit exceptions live in
  tests\battery-tier-overrides.tsv. The driver reads the manifest; it never re-classifies.
  Guard: tests\autotest\run_battery_tier_guard.ps1.
#>

# Source text with comments removed: whole-line '#' comments and <# ... #> blocks. A rule that matched prose
# ("do not call python here") would put a fast runner into the weekly tier -- a census that cannot tell code
# from prose is the failure this repo has logged repeatedly.
function Get-BatteryTierCode([string]$Path) {
  $text = [IO.File]::ReadAllText($Path)
  $text = [regex]::Replace($text, '(?s)<#.*?#>', '')
  $lines = foreach ($l in ($text -split "`r?`n")) { if ($l -notmatch '^\s*#') { $l } }
  return ($lines -join "`n")
}

# Ordered content / name rules. The first rule that matches gives the tier and the reason.
$script:BatteryTierRules = @(
  [pscustomobject]@{ Id = 'gui';      Name = '';                               Code = 'MainWindowHandle|SendKeys|UIAutomation|EnumWindows|FindWindow|LVM_GETITEMCOUNT|WM_GETTEXT|drive-[a-z-]+\.ps1|drag-lint-view\.exe|\bDLView\.exe';  Reason = 'GUI driver (window handles / a GUI exe)' }
  [pscustomobject]@{ Id = 'realdb';   Name = '';                               Code = 'C:\\Projects\\(?!Delphi-RAG-lint\\)[^''"\r\n]*\.(sqlite|dproj)|src\\(cli|delphi-plugin)\\_D-RAG\\|\\\.drag-lint\\library-Win(32|64)[^''"\r\n]*\.sqlite|MicroniteMW1Service';  Reason = 'needs a real project or library DB' }
  [pscustomobject]@{ Id = 'python';   Name = '';                               Code = 'Get-Command\s+python|&\s*[''"]?(python3?|py)(\.exe)?[''"]?\s|python3?\.exe|\bpy\.exe';  Reason = 'runs python' }
  [pscustomobject]@{ Id = 'node';     Name = '';                               Code = 'Get-Command\s+(node|npm|npx)\b|&\s*[''"]?(node|npm|npx)(\.exe|\.cmd)?[''"]?\s|\bnode\.exe|\bnpm(\.cmd)?\s+(test|run|install|ci)\b|\bnpx\s';  Reason = 'runs node' }
  [pscustomobject]@{ Id = 'soak';     Name = 'soak|scaling|stress|_load_';     Code = '';  Reason = 'load / soak / scaling guard' }
)
# lint-all with extra rules (--enable) is weekly only when it is also multi-second: a lint-all over a five-unit
# fixture DB is as fast as any other check, and moving it would only thin the release tier.
$script:BatteryTierLintAllCode = 'lint-all[^\r\n]*--enable|--enable[^\r\n]*lint-all'

<#
  Classify one runner. $RelPath = repo-relative, '/'-separated. $Seconds = measured wall-clock (or -1 = unknown).
  $SlowSec = the slow threshold. $Overrides = hashtable rel(lower) -> @{Tier; Reason}. Returns @{Tier; Reason}.
#>
function Get-BatteryTier([string]$FullPath, [string]$RelPath, [double]$Seconds, [double]$SlowSec, [hashtable]$Overrides, [double]$LintAllSec = 15) {
  $k = $RelPath.ToLowerInvariant()
  if ($Overrides -and $Overrides.ContainsKey($k)) {
    $o = $Overrides[$k]
    return [pscustomobject]@{ Tier = $o.Tier; Reason = ('override: ' + $o.Reason) }
  }
  $code = Get-BatteryTierCode $FullPath
  $leaf = [IO.Path]::GetFileName($RelPath)
  foreach ($r in $script:BatteryTierRules) {
    if ($r.Name -and $leaf -match $r.Name) { return [pscustomobject]@{ Tier = 'weekly'; Reason = ('rule ' + $r.Id + ': ' + $r.Reason) } }
    if ($r.Code -and [regex]::IsMatch($code, $r.Code, 'Multiline')) { return [pscustomobject]@{ Tier = 'weekly'; Reason = ('rule ' + $r.Id + ': ' + $r.Reason) } }
  }
  if ($Seconds -ge $LintAllSec -and [regex]::IsMatch($code, $script:BatteryTierLintAllCode)) {
    return [pscustomobject]@{ Tier = 'weekly'; Reason = ('rule lintall: lint-all with extra rules, {0:N1} s >= {1} s' -f $Seconds, $LintAllSec) }
  }
  if ($Seconds -ge $SlowSec) {
    return [pscustomobject]@{ Tier = 'weekly'; Reason = ('rule slow: {0:N1} s >= {1} s' -f $Seconds, $SlowSec) }
  }
  if ($Seconds -lt 0) { return [pscustomobject]@{ Tier = 'release'; Reason = 'default: fast (no timing on record)' } }
  return [pscustomobject]@{ Tier = 'release'; Reason = ('default: fast ({0:N1} s)' -f $Seconds) }
}

# Read the manifest (TSV: runner, tier, reason, seconds; '#' comments). Returns a list of rows, duplicates kept so
# a guard can see them.
function Read-BatteryTierManifest([string]$Path) {
  $rows = New-Object System.Collections.Generic.List[object]
  foreach ($l in [IO.File]::ReadAllLines($Path)) {
    if ($l -eq '' -or $l.StartsWith('#')) { continue }
    $f = $l -split "`t"
    if ($f[0] -eq 'runner') { continue }
    $sec = -1.0; if ($f.Count -gt 3 -and $f[3] -ne '') { $sec = [double]::Parse($f[3], [Globalization.CultureInfo]::InvariantCulture) }
    $rows.Add([pscustomobject]@{ Runner = $f[0]; Tier = $(if ($f.Count -gt 1) { $f[1] } else { '' }); Reason = $(if ($f.Count -gt 2) { $f[2] } else { '' }); Seconds = $sec })
  }
  return , $rows.ToArray()
}

<#
  The guard's checks, as a function so the guard can run it on the REAL tree and on planted inputs (positive control).
  $Runners = repo-relative runner paths the battery enumerates; $Rows = manifest rows. Returns a list of problem
  strings; empty = clean.
#>
function Test-BatteryTierManifest([string[]]$Runners, [object[]]$Rows) {
  $problems = New-Object System.Collections.Generic.List[string]
  $seen = @{}
  foreach ($r in $Rows) {
    $k = $r.Runner.ToLowerInvariant()
    if ($seen.ContainsKey($k)) { $problems.Add("listed twice: $($r.Runner)") } else { $seen[$k] = $r }
    if ($r.Tier -notin @('release', 'weekly')) { $problems.Add("bad tier '$($r.Tier)': $($r.Runner)") }
    if ([string]::IsNullOrWhiteSpace($r.Reason)) { $problems.Add("no reason: $($r.Runner)") }
  }
  $have = @{}
  foreach ($x in $Runners) {
    $k = $x.ToLowerInvariant(); $have[$k] = $true
    if (-not $seen.ContainsKey($k)) { $problems.Add("unlisted runner (no tier): $x") }
  }
  foreach ($k in $seen.Keys) { if (-not $have.ContainsKey($k)) { $problems.Add("stale row (no such runner): $($seen[$k].Runner)") } }
  if (@($Rows | Where-Object { $_.Tier -eq 'weekly' }).Count -eq 0) { $problems.Add('weekly tier is empty') }
  if (@($Rows | Where-Object { $_.Tier -eq 'release' }).Count -eq 0) { $problems.Add('release tier is empty') }
  return , $problems.ToArray()
}
