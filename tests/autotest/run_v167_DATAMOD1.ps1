# Acceptance runner for lane DATAMOD-1 (1.67, data-module tooling slice D1).
#
# Usage: run_v167_DATAMOD1.ps1 [-Exe <drag-lint.exe>] [-Scratch <dir>]
#
# Fixture tests\fixtures\v167\DATAMOD1: data module DmMain (conn, trn, qryCust + field qryCustNAME, updCust, dsCust,
# qryOrders, qryUnused), data module DmOther (qryLink: Connection = dmMain.conn, MasterSource = dmMain.dsCust), form
# FrmCust (dsForm.DataSet = dmMain.qryCust, dsOrd.DataSet = dmMain.qryOrders, grdCust.DataSource = dsForm, a STRING
# Hint = 'qryCust'; code: dmMain.qryCust.Open / Post / ApplyUpdates, dmMain.Reload) and form FrmOther with its OWN
# qryCust (dsLocal.DataSet = qryCust): the homonym. Indexed into <Scratch>\fx\fx.sqlite.
#
# G1 -- usages / impact count the .dfm properties that name a component:
#   U1 usages --name qryCust (scope project): dfm_bindings = 3 (DmMain.dfm, FrmCust.dfm, FrmOther.dfm)
#   U2 usages --name DmMain.TdmMain.qryCust (scope symbol): 2, FrmOther.dfm left out. Positive control: U1 holds it.
#   U3 usages --name dmMain: 4 rows, every one cross_file (the module instance named in other .dfm files)
#   U4 usages --name conn: 6 (5 bare in DmMain.dfm + dmMain.conn in DmOther.dfm)
#   U5 usages --name qryUnused: 0 rows (negative; U4 is its positive control)
#   U6 the STRING Hint = 'qryCust' is not a binding: no FrmCust.dfm row at line 13 in U1
#   U7 usages text: "dfm bindings: 3"; the counts line keeps its shape
#   I1 impact --qname DmMain.TdmMain.qryCust --json: dfm_bindings 2, dfm_files 2
#   I2 impact --qname DmMain.TdmMain.dsCust: exit 0, "dfm bindings: 1 in 1 .dfm file(s)" (no code caller: exit 1 before)
#   I3 impact --qname DmMain.TdmMain.qryUnused: exit 1, "(no callers)" (control: the reader invents nothing)
# D1 -- datamodule report:
#   R1 DmMain --json: module dmMain / TdmMain, data_module true; counts dataset 3 datasource 1 field 1 connection 1
#      transaction 1 update 1
#   R2 connections: conn -> trn, qryCust, updCust, qryOrders, qryUnused; transactions: trn -> qryCust
#   R3 qryCust: tables CUST, fields 1, update_object updCust, event BeforePost = qryCustBeforePost, code_ops Open /
#      Post / ApplyUpdates in FrmCust.pas, dfm_local dsCust, dfm_inbound dsForm (FrmCust.dfm)
#   R4 qryOrders: code_ops Close, Open in DmMain.pas (bare receiver, own unit); dfm_inbound dsOrd
#   R5 unused = qryUnused only (its own Connection property does not make it used; conn is used)
#   R6 consumers: code FrmCust.pas 4 lines + DataModFx.dpr 1 line; dfm FrmCust.dfm 2 + DmOther.dfm 2
#   R7 DmOther: links_out 2 (dmMain.conn, dmMain.dsCust); DmMain links_out 0
#   R8 the class (TdmMain) and the unit name (DmMain) name the same module as the root name (dmMain)
#   R9 FrmOther: data_module false, its qryCust bound locally by dsLocal, nothing inbound
#   R10 text report: "unused (...): 1" and the qryUnused line
#   E1 unknown module -> exit 1; E2 no sub-verb -> exit 2; E3 unknown flag -> exit 3
param(
  [string]$Exe = '',
  [string]$Scratch = ''
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if (-not $Exe) { $Exe = $(& "$PSScriptRoot\lib\DefaultEngineExe.ps1") }
$ownScratch = -not $Scratch
if ($ownScratch) { $Scratch = Join-Path $env:TEMP "datamod1-run-$PID" }
[IO.Directory]::CreateDirectory($Scratch) | Out-Null
$script:fail = 0; $script:pass = 0
function Check([string]$name, [bool]$ok, [string]$detail = '') {
  if ($ok) { $script:pass++; Write-Host "PASS  $name" } else { $script:fail++; Write-Host "FAIL  $name  $detail" -ForegroundColor Red }
}
function Run-Engine([string[]]$a) {
  $out = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>&1 | ForEach-Object { "$_" } } | Out-String
  [pscustomobject]@{ Code = $LASTEXITCODE; Text = $out }
}
function Json-Of([string[]]$a) {
  $r = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>$null | Out-String }
  try { return ($r | ConvertFrom-Json | ForEach-Object { $_ }) } catch { return $null }
}
function Leaf([string]$p) { if ($p) { [IO.Path]::GetFileName($p) } else { '' } }
function Names($rows, [string]$prop) { @($rows | ForEach-Object { "$($_.$prop)" }) -join ',' }

