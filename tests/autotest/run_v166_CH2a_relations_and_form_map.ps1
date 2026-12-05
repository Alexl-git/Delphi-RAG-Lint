# Acceptance runner for lane CH2a (1.66): `ask table-relations` and `ask form-data-map`.
#
# Usage: run_v166_CH2a_relations_and_form_map.ps1 -Exe <drag-lint.exe> [-ExpectRed] [-Scratch <dir>]
#   -ExpectRed : the engine is the BASE engine; both questions must be refused as "unknown question" (exit
#                non-zero). Exit 0 = the RED is real. Without it the runner asserts the GREEN behaviour.
#
# Fixture tests\fixtures\v166\CH2a: ch2a_schema.sql (6 related tables + AUDITLOG, related to nothing), FDMData
# (data module) and FDMForm (form). The fixture is copied to <Scratch>\fx with its index at fx\_D-RAG\fx.sqlite
# and fx\_D-RAG\drag-lint-project.json naming fx\fx.dlrepo, built by repo init + seed-fb (the FKs) + read-dfm
# FDMData.dfm (the lookup field qryOrdersSTATUSNAME -> DESTTABLE STATUSES).
#
# table-relations (edges of table_relations.csv as kind:child>parent):
#   T1 project: fk ORDERS>CUSTOMERS, ORDER_LINES>ORDERS, ORDER_LINES>PRODUCTS, PRODUCTS>PRODGROUPS, lookup
#      ORDERS>STATUSES; Tables=6 ForeignKeys=4 Lookups=1; AUDITLOG not on the page.
#   T2 ORDERS (depth 1): tables ORDERS CUSTOMERS ORDER_LINES STATUSES; T3 ORDERS --depth 2 adds PRODUCTS only.
#   T4 TFDMForm: the form's dataset qryPick reads CUSTOMERS -> seeds CUSTOMERS, tables CUSTOMERS ORDERS,
#      FormDatasets=1 (clickable), DatasetsWithoutTable=1 (mtLocal).
#   POSITIVE CONTROLS: PC-T1 the edge comparer rejects the T1 set with one edge turned round; PC-T2 --cap 2 draws
#   2 tables, Hidden=4, the csv keeps all 5 edges; PC-T3 without a configured repository the question is refused
#   ("field repository"); PC-T4 an unknown target is refused; PC-T5 a schema without FK_ORD_CUST -> ForeignKeys=3.
# form-data-map (rows of form_data_map.csv as kind:name, edges as kind:from>to):
#   F1 FDMData: datasets qryOrders tblLines tblStatuses qryCycleA qryCycleB, data sources dsOrders dsLines dsCycleA
#      dsCycleB; master edges tblLines>dsOrders, qryCycleA>dsCycleB, qryCycleB>dsCycleA; lookup qryOrders>tblStatuses;
#      Cycles=1 CycleEdges=4 (drawn red), the master edge of tblLines is not red.
#   F2 TFDMForm (class name): controls edtStatus grdLines grdLocalView cboCust, external FDMData.dsOrders and
#      FDMData.dsLines (resolved to qryOrders / tblLines in their data module), list edge cboCust>dsPick.
#   POSITIVE CONTROLS: PC-F1 comparer rejects a changed set; PC-F2 variant without qryCycleB's MasterSource ->
#   Cycles=0 CycleEdges=0; PC-F3 --cap 1 draws one control, Hidden=3, the csv keeps all 4; PC-F4 an unknown form
#   is refused.
param(
  [Parameter(Mandatory)][string]$Exe,
  [switch]$ExpectRed,
  [string]$Scratch = ''
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if (-not $Scratch) { $Scratch = Join-Path $env:TEMP "ch2a-run-$PID" }
[IO.Directory]::CreateDirectory($Scratch) | Out-Null
$fail = 0; $pass = 0
function Check([string]$name, [bool]$ok, [string]$detail = '') {
  if ($ok) { $script:pass++; Write-Host "PASS  $name" } else { $script:fail++; Write-Host "FAIL  $name  $detail" -ForegroundColor Red }
}
function Run-Engine([string[]]$a) {
  $out = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>&1 | ForEach-Object { "$_" } } | Out-String
  [pscustomobject]@{ Code = $LASTEXITCODE; Text = $out }
}
function Edit-File([string]$path, [string]$from, [string]$to) {
  $t = [IO.File]::ReadAllText($path)
  if (-not $t.Contains($from)) { throw "variant edit: '$from' not in $path" }
  [IO.File]::WriteAllText($path, $t.Replace($from, $to), [Text.Encoding]::ASCII)
}
$fxSrc = Join-Path $repo 'tests\fixtures\v166\CH2a'
# a copy of the fixture with its index in _D-RAG and a repository the project json names; $edit changes the copy
function New-Project([string]$name, [scriptblock]$edit = $null, [bool]$withRepo = $true) {
  $d = Join-Path $Scratch $name
  if (Test-Path $d) { [IO.Directory]::Delete($d, $true) }
  [IO.Directory]::CreateDirectory((Join-Path $d '_D-RAG')) | Out-Null
  Get-ChildItem $fxSrc -File | ForEach-Object { Copy-Item $_.FullName (Join-Path $d $_.Name) -Force }
  if ($edit) { & $edit $d }
  $db = Join-Path $d "_D-RAG\$name.sqlite"
  $r = Run-Engine @('index', $d, '--db', $db)
  if ($r.Code -ne 0) { throw "index failed: $($r.Text)" }
  if ($withRepo) {
    $rp = Join-Path $d "$name.dlrepo"
    $null = Run-Engine @('repo', 'init', '--repo', $rp)
    $s = Run-Engine @('repo', 'seed-fb', '--ddl', (Join-Path $d 'ch2a_schema.sql'), '--repo', $rp, '--apply')
    if ($s.Code -ne 0) { throw "seed-fb failed: $($s.Text)" }
    $s = Run-Engine @('repo', 'read-dfm', '--dfm', (Join-Path $d 'FDMData.dfm'), '--direction', 'dfm-to-repo', '--repo', $rp, '--apply')
    if ($s.Code -ne 0) { throw "read-dfm failed: $($s.Text)" }
    [IO.File]::WriteAllText((Join-Path $d '_D-RAG\drag-lint-project.json'), "{ `"fieldRepository`": `"$name.dlrepo`" }", [Text.Encoding]::ASCII)
  }
  $db
}
function Ask([string]$q, [string]$db, [string]$out, [string]$target, [string[]]$extra = @()) {
  Run-Engine (@('ask', $q, '--target', $target, '--db', $db, '--plain', '--out-root', $out) + $extra)
}
function Newest([string]$out, [string]$filter) {
  Get-ChildItem $out -Recurse -Filter $filter -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1
}
function Meta-Of([string]$out) {
  $m = Newest $out 'meta.json'
  if (-not $m) { return $null }
  (Get-Content $m.FullName -Raw | ConvertFrom-Json | ForEach-Object { $_ }).emitter
}
function Dot-Of([string]$out) { $f = Newest $out '*.dot'; if ($f) { Get-Content $f.FullName -Raw } else { '' } }
# csv rows: row=node|table -> "kind:name"; row=edge -> "kind:name>target"
function Read-Keys([string]$out, [string]$csv, [string]$row) {
  $c = Newest $out $csv
  if (-not $c) { return @() }
  @(Import-Csv $c.FullName | Where-Object { $_.row -eq $row } | ForEach-Object {
      if ($row -eq 'edge') { "$($_.kind):$($_.name)>$($_.target)" } else { "$($_.kind):$($_.name)" } } | Sort-Object)
}
function Same([object[]]$got, [object[]]$exp) { (($got -join '|') -eq ((@($exp) | Sort-Object) -join '|')) }
function Js($o) { $o | ConvertTo-Json -Compress }

