# positive-control: di-resolve-in-hot-handler
# positive-control: di-register-after-build
# positive-control: di-build-missing
<#
  run_v165_D3b_di_ext.ps1 -- 1.65 lane D3b (PLAN-RULES-165 B9, B10, B11): three Spring4D rules on
  tests\fixtures\v165\di-ext.

    di-resolve-in-hot-handler  B9   a container Resolve / TryResolve inside a handler that runs per row or
                                    per paint: a method named like OnCalcFields / OnGetText / OnDrawCell /
                                    OnCustomDrawCell / OnTimer / Paint, or bound to one of those events in
                                    the form's .dfm (project-wide, index facts)
    di-register-after-build    B10  a Register... call on the same container text as an earlier Build in
                                    the same routine (per-file, from the parse tree)
    di-build-missing           B11  the project registers types and calls no container Build anywhere
                                    (project-wide; one finding, on the first registration)

  RULES: each fixture folder is indexed into its own DB. A line that must report carries
  "// FIRE <rule>"; every other line, of every rule, must stay silent. Every rule is checked on every
  fixture, so a rule firing in the wrong fixture fails here.
    hot\        B9 positives (name-matched and DFM-bound handlers), near misses (FormCreate, a click
                handler, a helper that merely contains Timer, a plain procedure named DrawCell)
    build\      B10 positives (global and local container, several registrations after Build), near
                misses (in order, another container, another routine, exclusive if / else branches)
    nobuild\    B11 positive (and a Build of a non-container class that must not count)
    buildunit\  B11 near miss: Build called from a unit
    noreg\      B11 near miss: nothing registered
  Also: every rule reports in a plain lint-all (all three are ON by default), is listed by `rules --json`,
  and no earlier DI rule reports on a FIRE line (overlap check).
  Parameters: -Exe <engine> (default src\cli\Win64\Debug\drag-lint.exe), -WorkDir.
  Exit 0 only when every check passed.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v165-d3b-di-ext-$PID"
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
$Fix = (Resolve-Path "$PSScriptRoot\..\fixtures\v165\di-ext").Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
New-Item -ItemType Directory $WorkDir | Out-Null
$Cfg = Join-Path $WorkDir 'cfg.json'
[IO.File]::WriteAllText($Cfg, '{}', [Text.Encoding]::ASCII)
$Rules = @(
  @{ Id = 'di-resolve-in-hot-handler'; Sev = 'hint';    Min = 8 },
  @{ Id = 'di-register-after-build';   Sev = 'warning'; Min = 4 },
  @{ Id = 'di-build-missing';          Sev = 'warning'; Min = 1 })
$Older = @('di-resolve-unregistered', 'di-duplicate-registration', 'di-registration-unreachable', 'di-impl-not-implementing',
  'di-resolve-in-loop', 'di-service-locator', 'di-registration-error-swallowed', 'di-captive-dependency')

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

foreach ($Case in @('hot', 'build', 'nobuild', 'buildunit', 'noreg')) {
  Write-Host "FIXTURE $Case" -ForegroundColor Cyan
  $Src = Join-Path $WorkDir $Case
  New-Item -ItemType Directory $Src | Out-Null
  Copy-Item "$Fix\$Case\*" $Src
  $Db = Join-Path $WorkDir "$Case.sqlite"
  $ixLog = @(& { $ErrorActionPreference = 'Continue'; & $Exe index $Src --db $Db 2>&1 | ForEach-Object { "$_" } })
  Check "$Case indexed" (Test-Path $Db)
  # EXTFIX-165: a unit that throws during indexing drops out silently; this runner only went red by missing FIRE lines.
  $ixBad = @($ixLog | Where-Object { $_ -match 'FAILED to index|ERROR indexing' })
  Check "$Case no file FAILED to index" ($ixBad.Count -eq 0) ($ixBad -join ' | ')
  $plain = @(Get-Found @('lint-all', '--db', $Db, '--config', $Cfg) | ForEach-Object { $_ })
  $allLines = @()
  foreach ($R in $Rules) {
    $id = $R.Id
    $want = Get-Wanted $Src $id
    $got  = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg, '--rule', $id)
    foreach ($w in $want) { Check "fires $w" ($got -contains $w) }
    $extra = @($got | Where-Object { $want -notcontains $_ })
    Check "$Case $id silent elsewhere ($($want.Count) FIRE line(s))" ($extra.Count -eq 0) ($extra -join ', ')
    $mine = @($plain | Where-Object { $_ -match " $id$" })
    $miss = @($want | Where-Object { $mine -notcontains $_ })
    $more = @($mine | Where-Object { $want -notcontains $_ })
    Check "$Case plain lint-all (ON by default) reports exactly the $id FIRE lines" (($miss.Count -eq 0) -and ($more.Count -eq 0)) "(missing: $($miss -join ', '); extra: $($more -join ', '))"
    $allLines += @($want | ForEach-Object { ($_ -split ' ')[0] })
  }
  $overlap = @($plain | Where-Object { $p = $_ -split ' '; ($Older -contains $p[1]) -and ($allLines -contains $p[0]) })
  Check "$Case no earlier DI rule reports on a FIRE line (overlap)" ($overlap.Count -eq 0) ($overlap -join ', ')
}
foreach ($R in $Rules) {
  $n = @(Get-ChildItem $Fix -Include *.pas, *.dpr -Recurse | Select-String -Pattern "// FIRE $($R.Id)\b").Count
  Check "$($R.Id) has firing controls (positive control)" ($n -ge $R.Min) "($n, need $($R.Min))"
}

Write-Host 'THE CATALOG' -ForegroundColor Cyan
$cat = (& { $ErrorActionPreference = 'Continue'; & $Exe rules --json 2>$null } | Out-String) | ConvertFrom-Json | ForEach-Object { $_ }
foreach ($R in $Rules) {
  $row = @($cat.rules | Where-Object { $_.id -eq $R.Id })
  Check "rules lists $($R.Id) (dependency-injection, $($R.Sev), ON)" (($row.Count -eq 1) -and ($row[0].category -eq 'dependency-injection') -and ($row[0].default_severity -eq $R.Sev) -and ($row[0].default_enabled)) "($($row | ConvertTo-Json -Compress))"
}

if ($script:Failed) { Write-Host ("FAIL ({0} checks)" -f $script:Checks) -ForegroundColor Red; exit 1 }
Write-Host ("PASS ({0} checks)" -f $script:Checks) -ForegroundColor Green
exit 0
} finally {
  if (($WorkDir -like "$env:TEMP\drag-lint-v165-d3b-di-ext-$PID*") -and (Test-Path -LiteralPath $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
}