try {
  $fx = Join-Path $Scratch 'fx'
  if (Test-Path $fx) { [IO.Directory]::Delete($fx, $true) }
  [IO.Directory]::CreateDirectory($fx) | Out-Null
  Get-ChildItem (Join-Path $repo 'tests\fixtures\v167\DATAMOD1') -File | ForEach-Object { Copy-Item $_.FullName (Join-Path $fx $_.Name) }
  $db = Join-Path $fx 'fx.sqlite'
  $ix = Run-Engine @('index', $fx, '--db', $db)
  Check 'setup: fixture indexed' (($ix.Code -eq 0) -and (Test-Path $db)) $ix.Text

  # ---- G1 usages
  $u1 = Json-Of @('usages', '--name', 'qryCust', '--db', $db, '--json')
  $u1rows = @($u1.dfm_bindings)
  Check 'U1 usages qryCust (project): 3 dfm bindings in DmMain/FrmCust/FrmOther' (($u1rows.Count -eq 3) -and
    ((@($u1rows | ForEach-Object { Leaf $_.file }) -join ',') -eq 'DmMain.dfm,FrmCust.dfm,FrmOther.dfm')) "got $($u1rows.Count): $(@($u1rows | ForEach-Object { Leaf $_.file }) -join ',')"
  $u2 = Json-Of @('usages', '--name', 'DmMain.TdmMain.qryCust', '--db', $db, '--json')
  $u2rows = @($u2.dfm_bindings)
  Check 'U2 usages DmMain.TdmMain.qryCust (symbol): 2, the FrmOther homonym left out' (($u2rows.Count -eq 2) -and
    -not (@($u2rows | Where-Object { (Leaf $_.file) -eq 'FrmOther.dfm' }).Count)) "got $($u2rows.Count)"
  Check 'U2 positive control: the FrmOther binding exists at project scope' (@($u1rows | Where-Object { (Leaf $_.file) -eq 'FrmOther.dfm' -and $_.object -eq 'dsLocal' }).Count -eq 1)
  $u3 = Json-Of @('usages', '--name', 'dmMain', '--db', $db, '--json')
  $u3rows = @($u3.dfm_bindings)
  Check 'U3 usages dmMain: 4 cross-file dfm bindings' (($u3rows.Count -eq 4) -and (@($u3rows | Where-Object { $_.cross_file -eq $true }).Count -eq 4)) "got $($u3rows.Count): $(Names $u3rows 'value')"
  $u4 = Json-Of @('usages', '--name', 'conn', '--db', $db, '--json')
  Check 'U4 usages conn: 6 dfm bindings' (@($u4.dfm_bindings).Count -eq 6) "got $(@($u4.dfm_bindings).Count)"
  $u5 = Json-Of @('usages', '--name', 'qryUnused', '--db', $db, '--json')
  Check 'U5 usages qryUnused: 0 dfm bindings (key present)' (($null -ne $u5) -and ($u5.PSObject.Properties.Name -contains 'dfm_bindings') -and (@($u5.dfm_bindings).Count -eq 0))
  Check 'U6 a string Hint = ''qryCust'' is not a binding' (-not (@($u1rows | Where-Object { (Leaf $_.file) -eq 'FrmCust.dfm' -and $_.line -eq 13 }).Count))
  $u7 = Run-Engine @('usages', '--name', 'qryCust', '--db', $db)
  Check 'U7 usages text: "dfm bindings: 3" on its own line, counts line unchanged' (($u7.Text -match '(?m)^\s+dfm bindings: 3\s*$') -and
    ($u7.Text -match '(?m)^\s+reads: \d+  writes: \d+  calls: \d+  types: \d+  attributes: \d+  events: \d+  raises: \d+  handles: \d+\s*$')) $u7.Text

  # ---- G1 impact
  $i1 = Json-Of @('impact', '--qname', 'DmMain.TdmMain.qryCust', '--db', $db, '--format', 'json')
  Check 'I1 impact qryCust --json: dfm_bindings 2 in 2 files' ((@($i1.dfm_bindings).Count -eq 2) -and ($i1.dfm_files -eq 2)) "got $(@($i1.dfm_bindings).Count)/$($i1.dfm_files)"
  $i2 = Run-Engine @('impact', '--qname', 'DmMain.TdmMain.dsCust', '--db', $db)
  Check 'I2 impact dsCust: exit 0 with "dfm bindings: 1 in 1 .dfm file(s)"' (($i2.Code -eq 0) -and ($i2.Text -match 'dfm bindings: 1 in 1 \.dfm file\(s\)')) "exit $($i2.Code): $($i2.Text)"
  $i3 = Run-Engine @('impact', '--qname', 'DmMain.TdmMain.qryUnused', '--db', $db)
  Check 'I3 impact qryUnused: exit 1, (no callers)' (($i3.Code -eq 1) -and ($i3.Text -match '\(no callers\)') -and ($i3.Text -notmatch 'dfm bindings')) "exit $($i3.Code)"

  # ---- D1 datamodule report
  $r = Json-Of @('datamodule', 'report', 'dmMain', '--db', $db, '--json')
  $c = $r.counts
  Check 'R1 DmMain: module, data_module, role counts' (($r.module.name -eq 'dmMain') -and ($r.module.class -eq 'TdmMain') -and ($r.module.data_module -eq $true) -and
    ($c.dataset -eq 3) -and ($c.datasource -eq 1) -and ($c.field -eq 1) -and ($c.connection -eq 1) -and ($c.transaction -eq 1) -and ($c.update -eq 1)) ($c | ConvertTo-Json -Compress)
  $conn = @($r.connections | Where-Object { $_.name -eq 'conn' })
  $trn = @($r.transactions | Where-Object { $_.name -eq 'trn' })
  Check 'R2 groups: conn -> 5 members, trn -> qryCust' ((@($r.connections).Count -eq 1) -and (($conn[0].members -join ',') -eq 'trn,qryCust,updCust,qryOrders,qryUnused') -and
    (@($r.transactions).Count -eq 1) -and (($trn[0].members -join ',') -eq 'qryCust')) "conn=$($conn[0].members -join ',') trn=$($trn[0].members -join ',')"
  $q = @($r.components | Where-Object { $_.name -eq 'qryCust' })[0]
  Check 'R3 qryCust: tables, fields, update object, event, code ops, dfm local + inbound' (($q.tables -join ',') -eq 'CUST' -and $q.fields -eq 1 -and $q.update_object -eq 'updCust' -and
    (@($q.events | Where-Object { $_.event -eq 'BeforePost' -and $_.handler -eq 'qryCustBeforePost' }).Count -eq 1) -and
    ((Names $q.code_ops 'op') -eq 'Open,Post,ApplyUpdates') -and (@($q.code_ops | Where-Object { (Leaf $_.file) -ne 'FrmCust.pas' }).Count -eq 0) -and
    ((Names $q.dfm_local 'object') -eq 'dsCust') -and ((Names $q.dfm_inbound 'object') -eq 'dsForm')) ($q | ConvertTo-Json -Compress -Depth 4)
  $o = @($r.components | Where-Object { $_.name -eq 'qryOrders' })[0]
  Check 'R4 qryOrders: Close, Open in DmMain.pas; inbound dsOrd' (((Names $o.code_ops 'op') -eq 'Close,Open') -and
    (@($o.code_ops | Where-Object { (Leaf $_.file) -ne 'DmMain.pas' }).Count -eq 0) -and ((Names $o.dfm_inbound 'object') -eq 'dsOrd')) ($o.code_ops | ConvertTo-Json -Compress)
  Check 'R5 unused = qryUnused only' ((@($r.unused) -join ',') -eq 'qryUnused') (@($r.unused) -join ',')
  $cc = (@($r.consumers.code | ForEach-Object { "$(Leaf $_.file)=$($_.sites)" }) | Sort-Object) -join ','
  $cd = (@($r.consumers.dfm | ForEach-Object { "$(Leaf $_.file)=$($_.sites)" }) | Sort-Object) -join ','
  Check 'R6 consumers: code DataModFx.dpr=1,FrmCust.pas=4; dfm DmOther.dfm=2,FrmCust.dfm=2' (($cc -eq 'DataModFx.dpr=1,FrmCust.pas=4') -and ($cd -eq 'DmOther.dfm=2,FrmCust.dfm=2')) "code=$cc dfm=$cd"
  $ro = Json-Of @('datamodule', 'report', 'DmOther', '--db', $db, '--json')
  Check 'R7 links out: DmOther 2 (dmMain.conn, dmMain.dsCust), DmMain 0' (((Names $ro.links_out 'value') -eq 'dmMain.conn,dmMain.dsCust') -and (@($r.links_out).Count -eq 0)) (Names $ro.links_out 'value')
  $rc = Json-Of @('datamodule', 'report', 'TdmMain', '--db', $db, '--json')
  $ru = Json-Of @('datamodule', 'report', 'DmMain', '--db', $db, '--json')
  Check 'R8 class and unit name find the same module' (("$($r.module.dfm)" -ne '') -and ($rc.module.dfm -eq $r.module.dfm) -and ($ru.module.dfm -eq $r.module.dfm) -and ($rc.counts.components -eq $c.components))
  $rf = Json-Of @('datamodule', 'report', 'frmOther', '--db', $db, '--json')
  $fq = @($rf.components | Where-Object { $_.name -eq 'qryCust' })[0]
  Check 'R9 FrmOther: a form; its qryCust bound locally only' (($rf.module.data_module -eq $false) -and ((Names $fq.dfm_local 'object') -eq 'dsLocal') -and (@($fq.dfm_inbound).Count -eq 0))
  $rt = Run-Engine @('datamodule', 'report', 'dmMain', '--db', $db)
  Check 'R10 text report: unused 1 + the qryUnused line' (($rt.Code -eq 0) -and ($rt.Text -match 'unused \([^)]*\): 1') -and ($rt.Text -match '(?m)^\s+qryUnused \(TFDQuery\)')) $rt.Text
  $e1 = Run-Engine @('datamodule', 'report', 'dmNothing', '--db', $db)
  Check 'E1 unknown module: exit 1' ($e1.Code -eq 1) "exit $($e1.Code)"
  $e2 = Run-Engine @('datamodule', '--db', $db)
  Check 'E2 no sub-verb: exit 2' ($e2.Code -eq 2) "exit $($e2.Code)"
  $e3 = Run-Engine @('datamodule', 'report', 'dmMain', '--db', $db, '--bogus')
  Check 'E3 unknown flag: exit 3' ($e3.Code -eq 3) "exit $($e3.Code)"
}
finally {
  if ($ownScratch -and (Test-Path $Scratch)) { try { [IO.Directory]::Delete($Scratch, $true) } catch { Write-Host "note: scratch left: $Scratch" } }
}
Write-Host ("DATAMOD1: {0} pass, {1} fail" -f $script:pass, $script:fail)
if ($script:fail -gt 0) { exit 1 } else { exit 0 }
