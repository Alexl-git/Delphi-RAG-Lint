# positive-control: secret-literal-value
# positive-control: catch-all-not-handled
<#
  run_v165_S2a_sonar2.ps1 -- 1.65 lane S2a: the Sonar parity rules C3 secret-literal-value and C5 catch-all-not-handled
  (hint of PLAN-RULES-165 section C) on tests\fixtures\v165\sonar2.

  RULES: a fixture line that must report carries "// FIRE <rule>"; every other line must stay silent.
    SonarPos.pas holds the trigger cases, Sonar2Neg.pas the control (near-miss) cases. Each rule must fire
    on every FIRE line (an engine without the rule fails here -- the positive control), stay silent
    everywhere else, fire in a plain lint-all (secret-literal-value ON by default, catch-all-not-handled OFF by default) and be listed by `rules --json`
    as a security warning.
  Parameters: -Exe <engine> (default src\cli\Win64\Debug\drag-lint.exe), -WorkDir.
  Exit 0 only when every check passed.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v165-s2a-sonar2-$PID"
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
$Fix = (Resolve-Path "$PSScriptRoot\..\fixtures\v165\sonar2").Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
$Src = Join-Path $WorkDir 'src'
New-Item -ItemType Directory $Src | Out-Null
Copy-Item "$Fix\*" $Src
$Db = Join-Path $WorkDir 'p.sqlite'
$Cfg = Join-Path $WorkDir 'cfg.json'
[IO.File]::WriteAllText($Cfg, '{}', [Text.Encoding]::ASCII)
& { $ErrorActionPreference = 'Continue'; & $Exe index $Src --db $Db 2>&1 | ForEach-Object { "$_" } } | Out-Null
$Rules = @('secret-literal-value', 'catch-all-not-handled')

function Get-Found([string[]]$Argv) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @Argv --json 2>$null }
  $txt = ($raw | Where-Object { $_ -is [string] }) -join "`n"
  $i = $txt.IndexOf('['); if ($i -lt 0) { return @() }
  return ,@($txt.Substring($i) | ConvertFrom-Json | ForEach-Object { $_ } | Where-Object { $_.rule -notin 'library-rules-not-run', 'shared-unit-checks-withheld' } | ForEach-Object {
    $r = if ($_.rule_id) { $_.rule_id } else { $_.rule }
    $p = if ($_.file_path) { $_.file_path } elseif ($_.path) { $_.path } else { $_.file }
    "{0}:{1} {2}" -f (Split-Path $p -Leaf), $_.start_line, $r })
}
function Get-Wanted([string]$Rule) {
  return ,@(Get-ChildItem $Src -Filter *.pas | ForEach-Object { $f = $_; $n = 0
    [IO.File]::ReadAllLines($f.FullName) | ForEach-Object { $n++; if ($_ -match "// FIRE $Rule\b") { "{0}:{1} {2}" -f $f.Name, $n, $Rule } } })
}

Write-Host 'TRIGGER AND CONTROL CASES' -ForegroundColor Cyan
foreach ($Rule in $Rules) {
  $want = Get-Wanted $Rule
  $got  = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg, '--rule', $Rule)
  Check "$Rule has firing controls" ($want.Count -gt 0)
  foreach ($w in $want) { Check "fires $w" ($got -contains $w) }
  $extra = @($got | Where-Object { $want -notcontains $_ })
  Check "$Rule is silent elsewhere (Sonar2Neg control cases included)" ($extra.Count -eq 0) ($extra -join ', ')
}

Write-Host 'DEFAULT RUN' -ForegroundColor Cyan
$all = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg)
foreach ($Rule in $Rules) {
  $n = @($all | Where-Object { $_ -match " $Rule$" }).Count
  if ($Rule -eq 'secret-literal-value') { Check "$Rule fires in a plain lint-all (ON by default)" ($n -ge 1) } else { Check "$Rule is silent in a plain lint-all (OFF by default)" ($n -eq 0) }
}

Write-Host 'THE CATALOG' -ForegroundColor Cyan
$cat = (& { $ErrorActionPreference = 'Continue'; & $Exe rules --json 2>$null } | Out-String) | ConvertFrom-Json | ForEach-Object { $_ }
foreach ($r in $Rules) {
  $row = @($cat.rules | Where-Object { $_.id -eq $r })
  $cat2 = if ($r -eq 'secret-literal-value') { 'security' } else { 'bug-patterns' }
  $on = ($r -eq 'secret-literal-value')
  Check "rules lists $r as a $cat2 warning, default enabled = $on" (($row.Count -eq 1) -and ($row[0].category -eq $cat2) -and ($row[0].default_severity -eq 'warning') -and ([bool]$row[0].default_enabled -eq $on)) "($($row | ConvertTo-Json -Compress))"
}

if ($script:Failed) { Write-Host ("FAIL ({0} checks)" -f $script:Checks) -ForegroundColor Red; exit 1 }
Write-Host ("PASS ({0} checks)" -f $script:Checks) -ForegroundColor Green
exit 0
} finally {
  if (($WorkDir -like "$env:TEMP\drag-lint-v165-s2a-sonar2-$PID*") -and (Test-Path -LiteralPath $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
}
