<#
  run_v168_EXT_GH24ADDR.ps1 -- a routine whose ADDRESS is taken (method-pointer assignment, argument) gets a call
  edge of kind 'address' (GitHub #24; 1.68 extraction row EXT168-GH24ADDR; spec
  C:\TEMP\claude\lanes\v166\GH166-B\SPEC-1.68-GH24.md). Contract: C:\TEMP\claude\lanes\v168\EXT168-PREP\CONTRACT.txt row 2.

  Fixture tests\fixtures\v168\gh24addr\Ev.pas:
    TOwner.Run   R.OnPage := HandlePage;   (line 45, property write of a method pointer)
    TOwner.Run2  R.Attach(HandlePage);     (line 54, method pointer passed as an argument)
    TOwner.Run4  V := GetValue;            (line 61, a FUNCTION call: stays a plain call edge)
  Fixture EvMa.pas (EXT168-RES): pR.OnTick := pO.Tick (line 26, member-access); Result := @Helper (line 39).

  P* = positive controls, green on 1.65 and after.  X* = the extraction contract, RED until EXT168-RES/-STORE land.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_v168_ext_gh24addr_$PID"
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
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\v168\gh24addr\*') $Work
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

$ddl = Sql "SELECT sql FROM sqlite_master WHERE type='table' AND name='call_edges'"
$hasKind = ($ddl.Count -eq 1) -and ([string]$ddl[0].sql -match '\bedge_kind\b')
$kindCol = if ($hasKind) { "COALESCE(ce.edge_kind, '')" } else { "'<no column>'" }
$rows = Sql ("SELECT r.kind AS kind, r.name_text AS name, r.start_line AS line, " +
             "COALESCE(s.qualified_name, '') AS sym, COALESCE(t.qualified_name, '') AS tgt, " +
             "CASE WHEN ce.ref_id IS NULL THEN 0 ELSE 1 END AS has_edge, COALESCE(ce.confidence, '') AS conf, $kindCol AS ek " +
             "FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN call_edges ce ON ce.ref_id = r.id " +
             "LEFT JOIN symbols t ON t.id = ce.target_symbol_id")
Check 'instrument: refs read back (>= 30 rows)' ($rows.Count -ge 30) "got $($rows.Count)"

function RefAt([string]$Kind, [string]$Name, [int]$Line) {
  $m = @($rows | Where-Object { $_.kind -eq $Kind -and $_.name -eq $Name -and [int]$_.line -eq $Line })
  if ($m.Count -eq 1) { return $m[0] } return $null
}
function Show($R) { if ($null -eq $R) { return '<no such ref>' } "sym='$($R.sym)' edge=$($R.has_edge) tgt='$($R.tgt)' conf='$($R.conf)' edge_kind='$($R.ek)'" }

# ---- positive controls (green today) ----
$ex = RefAt 'call' 'Execute' 46
Check 'P1 Run -> Execute call edge (certain)' (($null -ne $ex) -and $ex.has_edge -eq 1 -and $ex.tgt -eq 'Ev.TRunner.Execute') (Show $ex)
$a1 = RefAt 'read' 'HandlePage' 45
Check 'P2 R.OnPage := HandlePage ref bound to Ev.TOwner.HandlePage (find-callers sees it)' (($null -ne $a1) -and $a1.sym -eq 'Ev.TOwner.HandlePage') (Show $a1)
$gv = RefAt 'read' 'GetValue' 61
Check 'P3 V := GetValue stays a PLAIN call edge (edge_kind NULL or column absent)' (($null -ne $gv) -and $gv.has_edge -eq 1 -and $gv.tgt -eq 'Ev.TOwner.GetValue' -and ((-not $hasKind) -or $gv.ek -eq '')) (Show $gv)
$fc = RefAt 'read' 'FCount' 62
Check 'P4 field read FCount gets no call edge' (($null -ne $fc) -and $fc.has_edge -eq 0) (Show $fc)
# The fire side (Execute -> FOnPage(Self) -> HandlePage) is ALREADY stored in indirect_edges; this row adds only the
# bind side (Run / Run2 take HandlePage's address).
$ie = Sql ("SELECT c.qualified_name AS caller, t.qualified_name AS tgt, ie.kind AS kind, ie.bind_line AS bl " +
           "FROM indirect_edges ie JOIN symbols c ON c.id = ie.caller_symbol_id JOIN symbols t ON t.id = ie.target_symbol_id")
