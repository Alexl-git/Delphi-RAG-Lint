<#
  run_v167_PIN_purity_address.ps1 -- 1.67 EXT168-PIN, READ168 REQ-1..3 (GitHub #24): the purity stage reads an
  'address' call edge as what it is -- a routine's address taken, nothing runs -- never as a call that pulls the
  target's effects into the taker; the caller closure of a scoped purity run (CallerRoutinesOf /
  DumpCallerTargets) counts call edges only.

  Fixture tests\fixtures\v168\pinpurity\: uPurLib.pas -- GlobalBump and TBox.Bump write a global; uPurAddr.pas:
    TakeProc    P := GlobalBump      (read, 'address' edge)
    TakeAddr    Result := @GlobalBump (read, 'address' edge)
    TakeMethod  M := pB.Bump          (member-access, 'address' edge)   <- RED on 47e1de356: 'calls Bump'
    CallsIt     GlobalBump;           (call, plain edge)                <- control: keeps the effect
  S* = scoped (10 generated filler units): uPurLib's GlobalBump is edited to write nothing, an incremental index re-derives, and every verdict
  equals a fresh index of the edited source.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_v167_pin_purity_$PID"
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
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\v168\pinpurity\*') $Work
# Ten filler units: with 1 changed file of 2 the calls stage runs WHOLE-DB; of 12 it runs SCOPED, and the
# scoped purity run reaches uPurAddr only through the caller closure.
foreach ($i in 1..10) {
  [IO.File]::WriteAllText((Join-Path $Work "uFill$i.pas"), ("unit uFill$i;`r`n`r`ninterface`r`n`r`nfunction Fill$i(A: Integer): Integer;`r`n`r`n" +
    "implementation`r`n`r`nfunction Fill$i(A: Integer): Integer;`r`nbegin`r`n  Result := A + $i;`r`nend;`r`n`r`nend.`r`n"), [Text.Encoding]::ASCII)
}
$Db = Join-Path $WorkDir 'fx.sqlite'
$ixLog = (& { $ErrorActionPreference = 'Continue'; & $Exe index $Work --db $Db 2>&1 | ForEach-Object { "$_" } }) -join "`n"
Check 'index built' (Test-Path $Db) $ixLog

# sql --json rows are POSITIONAL arrays: map them onto columns[].name.
function Sql([string]$Q, [string]$D = $Db) {
  $raw = (& { $ErrorActionPreference = 'Continue'; & $Exe sql --query $Q --db $D --json --limit 0 2>$null }) -join "`n"
  $out = New-Object System.Collections.Generic.List[object]
  try { $j = $raw | ConvertFrom-Json | ForEach-Object { $_ } } catch { return ,@() }
  $cols = @($j.columns | ForEach-Object { $_.name })
  foreach ($r in $j.rows) { $h = @{}; for ($i = 0; $i -lt $cols.Count; $i++) { $h[$cols[$i]] = $r[$i] }; $out.Add($h) }
  return ,$out.ToArray()
}
$Q_FACTS = "SELECT s.qualified_name AS q, f.effect_free AS ef, COALESCE(f.effect_witness, '') AS w " +
           "FROM symbol_facts f JOIN symbols s ON s.id = f.symbol_id WHERE s.qualified_name LIKE 'uPur%' ORDER BY 1"
function Fact($Rows, [string]$Q) { $m = @($Rows | Where-Object { $_.q -eq $Q }); if ($m.Count -eq 1) { return $m[0] } return $null }
function ShowF($F) { if ($null -eq $F) { return '<no single symbol_facts row>' } "effect_free=$($F.ef) witness='$($F.w)'" }

$edges = Sql ("SELECT e.qualified_name AS encl, r.kind AS kind, r.name_text AS name, COALESCE(ce.edge_kind, '') AS ek " +
              "FROM call_edges ce JOIN refs r ON r.id = ce.ref_id JOIN symbols e ON e.id = r.enclosing_symbol_id")
function EdgeKindAt([string]$Encl, [string]$Kind, [string]$Name) {
  $m = @($edges | Where-Object { $_.encl -eq $Encl -and $_.kind -eq $Kind -and $_.name -eq $Name })
  if ($m.Count -eq 1) { return "[$($m[0].ek)]" } return "<$($m.Count) rows>"
}
# ---- controls: the fixture has the edges it is about ----
Check 'P1 TakeProc  P := GlobalBump -> one address edge'   ((EdgeKindAt 'uPurAddr.TakeProc'   'read'          'GlobalBump') -eq '[address]') (EdgeKindAt 'uPurAddr.TakeProc' 'read' 'GlobalBump')
Check 'P2 TakeAddr  @GlobalBump -> one address edge'       ((EdgeKindAt 'uPurAddr.TakeAddr'   'read'          'GlobalBump') -eq '[address]') (EdgeKindAt 'uPurAddr.TakeAddr' 'read' 'GlobalBump')
Check 'P3 TakeMethod M := pB.Bump -> one address edge'     ((EdgeKindAt 'uPurAddr.TakeMethod' 'member-access' 'Bump')       -eq '[address]') (EdgeKindAt 'uPurAddr.TakeMethod' 'member-access' 'Bump')
Check 'P4 CallsIt   GlobalBump; -> one plain call edge'    ((EdgeKindAt 'uPurAddr.CallsIt'    'call'          'GlobalBump') -eq '[]')        (EdgeKindAt 'uPurAddr.CallsIt' 'call' 'GlobalBump')

