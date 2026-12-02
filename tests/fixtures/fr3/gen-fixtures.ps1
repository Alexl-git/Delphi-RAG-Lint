#requires -Version 7
# FR3-CLI.0: writes the fixture text backups (schema 4, 6, 7) and the frozen expected describe JSON.
# Pure PowerShell, no engine. Usage: pwsh gen-fixtures.ps1 -Out <work dir>
param([string]$Out = $PSScriptRoot)
Set-StrictMode -Version 2
$ErrorActionPreference = 'Stop'

# ---------- schema column lists (src/sql/DRagLint.FieldRepo.Schema.pas @ efeb7e1a9) ----------
# type: s string, b bool, i integer, t text
function C($n, $t, $pk = 0) { [pscustomobject]@{ N = $n; T = $t; Pk = $pk } }
function FieldCols($v) {
  $c = @(
    (C TABLE_NAME s 1), (C FIELD_NAME s 2), (C DISPLAY_LABEL s), (C VISIBLE b), (C DISPLAY_FORMAT s), (C EDIT_FORMAT s),
    (C TRIGGERED b), (C DISPLAY_WIDTH i), (C FIELD_AS_TYPE s), (C VAR_TYPE s), (C BG_COLOR b), (C FG_COLOR b),
    (C ALIGNMENT i), (C DEFAULTVAL s), (C FIELD_SIZE i), (C STRING_SIZE i), (C NULL_FLAG i), (C UNIQUE_FLAG b),
    (C FIELD_KIND i), (C PRIMARY_KEY b), (C SEQUENCE_NAME s), (C CUSTOM_TYPE b), (C ISCALCULATED b), (C ISLOOKUP b),
    (C ISENUM b), (C DESTTABLE s), (C SOURCEKEY s), (C DESTKEY s), (C DESTVALUE s), (C DOC_SUMMARY t), (C DOC_REMARKS t),
    (C ENUMTYPE s), (C DOCUMENTATION s), (C LOADFIELD s), (C SAVEFIELD s), (C FIELD_TYPE i), (C FIELD_SUBTYPE i),
    (C FIELD_LENGTH i), (C FIELD_SCALE i), (C UI_TAG i))
  if ($v -ge 2) { $c += (C CALC_BODY t), (C DOMAIN_NAME s), (C CHAR_LENGTH i) }
  if ($v -ge 3) { $c += (C ONGETTEXT_BODY t), (C ONSETTEXT_BODY t), (C ONVALIDATE_BODY t), (C ONCHANGE_BODY t), (C GRID_DISPLAYTEXT_BODY t), (C GRID_DRAWCELL_BODY t) }
  if ($v -ge 5) { $c += (C NOTES t), (C DERIVED_KIND s) }
  if ($v -ge 6) { $c += (C UNBOUND_KIND s) }
  if ($v -ge 7) { $c += (C LOOKUP_DATASET s), (C LOOKUP_CACHE i), (C FIELD_PROPS t) }
  $c
}
function GridCols($v) {
  $c = @((C FORM_NAME s 1), (C VIEW_NAME s 2), (C COLUMN_NAME s 3), (C TABLE_NAME s), (C FIELD_NAME s), (C COLUMN_INDEX i))
  if ($v -ge 5) { $c += (C PROPERTIES_CLASS_NAME s), (C PROPERTIES t) }
  if ($v -ge 6) { $c += (C VIEW_CLASS s), (C CAPTION s), (C WIDTH i), (C EVENT_NAMES t) }
  if ($v -ge 7) { $c += (C CONTAINER_NAME s), (C ROW_INDEX i), (C COL_INDEX i), (C LAYOUT t) }
  $c
}
function TableList($v) {
  $t = @(
    @{ Name = 'DL_META'; Cols = @((C META_KEY s 1), (C META_VALUE s)) },
    @{ Name = 'DL_FIELDS_INFO'; Cols = (FieldCols $v) },
    @{ Name = 'DL_DATASETS_INFO'; Cols = @((C DS_ID i 1), (C DESCRIPTION s), (C SELECT_SQL t), (C UPDATE_SQL t), (C INSERT_SQL t), (C DELETE_SQL t), (C REFRESH_SQL t), (C NAME_GENERATOR s), (C KEY_FIELD s), (C UPDATE_TABLE_NAME s), (C UPDATE_ONLY_MODIFIED_FIELDS b), (C CONDITIONS t)) },
    @{ Name = 'DL_ENUMVALUES'; Cols = @((C ENUMTYPE s 1), (C EORDER i 2), (C NAME s), (C ESTRING s), (C DOCUMENTATION s), (C EVALUE i)) },
    @{ Name = 'DL_ERROR_MESSAGES'; Cols = @((C CONSTRAINT_NAME s 1), (C MESSAGE_STRING s), (C CONSTR_TYPE s)) },
    @{ Name = 'DL_LAYOUT_EVENTS'; Cols = @((C TABLE_NAME s 1), (C FIELD_NAME s 2), (C LAYOUT_TYPE s 3), (C EVENT_NAME s 4), (C EVENT_CODE t)) },
    @{ Name = 'DL_EXCEPTIONS'; Cols = @((C RULE_ID s 1), (C DATASET_KEY s 2), (C TABLE_NAME s 3), (C FIELD_NAME s 4), (C PROP s 5), (C REASON s)) },
    @{ Name = 'DL_DOMAINS'; Cols = @((C DOMAIN_NAME s 1), (C FIELD_TYPE i), (C FIELD_SUBTYPE i), (C FIELD_LENGTH i), (C CHAR_LENGTH i), (C FIELD_SCALE i), (C FIELD_PRECISION i), (C NULL_FLAG i), (C DEFAULT_SOURCE t), (C CHECK_SOURCE t), (C CHARSET s)) },
    @{ Name = 'DL_CONSTRAINTS'; Cols = @((C CONSTRAINT_NAME s 1), (C TABLE_NAME s), (C KIND s), (C REF_TABLE s), (C REF_CONSTRAINT s), (C UPDATE_RULE s), (C DELETE_RULE s)) },
    @{ Name = 'DL_CONSTRAINT_COLUMNS'; Cols = @((C CONSTRAINT_NAME s 1), (C POSITION i 2), (C COLUMN_NAME s)) },
    @{ Name = 'DL_GENERATORS'; Cols = @((C GENERATOR_NAME s 1)) },
    @{ Name = 'DL_GRID_COLUMNS'; Cols = (GridCols $v) },
    @{ Name = 'DL_RELATIONS'; Cols = @((C RELATION_NAME s 1), (C CHILD_TABLE s), (C PARENT_TABLE s), (C SOURCE s), (C CONSTRAINT_NAME s), (C PARENT_KEY s), (C IS_DEFAULT b)) },
    @{ Name = 'DL_RELATION_COLUMNS'; Cols = @((C RELATION_NAME s 1), (C POSITION i 2), (C CHILD_COLUMN s), (C PARENT_COLUMN s)) },
    @{ Name = 'DL_FIELD_INPUTS'; Cols = @((C TABLE_NAME s 1), (C FIELD_NAME s 2), (C BINDING s 3), (C ALIAS s 4), (C PATH s), (C TARGET_TABLE s)) })
  if ($v -ge 7) {
    $t += @{ Name = 'DL_GRID_CONTAINERS'; Cols = @((C FORM_NAME s 1), (C VIEW_NAME s 2), (C CONTAINER_NAME s 3), (C CONTAINER_KIND s), (C CONTAINER_INDEX i), (C PARENT_NAME s), (C CAPTION s), (C WIDTH i), (C PROPERTIES t)) }
  }
  $t
}

