#Requires -Version 7.3
<#
  run_v167_TT2.ps1 -- lane TT-2 (1.67): grid COLUMNS for the fields of a dataset HOME (the R1 field kinds of TT-1:
  data, calculated, internal calculated, lookup, aggregate fields of a dataset with no Firebird table, stored under
  TABLE_NAME '@<Form>.<Dataset>'; spec lanes\v166\TT-SPEC\SPEC-TT-R1-dfm-fields.md, owner "TT-SPEC OK" 2026-12-04;
  plan PLAN-167-ALLIN-v2 row 8: grid columns in 1.67, their events in 1.68).

  Fixture tests\fixtures\tt-r2: uTt2.dfm (frmTt2) has memX (TFDMemTable, no table: NAME / QTY / UNITID data, TOTAL calc,
  DOUBLED internal-calc, UNITNAME lookup from qryUnits, SUMQ aggregate) behind dsX; tvX shows NAME / TOTAL / UNITNAME;
  tvNew (cxGrid table view) and DBGrid1 (TDBGrid) show memX with no column; tvQry shows QTY of qryItems, a query with
  SQL only, tvQry2 shows qryItems with no column, tvL shows memL (CopyDataSet of qryItems). Tt2Load.dpr loads the compiled form and prints its grids.
    G1  read-dfm: the DL_GRID_COLUMNS rows of tvX carry TABLE_NAME=@frmTt2.memX (the home its fields are stored under)
    G2  control: the row of tvQry (a dataset with a table) keeps TABLE_NAME=ITEMS
    G3  read-grid after read-dfm: tvX -> @frmTt2.memX, every column bound, no TABLE_NAME change; apply; nothing left
    G4  write-grid tvNew with no --table: the table is the home; one column per field kind, the kinds named
    G5  write-grid DBGrid1 with no --table: the home; seven Columns items
    G6  write-grid tvQry2 with no --table: ITEMS (the read-dfm resolver names the table of a query with SQL only)
    G7  --apply: the DFM bytes (Options.Editing = False / ReadOnly = True for calc, internal-calc, aggregate; caption
        from DISPLAY_LABEL; no editor for the lookup), the unit declares the columns, the DFM loads (Delphi text
        reader), the form compiles and LOADS (DevExpress) with the new columns
    G8  a second write-grid has nothing to do; read-grid of the written form: the new columns bound to the home
    G9  control: repo check names no grid row of the form
    G10 control: a schema-8 repository has no home: write-grid tvNew is the usage error of 1.66 (exit 2)
    G11 control: --table still wins over the home; stored columns (tvX) give the home as before
    G12 read-dfm: the row of tvL (memL, filled by CopyDataSet from qryItems) has the linked table ITEMS, as read-grid
    G13 events (1.69 TT-GRID-EVENTS): read-dfm stores the event code of a home column (no "not stored" warning); the
        OnGetDisplayText of a table column is stored as before (positive control)
  Run: pwsh -File tests\autotest\run_v167_TT2.ps1 [-Exe <drag-lint.exe>] [-SkipCompile]
