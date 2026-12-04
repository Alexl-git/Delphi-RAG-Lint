# Acceptance runner for lane CH1b (1.65): `ask field-journey`, one page per database column.
#
# Usage: run_v165_CH1b_field_journey.ps1 -Exe <drag-lint.exe> [-ExpectRed] [-Scratch <dir>]
#   -ExpectRed : the engine is the BASE engine; the question must be refused as "unknown question"
#                (exit non-zero). Exit 0 = the RED is real. Without it the runner asserts the GREEN behaviour.
#
# GREEN assertions (fixture tests\fixtures\v165\CH1b, indexed into a DB under -Scratch), target ORDERS.STATUS:
#   dataset qryOrders (SQL ... FROM ORDERS) with persistent field qryOrdersSTATUS; tblCust (TableName CUSTOMERS)
#   also has a STATUS column and must stay OFF the journey.
#   controls: edtStatus (TDBEdit via FJData.dsOrders) and colStatus (grid column, data source on its view);
#   edtLoose binds STATUS through an undeclared data source (unresolved, drawn dashed); edtCustStatus is CUSTOMERS
#   (counted as OtherBindings, not drawn).
#   code: writers qryOrdersBeforePost + btnCloseClick (via the persistent field), reader ShowStatus (FieldByName on
#   qryOrders); TouchCustomer writes tblCust.STATUS (OtherAccesses, not drawn).
#   field event OnValidate -> qryOrdersSTATUSValidate.
#   save path: BeforePost -> qryOrdersBeforePost, btnCloseClick Post, SaveAll ApplyUpdates (tblCust.Post is not).
#   Meta: Datasets=1 PersistentFields=1 Controls=2 UnresolvedBindings=1 OtherBindings=1 Readers=1 Writers=2
#         OtherAccesses=1 FieldEvents=1 SaveSteps=3 SchemaColumn=false Hidden=0.
#   POSITIVE CONTROLS:
#     PC-1 variant: edtCustStatus bound through dsOrders -> Controls=3, OtherBindings=0;
#     PC-2 variant: tblCust TableName ORDERS -> Datasets=2, Writers=3, OtherAccesses=0, SaveSteps=3 (one row per
#          routine: SaveAll's row now names qryOrders.ApplyUpdates AND tblCust.Post);
#     PC-3 the pin comparer must REJECT the real stage table with one row changed;
#     PC-4 --cap 1 draws one control and one routine, Hidden=4 (2 controls + 2 routines), the csv keeps every row;
#     PC-5 a column nothing reaches (ORDERS.NOPE) is refused ("nothing in this index");
#     PC-6 a target without a table (STATUS) is refused ("TABLE.FIELD").
param(
  [Parameter(Mandatory)][string]$Exe,
  [switch]$ExpectRed,
  [string]$Scratch = ''
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if (-not $Scratch) { $Scratch = Join-Path $env:TEMP "ch1b-run-$PID" }
[IO.Directory]::CreateDirectory($Scratch) | Out-Null
$fail = 0; $pass = 0
function Check([string]$name, [bool]$ok, [string]$detail = '') {
  if ($ok) { $script:pass++; Write-Host "PASS  $name" } else { $script:fail++; Write-Host "FAIL  $name  $detail" -ForegroundColor Red }
}
function Run-Engine([string[]]$a) {
  $out = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>&1 | ForEach-Object { "$_" } } | Out-String
  [pscustomobject]@{ Code = $LASTEXITCODE; Text = $out }
}
function Index-Fixture([string]$dir, [string]$db) {
  if (Test-Path $db) { [IO.File]::Delete($db) }
  $r = Run-Engine @('index', $dir, '--db', $db)
  if ($r.Code -ne 0) { throw "index failed: $($r.Text)" }
}
function Ask([string]$db, [string]$out, [string]$target = 'ORDERS.STATUS', [string[]]$extra = @()) {
  Run-Engine (@('ask', 'field-journey', '--target', $target, '--db', $db, '--plain', '--out-root', $out) + $extra)
}
function Newest([string]$out, [string]$filter) {
  Get-ChildItem $out -Recurse -Filter $filter -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1
}
function Meta-Of([string]$out) {
  $m = Newest $out 'meta.json'
  if (-not $m) { return $null }
  (Get-Content $m.FullName -Raw | ConvertFrom-Json | ForEach-Object { $_ }).emitter
}
# the stage table: "stage:name" rows of field_journey.csv, sorted
function Read-Stages([string]$out) {
  $c = Newest $out 'field_journey.csv'
  if (-not $c) { return @() }
  @(Import-Csv $c.FullName | ForEach-Object { "$($_.stage):$($_.name)" } | Sort-Object)
}
function Same-Stages($got, $exp) { (($got -join '|') -eq ((@($exp) | Sort-Object) -join '|')) }

