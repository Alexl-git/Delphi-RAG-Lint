# positive-control: division-by-zero-flow
<#
  run_v165_S2b_divzflow.ps1 -- 1.65 lane S2b: rule C4 division-by-zero-flow (PLAN-RULES-165 section C) on
  tests\fixtures\v165\divzflow.

  RULES: a fixture line that must report carries "// FIRE division-by-zero-flow"; every other line must stay
    silent. DivZeroPos.pas holds the trigger cases (a literal 0 reaching the divisor through a local on at least
    one path: straight line, if/else, inline var, zero-trip for loop, mod, parenthesised divisor) -- an engine
    without the rule fails here (the positive control). DivZeroNeg.pas holds the near misses (guarded divisor,
    early-exit guard, short-circuit guard, reassigned before use, reassigned on every path, a loop that always
    runs, a while guard, Inc / out argument, parameter divisor, non-zero literal, zero in another variable).
    The rule must be silent in a plain lint-all (OFF by default) and be listed by `rules --json` as a
    bug-patterns warning, default disabled.
  Parameters: -Exe <engine> (default src\cli\Win64\Debug\drag-lint.exe), -WorkDir.
  Exit 0 only when every check passed.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v165-s2b-divzflow-$PID"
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
$Fix = (Resolve-Path "$PSScriptRoot\..\fixtures\v165\divzflow").Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
$Src = Join-Path $WorkDir 'src'
New-Item -ItemType Directory $Src | Out-Null
Copy-Item "$Fix\*" $Src
$Db = Join-Path $WorkDir 'p.sqlite'
$Cfg = Join-Path $WorkDir 'cfg.json'
[IO.File]::WriteAllText($Cfg, '{}', [Text.Encoding]::ASCII)
& { $ErrorActionPreference = 'Continue'; & $Exe index $Src --db $Db 2>&1 | ForEach-Object { "$_" } } | Out-Null
$Rule = 'division-by-zero-flow'

function Get-Found([string[]]$Argv) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @Argv --json 2>$null }
  $txt = ($raw | Where-Object { $_ -is [string] }) -join "`n"
  $i = $txt.IndexOf('['); if ($i -lt 0) { return @() }
  return ,@($txt.Substring($i) | ConvertFrom-Json | ForEach-Object { $_ } | Where-Object { $_.rule -notin 'library-rules-not-run', 'shared-unit-checks-withheld' } | ForEach-Object {
    $r = if ($_.rule_id) { $_.rule_id } else { $_.rule }
    $p = if ($_.file_path) { $_.file_path } elseif ($_.path) { $_.path } else { $_.file }
    "{0}:{1} {2}" -f (Split-Path $p -Leaf), $_.start_line, $r } | Where-Object { $_ -match " $Rule$" })
}
function Get-Wanted {
  return ,@(Get-ChildItem $Src -Filter *.pas | ForEach-Object { $f = $_; $n = 0
    [IO.File]::ReadAllLines($f.FullName) | ForEach-Object { $n++; if ($_ -match "// FIRE $Rule\b") { "{0}:{1} {2}" -f $f.Name, $n, $Rule } } })
}

Write-Host 'TRIGGER AND CONTROL CASES' -ForegroundColor Cyan
$want = Get-Wanted
$got  = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg, '--rule', $Rule)
Check "$Rule has firing controls" ($want.Count -ge 6)
foreach ($w in $want) { Check "fires $w" ($got -contains $w) }
$extra = @($got | Where-Object { $want -notcontains $_ })
Check "$Rule is silent elsewhere (DivZeroNeg control cases included)" ($extra.Count -eq 0) ($extra -join ', ')
$negHits = @($got | Where-Object { $_ -like 'DivZeroNeg.pas:*' })
Check "$Rule is silent on every DivZeroNeg control" ($negHits.Count -eq 0) ($negHits -join ', ')

Write-Host 'PER-FILE LINT' -ForegroundColor Cyan
$one = Get-Found @('lint', (Join-Path $Src 'DivZeroPos.pas'), '--db', $Db, '--config', $Cfg, '--rule', $Rule)
Check "lint <file> --rule $Rule reports the same $($want.Count) lines" ($one.Count -eq $want.Count) "($($one.Count): $($one -join ', '))"

Write-Host 'DEFAULT RUN' -ForegroundColor Cyan
$all = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg)
Check "$Rule is silent in a plain lint-all (OFF by default)" ($all.Count -eq 0) ($all -join ', ')

Write-Host 'THE CATALOG' -ForegroundColor Cyan
$cat = (& { $ErrorActionPreference = 'Continue'; & $Exe rules --json 2>$null } | Out-String) | ConvertFrom-Json | ForEach-Object { $_ }
$row = @($cat.rules | Where-Object { $_.id -eq $Rule })
Check "rules lists $Rule as a bug-patterns warning, default enabled = False" (($row.Count -eq 1) -and ($row[0].category -eq 'bug-patterns') -and ($row[0].default_severity -eq 'warning') -and (-not [bool]$row[0].default_enabled)) "($($row | ConvertTo-Json -Compress))"

if ($script:Failed) { Write-Host ("FAIL ({0} checks)" -f $script:Checks) -ForegroundColor Red; exit 1 }
Write-Host ("PASS ({0} checks)" -f $script:Checks) -ForegroundColor Green
exit 0
} finally {
  if (($WorkDir -like "$env:TEMP\drag-lint-v165-s2b-divzflow-$PID*") -and (Test-Path -LiteralPath $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
}
