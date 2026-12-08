<#
  run_v168_EXT_CLSABSTRACT.ps1 -- 'class abstract(...)' stores 'abstract' in symbols.directives the way
  'class sealed(...)' stores 'sealed' (1.68 extraction row EXT168-CLSABSTRACT; EXT165-GAPS incidental).
  Contract: C:\TEMP\claude\lanes\v168\EXT168-PREP\CONTRACT.txt row 8.

  Fixture tests\fixtures\v168\clsabstract\uAbs.pas: TAbs = class abstract(TObject), TSeal = class sealed(TObject),
  TPlain = class(TObject).
  P* = positive controls, green on 1.65 and after.  X* = the extraction contract, RED until EXT168-PARSE lands.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_v168_ext_clsabstract_$PID"
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
try {
$ErrorActionPreference = 'Continue'
$script:nPass = 0; $script:nFail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { $script:nPass++; Write-Host "[PASS] $Name" -ForegroundColor Green }
  else { $script:nFail++; Write-Host "[FAIL] $Name" -ForegroundColor Red; if ($Detail) { Write-Host "      $Detail" -ForegroundColor DarkGray } }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
$Work = Join-Path $WorkDir 'fx'
New-Item -ItemType Directory $Work -Force | Out-Null
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\v168\clsabstract\*') $Work
$Db = Join-Path $WorkDir 'fx.sqlite'
$ixLog = (& { $ErrorActionPreference = 'Continue'; & $Exe index $Work --db $Db 2>&1 | ForEach-Object { "$_" } }) -join "`n"
Check 'index built' (Test-Path $Db) $ixLog

# sql --json rows are POSITIONAL arrays: map them onto columns[].name.
function Sql([string]$Q) {
  $raw = (& { $ErrorActionPreference = 'Continue'; & $Exe sql --query $Q --db $Db --json --limit 0 2>$null }) -join "`n"
  $out = New-Object System.Collections.Generic.List[object]
  try { $j = $raw | ConvertFrom-Json | ForEach-Object { $_ } } catch { return ,@() }
  $cols = @($j.columns | ForEach-Object { $_.name })
  foreach ($r in $j.rows) { $h = @{}; for ($i = 0; $i -lt $cols.Count; $i++) { $h[$cols[$i]] = $r[$i] }; $out.Add($h) }
  return ,$out.ToArray()
}

$cls = @{}
foreach ($r in (Sql "SELECT qualified_name AS q, COALESCE(directives, '') AS dir FROM symbols WHERE kind = 'class'")) { $cls[[string]$r.q] = [string]$r.dir }
Check 'instrument: 3 class rows read back' ($cls.Count -eq 3) "got $($cls.Count)"
function Dirs([string]$Q) { if ($cls.ContainsKey($Q)) { return @($cls[$Q] -split '[\s,;]+' | Where-Object { $_ }) } return @('<no row>') }

# ---- positive controls (green today) ----
Check 'P1 TSeal directives contain sealed' ((Dirs 'uAbs.TSeal') -contains 'sealed') ("TSeal='" + ((Dirs 'uAbs.TSeal') -join ' ') + "'")
Check 'P2 TPlain has no class directive' ((Dirs 'uAbs.TPlain').Count -eq 0) ("TPlain='" + ((Dirs 'uAbs.TPlain') -join ' ') + "'")
Check 'P3 TAbs is not sealed' (-not ((Dirs 'uAbs.TAbs') -contains 'sealed')) ("TAbs='" + ((Dirs 'uAbs.TAbs') -join ' ') + "'")

# ---- contract (RED until 1.68 extraction) ----
Check 'X1 TAbs directives contain abstract' ((Dirs 'uAbs.TAbs') -contains 'abstract') ("TAbs='" + ((Dirs 'uAbs.TAbs') -join ' ') + "'")

if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
Write-Host ("v168 EXT CLSABSTRACT: {0} passed, {1} failed" -f $script:nPass, $script:nFail)
if ($script:nFail) { exit 1 }
exit 0
} catch { Write-Host "FATAL: $_" -ForegroundColor Red; exit 2 }
