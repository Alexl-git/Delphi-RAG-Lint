<#
  run_v168_READ168_address_readers.ps1 -- the 1.68 READERS of call_edges.edge_kind = 'address' (GitHub #24;
  contract C:\TEMP\claude\lanes\v168\EXT168-PREP\CONTRACT.txt row 2, reader line 82-84; lane READ168).

  Fixture tests\fixtures\v168\gh24addr\ (shared with run_v168_EXT_GH24ADDR.ps1):
    Ev.TOwner.Run    R.OnPage := HandlePage;  R.Execute;   (address edge + a call)
    Ev.TOwner.Run2   R.Attach(HandlePage);                 (a call + an address edge)
    Ev.TOwner.Run4   V := GetValue;                        (a paren-less CALL: stays a call everywhere)
    EvMa.TMaOwner.Wire  pR.OnTick := pO.Tick;              (member-access address edge)
    EvMa.HelperAddr     Result := @Helper;                 (address edge)

  R*  the contract readers: find-callees marks [address] / "edge":"address"; callgraph / call-path / reverse-calltree /
      butterfly walk address edges unless --calls-only; find-callers --resolved renders them [callback] (1.65 shape)
      with "edge":"address"; find-deadcode counts them as reach.
  C*  a reader that means "calls" skips them: metrics fan_out / fan_in.
  P*  positive controls: real calls (Execute, Attach, GetValue, Save) are unchanged; dead routines stay dead.
  O*  (with -OldExe, a 1.65 engine) an index WITHOUT the edge_kind column is read without an SQL error.
  RED on the 4f1aa886e build (no reader change), with -OldExe: 13 passed, 16 failed -- R1-R3, R5b, P3, R6b, R6c, R7b,
  R8b, R9-R11, C1-C3, O1 (P3/R6c/R7b/O1: --calls-only is an unknown flag there, exit 3). Lane build: 29/0.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$OldExe  = '',
  [string]$WorkDir = "$env:TEMP\draglint_v168_read168_$PID"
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

# Runs a verb on $Db (or -Db), stdout only; Rc = the exit code.
function Run([string[]]$VerbArgs, [string]$OnDb = $Db, [string]$WithExe = $Exe) {
  $out = (& { $ErrorActionPreference = 'Continue'; & $WithExe @VerbArgs --db $OnDb 2>$null }) -join "`n"
  [pscustomobject]@{ Out = $out; Rc = $LASTEXITCODE }
}
function Json([string]$Text) { try { return ($Text | ConvertFrom-Json | ForEach-Object { $_ }) } catch { return $null } }

# ---- R1-R3 find-callees ----
$fc = Run @('find-callees', '--qname', 'Ev.TOwner.Run')
$lineH = @($fc.Out -split "`n" | Where-Object { $_ -match 'Ev\.TOwner\.HandlePage' })
$lineE = @($fc.Out -split "`n" | Where-Object { $_ -match 'Ev\.TOwner\.Execute|Ev\.TRunner\.Execute' })
Check 'R1 find-callees text marks the address target [address]' (($lineH.Count -eq 1) -and ($lineH[0] -match '\[address\]')) $fc.Out
Check 'P1 find-callees text: the real call Execute is listed, unmarked' (($lineE.Count -eq 1) -and ($lineE[0] -notmatch '\[address\]')) $fc.Out
$fj = Json (Run @('find-callees', '--qname', 'Ev.TOwner.Run', '--json')).Out
$jH = @($fj | Where-Object { $_.target_qname -eq 'Ev.TOwner.HandlePage' })
$jE = @($fj | Where-Object { $_.target_qname -eq 'Ev.TRunner.Execute' })
Check 'R2 find-callees --json: "edge":"address" on the address target' (($jH.Count -eq 1) -and ($jH[0].edge -eq 'address')) ($fj | ConvertTo-Json -Compress)
Check 'P2 find-callees --json: no "edge" key on a call; "resolution" stays the LAST key' (($jE.Count -eq 1) -and ($null -eq $jE[0].edge) -and (@($jH[0].PSObject.Properties.Name)[-1] -eq 'resolution')) ($fj | ConvertTo-Json -Compress)
$fco = Run @('find-callees', '--qname', 'Ev.TOwner.Run', '--calls-only')
Check 'R3 find-callees --calls-only leaves the address target out, keeps Execute' (($fco.Out -notmatch 'HandlePage') -and ($fco.Out -match 'TRunner\.Execute')) $fco.Out