$f1 = Sql $Q_FACTS
foreach ($q in 'uPurLib.GlobalBump', 'uPurLib.TBox.Bump') {
  $f = Fact $f1 $q
  Check "P5 $q writes a global: not effect-free" (($null -ne $f) -and [int]$f.ef -eq 0) (ShowF $f)
}
$ci = Fact $f1 'uPurAddr.CallsIt'
Check 'P6 CallsIt (a real call of GlobalBump) is not effect-free' (($null -ne $ci) -and [int]$ci.ef -eq 0) (ShowF $ci)

# ---- contract ----
$tm = Fact $f1 'uPurAddr.TakeMethod'
Check 'X1 TakeMethod (M := pB.Bump, address taken) is effect-free, no witness' (($null -ne $tm) -and [int]$tm.ef -eq 1 -and $tm.w -eq '') (ShowF $tm)
foreach ($q in 'uPurAddr.TakeProc', 'uPurAddr.TakeAddr') {
  $f = Fact $f1 $q
  Check "X2 $q (address taken) is effect-free, no witness" (($null -ne $f) -and [int]$f.ef -eq 1 -and $f.w -eq '') (ShowF $f)
}

# ---- scoped: GlobalBump stops writing; incremental == fresh ----
$u = Join-Path $Work 'uPurLib.pas'
$t = [IO.File]::ReadAllText($u)
$t2 = $t -replace "(?s)(procedure GlobalBump;\r\nbegin\r\n)  Inc\(GCount\);\r\n", '$1'
Check 'S0 instrument: the edit removed GlobalBump''s write' ($t2 -ne $t)
[IO.File]::WriteAllText($u, $t2, [Text.Encoding]::ASCII)
$ix2 = (& { $ErrorActionPreference = 'Continue'; & $Exe index $Work --db $Db 2>&1 | ForEach-Object { "$_" } }) -join "`n"
Check 'S1 the incremental run is SCOPED and re-derives purity in scope' (($ix2 -match 'starting SCOPED pass') -and ($ix2 -match 'purity scope -- \d+ of \d+ routine\(s\) re-derived')) (($ix2 -split "`n" | Where-Object { $_ -match 'purity' }) -join ' | ')
# READ168 REQ-3: the caller closure follows CALL edges only -- uPurLib's two routines (their file changed) and
# CallsIt; the three address takers are not callers (47e1de356: 6 of 16).
$ms = [regex]::Match($ix2, 'purity scope -- (\d+) of (\d+) routine\(s\) re-derived')
Check 'S1b the scoped purity run re-derives exactly 3 routines (GlobalBump, TBox.Bump, CallsIt), no address taker' `
  ($ms.Success -and [int]$ms.Groups[1].Value -eq 3) $ms.Value
$Fresh = Join-Path $WorkDir 'fresh.sqlite'
& { $ErrorActionPreference = 'Continue'; & $Exe index $Work --db $Fresh 2>&1 | Out-Null }
$fs = Sql $Q_FACTS
$ff = Sql $Q_FACTS $Fresh
$a = ($fs | ForEach-Object { "$($_.q)=$($_.ef)|$($_.w)" }) -join '; '
$b = ($ff | ForEach-Object { "$($_.q)=$($_.ef)|$($_.w)" }) -join '; '
Check 'S2 every uPurLib / uPurAddr verdict after the scoped run equals a fresh index' (($fs.Count -ge 6) -and ($a -eq $b)) "scoped: $a`n      fresh:  $b"
$ci2 = Fact $fs 'uPurAddr.CallsIt'
Check 'S3 CallsIt is effect-free once GlobalBump writes nothing (the caller closure followed the CALL edge)' (($null -ne $ci2) -and [int]$ci2.ef -eq 1) (ShowF $ci2)

if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
Write-Host ("v167 PIN purity/address: {0} passed, {1} failed" -f $script:nPass, $script:nFail)
if ($script:nFail) { exit 1 }
exit 0
} catch { Write-Host "FATAL: $_" -ForegroundColor Red; exit 2 }