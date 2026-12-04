#Requires -Version 7.3
<#
  run_v165_ORMT_B.ps1 -- 1.65 ORMT-B: `repo adopt-regions` (ORM redo T4) and the --json plan of the ORM generator
  verbs (T7).

  adopt-regions wraps each generated member of an existing ORM unit that carries no region marker (a class
  declaration, a routine) in {$REGION 'DB-RAD A-<NAME> hash=...'} / {$ENDREGION 'DB-RAD A-<NAME>'} -- only when the
  member is, whitespace aside, what the generator writes (its nested numbered regions masked); every other byte is kept.
    A1  dry run: exit 0, the members it would adopt are listed, nothing is written
    A2  --apply: removing the inserted marker lines gives the old bytes back; ASCII, CRLF, hashed, paired markers
    A2c positive control: the strip helper does see a one-character change
    A3  a second --apply changes nothing
    A4  a hand-edited member is kept (listed with its line count), the others are adopted
    A5  update-orm after adopt-regions: exit 0, no REFUSED, every adopted marker kept
    A6  untrusted markers: REFUSED; dry run exit 0, --apply exit 1, that unit unchanged, the others written
    A7  --json: one JSON document for adopt-regions and for update-orm (T7 plan), nothing written
    A8  an LF unit stays LF
    A9  a unit with a byte above 127 is REFUSED
    A10 a member inside a hand region is not adopted
    A11 --include-edited: the hand-edited member is adopted with the GENERATED body's hash (reads hand-edited)
  Run: pwsh -File tests\autotest\run_v165_ORMT_B.ps1 [-Exe <drag-lint.exe>]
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
Write-Host '== v165 ORMT-B: repo adopt-regions + --json plan ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$work = Join-Path ([IO.Path]::GetTempPath()) ('dl-v165-ormtb-' + [guid]::NewGuid().ToString('N'))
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
    # v166 ORMSF166: a real code folder holds the stream helper gen-orm wrote (update-orm now plans it when it is missing)
    [IO.File]::Copy((Join-Path $fresh 'uMicStreamFields.PAS'), (Join-Path $d 'uMicStreamFields.PAS'))
    return $d
  }
  function Adopt($d, [string[]]$more) { Run (@('repo', 'adopt-regions', '--repo', $rp, '--code-dir', $d, '--server-dir', $d, '--client-dir', $d, '--table', 'ORDERS', '--no-backup') + $more) }
  function Snapshot($d) { $h = @{}; foreach ($n in $names) { $h[$n] = ReadText (Join-Path $d $n) }; return $h }

  # A1 dry run
  $d = NewCase 'a1'
  $before = Snapshot $d
  $hashes = @($names | ForEach-Object { Hash (Join-Path $d $_) })
  $r = Adopt $d @()
  $same = (@($names | ForEach-Object { Hash (Join-Path $d $_) }) -join ',') -eq ($hashes -join ',')
  Check 'A1 dry run: exit 0, adopt lines listed (server Create among them), summary, nothing written' (($r.Code -eq 0) -and $same -and
    ($r.Out -match '(?m)^changed .*uORDERS_SERVER\.PAS$') -and ($r.Out -match '(?m)^  adopt A-CREATE: lines \d+-\d+') -and
    ($r.Out -match '(?m)^repo adopt-regions: \d+ new, \d+ changed, \d+ unchanged, \d+ skipped; (\d+) region\(s\) to adopt, \d+ member\(s\) kept; dry run$')) $r.Out

  # A2 apply
  $r = Adopt $d @('--apply')
  $after = Snapshot $d
  $okStrip = $true; $okForm = $true; $total = 0
  foreach ($n in $names) {
    if ((StripAdopt $after[$n]) -cne $before[$n]) { $okStrip = $false; Write-Host "  strip differs: $n" }
    if ((NonAscii $after[$n]) -or (BareLf $after[$n]) -or -not (Paired $after[$n])) { $okForm = $false; Write-Host "  form: $n" }
    $total += (AdoptIds $after[$n]).Count
  }
  Check 'A2 --apply: exit 0, marker lines removed = the old bytes, every unit' (($r.Code -eq 0) -and $okStrip -and ($total -ge 4)) "$($r.Out) total=$total"
  Check 'A2b written units: 7-bit ASCII, CRLF only, every adopted start marker hashed and paired' ($okForm -and ($total -ge 4))
  $srv = $after['uORDERS_SERVER.PAS']
  Check 'A2d the server class declaration and Create are adopted; a routine holding DB-RAD 8 is adopted whole' (
    ((AdoptIds $srv) -contains 'A-TDATASERVICE_ORDERS_SERVER') -and ((AdoptIds $srv) -contains 'A-CREATE') -and
    ([regex]::IsMatch($srv, "(?s)\{\`$REGION 'DB-RAD A-READROW hash=[0-9a-f]{16}'\}\r\nprocedure TDataService_ORDERS_SERVER\.ReadRow.*?\{\`$REGION 'DB-RAD 8 .*?\{\`$ENDREGION 'DB-RAD 8'\}\r\nend;\r\n\{\`$ENDREGION 'DB-RAD A-READROW'\}"))) $srv
  $flip = $after['uORDERS_SERVER.PAS'] -replace 'inherited Create', 'inherited  Create'
  Check 'A2c positive control: the strip helper sees a one-character change' (($flip -cne $after['uORDERS_SERVER.PAS']) -and ((StripAdopt $flip) -cne $before['uORDERS_SERVER.PAS']))

  # A3 second run
  $hashes = @($names | ForEach-Object { Hash (Join-Path $d $_) })
  $r = Adopt $d @('--apply')
  Check 'A3 a second --apply changes nothing' (($r.Code -eq 0) -and ($r.Out -match '0 new, 0 changed, 4 unchanged') -and
    ((@($names | ForEach-Object { Hash (Join-Path $d $_) }) -join ',') -eq ($hashes -join ','))) $r.Out

  # A5 update-orm after adopt-regions keeps the adopted regions
  $r = Run @('repo', 'update-orm', '--repo', $rp, '--code-dir', $d, '--server-dir', $d, '--client-dir', $d, '--table', 'ORDERS', '--no-backup', '--apply')
  $kept = $true; $seen = 0
  foreach ($n in $names) { $t = ReadText (Join-Path $d $n); foreach ($id in (AdoptIds $after[$n])) { $seen++; if (-not $t.Contains("'DB-RAD $id hash=")) { $kept = $false } } }
  Check 'A5 update-orm after adopt-regions: exit 0, no REFUSED, every adopted marker kept' (($r.Code -eq 0) -and ($r.Out -notmatch 'REFUSED') -and $kept -and ($seen -ge 4)) $r.Out

  # A4 a hand-edited member is kept
  $d = NewCase 'a4'
  $f = Join-Path $d 'uORDERS_SERVER.PAS'
  $t0 = ReadText $f
  $t1 = [regex]::Replace($t0, "(inherited Create\([^\r\n]*\r\n)", "`$1  // hand fix`r`n")
  WriteText $f $t1
  $r = Adopt $d @('--apply')
  $t2 = ReadText $f
  Check 'A4 a hand-edited Create is kept and listed, the other members are adopted' (($t1 -cne $t0) -and ($r.Code -eq 0) -and
    ($r.Out -match '(?m)^  keep TDataService_ORDERS_SERVER\.Create: 1 line\(s\) the generator does not write') -and
    -not ((AdoptIds $t2) -contains 'A-CREATE') -and ((AdoptIds $t2) -contains 'A-READROW') -and ((StripAdopt $t2) -ceq $t1)) $r.Out

  # A10 a member inside a hand region
  $d = NewCase 'a10'
  $f = Join-Path $d 'uORDERS_SERVER.PAS'
  $t0 = ReadText $f
  $t1 = [regex]::Replace($t0, "(?s)(constructor TDataService_ORDERS_SERVER\.Create.*?\r\nend;\r\n)", "{`$REGION 'mine'}`r`n`$1{`$ENDREGION}`r`n")
  WriteText $f $t1
  $r = Adopt $d @('--apply')
  $t2 = ReadText $f
  Check 'A10 a member inside a hand region is not adopted (listed), the others are' (($t1 -cne $t0) -and ($r.Code -eq 0) -and
    ($r.Out -match "(?m)^  keep TDataService_ORDERS_SERVER\.Create: inside the region 'mine'") -and -not ((AdoptIds $t2) -contains 'A-CREATE') -and
    ((AdoptIds $t2) -contains 'A-READROW')) $r.Out

  # A11 --include-edited
  $d = NewCase 'a11'
  $f = Join-Path $d 'uORDERS_SERVER.PAS'
  $t0 = ReadText $f
  $t1 = [regex]::Replace($t0, "(inherited Create\([^\r\n]*\r\n)", "`$1  // hand fix`r`n")
  WriteText $f $t1
  $r = Adopt $d @('--apply', '--include-edited')
  $t2 = ReadText $f
  $fresh2 = BodyOf $after['uORDERS_SERVER.PAS'] 'A-CREATE'
  $edit2 = BodyOf $t2 'A-CREATE'
  Check 'A11a positive control: the runner hash of the fresh Create body = its marker hash' (($fresh2[0] -ne '') -and ((OrmHash $fresh2[1]) -eq $fresh2[0])) "$($fresh2[0]) vs $(OrmHash $fresh2[1])"
  Check 'A11b --include-edited: Create adopted, marker hash = the generated hash, not its own body, listed hand-edited' (($r.Code -eq 0) -and
    ($edit2[0] -eq $fresh2[0]) -and ((OrmHash $edit2[1]) -ne $edit2[0]) -and ($r.Out -match '(?m)^  adopt A-CREATE: .*hand-edited: 1 line\(s\)') -and
    ((StripAdopt $t2) -ceq $t1)) $r.Out
  $h = Hash $f
  $r = Adopt $d @('--apply', '--include-edited')
  Check 'A11c a second --include-edited run changes nothing' (($r.Code -eq 0) -and ((Hash $f) -eq $h)) $r.Out
  $r = Run @('repo', 'update-orm', '--repo', $rp, '--code-dir', $d, '--server-dir', $d, '--client-dir', $d, '--table', 'ORDERS', '--no-backup', '--apply')
  Check 'A11d update-orm keeps the edited adopted region (hand code to it): exit 0, the hand line still there' (($r.Code -eq 0) -and
    (ReadText $f).Contains('// hand fix') -and ($r.Out -notmatch 'REFUSED')) $r.Out

  # A6 untrusted markers
  $d = NewCase 'a6'
  $fu = Join-Path $d 'uORDERS.PAS'
  $bad = (ReadText $fu) -replace "(?m)^implementation[ \t]*\r\n", "implementation`r`n`r`n{`$REGION 'DB-RAD 4'}`r`n"
  WriteText $fu $bad
  $hu = Hash $fu
  $fs = Join-Path $d 'uORDERS_SERVER.PAS'
  $hs = Hash $fs
  $r = Adopt $d @()
  Check 'A6a untrusted markers, dry run: REFUSED listed, exit 0, nothing written' (($r.Code -eq 0) -and
    ($r.Out -match '(?m)^skipped .*uORDERS\.PAS: REFUSED, the unit is left unchanged: ') -and ((Hash $fu) -eq $hu) -and ((Hash $fs) -eq $hs)) $r.Out
  $r = Adopt $d @('--apply')
  Check 'A6b --apply: exit 1, the refused unit unchanged, the server unit written' (($r.Code -eq 1) -and ((Hash $fu) -eq $hu) -and ((Hash $fs) -ne $hs)) $r.Out

  # A7 --json
  $d = NewCase 'a7'
  $hashes = @($names | ForEach-Object { Hash (Join-Path $d $_) })
  $r = RunJson (@('repo', 'adopt-regions', '--repo', $rp, '--code-dir', $d, '--server-dir', $d, '--client-dir', $d, '--table', 'ORDERS', '--json'))
  $j = $null; try { $j = $r.Out | ConvertFrom-Json -ErrorAction Stop | ForEach-Object { $_ } } catch { }
  $srvJ = if ($j) { @($j.units | Where-Object { $_.file -like '*uORDERS_SERVER.PAS' })[0] } else { $null }
  Check 'A7a adopt-regions --json: one document, verb, apply=false, units with adopted / kept, summary, nothing written' (
    ($r.Code -eq 0) -and ($null -ne $j) -and ($j.verb -eq 'adopt-regions') -and ($j.apply -eq $false) -and (@($j.units).Count -eq 4) -and
    ($null -ne $srvJ) -and ($srvJ.kind -eq 'changed') -and (@($srvJ.adopted | Where-Object { $_.id -eq 'A-CREATE' -and $_.first_line -gt 0 -and $_.last_line -ge $_.first_line }).Count -eq 1) -and
    ($null -ne $srvJ.diff) -and ($j.summary.adopted -ge 4) -and ($j.summary.changed -ge 1) -and
    ((@($names | ForEach-Object { Hash (Join-Path $d $_) }) -join ',') -eq ($hashes -join ','))) $r.Out
  Check 'A7d fresh units: no generated member is listed as kept (members inside numbered regions are silent)' (($null -ne $j) -and
    (@($j.units | ForEach-Object { @($_.kept) } | Where-Object { $_ }).Count -eq 0) -and (@($j.units | Where-Object { $_.file -like '*uORDERS.PAS' })[0].adopted.Count -ge 3))
  $r = RunJson @('repo', 'update-orm', '--repo', $rp, '--code-dir', $d, '--server-dir', $d, '--client-dir', $d, '--table', 'ORDERS', '--json')
  $j = $null; try { $j = $r.Out | ConvertFrom-Json -ErrorAction Stop | ForEach-Object { $_ } } catch { }
  Check 'A7b update-orm --json (T7 plan): one document with units (kind, regions, uses), skipped and a summary' (
    ($r.Code -eq 0) -and ($null -ne $j) -and ($j.verb -eq 'update-orm') -and (@($j.units).Count -eq 4) -and
    ($null -ne $j.units[0].kind) -and ($null -ne $j.summary) -and ($null -ne $j.summary.unchanged) -and ($j.summary.refused -eq 0)) $r.Out
  # A7c: a refused unit is in the JSON plan as refused
  $fu = Join-Path $d 'uORDERS.PAS'
  WriteText $fu ((ReadText $fu) -replace "(?m)^implementation[ \t]*\r\n", "implementation`r`n`r`n{`$REGION 'DB-RAD 4'}`r`n")
  $r = RunJson (@('repo', 'adopt-regions', '--repo', $rp, '--code-dir', $d, '--server-dir', $d, '--client-dir', $d, '--table', 'ORDERS', '--json'))
  $j = $null; try { $j = $r.Out | ConvertFrom-Json -ErrorAction Stop | ForEach-Object { $_ } } catch { }
  Check 'A7c --json with a refused unit: skipped[] names it refused, summary.refused = 1' (($null -ne $j) -and ($j.summary.refused -eq 1) -and
    (@($j.skipped | Where-Object { $_.refused -and $_.text -like '*uORDERS.PAS*' }).Count -eq 1)) $r.Out

  # A8 an LF unit stays LF
  $d = NewCase 'a8'
  $f = Join-Path $d 'uORDERS_SERVER.PAS'
  $lf = (ReadText $f).Replace("`r`n", "`n")
  WriteText $f $lf
  $r = Adopt $d @('--apply')
  $t = ReadText $f
  Check 'A8 an LF unit: adopted, no CR written, strip gives the old bytes' (($r.Code -eq 0) -and ((AdoptIds $t).Count -ge 2) -and
    -not $t.Contains("`r") -and ((StripAdopt $t) -ceq $lf)) $r.Out

  # A9 a byte above 127
  $d = NewCase 'a9'
  $f = Join-Path $d 'uORDERS_SERVER.PAS'
  WriteText $f ((ReadText $f) -replace '(?m)^implementation', "// caf$([char]0xE9)`r`nimplementation")
  $h = Hash $f
  $r = Adopt $d @('--apply')
  Check 'A9 a unit with a byte above 127: REFUSED, unchanged, exit 1' (($r.Code -eq 1) -and ($r.Out -match 'uORDERS_SERVER\.PAS: REFUSED') -and ((Hash $f) -eq $h)) $r.Out
}
catch { $script:fail++; Write-Host "[FAIL] exception: $_ $($_.ScriptStackTrace)" -ForegroundColor Red }
finally { if ($script:fail -eq 0) { [IO.Directory]::Delete($work, $true) } else { Write-Host "kept: $work" } }
if ($script:fail -gt 0) { Write-Host "V165 ORMT-B: FAIL pass=$script:pass fail=$script:fail" -ForegroundColor Red; exit 1 }
Write-Host "V165 ORMT-B: PASS pass=$script:pass fail=0" -ForegroundColor Green