# ---------- the fixture data (one model, three schemas) ----------
$LF = "`n"
$bodyDraw = "begin${LF}  ADone := False;${LF}end;"
$bodyCalc = "Result := {{SUBTOTAL}} * 1.2;"
function FRow($name, $o) { $r = [ordered]@{ TABLE_NAME = 'FOLDERS'; FIELD_NAME = $name; VISIBLE = $true }; foreach ($k in $o.Keys) { $r[$k] = $o[$k] }; $r }
function FieldsData($v) {
  $rows = @()
  if ($v -ge 6) { $rows += , (FRow 'BADGE' @{ DISPLAY_LABEL = 'Badge'; FIELD_KIND = 10; UNBOUND_KIND = 'graphic' }) }
  $rows += , (FRow 'CREATED' @{ DISPLAY_LABEL = 'Created'; DISPLAY_FORMAT = 'dd.mm.yyyy hh:nn'; DISPLAY_WIDTH = 16; FIELD_KIND = 1; FIELD_TYPE = 35; FIELD_SUBTYPE = 0; FIELD_LENGTH = 8; FIELD_SCALE = 0 })
  $rows += , (FRow 'FOLDER_ID' @{ DISPLAY_LABEL = 'Folder_Id'; VISIBLE = $false; DISPLAY_WIDTH = 0; FIELD_KIND = 1; PRIMARY_KEY = $true; FIELD_TYPE = 8; FIELD_SUBTYPE = 0; FIELD_LENGTH = 4; FIELD_SCALE = 0 })
  $rows += , (FRow 'KIND_NAME' @{ DISPLAY_LABEL = 'Kind'; DISPLAY_WIDTH = 15; ALIGNMENT = 0; FIELD_KIND = 3; ISLOOKUP = $true; DESTTABLE = 'KINDS'; SOURCEKEY = 'KIND_ID'; DESTKEY = 'ID'; DESTVALUE = 'TITLE'; FIELD_TYPE = 37; FIELD_SUBTYPE = 0; FIELD_LENGTH = 60; FIELD_SCALE = 0; CHAR_LENGTH = 15 })
  $rows += , (FRow 'NAME' @{ DISPLAY_LABEL = 'Name'; DISPLAY_WIDTH = 20; ALIGNMENT = 0; FIELD_KIND = 1; FIELD_TYPE = 37; FIELD_SUBTYPE = 0; FIELD_LENGTH = 160; FIELD_SCALE = 0; CHAR_LENGTH = 40 })
  $rows += , (FRow 'NOTE' @{ FIELD_KIND = 1; FIELD_TYPE = 261; FIELD_SUBTYPE = 1; FIELD_LENGTH = 8; FIELD_SCALE = 0 })
  $rows += , (FRow 'QTY' @{ DISPLAY_LABEL = 'Qty'; DISPLAY_FORMAT = '#,##0'; EDIT_FORMAT = '0'; DISPLAY_WIDTH = 9; ALIGNMENT = 1; FIELD_KIND = 1; FIELD_TYPE = 8; FIELD_SUBTYPE = 0; FIELD_LENGTH = 4; FIELD_SCALE = 0; GRID_DRAWCELL_BODY = $bodyDraw })
  $rows += , (FRow 'SUBTOTAL' @{ DISPLAY_LABEL = 'Subtotal'; DISPLAY_WIDTH = 12; ALIGNMENT = 1; FIELD_KIND = 5; FIELD_TYPE = 27; FIELD_SUBTYPE = 0; FIELD_LENGTH = 8; FIELD_SCALE = 0 })
  $rows += , (FRow 'TOTAL' @{ DISPLAY_LABEL = 'Total'; DISPLAY_FORMAT = '#,##0.00'; DISPLAY_WIDTH = 12; ALIGNMENT = 1; FIELD_KIND = 2; ISCALCULATED = $true; FIELD_TYPE = 16; FIELD_SUBTYPE = 0; FIELD_LENGTH = 8; FIELD_SCALE = -2; DOMAIN_NAME = 'D_MONEY'; CALC_BODY = $bodyCalc })
  $rows += , ([ordered]@{ TABLE_NAME = 'KINDS'; FIELD_NAME = 'ID'; DISPLAY_LABEL = 'Id'; VISIBLE = $true; FIELD_KIND = 1; PRIMARY_KEY = $true; FIELD_TYPE = 8; FIELD_SUBTYPE = 0; FIELD_LENGTH = 4; FIELD_SCALE = 0 })
  $rows += , ([ordered]@{ TABLE_NAME = 'KINDS'; FIELD_NAME = 'TITLE'; DISPLAY_LABEL = 'Title'; VISIBLE = $true; DISPLAY_WIDTH = 20; FIELD_KIND = 1; FIELD_TYPE = 37; FIELD_SUBTYPE = 0; FIELD_LENGTH = 80; FIELD_SCALE = 0; CHAR_LENGTH = 20 })
  # v2+ NOT NULL bools default to false when absent
  foreach ($r in $rows) { foreach ($b in 'TRIGGERED', 'BG_COLOR', 'FG_COLOR', 'UNIQUE_FLAG', 'PRIMARY_KEY', 'CUSTOM_TYPE', 'ISCALCULATED', 'ISLOOKUP', 'ISENUM') { if (-not $r.Contains($b)) { $r[$b] = $false } } }
  , $rows
}
function GridData($v) {
  $g = @()
  $a = [ordered]@{ FORM_NAME = 'FoldersForm'; VIEW_NAME = 'gridFolders'; COLUMN_NAME = 'colQty'; TABLE_NAME = 'FOLDERS'; FIELD_NAME = 'QTY'; COLUMN_INDEX = 2 }
  if ($v -ge 5) { $a.PROPERTIES_CLASS_NAME = 'TcxSpinEditProperties'; $a.PROPERTIES = "MinValue=0${LF}MaxValue=999" }
  if ($v -ge 6) { $a.CAPTION = 'Quantity'; $a.WIDTH = 75; $a.EVENT_NAMES = 'OnGetDisplayText' }
  $g += , $a
  $b = [ordered]@{ FORM_NAME = 'FoldersForm'; VIEW_NAME = 'gridOther'; COLUMN_NAME = 'colName'; TABLE_NAME = 'FOLDERS'; FIELD_NAME = 'NAME'; COLUMN_INDEX = 1 }
  if ($v -ge 5) { $b.PROPERTIES_CLASS_NAME = 'TcxTextEditProperties'; $b.PROPERTIES = 'MaxLength=40' }
  $g += , $b
  $c = [ordered]@{ FORM_NAME = 'FoldersForm'; VIEW_NAME = 'gridOther'; COLUMN_NAME = 'colQty'; TABLE_NAME = 'FOLDERS'; FIELD_NAME = 'QTY'; COLUMN_INDEX = 5 }
  if ($v -ge 5) { $c.PROPERTIES_CLASS_NAME = 'TcxCurrencyEditProperties'; $c.PROPERTIES = 'DisplayFormat=#,##0.00' }
  $g += , $c
  , $g
}
function DomainData() {
  , @([ordered]@{ DOMAIN_NAME = 'D_MONEY'; FIELD_TYPE = 16; FIELD_SUBTYPE = 1; FIELD_LENGTH = 8; FIELD_SCALE = -2; FIELD_PRECISION = 18 })
}

