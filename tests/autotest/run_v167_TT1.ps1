#Requires -Version 7.3
<#
  run_v167_TT1.ps1 -- lane TT-1 (1.67): fields of datasets with no Firebird table get a DATASET HOME in the field
  repository (spec lanes\v166\TT-SPEC\SPEC-TT-R1-dfm-fields.md, owner "TT-SPEC OK" 2026-12-04; repository schema 11:
  DL_DATASET_HOMES + TABLE_NAME '@<Form>.<Dataset>'), plus part B (owner addition 2026-12-04): every other stated
  property of a DATA field (Required, EditMask, ReadOnly, Precision, Size of a non-string field ...) goes to FIELD_PROPS.

  Fixture tests\fixtures\tt-r1: uTt1.dfm (frmTt1) has qryItems / qryUnits on real tables, memX (TFDMemTable, no table:
  data, calc, internal-calc, lookup, aggregate + OnCalcFields), memCopy (CopyDataSet qryItems), memY (FieldDefs, a lookup
  whose LookupDataSet is set in code), memZ (CopyDataSet of memX, which has no table); uTt1Long.dfm has a home name of 75
  characters.
    T1  memX is a home, not unresolved: rows under @frmTt1.memX with FIELD_KIND 1, 2, 3, 4, 5 and the DL_DATASET_HOMES row
    T2  control: the qryItems rows are the 1.65 change set lines, byte for byte; memCopy stays ITEMS (via CopyDataSet)
    T3  a home name over 68 characters is BLOCKED with the reason, never truncated
    T4  a schema-8 repository: migrate 8 -> 11 creates DL_DATASET_HOMES, DL_FIELD_PROVENANCE and DL_GRID_VIEW_EVENTS only, row counts unchanged; #DLREPO 11 round trip
    T5  a schema-8 repository + read-dfm: no home row, ONE warning, the datasets unresolved as in 1.65
    T6  write-dfm: a home field removed from the DFM is added back to that memtable only; the DFM loads
    T7  gen-calc on the memtable: the volatile region, DOUBLED before TOTAL (dependency order), the form compiles
    T8  gen-orm / gen-dataservice / gen-const / alter-table never name a home; ITEMS still generated (positive control)
    T9  --project-dfms with --db reads the DFMs of the index: same totals as the explicit --dfm list
    T11 a lookup whose LookupDataSet is set in code: warning kept, the row has no LOOKUP_DATASET
    T12 memZ (CopyDataSet of a dataset with no table): its own home, LINKED_FROM=memX; FieldDefs of memY in FIELD_DEFS
    T13 repo check: clean on the applied repository; a home whose DFM is gone is reported (never deleted)
    B1  part B: a real-table data field states Required / ReadOnly: FIELD_PROPS has them, never Origin
    B2  part B: a home data field: FIELD_PROPS = Required + EditMask; Size of a string field stays STRING_SIZE only
    B3  part B: a TBCDField: Precision and Size in FIELD_PROPS
  Run: pwsh -File tests\autotest\run_v167_TT1.ps1 [-Exe <drag-lint.exe>] [-SkipCompile]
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
function Check($n, $ok, $d = '') {
  Write-Host ("[{0}] {1} {2}" -f (@('FAIL','PASS')[[int][bool]$ok]), $n, $(if ($ok) { '' } else { $d })) -ForegroundColor (@('Red','Green')[[int][bool]$ok])
  if ($ok) { $script:Pass++ } else { $script:Fail++; $script:Failed = $true }
}
Write-Host '== v167 TT-1: dataset homes (schema 11) and data-field properties ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$work = Join-Path ([IO.Path]::GetTempPath()) ('dl-tt1-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
function Run([string[]]$a) {
  $o = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>&1 | ForEach-Object { "$_" } }
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = (($o | ForEach-Object { "$_" }) -join "`n") }
}
function Forms($name) {
  $d = Join-Path $work $name
  [IO.Directory]::CreateDirectory($d) | Out-Null
  Get-ChildItem (Join-Path $Repo 'tests\fixtures\tt-r1') -File | ForEach-Object { [IO.File]::Copy($_.FullName, (Join-Path $d $_.Name)) }
  $d
}
function NewRepo($d, $name) { $r = Join-Path $d "$name.dlrepo"; $null = Run @('repo', 'init', '--repo', $r); $r }
function ReadDfm($r, $dfms, [string[]]$more = @()) { Run (@('repo', 'read-dfm', '--repo', $r, '--dfm', ($dfms -join ';'), '--direction', 'dfm-to-repo') + $more) }
# the text after "[n] " of the change line that starts with $head; '' when absent
function Line($r, $head) { $m = [regex]::Match($r.Out, '(?m)^\[\d+\] (' + [regex]::Escape($head) + '[^\n]*)$'); if ($m.Success) { $m.Groups[1].Value } else { '' } }
function Has($r, $text) { $r.Out.Contains($text) }
function Count($text, $what) { [regex]::Matches($text, [regex]::Escape($what)).Count }
function Text($f) { [IO.File]::ReadAllText($f, [Text.Encoding]::Latin1) }
function Backup($r) { $f = Join-Path $work ('bk-' + [guid]::NewGuid().ToString('N') + '.txt'); $null = Run @('repo', 'backup', '--repo', $r, '--output', $f); Text $f }
function BlockOf($t, $name) { $m = [regex]::Match($t, '(?ms)^( *)object ' + [regex]::Escape($name) + ':.*?^\1end\r?$'); if ($m.Success) { $m.Value } else { '' } }
# a schema-8 copy of the EMPTY repository $from: its SQL backup with the version set to 8 and the schema-9 and schema-10 tables dropped
# (a text backup of schema 7 or 8 restores into the current schema, FR-BUGS B3; the SQL format keeps its own version)
function Schema8($from, $to) {
  $f = Join-Path $work ('s8-' + [guid]::NewGuid().ToString('N') + '.sql')
  $null = Run @('repo', 'backup', '--repo', $from, '--format', 'sql', '--output', $f)
  $t = (Text $f) -replace '(?m)^-- DLREPO-SQL 11', '-- DLREPO-SQL 8' -replace '(?m)^CREATE TABLE "DL_DATASET_HOMES"[^\n]*\n', '' -replace '(?m)^-- end DL_DATASET_HOMES 0\r?\n', '' -replace '(?m)^CREATE TABLE "DL_FIELD_PROVENANCE"[^\n]*\n', '' -replace '(?m)^-- end DL_FIELD_PROVENANCE 0\r?\n', '' -replace '(?m)^CREATE TABLE "DL_GRID_VIEW_EVENTS"[^\n]*\n', '' -replace '(?m)^-- end DL_GRID_VIEW_EVENTS 0\r?\n', '' -replace "VALUES \('schema_version', '11'\)", "VALUES ('schema_version', '8')"
  [IO.File]::WriteAllText($f, $t)
  Run @('repo', 'restore', '--repo', $to, '--in', $f, '--format', 'sql')
}
try {
  $f1 = Forms 'f1'
  $dfm = Join-Path $f1 'uTt1.dfm'
  $long = Join-Path $f1 'uTt1Long.dfm'
  $x = NewRepo $f1 'x'
  $r = ReadDfm $x @($dfm, $long)
  $kinds = foreach ($n in 'NAME', 'TOTAL', 'UNITNAME', 'DOUBLED', 'SUMQ') { $l = Line $r "insert DL_FIELDS_INFO @frmTt1.memX|$n`:"; if ($l -match 'FIELD_KIND=(\d)') { $Matches[1] } else { '-' } }
  Check 'T1a memX is the home @frmTt1.memX, not unresolved' ((Has $r 'dataset uTt1.dfm memX (TFDMemTable) -> HOME @frmTt1.memX: 4 data, 1 calc, 1 lookup, 1 internal-calc, 1 aggregate') -and -not (Has $r 'memX (TFDMemTable) -> UNRESOLVED')) $r.Out
  Check 'T1b home field rows with FIELD_KIND 1, 2, 3, 4, 5 (data, calc, lookup, internal-calc, aggregate)' (($kinds -join ',') -eq '1,2,3,4,5') ($kinds -join ',')
  Check 'T1c the DL_DATASET_HOMES row: form, dataset, class, DFM path' ((Line $r 'insert DL_DATASET_HOMES @frmTt1.memX:') -eq 'insert DL_DATASET_HOMES @frmTt1.memX:  -> FORM_NAME=frmTt1; DATASET_NAME=memX; DATASET_CLASS=TFDMemTable; DFM_PATH=uTt1.dfm') $r.Out
  $want = @('insert DL_FIELDS_INFO ITEMS|ID:  -> FIELD_KIND=1; FIELD_AS_TYPE=AsInteger; VAR_TYPE=integer',
    'insert DL_FIELDS_INFO ITEMS|UNITID:  -> FIELD_KIND=1; FIELD_AS_TYPE=AsInteger; VAR_TYPE=integer',
    'insert DL_FIELDS_INFO ITEMS|QTY:  -> FIELD_KIND=1; DISPLAY_LABEL=Quantity; FIELD_AS_TYPE=AsInteger; VAR_TYPE=integer',
    'insert DL_FIELDS_INFO ITEMS|PRICE:  -> FIELD_KIND=1; DISPLAY_FORMAT=0.00; FIELD_AS_TYPE=AsFloat; VAR_TYPE=double')
  $got = @([regex]::Matches($r.Out, '(?m)^\[\d+\] (insert DL_FIELDS_INFO ITEMS\|[^\n]*)$') | ForEach-Object { $_.Groups[1].Value })
  Check 'T2a control: the ITEMS rows are the 1.65 lines byte for byte' (($got -join "`n") -ceq ($want -join "`n")) ($got -join "`n")
  Check 'T2b control: memCopy (CopyDataSet of a query) keeps the 1.55 link to ITEMS' (Has $r 'dataset uTt1.dfm memCopy (TFDMemTable) -> ITEMS (via CopyDataSet qryItems)') $r.Out
  $lh = '@frmTt1AVeryLongFormNameForTheHomeLengthTest.memAnotherQuiteLongDatasetName'
  Check 'T3 a 75-character home is BLOCKED with the reason; its field row blocked; no truncated name' (($r.Out -match ('(?m)^\[\d+\] insert DL_DATASET_HOMES ' + [regex]::Escape($lh) + ':[^\n]*\n  BLOCKED: the home name has 75 characters, more than 68')) -and ($r.Out -match ('(?m)^\[\d+\] insert DL_FIELDS_INFO ' + [regex]::Escape($lh) + '\|CODE:[^\n]*\n  BLOCKED: ')) -and ((Count $r.Out '@frmTt1AVeryLong') -eq (Count $r.Out $lh))) $r.Out
  $l11 = Line $r 'insert DL_FIELDS_INFO @frmTt1.memY|UNITNAME:'
  Check 'T11 lookup set in code: warning kept, row without LOOKUP_DATASET' (($l11 -match 'FIELD_KIND=3') -and ($l11 -notmatch 'LOOKUP_DATASET') -and (Has $r 'warning: uTt1.dfm memYUNITNAME: lookup field without LookupDataSet')) "[$l11]`n$($r.Out)"
  $hz = Line $r 'insert DL_DATASET_HOMES @frmTt1.memZ:'
  $hy = Line $r 'insert DL_DATASET_HOMES @frmTt1.memY:'
  Check 'T12a memZ (CopyDataSet of memX, no table): its own home with LINKED_FROM=memX' (($hz -match 'LINKED_FROM=memX') -and (Has $r 'memZ (TFDMemTable) -> HOME @frmTt1.memZ (linked from memX)') -and ((Line $r 'insert DL_FIELDS_INFO @frmTt1.memZ|QTY:') -ne '')) "[$hz]`n$($r.Out)"
  Check 'T12b memY: FieldDefs lines in FIELD_DEFS' ($hy -match "FIELD_DEFS=FieldDefs = <\\r\\n  item\\r\\n    Name = 'UNITID'") "[$hy]"
  $b1 = Line $r 'insert DL_FIELDS_INFO UNITS|NAME:'
  Check 'B1 real-table data field: FIELD_PROPS = Required + ReadOnly, no Origin' ($b1.EndsWith('STRING_SIZE=30; FIELD_PROPS=Required = True\r\nReadOnly = True') -and ($b1 -notmatch 'Origin')) "[$b1]"
  $b2 = Line $r 'insert DL_FIELDS_INFO @frmTt1.memX|NAME:'
  Check 'B2 home data field: FIELD_PROPS = Required + EditMask; string Size only in STRING_SIZE' ($b2 -ceq "insert DL_FIELDS_INFO @frmTt1.memX|NAME:  -> FIELD_KIND=1; DISPLAY_LABEL=Tool name; FIELD_AS_TYPE=AsString; VAR_TYPE=string; STRING_SIZE=40; FIELD_PROPS=Required = True\r\nEditMask = '>aaa;1;_'") "[$b2]"
  $b3 = Line $r 'insert DL_FIELDS_INFO @frmTt1.memX|PRICE:'
  Check 'B3 TBCDField: Precision and Size in FIELD_PROPS' ($b3.EndsWith('FIELD_PROPS=Precision = 10\r\nSize = 2')) "[$b3]"

  # ---- apply, check, round trip ----
  $a = ReadDfm $x @($dfm, $long) @('--apply')
  $r2 = ReadDfm $x @($dfm, $long)
  Check 'T1d apply; a second read proposes no change' (($a.Code -eq 0) -and (Has $r2 'direction dfm-to-repo, 2 changes, 2 blocked')) "$($a.Out)`n---`n$($r2.Out)"
  $c = Run @('repo', 'check', '--repo', $x)
  $known = 'ERROR lookup-incomplete @frmTt1.memY.UNITNAME: lookup wiring needs DESTTABLE and DESTVALUE (missing: DESTTABLE)'
  Check 'T13a repo check reads home rows like table rows: only the code-set lookup of memY (T11) is reported' ($c.Out.Contains($known) -and ($c.Out -match 'check: 1 findings') -and ($c.Out.Replace($known, '') -notmatch '@frmTt1')) "exit=$($c.Code)`n$($c.Out)"

  # ---- schema 8 ----
  $s8 = Join-Path $f1 's8.dlrepo'
  $rs = Schema8 (NewRepo $f1 'e9') $s8
  $i8 = Run @('repo', 'info', '--repo', $s8)
  $r8 = ReadDfm $s8 @($dfm)
  Check 'T5a the fixture repository is schema 8' (($rs.Code -eq 0) -and ($i8.Out -match 'schema_version: 8')) "$($rs.Out)`n$($i8.Out)"
  Check 'T5b schema 8: no home, ONE warning, memX unresolved as in 1.65' (($r8.Code -eq 0) -and ((Count $r8.Out 'run repo migrate --apply') -eq 1) -and (Has $r8 'warning: the repository is schema 8: the fields of 3 datasets with no table are not read (run repo migrate --apply)') -and -not (Has $r8 '@frmTt1') -and (Has $r8 'memX (TFDMemTable) -> UNRESOLVED (no TableName and no SQL in the DFM)')) $r8.Out
  $null = ReadDfm $s8 @($dfm) @('--apply')
  $before = Backup $s8
  $m0 = Run @('repo', 'migrate', '--repo', $s8)
  $m1 = Run @('repo', 'migrate', '--repo', $s8, '--apply')
  $after = Backup $s8
  $same = ($before -replace '(?m)^#DLREPO 8', '#DLREPO 11' -replace '(?m)^META_VALUE=8(\r?)$', 'META_VALUE=11$1') + "#end DL_DATASET_HOMES 0`r`n#end DL_FIELD_PROVENANCE 0`r`n#end DL_GRID_VIEW_EVENTS 0`r`n"
  Check 'T4a migrate 8 -> 11 dry run: create DL_DATASET_HOMES, DL_FIELD_PROVENANCE, nothing else' (($m0.Code -eq 0) -and ($m0.Out -match 'v8 -> v11: create DL_DATASET_HOMES, DL_FIELD_PROVENANCE, DL_GRID_VIEW_EVENTS, ALIGNMENT -2 to NULL in 0 rows, user_version 11')) $m0.Out
  Check 'T4b migrate --apply: schema 11, every row kept (the backup differs by the version and the new empty table only)' (($m1.Code -eq 0) -and ((Run @('repo', 'info', '--repo', $s8)).Out -match 'schema_version: 11') -and ($after -ceq $same)) "$($m1.Out)`n---`n$after"
  $rt = Join-Path $f1 'rt.dlrepo'
  $bkf = Join-Path $work 'rt.txt'
  [IO.File]::WriteAllText($bkf, (Backup $x))
  $null = Run @('repo', 'restore', '--repo', $rt, '--in', $bkf)
  Check 'T4c #DLREPO 11 backup with homes restores and backs up byte-equal' (((Text $bkf).StartsWith('#DLREPO 11')) -and ((Text $bkf).Contains('[DL_DATASET_HOMES @frmTt1.memX]')) -and ((Backup $rt) -ceq (Text $bkf))) (Text $bkf)

  # ---- write-dfm ----
  $w6 = Forms 'w6'
  $d6 = Join-Path $w6 'uTt1.dfm'
  [IO.File]::WriteAllText($d6, ((Text $d6) -replace "(?ms)^    object memXTOTAL: TFloatField\r\n.*?^    end\r\n", ''), [Text.Encoding]::ASCII)
  $gone = -not (Text $d6).Contains('memXTOTAL')
  $wd = Run @('repo', 'write-dfm', '--repo', $x, '--dfm', $d6, '--direction', 'repo-to-dfm', '--dataset', 'memX', '--names', 'all', '--apply')
  $t6 = Text $d6
  $bt = [regex]::Match((BlockOf $t6 'memX'), "(?ms)^    object memXTOTAL\d*: TFloatField\r?\n.*?^    end").Value # the unit still names memXTOTAL: the writer picks a free name
  Check 'T6a write-dfm adds TOTAL back to memX only' ($gone -and ($wd.Code -eq 0) -and $bt.Contains('FieldKind = fkCalculated') -and $bt.Contains("DisplayFormat = '0.0'") -and ((Count $t6 "FieldName = 'TOTAL'") -eq 1)) "gone=$gone exit=$($wd.Code)`n$($wd.Out)`n---`n$t6"
  . (Join-Path $PSScriptRoot 'lib\DfmLoadCheck.ps1')
  if (-not $SkipCompile) {
    $lf = @(Test-DfmLoads @($d6))
    Check 'T6b the written DFM loads (Delphi text reader)' ((Test-DfmLoadsChecker) -and ($lf.Count -eq 0)) ($lf -join '; ')
  }

  # ---- gen-calc ----
  $w7 = Forms 'w7'
  $p7 = Join-Path $w7 'uTt1.pas'
  [IO.File]::WriteAllText($p7, ((Text $p7) -replace "(?m)^  memX(DOUBLED|TOTAL)\.As\w+ := [^\r\n]*\r\n", ''), [Text.Encoding]::ASCII) # the handler without its hand code
  $g = Run @('repo', 'gen-calc', '--repo', $x, '--dfm', (Join-Path $w7 'uTt1.dfm'), '--dataset', 'memX', '--apply')
  $t7 = Text $p7
  $rg = [Math]::Max(0, $t7.IndexOf("{`$REGION 'DLFR memX.OnCalcFields"))
  $iD = $t7.IndexOf('memXDOUBLED.AsInteger :=', $rg)
  $iT = $t7.IndexOf('memXTOTAL.AsFloat :=', $rg)
  Check 'T7a gen-calc writes the volatile region of memX, DOUBLED before TOTAL' (($g.Code -eq 0) -and ($t7.Contains("{`$REGION 'DLFR memX.OnCalcFields")) -and ($iD -gt 0) -and ($iT -gt $iD)) "exit=$($g.Code) D=$iD T=$iT`n$($g.Out)`n---`n$t7"
  if (-not $SkipCompile) {
    [IO.File]::WriteAllText((Join-Path $w7 'Tt1Probe.dpr'), "program Tt1Probe;`r`n`r`nuses`r`n  uTt1 in 'uTt1.pas';`r`n`r`nbegin`r`nend.`r`n", [Text.Encoding]::ASCII)
    $cb = Join-Path $w7 'c.bat'
    $clog = Join-Path $w7 'c.log'
    [IO.Directory]::CreateDirectory((Join-Path $w7 'o')) | Out-Null
    [IO.File]::WriteAllText($cb, (@('@echo off', "call `"$rsvars`"", "cd /D `"$w7`"", 'dcc64 -B -Q -NUo -Eo -NSSystem;Winapi;System.Win;Vcl;Data;FireDAC Tt1Probe.dpr', 'echo BUILD_EXITCODE=%errorlevel%') -join "`r`n"), [Text.Encoding]::ASCII)
    while (@(Get-Process dcc32, dcc64 -ErrorAction SilentlyContinue).Count -ge 3) { Start-Sleep -Seconds 60 }
    Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $cb + '" > "' + $clog + '" 2>&1"') -Wait -NoNewWindow
    $cl = Text $clog
    Check 'T7b the form with the generated region compiles (dcc64)' (($cl -match 'BUILD_EXITCODE=0') -and ($cl -notmatch 'Error: [EF]\d+')) (($cl -split "`n" | Where-Object { $_ -match 'Error|Fatal' } | Select-Object -First 5) -join ' ')
  }

  # ---- Firebird-side generators skip homes ----
  $o8 = Join-Path $work 'orm'
  [IO.Directory]::CreateDirectory($o8) | Out-Null
  $go = Run @('repo', 'gen-orm', '--repo', $x, '--code-dir', $o8)
  $gd = Run @('repo', 'gen-dataservice', '--repo', $x, '--server-dir', $o8, '--client-dir', $o8)
  $gc = Run @('repo', 'gen-const', '--repo', $x, '--output', (Join-Path $o8 'uConst.pas'), '--dry-run')
  $gcu = Join-Path $o8 'uConst2.pas'
  $gw = Run @('repo', 'gen-const', '--repo', $x, '--output', $gcu)
  $gct = if (Test-Path $gcu) { Text $gcu } else { '' }
  Check 'T8a gen-orm: ITEMS planned, no home' (($go.Code -eq 0) -and ($go.Out -match 'ITEMS') -and ($go.Out -notmatch '@frmTt1')) $go.Out
  Check 'T8b gen-dataservice: ITEMS planned, no home' (($gd.Code -eq 0) -and ($gd.Out -match 'ITEMS') -and ($gd.Out -notmatch '@frmTt1')) $gd.Out
  Check 'T8c gen-const: the unit holds ITEMS rows and no home row' (($gw.Code -eq 0) -and $gct.Contains("'ITEMS'") -and -not $gct.Contains('@frmTt1')) "$($gw.Out)`n$($gc.Out)"
  $at = Run @('repo', 'alter-table', '--table', '@frmTt1.memX', '--direction', 'repo-to-db', '--connection', 'Database=none.fdb', '--repo', $x)
  Check 'T8d alter-table refuses a home before connecting' (($at.Code -ne 0) -and ($at.Out -match 'dataset home')) "exit=$($at.Code) $($at.Out)"

  # ---- --project-dfms ----
  $f9 = Forms 'f9'
  $db9 = Join-Path $work 'f9.sqlite'
  $ix = Run @('index', $f9, '--db', $db9)
  $y = NewRepo $work 'y'
  $e9 = ReadDfm $y @((Join-Path $f9 'uTt1.dfm'), (Join-Path $f9 'uTt1Long.dfm')) @('--db', $db9)
  $p9 = Run @('repo', 'read-dfm', '--repo', $y, '--project-dfms', '--direction', 'dfm-to-repo', '--db', $db9)
  $tl = { param($o) ([regex]::Match($o, '(?m)^total [^\n]*$')).Value }
  Check 'T9a --project-dfms: the same totals as the explicit --dfm list' (($ix.Code -eq 0) -and ($p9.Code -eq 0) -and ((& $tl $p9.Out) -ne '') -and ((& $tl $p9.Out) -eq (& $tl $e9.Out)) -and ((& $tl $p9.Out) -match '^total 7 datasets')) "explicit: $(& $tl $e9.Out)`nproject: $(& $tl $p9.Out)`n$($p9.Out)"
  $u9 = Run @('repo', 'read-dfm', '--repo', $y, '--project-dfms', '--direction', 'dfm-to-repo')
  Check 'T9b --project-dfms without --db is a usage error (exit 2)' ($u9.Code -eq 2) "exit=$($u9.Code) $($u9.Out)"

  # ---- repo check: a home whose DFM is gone ----
  $cz = Join-Path $f1 'cz.dlrepo'
  $bz = Join-Path $work 'cz.txt'
  [IO.File]::WriteAllText($bz, (Backup $x))
  $null = Run @('repo', 'restore', '--repo', $cz, '--in', $bz)
  [IO.File]::Delete($dfm)
  $c2 = Run @('repo', 'check', '--repo', $cz)
  Check 'T13b repo check: a home whose DFM is gone is reported, the rows stay' (($c2.Out -match 'dataset-home-missing[^\n]*@frmTt1\.memX[^\n]*uTt1\.dfm') -and ((Backup $cz) -ceq (Text $bz))) "exit=$($c2.Code)`n$($c2.Out)"
}
finally {
  if ($env:DL_KEEP_WORKDIR -ne '1') { try { [IO.Directory]::Delete($work, $true) } catch { } }
}
Write-Host ("pass={0} fail={1}" -f $script:Pass, $script:Fail)
if ($script:Failed) { Write-Host 'V167 TT-1: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'V167 TT-1: PASS' -ForegroundColor Green
exit 0
