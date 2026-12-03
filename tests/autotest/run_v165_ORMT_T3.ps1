#Requires -Version 7.3
<#
  run_v165_ORMT_T3.ps1 -- 1.65 ORMT-T3 (ORM redo T3, OrmLegacyForm): repo adopt-regions adopts members written by an
  OLDER generator in strict mode. A member matches the generator when it equals it after a fixed list of named,
  documented equivalences (DRagLint.FieldRepo.OrmLegacyForm): autodoc-lines, end-tail-comment, identifier-case,
  param-p-prefix, dataservice-field-names, inject-attribute. Never a fuzzy match: any other difference keeps the member.
    L1  a legacy Create (ThreadStorage parameter, 'Inherited', 'end; // procedure') is adopted, its legacy forms listed
    L2  a legacy class declaration ([Spring.Container.Common.Inject], autodoc doc lines, an Obj parameter) is adopted
    L3  positive control: a legacy Create with one real code change stays kept
    L4  positive control: a legacy class declaration with one hand doc line stays kept
    L5  a parameter rename that would capture another identifier is not applied (kept)
    L6  a tail comment that is not on the list stays a difference (kept)
    L7  identifier case never reaches a string literal (kept)
    L8  --apply: strip = old bytes, the marker hash is the legacy body's own; update-orm after it: no REFUSED, markers kept
    L9  a second --apply changes nothing
    L10 --json: adopted[].legacy_forms names the forms used; [] for a strict match
  Run: pwsh -File tests\autotest\run_v165_ORMT_T3.ps1 [-Exe <drag-lint.exe>]
