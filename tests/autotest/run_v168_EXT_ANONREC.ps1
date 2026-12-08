<#
  run_v168_EXT_ANONREC.ps1 -- fields of an ANONYMOUS record type declared on a global variable belong to that
  variable (qualified name uAnon.GVar.GI, parent = GVar) and a member access GVar.GI binds to the field
  (1.68 extraction row EXT168-ANONREC; EXT165-GAPS incidental, gaps log 2026-12-02T16:30:10).
  Contract: C:\TEMP\claude\lanes\v168\EXT168-PREP\CONTRACT.txt row 7.

  Fixture tests\fixtures\v168\anonrec\uAnon.pas (+ uAnonFld.pas, the class-field twin, EXT168-PARSE):
    var GVar: record case Integer of 0: (GI: Integer); 1: (GS: Single); end;   (lines 11-15)
    GVar.GI := 1;  (line 24)      GNamed.NI := 2; (line 25, named record type -- positive control)
  P* = positive controls, green on 1.65 and after.  X* = the extraction contract, RED until EXT168-PARSE lands.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_v168_ext_anonrec_$PID"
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
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\v168\anonrec\*') $Work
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

$syms = Sql ("SELECT s.kind AS kind, s.name AS name, s.qualified_name AS q, s.start_line AS line, COALESCE(p.qualified_name, '') AS parent " +
             "FROM symbols s LEFT JOIN symbols p ON p.id = s.parent_id")
Check 'instrument: symbols read back (>= 7)' ($syms.Count -ge 7) "got $($syms.Count)"
function Fld([string]$Name) { $m = @($syms | Where-Object { $_.kind -eq 'field' -and $_.name -eq $Name }); if ($m.Count -eq 1) { return $m[0] } return $null }
function ShowS($S) { if ($null -eq $S) { return '<no single field row>' } "q='$($S.q)' parent='$($S.parent)' line=$($S.line)" }
$acc = Sql ("SELECT r.name_text AS name, r.start_line AS line, COALESCE(s.qualified_name, '') AS sym " +
            "FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.kind = 'member-access'")
function Acc([string]$Name, [int]$Line) { $m = @($acc | Where-Object { $_.name -eq $Name -and [int]$_.line -eq $Line }); if ($m.Count -eq 1) { return $m[0] } return $null }

# ---- positive controls (green today) ----
$ni = Fld 'NI'
Check 'P1 named record field: uAnon.TNamed.NI, parent uAnon.TNamed' (($null -ne $ni) -and $ni.q -eq 'uAnon.TNamed.NI' -and $ni.parent -eq 'uAnon.TNamed') (ShowS $ni)
$a2 = Acc 'NI' 25
Check 'P2 GNamed.NI member access bound to uAnon.TNamed.NI' (($null -ne $a2) -and $a2.sym -eq 'uAnon.TNamed.NI') ("sym='$(if ($a2) { $a2.sym })'")
Check 'P3 GVar itself is a unit var uAnon.GVar' (@($syms | Where-Object { $_.q -eq 'uAnon.GVar' -and $_.kind -eq 'var' }).Count -eq 1)

# ---- contract (RED until 1.68 extraction) ----
$gi = Fld 'GI'
$gs = Fld 'GS'
Check 'X1 anonymous-record field GI: qualified uAnon.GVar.GI, parent uAnon.GVar' (($null -ne $gi) -and $gi.q -eq 'uAnon.GVar.GI' -and $gi.parent -eq 'uAnon.GVar') (ShowS $gi)
Check 'X2 anonymous-record field GS: qualified uAnon.GVar.GS, parent uAnon.GVar' (($null -ne $gs) -and $gs.q -eq 'uAnon.GVar.GS' -and $gs.parent -eq 'uAnon.GVar') (ShowS $gs)
Check 'X3 no unit-level orphan field uAnon.GI / uAnon.GS' (@($syms | Where-Object { $_.q -eq 'uAnon.GI' -or $_.q -eq 'uAnon.GS' }).Count -eq 0) ((@($syms | Where-Object { $_.q -match '^uAnon\.G[IS]$' }) | ForEach-Object { $_.q }) -join ',')
$a1 = Acc 'GI' 24
Check 'X4 GVar.GI member access bound to uAnon.GVar.GI' (($null -ne $a1) -and $a1.sym -eq 'uAnon.GVar.GI') ("sym='$(if ($a1) { $a1.sym })'")

# ---- 1.68 EXT168-PARSE: the class-field twin (uAnonFld.pas, FData: record ... end) ----
$da = Fld 'DA'
$fp = @($syms | Where-Object { $_.q -eq 'uAnonFld.THolder.FPlain' })
Check 'P4 plain class field uAnonFld.THolder.FPlain, parent uAnonFld.THolder' (($fp.Count -eq 1) -and $fp[0].parent -eq 'uAnonFld.THolder') ("rows=$($fp.Count)")
Check 'X5 anonymous-record class field member DA: qualified uAnonFld.THolder.FData.DA, parent uAnonFld.THolder.FData' (($null -ne $da) -and $da.q -eq 'uAnonFld.THolder.FData.DA' -and $da.parent -eq 'uAnonFld.THolder.FData') (ShowS $da)
Check 'X6 no class-level orphan uAnonFld.THolder.DA / DB' (@($syms | Where-Object { $_.q -eq 'uAnonFld.THolder.DA' -or $_.q -eq 'uAnonFld.THolder.DB' }).Count -eq 0) ((@($syms | Where-Object { $_.q -match '^uAnonFld\.THolder\.D[AB]$' }) | ForEach-Object { $_.q }) -join ',')

if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
Write-Host ("v168 EXT ANONREC: {0} passed, {1} failed" -f $script:nPass, $script:nFail)
if ($script:nFail) { exit 1 }
exit 0
} catch { Write-Host "FATAL: $_" -ForegroundColor Red; exit 2 }