$fx = Join-Path $repo 'tests\fixtures\v165\CH1b'
$db = Join-Path $Scratch 'ch1b.sqlite'
Index-Fixture $fx $db

if ($ExpectRed) {
  $r = Ask $db (Join-Path $Scratch 'red')
  Check 'RED field-journey refused as unknown question' (($r.Code -ne 0) -and ($r.Text -match 'unknown question')) "exit=$($r.Code) $($r.Text)"
  Write-Host "RED: $pass pass, $fail fail"; exit $(if ($fail) { 1 } else { 0 })
}

$want = @('column:ORDERS.STATUS', 'dataset:qryOrders', 'field:qryOrdersSTATUS', 'control:edtStatus', 'control:colStatus',
  'unresolved-control:edtLoose', 'writer:FJData.TFJData.qryOrdersBeforePost', 'writer:FJForm.TFJForm.btnCloseClick',
  'reader:FJForm.TFJForm.ShowStatus', 'field-event:qryOrdersSTATUSValidate', 'save:qryOrdersBeforePost',
  'save:FJForm.TFJForm.btnCloseClick', 'save:FJData.TFJData.SaveAll')
$o1 = Join-Path $Scratch 'm1'
$r = Ask $db $o1
Check 'field-journey exits 0' ($r.Code -eq 0) $r.Text
$got = Read-Stages $o1
Check 'stage table equals the pinned journey' (Same-Stages $got $want) ($got -join ' ')
$e = Meta-Of $o1
$metaOk = $e -and $e.Datasets -eq 1 -and $e.PersistentFields -eq 1 -and $e.Controls -eq 2 -and $e.UnresolvedBindings -eq 1 -and
  $e.OtherBindings -eq 1 -and $e.Readers -eq 1 -and $e.Writers -eq 2 -and $e.OtherAccesses -eq 1 -and $e.FieldEvents -eq 1 -and
  $e.SaveSteps -eq 3 -and $e.SchemaColumn -eq $false -and $e.Hidden -eq 0
Check 'meta counts pinned' $metaOk ($e | ConvertTo-Json -Compress)
$dotFile = Newest $o1 '*.dot'
$dot = if ($dotFile) { Get-Content $dotFile.FullName -Raw } else { '' }
Check 'dot: CUSTOMERS rows stay off the page (edtCustStatus, tblCust, TouchCustomer)' (
  $dot -and ($dot -notmatch 'edtCustStatus') -and ($dot -notmatch 'tblCust') -and ($dot -notmatch 'TouchCustomer'))
Check 'dot: the unresolved binding is drawn dashed from the column' ($dot -match '(?m)^\s+col -> \w+:p\d+ \[[^\]]*style=dashed')
Check 'dot: 2 write edges (orange), 1 read edge (blue)' (
  ([regex]::Matches($dot, 'label="write"')).Count -eq 2 -and ([regex]::Matches($dot, 'label="read"')).Count -eq 1)
Check 'dot: control rows name the round-trip question for that control' ($dot -match 'ask round-trip --target FJForm\.edtStatus')
Check 'dot: the column node says no schema snapshot' ($dot -match 'no Firebird schema snapshot')
Check 'every drawn row is clickable' ($e -and $e.AllClickable -eq $true) ($e | ConvertTo-Json -Compress)