#>
[CmdletBinding()]
param([string]$Exe = '', [switch]$SkipCompile)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$Repo = (Resolve-Path "$PSScriptRoot\..\..").Path
$ErrorActionPreference = 'Continue'
$script:Failed = $false
$script:Pass = 0
$script:Fail = 0
$rsvars = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat'
$dxLib = 'C:\Program Files (x86)\DevExpress\VCL\Library\RS37\Win64'
function Check($n, $ok, $d = '') {
  Write-Host ("[{0}] {1} {2}" -f (@('FAIL','PASS')[[int][bool]$ok]), $n, $(if ($ok) { '' } else { $d })) -ForegroundColor (@('Red','Green')[[int][bool]$ok])
  if ($ok) { $script:Pass++ } else { $script:Fail++; $script:Failed = $true }
}
Write-Host '== v167 TT-2: grid columns for the fields of a dataset home ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$work = Join-Path ([IO.Path]::GetTempPath()) ('dl-tt2-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
function Run([string[]]$a) {
  $o = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>&1 | ForEach-Object { "$_" } }
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = (($o | ForEach-Object { "$_" }) -join "`n") }
}
function Forms($name) {
  $d = Join-Path $work $name
  [IO.Directory]::CreateDirectory($d) | Out-Null
  Get-ChildItem (Join-Path $Repo 'tests\fixtures\tt-r2') -File | ForEach-Object { [IO.File]::Copy($_.FullName, (Join-Path $d $_.Name)) }
  $d
}
function NewRepo($d, $name) { $r = Join-Path $d "$name.dlrepo"; $null = Run @('repo', 'init', '--repo', $r); $r }
function ReadDfm($r, $dfm, [string[]]$more = @()) { Run (@('repo', 'read-dfm', '--repo', $r, '--dfm', $dfm, '--direction', 'dfm-to-repo') + $more) }
function ReadGrid($r, $dfm, [string[]]$more = @()) { Run (@('repo', 'read-grid', '--repo', $r, '--dfm', $dfm) + $more) }
function WriteGrid($r, $dfm, $view, [string[]]$more = @()) { Run (@('repo', 'write-grid', '--repo', $r, '--dfm', $dfm, '--to', $view) + $more) }
# the text after "[n] " of the change line that starts with $head; '' when absent
function Line($r, $head) { $m = [regex]::Match($r.Out, '(?m)^\[\d+\] (' + [regex]::Escape($head) + '[^\n]*)$'); if ($m.Success) { $m.Groups[1].Value } else { '' } }
function Has($r, $text) { $r.Out.Contains($text) }
function Text($f) { [IO.File]::ReadAllText($f, [Text.Encoding]::Latin1) }
function BlockOf($t, $name) { $m = [regex]::Match($t, '(?ms)^( *)object ' + [regex]::Escape($name) + ':.*?^\1end\r?$'); if ($m.Success) { $m.Value } else { '' } }
# the item of a TDBGrid Columns collection whose FieldName is $field
function ItemOf($t, $field) { $m = [regex]::Match($t, "(?ms)^( +)item\r?\n(?:(?!^\1item\r?\n).)*?FieldName = '" + [regex]::Escape($field) + "'.*?^\1end"); if ($m.Success) { $m.Value } else { '' } }
# a schema-8 copy of the EMPTY repository $from (as DLTester DLT.T4e10.V167Tt1 makes it)
function Schema8($from, $to) {
  $f = Join-Path $work ('s8-' + [guid]::NewGuid().ToString('N') + '.sql')
  $null = Run @('repo', 'backup', '--repo', $from, '--format', 'sql', '--output', $f)
  $t = (Text $f) -replace '(?m)^-- DLREPO-SQL 12', '-- DLREPO-SQL 8' -replace '(?m)^CREATE TABLE "DL_DATASET_HOMES"[^\n]*\n', '' -replace '(?m)^-- end DL_DATASET_HOMES 0\r?\n', '' -replace '(?m)^CREATE TABLE "DL_FIELD_PROVENANCE"[^\n]*\n', '' -replace '(?m)^-- end DL_FIELD_PROVENANCE 0\r?\n', '' -replace '(?m)^CREATE TABLE "DL_GRID_VIEW_EVENTS"[^\n]*\n', '' -replace '(?m)^-- end DL_GRID_VIEW_EVENTS 0\r?\n', '' -replace '(?m)^CREATE TABLE "DL_DATASET_ORIGINS"[^\n]*\n', '' -replace '(?m)^-- end DL_DATASET_ORIGINS 0\r?\n', '' -replace '"DESTTABLE" VARCHAR\(68\) CHECK \(length\("DESTTABLE"\) <= 68\)', '"DESTTABLE" VARCHAR(35) CHECK (length("DESTTABLE") <= 35)' -replace "VALUES \('schema_version', '11'\)", "VALUES ('schema_version', '8')"
  [IO.File]::WriteAllText($f, $t)
  Run @('repo', 'restore', '--repo', $to, '--in', $f, '--format', 'sql')
}
$dsHome = '@frmTt2.memX'
try {
  # ---- read-dfm: the grid rows of a view on a home ----
  $f1 = Forms 'f1'
  $dfm = Join-Path $f1 'uTt2.dfm'
  $x = NewRepo $f1 'x'
  $r = ReadDfm $x $dfm
  $g1 = foreach ($c in 'tvXNAME', 'tvXTOTAL', 'tvXUNITNAME') { Line $r "insert DL_GRID_COLUMNS frmTt2|tvX|$c`:" }
  Check 'G1 read-dfm: the grid rows of tvX carry TABLE_NAME=@frmTt2.memX' ((Has $r "memX (TFDMemTable) -> HOME $dsHome") -and (@($g1 | Where-Object { $_ -match "-> TABLE_NAME=$([regex]::Escape($dsHome)); FIELD_NAME=\w+; COLUMN_INDEX=\d" }).Count -eq 3)) (($g1 -join "`n") + "`n---`n" + $r.Out)
  $g2 = Line $r 'insert DL_GRID_COLUMNS frmTt2|tvQry|tvQryQTY:'
  Check 'G2 control: the row of tvQry (a query on ITEMS) keeps TABLE_NAME=ITEMS' ($g2 -ceq 'insert DL_GRID_COLUMNS frmTt2|tvQry|tvQryQTY:  -> TABLE_NAME=ITEMS; FIELD_NAME=QTY; COLUMN_INDEX=0') "[$g2]"
  $g12 = Line $r 'insert DL_GRID_COLUMNS frmTt2|tvL|tvLQTY:'
  Check 'G12 read-dfm: the row of tvL (memL, filled by CopyDataSet from qryItems) has the linked table ITEMS' ((Has $r 'memL (TFDMemTable) -> ITEMS (via CopyDataSet qryItems)') -and ($g12 -ceq 'insert DL_GRID_COLUMNS frmTt2|tvL|tvLQTY:  -> TABLE_NAME=ITEMS; FIELD_NAME=QTY; COLUMN_INDEX=0')) "[$g12]`n$($r.Out)"
  $h13 = Line $r 'insert DL_FIELDS_INFO @frmTt2.memX|NAME:'
  $q13 = Line $r 'insert DL_FIELDS_INFO ITEMS|QTY:'
  Check 'G13 events (1.69): the OnGetDisplayText of a home column is stored; a table column''s too (positive control)' ((-not (Has $r 'tvXNAME.OnGetDisplayText = tvXNAMEGetDisplayText: not stored')) -and ($h13 -match 'GRID_DISPLAYTEXT_BODY=') -and ($q13 -match 'GRID_DISPLAYTEXT_BODY=')) "[$h13]`n[$q13]`n$($r.Out)"
  $a = ReadDfm $x $dfm @('--apply')

  # ---- read-grid ----
  $rg = ReadGrid $x $dfm
  Check 'G3a read-grid: tvX -> @frmTt2.memX, every column bound' (($rg.Code -eq 0) -and (Has $rg "view tvX (TcxGridDBTableView) dataset memX -> $dsHome`: 3 columns") -and ($rg.Out -notmatch '(?m)^  \[\d\] tvX\w+ field \w+ \(unbound')) $rg.Out
  Check 'G3b read-grid after read-dfm proposes no TABLE_NAME change' (($a.Code -eq 0) -and ($rg.Out -notmatch 'DL_GRID_COLUMNS frmTt2\|\w+\|\w+ TABLE_NAME')) $rg.Out
  $ra = ReadGrid $x $dfm @('--apply')
  $r2 = ReadGrid $x $dfm
  Check 'G3c read-grid --apply; a second read has nothing to do' (($ra.Code -eq 0) -and (Has $r2 'direction dfm-to-repo, 0 changes')) "$($ra.Out)`n---`n$($r2.Out)"

  # ---- write-grid: the table of a view on a home ----
  $w4 = WriteGrid $x $dfm 'tvNew'
  $kinds = foreach ($n in 'NAME', 'QTY', 'UNITID', 'TOTAL (calculated)', 'DOUBLED (internal calculated)', 'UNITNAME (lookup)', 'SUMQ (aggregate)') { [int](Has $w4 "insert uTt2.dfm tvNew$($n.Split(' ')[0]):  -> TcxGridDBColumn $n") }
  Check 'G4 write-grid tvNew, no --table: the home; one column per field, each kind named; the aggregate note' (($w4.Code -eq 0) -and (Has $w4 "write-grid $dsHome -> tvNew (TcxGridDBTableView) in uTt2.dfm: 7 changes, 0 blocked") -and (($kinds | Measure-Object -Sum).Sum -eq 7) -and (Has $w4 'NOTE: an aggregate field')) "exit=$($w4.Code)`n$($w4.Out)"
  $w5 = WriteGrid $x $dfm 'DBGrid1'
  Check 'G5 write-grid DBGrid1, no --table: the home; seven Columns items' (($w5.Code -eq 0) -and (Has $w5 "write-grid $dsHome -> DBGrid1 (TDBGrid) in uTt2.dfm: 7 changes, 0 blocked") -and (Has $w5 'insert uTt2.dfm DBGrid1 Columns[3]:  -> TOTAL (calculated)')) "exit=$($w5.Code)`n$($w5.Out)"
  $w6 = WriteGrid $x $dfm 'tvQry2'
  Check 'G6 write-grid tvQry2, no --table, no stored column: ITEMS from the read-dfm resolver (a query with SQL only)' (($w6.Code -eq 0) -and (Has $w6 'write-grid ITEMS -> tvQry2 (TcxGridDBTableView) in uTt2.dfm: 2 changes, 0 blocked') -and (Has $w6 'insert uTt2.dfm tvQry2ID:  -> TcxGridDBColumn ID')) "exit=$($w6.Code)`n$($w6.Out)"

  # ---- write-grid --apply: the bytes, the load, the compile ----
  $w = Forms 'w'
  $dw = Join-Path $w 'uTt2.dfm'
  $pw = Join-Path $w 'uTt2.pas'
  $ap = foreach ($v in 'tvNew', 'DBGrid1', 'tvQry2') { WriteGrid $x $dw $v @('--apply') }
  $tw = Text $dw
  $tu = Text $pw
  $bTotal = BlockOf $tw 'tvNewTOTAL'
  $bName = BlockOf $tw 'tvNewNAME'
  $bUnit = BlockOf $tw 'tvNewUNITNAME'
  $ro = foreach ($n in 'TOTAL', 'DOUBLED', 'SUMQ') { [int]((BlockOf $tw "tvNew$n").Contains('Options.Editing = False') -and (ItemOf $tw $n).Contains('ReadOnly = True')) }
  Check 'G7a --apply: 3 writes, each exit 0' ((@($ap | Where-Object { ($_.Code -eq 0) -and ($_.Out -match 'applied [1-9]\d*, written') }).Count -eq 3)) (($ap | ForEach-Object { "exit=$($_.Code) $($_.Out)" }) -join "`n---`n")
  Check 'G7b the bytes: TOTAL bound and read-only; calc, internal-calc, aggregate read-only in both grids' ($bTotal.Contains("DataBinding.FieldName = 'TOTAL'") -and (($ro | Measure-Object -Sum).Sum -eq 3)) "$bTotal`n$($ro -join ',')`n---`n$tw"
  Check 'G7c the bytes: NAME captioned from DISPLAY_LABEL, editable; the lookup column has no editor of its own' ($bName.Contains("Caption = 'Tool name'") -and -not $bName.Contains('Options.Editing') -and ($bUnit -ne '') -and -not $bUnit.Contains('PropertiesClassName')) "$bName`n$bUnit"
  Check 'G7d the unit declares the new columns' ($tu.Contains('tvNewTOTAL: TcxGridDBColumn;') -and $tu.Contains('tvNewSUMQ: TcxGridDBColumn;') -and $tu.Contains('tvQry2ID: TcxGridDBColumn;')) $tu
  Check 'G7e the written files are 7-bit ASCII' (-not ([IO.File]::ReadAllBytes($dw) + [IO.File]::ReadAllBytes($pw) | Where-Object { $_ -gt 127 })) ''
  . (Join-Path $PSScriptRoot 'lib\DfmLoadCheck.ps1')
  if (-not $SkipCompile) {
    $lf = @(Test-DfmLoads @($dw))
    Check 'G7f the written DFM loads (Delphi text reader)' ((Test-DfmLoadsChecker) -and ($lf.Count -eq 0)) ($lf -join '; ')
    $cb = Join-Path $w 'c.bat'
    $clog = Join-Path $w 'c.log'
    [IO.Directory]::CreateDirectory((Join-Path $w 'dcu')) | Out-Null
    [IO.File]::WriteAllText($cb, (@('@echo off', "call `"$rsvars`"", "cd /D `"$w`"", "dcc64 -B -Q -NUdcu -E. `"-U$dxLib`" -NSSystem;Winapi;System.Win;Data;FireDAC;Vcl Tt2Load.dpr", 'echo BUILD_EXITCODE=%errorlevel%') -join "`r`n"), [Text.Encoding]::ASCII)
    while (@(Get-Process dcc32, dcc64 -ErrorAction SilentlyContinue).Count -ge 3) { Start-Sleep -Seconds 60 }
    Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $cb + '" > "' + $clog + '" 2>&1"') -Wait -NoNewWindow
    $cl = Text $clog
    $ld = if ($cl -match 'BUILD_EXITCODE=0') { (& { $ErrorActionPreference = 'Continue'; & (Join-Path $w 'Tt2Load.exe') 2>&1 | ForEach-Object { "$_" } }) -join "`n" } else { 'BUILD FAILED ' + (($cl -split "`n" | Where-Object { $_ -match 'Error|Fatal' } | Select-Object -First 3) -join ' / ') }
    Check 'G7g the written form compiles (dcc64 + DevExpress) and LOADS' ($ld -match 'LOADED\r?$') $ld
    $order = [regex]::Matches($ld, '(?m)^  tvNew(\w+)\|TcxGridDBColumn\|(\w+)\|') | ForEach-Object { $_.Groups[2].Value }
    Check 'G7h loaded: tvNew has 7 columns bound in repository order, TOTAL not editable, published' (($ld -match '(?m)^tvNew\|TcxGridDBTableView\|items=7\r?$') -and (($order -join ',') -eq 'NAME,QTY,UNITID,TOTAL,DOUBLED,UNITNAME,SUMQ') -and ($ld -match '(?m)^  tvNewTOTAL\|TcxGridDBColumn\|TOTAL\|caption=Total\|width=\d+\|editor=\|editing=FALSE\|published=TRUE\r?$') -and ($ld -match '(?m)^  tvNewNAME\|TcxGridDBColumn\|NAME\|caption=Tool name\|width=\d+\|editor=\|editing=TRUE\|published=TRUE\r?$')) $ld
    Check 'G7i loaded: DBGrid1 has 7 persistent columns, TOTAL read-only; tvQry2 2 columns; tvQry and tvX as before' (($ld -match '(?m)^DBGrid1\|TDBGrid\|columns=7\|state=customized\r?$') -and ($ld -match '(?m)^  3\|TOTAL\|caption=Total\|width=\d+\|readonly=TRUE\r?$') -and ($ld -match '(?m)^  0\|NAME\|caption=Tool name\|width=\d+\|readonly=FALSE\r?$') -and ($ld -match '(?m)^tvQry2\|TcxGridDBTableView\|items=2\r?$') -and ($ld -match '(?m)^tvQry\|TcxGridDBTableView\|items=1\r?$') -and ($ld -match '(?m)^tvX\|TcxGridDBTableView\|items=3\r?$')) $ld
  }
  $w8 = WriteGrid $x $dw 'tvNew'
  $g8 = ReadGrid $x $dw @('--from', 'tvNew')
  Check 'G8a a second write-grid on tvNew has nothing to do' (($w8.Code -eq 0) -and (Has $w8 '0 changes, 0 blocked')) $w8.Out
  Check 'G8b read-grid of the written view: 7 columns on the home, none unbound' (($g8.Code -eq 0) -and (Has $g8 "view tvNew (TcxGridDBTableView) dataset memX -> $dsHome`: 7 columns") -and ($g8.Out -notmatch '\(unbound')) $g8.Out
  $null = ReadGrid $x $dw @('--apply')
  $c = Run @('repo', 'check', '--repo', $x)
  Check 'G9 control: repo check names no grid row of frmTt2' (($c.Out -match 'check: (clean|\d+ findings)') -and ($c.Out -notmatch 'grid frmTt2')) "exit=$($c.Code)`n$($c.Out)"

  # ---- controls ----
  $s8 = Join-Path $f1 's8.dlrepo'
  $rs = Schema8 (NewRepo $f1 'e9') $s8
  $null = ReadDfm $s8 $dfm @('--apply')
  $w10 = WriteGrid $s8 $dfm 'tvNew'
  Check 'G10 control: schema 8 (no home): write-grid tvNew is the 1.66 usage error, exit 2' (($rs.Code -eq 0) -and ($w10.Code -eq 2) -and (Has $w10 'the table of tvNew is not known')) "exit=$($w10.Code)`n$($w10.Out)"
  $w11 = WriteGrid $x $dfm 'tvNew' @('--table', 'ITEMS')
  Check 'G11a control: --table wins over the home' (($w11.Code -eq 0) -and (Has $w11 'write-grid ITEMS -> tvNew (TcxGridDBTableView) in uTt2.dfm: 2 changes')) $w11.Out
  $w12 = WriteGrid $x $dfm 'tvX'
  Check 'G11b control: the stored columns of tvX give the home; 4 columns added' (($w12.Code -eq 0) -and (Has $w12 "write-grid $dsHome -> tvX (TcxGridDBTableView) in uTt2.dfm: 4 changes, 0 blocked")) $w12.Out
}
finally {
  if ($env:DL_KEEP_WORKDIR -ne '1') { try { [IO.Directory]::Delete($work, $true) } catch { } }
}
Write-Host ("pass={0} fail={1}" -f $script:Pass, $script:Fail)
if ($script:Failed) { Write-Host 'V167 TT-2: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'V167 TT-2: PASS' -ForegroundColor Green
exit 0
