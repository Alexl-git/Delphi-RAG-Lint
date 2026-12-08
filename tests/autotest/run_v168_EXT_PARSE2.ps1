<#
  run_v168_EXT_PARSE2.ps1 -- 1.68 extraction lane EXT168-PARSE2, two rows found by EXT168-RES
  (docs\INBOX-local-inline-record-fields.md):

  P2-1 a ROUTINE-LOCAL variable of an inline record type (`var vLoc: packed record LA: Integer; end;`)
       emits its fields under the local (uLocRec.UseIt.vLoc.LA, parent = the local), the routine-local
       twin of EXT168-PARSE's unit-level / class-field rows; `vLoc.LA` then binds. Classic `var` sections,
       a nested routine, a method, a grouped `vP, vQ: record` (members under the first name, as at unit
       level), an inline `var vI: record ... end;` statement (no orphan unit-level field any more) and both
       forms inside an anonymous method (its locals belong to the enclosing named routine).
  P2-2 a cast to a ROUTINE-LOCAL type (`PLocBytes(@AValue)^`, the MStreams.pas shape) is a cast, not an
       unbound call: the call ref binds to the local type in its lexical routine chain, no call_edges row.

  Fixture tests\fixtures\v168\parse2\ (uLocRec.pas = P2-1, uLocCast.pas = P2-2).
  P* = positive controls / near-misses (green before and after). X* = the contract, RED on the 1.68 base
  (lane/v168-ext 4f1aa886e) until EXT168-PARSE2 lands.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_v168_ext_parse2_$PID"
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
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\v168\parse2\*') $Work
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

$syms = Sql ("SELECT s.kind AS kind, s.name AS name, s.qualified_name AS q, s.start_line AS line, COALESCE(p.qualified_name, '') AS parent, " +
             "COALESCE(p.kind, '') AS pkind, f.path AS path FROM symbols s LEFT JOIN symbols p ON p.id = s.parent_id JOIN files f ON f.id = s.file_id")
Check 'instrument: symbols read back (>= 30)' ($syms.Count -ge 30) "got $($syms.Count)"
$refs = Sql ("SELECT r.id AS id, r.kind AS kind, r.name_text AS name, r.start_line AS line, f.path AS path, COALESCE(s.qualified_name, '') AS sym, " +
             "(SELECT COUNT(*) FROM call_edges ce WHERE ce.ref_id = r.id) AS edges, " +
             "COALESCE((SELECT t.qualified_name FROM call_edges ce JOIN symbols t ON t.id = ce.target_symbol_id WHERE ce.ref_id = r.id), '') AS edge_to, " +
             "COALESCE((SELECT rt.type_qname || '/' || rt.via FROM ref_types rt WHERE rt.ref_id = r.id), '') AS rtype " +
             "FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id")
Check 'instrument: refs read back (>= 40)' ($refs.Count -ge 40) "got $($refs.Count)"

