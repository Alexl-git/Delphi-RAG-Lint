#Requires -Version 7.3
# dl:serial: compiles generated units with dcc64 in the temp tree -- one dcc build at a time
<#
  run_v165_ORMT_A3.ps1 -- 1.65 lane ORMT-A3 (release blocker of ORMT-A1): `repo update-orm` on an EXISTING u unit that
  predates regions 16 / 17 (DefineProperties + Read/WriteXByte) keeps its enumerations streamed. Since ORMT-A1 region 2
  writes `stored False` on an enumeration property; without regions 16 / 17 the TComponent stream then carries nothing.
  update-orm now inserts the missing regions (empty markers at the generator's own places, then filled by the normal
  region pass); when it cannot place them it writes region 2 WITHOUT stored False and says why.
  Fixture: the ORMT-A1 tables ORDERS (STATUS byte enum, KIND smallint enum) and PLAIN (no enumeration). A "legacy" unit is
  the gen-orm unit with regions 16 / 17 removed, every hash dropped and no stored False (what ORM3 holds today).
    L0  the legacy fixture has no region 16 / 17 and no stored False
    U1  update-orm --apply on the legacy unit exits 0
    U2  region 2 writes stored False AND regions 16 / 17 hold the gen-orm bodies (the defect: stored False without them)
    U3  region 16 sits in the protected section right after AssignTo, region 17 right after the AssignTo body (1.67 L2E)
    U4  strip identity: the result minus regions 16 / 17 is the gen-orm unit minus regions 16 / 17, byte for byte
    U5  the i unit is unchanged; U6 a second update-orm writes nothing
    C1  control: PLAIN (no enumeration) gets no region 16 / 17, no DefineProperties, no stored False
    D1  a unit spelled with DLFR markers gets DLFR 16 / DLFR 17
    F1  fallback: no AssignTo declaration to anchor region 16 -> nothing inserted, region 2 has no stored False, a note
    T1  Initialize closed by 'end; // procedure' (ORM3 form) still anchors region 17
    H1  a class with its own DefineProperties (ORM3 uFOLDERS) gets no region 16 / 17 and no stored False
    R1  the updated legacy unit compiles and OrmEnumRun passes (stream by byte, round trip)
    R2  the fallback unit compiles and its enumerations still round-trip (streamed by identifier)
    S1 / S2 (v166 ORMSF166)  update-orm writes the missing uMicStreamFields.pas like gen-orm; an existing one stays untouched
  Run: pwsh -File tests\autotest\run_v165_ORMT_A3.ps1 [-Exe <drag-lint.exe>] [-SkipCompile]
