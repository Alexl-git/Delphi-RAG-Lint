<#
  run_v156_OOB1.ps1 -- 1.56 lane OOB-1: field-could-be-local (G-23) and repeated-string-literal (G-25) on
  tests\fixtures\v156\OOB1. A fixture line that must report carries "// FIRE <rule>"; every other line must
  stay silent, so each rule has firing and silent controls in one run. repeated-string-literal is OFF by default;
  field-could-be-local is ON by default since 1.67 (DEFAULTS167): the run also checks that a lint-all without --rule
  reports field-could-be-local on exactly the FIRE lines and repeated-string-literal not at all.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v156-oob1-$PID"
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
$Fix = (Resolve-Path "$PSScriptRoot\..\fixtures\v156\OOB1").Path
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
  Check "$Rule is silent elsewhere" ($extra.Count -eq 0) ($extra -join ', ')
}

# positive-control: field-could-be-local
# positive-control: repeated-string-literal
Write-Host 'THE TWO RULES' -ForegroundColor Cyan
foreach ($r in 'field-could-be-local', 'repeated-string-literal') { Compare-Rule $r }

Write-Host 'DEFAULTS' -ForegroundColor Cyan
$all = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg)
# field-could-be-local: OFF until 1.66, ON by default since 1.67 (DEFAULTS167) -- same lines as the --rule run
$wantFcl = Get-Wanted 'field-could-be-local'
$gotFcl = @($all | Where-Object { $_ -match 'field-could-be-local' })
$missFcl = @($wantFcl | Where-Object { $gotFcl -notcontains $_ })
$extraFcl = @($gotFcl | Where-Object { $wantFcl -notcontains $_ })
Check 'field-could-be-local fires without --rule on exactly its FIRE lines (ON by default since 1.67)' (($wantFcl.Count -gt 0) -and ($missFcl.Count -eq 0) -and ($extraFcl.Count -eq 0)) ("missed: $($missFcl -join ', ') extra: $($extraFcl -join ', ')")
$leak = @($all | Where-Object { $_ -match 'repeated-string-literal' })
Check 'repeated-string-literal does not fire without --rule (OFF by default)' ($leak.Count -eq 0) ($leak -join ', ')

Write-Host 'THE CATALOG' -ForegroundColor Cyan
$rulesTxt = (& { $ErrorActionPreference = 'Continue'; & $Exe rules --json 2>$null } | Where-Object { $_ -is [string] }) -join "`n"
foreach ($r in 'field-could-be-local', 'repeated-string-literal') {
  Check "rules lists $r" ($rulesTxt -match [regex]::Escape("`"$r`""))
}

if ($script:Failed) { Write-Host ("FAIL ({0} checks)" -f $script:Checks) -ForegroundColor Red; exit 1 }
Write-Host ("PASS ({0} checks)" -f $script:Checks) -ForegroundColor Green
exit 0
} finally {
  if (($WorkDir -like "$env:TEMP\drag-lint-v156-oob1-$PID*") -and (Test-Path -LiteralPath $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
}
