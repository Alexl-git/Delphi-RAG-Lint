# positive-control: assign-override-unsafe-cast
<#
  run_v165_RCC.ps1 -- 1.65 lane RC-C: the coded rule assign-override-unsafe-cast (ON by
  default; PLAN-RULES-166 section 4, RC-C.1) on tests\fixtures\v165\rcc. screen-cursor-not-restored (RC-C.5) was never coded
  (no rule in rules --json, no fixture, 1.67 L2D check); add it to $Rules together with its FIRE fixture lines when it is.

  RULES: a fixture line that must report carries "// FIRE <rule>" (a FIRE on a method header line is the (b) form); every
    other line must stay silent. Each rule must fire on every FIRE line (an engine without the rule fails here -- the
    positive control), stay silent everywhere else, fire in a plain lint-all (ON by default) and be listed by `rules --json`
    as a bug-patterns warning with default_enabled=true.
  Parameters: -Exe <engine> (default src\cli\Win64\Debug\drag-lint.exe), -WorkDir.
  Exit 0 only when every check passed.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v165-rcc-$PID"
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
$Fix = (Resolve-Path "$PSScriptRoot\..\fixtures\v165\rcc").Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
$Src = Join-Path $WorkDir 'src'
New-Item -ItemType Directory $Src | Out-Null
Copy-Item "$Fix\*" $Src
$Db = Join-Path $WorkDir 'p.sqlite'
$Cfg = Join-Path $WorkDir 'cfg.json'
[IO.File]::WriteAllText($Cfg, '{}', [Text.Encoding]::ASCII)
& { $ErrorActionPreference = 'Continue'; & $Exe index $Src --db $Db 2>&1 | ForEach-Object { "$_" } } | Out-Null
$Rules = @('assign-override-unsafe-cast')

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

Write-Host 'TRIGGER AND CONTROL CASES' -ForegroundColor Cyan
foreach ($Rule in $Rules) {
  $want = Get-Wanted $Rule
  $got  = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg, '--rule', $Rule)
  Check "$Rule has firing controls" ($want.Count -gt 0)
  foreach ($w in $want) { Check "fires $w" ($got -contains $w) }
  $extra = @($got | Where-Object { $want -notcontains $_ })
  Check "$Rule is silent elsewhere (the near-miss and good control cases included)" ($extra.Count -eq 0) ($extra -join ', ')
}

Write-Host 'DEFAULT RUN' -ForegroundColor Cyan
$all = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg)
foreach ($Rule in $Rules) { Check "$Rule fires in a plain lint-all (ON by default)" (@($all | Where-Object { $_ -match " $Rule$" }).Count -ge 1) }

Write-Host 'THE CATALOG' -ForegroundColor Cyan
$cat = (& { $ErrorActionPreference = 'Continue'; & $Exe rules --json 2>$null } | Out-String) | ConvertFrom-Json | ForEach-Object { $_ }
foreach ($r in $Rules) {
  $want = $true
  $row = @($cat.rules | Where-Object { $_.id -eq $r })
  Check "rules lists $r as a bug-patterns warning, default_enabled=$want" (($row.Count -eq 1) -and ($row[0].category -eq 'bug-patterns') -and ($row[0].default_severity -eq 'warning') -and ([bool]$row[0].default_enabled -eq $want)) "($($row | ConvertTo-Json -Compress))"
}

if ($script:Failed) { Write-Host ("FAIL ({0} checks)" -f $script:Checks) -ForegroundColor Red; exit 1 }
Write-Host ("PASS ({0} checks)" -f $script:Checks) -ForegroundColor Green
exit 0
} finally {
  if (($WorkDir -like "$env:TEMP\drag-lint-v165-rcc-$PID*") -and (Test-Path -LiteralPath $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
}
