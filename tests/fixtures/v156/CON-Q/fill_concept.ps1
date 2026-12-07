# fill_concept.ps1 -- v156 CON-Q: hand-fills the concept_* tables (design 2.2) of an indexed copy of
# the app folder so that `query --concept` can be tested before the copy step of lane CON-I exists.
# Replaces fill_concept.py (no python; the engine's sqlite3.dll through tests\autotest\SqliteHelper.ps1).
# usage: pwsh -NoProfile -File fill_concept.ps1 -DbFile <db> -RepoFile <repo file> -Variant app|norepo|manyid|missing -SqliteDll <sqlite3.dll>
# Scratch DB only. Prints "filled <variant>"; exit 1 on any failure.
param(
  [Parameter(Mandatory)][string]$DbFile,
  [Parameter(Mandatory)][string]$RepoFile,
  [Parameter(Mandatory)][ValidateSet('app', 'norepo', 'manyid', 'missing')][string]$Variant,
  [Parameter(Mandatory)][string]$SqliteDll
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\..\..\autotest\SqliteHelper.ps1')
Initialize-DlSqlite -Dll $SqliteDll

function Q([string]$s) { "'" + $s.Replace("'", "''") + "'" }
function N($v) { if ($null -eq $v) { 'NULL' } else { [string]$v } }
function Get-FileRow([string]$Name) {
  $r = @(Get-DlSqliteRows $DbFile ("SELECT id, path FROM files WHERE lower(path) LIKE " + (Q ('%' + $Name.ToLowerInvariant()))))
  if ($r.Count -eq 0) { throw "no files row: $Name" }
  $r[0]
}
function Get-LineOf([string]$Path, [string]$Marker, [int]$Nth = 1) {
  $seen = 0; $number = 0
  foreach ($text in [IO.File]::ReadLines($Path)) {
    $number++
    if ($text.Contains($Marker)) { $seen++; if ($seen -eq $Nth) { return $number } }
  }
  throw "marker not found: $Marker"
}
function Get-SymbolId([string]$QnameTail) {
  $r = @(Get-DlSqliteRows $DbFile ("SELECT id FROM symbols WHERE qualified_name LIKE " + (Q ('%' + $QnameTail)) + " ORDER BY id LIMIT 1"))
  if ($r.Count -eq 0) { throw "no symbol: $QnameTail" }
  $r[0]['id']
}

$dfmRow = Get-FileRow 'uMain.dfm'; $dfmId = $dfmRow['id']; $dfm = $dfmRow['path']
$pasRow = Get-FileRow 'uMain.pas'; $pasId = $pasRow['id']; $pas = $pasRow['path']
$toolsRow = Get-FileRow 'uTools.pas'; $toolsId = $toolsRow['id']; $tools = $toolsRow['path']

$sql = New-Object System.Collections.Generic.List[string]
$sql.Add('BEGIN')
foreach ($table in 'concept_links', 'concept_texts', 'concept_fields', 'repo_copy') { $sql.Add("DELETE FROM $table") }

if ($Variant -in 'app', 'manyid') {
  $stamp = 1795000000
  [IO.File]::SetLastWriteTimeUtc($RepoFile, [DateTimeOffset]::FromUnixTimeSeconds($stamp).UtcDateTime)
  $size = ([IO.FileInfo]$RepoFile).Length
  $sql.Add("INSERT INTO repo_copy (id, state, repo_path, repo_sha256, repo_size, repo_mtime_unix, repo_schema_version, copied_at_unix, checked_at_unix, copy_format, derived_format, derived_at_unix) VALUES (1, 'copied', $(Q $RepoFile), 'x', $size, $stamp, 5, $stamp, $stamp, 1, 1, $stamp)")
  $fields = [System.Collections.Generic.List[object[]]]::new()
  foreach ($f in @(
      @('CUSTOMERS', '', '', ''), @('CUSTOMERS', 'ID', '', 'INTEGER'),
      @('CUSTOMERS', 'NAME', 'Customer name', 'VARCHAR(40)'),
      @('CUSTOMERS', 'CREDIT_LIMIT', 'Credit limit', 'DECFLOAT(16)'), @('CUSTOMERS', 'NOTES', '', 'BLOB'),
      @('SUPPLIERS', '', '', ''), @('SUPPLIERS', 'ID', '', 'INTEGER'),
      @('SUPPLIERS', 'NAME', 'Supplier name', 'VARCHAR(40)'),
      @('ACCOUNTS', '', '', ''), @('ACCOUNTS', 'MAX_CREDIT', 'Limit of the credit', 'DECFLOAT(16)'))) { $fields.Add($f) }
  if ($Variant -eq 'manyid') { foreach ($n in 1..6) { $fields.Add(@("T$n", '', '', '')); $fields.Add(@("T$n", 'ID', '', 'INTEGER')) } }
  foreach ($f in $fields) { $sql.Add("INSERT INTO concept_fields (table_name, field_name, caption, type_text) VALUES ($(Q $f[0]), $(Q $f[1]), $(Q $f[2]), $(Q $f[3]))") }
  foreach ($t in @(
      @('caption', 'CUSTOMERS', 'NAME', 'Customer name'),
      @('description', 'CUSTOMERS', 'NAME', 'Legal name of the buyer'),
      @('caption', 'CUSTOMERS', 'CREDIT_LIMIT', 'Credit limit'),
      @('caption', 'SUPPLIERS', 'NAME', 'Supplier name'),
      @('caption', 'ACCOUNTS', 'MAX_CREDIT', 'Limit of the credit'),
      @('table-description', 'CUSTOMERS', '', 'Buyers of the shop'))) {
    $sql.Add("INSERT INTO concept_texts (place, text_kind, table_name, field_name, text) VALUES ('repository', $(Q $t[0]), $(Q $t[1]), $(Q $t[2]), $(Q $t[3]))")
  }
} else {
  $state = if ($Variant -eq 'missing') { 'missing' } else { 'not-configured' }
  $rp = if ($Variant -eq 'missing') { $RepoFile } else { '' }
  $sql.Add("INSERT INTO repo_copy (id, state, repo_path) VALUES (1, $(Q $state), $(Q $rp))")
}

foreach ($t in @(
    @('display-label', 'CUSTOMERS', 'NAME', 'Client name', 2),
    @('grid-caption', 'CUSTOMERS', 'NAME', 'Cust. name', 1),
    @('hint', 'CUSTOMERS', 'NAME', 'Type the legal name here', 1),
    @('display-label', '', 'PHONE', 'Phone number', 1))) {
  $sql.Add("INSERT INTO concept_texts (place, text_kind, table_name, field_name, text, uses) VALUES ('project', $(Q $t[0]), $(Q $t[1]), $(Q $t[2]), $(Q $t[3]), $($t[4]))")
}

$saveId = Get-SymbolId 'TfrmMain.Save'
$copyId = Get-SymbolId 'uTools.CopyName'
# link_kind, confidence, table, field, file_id, line, form_name, form_class, component, dataset, symbol_id, enclosing_symbol_id, via, caption
$rows = [System.Collections.Generic.List[object[]]]::new()
$rows.Add(@('persistent-field', 'resolved', 'CUSTOMERS', 'NAME', $dfmId, (Get-LineOf $dfm 'qryCustomersNAME'), 'frmMain', 'TfrmMain', 'qryCustomersNAME', 'qryCustomers', (Get-SymbolId 'TfrmMain.qryCustomersNAME'), $null, 'sql', 'Client name'))
$rows.Add(@('grid-column', 'resolved', 'CUSTOMERS', 'NAME', $dfmId, (Get-LineOf $dfm 'colName'), 'frmMain', 'TfrmMain', 'colName', 'qryCustomers', $null, $null, 'repo-grid', 'Cust. name'))
$rows.Add(@('edit-control', 'resolved', 'CUSTOMERS', 'NAME', $dfmId, (Get-LineOf $dfm 'edName'), 'frmMain', 'TfrmMain', 'edName', 'qryCustomers', $null, $null, 'sql', ''))
$rows.Add(@('persistent-field', 'resolved', 'SUPPLIERS', 'NAME', $dfmId, (Get-LineOf $dfm 'qrySuppliersNAME'), 'frmMain', 'TfrmMain', 'qrySuppliersNAME', 'qryCustomers', $null, $null, 'origin', ''))
$rows.Add(@('persistent-field', 'by-name-only', '', 'PHONE', $dfmId, (Get-LineOf $dfm 'qryCustomersPHONE'), 'frmMain', 'TfrmMain', 'qryCustomersPHONE', 'qryCustomers', $null, $null, '', 'Phone number'))
$rows.Add(@('code', 'resolved', 'CUSTOMERS', 'NAME', $pasId, (Get-LineOf $pas "FieldByName('NAME')"), 'frmMain', 'TfrmMain', '', 'qryCustomers', $null, $saveId, 'FieldByName', ''))
$rows.Add(@('code', 'by-name-only', '', 'NAME', $toolsId, (Get-LineOf $tools "FieldByName('NAME')"), '', '', '', 'pDs', $null, $copyId, 'FieldByName', ''))
foreach ($nth in 1..4) {
  $rows.Add(@('code', 'by-name-only', '', 'ID', $toolsId, (Get-LineOf $tools "FieldByName('ID')" $nth), '', '', '', 'pDs', $null, $copyId, 'FieldByName', ''))
}
foreach ($r in $rows) {
  $sql.Add("INSERT INTO concept_links (link_kind, confidence, table_name, field_name, file_id, line, col, form_name, form_class, component_name, dataset_name, symbol_id, enclosing_symbol_id, via, caption) VALUES ($(Q $r[0]), $(Q $r[1]), $(Q $r[2]), $(Q $r[3]), $($r[4]), $($r[5]), 1, $(Q $r[6]), $(Q $r[7]), $(Q $r[8]), $(Q $r[9]), $(N $r[10]), $(N $r[11]), $(Q $r[12]), $(Q $r[13]))")
}
$sql.Add("INSERT INTO concept_texts_fts(concept_texts_fts) VALUES('rebuild')")
$sql.Add('COMMIT')
$rc = Invoke-DlSqlite $DbFile (($sql -join ";`n") + ';')
if ($rc -lt 0) { [Console]::Error.WriteLine("fill failed rc=$rc"); exit 1 }
Write-Output "filled $Variant"