$db = New-Project 'fx'

if ($ExpectRed) {
  $r = Ask 'table-relations' $db (Join-Path $Scratch 'red1') 'project'
  Check 'RED table-relations refused as unknown question' (($r.Code -ne 0) -and ($r.Text -match 'unknown question')) "exit=$($r.Code) $($r.Text)"
  $r = Ask 'form-data-map' $db (Join-Path $Scratch 'red2') 'FDMData'
  Check 'RED form-data-map refused as unknown question' (($r.Code -ne 0) -and ($r.Text -match 'unknown question')) "exit=$($r.Code) $($r.Text)"
  Write-Host "RED: $pass pass, $fail fail"; exit $(if ($fail) { 1 } else { 0 })
}

# ---------------------------------------------------------------- table-relations
$wantT1 = @('fk:ORDERS>CUSTOMERS', 'fk:ORDER_LINES>ORDERS', 'fk:ORDER_LINES>PRODUCTS', 'fk:PRODUCTS>PRODGROUPS', 'lookup:ORDERS>STATUSES')
$o = Join-Path $Scratch 't1'
$r = Ask 'table-relations' $db $o 'project'
Check 'T1 table-relations project exits 0' ($r.Code -eq 0) $r.Text
$gotT1 = Read-Keys $o 'table_relations.csv' 'edge'
Check 'T1 edge set equals the pinned schema relations' (Same $gotT1 $wantT1) ($gotT1 -join ' ')
$e = Meta-Of $o
Check 'T1 meta Tables=6 ForeignKeys=4 Lookups=1 Hidden=0' ($e -and $e.Tables -eq 6 -and $e.ForeignKeys -eq 4 -and $e.Lookups -eq 1 -and $e.Hidden -eq 0) (Js $e)
$dot = Dot-Of $o
Check 'T1 dot: AUDITLOG (no relation) is not on the page' ($dot -and ($dot -notmatch 'AUDITLOG'))
Check 'T1 dot: the lookup edge is dotted and labelled with its field' ($dot -match '"ORDERS" -> "STATUSES" \[[^\]]*style=dotted[^\]]*STATUSNAME')
Check 'T1 dot: an FK edge names its constraint' ($dot -match '"ORDERS" -> "CUSTOMERS" \[[^\]]*FK_ORD_CUST')
Check 'PC-T1 the edge comparer rejects the set with one edge turned round' (-not (Same $gotT1 (@($wantT1 | Where-Object { $_ -ne 'fk:ORDERS>CUSTOMERS' }) + 'fk:CUSTOMERS>ORDERS')))

