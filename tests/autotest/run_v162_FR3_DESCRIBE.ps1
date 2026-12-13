#Requires -Version 7.3
<#
  run_v162_FR3_DESCRIBE.ps1 -- lane FR3-CLI (1.62): `repo describe`, the frozen reader contract of FR3-SDK / FR3-FDGP
  (docs\wiki\repo-describe.md). Fixtures tests\fixtures\fr3: fr3-s4 / s6 / s7.txt (text backups of schema 4, 6, 7) and
  expected\s<N>-<case>.json (18 goldens; gen-fixtures.ps1 is the PowerShell reference implementation).
    R   each fixture restores and backs up byte-equal (the fixtures are valid text backups)
    G   18 goldens: plain, overlay, overlay-other, nooverlay, kinds-all, kinds-table x schema 4 / 6 / 7 (exact text,
        `repo` blanked); the JSON is ONE LF-terminated line without CR
    C   positive controls: the overlay changes CAPTION / WIDTH / COLUMN_* of QTY only; a caption that differs from the
        field name only in case ("Folder_Id") is source `default` (OQ3: trimmed, case-insensitive); an unbound field is
        offered `unchecked`; schema 4 has no unbound field
    E   errors: unknown table (2, nearest names), no --table (2), --form without --view (2), unknown kind (2), missing
        repository (1), --json error object; table name matched case-insensitively and printed as stored; text mode
  Run: pwsh -File tests\autotest\run_v162_FR3_DESCRIBE.ps1 [-Exe <drag-lint.exe>]
#>
[CmdletBinding()]
param([string]$Exe = '')
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$Fix = (Resolve-Path "$PSScriptRoot\..\fixtures\fr3").Path
$script:Pass = 0
$script:Fail = 0
function Check($n, $ok, $d = '') {
  Write-Host ("[{0}] {1} {2}" -f (@('FAIL','PASS')[[int][bool]$ok]), $n, $(if ($ok) { '' } else { $d })) -ForegroundColor (@('Red','Green')[[int][bool]$ok])
  if ($ok) { $script:Pass++ } else { $script:Fail++ }
}
Write-Host '== v162 FR3-CLI: repo describe ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$work = Join-Path ([IO.Path]::GetTempPath()) ('dl-fr3desc-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
# raw stdout / stderr / exit code of one engine run
function Run([string[]]$a) {
  $psi = [Diagnostics.ProcessStartInfo]::new($Exe)
  foreach ($x in $a) { $psi.ArgumentList.Add($x) }
  $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.UseShellExecute = $false
  $psi.StandardOutputEncoding = [Text.Encoding]::Latin1; $psi.StandardErrorEncoding = [Text.Encoding]::Latin1
  $p = [Diagnostics.Process]::Start($psi)
  $eo = $p.StandardError.ReadToEndAsync(); $o = $p.StandardOutput.ReadToEnd(); $p.WaitForExit()
  [pscustomobject]@{ Code = $p.ExitCode; Out = $o; Err = $eo.Result }
}
# the DL_FIELDS_INFO / DL_GRID_COLUMNS sections of a text backup (header, meta and the schema-8/9 trailers left out)
function DataSections([string]$f) { $o = [Collections.Generic.List[string]]::new(); $keep = $false
  foreach ($l in [IO.File]::ReadAllLines($f, [Text.Encoding]::Latin1)) { if ($l -match '^\[(\S+)') { $keep = $Matches[1] -in 'DL_FIELDS_INFO', 'DL_GRID_COLUMNS' }; if ($keep) { $o.Add($l) }; if ($l -match '^#end ') { $keep = $false } }
  $o -join "`n" }
function Blank([string]$s) { [regex]::Replace($s, '"repo":"(?:[^"\\]|\\.)*"', '"repo":"<REPO>"') }
$repos = @{}
foreach ($v in 4, 6, 7) {
  $r = Join-Path $work "fr3-s$v.dlrepo"; $repos[$v] = $r
  $x = Run @('repo', 'restore', '--in', "$Fix\fr3-s$v.txt", '--repo', $r, '--format', 'text')
  $b = Join-Path $work "back-s$v.txt"
  $y = Run @('repo', 'backup', '--repo', $r, '--output', $b)
  $same = (Test-Path $b) -and ([IO.File]::ReadAllText($b, [Text.Encoding]::Latin1) -ceq [IO.File]::ReadAllText("$Fix\fr3-s$v.txt", [Text.Encoding]::Latin1))
  if ($v -eq 7) { $same = (Test-Path $b) -and ((DataSections $b) -ceq (DataSections "$Fix\fr3-s$v.txt")) }  # FR-BUGS B3: s7 restores to schema 10 (own check B3a/B3b)
  Check "R$v fixture schema $v restores and backs up byte-equal" ($x.Code -eq 0 -and $y.Code -eq 0 -and $same) "restore=$($x.Code) $($x.Err) backup=$($y.Code)"
}
$cases = @(
  @{ n = 'plain'; a = @('--table', 'FOLDERS') },
  @{ n = 'overlay'; a = @('--table', 'FOLDERS', '--form', 'FoldersForm', '--view', 'gridFolders') },
  @{ n = 'overlay-other'; a = @('--table', 'FOLDERS', '--form', 'FoldersForm', '--view', 'gridOther') },
  @{ n = 'nooverlay'; a = @('--table', 'FOLDERS', '--form', 'NoForm', '--view', 'noView') },
  @{ n = 'kinds-all'; a = @('--table', 'FOLDERS', '--kinds', 'data,calc,lookup,internal-calc,aggregate,unbound') },
  @{ n = 'kinds-table'; a = @('--table', 'KINDS') })
