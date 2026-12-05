#Requires -Version 7.3
<#
  run_v166_ORMT2_B.ps1 -- 1.66 ORMT2-B: `repo verify-preserve` (ORM redo T8, proof of preservation) and the run
  manifest of the ORM generator verbs + `repo restore --run` (T10, rollback of one --apply run).

  verify-preserve compares a unit before and after a generator run and counts the lines that changed OUTSIDE the
  generator's regions (outside_changed): region bodies are cut, the hash on a start marker is ignored, a region the run
  inserted whole is dropped, the marker lines of an adopted (DB-RAD A-) region are dropped (its body stays compared),
  the uses clauses are compared as unit lists. Line ends are part of a line.
    P1  before/after folders: a region body edit, an inserted region, adopted markers, a uses change -> outside_changed=0, exit 0
    P2  positive control: one character outside the regions -> outside_changed=1, exit 1, the line is named
    P3  positive control: CRLF -> LF on one outside line is an outside change
    P4  a unit missing on the after side fails; a new one does not
    P5  --json: one document, units[] + summary
    P6  --before / --after single files
    P7  usage: no --before/--after/--run -> exit 2
  Run manifest (every --apply of gen-orm / update-orm / gen-dataservice / upgrade-orm-headers / adopt-regions):
    M1  adopt-regions --apply prints 'run <id>: manifest <path>'; the manifest lists each written file with both sha256
    M2  verify-preserve --run <id>: snapshot vs current file, outside_changed=0
    M3  restore --run <id> dry run lists the files, writes nothing
    M4  restore --run <id> --apply: every file byte-identical to its before state
    M5  a second restore: every file 'unchanged', exit 0
    M6  gen-orm into an empty folder: restore deletes the files the run created
    M7  a file edited after the run is REFUSED (exit 1, kept); the others are restored
    M8  --no-manifest writes no run folder; --run-dir moves it; --run takes the manifest path
    M9  --json plan of an --apply run carries run.id
  Run: pwsh -File tests\autotest\run_v166_ORMT2_B.ps1 [-Exe <drag-lint.exe>]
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
Write-Host '== v166 ORMT2-B: repo verify-preserve + run manifest / restore --run ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$work = Join-Path ([IO.Path]::GetTempPath()) ('dl-v166-ormt2b-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
$ansi = [Text.Encoding]::GetEncoding(1252)
function Run([string[]]$a) {
  $o = & { $ErrorActionPreference = 'Continue'; '' | & $Exe @a 2>&1 | ForEach-Object { "$_" } }
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = (($o | ForEach-Object { "$_" }) -join "`n") }
}
function RunJson([string[]]$a) {
  $o = & { $ErrorActionPreference = 'Continue'; '' | & $Exe @a 2>$null }
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = (($o | ForEach-Object { "$_" }) -join "`n") }
}
function ReadText($f) { [IO.File]::ReadAllText($f, $ansi) }
function WriteText($f, $t) { [IO.File]::WriteAllText($f, $t, $ansi) }
function Hash($f) { (Get-FileHash -LiteralPath $f).Hash }
function NewDir($name) { $d = Join-Path $work $name; [IO.Directory]::CreateDirectory($d) | Out-Null; return $d }
function RunId($out) { $m = [regex]::Match($out, '(?m)^run (\S+): manifest (.+)$'); if ($m.Success) { @($m.Groups[1].Value, $m.Groups[2].Value.Trim()) } else { @('', '') } }
try {
  # ---- verify-preserve on hand-made units ----
  $unitA = "unit uX;`r`n`r`ninterface`r`n`r`nuses`r`n  System.SysUtils, MSCTYPES;`r`n`r`ntype`r`n  TX = class`r`n" +
    "{`$REGION 'DB-RAD 2 hash=0123456789abcdef'}`r`n    FA: Integer;`r`n{`$ENDREGION 'DB-RAD 2'}`r`n  end;`r`n`r`nimplementation`r`n`r`n" +
    "procedure Hand;`r`nbegin`r`n  Writeln('hand');`r`nend;`r`n`r`nprocedure Gen;`r`nbegin`r`n  Writeln('gen');`r`nend;`r`n`r`nend.`r`n"
  # after: region 2 body + hash changed, a region 16 inserted, Gen adopted, a uses unit added
  $unitB = $unitA.Replace('    FA: Integer;', "    FA: Int64;`r`n    FB: string;").Replace('hash=0123456789abcdef', 'hash=fedcba9876543210')
  $unitB = $unitB.Replace("  end;`r`n`r`nimplementation", "{`$REGION 'DB-RAD 16'}`r`n    procedure BinWrite;`r`n{`$ENDREGION 'DB-RAD 16'}`r`n  end;`r`n`r`nimplementation")
  $unitB = $unitB.Replace("procedure Gen;`r`nbegin`r`n  Writeln('gen');`r`nend;`r`n", "{`$REGION 'DB-RAD A-GEN hash=00112233445566ff'}`r`nprocedure Gen;`r`nbegin`r`n  Writeln('gen');`r`nend;`r`n{`$ENDREGION 'DB-RAD A-GEN'}`r`n")
  $unitB = $unitB.Replace('System.SysUtils, MSCTYPES;', "System.SysUtils, MSCTYPES,`r`n  System.Classes;")
  $b = NewDir 'p-before'; $a = NewDir 'p-after'
  WriteText (Join-Path $b 'uX.PAS') $unitA; WriteText (Join-Path $a 'uX.PAS') $unitB
  WriteText (Join-Path $b 'uY.PAS') $unitA; WriteText (Join-Path $a 'uY.PAS') $unitA
  $r = Run @('repo', 'verify-preserve', '--before', $b, '--after', $a)
  Check 'P1 region edit + inserted region + adopted markers + uses change: outside_changed=0, exit 0, uses +System.Classes named' (
    ($r.Code -eq 0) -and ($r.Out -match '(?m)^unit uX\.PAS outside_changed=0') -and ($r.Out -match 'uses \+System\.Classes') -and
    ($r.Out -match '(?m)^unit uY\.PAS outside_changed=0') -and
    ($r.Out -match '(?m)^repo verify-preserve: 2 unit\(s\), 0 outside the regions changed, 0 failing, 0 missing, 0 new$')) $r.Out

  WriteText (Join-Path $a 'uY.PAS') $unitA.Replace("Writeln('hand')", "Writeln('hand!')")
  $r = Run @('repo', 'verify-preserve', '--before', $b, '--after', $a)
  Check 'P2 positive control: one outside character -> uY outside_changed=1, line 19 named, exit 1' (
    ($r.Code -eq 1) -and ($r.Out -match '(?m)^unit uY\.PAS outside_changed=1 first_after_line=19') -and
    ($r.Out -match "(?m)^  \+ +Writeln\('hand!'\);") -and ($r.Out -match '1 failing')) $r.Out

  WriteText (Join-Path $a 'uY.PAS') $unitA.Replace("procedure Hand;`r`n", "procedure Hand;`n")
  $r = Run @('repo', 'verify-preserve', '--before', $b, '--after', $a)
  Check 'P3 positive control: CRLF -> LF on one outside line is an outside change' (($r.Code -eq 1) -and
    ($r.Out -match '(?m)^unit uY\.PAS outside_changed=[12] ')) $r.Out

  WriteText (Join-Path $a 'uY.PAS') $unitA
  [IO.File]::Move((Join-Path $a 'uY.PAS'), (Join-Path $a 'uZ.PAS'))
  $r = Run @('repo', 'verify-preserve', '--before', $b, '--after', $a)
  Check 'P4 a unit missing after the run fails; a new one is listed, not failed' (($r.Code -eq 1) -and
    ($r.Out -match '(?m)^missing uY\.PAS') -and ($r.Out -match '(?m)^new uZ\.PAS') -and ($r.Out -match '1 missing, 1 new')) $r.Out
  [IO.File]::Move((Join-Path $a 'uZ.PAS'), (Join-Path $a 'uY.PAS'))

  $r = RunJson @('repo', 'verify-preserve', '--before', $b, '--after', $a, '--json')
  $j = $null; try { $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
  Check 'P5 --json: one document, units[] with outside_changed and uses, summary' (($r.Code -eq 0) -and ($null -ne $j) -and
    ($j.verb -eq 'verify-preserve') -and (@($j.units).Count -eq 2) -and ($j.summary.outside_changed -eq 0) -and ($j.summary.failing -eq 0) -and
    (@($j.units | Where-Object { $_.file -eq 'uX.PAS' -and ($_.uses_added -contains 'System.Classes') }).Count -eq 1)) $r.Out

  $r = Run @('repo', 'verify-preserve', '--before', (Join-Path $b 'uX.PAS'), '--after', (Join-Path $a 'uX.PAS'))
  Check 'P6 --before / --after single files' (($r.Code -eq 0) -and ($r.Out -match '(?m)^unit uX\.PAS outside_changed=0')) $r.Out

  $r = Run @('repo', 'verify-preserve', '--before', $b)
  Check 'P7 usage: --after missing -> exit 2' ($r.Code -eq 2) $r.Out

  # ---- run manifest + restore --run on generator output ----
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
  $runs = Join-Path $work 'dl-orm-runs'
  $names = 'iORDERS.PAS', 'uORDERS.PAS', 'uORDERS_SERVER.PAS', 'uORDERS_CLIENT.PAS'

  # M6 first (it makes the fixture): gen-orm + gen-dataservice into an empty folder
  $fresh = NewDir 'fresh'
  $r1 = Run @('repo', 'gen-orm', '--repo', $rp, '--code-dir', $fresh, '--table', 'ORDERS', '--apply', '--no-backup')
  $r2 = Run @('repo', 'gen-dataservice', '--repo', $rp, '--server-dir', $fresh, '--client-dir', $fresh, '--table', 'ORDERS', '--apply', '--no-backup')
  $id1 = RunId $r1.Out
  Check 'M0 fixture: gen-orm + gen-dataservice wrote the four units, each printed a run line' (($r1.Code -eq 0) -and ($r2.Code -eq 0) -and
    (@($names | Where-Object { Test-Path -LiteralPath (Join-Path $fresh $_) }).Count -eq 4) -and ($id1[0] -ne '') -and ((RunId $r2.Out)[0] -ne '')) ($r1.Out + "`n" + $r2.Out)
  $gen = NewDir 'gen'
  foreach ($n in $names) { [IO.File]::Copy((Join-Path $fresh $n), (Join-Path $gen $n)) }

  $d = NewDir 'm1'
  foreach ($n in $names) { [IO.File]::Copy((Join-Path $fresh $n), (Join-Path $d $n)) }
  $h0 = @{}; foreach ($n in $names) { $h0[$n] = Hash (Join-Path $d $n) }
  $r = Run @('repo', 'adopt-regions', '--repo', $rp, '--code-dir', $d, '--server-dir', $d, '--client-dir', $d, '--table', 'ORDERS', '--apply', '--no-backup')
  $id = RunId $r.Out
  $man = $null; if ($id[1] -and (Test-Path -LiteralPath $id[1])) { try { $man = Get-Content -Raw -LiteralPath $id[1] | ConvertFrom-Json | ForEach-Object { $_ } } catch { } }
  $okSha = $man -and (@($man.files).Count -ge 1) -and (@($man.files | Where-Object {
    ($_.before_sha256 -eq $h0[[IO.Path]::GetFileName($_.file)].ToLower()) -and ($_.after_sha256 -eq (Hash $_.file).ToLower()) -and $_.existed }).Count -eq @($man.files).Count)
  Check 'M1 adopt-regions --apply: run line, manifest under <repo folder>\dl-orm-runs, before/after sha256 per written file' (($r.Code -eq 0) -and
    ($id[0] -ne '') -and $id[1].StartsWith($runs) -and $okSha -and ($man.verb -eq 'adopt-regions') -and ($man.run -eq $id[0])) "$($r.Out) manifest=$($id[1])"

  $r = Run @('repo', 'verify-preserve', '--run', $id[0], '--repo', $rp)
  Check 'M2 verify-preserve --run <id>: adopt-regions changed nothing outside its regions' (($r.Code -eq 0) -and
    ($r.Out -match '0 outside the regions changed, 0 failing')) $r.Out

  $h1 = @{}; foreach ($n in $names) { $h1[$n] = Hash (Join-Path $d $n) }
  $r = Run @('repo', 'restore', '--run', $id[0], '--repo', $rp)
  $same = @($names | Where-Object { (Hash (Join-Path $d $_)) -eq $h1[$_] }).Count -eq 4
  Check 'M3 restore --run dry run: lists the files to restore, writes nothing' (($r.Code -eq 0) -and $same -and
    ($r.Out -match '(?m)^restore .*uORDERS_SERVER\.PAS$') -and ($r.Out -match 'dry run$')) $r.Out

  $r = Run @('repo', 'restore', '--run', $id[0], '--repo', $rp, '--apply')
  $back = @($names | Where-Object { (Hash (Join-Path $d $_)) -eq $h0[$_] }).Count -eq 4
  Check 'M4 restore --run --apply: every unit byte-identical to its state before the run' (($r.Code -eq 0) -and $back) $r.Out

  $r = Run @('repo', 'restore', '--run', $id[0], '--repo', $rp, '--apply')
  Check 'M5 a second restore: every file unchanged, exit 0' (($r.Code -eq 0) -and ($r.Out -notmatch '(?m)^restore ') -and
    ($r.Out -match '(?m)^unchanged .*uORDERS\.PAS')) $r.Out

  $r = Run @('repo', 'restore', '--run', $id1[0], '--repo', $rp, '--apply')
  Check 'M6 restore of the gen-orm run deletes the two units it created' (($r.Code -eq 0) -and
    -not (Test-Path -LiteralPath (Join-Path $fresh 'iORDERS.PAS')) -and -not (Test-Path -LiteralPath (Join-Path $fresh 'uORDERS.PAS')) -and
    (Test-Path -LiteralPath (Join-Path $fresh 'uORDERS_SERVER.PAS')) -and ($r.Out -match '(?m)^delete .*iORDERS\.PAS')) $r.Out

  # M7 refused: an edit after the run
  $d = NewDir 'm7'
  foreach ($n in $names) { [IO.File]::Copy((Join-Path $gen $n), (Join-Path $d $n)) }
  $h0 = @{}; foreach ($n in $names) { $h0[$n] = Hash (Join-Path $d $n) }
  $r = Run @('repo', 'adopt-regions', '--repo', $rp, '--code-dir', $d, '--server-dir', $d, '--client-dir', $d, '--table', 'ORDERS', '--apply', '--no-backup')
  $id = RunId $r.Out
  $f = Join-Path $d 'uORDERS_SERVER.PAS'
  WriteText $f ((ReadText $f) + "// edited after the run`r`n")
  $hEdit = Hash $f
  $r = Run @('repo', 'restore', '--run', $id[0], '--repo', $rp, '--apply')
  $others = @($names | Where-Object { $_ -ne 'uORDERS_SERVER.PAS' } | Where-Object { (Hash (Join-Path $d $_)) -eq $h0[$_] }).Count -eq 3
  Check 'M7 a file edited after the run: REFUSED, kept, exit 1; the others restored' (($r.Code -eq 1) -and ((Hash $f) -eq $hEdit) -and $others -and
    ($r.Out -match '(?m)^REFUSED .*uORDERS_SERVER\.PAS: changed since the run')) $r.Out

  # M8 --no-manifest, --run-dir, --run <manifest path>
  $d = NewDir 'm8'
  foreach ($n in $names) { [IO.File]::Copy((Join-Path $gen $n), (Join-Path $d $n)) }
  $before = @([IO.Directory]::GetDirectories($runs)).Count
  $r = Run @('repo', 'adopt-regions', '--repo', $rp, '--code-dir', $d, '--server-dir', $d, '--client-dir', $d, '--table', 'ORDERS', '--apply', '--no-backup', '--no-manifest')
  $noMan = ($r.Code -eq 0) -and ((RunId $r.Out)[0] -eq '') -and (@([IO.Directory]::GetDirectories($runs)).Count -eq $before)
  $d2 = NewDir 'm8b'
  foreach ($n in $names) { [IO.File]::Copy((Join-Path $gen $n), (Join-Path $d2 $n)) }
  $h0 = @{}; foreach ($n in $names) { $h0[$n] = Hash (Join-Path $d2 $n) }
  $alt = Join-Path $work 'alt-runs'
  $r = Run @('repo', 'adopt-regions', '--repo', $rp, '--code-dir', $d2, '--server-dir', $d2, '--client-dir', $d2, '--table', 'ORDERS', '--apply', '--no-backup', '--run-dir', $alt)
  $id = RunId $r.Out
  $r2 = Run @('repo', 'restore', '--run', $id[1], '--apply')
  $back = @($names | Where-Object { (Hash (Join-Path $d2 $_)) -eq $h0[$_] }).Count -eq 4
  Check 'M8 --no-manifest writes no run; --run-dir moves it; restore --run <manifest path> needs no --repo' ($noMan -and
    $id[1].StartsWith($alt) -and ($r2.Code -eq 0) -and $back) "$($r.Out)`n$($r2.Out)"

  # M9 --json of an --apply run
  $d = NewDir 'm9'
  foreach ($n in $names) { [IO.File]::Copy((Join-Path $gen $n), (Join-Path $d $n)) }
  $r = RunJson @('repo', 'adopt-regions', '--repo', $rp, '--code-dir', $d, '--server-dir', $d, '--client-dir', $d, '--table', 'ORDERS', '--apply', '--no-backup', '--json')
  $j = $null; try { $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
  Check 'M9 --json plan of an --apply run carries run.id and run.manifest' (($r.Code -eq 0) -and ($null -ne $j) -and
    ($j.run.id -ne $null) -and (Test-Path -LiteralPath $j.run.manifest)) $r.Out
}
catch {
  Check 'runner' $false $_.Exception.Message
}
finally {
  try { [IO.Directory]::Delete($work, $true) } catch { }
}
Write-Host ''
Write-Host ("SUMMARY: pass={0} fail={1}" -f $script:pass, $script:fail)
if ($script:fail -gt 0) { exit 1 } else { exit 0 }