$o = Join-Path $Scratch 't2'
$r = Ask 'table-relations' $db $o 'ORDERS'
$tt = Read-Keys $o 'table_relations.csv' 'table'
Check 'T2 ORDERS depth 1: seed ORDERS, neighbours CUSTOMERS ORDER_LINES STATUSES' ($r.Code -eq 0 -and (Same $tt @('seed:ORDERS', 'neighbour:CUSTOMERS', 'neighbour:ORDER_LINES', 'neighbour:STATUSES'))) "$($tt -join ' ') $($r.Text)"
$o = Join-Path $Scratch 't3'
$r = Ask 'table-relations' $db $o 'orders' @('--depth', '2')
$tt = Read-Keys $o 'table_relations.csv' 'table'
Check 'T3 orders (any case) --depth 2 adds PRODUCTS, not PRODGROUPS' ($r.Code -eq 0 -and (Same $tt @('seed:ORDERS', 'neighbour:CUSTOMERS', 'neighbour:ORDER_LINES', 'neighbour:STATUSES', 'neighbour:PRODUCTS'))) "$($tt -join ' ') $($r.Text)"

$o = Join-Path $Scratch 't4'
$r = Ask 'table-relations' $db $o 'TFDMForm'
$tt = Read-Keys $o 'table_relations.csv' 'table'
$e = Meta-Of $o
Check 'T4 form TFDMForm: seed CUSTOMERS (qryPick), neighbour ORDERS' ($r.Code -eq 0 -and (Same $tt @('seed:CUSTOMERS', 'neighbour:ORDERS'))) "$($tt -join ' ') $($r.Text)"
Check 'T4 meta FormDatasets=1 DatasetsWithoutTable=1, every row clickable' ($e -and $e.FormDatasets -eq 1 -and $e.DatasetsWithoutTable -eq 1 -and $e.AllClickable -eq $true) (Js $e)
Check 'T4 dot: qryPick is linked to its table node' ((Dot-Of $o) -match '-> "CUSTOMERS" \[[^\]]*style=dashed')