# ---------- backup text writer (format of DRagLint.FieldRepo.TextBackup) ----------
function Esc([string]$s, [bool]$hdr) {
  $sb = [Text.StringBuilder]::new()
  for ($i = 0; $i -lt $s.Length; $i++) {
    $ch = $s[$i]; $last = ($i -eq $s.Length - 1)
    if ($ch -eq '\') { [void]$sb.Append('\\') }
    elseif ($ch -eq "`r") { [void]$sb.Append('\r') }
    elseif ($ch -eq "`t") { [void]$sb.Append('\t') }
    elseif (([int]$ch -lt 32) -or ([int]$ch -gt 126) -or ($ch -eq ' ' -and $last) -or ($hdr -and ($ch -eq '|' -or $ch -eq ']'))) { [void]$sb.Append('\u' + ([int]$ch).ToString('X4')) }
    else { [void]$sb.Append($ch) }
  }
  $sb.ToString()
}
function BackupText($v) {
  $data = @{
    DL_META = @([ordered]@{ META_KEY = 'schema_version'; META_VALUE = "$v" })
    DL_FIELDS_INFO = (FieldsData $v)
    DL_GRID_COLUMNS = (GridData $v)
    DL_DOMAINS = (DomainData)
  }
  $lines = [Collections.Generic.List[string]]::new()
  $lines.Add("#DLREPO $v")
  foreach ($t in (TableList $v)) {
    $rows = @(); if ($data.ContainsKey($t.Name)) { $rows = $data[$t.Name] }
    $pks = @($t.Cols | Where-Object { $_.Pk -gt 0 } | Sort-Object Pk)
    $sorted = $rows | Sort-Object -Property @{ Expression = { $r = $_; ($pks | ForEach-Object { $r[$_.N].ToString().PadRight(80) }) -join '|' } } -CaseSensitive
    foreach ($r in $sorted) {
      $key = ($pks | ForEach-Object { if ($_.T -eq 's') { Esc $r[$_.N] $true } else { "$($r[$_.N])" } }) -join '|'
      $lines.Add("[$($t.Name) $key]")
      foreach ($c in $t.Cols) {
        if ($c.Pk -gt 0 -or -not $r.Contains($c.N) -or $null -eq $r[$c.N]) { continue }
        $val = $r[$c.N]
        switch ($c.T) {
          's' { $lines.Add("$($c.N)=" + (Esc $val $false)) }
          'b' { $lines.Add("$($c.N)=" + $(if ($val) { 'true' } else { 'false' })) }
          'i' { $lines.Add("$($c.N)=$val") }
          't' { $lines.Add("$($c.N):"); foreach ($seg in ($val -split "`n")) { $lines.Add(' |' + (Esc $seg $false)) } }
        }
      }
      $lines.Add('')
    }
    $lines.Add("#end $($t.Name) $(@($rows).Count)")
  }
  , $lines
}

# ---------- reference implementation of the frozen contract ----------
$KindName = @{ 1 = 'data'; 2 = 'calc'; 3 = 'lookup'; 4 = 'internal-calc'; 5 = 'aggregate'; 10 = 'unbound' }
$EventCols = @(@('OnGetText', 'ONGETTEXT_BODY'), @('OnSetText', 'ONSETTEXT_BODY'), @('OnValidate', 'ONVALIDATE_BODY'), @('OnChange', 'ONCHANGE_BODY'), @('OnGetDisplayText', 'GRID_DISPLAYTEXT_BODY'), @('OnCustomDrawCell', 'GRID_DRAWCELL_BODY'))
function MapType($f) {
  $t = $f['FIELD_TYPE']; $s = $f['FIELD_SUBTYPE']; $sc = $f['FIELD_SCALE']
  if ($null -eq $t) {
    switch ($f['VAR_TYPE']) { 'integer' { return 'Integer' } 'double' { return 'Float' } 'string' { return 'WideString' } 'TDateTime' { return 'DateTime' } 'Boolean' { return 'Boolean' } 'Int64' { return 'LargeInt' } default { return '' } }
  }
  $sc0 = ($null -eq $sc -or $sc -eq 0)
  switch ($t) {
    7 { if ($sc0) { 'SmallInt' } else { 'FMTBcd' } }
    8 { if ($sc0) { 'Integer' } else { 'FMTBcd' } }
    16 { if ($sc0) { 'LargeInt' } else { 'FMTBcd' } }
    10 { 'Single' } 27 { 'Float' } 12 { 'Date' } 13 { 'Time' } 35 { 'DateTime' } 29 { 'TimeStampOffset' } 28 { 'Time' }
    { $_ -in 14, 37 } { if ($s -eq 1) { 'Bytes' } else { 'WideString' } }
    261 { if ($s -eq 1) { 'Memo' } else { 'Blob' } }
    23 { 'Boolean' } { $_ -in 24, 25, 26 } { 'FMTBcd' }
    default { '' }
  }
}
function Describe($v, $table, $form, $view, $kinds) {
  $fields = FieldsData $v; $grid = GridData $v; $doms = DomainData
  $rows = @($fields | Where-Object { $_['TABLE_NAME'] -eq $table })
  $rows = @($rows | Sort-Object -Property @{ Expression = { $_['FIELD_NAME'] } } -CaseSensitive)
  $remarks = @()
  $overlayAny = $false
  if ($form) { $overlayAny = [bool]@($grid | Where-Object { $_['TABLE_NAME'] -eq $table -and $_['FORM_NAME'] -eq $form -and $_['VIEW_NAME'] -eq $view }).Count }
  if ($form -and -not $overlayAny) { $remarks += "no grid rows for form $form view $view on table $table; field defaults used" }
  $out = @(); $order = 0
  foreach ($f in $rows) {

    $kc = $f['FIELD_KIND']; if ($null -eq $kc) { $kc = 1 }
    $kind = $KindName[[int]$kc]
    if ($kinds -notcontains $kind) { continue }; $order++
    $ov = $null
    if ($form) { $ov = @($grid | Where-Object { $_['TABLE_NAME'] -eq $table -and $_['FIELD_NAME'] -eq $f['FIELD_NAME'] -and $_['FORM_NAME'] -eq $form -and $_['VIEW_NAME'] -eq $view }) | Select-Object -First 1 }
    $first = @($grid | Where-Object { $_['TABLE_NAME'] -eq $table -and $_['FIELD_NAME'] -eq $f['FIELD_NAME'] -and $_.Contains('PROPERTIES_CLASS_NAME') -and $_['PROPERTIES_CLASS_NAME'] } |
        Sort-Object -Property @{ Expression = { $_['FORM_NAME'] + '|' + $_['VIEW_NAME'] + '|' + $_['COLUMN_NAME'] } } -CaseSensitive) | Select-Object -First 1
    $type = MapType $f
    $size = 0
    if ($type -eq 'WideString') { if ($f['CHAR_LENGTH']) { $size = [int]$f['CHAR_LENGTH'] } elseif ($f['FIELD_LENGTH']) { $size = [int]$f['FIELD_LENGTH'] } }
    elseif ($type -eq 'Bytes') { $size = [int]$f['FIELD_LENGTH'] }
    $prec = 0
    if ($f['DOMAIN_NAME']) { $d = @($doms | Where-Object { $_['DOMAIN_NAME'] -eq $f['DOMAIN_NAME'] }) | Select-Object -First 1; if ($d -and $d['FIELD_PRECISION']) { $prec = [int]$d['FIELD_PRECISION'] } }
    $scale = 0; if ($f['FIELD_SCALE']) { $scale = [Math]::Abs([int]$f['FIELD_SCALE']) }
    $attrs = [ordered]@{}; $src = [ordered]@{}
    # CAPTION
    $cap = $null; $cs = 'field'
    if ($ov -and $ov.Contains('CAPTION') -and $ov['CAPTION']) { $cap = $ov['CAPTION']; $cs = 'grid' } elseif ($f['DISPLAY_LABEL']) { $cap = $f['DISPLAY_LABEL'] }
    if ($cap) { if ($cap.Trim() -ieq $f['FIELD_NAME'].Trim()) { $cs = 'default' }; $attrs['CAPTION'] = $cap; $src['CAPTION'] = $cs }
    # WIDTH
    if ($ov -and $ov.Contains('WIDTH') -and $ov['WIDTH'] -gt 0) { $attrs['WIDTH'] = "$($ov['WIDTH'])"; $src['WIDTH'] = 'grid' }
    elseif ($f['DISPLAY_WIDTH'] -gt 0) { $attrs['WIDTH'] = "$([int]$f['DISPLAY_WIDTH'] * 7)"; $src['WIDTH'] = 'field' }
    $attrs['VISIBLE'] = $(if ($f['VISIBLE']) { '1' } else { '0' }); $src['VISIBLE'] = 'field'
    if ($f.Contains('ALIGNMENT') -and $f['ALIGNMENT'] -in 0, 1, 2) { $attrs['ALIGNMENT'] = "$($f['ALIGNMENT'])"; $src['ALIGNMENT'] = 'field' }
    foreach ($k in 'DISPLAY_FORMAT', 'EDIT_FORMAT') { if ($f[$k]) { $attrs[$k] = $f[$k]; $src[$k] = 'field' } }
    $attrs['READONLY'] = $(if ($kind -in 'calc', 'lookup', 'internal-calc', 'aggregate') { '1' } else { '0' }); $src['READONLY'] = 'kind'
    $pr = $(if ($ov -and $ov.Contains('PROPERTIES_CLASS_NAME') -and $ov['PROPERTIES_CLASS_NAME']) { $ov } else { $first })
    if ($pr) { $attrs['PROPERTIES_CLASS'] = $pr['PROPERTIES_CLASS_NAME']; $src['PROPERTIES_CLASS'] = 'grid'
      if ($pr['PROPERTIES']) { $attrs['PROPERTIES'] = $pr['PROPERTIES']; $src['PROPERTIES'] = 'grid' } }
    if ($ov) { if ($ov['COLUMN_NAME']) { $attrs['COLUMN_NAME'] = $ov['COLUMN_NAME']; $src['COLUMN_NAME'] = 'grid' }
      $attrs['COLUMN_INDEX'] = "$($ov['COLUMN_INDEX'])"; $src['COLUMN_INDEX'] = 'grid' }
    if ($kind -eq 'unbound') { $uk = $(if ($f.Contains('UNBOUND_KIND') -and $f['UNBOUND_KIND']) { $f['UNBOUND_KIND'] } else { 'graphic' }); $attrs['UNBOUND_KIND'] = $uk; $src['UNBOUND_KIND'] = 'field' }
    $ev = @(); foreach ($e in $EventCols) { if ($f.Contains($e[1]) -and $f[$e[1]]) { $ev += $e[0] } }
    $fromField = $ev.Count -gt 0; $fromGrid = $false
    if ($ov -and $ov.Contains('EVENT_NAMES') -and $ov['EVENT_NAMES']) { foreach ($n in ($ov['EVENT_NAMES'] -split '[,\r\n]+')) { $n = ($n -split '=')[0].Trim(); if ($n -and $ev -notcontains $n) { $ev += $n; $fromGrid = $true } } }
    if ($ev.Count) { $attrs['EVENTS'] = $ev -join ','; $src['EVENTS'] = $(if ($fromField -and $fromGrid) { 'field+grid' } elseif ($fromGrid) { 'grid' } else { 'field' }) }
    $out += , ([ordered]@{ field = $f['FIELD_NAME']; order = $order; kind = $kind; offer = $(if ($kind -eq 'unbound') { 'unchecked' } else { 'checked' })
        type = $type; size = $size; precision = $prec; scale = $scale; attrs = $attrs; source = $src })
  }
  [ordered]@{ verb = 'describe'; repo = '<REPO>'; schema = $(if ($v -eq 7) { 8 } else { $v }); table = $table; form = $(if ($form) { $form } else { $null }); view = $(if ($view) { $view } else { $null }); fields = $out; remarks = $remarks }
}

# ---------- compact JSON writer (fixed key order, 7-bit ASCII) ----------
function J($o) {
  if ($null -eq $o) { return 'null' }
  if ($o -is [string]) {
    $sb = [Text.StringBuilder]::new('"')
    foreach ($ch in $o.ToCharArray()) {
      switch ($ch) { '"' { [void]$sb.Append('\"') } '\' { [void]$sb.Append('\\') } "`n" { [void]$sb.Append('\n') } "`r" { [void]$sb.Append('\r') } "`t" { [void]$sb.Append('\t') }
        default { if ([int]$ch -lt 32 -or [int]$ch -gt 126) { [void]$sb.Append('\u' + ([int]$ch).ToString('x4')) } else { [void]$sb.Append($ch) } } }
    }
    return $sb.Append('"').ToString()
  }
  if ($o -is [int]) { return "$o" }
  if ($o -is [System.Collections.IDictionary]) { return '{' + (($o.Keys | ForEach-Object { (J "$_") + ':' + (J $o[$_]) }) -join ',') + '}' }
  if ($o -is [System.Collections.IEnumerable]) { return '[' + ((@($o) | ForEach-Object { J $_ }) -join ',') + ']' }
  "$o"
}

function WriteAscii($path, [string[]]$lines) {
  $text = ($lines -join "`r`n") + "`r`n"
  [IO.File]::WriteAllBytes($path, [Text.Encoding]::ASCII.GetBytes($text))
}

$def = @('data', 'calc', 'lookup', 'unbound'); $all = @('data', 'calc', 'lookup', 'internal-calc', 'aggregate', 'unbound')
foreach ($v in 4, 6, 7) {
  WriteAscii "$Out\fr3-s$v.txt" (BackupText $v)
  $sets = @(
    @{ n = 'plain'; t = 'FOLDERS'; f = ''; w = ''; k = $def },
    @{ n = 'overlay'; t = 'FOLDERS'; f = 'FoldersForm'; w = 'gridFolders'; k = $def },
    @{ n = 'overlay-other'; t = 'FOLDERS'; f = 'FoldersForm'; w = 'gridOther'; k = $def },
    @{ n = 'nooverlay'; t = 'FOLDERS'; f = 'NoForm'; w = 'noView'; k = $def },
    @{ n = 'kinds-all'; t = 'FOLDERS'; f = ''; w = ''; k = $all },
    @{ n = 'kinds-table'; t = 'KINDS'; f = ''; w = ''; k = $def })
  foreach ($s in $sets) {
    $d = Describe $v $s.t $s.f $s.w $s.k
    WriteAscii "$Out\expected\s$v-$($s.n).json" @((J $d))
  }
}
Write-Host 'done'