Check 'P5 indirect_edges already link Execute -> HandlePage (event, bound at line 45)' (@($ie | Where-Object { $_.caller -eq 'Ev.TRunner.Execute' -and $_.tgt -eq 'Ev.TOwner.HandlePage' -and $_.kind -eq 'event' -and [int]$_.bl -eq 45 }).Count -eq 1) (($ie | ForEach-Object { "$($_.caller)->$($_.tgt)[$($_.kind)@$($_.bl)]" }) -join ', ')

# ---- contract (RED until 1.68 extraction) ----
Check 'X0 call_edges.edge_kind column exists' $hasKind ([string]$(if ($ddl.Count) { $ddl[0].sql } else { '<no ddl>' }))
Check 'X1 R.OnPage := HandlePage -> edge to Ev.TOwner.HandlePage, edge_kind address' (($null -ne $a1) -and $a1.has_edge -eq 1 -and $a1.tgt -eq 'Ev.TOwner.HandlePage' -and $a1.ek -eq 'address') (Show $a1)
$a2 = RefAt 'read' 'HandlePage' 54
Check 'X2 R.Attach(HandlePage) -> edge to Ev.TOwner.HandlePage, edge_kind address' (($null -ne $a2) -and $a2.has_edge -eq 1 -and $a2.tgt -eq 'Ev.TOwner.HandlePage' -and $a2.ek -eq 'address') (Show $a2)
# EXT168-RES (lane additions, fixture EvMa.pas): the two other address shapes the GH24 spec names -- the MEMBER-ACCESS
# form IsAddressTakenProcedure decides (`pR.OnTick := pO.Tick`, identity-only before 1.68) and `@Routine`.
$a3 = RefAt 'member-access' 'Tick' 26
Check 'X3 pR.OnTick := pO.Tick (member-access) -> edge to EvMa.TMaOwner.Tick, edge_kind address, identity kept' (($null -ne $a3) -and $a3.has_edge -eq 1 -and $a3.tgt -eq 'EvMa.TMaOwner.Tick' -and $a3.ek -eq 'address' -and $a3.sym -eq 'EvMa.TMaOwner.Tick') (Show $a3)
$a4 = RefAt 'read' 'Helper' 39
Check 'X4 Result := @Helper -> edge to EvMa.Helper, edge_kind address, identity kept' (($null -ne $a4) -and $a4.has_edge -eq 1 -and $a4.tgt -eq 'EvMa.Helper' -and $a4.ek -eq 'address' -and $a4.sym -eq 'EvMa.Helper') (Show $a4)

# 1.67 (EXT168-PIN, RES REQ-1/REQ-2): the calls-stage log counts address edges APART from calls -- the main
# stream on its own `calls      address: N edge(s)` line (X3 is a member-access ref, main stream), the parenless
# stream on its line (X1, X2, X4 are reads) -- and the two add up to the stored address rows.
$mMain = [regex]::Match($ixLog, 'calls\s+address: (\d+) edge\(s\)')
$mPar  = [regex]::Match($ixLog, 'parenless: \d+ of \d+ bare read\(s\) bound as call\(s\), (\d+) address edge\(s\)')
$nAddr = if ($hasKind) { [int](Sql "SELECT COUNT(*) AS n FROM call_edges WHERE edge_kind = 'address'")[0].n } else { -1 }
$detail = "main='$($mMain.Value)' parenless='$($mPar.Value)' stored=$nAddr"
Check 'X5 log: main-stream address line + parenless address count = stored address edges (main >= 1, parenless >= 3)' `
  ($mMain.Success -and $mPar.Success -and ([int]$mMain.Groups[1].Value -ge 1) -and ([int]$mPar.Groups[1].Value -ge 3) -and
   (([int]$mMain.Groups[1].Value + [int]$mPar.Groups[1].Value) -eq $nAddr)) $detail

if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
Write-Host ("v168 EXT GH24ADDR: {0} passed, {1} failed" -f $script:nPass, $script:nFail)
if ($script:nFail) { exit 1 }
exit 0
} catch { Write-Host "FATAL: $_" -ForegroundColor Red; exit 2 }
