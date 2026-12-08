<#
  run_v168_EXT_GH28DPK.ps1 -- a .dpk 'contains' clause produces unit_uses rows with section 'package'
  (GitHub #28 second half; 1.68 extraction row EXT168-GH28DPK; spec C:\TEMP\claude\lanes\v166\GH166-B\SPEC-1.68-GH28.md).
  Contract: C:\TEMP\claude\lanes\v168\EXT168-PREP\CONTRACT.txt row 4.

  Fixture tests\fixtures\v168\gh28dpk\: P.dpr (uses A, B), Pk.dpk (requires rtl; contains A, B), A.pas, B.pas.
  P* = positive controls, green on 1.65 and after.  X* = the extraction contract, RED until EXT168-PARSE lands.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_v168_ext_gh28dpk_$PID"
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
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\v168\gh28dpk\*') $Work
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

$uu = Sql ("SELECT f.path AS src, u.unit_name AS unit, u.section AS section, COALESCE(tf.path, '') AS target " +
           "FROM unit_uses u JOIN files f ON f.id = u.file_id LEFT JOIN files tf ON tf.id = u.target_file_id")
Check 'instrument: unit_uses read back (>= 2 rows)' ($uu.Count -ge 2) "got $($uu.Count)"
function Rows([string]$Leaf) { return @($uu | Where-Object { [IO.Path]::GetFileName([string]$_.src) -eq $Leaf }) }
function Show($Set) { if (-not $Set.Count) { return '<no rows>' } ($Set | ForEach-Object { "$($_.unit)/$($_.section)->$([IO.Path]::GetFileName([string]$_.target))" }) -join ', ' }
$dpr = Rows 'P.dpr'
$dpk = Rows 'Pk.dpk'

# ---- positive controls (green today) ----
foreach ($u in 'A', 'B') {
  $r = @($dpr | Where-Object { $_.unit -eq $u -and $_.section -eq 'program' -and [IO.Path]::GetFileName([string]$_.target) -eq "$u.pas" })
  Check "P1 P.dpr uses $u (section program, target $u.pas)" ($r.Count -eq 1) (Show $dpr)
}
$pk = Sql "SELECT qualified_name AS q FROM symbols WHERE kind = 'package'"
Check 'P2 package symbol Pk exists' (@($pk | Where-Object { $_.q -eq 'Pk' }).Count -eq 1)
Check 'P3 requires rtl produces no unit_uses row' (@($uu | Where-Object { $_.unit -eq 'rtl' }).Count -eq 0) (Show $uu)

# ---- contract (RED until 1.68 extraction) ----
foreach ($u in 'A', 'B') {
  $r = @($dpk | Where-Object { $_.unit -eq $u -and $_.section -eq 'package' -and [IO.Path]::GetFileName([string]$_.target) -eq "$u.pas" })
  Check "X$(if ($u -eq 'A') { 1 } else { 2 }) Pk.dpk contains $u -> unit_uses section package, target $u.pas" ($r.Count -eq 1) (Show $dpk)
}
Check 'X3 Pk.dpk has exactly 2 unit_uses rows' ($dpk.Count -eq 2) (Show $dpk)

if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
Write-Host ("v168 EXT GH28DPK: {0} passed, {1} failed" -f $script:nPass, $script:nFail)
if ($script:nFail) { exit 1 }
exit 0
} catch { Write-Host "FATAL: $_" -ForegroundColor Red; exit 2 }
