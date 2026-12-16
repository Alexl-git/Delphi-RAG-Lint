#Requires -Version 7.3
<#
  run_v161_FR2FIELDS.ps1 -- lane FR2-FIELDS (1.61, PLAN-161 row 3, CONTRACTS-161 section 6): non-data dataset fields
  (lookup, calc, internal-calc, aggregate) with ALL their DFM properties in `repo read-dfm` / `repo write-dfm`
  (schema 7: DL_FIELDS_INFO.LOOKUP_DATASET, LOOKUP_CACHE, FIELD_PROPS).

  Fixtures tests\fixtures\fieldrepo\fr2fields: uItems.dfm states the fields, uDst.dfm has only the data fields; both
  forms hold TWO datasets that read UNITS (qryUnits, qryUnits2), so only the stored LOOKUP_DATASET says which one.
    F1  a lookup: LOOKUP_DATASET as the DFM names it, LOOKUP_CACHE 1, FIELD_PROPS = the other stated lines
    F2  a calc field: FIELD_PROPS without DisplayLabel (own column) and OnGetText (event column)
    F3  an aggregate: GroupingLevel, IndexName, Active, Visible in FIELD_PROPS; Expression stays in CALC_BODY
    F4  a data field (Required = True): FIELD_PROPS = Required = True (1.67 TT-1 part B); LOOKUP_* only on the lookup row
    F5  apply; a second read has no change; the backup holds the cells
    F6  LookupCache = False in the DFM: update LOOKUP_CACHE 1 -> 0
    F7  a schema-6 repository: read-dfm works, one warning, no schema-7 cell named
    W1  write-dfm: the lookup is wired to the STORED dataset although two datasets read UNITS
    W2  the lookup block has LookupCache and the FIELD_PROPS lines
    W3  the calc block has the FIELD_PROPS lines
    W4  the aggregate block has GroupingLevel / IndexName / Active, Visible once (stated by a column and a line)
    W5  apply; read-dfm of the written form proposes no change of a non-data row (round trip)
    W6  negative: a FIELD_PROPS line the class does not publish is not written and is warned; the field still is
    W7  positive control of W1: a LOOKUP_DATASET that is no dataset of the form leaves the 1.60 rule (blocked, named)
  Run: pwsh -File tests\autotest\run_v161_FR2FIELDS.ps1 [-Exe <drag-lint.exe>]