# ---- R4-R5 call-path ----
$cp = Run @('call-path', '--from', 'Ev.TOwner.Run', '--to', 'Ev.TOwner.HandlePage')
Check 'R4 call-path walks an address edge by default (Run -> HandlePage found)' (($cp.Rc -eq 0) -and ($cp.Out -match 'Ev\.TOwner\.Run -> Ev\.TOwner\.HandlePage')) "rc=$($cp.Rc) $($cp.Out)"
$cpo = Run @('call-path', '--from', 'Ev.TOwner.Run', '--to', 'Ev.TOwner.HandlePage', '--calls-only')
Check 'R5b call-path --calls-only: no path through an address edge (exit 1)' ($cpo.Rc -eq 1) "rc=$($cpo.Rc) $($cpo.Out)"
$cpc = Run @('call-path', '--from', 'Ev.TOwner.Run', '--to', 'Ev.TRunner.Execute', '--calls-only')
Check 'P3 call-path --calls-only still finds a real call (Run -> Execute)' ($cpc.Rc -eq 0) "rc=$($cpc.Rc) $($cpc.Out)"

# ---- R6 callgraph ----
$cg = Run @('callgraph', '--qname', 'Ev.TOwner.Run', '--direction', 'callees', '--depth', '2')
Check 'R6a callgraph callees walks the address edge (HandlePage, then Save under it)' (($cg.Out -match 'HandlePage') -and ($cg.Out -match 'TOwner\.Save')) $cg.Out
$cgo = Run @('callgraph', '--qname', 'Ev.TOwner.Run', '--direction', 'callees', '--depth', '2', '--calls-only')
Check 'R6b callgraph --calls-only: no HandlePage subtree, Execute kept' (($cgo.Out -notmatch 'HandlePage') -and ($cgo.Out -match 'TRunner\.Execute')) $cgo.Out
$cgr = Run @('callgraph', '--qname', 'Ev.TOwner.HandlePage', '--direction', 'callers', '--depth', '1', '--calls-only')
Check 'R6c callgraph callers --calls-only: Run / Run2 are not callers of HandlePage (root printed, exit 0)' (($cgr.Rc -eq 0) -and ($cgr.Out -match 'TOwner\.HandlePage') -and ($cgr.Out -notmatch 'TOwner\.Run')) "rc=$($cgr.Rc) $($cgr.Out)"

# ---- R7-R8 reverse-calltree / butterfly ----
$rt = Run @('reverse-calltree', '--qname', 'Ev.TOwner.HandlePage', '--depth', '1')
Check 'R7a reverse-calltree walks the address edge (Run and Run2 above HandlePage)' (($rt.Out -match 'TOwner\.Run\b') -and ($rt.Out -match 'TOwner\.Run2')) $rt.Out
$rto = Run @('reverse-calltree', '--qname', 'Ev.TOwner.HandlePage', '--depth', '1', '--calls-only')
Check 'R7b reverse-calltree --calls-only: neither Run nor Run2 (root printed, exit 0)' (($rto.Rc -eq 0) -and ($rto.Out -match 'TOwner\.HandlePage') -and ($rto.Out -notmatch 'TOwner\.Run')) "rc=$($rto.Rc) $($rto.Out)"
$bf = Run @('butterfly', '--qname', 'Ev.TOwner.HandlePage', '--format', 'text', '--depth', '1')
Check 'R8a butterfly walks the address edge (Run in the callers wing, Save in the callees wing)' (($bf.Out -match 'TOwner\.Run') -and ($bf.Out -match 'TOwner\.Save')) $bf.Out
$bfo = Run @('butterfly', '--qname', 'Ev.TOwner.HandlePage', '--format', 'text', '--depth', '1', '--calls-only')
Check 'R8b butterfly --calls-only: no Run in the callers wing, Save kept' (($bfo.Out -notmatch 'TOwner\.Run') -and ($bfo.Out -match 'TOwner\.Save')) $bfo.Out

# ---- R9-R11 find-callers --resolved ----
$fr = Run @('query', 'find-callers', '--name', 'HandlePage', '--resolved')
$frLines = @($fr.Out -split "`n" | Where-Object { $_ -match 'TOwner\.Run' })
Check 'R9 find-callers --resolved: both address sites are [callback] rows (the 1.65 shape), none [certain]' (($frLines.Count -eq 2) -and (@($frLines | Where-Object { $_ -match '\[callback\]' }).Count -eq 2) -and ($fr.Out -notmatch '\[certain\]')) $fr.Out
$frj = Json (Run @('query', 'find-callers', '--name', 'HandlePage', '--resolved', '--json')).Out
$frjA = @($frj | Where-Object { $_.confidence -eq 'callback' -and $_.edge -eq 'address' -and $_.resolution -eq 'name-only' })
Check 'R10 find-callers --resolved --json: confidence callback, "edge":"address", resolution name-only on both rows' (($frjA.Count -eq 2) -and (@($frj).Count -eq 2)) ($frj | ConvertTo-Json -Compress)
$tk = Run @('query', 'find-callers', '--name', 'Tick', '--resolved', '--json')
$tkj = @(Json $tk.Out)
Check 'R11 find-callers --resolved: the member-access address site pO.Tick is a [callback] row with "edge":"address"' ((@($tkj | Where-Object { $_.caller_qname -eq 'EvMa.TMaOwner.Wire' -and $_.confidence -eq 'callback' -and $_.edge -eq 'address' }).Count -eq 1)) $tk.Out
$sv = Run @('query', 'find-callers', '--name', 'Save', '--resolved', '--json')
$svj = @(Json $sv.Out)
Check 'P4 find-callers --resolved: a real call (HandlePage -> Save) stays certain, no "edge" key' ((@($svj | Where-Object { $_.caller_qname -eq 'Ev.TOwner.HandlePage' -and $_.confidence -eq 'certain' -and $null -eq $_.edge }).Count -eq 1)) $sv.Out