$o = Join-Path $Scratch 't5'
$r = Ask 'table-relations' $db $o 'project' @('--cap', '2')
$e = Meta-Of $o
Check 'PC-T2 --cap 2: Hidden=4, the csv keeps all 5 edges' ($r.Code -eq 0 -and $e.Hidden -eq 4 -and (Read-Keys $o 'table_relations.csv' 'edge').Count -eq 5) (Js $e)
$r = Ask 'table-relations' $db (Join-Path $Scratch 't6') 'NOSUCHTHING'
Check 'PC-T4 an unknown target is refused' (($r.Code -ne 0) -and ($r.Text -match 'NOSUCHTHING')) $r.Text
$dbNoRepo = New-Project 'norepo' $null $false
$r = Ask 'table-relations' $dbNoRepo (Join-Path $Scratch 't7') 'project'
Check 'PC-T3 without a configured repository the question is refused' (($r.Code -ne 0) -and ($r.Text -match 'field repository')) $r.Text
$dbV = New-Project 'nofk' { param($d) Edit-File (Join-Path $d 'ch2a_schema.sql') ',
  CONSTRAINT FK_ORD_CUST FOREIGN KEY (CUSTID) REFERENCES CUSTOMERS (CUSTID));' ');' }
$o = Join-Path $Scratch 't8'
$null = Ask 'table-relations' $dbV $o 'project'
$e = Meta-Of $o
Check 'PC-T5 schema without FK_ORD_CUST: ForeignKeys=3' ($e -and $e.ForeignKeys -eq 3) (Js $e)

# ---------------------------------------------------------------- form-data-map
$wantF1n = @('dataset:qryOrders', 'dataset:tblLines', 'dataset:tblStatuses', 'dataset:qryCycleA', 'dataset:qryCycleB',
  'datasource:dsOrders', 'datasource:dsLines', 'datasource:dsCycleA', 'datasource:dsCycleB')
$wantF1e = @('dataset:dsOrders>qryOrders', 'dataset:dsLines>tblLines', 'dataset:dsCycleA>qryCycleA', 'dataset:dsCycleB>qryCycleB',
  'master:tblLines>dsOrders', 'master:qryCycleA>dsCycleB', 'master:qryCycleB>dsCycleA', 'lookup:qryOrders>tblStatuses')
$o = Join-Path $Scratch 'f1'
$r = Ask 'form-data-map' $db $o 'FDMData'
Check 'F1 form-data-map FDMData exits 0' ($r.Code -eq 0) $r.Text
$n = Read-Keys $o 'form_data_map.csv' 'node'; $g = Read-Keys $o 'form_data_map.csv' 'edge'
Check 'F1 node set pinned' (Same $n $wantF1n) ($n -join ' ')
Check 'F1 edge set pinned' (Same $g $wantF1e) ($g -join ' ')
$e = Meta-Of $o
Check 'F1 meta Datasets=5 DataSources=4 MasterDetail=3 Lookups=1 Cycles=1 CycleEdges=4 Controls=0' ($e -and $e.Datasets -eq 5 -and
  $e.DataSources -eq 4 -and $e.MasterDetail -eq 3 -and $e.Lookups -eq 1 -and $e.Cycles -eq 1 -and $e.CycleEdges -eq 4 -and $e.Controls -eq 0) (Js $e)
