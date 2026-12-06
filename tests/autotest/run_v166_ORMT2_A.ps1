#Requires -Version 7.3
# dl:serial: compiles generated units with dcc64 in the temp tree -- one dcc build at a time
<#
  run_v166_ORMT2_A.ps1 -- 1.66 lane ORMT2-A (ORM redo T2): `repo gen-orm` writes BinWrite / BinRead per table (the ORM3
  Binary object format, FOLDERS shape) in the new region pair DB-RAD 18 (declarations) / 19 (implementation), and
  `repo update-orm` inserts that pair into a unit that predates it.
  Fixture: table BINALL with one column of every type the generator streams (TBcd, Int64, TBytes,
  Boolean, Integer, TABZMemoryStream, TStringList, TDateTime, TPicture, Double, SmallInt, TSQLTimeStamp,
  TSQLTimeStampOffset, an enumeration stored as a byte, Byte, string); table EN = a key and one enumeration; table DT =
  TDate + TTime, checked as text only here (region 10 of such a unit did not compile against MStreams: WriteB(TTime) is
  ambiguous between its Double and TDateTime overloads, E2251; fixed by 1.66 ORMT2-C, whose runner compiles uDT).
    G1  region 18 sits in the protected section and declares the two overrides
    G2  region 18 / 19 of BINALL equal the golden files tests\fieldrepo\ormgen\golden\uBINALL.region18/19.golden.txt
    G3  an enumeration is ONE byte: ToByte / ReadEnumByte<T>('X') (owner ruling 2026-12-03; 1.67 ORMT3-ENUMREAD: the range-checked
        ORM3 reader, never TEnum.FromByte), no WriteEnum / Int32 ReadEnum
    G4  BinRead mirrors BinWrite: the same columns in the same order
    G5  no locals, no RTTI, no MStreams, no logging in region 19
    G6  the interface uses clause names uMicBinaryStream; EN gets the pair too
    G7  TDate / TTime are written as Double(f) and read with ReadDouble
    G8  a table without a stored column (NOCOL: one calculated column) gets bodies that say so, not empty stubs
    U1  update-orm over a unit without regions 18 / 19 inserts them (and uMicBinaryStream), bodies = gen-orm's;
        removing the inserted lines gives the old unit back
    U2  a second update-orm writes nothing
    U3  a unit whose class declares its own BinWrite / BinRead (the ORM3 hand prototype) gets no pair; the note says why
    U4  stale bodies in regions 18 / 19 (unhashed, a generated line missing) are regenerated
    U5  a unit of an enumeration table without 16 / 17 / 18 / 19 gets all four
    U6  a comment in the interface uses clause (ORM3 ', //MscTypes,') does not stop the insertion; a directive does
    R1  the generated units compile with the stub units of tests\fieldrepo\ormgen, no hint or warning in them
    R2  OrmBinRun: round trip of every column, whole stream consumed, list filled in place, empty object,
        truncated stream raises, enumeration = one byte, a byte above High(T) raises EMicStreamError naming the column (1.67)
  Run: pwsh -File tests\autotest\run_v166_ORMT2_A.ps1 [-Exe <drag-lint.exe>] [-SkipCompile]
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
Write-Host '== v166 ORMT2-A: generated BinWrite / BinRead per table (regions 18 / 19) ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$stubs = (Resolve-Path "$PSScriptRoot\..\fieldrepo\ormgen").Path
$golden = Join-Path $stubs 'golden'
$work = Join-Path ([IO.Path]::GetTempPath()) ('dl-v166-ormt2-a-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
$ansi = [Text.Encoding]::GetEncoding(1252)
function Run([string[]]$a) {
  $o = & { $ErrorActionPreference = 'Continue'; '' | & $Exe @a 2>&1 | ForEach-Object { "$_" } }
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = (($o | ForEach-Object { "$_" }) -join "`n") }
}
function ReadText($f) { [IO.File]::ReadAllText($f, $ansi) }
function WriteText($f, $t) { [IO.File]::WriteAllText($f, $t, $ansi) }
function Hash($f) { (Get-FileHash -LiteralPath $f).Hash }
# the body of region <id> of a unit text ('' when the region is absent)
function Region($t, $id) {
  $e = [regex]::Escape($id)
  $m = [regex]::Match($t, "(?s)\{\`$REGION 'DB-RAD $e(?: hash=[0-9a-f]{16})?'\}\r\n(.*?)\{\`$ENDREGION 'DB-RAD $e'\}")
  if ($m.Success) { $m.Groups[1].Value } else { '' }
}
# the unit text without region <id> (its marker lines and body)
function Without($t, $id) {
  $e = [regex]::Escape($id)
  [regex]::Replace($t, "(?s)\{\`$REGION 'DB-RAD $e(?: hash=[0-9a-f]{16})?'\}\r\n.*?\{\`$ENDREGION 'DB-RAD $e'\}\r\n", '')
}
function Field($table, $name, $varType, $asType, $pk, $isEnum, $enumType, $calc = 'false') {
  @("[DL_FIELDS_INFO $table|$name]", 'VISIBLE=true', 'TRIGGERED=false', 'BG_COLOR=false', 'FG_COLOR=false', 'UNIQUE_FLAG=false',
    'FIELD_KIND=1', "PRIMARY_KEY=$pk", 'CUSTOM_TYPE=false', "ISCALCULATED=$calc", 'ISLOOKUP=false', "ISENUM=$isEnum",
    "VAR_TYPE=$varType", "FIELD_AS_TYPE=$asType") + $(if ($enumType) { "ENUMTYPE=$enumType" }) + @('')
}
try {
  # a repository made through the product's own text format
  $empty = Join-Path $work 'r.empty.dlrepo'
  $bk = Join-Path $work 'r.empty.txt'
  $null = Run @('repo', 'init', '--repo', $empty)
  $null = Run @('repo', 'backup', '--repo', $empty, '--output', $bk)
  $cols = @(
    @('AMOUNT', 'TBcd', 'AsFMTBCD'), @('BIG', 'Int64', 'AsLargeInt'), @('BLOB', 'TBytes', 'AsBytes'), @('FLAG', 'Boolean', 'AsBoolean'),
    @('IMAGE', 'TABZMemoryStream', 'AsBlob'),
    @('LINES', 'TStringList', 'AsString'), @('MOMENT', 'TDateTime', 'AsDateTime'), @('PIC', 'TPicture', 'AsBlob'),
    @('RATE', 'Double', 'AsFloat'), @('SMALL', 'SmallInt', 'AsSmallInt'), @('STAMP', 'TSQLTimeStamp', 'AsSQLTimeStamp'),
    @('STAMPZ', 'TSQLTimeStampOffset', 'AsSQLTimeStampOffset'), @('TINY', 'Byte', 'AsByte'), @('TITLE', 'string', 'AsString'))
  $rows = (Field 'BINALL' 'ID' 'Integer' 'AsInteger' 'true' 'false' '') + (Field 'BINALL' 'STATUS' 'TOrderStatus' 'AsByte' 'false' 'true' 'TOrderStatus')
  foreach ($c in $cols) { $rows += (Field 'BINALL' $c[0] $c[1] $c[2] 'false' 'false' '') }
  $rows += (Field 'EN' 'ID' 'Integer' 'AsInteger' 'true' 'false' '') + (Field 'EN' 'STATUS' 'TOrderStatus' 'AsByte' 'false' 'true' 'TOrderStatus')
  $rows += (Field 'DT' 'ID' 'Integer' 'AsInteger' 'true' 'false' '') + (Field 'DT' 'CLOCK' 'TTime' 'AsTime' 'false' 'false' '') + (Field 'DT' 'DAY' 'TDate' 'AsDate' 'false' 'false' '')
  $rows += (Field 'NOCOL' 'ONLYCALC' 'string' 'AsString' 'false' 'false' '' 'true')
  $n = $cols.Count + 8
  $out = foreach ($l in [IO.File]::ReadAllLines($bk)) {
    if ($l -match '^#end DL_FIELDS_INFO 0$') { $rows; "#end DL_FIELDS_INFO $n" }
    elseif ($l -match '^#end DL_META (\d+)$') { '[DL_META schema_read_at_utc]', 'META_VALUE=2026-12-04T00:00:00Z', '', "#end DL_META $([int]$Matches[1] + 1)" }
    else { $l }
  }
  $txt = ($out -join "`n") + "`n"
  $m = [regex]::Match($txt, '(?s)(\[DL_META schema_version\].*?\n\n)(\[DL_META schema_read_at_utc\].*?\n\n)')
  if ($m.Success) { $txt = $txt.Replace($m.Value, $m.Groups[2].Value + $m.Groups[1].Value) }
  $fx = Join-Path $work 'r.txt'
  [IO.File]::WriteAllText($fx, $txt)
  $rp = Join-Path $work 'r.dlrepo'
  $r = Run @('repo', 'restore', '--repo', $rp, '--in', $fx)
  if ($r.Code -ne 0) { throw "restore failed: $($r.Out)" }

  $o = Join-Path $work 'orm'
  [IO.Directory]::CreateDirectory($o) | Out-Null
  $r = Run @('repo', 'gen-orm', '--repo', $rp, '--code-dir', $o, '--table', 'BINALL,EN,DT,NOCOL', '--apply', '--no-backup')
  Check 'gen-orm wrote the units' (($r.Code -eq 0) -and (Test-Path (Join-Path $o 'uBINALL.PAS')) -and (Test-Path (Join-Path $o 'uEN.PAS'))) $r.Out
  $u = ReadText (Join-Path $o 'uBINALL.PAS')
  $ue = ReadText (Join-Path $o 'uEN.PAS')
  $r18 = Region $u '18'
  $r19 = Region $u '19'

  $i18 = $u.IndexOf("{`$REGION 'DB-RAD 18")
  Check 'G1 region 18 sits in the protected section and declares both overrides' (($i18 -gt $u.IndexOf('  protected')) -and
    ($i18 -lt $u.IndexOf('  public')) -and $r18.Contains('procedure BinWrite(AWriter: TMicBinaryWriter); override;') -and
    $r18.Contains('procedure BinRead(AReader: TMicBinaryReader); override;')) $r18
  $g18 = ReadText (Join-Path $golden 'uBINALL.region18.golden.txt')
  $g19 = ReadText (Join-Path $golden 'uBINALL.region19.golden.txt')
  Check 'G2a region 18 of BINALL = golden' ($r18 -ceq $g18) $r18
  Check 'G2b region 19 of BINALL = golden' ($r19 -ceq $g19) $r19
  Check 'G3 the enumeration is one byte: ToByte / ReadEnumByte<T>(''X''), no FromByte, no WriteEnum / Int32 ReadEnum' ($r19.Contains('AWriter.Write(fSTATUS.ToByte);') -and
    ($r19 -match '(?m)^  fSTATUS\s*:= AReader\.ReadEnumByte<TOrderStatus>\(''STATUS''\);\r$') -and ($r19 -notmatch 'FromByte|WriteEnum|ReadEnum\(')) $r19
  $wr = [regex]::Match($r19, '(?s)BinWrite\(AWriter: TMicBinaryWriter\);\r\nbegin\r\n(.*?)\r\nend;').Groups[1].Value
  $rd = [regex]::Match($r19, '(?s)BinRead\(AReader: TMicBinaryReader\);\r\nbegin\r\n(.*?)\r\nend;').Groups[1].Value
  $wCols = @([regex]::Matches($wr, '(?m)^  AWriter\.\w+\((?:Double\()?f(\w+)') | ForEach-Object { $_.Groups[1].Value })
  $rCols = @([regex]::Matches($rd, '(?m)^  (?:f(\w+)\s*:=|AReader\.\w+\(f(\w+),)') | ForEach-Object { $_.Groups[1].Value + $_.Groups[2].Value })
  Check 'G4 BinRead mirrors BinWrite: the same 16 columns in the same order' (($wCols.Count -eq 16) -and (($wCols -join ',') -ceq ($rCols -join ','))) "w=$($wCols -join ',') r=$($rCols -join ',')"
  Check 'G5 region 19: no locals, no RTTI, no MStreams, no logging' (($r19 -ne '') -and ($r19 -notmatch '(?im)^\s*var\b|\bvar\s+\w+\s*:') -and ($r19 -notmatch 'TypInfo|Rtti|GetPropInfo|AStream|TABZMemoryStream\.|Log\(')) $r19
  Check 'G6 uses uMicBinaryStream; EN gets the pair as well' (($u -match '(?is)\binterface\b.*?\buses\b[^;]*\buMicBinaryStream\b[^;]*;.*?\bimplementation\b') -and
    ((Region $ue '18') -ne '') -and ((Region $ue '19') -match 'fSTATUS\s*:= AReader\.ReadEnumByte<TOrderStatus>\(''STATUS''\);')) ''

  $r19d = Region (ReadText (Join-Path $o 'uDT.PAS')) '19'
  Check 'G7 TDate / TTime travel as a Double (the cast keeps clear of the WriteB / Write overloads of TDateTime)' ($r19d.Contains('AWriter.Write(Double(fCLOCK));') -and
    $r19d.Contains('AWriter.Write(Double(fDAY));') -and ($r19d -match '(?m)^  fCLOCK\s*:= AReader\.ReadDouble;\r$') -and ($r19d -match '(?m)^  fDAY\s*:= AReader\.ReadDouble;\r$')) $r19d

  $r19n = Region (ReadText (Join-Path $o 'uNOCOL.PAS')) '19'
  Check 'G8 a table without a stored column: both bodies say so (no empty stub for empty-procedure-body)' ($r19n.Contains("begin
  { no stored column: nothing to write }
end;") -and
    $r19n.Contains("begin
  { no stored column: nothing to read }
end;")) $r19n

  # update-orm: a unit as gen-orm wrote it before 1.66 -- no regions 18 / 19, no uMicBinaryStream
  $uo = Join-Path $work 'upd'
  [IO.Directory]::CreateDirectory($uo) | Out-Null
  Copy-Item (Join-Path $o 'iBINALL.PAS') $uo
  $old = (Without (Without $u '18') '19') -replace ',\r\n  uMicBinaryStream;', ';'
  WriteText (Join-Path $uo 'uBINALL.PAS') $old
  $r = Run @('repo', 'update-orm', '--repo', $rp, '--code-dir', $uo, '--table', 'BINALL', '--no-backup', '--apply')
  $un = ReadText (Join-Path $uo 'uBINALL.PAS')
  Check 'U1a update-orm inserts regions 18 / 19 with the gen-orm bodies, exit 0' (($r.Code -eq 0) -and ($r18 -ne '') -and ($r19 -ne '') -and ($old -notmatch 'DB-RAD 1[89]') -and
    ($old -notmatch 'uMicBinaryStream') -and ((Region $un '18') -ceq $r18) -and ((Region $un '19') -ceq $r19)) $r.Out
  Check 'U1b ... and names uMicBinaryStream in the interface uses clause' ($un -match '(?is)\binterface\b.*?\buses\b[^;]*\buMicBinaryStream\b[^;]*;.*?\bimplementation\b') ''
  $back = (Without (Without $un '18') '19') -replace ', uMicBinaryStream;', ';'
  Check 'U1c removing the inserted lines gives the old unit back' (($un -match 'DB-RAD 19') -and ($back -ceq $old)) ''
  $h = Hash (Join-Path $uo 'uBINALL.PAS')
  $r = Run @('repo', 'update-orm', '--repo', $rp, '--code-dir', $uo, '--table', 'BINALL', '--no-backup', '--apply')
  Check 'U2 a second update-orm writes nothing' (($r.Code -eq 0) -and ($r.Out -match ' 0 changed, 2 unchanged') -and ((Hash (Join-Path $uo 'uBINALL.PAS')) -eq $h)) $r.Out

  # the ORM3 hand prototype: the class declares BinWrite / BinRead itself (uFOLDERS / uINSPRSLT until pilot 2)
  $up = Join-Path $work 'proto'
  [IO.Directory]::CreateDirectory($up) | Out-Null
  Copy-Item (Join-Path $o 'iBINALL.PAS') $up
  $proto = $old -replace '(?m)^(\s*procedure AssignTo\(\w+: TPersistent\); override;\r\n)', ("`$1{`$REGION 'MicStream prototype -- hand-written, not DB-RAD'}`r`n" +
    "     procedure BinWrite(AWriter: TMicBinaryWriter); override;`r`n     procedure BinRead(AReader: TMicBinaryReader); override;`r`n" +
    "{`$ENDREGION 'MicStream prototype -- hand-written, not DB-RAD'}`r`n")
  WriteText (Join-Path $up 'uBINALL.PAS') $proto
  $r = Run @('repo', 'update-orm', '--repo', $rp, '--code-dir', $up, '--table', 'BINALL', '--no-backup', '--apply')
  $pn = ReadText (Join-Path $up 'uBINALL.PAS')
  Check 'U3 a class with its own BinWrite / BinRead gets no region 18 / 19; the note says why' (($r.Code -eq 0) -and ($proto -match 'MicStream prototype') -and
    ($pn -notmatch 'DB-RAD 1[89]') -and ($pn -ceq $proto) -and ($r.Out -match 'regions 18 / 19 not inserted: the class declares its own BinWrite / BinRead')) $r.Out

  # ORM3 writes a commented-out unit into the interface uses clause (', //MscTypes,'): the comment is not in the way;
  # a conditional ({$IFDEF}) is -- the unit could become conditional -- so that unit gets nothing
  $uc = Join-Path $work 'comment'
  [IO.Directory]::CreateDirectory($uc) | Out-Null
  Copy-Item (Join-Path $o 'iBINALL.PAS') $uc
  $oldc = [regex]::Replace($old, '(?m)^(uses\r\n)', "`$1  //MscTypes,`r`n", 1)
  WriteText (Join-Path $uc 'uBINALL.PAS') $oldc
  $r = Run @('repo', 'update-orm', '--repo', $rp, '--code-dir', $uc, '--table', 'BINALL', '--no-backup', '--apply')
  $nc = ReadText (Join-Path $uc 'uBINALL.PAS')
  Check 'U6a a comment in the interface uses clause does not stop the insertion' (($r.Code -eq 0) -and ($oldc -match '//MscTypes') -and
    ((Region $nc '19') -ceq $r19) -and ((((Without (Without $nc '18') '19') -replace ', uMicBinaryStream;', ';')) -ceq $oldc)) $r.Out
  $ud = Join-Path $work 'ifdef'
  [IO.Directory]::CreateDirectory($ud) | Out-Null
  Copy-Item (Join-Path $o 'iBINALL.PAS') $ud
  $oldd = [regex]::Replace($old, '(?m)^(uses\r\n)', "`$1  {`$IFDEF DEBUG}FastMM4,{`$ENDIF}`r`n", 1)
  WriteText (Join-Path $ud 'uBINALL.PAS') $oldd
  $r = Run @('repo', 'update-orm', '--repo', $rp, '--code-dir', $ud, '--table', 'BINALL', '--no-backup', '--apply')
  $nd = ReadText (Join-Path $ud 'uBINALL.PAS')
  Check 'U6b a directive in that clause: no region 18 / 19, the note says why' (($r.Code -eq 0) -and ($oldd -match 'IFDEF DEBUG') -and ($nd -ceq $oldd) -and
    ($r.Out -match 'regions 18 / 19 not inserted: no uses clause without a directive or a path')) $r.Out
  # stale bodies
  $us = Join-Path $work 'stale'
  [IO.Directory]::CreateDirectory($us) | Out-Null
  Copy-Item (Join-Path $o 'iBINALL.PAS') $us
  $stale = $u
  foreach ($id in '18', '19') {
    # INT-166 (ORMT2-A x ORMT2-E): since 1.66 T3 an unhashed region holding a line no generator form writes is hand code
    # (kept, REFUSED), so '// stale' no longer models a stale body. A stale generation = the generated body with its last
    # line missing (every line left is generator output): update-orm must regenerate it.
    $stale = [regex]::Replace($stale, "(?s)(\{\`$REGION 'DB-RAD $id)(?: hash=[0-9a-f]{16})?('\}\r\n)(.*?)([^\r\n]+\r\n)([ \t]*\{\`$ENDREGION 'DB-RAD $id'\})", "`$1`$2`$3`$5")
  }
  WriteText (Join-Path $us 'uBINALL.PAS') $stale
  $r = Run @('repo', 'update-orm', '--repo', $rp, '--code-dir', $us, '--table', 'BINALL', '--no-backup', '--apply')
  $sn = ReadText (Join-Path $us 'uBINALL.PAS')
  Check 'U4 stale regions 18 / 19 are regenerated' (($r.Code -eq 0) -and ((Region $stale '18') -cne $r18) -and ((Region $stale '19') -cne $r19) -and
    ((Region $sn '18') -ceq $r18) -and ((Region $sn '19') -ceq $r19)) $r.Out

  # an enumeration table from before 1.65: no 16 / 17 and no 18 / 19
  $u5 = Join-Path $work 'pre165'
  [IO.Directory]::CreateDirectory($u5) | Out-Null
  Copy-Item (Join-Path $o 'iEN.PAS') $u5
  $old5 = ((Without (Without (Without (Without $ue '16') '17') '18') '19') -replace ',\r\n  uMicBinaryStream;', ';')
  WriteText (Join-Path $u5 'uEN.PAS') $old5
  $r = Run @('repo', 'update-orm', '--repo', $rp, '--code-dir', $u5, '--table', 'EN', '--no-backup', '--apply')
  $n5 = ReadText (Join-Path $u5 'uEN.PAS')
  Check 'U5 an enumeration unit without 16 / 17 / 18 / 19 gets all four' (($r.Code -eq 0) -and ((Region $n5 '19') -ne '') -and ($old5 -notmatch 'DB-RAD 1[6-9]') -and
    ((Region $n5 '16') -ceq (Region $ue '16')) -and ((Region $n5 '17') -ceq (Region $ue '17')) -and
    ((Region $n5 '18') -ceq (Region $ue '18')) -and ((Region $n5 '19') -ceq (Region $ue '19'))) $r.Out

  if (-not $SkipCompile) {
    $bin = Join-Path $work 'bin'
    [IO.Directory]::CreateDirectory($bin) | Out-Null
    $cbat = Join-Path $work 'compile.bat'
    $clog = Join-Path $work 'compile.log'
    [IO.File]::WriteAllText($cbat, ("@echo off`r`ncall `"C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat`"`r`n" +
      "dcc64 -B -Q -NU`"$bin`" -E`"$bin`" -U`"$stubs;$o`" -NSSystem;Winapi;System.Win;Data;Vcl `"$stubs\OrmBinRun.dpr`"`r`necho BUILD_EXITCODE=%errorlevel%`r`n"), [Text.Encoding]::ASCII)
    Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $cbat + '" > "' + $clog + '" 2>&1"') -Wait -NoNewWindow
    $cl = Get-Content -LiteralPath $clog -Raw
    Check 'R1a the generated units compile with the stubs' ($cl -match 'BUILD_EXITCODE=0') (($cl -split "`n" | Select-String 'Error|Fatal' | Select-Object -First 6) -join ' | ')
    $gmsg = @($cl -split "`n" | Where-Object { $_ -match '(?i)u(BINALL|EN)\.pas\(\d+\).*(Hint|Warning)' })
    Check 'R1b no compiler hint or warning in uBINALL / uEN' (($cl -match 'BUILD_EXITCODE=0') -and ($gmsg.Count -eq 0)) ($gmsg -join ' | ')
    $exe2 = Join-Path $bin 'OrmBinRun.exe'
    if (Test-Path -LiteralPath $exe2) {
      $rl = @(& { $ErrorActionPreference = 'Continue'; & $exe2 2>&1 | ForEach-Object { "$_" } })
      $rl | Where-Object { $_ -match '^(PASS|FAIL)' } | ForEach-Object { Write-Host "  OrmBinRun: $_" }
      Check 'R2 OrmBinRun: round trip, whole stream, in place, empty, truncated, one-byte enumeration, byte above High raises' (@($rl | Where-Object { $_ -match '^SUMMARY pass=9 fail=0$' }).Count -eq 1) ($rl -join ' | ')
    } else { Check 'R2 OrmBinRun built' $false $exe2 }
  }
}
catch { Check 'no exception' $false $_.Exception.Message }
finally { if ($env:ORMT2A_KEEP) { Write-Host "kept $work" } else { try { [IO.Directory]::Delete($work, $true) } catch { } } }
Write-Host ("v166 ORMT2-A: {0} PASS, {1} FAIL" -f $script:pass, $script:fail)
if ($script:fail -gt 0) { exit 1 } else { exit 0 }