# ---- R12 find-deadcode ----
$dc = Run @('find-deadcode')
Check 'R12 find-deadcode: an address-taken routine is reached (HandlePage, Tick, Helper not dead)' (($dc.Out -notmatch 'Ev\.TOwner\.HandlePage\s+\[') -and ($dc.Out -notmatch 'EvMa\.TMaOwner\.Tick\s+\[') -and ($dc.Out -notmatch 'EvMa\.Helper\s+\[')) $dc.Out
Check 'P5 find-deadcode: a routine nobody references stays dead (Ev.TOwner.Run4)' ($dc.Out -match 'Ev\.TOwner\.Run4\s+\[') $dc.Out

# ---- C1-C3 a "calls" reader: metrics fan-out / fan-in ----
$mj = Json (Run @('metrics', '--level', 'routine', '--json')).Out
function Fan([string]$Name, [string]$Field) { $r = @($mj.routines | Where-Object { $_.name -eq $Name }); if ($r.Count -eq 1) { return [int]$r[0].$Field }; return -1 }
Check 'C1 metrics fan_out of Ev.TOwner.Run counts Execute only (an address take is not a call)' ((Fan 'Ev.TOwner.Run' 'fan_out') -eq 1) "fan_out=$(Fan 'Ev.TOwner.Run' 'fan_out')"
Check 'C2 metrics fan_out of Ev.TOwner.Run2 counts Attach only' ((Fan 'Ev.TOwner.Run2' 'fan_out') -eq 1) "fan_out=$(Fan 'Ev.TOwner.Run2' 'fan_out')"
Check 'C3 metrics fan_in of Ev.TOwner.HandlePage is 0 (nobody calls it)' ((Fan 'Ev.TOwner.HandlePage' 'fan_in') -eq 0) "fan_in=$(Fan 'Ev.TOwner.HandlePage' 'fan_in')"
Check 'P6 metrics fan_out of Ev.TOwner.Run4 keeps the paren-less call GetValue' ((Fan 'Ev.TOwner.Run4' 'fan_out') -eq 1) "fan_out=$(Fan 'Ev.TOwner.Run4' 'fan_out')"

# ---- O1-O2 an index without call_edges.edge_kind (written by an older engine) ----
if ($OldExe -and (Test-Path $OldExe)) {
  $OldDb = Join-Path $WorkDir 'old.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $OldExe index $Work --db $OldDb 2>&1 | Out-Null }
  # sql refuses PRAGMA: read the call_edges DDL (sql --json rows are positional arrays).
  $ddl = (& { $ErrorActionPreference = 'Continue'; & $Exe sql --query "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'call_edges'" --db $OldDb --json 2>$null }) -join "`n"
  $dj = Json $ddl
  $noCol = ($null -ne $dj) -and (@($dj.rows).Count -eq 1) -and ([string]$dj.rows[0][0] -match 'CREATE TABLE call_edges') -and ([string]$dj.rows[0][0] -notmatch 'edge_kind')
  Check 'O0 the -OldExe index has no edge_kind column (else O1-O2 prove nothing)' $noCol $ddl
  $o1 = Run @('find-callees', '--qname', 'Ev.TOwner.Run', '--calls-only') $OldDb
  Check 'O1 find-callees --calls-only on an old index: no SQL error, Execute listed' (($o1.Rc -eq 0) -and ($o1.Out -match 'TRunner\.Execute') -and ($o1.Out -notmatch 'no such column')) "rc=$($o1.Rc) $($o1.Out)"
  $o2 = Run @('metrics', '--level', 'routine', '--json') $OldDb
  Check 'O2 metrics on an old index: no SQL error' (($o2.Rc -eq 0) -and ($null -ne (Json $o2.Out))) "rc=$($o2.Rc)"
} else { Write-Host '  (O0-O2 skipped: pass -OldExe <a 1.65 engine> to check an index without call_edges.edge_kind)' -ForegroundColor DarkGray }

if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
Write-Host ("v168 READ168 address readers: {0} passed, {1} failed" -f $script:nPass, $script:nFail)
if ($script:nFail) { exit 1 }
exit 0
} catch { Write-Host "FATAL: $_" -ForegroundColor Red; exit 2 }
