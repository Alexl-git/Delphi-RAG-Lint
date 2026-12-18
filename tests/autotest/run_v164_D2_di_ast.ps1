# positive-control: di-resolve-in-loop
# positive-control: di-service-locator
# positive-control: di-registration-error-swallowed
<#
  run_v164_D2_di_ast.ps1 -- 1.64 lane D2 (PLAN-RULES-165 B5-B7), per-file Spring4D DI rules over tests\fixtures\v164\di-ast:
    B5 di-resolve-in-loop              (hint,    ON)   DiLoop.pas
    B6 di-service-locator              (hint,    OFF)  DiLocator.pas
    B7 di-registration-error-swallowed (warning, ON)   DiSwallow.pas

  RULES: a fixture line that must report carries "// FIRE <rule>"; every other line of every fixture must stay silent
    for that rule (TRIGGER and CONTROL cases live side by side; DiRoot.pas and DiOwn.pas hold controls only).
    Each rule must fire on every FIRE line (an engine without the rule fails here: that is the positive control),
    be silent elsewhere, appear in `rules --json` with the right category / severity / default, and B6 must stay
    silent in a plain lint-all while B5 and B7 report there.
  Parameters: -Exe <engine> (default src\cli\Win64\Debug\drag-lint.exe), -WorkDir.
  Exit 0 only when every check passed.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v164-d2-$PID"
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
$Fix = (Resolve-Path "$PSScriptRoot\..\fixtures\v164\di-ast").Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
$Src = Join-Path $WorkDir 'src'
New-Item -ItemType Directory $Src | Out-Null
Copy-Item "$Fix\*" $Src
$Db = Join-Path $WorkDir 'p.sqlite'
$Cfg = Join-Path $WorkDir 'cfg.json'
[IO.File]::WriteAllText($Cfg, '{}', [Text.Encoding]::ASCII)
& { $ErrorActionPreference = 'Continue'; & $Exe index $Src --db $Db 2>&1 | ForEach-Object { "$_" } } | Out-Null

function Get-Found([string[]]$Argv) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @Argv --json 2>$null }
  $txt = ($raw | Where-Object { $_ -is [string] }) -join "`n"
  $i = $txt.IndexOf('['); if ($i -lt 0) { return @() }
  return ,@($txt.Substring($i) | ConvertFrom-Json | ForEach-Object { $_ } | Where-Object { $_.rule -ne 'library-rules-not-run' } | ForEach-Object {
    $r = if ($_.rule_id) { $_.rule_id } else { $_.rule }
    $p = if ($_.file_path) { $_.file_path } elseif ($_.path) { $_.path } else { $_.file }
    "{0}:{1} {2}" -f (Split-Path $p -Leaf), $_.start_line, $r })
}
function Get-Wanted([string]$Rule) {
  return ,@(Get-ChildItem $Src -Filter *.pas | ForEach-Object { $f = $_; $n = 0
    [IO.File]::ReadAllLines($f.FullName) | ForEach-Object { $n++; if ($_ -match "// FIRE $Rule\b") { "{0}:{1} {2}" -f $f.Name, $n, $Rule } } })
}
function Compare-Rule([string]$Rule) {
  $want = Get-Wanted $Rule
  $got  = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg, '--rule', $Rule)
  Check "$Rule has firing controls" ($want.Count -gt 0)
  foreach ($w in $want) { Check "fires $w" ($got -contains $w) }
  $extra = @($got | Where-Object { $want -notcontains $_ })
  Check "$Rule is silent elsewhere (controls included)" ($extra.Count -eq 0) ($extra -join ', ')
}
$Rules = @('di-resolve-in-loop', 'di-service-locator', 'di-registration-error-swallowed')

Write-Host 'THE RULES (B5-B7)' -ForegroundColor Cyan
foreach ($r in $Rules) { Compare-Rule $r }

Write-Host 'DEFAULTS' -ForegroundColor Cyan
$all = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg)
$leak = @($all | Where-Object { $_ -match ' di-service-locator$' })
Check 'di-service-locator is silent without --rule / --enable (the plain run did report other rules)' (($leak.Count -eq 0) -and ($all.Count -gt 0)) ("($($all.Count) findings) " + ($leak -join ', '))
foreach ($r in @('di-resolve-in-loop', 'di-registration-error-swallowed')) {
  $want = Get-Wanted $r
  $got = @($all | Where-Object { $_ -match " $r`$" })
  Check "$r reports its FIRE lines in a plain lint-all (ON by default)" (($want.Count -gt 0) -and ($got.Count -eq $want.Count)) "(want $($want.Count), got $($got.Count))"
}
$en = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg, '--enable', 'di-service-locator')
$want = Get-Wanted 'di-service-locator'
$gotEn = @($en | Where-Object { $_ -match ' di-service-locator$' })
Check '--enable di-service-locator reports exactly its FIRE lines' (($want.Count -gt 0) -and ($gotEn.Count -eq $want.Count)) "(want $($want.Count), got $($gotEn.Count))"

Write-Host 'THE CATALOG' -ForegroundColor Cyan
$cat = (& { $ErrorActionPreference = 'Continue'; & $Exe rules --json 2>$null } | Out-String) | ConvertFrom-Json | ForEach-Object { $_ }
$expect = @{ 'di-resolve-in-loop' = @('hint', $true); 'di-service-locator' = @('hint', $false); 'di-registration-error-swallowed' = @('warning', $true) }
foreach ($r in $Rules) {
  $row = @($cat.rules | Where-Object { $_.id -eq $r })
  $ok = ($row.Count -eq 1) -and ($row[0].category -eq 'dependency-injection') -and ($row[0].default_severity -eq $expect[$r][0]) -and ([bool]$row[0].default_enabled -eq $expect[$r][1])
  Check "rules lists $r in dependency-injection, $($expect[$r][0]), default enabled = $($expect[$r][1])" $ok "($($row | ConvertTo-Json -Compress))"
}
}
catch { Write-Host "FATAL: $_" -ForegroundColor Red; $script:Failed = $true }
finally { try { if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) } } catch { } }
Write-Host ("{0} checks, {1}" -f $script:Checks, $(if ($script:Failed) { 'FAILED' } else { 'all passed' }))
if ($script:Failed) { exit 1 } else { exit 0 }