foreach ($v in 4, 6, 7) {
  foreach ($c in $cases) {
    $r = Run (@('repo', 'describe', '--repo', $repos[$v]) + $c.a + '--json')
    $gold = [IO.File]::ReadAllText("$Fix\expected\s$v-$($c.n).json", [Text.Encoding]::Latin1).TrimEnd("`r", "`n")
    $act = Blank $r.Out
    $oneLine = $r.Out.EndsWith("`n") -and -not $r.Out.Contains("`r") -and ($r.Out.TrimEnd("`n").IndexOf("`n") -lt 0)
    Check "G s$v-$($c.n)" ($r.Code -eq 0 -and $oneLine -and $act.TrimEnd("`n") -ceq $gold) "exit=$($r.Code) err=$($r.Err) out=$($r.Out.Substring(0, [Math]::Min(300, $r.Out.Length)))"
  }
}
function Doc($v, [string[]]$a) { $r = Run (@('repo', 'describe', '--repo', $repos[$v]) + $a + '--json'); $r.Out | ConvertFrom-Json | ForEach-Object { $_ } }
function Fld($d, $n) { $d.fields | Where-Object { $_.field -eq $n } | Select-Object -First 1 }
$plain = Doc 7 @('--table', 'FOLDERS'); $ov = Doc 7 @('--table', 'FOLDERS', '--form', 'FoldersForm', '--view', 'gridFolders')
$q0 = Fld $plain 'QTY'; $q1 = Fld $ov 'QTY'
Check 'C1 overlay changes CAPTION / WIDTH of QTY' ($q0.attrs.CAPTION -ne $q1.attrs.CAPTION -and $q1.source.CAPTION -eq 'grid' -and $q1.attrs.WIDTH -eq '75' -and $q0.attrs.WIDTH -eq '63') ($q1.attrs | ConvertTo-Json -Compress)
Check 'C2 overlay adds COLUMN_NAME / COLUMN_INDEX only to QTY' ($q1.attrs.COLUMN_NAME -eq 'colQty' -and $null -eq $q0.attrs.COLUMN_NAME -and $null -eq (Fld $ov 'NAME').attrs.COLUMN_NAME)
$c1 = Fld $plain 'CREATED'
Check 'C3 positive control: CREATED has no ALIGNMENT / EVENTS / PROPERTIES_CLASS, QTY has all three' ($null -eq $c1.attrs.ALIGNMENT -and $null -eq $c1.attrs.EVENTS -and $null -eq $c1.attrs.PROPERTIES_CLASS -and $q0.attrs.ALIGNMENT -eq '1' -and $q0.attrs.EVENTS -eq 'OnCustomDrawCell' -and $q0.attrs.PROPERTIES_CLASS)
$fid = Fld $plain 'FOLDER_ID'
Check 'C4 OQ3: caption "Folder_Id" equals the field name case-insensitively -> source default' ($fid.attrs.CAPTION -ceq 'Folder_Id' -and $fid.source.CAPTION -eq 'default' -and (Fld $plain 'KIND_NAME').source.CAPTION -eq 'field')
$bd = Fld $plain 'BADGE'
Check 'C5 unbound field: offer unchecked, UNBOUND_KIND graphic' ($bd.offer -eq 'unchecked' -and $bd.attrs.UNBOUND_KIND -eq 'graphic' -and $q0.offer -eq 'checked')
$p4 = Doc 4 @('--table', 'FOLDERS')
Check 'C6 schema 4: no BADGE (no UNBOUND_KIND column), schema number 4' ($p4.schema -eq 4 -and $null -eq (Fld $p4 'BADGE') -and $p4.fields.Count -eq ($plain.fields.Count - 1))
$cs = Doc 7 @('--table', 'folders')
Check 'C7 table matched case-insensitively, printed as stored' ($cs.table -ceq 'FOLDERS' -and $cs.fields.Count -eq $plain.fields.Count)
$e1 = Run @('repo', 'describe', '--repo', $repos[7], '--table', 'FOLDRS', '--json')
Check 'E1 unknown table: exit 2, nearest names, stderr line, --json error object' ($e1.Code -eq 2 -and $e1.Err -match '^drag-lint repo describe: unknown table "FOLDRS"; nearest: .*FOLDERS' -and $e1.Out -match '^\{"verb":"describe","error":"(?:[^"\\]|\\.)+","exit":2\}\n$') "$($e1.Err) | $($e1.Out)"
$e2 = Run @('repo', 'describe', '--repo', $repos[7])
Check 'E2 no --table: exit 2' ($e2.Code -eq 2 -and $e2.Err -match 'drag-lint repo describe: ') $e2.Err
$e3 = Run @('repo', 'describe', '--repo', $repos[7], '--table', 'FOLDERS', '--form', 'FoldersForm')
Check 'E3 --form without --view: exit 2' ($e3.Code -eq 2)
$e4 = Run @('repo', 'describe', '--repo', $repos[7], '--table', 'FOLDERS', '--kinds', 'data,bogus')
Check 'E4 unknown --kinds word: exit 2' ($e4.Code -eq 2 -and $e4.Err -match 'bogus')
$e5 = Run @('repo', 'describe', '--repo', (Join-Path $work 'missing.dlrepo'), '--table', 'FOLDERS', '--json')
Check 'E5 missing repository: exit 1, error object' ($e5.Code -eq 1 -and $e5.Out -match '^\{"verb":"describe","error":".+","exit":1\}\n$') "$($e5.Code) $($e5.Out)"
$t = Run @('repo', 'describe', '--repo', $repos[7], '--table', 'FOLDERS', '--form', 'NoForm', '--view', 'noView')
$tl = $t.Out -split "`n"
Check 'E6 text mode: TABLE line, FIELD lines, REMARK line' ($t.Code -eq 0 -and $tl[0] -match '^TABLE FOLDERS schema 10 repo ' -and ($tl | Where-Object { $_ -match '^FIELD QTY kind=data type=Integer size=0 caption="Qty" width=63 offer=checked$' }) -and ($tl | Where-Object { $_ -match '^REMARK no grid rows for form NoForm view noView on table FOLDERS' })) $t.Out
# FR-BUGS B3: a schema-7 text backup restores to the CURRENT schema (9, 1.67), data intact; positive control = the s6 fixture keeps its own schema
$p7 = Doc 7 @('--table', 'FOLDERS')
Check 'B3a schema-7 backup restores to schema 10 (describe says 10)' ($p7.schema -eq 10) "schema=$($p7.schema)"
$info = Run @('repo', 'info', '--repo', $repos[7])
Check 'B3b info reports schema 10 and the 7 -> 10 data is intact (11 field rows, 8 described FOLDERS fields)' ($info.Out -match '(?m)^schema_version: 10' -and $info.Out -match '(?m)^DL_FIELDS_INFO: 11 rows' -and $p7.fields.Count -eq 8) "$($info.Out) fields=$($p7.fields.Count)"
Check 'B3c control: the schema-6 fixture is not migrated by a restore' ((Doc 6 @('--table', 'FOLDERS')).schema -eq 6)
# FR-BUGS B1: CRLF inside a stored PROPERTIES value is emitted as LF (the SDK reader and the frozen contract say LF)
$crlfTxt = Join-Path $work 'fr3-s7-crlf.txt'
[IO.File]::WriteAllText($crlfTxt, [IO.File]::ReadAllText("$Fix\fr3-s7.txt", [Text.Encoding]::Latin1).Replace(" |MinValue=0`r`n", " |MinValue=0\r`r`n"), [Text.Encoding]::Latin1)
$crlfRepo = Join-Path $work 'crlf.dlrepo'
$rc = Run @('repo', 'restore', '--in', $crlfTxt, '--repo', $crlfRepo, '--format', 'text')
$bk = Join-Path $work 'crlf-back.txt'; $null = Run @('repo', 'backup', '--repo', $crlfRepo, '--output', $bk)
Check 'B1a control: the repository really holds CR in PROPERTIES (the backup escapes it as \r)' ($rc.Code -eq 0 -and [IO.File]::ReadAllText($bk, [Text.Encoding]::Latin1).Contains('MinValue=0\r')) "$($rc.Code) $($rc.Err)"
$jr = Run @('repo', 'describe', '--repo', $crlfRepo, '--table', 'FOLDERS', '--form', 'FoldersForm', '--view', 'gridFolders', '--json')
Check 'B1b describe --json emits LF, never CR, inside PROPERTIES' ($jr.Code -eq 0 -and $jr.Out.Contains('MinValue=0\nMaxValue=999') -and -not $jr.Out.Contains('\r')) $jr.Out.Substring(0, [Math]::Min(200, $jr.Out.Length))
[IO.Directory]::Delete($work, $true)
Write-Host ("`n{0} passed, {1} failed" -f $script:Pass, $script:Fail) -ForegroundColor $(if ($script:Fail) { 'Red' } else { 'Green' })
exit $(if ($script:Fail) { 1 } else { 0 })
