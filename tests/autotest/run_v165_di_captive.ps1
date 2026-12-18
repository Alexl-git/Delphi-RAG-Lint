# positive-control: di-captive-dependency
<#
  run_v165_di_captive.ps1 -- 1.65 lane D3a (PLAN-RULES-165 B8): the project-wide Spring4D rule
  di-captive-dependency of DRagLint.V164.DI.Project on tests\fixtures\v165\di-captive.

    di-captive-dependency  a singleton registration whose implementation receives (constructor
                           parameter or [Inject] field / property) an interface registered only
                           transient or singleton-per-thread: the dependency is captured for the
                           life of the program and, per-thread, used from every thread

  RULES: the fixture folder is indexed into its own DB. A line that must report carries
    "// FIRE di-captive-dependency"; every other line must stay silent.
    main\  positive controls: transient ctor param, per-thread ctor param, [Inject] field, an
           inherited constructor, the greediest of two constructors.
           near misses: singleton -> singleton, TFunc<I> / Lazy<I> / ILazy<I>, an unregistered
           param, an [Inject] constructor that takes the singleton only, a field without [Inject],
           a pooled and a mixed-lifetime dependency, transient and per-thread captors.
  The rule must fire on every FIRE line (an engine without the rule fails here), be silent
  elsewhere, report in a plain lint-all (ON by default), be listed by `rules --json`, and no
  1.64 DI rule (B1-B7) may report on a FIRE line (overlap check).
  Parameters: -Exe <engine> (default src\cli\Win64\Debug\drag-lint.exe), -WorkDir.
  Exit 0 only when every check passed.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v165-di-captive-$PID"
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
$Fix = (Resolve-Path "$PSScriptRoot\..\fixtures\v165\di-captive").Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
New-Item -ItemType Directory $WorkDir | Out-Null
$Cfg = Join-Path $WorkDir 'cfg.json'
[IO.File]::WriteAllText($Cfg, '{}', [Text.Encoding]::ASCII)
$Rule = 'di-captive-dependency'
$Older = @('di-resolve-unregistered', 'di-duplicate-registration', 'di-registration-unreachable', 'di-impl-not-implementing',
  'di-resolve-in-loop', 'di-service-locator', 'di-registration-error-swallowed')

function Get-Found([string[]]$Argv) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @Argv --json 2>$null }
  $txt = ($raw | Where-Object { $_ -is [string] }) -join "`n"
  $i = $txt.IndexOf('['); if ($i -lt 0) { return @() }
  return ,@($txt.Substring($i) | ConvertFrom-Json | ForEach-Object { $_ } | Where-Object { $_.rule -ne 'library-rules-not-run' } | ForEach-Object {
    $r = if ($_.rule_id) { $_.rule_id } else { $_.rule }
    $p = if ($_.file_path) { $_.file_path } elseif ($_.path) { $_.path } else { $_.file }
    "{0}:{1} {2}" -f (Split-Path $p -Leaf), $_.start_line, $r })
}
function Get-Wanted([string]$Src, [string]$R) {
  return ,@(Get-ChildItem $Src -Include *.pas, *.dpr -Recurse | ForEach-Object { $f = $_; $n = 0
    [IO.File]::ReadAllLines($f.FullName) | ForEach-Object { $n++; if ($_ -match "// FIRE $R\b") { "{0}:{1} {2}" -f $f.Name, $n, $R } } })
}

foreach ($Case in @('main')) {
  Write-Host "FIXTURE $Case" -ForegroundColor Cyan
  $Src = Join-Path $WorkDir $Case
  New-Item -ItemType Directory $Src | Out-Null
  Copy-Item "$Fix\$Case\*" $Src
  $Db = Join-Path $WorkDir "$Case.sqlite"
  & { $ErrorActionPreference = 'Continue'; & $Exe index $Src --db $Db 2>&1 | ForEach-Object { "$_" } } | Out-Null
  Check "$Case indexed" (Test-Path $Db)
  $want = Get-Wanted $Src $Rule
  $got  = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg, '--rule', $Rule)
  foreach ($w in $want) { Check "fires $w" ($got -contains $w) }
  $extra = @($got | Where-Object { $want -notcontains $_ })
  Check "$Case $Rule silent elsewhere ($($want.Count) FIRE line(s))" ($extra.Count -eq 0) ($extra -join ', ')
  $plain = @(Get-Found @('lint-all', '--db', $Db, '--config', $Cfg) | ForEach-Object { $_ })
  $mine = @($plain | Where-Object { $_ -match " $Rule$" })
  $miss = @($want | Where-Object { $mine -notcontains $_ })
  $more = @($mine | Where-Object { $want -notcontains $_ })
  Check "$Case plain lint-all (ON by default) reports exactly the FIRE lines" (($miss.Count -eq 0) -and ($more.Count -eq 0)) "(missing: $($miss -join ', '); extra: $($more -join ', '))"
  # C1 overlap: no 1.64 DI rule reports on a line this rule owns.
  $lines = @($want | ForEach-Object { ($_ -split ' ')[0] })
  $overlap = @($plain | Where-Object { $p = $_ -split ' '; ($Older -contains $p[1]) -and ($lines -contains $p[0]) })
  Check "$Case no 1.64 DI rule reports on a FIRE line (overlap)" ($overlap.Count -eq 0) ($overlap -join ', ')
}
$n = @(Get-ChildItem $Fix -Include *.pas, *.dpr -Recurse | Select-String -Pattern "// FIRE $Rule\b").Count
Check "$Rule has firing controls (positive control)" ($n -ge 5) "($n)"

Write-Host 'THE CATALOG' -ForegroundColor Cyan
$cat = (& { $ErrorActionPreference = 'Continue'; & $Exe rules --json 2>$null } | Out-String) | ConvertFrom-Json | ForEach-Object { $_ }
$row = @($cat.rules | Where-Object { $_.id -eq $Rule })
Check "rules lists $Rule (dependency-injection, warning, ON)" (($row.Count -eq 1) -and ($row[0].category -eq 'dependency-injection') -and ($row[0].default_severity -eq 'warning') -and ($row[0].default_enabled)) "($($row | ConvertTo-Json -Compress))"

if ($script:Failed) { Write-Host ("FAIL ({0} checks)" -f $script:Checks) -ForegroundColor Red; exit 1 }
Write-Host ("PASS ({0} checks)" -f $script:Checks) -ForegroundColor Green
exit 0
} finally {
  if (($WorkDir -like "$env:TEMP\drag-lint-v165-di-captive-$PID*") -and (Test-Path -LiteralPath $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
}