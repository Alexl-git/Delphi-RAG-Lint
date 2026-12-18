# positive-control: di-resolve-unregistered
# positive-control: di-duplicate-registration
# positive-control: di-registration-unreachable
# positive-control: di-impl-not-implementing
<#
  run_v164_di_project.ps1 -- 1.64 lane D1 (PLAN-RULES-165 B1-B4): the four project-wide Spring4D
  container rules of DRagLint.V164.DI.Project on tests\fixtures\v164\di-project.

    di-resolve-unregistered     Resolve<I> reachable from the program, I registered nowhere
    di-duplicate-registration   one interface (+ name) registered by two reachable routines, one finding per pair
    di-registration-unreachable a routine holding registrations that nothing reaches
    di-impl-not-implementing    RegisterType<TFoo>.Implements<IBar> where TFoo does not implement IBar

  RULES: each fixture folder is indexed into its own DB. A line that must report carries
    "// FIRE <rule>"; every other line of that folder must stay silent for the four rules.
    main\  every trigger and the near misses (generic wildcard, dead resolve sites, AsDefault, named
           registrations, init-section / method-pointer / override roots, unindexed base class)
    noreg\ a program with resolves and no registration at all: silent
    nodpr\ no program: unreachable / unregistered stay silent, a same-routine duplicate still fires
  Each rule must fire on every FIRE line (an engine without the rule fails here), be silent elsewhere,
  report in a plain lint-all (ON by default) and be listed by `rules --json`.
  Parameters: -Exe <engine> (default src\cli\Win64\Debug\drag-lint.exe), -WorkDir.
  Exit 0 only when every check passed.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v164-di-project-$PID"
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
try {
$ErrorActionPreference = 'Stop'
$script:Failed = $false
$script:Checks = 0
function Check($n, $ok, $d = '') {
  $script:Checks++
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $(if ($ok) { '' } else { $d })) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
$Fix = (Resolve-Path "$PSScriptRoot\..\fixtures\v164\di-project").Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
New-Item -ItemType Directory $WorkDir | Out-Null
$Cfg = Join-Path $WorkDir 'cfg.json'
[IO.File]::WriteAllText($Cfg, '{}', [Text.Encoding]::ASCII)
$Rules = @('di-resolve-unregistered', 'di-duplicate-registration', 'di-registration-unreachable', 'di-impl-not-implementing')
$RulePattern = ' (' + ($Rules -join '|') + ')$'

function Get-Found([string[]]$Argv) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @Argv --json 2>$null }
  $txt = ($raw | Where-Object { $_ -is [string] }) -join "`n"
  $i = $txt.IndexOf('['); if ($i -lt 0) { return @() }
  return ,@($txt.Substring($i) | ConvertFrom-Json | ForEach-Object { $_ } | Where-Object { $_.rule -ne 'library-rules-not-run' } | ForEach-Object {
    $r = if ($_.rule_id) { $_.rule_id } else { $_.rule }
    $p = if ($_.file_path) { $_.file_path } elseif ($_.path) { $_.path } else { $_.file }
    "{0}:{1} {2}" -f (Split-Path $p -Leaf), $_.start_line, $r })
}
function Get-Wanted([string]$Src, [string]$Rule) {
  return ,@(Get-ChildItem $Src -Include *.pas, *.dpr -Recurse | ForEach-Object { $f = $_; $n = 0
    [IO.File]::ReadAllLines($f.FullName) | ForEach-Object { $n++; if ($_ -match "// FIRE $Rule\b") { "{0}:{1} {2}" -f $f.Name, $n, $Rule } } })
}

$TotalWanted = 0
foreach ($Case in @('main', 'noreg', 'nodpr')) {
  Write-Host "FIXTURE $Case" -ForegroundColor Cyan
  $Src = Join-Path $WorkDir $Case
  New-Item -ItemType Directory $Src | Out-Null
  Copy-Item "$Fix\$Case\*" $Src
  $Db = Join-Path $WorkDir "$Case.sqlite"
  & { $ErrorActionPreference = 'Continue'; & $Exe index $Src --db $Db 2>&1 | ForEach-Object { "$_" } } | Out-Null
  Check "$Case indexed" (Test-Path $Db)
  foreach ($Rule in $Rules) {
    $want = Get-Wanted $Src $Rule
    $TotalWanted += $want.Count
    $got  = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg, '--rule', $Rule)
    foreach ($w in $want) { Check "fires $w" ($got -contains $w) }
    $extra = @($got | Where-Object { $want -notcontains $_ })
    Check "$Case $Rule silent elsewhere ($($want.Count) FIRE line(s))" ($extra.Count -eq 0) ($extra -join ', ')
  }
  # ON by default: a plain lint-all reports exactly the FIRE lines of the four rules.
  $wantAll = @($Rules | ForEach-Object { Get-Wanted $Src $_ } | ForEach-Object { $_ })
  $plain = @(Get-Found @('lint-all', '--db', $Db, '--config', $Cfg) | ForEach-Object { $_ } | Where-Object { $_ -match $RulePattern })
  $miss = @($wantAll | Where-Object { $plain -notcontains $_ })
  $more = @($plain | Where-Object { $wantAll -notcontains $_ })
  Check "$Case plain lint-all (ON by default) reports exactly the FIRE lines" (($miss.Count -eq 0) -and ($more.Count -eq 0)) "(missing: $($miss -join ', '); extra: $($more -join ', '))"
}
foreach ($Rule in $Rules) {
  $n = @(Get-ChildItem $Fix -Include *.pas, *.dpr -Recurse | Select-String -Pattern "// FIRE $Rule\b").Count
  Check "$Rule has firing controls (positive control)" ($n -gt 0) "($n)"
}

Write-Host 'THE CATALOG' -ForegroundColor Cyan
$cat = (& { $ErrorActionPreference = 'Continue'; & $Exe rules --json 2>$null } | Out-String) | ConvertFrom-Json | ForEach-Object { $_ }
$Sev = @{ 'di-resolve-unregistered' = 'warning'; 'di-duplicate-registration' = 'warning'; 'di-registration-unreachable' = 'warning'; 'di-impl-not-implementing' = 'error' }
foreach ($r in $Rules) {
  $row = @($cat.rules | Where-Object { $_.id -eq $r })
  Check "rules lists $r (dependency-injection, $($Sev[$r]), ON)" (($row.Count -eq 1) -and ($row[0].category -eq 'dependency-injection') -and ($row[0].default_severity -eq $Sev[$r]) -and ($row[0].default_enabled)) "($($row | ConvertTo-Json -Compress))"
}

if ($script:Failed) { Write-Host ("FAIL ({0} checks)" -f $script:Checks) -ForegroundColor Red; exit 1 }
Write-Host ("PASS ({0} checks)" -f $script:Checks) -ForegroundColor Green
exit 0
} finally {
  if (($WorkDir -like "$env:TEMP\drag-lint-v164-di-project-$PID*") -and (Test-Path -LiteralPath $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
}