# PC-3: the comparer must reject a wrong table
$bad = @($want | Where-Object { $_ -ne 'reader:FJForm.TFJForm.ShowStatus' }) + 'writer:FJForm.TFJForm.ShowStatus'
Check 'PC-3 the stage comparer rejects the table with ShowStatus moved to writer' (-not (Same-Stages $got $bad))

# PC-4: the cap
$o2 = Join-Path $Scratch 'm2'
$r = Ask $db $o2 'ORDERS.STATUS' @('--cap', '1')
$e2 = Meta-Of $o2
Check 'PC-4 --cap 1: Hidden=4, the csv keeps all 13 rows' ($r.Code -eq 0 -and $e2.Hidden -eq 4 -and (Read-Stages $o2).Count -eq 13) ($e2 | ConvertTo-Json -Compress)

function New-Variant([string]$name, [scriptblock]$edit) {
  $d = Join-Path $Scratch $name; [IO.Directory]::CreateDirectory($d) | Out-Null
  Get-ChildItem $fx -File | ForEach-Object { Copy-Item $_.FullName (Join-Path $d $_.Name) -Force }
  & $edit $d
  $d
}
function Edit-File([string]$path, [string]$from, [string]$to) {
  $t = [IO.File]::ReadAllText($path)
  if (-not $t.Contains($from)) { throw "variant edit: '$from' not in $path" }
  [IO.File]::WriteAllText($path, $t.Replace($from, $to), [Text.Encoding]::ASCII)
}
# PC-1: edtCustStatus through dsOrders
$v1 = New-Variant 'fxv1' { param($d) Edit-File (Join-Path $d 'FJForm.dfm') 'DataSource = FJData.dsCust' 'DataSource = FJData.dsOrders' }
$dbv1 = Join-Path $Scratch 'ch1bv1.sqlite'; Index-Fixture $v1 $dbv1
$o3 = Join-Path $Scratch 'm3'; $null = Ask $dbv1 $o3
$e3 = Meta-Of $o3
Check 'PC-1 variant edtCustStatus via dsOrders: Controls=3, OtherBindings=0' ($e3 -and $e3.Controls -eq 3 -and $e3.OtherBindings -eq 0) ($e3 | ConvertTo-Json -Compress)
# PC-2: tblCust reads ORDERS
$v2 = New-Variant 'fxv2' { param($d) Edit-File (Join-Path $d 'FJData.dfm') "TableName = 'CUSTOMERS'" "TableName = 'ORDERS'" }
$dbv2 = Join-Path $Scratch 'ch1bv2.sqlite'; Index-Fixture $v2 $dbv2
$o4 = Join-Path $Scratch 'm4'; $null = Ask $dbv2 $o4
$e4 = Meta-Of $o4
$save4 = Import-Csv (Newest $o4 'field_journey.csv').FullName | Where-Object { $_.stage -eq 'save' -and $_.name -eq 'FJData.TFJData.SaveAll' }
Check 'PC-2 variant tblCust on ORDERS: Datasets=2, Writers=3, OtherAccesses=0, SaveSteps=3, SaveAll row names tblCust.Post' (
  $e4 -and $e4.Datasets -eq 2 -and $e4.Writers -eq 3 -and $e4.OtherAccesses -eq 0 -and $e4.SaveSteps -eq 3 -and
  $save4 -and $save4.detail -match 'tblCust\.Post') ($e4 | ConvertTo-Json -Compress)
# PC-5 / PC-6: refusals
$r = Ask $db (Join-Path $Scratch 'm5') 'ORDERS.NOPE'
Check 'PC-5 a column nothing reaches is refused' (($r.Code -ne 0) -and ($r.Text -match 'nothing in this index')) "exit=$($r.Code) $($r.Text)"
$r = Ask $db (Join-Path $Scratch 'm6') 'STATUS'
Check 'PC-6 a target without a table is refused' (($r.Code -ne 0) -and ($r.Text -match 'TABLE\.FIELD')) "exit=$($r.Code) $($r.Text)"

Write-Host "CH1b: $pass pass, $fail fail"
exit $(if ($fail) { 1 } else { 0 })