#>
[CmdletBinding()]
param([string]$Exe = '', [switch]$SkipCompile)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Continue'
$script:pass = 0
$script:fail = 0
function Check($n, $ok, $d = '') {
  if ($ok) { $script:pass++; Write-Host "[PASS] $n" -ForegroundColor Green } else { $script:fail++; Write-Host "[FAIL] $n $d" -ForegroundColor Red }
}
Write-Host '== v165 ORMT-A3: update-orm keeps enumerations streamed on a unit without regions 16 / 17 ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$stubs = (Resolve-Path "$PSScriptRoot\..\fieldrepo\ormgen").Path
$work = Join-Path ([IO.Path]::GetTempPath()) ('dl-v165-ormt-a3-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
$ansi = [Text.Encoding]::GetEncoding(1252)
function Run([string[]]$a) {
  $o = & { $ErrorActionPreference = 'Continue'; '' | & $Exe @a 2>&1 | ForEach-Object { "$_" } }
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = (($o | ForEach-Object { "$_" }) -join "`n") }
}
function ReadText($f) { [IO.File]::ReadAllText($f, $ansi) }
function WriteText($f, $t) { [IO.File]::WriteAllText($f, $t, $ansi) }
function Hash($f) { (Get-FileHash -LiteralPath $f).Hash }
# the body of region <id> of a unit text ('' when the region is absent); <kind> DB-RAD or DLFR
function Region($t, $id, $kind = 'DB-RAD') {
  $e = [regex]::Escape($id)
  $m = [regex]::Match($t, "(?s)\{\`$REGION '$kind $e(?: hash=[0-9a-f]{16})?'\}\r\n(.*?)\{\`$ENDREGION '$kind $e'\}")
  if ($m.Success) { $m.Groups[1].Value } else { '' }
}
# the text without its regions 16 / 17 (marker lines and body)
function Strip1617($t) { [regex]::Replace($t, "(?s)\{\`$REGION '(?:DB-RAD|DLFR) (1[67])(?: hash=[0-9a-f]{16})?'\}\r\n.*?\{\`$ENDREGION '(?:DB-RAD|DLFR) \1'\}\r\n", '') }
# what ORM3 holds today: no region 16 / 17, no hash, no stored False
function Legacy($t) { ([regex]::Replace((Strip1617 $t), "(\{\`$REGION 'DB-RAD [^' ]+) hash=[0-9a-f]{16}'", "`$1'")).Replace(' stored False', '') }
function Field($table, $name, $varType, $asType, $pk, $isEnum, $enumType) {
  @("[DL_FIELDS_INFO $table|$name]", 'VISIBLE=true', 'TRIGGERED=false', 'BG_COLOR=false', 'FG_COLOR=false', 'UNIQUE_FLAG=false',
    'FIELD_KIND=1', "PRIMARY_KEY=$pk", 'CUSTOM_TYPE=false', 'ISCALCULATED=false', 'ISLOOKUP=false', "ISENUM=$isEnum",
    "VAR_TYPE=$varType", "FIELD_AS_TYPE=$asType") + $(if ($enumType) { "ENUMTYPE=$enumType" }) + @('')
}
# one update-orm --apply over a folder holding iORDERS.PAS + the given uORDERS text; returns the run and the new text
function Update($dir, $text, $table = 'ORDERS') {
  [IO.Directory]::CreateDirectory($dir) | Out-Null
  Copy-Item (Join-Path $script:o "i$table.PAS") $dir
  WriteText (Join-Path $dir "u$table.PAS") $text
  $r = Run @('repo', 'update-orm', '--repo', $script:rp, '--code-dir', $dir, '--table', $table, '--no-backup', '--apply')
  [pscustomobject]@{ Run = $r; Text = (ReadText (Join-Path $dir "u$table.PAS")) }
}
# compiles OrmEnumRun against the units of <dir> and runs it; returns its output lines ('' entries on a failed build)
function EnumRun($dir, $tag) {
  $bin = Join-Path $work "bin-$tag"
  [IO.Directory]::CreateDirectory($bin) | Out-Null
  $cbat = Join-Path $work "compile-$tag.bat"
  $clog = Join-Path $work "compile-$tag.log"
  [IO.File]::WriteAllText($cbat, ("@echo off`r`ncall `"C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat`"`r`n" +
    "dcc64 -B -Q -NU`"$bin`" -E`"$bin`" -U`"$stubs;$dir;$script:s`" -NSSystem;Winapi;System.Win;Data;Vcl `"$stubs\OrmEnumRun.dpr`"`r`necho BUILD_EXITCODE=%errorlevel%`r`n"), [Text.Encoding]::ASCII)
  Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $cbat + '" > "' + $clog + '" 2>&1"') -Wait -NoNewWindow
  $cl = Get-Content -LiteralPath $clog -Raw
  $exe2 = Join-Path $bin 'OrmEnumRun.exe'
  if (($cl -notmatch 'BUILD_EXITCODE=0') -or -not (Test-Path -LiteralPath $exe2)) {
    return @('BUILD FAILED ' + (($cl -split "`n" | Select-String 'Error|Fatal' | Select-Object -First 4) -join ' | '))
  }
  $rl = @(& { $ErrorActionPreference = 'Continue'; & $exe2 2>&1 | ForEach-Object { "$_" } })
  $rl | Where-Object { $_ -match '^(PASS|FAIL)' } | ForEach-Object { Write-Host "  OrmEnumRun[$tag]: $_" }
  $rl
}
try {
  $empty = Join-Path $work 'r.empty.dlrepo'
  $bk = Join-Path $work 'r.empty.txt'
  $null = Run @('repo', 'init', '--repo', $empty)
  $null = Run @('repo', 'backup', '--repo', $empty, '--output', $bk)
  $rows = (Field 'ORDERS' 'ID' 'Integer' 'AsInteger' 'true' 'false' '') + (Field 'ORDERS' 'STATUS' 'TOrderStatus' 'AsByte' 'false' 'true' 'TOrderStatus') +
    (Field 'ORDERS' 'KIND' 'TOrderKind' 'AsSmallInt' 'false' 'true' 'TOrderKind') + (Field 'ORDERS' 'NOTE' 'string' 'AsString' 'false' 'false' '') +
    (Field 'PLAIN' 'ID' 'Integer' 'AsInteger' 'true' 'false' '') + (Field 'PLAIN' 'NAME' 'string' 'AsString' 'false' 'false' '')
  $out = foreach ($l in [IO.File]::ReadAllLines($bk)) {
    if ($l -match '^#end DL_FIELDS_INFO 0$') { $rows; '#end DL_FIELDS_INFO 6' }
    elseif ($l -match '^#end DL_META (\d+)$') { '[DL_META schema_read_at_utc]', 'META_VALUE=2026-12-02T00:00:00Z', '', "#end DL_META $([int]$Matches[1] + 1)" }
    else { $l }
  }
  $txt = ($out -join "`n") + "`n"
  $m = [regex]::Match($txt, '(?s)(\[DL_META schema_version\].*?\n\n)(\[DL_META schema_read_at_utc\].*?\n\n)')
  if ($m.Success) { $txt = $txt.Replace($m.Value, $m.Groups[2].Value + $m.Groups[1].Value) }
  $fx = Join-Path $work 'r.txt'
  [IO.File]::WriteAllText($fx, $txt)
  $script:rp = Join-Path $work 'r.dlrepo'
  $r = Run @('repo', 'restore', '--repo', $script:rp, '--in', $fx)
  if ($r.Code -ne 0) { throw "restore failed: $($r.Out)" }

  $script:o = Join-Path $work 'orm'
  $script:s = Join-Path $work 'srv'
  $c = Join-Path $work 'cli'
  foreach ($d in $script:o, $script:s, $c) { [IO.Directory]::CreateDirectory($d) | Out-Null }
  $r = Run @('repo', 'gen-orm', '--repo', $script:rp, '--code-dir', $script:o, '--table', 'ORDERS,PLAIN', '--apply', '--no-backup')
  if ($r.Code -ne 0) { throw "gen-orm failed: $($r.Out)" }
  $r = Run @('repo', 'gen-dataservice', '--repo', $script:rp, '--server-dir', $script:s, '--client-dir', $c, '--code-dir', $script:o, '--table', 'ORDERS', '--apply', '--no-backup')
  if ($r.Code -ne 0) { throw "gen-dataservice failed: $($r.Out)" }
  $u = ReadText (Join-Path $script:o 'uORDERS.PAS')
  $up = ReadText (Join-Path $script:o 'uPLAIN.PAS')
  $r16 = Region $u '16'
  $r17 = Region $u '17'
  if (-not $r16 -or -not $r17) { throw 'gen-orm wrote no region 16 / 17 for ORDERS' }

  $leg = Legacy $u
  Check 'L0 the legacy fixture has no region 16 / 17, no hash, no stored False' (($leg -notmatch 'DB-RAD 1[67]') -and ($leg -notmatch 'stored False') -and
    ($leg -notmatch 'hash=') -and ($leg -match "DB-RAD 2'")) ''

  $ud = Join-Path $work 'upd'
  $x = Update $ud $leg
  $un = $x.Text
  Check 'U1 update-orm --apply on the legacy unit exits 0' ($x.Run.Code -eq 0) $x.Run.Out
  $hasStored = $un -match 'stored False'
  Check 'U2 stored False is written only together with regions 16 / 17 (the gen-orm bodies)' ($hasStored -and ((Region $un '16') -ceq $r16) -and
    ((Region $un '17') -ceq $r17)) ("stored=$hasStored r16=$([bool](Region $un '16')) r17=$([bool](Region $un '17'))")
  $i16 = $un.IndexOf("{`$REGION 'DB-RAD 16")
  $mAt = [regex]::Match($un, 'procedure AssignTo\(\w+: TPersistent\); override;')
  $iAt = if ($mAt.Success) { $mAt.Index } else { -1 }
  $i17 = $un.IndexOf("{`$REGION 'DB-RAD 17")
  $iInit = $un.IndexOf('procedure TmcORDERS.Initialize;')
  $between16 = if (($i16 -gt $iAt) -and ($iAt -ge 0)) { $un.Substring($iAt, $i16 - $iAt) } else { '' }
  $between17 = if (($i17 -gt $iInit) -and ($iInit -ge 0)) { $un.Substring($iInit, $i17 - $iInit) } else { '' }
  Check 'U3a region 16 follows the AssignTo declaration in the protected section' (($i16 -gt $iAt) -and ($iAt -gt $un.IndexOf('  protected')) -and
    ($i16 -lt $un.IndexOf('  public')) -and (($between16 -split "`n").Count -eq 2)) "at=$iAt r16=$i16"
  # 1.67 L2E (57a795876, method-order): region 17 goes behind the AssignTo body (region 6, inner end;, closing end;), where
  # gen-orm writes it since L2C T-12 -- no longer behind Initialize (U4 proves it equals the gen-orm placement)
  $iE6 = $un.IndexOf("{`$ENDREGION 'DB-RAD 6'}")
  $between17 = if (($i17 -gt $iE6) -and ($iE6 -ge 0)) { $un.Substring($iE6, $i17 - $iE6) } else { '' }
  Check 'U3b region 17 follows the end of the AssignTo body (region 6)' (($i17 -gt $iE6) -and
    ($between17 -match "\A\{\`$ENDREGION 'DB-RAD 6'\}[^\r\n]*\r\n(?:[ \t]*\r\n)*[ \t]*end;[^\r\n]*\r\n(?:[ \t]*\r\n)*end;[^\r\n]*\r\n(?:[ \t]*\r\n)*\z")) "e6=$iE6 r17=$i17"
  Check 'U4 strip identity: the result minus regions 16 / 17 is the gen-orm unit minus regions 16 / 17' ((Strip1617 $un) -ceq (Strip1617 $u)) ''
  Check 'U5 the i unit is unchanged' ((Hash (Join-Path $ud 'iORDERS.PAS')) -eq (Hash (Join-Path $script:o 'iORDERS.PAS'))) ''
  $h = Hash (Join-Path $ud 'uORDERS.PAS')
  $r = Run @('repo', 'update-orm', '--repo', $script:rp, '--code-dir', $ud, '--table', 'ORDERS', '--no-backup', '--apply')
  Check 'U6 a second update-orm writes nothing' (($r.Code -eq 0) -and ($r.Out -match ' 0 changed, 2 unchanged') -and ((Hash (Join-Path $ud 'uORDERS.PAS')) -eq $h)) $r.Out

  # v166 ORMSF166: regions 10 / 11 name uMicStreamFields; update-orm plans the helper like gen-orm when the folder has none, never touches an existing one
  $genHelper = Join-Path $script:o 'uMicStreamFields.PAS'
  $updHelper = Join-Path $ud 'uMicStreamFields.PAS'
  Check 'S1 update-orm on a folder with no uMicStreamFields.pas writes it (the gen-orm helper, byte for byte)' ((Test-Path -LiteralPath $genHelper) -and (Test-Path -LiteralPath $updHelper) -and
    ((Hash $updHelper) -eq (Hash $genHelper))) 'helper missing or differs'
  $sd = Join-Path $work 'helper'
  [IO.Directory]::CreateDirectory($sd) | Out-Null
  WriteText (Join-Path $sd 'uMicStreamFields.PAS') "unit uMicStreamFields; // hand-kept`r`ninterface`r`nimplementation`r`nend.`r`n"
  $hh = Hash (Join-Path $sd 'uMicStreamFields.PAS')
  $xs = Update $sd $leg
  Check 'S2 a folder WITH a uMicStreamFields.pas: update-orm leaves it untouched (hash unchanged, no duplicate)' (($xs.Run.Code -eq 0) -and ((Hash (Join-Path $sd 'uMicStreamFields.PAS')) -eq $hh) -and
    (@(Get-ChildItem -LiteralPath $sd -Filter 'uMicStreamFields*').Count -eq 1)) $xs.Run.Out
  $xp = Update (Join-Path $work 'plain') (Legacy $up) 'PLAIN'
  Check 'C1 control: PLAIN gets no region 16 / 17, no DefineProperties, no stored False' (($xp.Run.Code -eq 0) -and ($xp.Text -notmatch 'DB-RAD 1[67]') -and
    ($xp.Text -notmatch 'DefineProperties') -and ($xp.Text -notmatch 'stored False') -and ((Strip1617 $xp.Text) -ceq (Strip1617 $up))) $xp.Run.Out

  $xd = Update (Join-Path $work 'dlfr') ($leg -replace "(\{\`$(?:END)?REGION ')DB-RAD ", '$1DLFR ')
  Check 'D1 DLFR markers: the inserted regions are spelled DLFR 16 / DLFR 17' (($xd.Run.Code -eq 0) -and ((Region $xd.Text '16' 'DLFR') -ceq $r16) -and
    ((Region $xd.Text '17' 'DLFR') -ceq $r17) -and ($xd.Text -notmatch 'DB-RAD')) $xd.Run.Out

  $atLine = [regex]::Match($leg, '(?m)^[ \t]*procedure AssignTo\(\w+: TPersistent\); override;\r\n').Value
  $noAt = if ($atLine) { $leg.Replace($atLine, '') } else { $leg }
  $xf = Update (Join-Path $work 'fallback') $noAt
  Check 'F1 fallback: no AssignTo anchor -> no region inserted, no stored False, a note names the reason' (($xf.Run.Code -eq 0) -and ($noAt -ne $leg) -and
    ($xf.Text -notmatch 'DB-RAD 1[67]') -and ($xf.Text -notmatch 'stored False') -and ($xf.Run.Out -match 'region(s)? 16 / 17 not inserted')) $xf.Run.Out

  # ORM3 closes Initialize with 'end; // procedure'
  $tail = [regex]::Replace($leg, "(\{\`$ENDREGION 'DB-RAD 3'\}\r\n(?:[ \t]*\r\n)*)end;\r\n", "`$1end; // procedure`r`n")
  $xt = Update (Join-Path $work 'tail') $tail
  Check 'T1 Initialize closed by end; // procedure: regions 16 / 17 inserted, stored False written' (($xt.Run.Code -eq 0) -and ($tail -ne $leg) -and
    ((Region $xt.Text '16') -ceq $r16) -and ((Region $xt.Text '17') -ceq $r17) -and ($xt.Text -match 'stored False')) $xt.Run.Out
  # ORM3 uFOLDERS / uINSPRSLT declare their own DefineProperties (hand-written stream of time stamps)
  $own = $leg.Replace($atLine, $atLine + "     procedure DefineProperties(Filer: TFiler); override;`r`n")
  $xo = Update (Join-Path $work 'own') $own
  Check 'H1 own DefineProperties: no region inserted, no stored False, a note names it' (($xo.Run.Code -eq 0) -and ($own -ne $leg) -and
    ($xo.Text -notmatch 'DB-RAD 1[67]') -and ($xo.Text -notmatch 'stored False') -and ($xo.Run.Out -match 'declares its own DefineProperties')) $xo.Run.Out

  if (-not $SkipCompile) {
    $rl = EnumRun $ud 'upd'
    Check 'R1 the updated legacy unit compiles; OrmEnumRun streams each enumeration as its byte and round-trips' (@($rl | Where-Object { $_ -match '^SUMMARY pass=4 fail=0$' }).Count -eq 1) ($rl -join ' | ')
    # the fallback unit has no AssignTo: give it back (hand code) so it compiles, without regions 16 / 17
    $fb = Join-Path $work 'fallback'
    # 1.67 ORM167: gen-orm no longer pads its lines (trailing-whitespace), so the protected line is matched, not spelled
    WriteText (Join-Path $fb 'uORDERS.PAS') (([regex]'(?m)^(  protected[ \t]*\r\n)').Replace($xf.Text, { param($m) $m.Value + $atLine }, 1))
    $rl = EnumRun $fb 'fallback'
    Check 'R2 the fallback unit compiles and its enumerations still round-trip (streamed by identifier)' (@($rl | Where-Object { $_ -match '^PASS E4 ' }).Count -eq 1) ($rl -join ' | ')
  }
  else {
    # TAILS166-F N1: a skipped check is said, not silent, and the summary is no full PASS
    $script:skipped = 2
    Write-Host '[SKIPPED] R1 the updated legacy unit compiles + OrmEnumRun (-SkipCompile)' -ForegroundColor Yellow
    Write-Host '[SKIPPED] R2 the fallback unit compiles + round-trips (-SkipCompile)' -ForegroundColor Yellow
  }
}
catch { Check 'no exception' $false $_.Exception.Message }
finally { try { [IO.Directory]::Delete($work, $true) } catch { } }
Write-Host ("v165 ORMT-A3: {0} PASS, {1} FAIL{2}" -f $script:pass, $script:fail, $(if ($script:skipped) { ", $($script:skipped) SKIPPED (-SkipCompile: not a full PASS)" } else { '' }))
if ($script:fail -gt 0) { exit 1 } else { exit 0 }
