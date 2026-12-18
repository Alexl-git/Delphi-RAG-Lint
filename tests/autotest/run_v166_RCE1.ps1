# positive-control: hardcoded-crypto-key
# positive-control: raise-in-except-without-inner
# positive-control: regex-redos-literal
<#
  run_v166_RCE1.ps1 -- 1.66 lane RC-E, first unit: the coded rules hardcoded-crypto-key, raise-in-except-without-inner
  and regex-redos-literal (OFF by default in 1.66; raise-in-except-without-inner is ON by default since 1.67,
  DEFAULTS167; PLAN-RULES-166 section 6, RC-E.3, RC-E.5, RC-E.6) on
  tests\fixtures\v166\rce1. (#19 createprocess-unquoted-path was dropped: unsafe-shellexecute covers it.)

  RULES: a fixture line that must report carries "// FIRE <rule>"; every other line must stay silent. Each rule must
    fire on every FIRE line when it is named (an engine without the rule fails here -- the positive control), stay
    silent everywhere else (the good and near-miss cases), stay silent in a plain lint-all (OFF by default) -- except
    a rule ON by default ($OnNow), which must fire in a plain lint-all on exactly its FIRE lines -- and be
    listed by `rules --json` with its category, severity and default_enabled matching that.
  Parameters: -Exe <engine> (default src\cli\Win64\Debug\drag-lint.exe), -WorkDir (deleted on every exit path).
  Exit 0 only when every check passed.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v166-rce1-$PID"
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
$Fix = (Resolve-Path "$PSScriptRoot\..\fixtures\v166\rce1").Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
$Src = Join-Path $WorkDir 'src'
New-Item -ItemType Directory $Src | Out-Null
Copy-Item "$Fix\*" $Src -Recurse
$Db = Join-Path $WorkDir 'p.sqlite'
$Cfg = Join-Path $WorkDir 'cfg.json'
[IO.File]::WriteAllText($Cfg, '{}', [Text.Encoding]::ASCII)
& { $ErrorActionPreference = 'Continue'; & $Exe index $Src --db $Db 2>&1 | ForEach-Object { "$_" } } | Out-Null
$Rules = [ordered]@{
  'hardcoded-crypto-key'          = @('security', 'warning')
  'raise-in-except-without-inner' = @('bug-patterns', 'hint')
  'regex-redos-literal'           = @('security', 'warning')
}
# rules ON by default (1.67 DEFAULTS167); the others stay OFF
$OnNow = @('raise-in-except-without-inner')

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
  $mine = @($all | Where-Object { $_ -match " $Rule$" })
  if ($OnNow -contains $Rule) {
    $want = Get-Wanted $Rule
    $miss = @($want | Where-Object { $mine -notcontains $_ })
    $more = @($mine | Where-Object { $want -notcontains $_ })
    Check "$Rule fires in a plain lint-all on exactly its FIRE lines (ON by default since 1.67)" (($want.Count -gt 0) -and ($miss.Count -eq 0) -and ($more.Count -eq 0)) "(missing: $($miss -join ', '); extra: $($more -join ', '))"
  } else {
    Check "$Rule is silent in a plain lint-all (OFF by default)" ($mine.Count -eq 0) "($($mine.Count) findings)"
  }
}

Write-Host 'THE CATALOG' -ForegroundColor Cyan
$cat = (& { $ErrorActionPreference = 'Continue'; & $Exe rules --json 2>$null } | Out-String) | ConvertFrom-Json | ForEach-Object { $_ }
foreach ($r in $Rules.Keys) {
  $row = @($cat.rules | Where-Object { $_.id -eq $r })
  $wantOn = ($OnNow -contains $r)
  Check "rules lists $r as $($Rules[$r][0]) $($Rules[$r][1]), default_enabled=$($wantOn.ToString().ToLower())" (($row.Count -eq 1) -and ($row[0].category -eq $Rules[$r][0]) -and ($row[0].default_severity -eq $Rules[$r][1]) -and ([bool]$row[0].default_enabled -eq $wantOn)) "($($row | ConvertTo-Json -Compress))"
}
$gone = @($cat.rules | Where-Object { $_.id -eq 'createprocess-unquoted-path' })
Check 'createprocess-unquoted-path (#19) stays dropped: unsafe-shellexecute owns it' ($gone.Count -eq 0)

if ($script:Failed) { Write-Host ("FAIL ({0} checks)" -f $script:Checks) -ForegroundColor Red; exit 1 }
Write-Host ("PASS ({0} checks)" -f $script:Checks) -ForegroundColor Green
exit 0
} finally {
  if (($WorkDir -like "$env:TEMP\drag-lint-v166-rce1-$PID*") -and (Test-Path -LiteralPath $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
}