function Ref([string]$Unit, [string]$Kind, [string]$Name, [int]$Line) {
  $m = @($refs | Where-Object { $_.path -like "*$Unit.pas" -and $_.kind -eq $Kind -and $_.name -eq $Name -and [int]$_.line -eq $Line })
  if ($m.Count -eq 1) { return $m[0] } return $null
}
function ShowR($R) { if ($null -eq $R) { return '<no single ref row>' } "sym='$($R.sym)' edges=$($R.edges) edge_to='$($R.edge_to)' rtype='$($R.rtype)'" }
function Fields([string]$Name) { ,@($syms | Where-Object { $_.kind -eq 'field' -and $_.name -eq $Name -and $_.path -like '*uLocRec.pas' }) }
function OneField([string]$N, [string]$Name, [string]$Q, [string]$Parent) {
  $f = Fields $Name
  Check $N (($f.Count -eq 1) -and $f[0].q -eq $Q -and $f[0].parent -eq $Parent -and $f[0].pkind -eq 'local_var') `
    ("rows=$($f.Count) " + (($f | ForEach-Object { "q='$($_.q)' parent='$($_.parent)' pkind='$($_.pkind)'" }) -join '; '))
}
function Bound([string]$N, [string]$Unit, [string]$Kind, [string]$Name, [int]$Line, [string]$Q) {
  $r = Ref $Unit $Kind $Name $Line
  Check $N (($null -ne $r) -and $r.sym -eq $Q) (ShowR $r)
}

# ================= P2-1 (uLocRec.pas) =================
# ---- controls (green before and after) ----
Bound 'P1 named local record type: vN.NA bound to uLocRec.UseIt.TNamedLoc.NA' 'uLocRec' 'member-access' 'NA' 52 'uLocRec.UseIt.TNamedLoc.NA'
$vloc = @($syms | Where-Object { $_.q -eq 'uLocRec.UseIt.vLoc' -and $_.kind -eq 'local_var' -and $_.parent -eq 'uLocRec.UseIt' })
Check 'P2 vLoc itself is local_var uLocRec.UseIt.vLoc, parent the routine' ($vloc.Count -eq 1)
Check 'P3 a plain local (vInt: Integer) has no child symbols' (@($syms | Where-Object { $_.parent -eq 'uLocRec.UseIt.vInt' }).Count -eq 0)
$nope = Ref 'uLocRec' 'member-access' 'Nope' 53
Check 'P4 near-miss: vLoc.Nope (no such field) stays unbound' (($null -ne $nope) -and $nope.sym -eq '') (ShowR $nope)
$xaTy = @($refs | Where-Object { $_.path -like '*uLocRec.pas' -and $_.kind -eq 'type_use' -and $_.name -eq 'Integer' -and [int]$_.line -eq 55 })
Check 'P5 the inline var member type (XA: Integer, line 55) has exactly one type_use ref (no double walk)' ($xaTy.Count -eq 1) "rows=$($xaTy.Count)"

# ---- contract (RED on the base) ----
OneField 'X1 classic local inline record: LA = uLocRec.UseIt.vLoc.LA, parent the local' 'LA' 'uLocRec.UseIt.vLoc.LA' 'uLocRec.UseIt.vLoc'
Bound 'X2 vLoc.LA (line 50) bound to uLocRec.UseIt.vLoc.LA' 'uLocRec' 'member-access' 'LA' 50 'uLocRec.UseIt.vLoc.LA'
Bound 'X3 vLoc.LA inside the nested routine (line 46) bound to the outer local field' 'uLocRec' 'member-access' 'LA' 46 'uLocRec.UseIt.vLoc.LA'
OneField 'X4 nested routine local: IA = uLocRec.UseIt.Inner.vIn.IA' 'IA' 'uLocRec.UseIt.Inner.vIn.IA' 'uLocRec.UseIt.Inner.vIn'
Bound 'X5 vIn.IA (line 45) bound' 'uLocRec' 'member-access' 'IA' 45 'uLocRec.UseIt.Inner.vIn.IA'
OneField 'X6 grouped vP, vQ: one member set under the first name (uLocRec.UseIt.vP.PA)' 'PA' 'uLocRec.UseIt.vP.PA' 'uLocRec.UseIt.vP'
Bound 'X7 vP.PA (line 51) bound' 'uLocRec' 'member-access' 'PA' 51 'uLocRec.UseIt.vP.PA'
OneField 'X8 method local: MA = uLocRec.TWorker.Run.vM.MA' 'MA' 'uLocRec.TWorker.Run.vM.MA' 'uLocRec.TWorker.Run.vM'
Bound 'X9 vM.MA (line 21) bound' 'uLocRec' 'member-access' 'MA' 21 'uLocRec.TWorker.Run.vM.MA'
OneField 'X10 inline var statement: XA = uLocRec.UseIt.vI.XA (no unit-level orphan uLocRec.XA)' 'XA' 'uLocRec.UseIt.vI.XA' 'uLocRec.UseIt.vI'
Bound 'X11 vI.XA (line 57) bound' 'uLocRec' 'member-access' 'XA' 57 'uLocRec.UseIt.vI.XA'
$laTy = @($refs | Where-Object { $_.path -like '*uLocRec.pas' -and $_.kind -eq 'type_use' -and $_.name -eq 'Integer' -and [int]$_.line -eq 31 })
Check 'X12 the classic local record member type (LA: Integer, line 31) gets its type_use ref' ($laTy.Count -eq 1) "rows=$($laTy.Count)"
OneField 'X16 anonymous method''s own var section: LB = uLocRec.UseLambda.vLa.LB (locals of a lambda belong to the named routine)' 'LB' 'uLocRec.UseLambda.vLa.LB' 'uLocRec.UseLambda.vLa'
Bound 'X17 vLa.LB inside the anonymous method (line 73) bound' 'uLocRec' 'member-access' 'LB' 73 'uLocRec.UseLambda.vLa.LB'
OneField 'X18 inline var inside the anonymous method: LC = uLocRec.UseLambda.vLi.LC' 'LC' 'uLocRec.UseLambda.vLi.LC' 'uLocRec.UseLambda.vLi'
Bound 'X19 vLi.LC (line 77) bound' 'uLocRec' 'member-access' 'LC' 77 'uLocRec.UseLambda.vLi.LC'

# ================= P2-2 (uLocCast.pas) =================
function NoEdgeCast([string]$N, [string]$Name, [int]$Line, [string]$Q) {
  $r = Ref 'uLocCast' 'call' $Name $Line
  Check $N (($null -ne $r) -and $r.sym -eq $Q -and [int]$r.edges -eq 0) (ShowR $r)
}
# ---- controls ----
$pr = Ref 'uLocCast' 'call' 'PReal' 76
Check 'P6 a real call PReal(@AValue) keeps its call edge -> uLocCast.PReal' (($null -ne $pr) -and [int]$pr.edges -eq 1 -and $pr.edge_to -eq 'uLocCast.PReal') (ShowR $pr)
$pn = Ref 'uLocCast' 'call' 'PNested' 76
Check 'P7 a nested routine call PNested(@AValue) keeps its call edge' (($null -ne $pn) -and [int]$pn.edges -eq 1 -and $pn.edge_to -eq 'uLocCast.CallsReal.PNested') (ShowR $pn)
$ns = Ref 'uLocCast' 'call' 'PLocBytes' 81
Check 'P8 near-miss: PLocBytes in a routine that does not declare it stays unbound, no edge' (($null -ne $ns) -and $ns.sym -eq '' -and [int]$ns.edges -eq 0) (ShowR $ns)
$lc = Ref 'uLocCast' 'call' 'PLocBytes' 34
Check 'P9 ref_types keeps the cast type of the local cast (uLocCast.FromLocal.PLocBytes/cast)' (($null -ne $lc) -and $lc.rtype -eq 'uLocCast.FromLocal.PLocBytes/cast') (ShowR $lc)
Bound 'P10 the member through the local cast: B (line 34) bound to uLocCast.FromLocal.TLocBytes.B' 'uLocCast' 'member-access' 'B' 34 'uLocCast.FromLocal.TLocBytes.B'

# ---- contract (RED on the base) ----
NoEdgeCast 'X13 PLocBytes(@AValue)^ (line 34) bound to the local type uLocCast.FromLocal.PLocBytes, no call edge' 'PLocBytes' 34 'uLocCast.FromLocal.PLocBytes'
NoEdgeCast 'X14 PMemBytes(AMemory).B (line 44, the MStreams shape) bound to uLocCast.FromMem.PMemBytes, no call edge' 'PMemBytes' 44 'uLocCast.FromMem.PMemBytes'
NoEdgeCast 'X15 POutBytes in a nested routine (line 56) bound to the OUTER routine''s local type' 'POutBytes' 56 'uLocCast.FromOuter.POutBytes'

# ================= P2-3 purity (1.67 EXT168-PIN, PARSE2 REQ-1; uEnumCast.pas + uLocCast.pas) =================
# A 'call' ref with no call_edges row whose refs.symbol_id is a TYPE is an identity-only hard cast: the purity
# stage scores nothing for it (RED on 47e1de356: 'calls TMyEnum (unbound)', 'calls PLocBytes (unbound)').
$facts = Sql ("SELECT s.qualified_name AS q, f.effect_free AS ef, COALESCE(f.effect_witness, '') AS w " +
              "FROM symbol_facts f JOIN symbols s ON s.id = f.symbol_id")
function Fact([string]$Q) { $m = @($facts | Where-Object { $_.q -eq $Q }); if ($m.Count -eq 1) { return $m[0] } return $null }
function ShowF($F) { if ($null -eq $F) { return '<no single symbol_facts row>' } "effect_free=$($F.ef) witness='$($F.w)'" }
$nis = Fact 'uLocCast.NotInScope'
Check 'P11 near-miss: an UNBOUND PLocBytes(...) (no symbol_id) still scores calls PLocBytes (unbound)' (($null -ne $nis) -and $nis.w -eq 'calls PLocBytes (unbound)') (ShowF $nis)
$te = Fact 'uEnumCast.ToEnum'
Check 'X20 Result := TMyEnum(I) is a cast: uEnumCast.ToEnum is effect-free, no witness' (($null -ne $te) -and [int]$te.ef -eq 1 -and $te.w -eq '') (ShowF $te)
$cr = Fact 'uEnumCast.CallsReal'
Check 'X21 its caller uEnumCast.CallsReal is effect-free too (no unbound callee inside)' (($null -ne $cr) -and [int]$cr.ef -eq 1) (ShowF $cr)
foreach ($c in @(@('uLocCast.FromLocal', 'PLocBytes'), @('uLocCast.FromMem', 'PMemBytes'), @('uLocCast.FromOuter.Inner', 'POutBytes'))) {
  $f = Fact $c[0]
  Check ("X22 {0}: the local-type cast {1}(...) is not 'calls {1} (unbound)'" -f $c[0], $c[1]) (($null -ne $f) -and ($f.w -notmatch ('calls ' + $c[1] + ' \(unbound'))) (ShowF $f)
}

# ---- information only (not counted): a cast to a UNIT-level pointer type is outside P2-2 ----
$uc = Ref 'uLocCast' 'call' 'PUnitBytes' 65
Write-Host ("[INFO] unit-level cast PUnitBytes(@AValue)^ (line 65): " + (ShowR $uc)) -ForegroundColor DarkGray

if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
Write-Host ("v168 EXT PARSE2: {0} passed, {1} failed" -f $script:nPass, $script:nFail)
if ($script:nFail) { exit 1 }
exit 0
} catch { Write-Host "FATAL: $_" -ForegroundColor Red; exit 2 }