$dot = Dot-Of $o
Check 'F1 dot: exactly 4 edges drawn red (the cycle)' (([regex]::Matches($dot, 'color="#B42318", penwidth=2.4')).Count -eq 4) $dot
Check 'F1 every drawn row is clickable' ($e -and $e.AllClickable -eq $true) (Js $e)
Check 'PC-F1 the edge comparer rejects the set with the lookup edge moved' (-not (Same $g (@($wantF1e | Where-Object { $_ -ne 'lookup:qryOrders>tblStatuses' }) + 'lookup:qryOrders>tblLines')))

$wantF2n = @('dataset:mtLocal', 'dataset:qryPick', 'datasource:dsLocal', 'datasource:dsPick', 'control:edtStatus', 'control:grdLines',
  'control:grdLocalView', 'control:cboCust', 'external:FDMData.dsOrders', 'external:FDMData.dsLines')
$wantF2e = @('dataset:dsLocal>mtLocal', 'dataset:dsPick>qryPick', 'bind:edtStatus>FDMData.dsOrders', 'bind:grdLines>FDMData.dsLines',
  'bind:grdLocalView>dsLocal', 'bind:cboCust>dsLocal', 'list:cboCust>dsPick')
$o = Join-Path $Scratch 'f2'
$r = Ask 'form-data-map' $db $o 'TFDMForm'
$n = Read-Keys $o 'form_data_map.csv' 'node'; $g = Read-Keys $o 'form_data_map.csv' 'edge'
Check 'F2 TFDMForm node set pinned' ($r.Code -eq 0 -and (Same $n $wantF2n)) "$($n -join ' ') $($r.Text)"
Check 'F2 TFDMForm edge set pinned' (Same $g $wantF2e) ($g -join ' ')
$e = Meta-Of $o
Check 'F2 meta Controls=4 External=2 Lookups=1 Cycles=0' ($e -and $e.Controls -eq 4 -and $e.External -eq 2 -and $e.Lookups -eq 1 -and $e.Cycles -eq 0) (Js $e)
$csv = Import-Csv (Newest $o 'form_data_map.csv').FullName
$ext = $csv | Where-Object { $_.row -eq 'node' -and $_.name -eq 'FDMData.dsOrders' }
Check 'F2 external FDMData.dsOrders resolved to qryOrders in its data module' ($ext -and $ext.detail -match 'qryOrders') (Js $ext)
$view = $csv | Where-Object { $_.row -eq 'node' -and $_.name -eq 'grdLocalView' }
Check 'F2 the grid view row counts its 2 bound columns' ($view -and $view.detail -match '2 column') (Js $view)

$dbC = New-Project 'nocycle' { param($d) Edit-File (Join-Path $d 'FDMData.dfm') "    MasterSource = dsCycleA`r`n" '' }
$o = Join-Path $Scratch 'f3'
$null = Ask 'form-data-map' $dbC $o 'FDMData'
$e = Meta-Of $o
Check 'PC-F2 variant without qryCycleB.MasterSource: Cycles=0 CycleEdges=0 MasterDetail=2' ($e -and $e.Cycles -eq 0 -and $e.CycleEdges -eq 0 -and $e.MasterDetail -eq 2) (Js $e)
$o = Join-Path $Scratch 'f4'
$r = Ask 'form-data-map' $db $o 'FDMForm' @('--cap', '1')
$e = Meta-Of $o
Check 'PC-F3 --cap 1: Hidden=3, the csv keeps all 4 controls' ($r.Code -eq 0 -and $e.Hidden -eq 3 -and
  @((Read-Keys $o 'form_data_map.csv' 'node') | Where-Object { $_ -like 'control:*' }).Count -eq 4) (Js $e)
$r = Ask 'form-data-map' $db (Join-Path $Scratch 'f5') 'NoSuchForm'
Check 'PC-F4 an unknown form is refused' (($r.Code -ne 0) -and ($r.Text -match 'NoSuchForm')) $r.Text

Write-Host "GREEN: $pass pass, $fail fail"
exit $(if ($fail) { 1 } else { 0 })