#>
[CmdletBinding()]
param([string]$Exe = '')
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$Repo = (Resolve-Path "$PSScriptRoot\..\..").Path
$ErrorActionPreference = 'Continue'
$script:Failed = $false
$script:Pass = 0
$script:Fail = 0
function Check($n, $ok, $d = '') {
  Write-Host ("[{0}] {1} {2}" -f (@('FAIL','PASS')[[int][bool]$ok]), $n, $(if ($ok) { '' } else { $d })) -ForegroundColor (@('Red','Green')[[int][bool]$ok])
  if ($ok) { $script:Pass++ } else { $script:Fail++; $script:Failed = $true }
}
Write-Host '== v161 FR2-FIELDS: non-data fields in read-dfm / write-dfm ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$work = Join-Path ([IO.Path]::GetTempPath()) ('dl-fr2fields-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
function Run([string[]]$a) {
  $o = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>&1 | ForEach-Object { "$_" } }
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = (($o | ForEach-Object { "$_" }) -join "`n") }
}
function ReadDfm($dfm, $r, [string[]]$more = @()) { Run (@('repo', 'read-dfm', '--repo', $r, '--dfm', $dfm, '--direction', 'dfm-to-repo') + $more) }
function WriteDfm($dfm, $r, [string[]]$more = @()) { Run (@('repo', 'write-dfm', '--repo', $r, '--dfm', $dfm, '--direction', 'repo-to-dfm', '--dataset', 'qryItems', '--names', 'all') + $more) }
function Has($r, $text) { $r.Out.Contains($text) }
function Line($r, $key) { $m = [regex]::Match($r.Out, '(?m)^\[\d+\] insert DL_FIELDS_INFO ' + [regex]::Escape($key) + ':  -> (.*)$'); if ($m.Success) { $m.Groups[1].Value } else { '' } }
function Text($f) { [IO.File]::ReadAllText($f, [Text.Encoding]::Latin1) }
# the DFM block of one component: from its object line to the end at the same indentation
function BlockOf($t, $name) { $m = [regex]::Match($t, '(?ms)^( *)object ' + [regex]::Escape($name) + ':.*?^\1end\r?$'); if ($m.Success) { $m.Value } else { '' } }
function Count($text, $what) { [regex]::Matches($text, [regex]::Escape($what)).Count }
function Backup($r) { $f = Join-Path $work ('bk-' + [guid]::NewGuid().ToString('N') + '.txt'); $null = Run @('repo', 'backup', '--repo', $r, '--output', $f); Text $f }
# a copy of repository $from whose backup text $edit changes
function EditRepo($from, $to, [scriptblock]$edit) {
  $f = Join-Path $work ('ed-' + [guid]::NewGuid().ToString('N') + '.txt')
  [IO.File]::WriteAllText($f, (& $edit (Backup $from)))
  $r = Run @('repo', 'restore', '--repo', $to, '--in', $f)
  if ($r.Code -ne 0) { Write-Host "restore failed: $($r.Out)" -ForegroundColor Red; $script:Failed = $true }
}
function Forms($name) {
  $d = Join-Path $work $name
  [IO.Directory]::CreateDirectory($d) | Out-Null
  Get-ChildItem (Join-Path $Repo 'tests\fixtures\fieldrepo\fr2fields') -File | ForEach-Object { [IO.File]::Copy($_.FullName, (Join-Path $d $_.Name)) }
  $d
}
try {
  $f1 = Forms 'f1'
  $x = Join-Path $work 'x.dlrepo'
  $null = Run @('repo', 'init', '--repo', $x)
  $r = ReadDfm (Join-Path $f1 'uItems.dfm') $x
  $lk = Line $r 'ITEMS|UNITNAME'
  $calc = Line $r 'ITEMS|TOTAL'
  $agg = Line $r 'ITEMS|SUMQ'
  Check 'F1 lookup: LOOKUP_DATASET, LOOKUP_CACHE, FIELD_PROPS' ($lk.Contains('LOOKUP_DATASET=qryUnits2; LOOKUP_CACHE=1; FIELD_PROPS=ReadOnly = True\r\nTag = 7;') -and $lk.EndsWith('DESTTABLE=UNITS')) "exit=$($r.Code) [$lk]`n$($r.Out)"
  # 1.62 ORM3-FILL OQ3 caption rule: a label equal to the derived default caption (TOTAL -> Total) is not planned, so DISPLAY_LABEL=Total is absent; a different label would still show
Check 'F2 calc: FIELD_PROPS without DisplayLabel and OnGetText' ($calc.Contains('FIELD_PROPS=ProviderFlags = []\r\nTag = 3') -and ($calc -notmatch 'DISPLAY_LABEL=(?!Total)') -and ($calc -notmatch 'FIELD_PROPS=[^;]*(DisplayLabel|OnGetText)')) "[$calc]"
  Check 'F3 aggregate: FIELD_PROPS lines, Expression stays in CALC_BODY' ($agg.Contains("FIELD_PROPS=Active = True\r\nVisible = True\r\nGroupingLevel = 1\r\nIndexName = 'ixUnit'") -and $agg.Contains('CALC_BODY=SUM(QTY)') -and ($agg -notmatch 'FIELD_PROPS=[^;]*Expression')) "[$agg]"
  $qty = Line $r 'ITEMS|QTY'
  Check 'F4 a data field: FIELD_PROPS = its other stated lines (1.67 TT-1 part B), LOOKUP_* only on the lookup' (($qty -ne '') -and $qty.EndsWith('FIELD_PROPS=Required = True') -and ($qty -notmatch 'LOOKUP_') -and ($calc -notmatch 'LOOKUP_') -and ($agg -notmatch 'LOOKUP_')) "[$qty] [$calc] [$agg]"
  $a = ReadDfm (Join-Path $f1 'uItems.dfm') $x @('--apply')
  $r2 = ReadDfm (Join-Path $f1 'uItems.dfm') $x
  $bk = Backup $x
  Check 'F5 apply; a second read has no change; the backup holds the cells' (($a.Code -eq 0) -and (Has $r2 'direction dfm-to-repo, 0 changes') -and $bk.Contains('LOOKUP_DATASET=qryUnits2') -and ($bk -match '(?m)^LOOKUP_CACHE=1\r?$')) "$($a.Out)`n$($r2.Out)"
  $dfm6 = Join-Path $f1 'uItems.dfm'
  [IO.File]::WriteAllText($dfm6, (Text $dfm6).Replace('LookupCache = True', 'LookupCache = False'), [Text.Encoding]::ASCII)
  $r3 = ReadDfm $dfm6 $x
  Check 'F6 LookupCache False: update LOOKUP_CACHE 1 -> 0, checked' (($r3.Out -match '(?m)^\[\d+\] update DL_FIELDS_INFO ITEMS\|UNITNAME LOOKUP_CACHE: 1 -> 0$') -and (Has $r3 'direction dfm-to-repo, 1 changes, 0 blocked, 0 unchecked')) $r3.Out
  # a schema-6 repository: the backup of an empty one, version lines set to 6, restored into a new file
  $e7 = Join-Path $work 'e7.dlrepo'
  $null = Run @('repo', 'init', '--repo', $e7)
  $t6 = (Backup $e7) -replace '(?m)^#DLREPO 11', '#DLREPO 6' -replace '(?m)^META_VALUE=11', 'META_VALUE=6' -replace '(?m)^#end DL_(GRID_CONTAINERS|TABLES_INFO|INDICES|INDEX_SEGMENTS|ENUM_TYPES|DATASET_HOMES|FIELD_PROVENANCE|GRID_VIEW_EVENTS) 0\r?\n', ''
  $b6 = Join-Path $work 'v6.txt'
  [IO.File]::WriteAllText($b6, $t6)
  $v6 = Join-Path $work 'v6.dlrepo'
  $rs = Run @('repo', 'restore', '--repo', $v6, '--in', $b6)
  $i6 = Run @('repo', 'info', '--repo', $v6)
  $f7 = Forms 'f7'
  $r6 = ReadDfm (Join-Path $f7 'uItems.dfm') $v6 @('--apply')
  Check 'F7a the fixture repository is schema 6' (($rs.Code -eq 0) -and ($i6.Out -match 'schema[^\n]*\b6\b')) "$($rs.Out)`n$($i6.Out)"
  Check 'F7b schema 6: read-dfm applies, one warning, no schema-7 cell' (($r6.Code -eq 0) -and ((Count $r6.Out 'run repo migrate --apply') -eq 1) -and ($r6.Out -match 'warning: the repository is schema 6: the lookup dataset, lookup cache and other properties of 3 non-data fields are not read') -and -not ($r6.Out -match 'LOOKUP_DATASET|FIELD_PROPS')) $r6.Out

  # ---- write-dfm ----
  $w1 = Forms 'w1'
  $y = Join-Path $work 'y.dlrepo'
  $null = Run @('repo', 'init', '--repo', $y)
  $null = ReadDfm (Join-Path $w1 'uItems.dfm') $y @('--apply')
  $dst = Join-Path $w1 'uDst.dfm'
  $p = WriteDfm $dst $y
  Check 'W1 the lookup is wired to the stored dataset (two datasets read UNITS)' (($p.Out -match '(?m)^\[\d+\] insert uDst\.dfm qryItemsUNITNAME:  -> TStringField;[^\n]*LookupDataSet = qryUnits2') -and -not (Has $p '2 datasets read UNITS')) $p.Out
  $ap = WriteDfm $dst $y @('--apply')
  $t = Text $dst
  $bl = BlockOf $t 'qryItemsUNITNAME'
  $bc = BlockOf $t 'qryItemsTOTAL'
  $ba = BlockOf $t 'qryItemsSUMQ'
  Check 'W2 lookup block: LookupDataSet, LookupCache, ReadOnly, Tag' (($ap.Code -eq 0) -and $bl.Contains('LookupDataSet = qryUnits2') -and $bl.Contains('LookupCache = True') -and $bl.Contains('ReadOnly = True') -and $bl.Contains('Tag = 7')) "exit=$($ap.Code)`n$($ap.Out)`n---`n$t"
  Check 'W3 calc block: ProviderFlags and Tag' ($bc.Contains('ProviderFlags = []') -and $bc.Contains('Tag = 3') -and $bc.Contains('FieldKind = fkCalculated')) $bc
  Check 'W4 aggregate block: GroupingLevel, IndexName, Active; Visible once' ($ba.Contains('GroupingLevel = 1') -and $ba.Contains("IndexName = 'ixUnit'") -and $ba.Contains('Active = True') -and ((Count $ba 'Visible = True') -eq 1) -and $ba.Contains("Expression = 'SUM(QTY)'")) $ba
  $rr = ReadDfm $dst $y
  Check 'W5 round trip: no change of a non-data row of ITEMS' (($rr.Code -eq 0) -and ($rr.Out -notmatch '(?m)^\[\d+\] (insert|update) DL_FIELDS_INFO ITEMS\|(UNITNAME|TOTAL|SUMQ)')) $rr.Out
  # W6: an unknown property line in FIELD_PROPS of TOTAL
  $w6 = Forms 'w6'
  $z = Join-Path $work 'z.dlrepo'
  # a multi-line backup value: `NAME:` then ` |line` per line, a CR inside the value written as \r
  EditRepo $y $z { param($b) [regex]::Replace($b, '(?s)(\[DL_FIELDS_INFO ITEMS\|TOTAL\].*?FIELD_PROPS:\r\n) \|ProviderFlags', '${1} |Bogus = 1\r' + "`r`n" + ' |ProviderFlags') }
  $bz = Backup $z
  $q = WriteDfm (Join-Path $w6 'uDst.dfm') $z @('--apply')
  $tq = BlockOf (Text (Join-Path $w6 'uDst.dfm')) 'qryItemsTOTAL'
  Check 'W6a the edited repository holds the unknown line' ($bz -match 'FIELD_PROPS:\r\n \|Bogus = 1\\r\r\n \|ProviderFlags') $bz
  Check 'W6b negative: an unknown FIELD_PROPS line is not written, warned; the field and its other lines are' (($q.Code -eq 0) -and ($tq -ne '') -and -not $tq.Contains('Bogus') -and $tq.Contains('Tag = 3') -and ($q.Out -match 'warning: [^\n]*qryItemsTOTAL[^\n]*Bogus[^\n]*not written')) "$($q.Out)`n---`n$tq"
  # W7: a stored LOOKUP_DATASET the form does not have
  $w7 = Forms 'w7'
  $v = Join-Path $work 'v.dlrepo'
  EditRepo $y $v { param($b) $b.Replace('LOOKUP_DATASET=qryUnits2', 'LOOKUP_DATASET=qryNowhere') }
  $q7 = WriteDfm (Join-Path $w7 'uDst.dfm') $v
  Check 'W7 positive control: a stored dataset not in the form leaves the 1.60 rule, named' (($q7.Out -match "insert uDst\.dfm qryItemsUNITNAME:[^\n]*\n  BLOCKED: 2 datasets read UNITS: qryUnits qryUnits2") -and ($q7.Out -match 'qryNowhere')) $q7.Out
}
finally {
  if ($env:DL_KEEP_WORKDIR -ne '1') { try { [IO.Directory]::Delete($work, $true) } catch { } }
}
Write-Host ("pass={0} fail={1}" -f $script:Pass, $script:Fail)
if ($script:Failed) { Write-Host 'V161 FR2-FIELDS: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'V161 FR2-FIELDS: PASS' -ForegroundColor Green
exit 0
