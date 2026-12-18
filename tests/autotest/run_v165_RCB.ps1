# positive-control: thread-configured-after-start
# positive-control: thread-start-in-constructor
# positive-control: waitfor-synchronize-deadlock
<#
  run_v165_RCB.ps1 -- 1.65 lane RC-B: the coded thread rules thread-configured-after-start (ON),
  thread-start-in-constructor (ON) and waitfor-synchronize-deadlock (OFF, lint-all only; PLAN-RULES-166 section 3,
  RC-B.1 .. RC-B.3) on tests\fixtures\v165\rcb (two programs: Thr.dpr and Deadlock\DlApp.dpr).

  RULES: a fixture line that must report carries "// FIRE <rule>"; every other line must stay silent. Each rule must
    fire on every FIRE line when it is named (an engine without the rule fails here -- the positive control), stay
    silent everywhere else, follow its default in a plain lint-all (ON rules fire, the OFF rule does not), stay
    silent against an index that does not know the units (ancestry unknown), and be listed by `rules --json` as a
    bug-patterns warning with its default.
  Parameters: -Exe <engine> (default src\cli\Win64\Debug\drag-lint.exe), -WorkDir.
  Exit 0 only when every check passed.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v165-rcb-$PID"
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
$Fix = (Resolve-Path "$PSScriptRoot\..\fixtures\v165\rcb").Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
$Src = Join-Path $WorkDir 'src'
$Empty = Join-Path $WorkDir 'empty'
New-Item -ItemType Directory $Src, $Empty | Out-Null
Copy-Item "$Fix\*" $Src -Recurse
$Db = Join-Path $WorkDir 'p.sqlite'
$EmptyDb = Join-Path $WorkDir 'e.sqlite'
$Cfg = Join-Path $WorkDir 'cfg.json'
[IO.File]::WriteAllText($Cfg, '{}', [Text.Encoding]::ASCII)
& { $ErrorActionPreference = 'Continue'; & $Exe index $Src --db $Db 2>&1 | ForEach-Object { "$_" } } | Out-Null
& { $ErrorActionPreference = 'Continue'; & $Exe index $Empty --db $EmptyDb 2>&1 | ForEach-Object { "$_" } } | Out-Null
$Rules = [ordered]@{ 'thread-configured-after-start' = $true; 'thread-start-in-constructor' = $true; 'waitfor-synchronize-deadlock' = $false }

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
  if ($Rules[$Rule]) { Check "$Rule fires in a plain lint-all (ON by default)" ($n -ge 1) }
  else { Check "$Rule is silent in a plain lint-all (OFF by default)" ($n -eq 0) "($n findings)" }
}

Write-Host 'NO ANCESTRY, NO FINDING' -ForegroundColor Cyan
foreach ($Rule in @('thread-configured-after-start', 'thread-start-in-constructor')) {
  $got = @()
  foreach ($u in @('ThrCfg.pas', 'ThrCtor.pas')) {
    $got += Get-Found @('lint', (Join-Path $Src $u), '--db', $EmptyDb, '--config', $Cfg, '--rule', $Rule, '--enable', $Rule)
  }
  Check "$Rule is silent when the index does not know the classes" (@($got | Where-Object { $_ -match " $Rule$" }).Count -eq 0) ($got -join ', ')
}

Write-Host 'THE CATALOG' -ForegroundColor Cyan
$cat = (& { $ErrorActionPreference = 'Continue'; & $Exe rules --json 2>$null } | Out-String) | ConvertFrom-Json | ForEach-Object { $_ }
foreach ($r in $Rules.Keys) {
  $want = $Rules[$r]
  $row = @($cat.rules | Where-Object { $_.id -eq $r })
  Check "rules lists $r as a bug-patterns warning, default_enabled=$want" (($row.Count -eq 1) -and ($row[0].category -eq 'bug-patterns') -and ($row[0].default_severity -eq 'warning') -and ([bool]$row[0].default_enabled -eq $want)) "($($row | ConvertTo-Json -Compress))"
}

if ($script:Failed) { Write-Host ("FAIL ({0} checks)" -f $script:Checks) -ForegroundColor Red; exit 1 }
Write-Host ("PASS ({0} checks)" -f $script:Checks) -ForegroundColor Green
exit 0
} finally {
  if (($WorkDir -like "$env:TEMP\drag-lint-v165-rcb-$PID*") -and (Test-Path -LiteralPath $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
}