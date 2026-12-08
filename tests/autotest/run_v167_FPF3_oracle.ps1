# positive-control: prefer-case
# positive-control: inherited-order
<#
  run_v167_FPF3_oracle.ps1 -- 1.67 lane FP-F3: the two F3 false-positive fixes that need the INDEX, on
  tests\fixtures\v167\fpf3\oracle (both rules OFF by default, so every run passes --rule).

    prefer-case       a chain over a string-typed field / record member / string[1] alias, compared with string
                      constants of another unit, stays silent (lint-all's type oracle types them); an ordinal chain
                      (plain or record member) still reports
    inherited-order   a destructor of a class whose TThread ancestry leaves the unit stays silent (the ancestry
                      store proves it); a plain class with the same shape still reports

  The per-file halves (no index) are tests\lint\v167-fpf3-*.pas, run by tests\lint\run_lint_tests.ps1 and its
  DLTester twin (area lint).
  RULES: the fixture folder is indexed into a private DB. A line that must report carries "// FIRE <rule>"; every
  other line must stay silent for that rule.
  Parameters: -Exe <engine> (default src\cli\Win64\Debug\drag-lint.exe), -WorkDir.
  Exit 0 only when every check passed.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v167-fpf3-$PID"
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
$Fix = (Resolve-Path "$PSScriptRoot\..\fixtures\v167\fpf3\oracle").Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
New-Item -ItemType Directory $WorkDir | Out-Null
$Cfg = Join-Path $WorkDir 'cfg.json'
[IO.File]::WriteAllText($Cfg, '{}', [Text.Encoding]::ASCII)
$Rules = @(
  @{ Id = 'prefer-case';     Min = 2 },
  @{ Id = 'inherited-order'; Min = 1 })

function Get-Found([string[]]$Argv) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @Argv --json 2>$null }
  $txt = ($raw | Where-Object { $_ -is [string] }) -join "`n"
  $i = $txt.IndexOf('['); if ($i -lt 0) { return @() }
  return ,@($txt.Substring($i) | ConvertFrom-Json | ForEach-Object { $_ } | ForEach-Object {
    "{0}:{1} {2}" -f (Split-Path $_.file_path -Leaf), $_.start_line, $_.rule })
}
function Get-Wanted([string]$Src, [string]$R) {
  return ,@(Get-ChildItem $Src -Include *.pas -Recurse | ForEach-Object { $f = $_; $n = 0
    [IO.File]::ReadAllLines($f.FullName) | ForEach-Object { $n++; if ($_ -match "// FIRE $R\b") { "{0}:{1} {2}" -f $f.Name, $n, $R } } })
}

$Src = Join-Path $WorkDir 'src'
New-Item -ItemType Directory $Src | Out-Null
Copy-Item "$Fix\*" $Src
$Db = Join-Path $WorkDir 'oracle.sqlite'
& { $ErrorActionPreference = 'Continue'; & $Exe index $Src --db $Db 2>&1 | ForEach-Object { "$_" } } | Out-Null
Check 'fixture indexed' (Test-Path $Db)
foreach ($R in $Rules) {
  $id = $R.Id
  $want = Get-Wanted $Src $id
  $got  = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg, '--rule', $id)
  foreach ($w in $want) { Check "fires $w" ($got -contains $w) }
  $extra = @($got | Where-Object { ($_ -match " $id$") -and ($want -notcontains $_) })
  Check "$id silent elsewhere ($($want.Count) FIRE line(s))" ($extra.Count -eq 0) ($extra -join ', ')
  Check "$id has firing controls (positive control)" ($want.Count -ge $R.Min) "($($want.Count), need $($R.Min))"
}

if ($script:Failed) { Write-Host ("FAIL ({0} checks)" -f $script:Checks) -ForegroundColor Red; exit 1 }
Write-Host ("PASS ({0} checks)" -f $script:Checks) -ForegroundColor Green
exit 0
} finally {
  if (($WorkDir -like "$env:TEMP\drag-lint-v167-fpf3-$PID*") -and (Test-Path -LiteralPath $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
}