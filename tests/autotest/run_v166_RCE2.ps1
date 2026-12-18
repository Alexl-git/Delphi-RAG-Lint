# positive-control: double-checked-locking
# positive-control: stream-position-not-reset
# positive-control: task-captures-modified-local
# positive-control: oncalcfields-sets-datafield
# positive-control: onchange-assigns-own-control
<#
  run_v166_RCE2.ps1 -- 1.66 lane RC-E, second unit: the coded rules double-checked-locking, stream-position-not-reset,
  task-captures-modified-local, oncalcfields-sets-datafield and onchange-assigns-own-control (all OFF by default;
  PLAN-RULES-166 section 6, RC-E.2, RC-E.7 .. RC-E.10) on tests\fixtures\v166\rce2 (the two form rules read the .dfm beside the unit).

  RULES: a fixture line that must report carries "// FIRE <rule>"; every other line must stay silent. Each rule must
    fire on every FIRE line when it is named (an engine without the rule fails here -- the positive control), stay
    silent everywhere else (the good and near-miss cases), stay silent in a plain lint-all (OFF by default), and be
    listed by `rules --json` with its category, severity and default_enabled=false.
  Parameters: -Exe <engine> (default src\cli\Win64\Debug\drag-lint.exe), -WorkDir (deleted on every exit path).
  Exit 0 only when every check passed.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v166-rce2-$PID"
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
$Fix = (Resolve-Path "$PSScriptRoot\..\fixtures\v166\rce2").Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
$Src = Join-Path $WorkDir 'src'
New-Item -ItemType Directory $Src | Out-Null
Copy-Item "$Fix\*" $Src -Recurse
$Db = Join-Path $WorkDir 'p.sqlite'
$Cfg = Join-Path $WorkDir 'cfg.json'
[IO.File]::WriteAllText($Cfg, '{}', [Text.Encoding]::ASCII)
& { $ErrorActionPreference = 'Continue'; & $Exe index $Src --db $Db 2>&1 | ForEach-Object { "$_" } } | Out-Null
$Rules = [ordered]@{
  'double-checked-locking'        = @('bug-patterns', 'warning')
  'stream-position-not-reset'     = @('bug-patterns', 'warning')
  'task-captures-modified-local'  = @('bug-patterns', 'warning')
  'oncalcfields-sets-datafield'   = @('firedac', 'warning')
  'onchange-assigns-own-control'  = @('bug-patterns', 'warning')
}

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
  return ,@(Get-ChildItem $Src -Filter *.pas -Recurse | ForEach-Object { $f = $_; $n = 0
    [IO.File]::ReadAllLines($f.FullName) | ForEach-Object { $n++; if ($_ -match "// FIRE $Rule\b") { "{0}:{1} {2}" -f $f.Name, $n, $Rule } } })
}

Write-Host 'TRIGGER AND CONTROL CASES' -ForegroundColor Cyan
foreach ($Rule in $Rules.Keys) {
  $want = Get-Wanted $Rule
  $got  = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg, '--rule', $Rule, '--enable', $Rule)
  Check "$Rule has firing controls" ($want.Count -gt 0)
  foreach ($w in $want) { Check "fires $w" ($got -contains $w) }
  $extra = @($got | Where-Object { $want -notcontains $_ })
  Check "$Rule is silent elsewhere (the near-miss and good control cases included)" ($extra.Count -eq 0) ($extra -join ', ')
}

Write-Host 'DEFAULT RUN' -ForegroundColor Cyan
$all = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg)
foreach ($Rule in $Rules.Keys) {
  $n = @($all | Where-Object { $_ -match " $Rule$" }).Count
  Check "$Rule is silent in a plain lint-all (OFF by default)" ($n -eq 0) "($n findings)"
}

Write-Host 'THE CATALOG' -ForegroundColor Cyan
$cat = (& { $ErrorActionPreference = 'Continue'; & $Exe rules --json 2>$null } | Out-String) | ConvertFrom-Json | ForEach-Object { $_ }
foreach ($r in $Rules.Keys) {
  $row = @($cat.rules | Where-Object { $_.id -eq $r })
  Check "rules lists $r as $($Rules[$r][0]) $($Rules[$r][1]), default_enabled=false" (($row.Count -eq 1) -and ($row[0].category -eq $Rules[$r][0]) -and ($row[0].default_severity -eq $Rules[$r][1]) -and (-not [bool]$row[0].default_enabled)) "($($row | ConvertTo-Json -Compress))"
}
if ($script:Failed) { Write-Host ("FAIL ({0} checks)" -f $script:Checks) -ForegroundColor Red; exit 1 }
Write-Host ("PASS ({0} checks)" -f $script:Checks) -ForegroundColor Green
exit 0
} finally {
  if (($WorkDir -like "$env:TEMP\drag-lint-v166-rce2-$PID*") -and (Test-Path -LiteralPath $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
}