#>
[CmdletBinding()]
param([string]$Exe = '')
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Continue'
$script:pass = 0
$script:fail = 0
function Check($n, $ok, $d = '') {
  if ($ok) { $script:pass++; Write-Host "[PASS] $n" -ForegroundColor Green } else { $script:fail++; Write-Host "[FAIL] $n $d" -ForegroundColor Red }
}
Write-Host '== v165 ORMT-T3: adopt-regions legacy forms ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$work = Join-Path ([IO.Path]::GetTempPath()) ('dl-v165-ormtt3-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
$ansi = [Text.Encoding]::GetEncoding(1252)
function Run([string[]]$a) {
  $o = & { $ErrorActionPreference = 'Continue'; '' | & $Exe @a 2>&1 | ForEach-Object { "$_" } }
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = (($o | ForEach-Object { "$_" }) -join "`n") }
}
# stdout only (the JSON document); stderr dropped
function RunJson([string[]]$a) {
  $o = & { $ErrorActionPreference = 'Continue'; '' | & $Exe @a 2>$null }
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = (($o | ForEach-Object { "$_" }) -join "`n") }
}
function ReadText($f) { [IO.File]::ReadAllText($f, $ansi) }
function WriteText($f, $t) { [IO.File]::WriteAllText($f, $t, $ansi) }
function Hash($f) { (Get-FileHash -LiteralPath $f).Hash }
# the text with every adopt-regions marker LINE removed (CRLF or LF line ends)
function StripAdopt($t) { [regex]::Replace($t, "(?m)^[ \t]*\{\`$(?:END)?REGION 'DB-RAD A-[^']*'\}\r?\n", '') }
$starts = "\{\`$REGION 'DB-RAD (A-[A-Z0-9_.\-]+) hash=[0-9a-f]{16}'\}"
function AdoptIds($t) { @([regex]::Matches($t, $starts) | ForEach-Object { $_.Groups[1].Value }) }
function Paired($t) {
  foreach ($id in (AdoptIds $t)) { if (-not $t.Contains("{`$ENDREGION 'DB-RAD $id'}")) { return $false } }
  return $true
}
function NonAscii($t) { foreach ($c in $t.ToCharArray()) { if ([int]$c -gt 127) { return $true } }; return $false }
function BareLf($t) { [regex]::IsMatch($t, '(?<!\r)\n') }
function BodyOf($t, $id) { $m = [regex]::Match($t, "(?s)\{\`$REGION 'DB-RAD $id hash=([0-9a-f]{16})'\}\r?\n(.*?)[ \t]*\{\`$ENDREGION 'DB-RAD $id'\}"); if ($m.Success) { @($m.Groups[1].Value, $m.Groups[2].Value) } else { @('', '') } }
function OrmHash($body) {
  $s = -join ($body.ToCharArray() | Where-Object { -not [char]::IsWhiteSpace($_) })
  $h = [Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($s))
  (-join ($h | ForEach-Object { $_.ToString('x2') })).Substring(0, 16)
}
try {  # a repository with one table ORDERS (ID key, NAME), made through the product's own text format
  $empty = Join-Path $work 'r.empty.dlrepo'
  $bk = Join-Path $work 'r.txt'
  $null = Run @('repo', 'init', '--repo', $empty)
  $null = Run @('repo', 'backup', '--repo', $empty, '--output', $bk)
  function FieldRows($name, $pk, $as, $var, $size) {
    @("[DL_FIELDS_INFO ORDERS|$name]", "DISPLAY_LABEL=$name", 'VISIBLE=true', 'TRIGGERED=false', 'DISPLAY_WIDTH=10',
      "FIELD_AS_TYPE=$as", "VAR_TYPE=$var", 'BG_COLOR=false', 'FG_COLOR=false', 'DEFAULTVAL=', "FIELD_SIZE=$size", 'STRING_SIZE=0',
      'NULL_FLAG=0', 'UNIQUE_FLAG=false', 'FIELD_KIND=1', "PRIMARY_KEY=$pk", 'CUSTOM_TYPE=false', 'ISCALCULATED=false',
      'ISLOOKUP=false', 'ISENUM=false', '')
  }
  $fields = (FieldRows 'ID' 'true' 'AsLargeInt' 'Int64' 8) + (FieldRows 'NAME' 'false' 'AsString' 'string' 40)
  $out = foreach ($l in [IO.File]::ReadAllLines($bk)) {
    if ($l -match '^#end DL_FIELDS_INFO 0$') { $fields; '#end DL_FIELDS_INFO 2' }
    elseif ($l -match '^#end DL_META (\d+)$') { '[DL_META schema_read_at_utc]', 'META_VALUE=2026-11-23T00:00:00Z', '', "#end DL_META $([int]$Matches[1] + 1)" }
    else { $l }
  }
  $txt = ($out -join "`n") + "`n"
  $m = [regex]::Match($txt, '(?s)(\[DL_META schema_version\].*?\n\n)(\[DL_META schema_read_at_utc\].*?\n\n)')
  if ($m.Success) { $txt = $txt.Replace($m.Value, $m.Groups[2].Value + $m.Groups[1].Value) }
  [IO.File]::WriteAllText($bk, $txt)
  $rp = Join-Path $work 'r.dlrepo'
  $r = Run @('repo', 'restore', '--repo', $rp, '--in', $bk)
  if ($r.Code -ne 0) { throw "restore failed: $($r.Out)" }

  # fresh units from the generator: the parts it leaves unmarked are the ones to adopt
  $fresh = Join-Path $work 'fresh'
  [IO.Directory]::CreateDirectory($fresh) | Out-Null
  $r1 = Run @('repo', 'gen-orm', '--repo', $rp, '--code-dir', $fresh, '--table', 'ORDERS', '--apply', '--no-backup')
  $r2 = Run @('repo', 'gen-dataservice', '--repo', $rp, '--server-dir', $fresh, '--client-dir', $fresh, '--table', 'ORDERS', '--apply', '--no-backup')
  $names = 'iORDERS.PAS', 'uORDERS.PAS', 'uORDERS_SERVER.PAS', 'uORDERS_CLIENT.PAS'
  Check 'A0 fixture: gen-orm + gen-dataservice wrote the four units' (($r1.Code -eq 0) -and ($r2.Code -eq 0) -and
    (@($names | Where-Object { Test-Path -LiteralPath (Join-Path $fresh $_) }).Count -eq 4)) ($r1.Out + "`n" + $r2.Out)
  function NewCase($name) {
    $d = Join-Path $work $name
    [IO.Directory]::CreateDirectory($d) | Out-Null
    foreach ($n in $names) { [IO.File]::Copy((Join-Path $fresh $n), (Join-Path $d $n)) }
    return $d
  }
  function Adopt($d, [string[]]$more) { Run (@('repo', 'adopt-regions', '--repo', $rp, '--code-dir', $d, '--server-dir', $d, '--client-dir', $d, '--table', 'ORDERS', '--no-backup') + $more) }
  function Snapshot($d) { $h = @{}; foreach ($n in $names) { $h[$n] = ReadText (Join-Path $d $n) }; return $h }

  # T3 cases look at the server unit only (A-CREATE is also an id of uORDERS.PAS)
  function AdoptSrv($d, [string[]]$more) { Run (@('repo', 'adopt-regions', '--repo', $rp, '--server-dir', $d, '--table', 'ORDERS', '--no-backup') + $more) }

  # the legacy shapes, applied to a fresh unit
  function LegacyCreate($t) {
    [regex]::Replace($t, "(?s)constructor TDataService_ORDERS_SERVER\.Create\(const pThreadStorage(.*?)\r\nbegin\r\n  inherited Create\(pThreadStorage, (.*?)\r\nend;", {
      param($m) "constructor TDataService_ORDERS_SERVER.Create(const ThreadStorage$($m.Groups[1].Value)`r`nbegin`r`n  Inherited Create(ThreadStorage, $($m.Groups[2].Value)`r`nend; // procedure" })
  }
  $autodoc = "    /// <param name=`"Obj`"><!-- drag-lint:auto type -->const ImcORDERS</param>`r`n" +
    "    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; QRYLoad.RecordCount`r`n" +
    "    /// &gt; 0.</returns>`r`n" +
    "    /// <remarks>`r`n" +
    "    /// <!-- drag-lint:auto -->Load the row // 1 This is the`r`n" +
    "    /// one where you actually do the work`r`n" +
    "    /// <!-- drag-lint:auto BEGIN -->`r`n" +
    "    /// <para>Called from: uX.Y (uX.pas)</para>`r`n" +
    "    /// <!-- drag-lint:auto END -->`r`n" +
    "    /// </remarks>`r`n"
  function LegacyDecl($t) {
    $t = $t.Replace('    [InjectAttribute]', '    [Spring.Container.Common.Inject]')
    $t.Replace("    procedure ReadRow(const pObj: ImcORDERS); override;", $autodoc + "    procedure ReadRow(const Obj: ImcORDERS); override;")
  }
  function CaseOf($name, [scriptblock]$edit) {
    $d = NewCase $name
    $f = Join-Path $d 'uORDERS_SERVER.PAS'
    $t0 = ReadText $f
    $t1 = & $edit $t0
    WriteText $f $t1
    return @($d, $f, $t0, $t1)
  }

  # L1 + L2 dry run
  $c = CaseOf 'l1' { param($t) LegacyDecl (LegacyCreate $t) }
  $d = $c[0]; $f = $c[1]; $t1 = $c[3]
  $okEdit = ($t1 -cne $c[2]) -and $t1.Contains('Inherited Create(ThreadStorage,') -and $t1.Contains('end; // procedure') -and
    $t1.Contains('[Spring.Container.Common.Inject]') -and $t1.Contains('drag-lint:auto type') -and $t1.Contains('ReadRow(const Obj:')
  Check 'L0 fixture: the legacy shapes are in the unit' $okEdit
  $h = Hash $f
  $r = AdoptSrv $d @()
  Check 'L1 a legacy Create is adopted, its legacy forms listed' (($r.Code -eq 0) -and
    ($r.Out -match '(?m)^  adopt A-CREATE: lines \d+-\d+ \(\d+ line\(s\)\); legacy forms: identifier-case, param-p-prefix, end-tail-comment$')) $r.Out
  Check 'L2 a legacy class declaration is adopted (autodoc lines, inject attribute, Obj parameter)' (($r.Code -eq 0) -and
    ($r.Out -match '(?m)^  adopt A-TDATASERVICE_ORDERS_SERVER: lines \d+-\d+ \(\d+ line\(s\)\); legacy forms: autodoc-lines, param-p-prefix, inject-attribute$') -and
    ((Hash $f) -eq $h)) $r.Out

  # L3 positive control: one real code change
  $c = CaseOf 'l3' { param($t) (LegacyCreate $t).Replace("'ORDERS', 'ORDERS', '');", "'ORDERS', 'ORDERS', 'X');") }
  $r = AdoptSrv $c[0] @()
  Check 'L3 positive control: a legacy Create with a real code change is kept' ($c[3].Contains("'X');") -and ($r.Code -eq 0) -and
    ($r.Out -match '(?m)^  keep TDataService_ORDERS_SERVER\.Create: \d+ line\(s\) the generator does not write') -and
    ($r.Out -notmatch '(?m)^  adopt A-CREATE:')) $r.Out

  # L4 positive control: one hand doc line
  $c = CaseOf 'l4' { param($t) (LegacyDecl $t).Replace("    /// <remarks>`r`n", "    /// <summary>my own note</summary>`r`n    /// <remarks>`r`n") }
  $r = AdoptSrv $c[0] @()
  Check 'L4 positive control: a legacy declaration with a hand doc line is kept' ($c[3].Contains('my own note') -and ($r.Code -eq 0) -and
    ($r.Out -match '(?m)^  keep TDataService_ORDERS_SERVER: ') -and ($r.Out -notmatch '(?m)^  adopt A-TDATASERVICE_ORDERS_SERVER:')) $r.Out

  # L5 a rename that would capture another identifier
  $c = CaseOf 'l5' { param($t) $t.Replace('  inherited Create(pThreadStorage, ', '  inherited Create(ThreadStorage, ') }
  $r = AdoptSrv $c[0] @()
  Check 'L5 pThreadStorage declared, ThreadStorage used: no rename, Create kept' ($c[3].Contains('Create(ThreadStorage,') -and ($r.Code -eq 0) -and
    ($r.Out -match '(?m)^  keep TDataService_ORDERS_SERVER\.Create: ') -and ($r.Out -notmatch '(?m)^  adopt A-CREATE:')) $r.Out

  # L6 a tail comment that is not on the list
  $c = CaseOf 'l6' { param($t) (LegacyCreate $t).Replace('end; // procedure', 'end; // hand fix') }
  $r = AdoptSrv $c[0] @()
  Check 'L6 end; // hand fix is a difference: Create kept' ($c[3].Contains('end; // hand fix') -and ($r.Code -eq 0) -and
    ($r.Out -match '(?m)^  keep TDataService_ORDERS_SERVER\.Create: ') -and ($r.Out -notmatch '(?m)^  adopt A-CREATE:')) $r.Out

  # L7 identifier case is not string case
  $c = CaseOf 'l7' { param($t) (LegacyCreate $t).Replace("'ORDERS', 'ORDERS', '');", "'orders', 'ORDERS', '');") }
  $r = AdoptSrv $c[0] @()
  Check 'L7 a string in another case is a difference: Create kept' ($c[3].Contains("'orders'") -and ($r.Code -eq 0) -and
    ($r.Out -match '(?m)^  keep TDataService_ORDERS_SERVER\.Create: ') -and ($r.Out -notmatch '(?m)^  adopt A-CREATE:')) $r.Out

  # L8 apply
  $r = AdoptSrv $d @('--apply')
  $t2 = ReadText $f
  $cr = BodyOf $t2 'A-CREATE'
  $dc = BodyOf $t2 'A-TDATASERVICE_ORDERS_SERVER'
  Check 'L8a --apply: both legacy members adopted, strip = the old bytes, CRLF + ASCII, paired' (($r.Code -eq 0) -and
    ((AdoptIds $t2) -contains 'A-CREATE') -and ((AdoptIds $t2) -contains 'A-TDATASERVICE_ORDERS_SERVER') -and
    ((StripAdopt $t2) -ceq $t1) -and -not (NonAscii $t2) -and -not (BareLf $t2) -and (Paired $t2)) $r.Out
  Check 'L8b the marker hash is the legacy body''s own (reads intact, not hand-edited)' (($cr[0] -ne '') -and
    ((OrmHash $cr[1]) -eq $cr[0]) -and $cr[1].Contains('Inherited Create(ThreadStorage,') -and ($dc[0] -ne '') -and ((OrmHash $dc[1]) -eq $dc[0])) "$($cr[0]) $($dc[0])"
  $r = Run @('repo', 'update-orm', '--repo', $rp, '--code-dir', $d, '--server-dir', $d, '--client-dir', $d, '--table', 'ORDERS', '--no-backup', '--apply')
  $t3 = ReadText $f
  Check 'L8c update-orm after it: exit 0, no REFUSED, both adopted markers kept' (($r.Code -eq 0) -and ($r.Out -notmatch 'REFUSED') -and
    $t3.Contains("'DB-RAD A-CREATE hash=") -and $t3.Contains("'DB-RAD A-TDATASERVICE_ORDERS_SERVER hash=")) $r.Out

  # L9 second run
  $h = Hash $f
  $r = AdoptSrv $d @('--apply')
  Check 'L9 a second --apply changes nothing' (($r.Code -eq 0) -and ((Hash $f) -eq $h) -and ($r.Out -notmatch '(?m)^  adopt ')) $r.Out

  # L10 --json
  $c = CaseOf 'l10' { param($t) LegacyCreate $t }
  $r = RunJson (@('repo', 'adopt-regions', '--repo', $rp, '--server-dir', $c[0], '--table', 'ORDERS', '--json'))
  $j = $null; try { $j = $r.Out | ConvertFrom-Json -ErrorAction Stop | ForEach-Object { $_ } } catch { }
  $srvJ = if ($j) { @($j.units | Where-Object { $_.file -like '*uORDERS_SERVER.PAS' })[0] } else { $null }
  $crJ = if ($srvJ) { @($srvJ.adopted | Where-Object { $_.id -eq 'A-CREATE' })[0] } else { $null }
  $rrJ = if ($srvJ) { @($srvJ.adopted | Where-Object { $_.id -eq 'A-READROW' })[0] } else { $null }
  Check 'L10 --json: adopted[].legacy_forms lists the forms for the legacy Create, [] for a strict member' (($r.Code -eq 0) -and
    ($null -ne $crJ) -and ((@($crJ.legacy_forms) -join ',') -eq 'identifier-case,param-p-prefix,end-tail-comment') -and
    ($null -ne $rrJ) -and ($null -ne $rrJ.legacy_forms) -and (@($rrJ.legacy_forms).Count -eq 0)) $r.Out
}
catch { $script:fail++; Write-Host "[FAIL] exception: $_ $($_.ScriptStackTrace)" -ForegroundColor Red }
finally { if ($script:fail -eq 0) { [IO.Directory]::Delete($work, $true) } else { Write-Host "kept: $work" } }
if ($script:fail -gt 0) { Write-Host "V165 ORMT-T3: FAIL pass=$script:pass fail=$script:fail" -ForegroundColor Red; exit 1 }
Write-Host "V165 ORMT-T3: PASS pass=$script:pass fail=0" -ForegroundColor Green
