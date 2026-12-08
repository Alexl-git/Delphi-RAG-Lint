<#
  run_v168_EXT_OVLOCAL.ps1 -- two overloads of one method that each declare a local type of the same name: member
  accesses on a local of that type bind to the field of THEIR overload's type (1.68 extraction row EXT168-OVLOCAL =
  R5 row X-R5-2, MStreams.TABZMemoryStream.Read.TWordBytes). Contract: C:\TEMP\claude\lanes\v168\EXT168-PREP\CONTRACT.txt row 6.

  Fixture tests\fixtures\v168\ovlocal\OvLoc.pas:
    Read #1 (decl line 8):  local TWordBytes (fields W line 19, B line 20); t.W line 25, t.B line 26
    Read #2 (decl line 9):  local TWordBytes (fields W line 33, B line 34); t.W line 39, t.B line 40
    Peek (not overloaded):  local TPair (Lo line 46, Hi line 47); p.Lo line 52, p.Hi line 53 -- positive control
  P* = positive controls, green on 1.65 and after.  X* = the extraction contract, RED until EXT168-RES lands.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_v168_ext_ovlocal_$PID"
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
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\v168\ovlocal\*') $Work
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

$acc = Sql ("SELECT r.name_text AS name, r.start_line AS line, COALESCE(s.qualified_name, '') AS sym, COALESCE(s.start_line, 0) AS sline " +
            "FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.kind = 'member-access'")
Check 'instrument: member-access refs read back (6)' ($acc.Count -eq 6) "got $($acc.Count)"
function Acc([string]$Name, [int]$Line) { $m = @($acc | Where-Object { $_.name -eq $Name -and [int]$_.line -eq $Line }); if ($m.Count -eq 1) { return $m[0] } return $null }
function Show($R) { if ($null -eq $R) { return '<no such ref>' } "sym='$($R.sym)' decl line=$($R.sline)" }
function Want([string]$N, [string]$Name, [int]$Line, [string]$Q, [int]$DeclLine) {
  $r = Acc $Name $Line
  Check $N (($null -ne $r) -and $r.sym -eq $Q -and [int]$r.sline -eq $DeclLine) ((Show $r) + " expected '$Q' decl line $DeclLine")
}

# ---- positive controls (green today) ----
Want 'P1 non-overloaded Peek: p.Lo bound to its local TPair.Lo' 'Lo' 52 'OvLoc.TStrm.Peek.TPair.Lo' 46
Want 'P2 non-overloaded Peek: p.Hi bound to its local TPair.Hi' 'Hi' 53 'OvLoc.TStrm.Peek.TPair.Hi' 47
$lt = Sql ("SELECT t.parent_id AS pid, p.start_line AS pline FROM symbols t JOIN symbols p ON p.id = t.parent_id " +
           "WHERE t.qualified_name = 'OvLoc.TStrm.Read.TWordBytes'")
Check 'P3 the two local TWordBytes types hang under DIFFERENT overloads (decl lines 8 and 9)' (($lt.Count -eq 2) -and ((@($lt | ForEach-Object { [int]$_.pline }) | Sort-Object) -join ',') -eq '8,9') ("got " + (($lt | ForEach-Object { "parent decl line $($_.pline)" }) -join ', '))

# ---- contract (RED until 1.68 extraction) ----
Want 'X1 Read #1 t.W -> its own TWordBytes.W (line 19)' 'W' 25 'OvLoc.TStrm.Read.TWordBytes.W' 19
Want 'X2 Read #1 t.B -> its own TWordBytes.B (line 20)' 'B' 26 'OvLoc.TStrm.Read.TWordBytes.B' 20
Want 'X3 Read #2 t.W -> its own TWordBytes.W (line 33)' 'W' 39 'OvLoc.TStrm.Read.TWordBytes.W' 33
Want 'X4 Read #2 t.B -> its own TWordBytes.B (line 34)' 'B' 40 'OvLoc.TStrm.Read.TWordBytes.B' 34

if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
Write-Host ("v168 EXT OVLOCAL: {0} passed, {1} failed" -f $script:nPass, $script:nFail)
if ($script:nFail) { exit 1 }
exit 0
} catch { Write-Host "FATAL: $_" -ForegroundColor Red; exit 2 }
