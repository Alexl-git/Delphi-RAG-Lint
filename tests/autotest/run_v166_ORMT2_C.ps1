#Requires -Version 7.3
# dl:serial: compiles generated units with dcc64 in the temp tree -- one dcc build at a time
<#
  run_v166_ORMT2_C.ps1 -- 1.66 lane ORMT2-C (ORM redo T11): `repo gen-orm-tests` writes, per table, a DUnitX test unit
  Test.BinRoundTrip.<T>.pas that fills every stored column of Tmc<T>, sends the object through BinWrite -> BinRead
  (DB-RAD regions 18 / 19) and compares column by column; FirstDiff names the first column that differs. Also the fix
  ORMT2-A found: regions 10 / 11 of a unit with a TDate / TTime column did not compile against MStreams (WriteB of a
  TTime is ambiguous between the Double and TDateTime overloads, E2251; Read(var TTime) matches none, E2250).
  Fixture (as run_v166_ORMT2_A.ps1): BINALL = one column of every type the generator streams, EN = a key and one
  enumeration, DT = TDate + TTime, NOCOL = one calculated column only, WEIRD = a column whose type has no Binary form.
    A1  without --tests-dir: exit 1 and the message names the flag
    A2  a dry run lists the new units and writes nothing (1.67 ORM167: + Test.ServerLoad.<T> of BINALL / EN / DT; NOCOL has no key)
    A3  --apply writes Test.BinRoundTrip.<T>.pas for BINALL, EN, DT, NOCOL and lists them under 'add to project'
    A4  the BINALL test unit equals tests\fieldrepo\ormgen\golden\Test.BinRoundTrip.BINALL.golden.txt
    A5  FirstDiff compares every column BinWrite writes, in its order, and FirstDiffNamesEachColumn changes each one
    A6  WEIRD: no unit, the skipped line names the column and its type
    A7  a second --apply writes nothing
    A8  the generated units are 7-bit ASCII with CRLF line ends
    F1  region 10 of uDT writes TDate / TTime through StreamOut(.., TDateTime(f..)), region 11 reads them through StreamIn(.., TDateTime(f..))
    R1  the generated i / u units and test units compile with the stubs of tests\fieldrepo\ormgen and DUnitX, no hint or
        warning in the test units or uDT
    R2  OrmBinTestsRun (DUnitX): every generated test passes (13 = 4 x BINALL / EN / DT + 1 x NOCOL); 1.67 ORM167: + 6 x 3
        TOrmObject<T>Tests, of which the Component round trip of BINALL fails (31 = 30 + 1)
    R3  a BinRead that skips its last column fails the filled round trip, and the message names that column
  Run: pwsh -File tests\autotest\run_v166_ORMT2_C.ps1 [-Exe <drag-lint.exe>] [-SkipCompile]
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
Write-Host '== v166 ORMT2-C: per-table DUnitX round-trip test units (repo gen-orm-tests) ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$stubs = (Resolve-Path "$PSScriptRoot\..\fieldrepo\ormgen").Path
$golden = Join-Path $stubs 'golden'
$work = Join-Path ([IO.Path]::GetTempPath()) ('dl-v166-ormt2-c-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
$ansi = [Text.Encoding]::GetEncoding(1252)
function Run([string[]]$a) {
  $o = & { $ErrorActionPreference = 'Continue'; '' | & $Exe @a 2>&1 | ForEach-Object { "$_" } }
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = (($o | ForEach-Object { "$_" }) -join "`n") }
}
function ReadText($f) { [IO.File]::ReadAllText($f, $ansi) }
function WriteText($f, $t) { [IO.File]::WriteAllText($f, $t, $ansi) }
function Hash($f) { (Get-FileHash -LiteralPath $f).Hash }
function Region($t, $id) {
  $e = [regex]::Escape($id)
  $m = [regex]::Match($t, "(?s)\{\`$REGION 'DB-RAD $e(?: hash=[0-9a-f]{16})?'\}\r\n(.*?)\{\`$ENDREGION 'DB-RAD $e'\}")
  if ($m.Success) { $m.Groups[1].Value } else { '' }
}
function Field($table, $name, $varType, $asType, $pk, $isEnum, $enumType, $calc = 'false') {
  @("[DL_FIELDS_INFO $table|$name]", 'VISIBLE=true', 'TRIGGERED=false', 'BG_COLOR=false', 'FG_COLOR=false', 'UNIQUE_FLAG=false',
    'FIELD_KIND=1', "PRIMARY_KEY=$pk", 'CUSTOM_TYPE=false', "ISCALCULATED=$calc", 'ISLOOKUP=false', "ISENUM=$isEnum",
    "VAR_TYPE=$varType", "FIELD_AS_TYPE=$asType") + $(if ($enumType) { "ENUMTYPE=$enumType" }) + @('')
}
# dcc64 over one program in $pDpr with the stubs and the generated units on the unit path; returns the log text
function Compile($pDpr, $pBin, $pTag) {
  [IO.Directory]::CreateDirectory($pBin) | Out-Null
  $cbat = Join-Path $work "compile-$pTag.bat"
  $clog = Join-Path $work "compile-$pTag.log"
  [IO.File]::WriteAllText($cbat, ("@echo off`r`ncall `"C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat`"`r`n" +
    "dcc64 -B -Q -NU`"$pBin`" -E`"$pBin`" -U`"$stubs;$o;$td`" -NSSystem;Winapi;System.Win;Data;Vcl `"$pDpr`"`r`necho BUILD_EXITCODE=%errorlevel%`r`n"), [Text.Encoding]::ASCII)
  Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $cbat + '" > "' + $clog + '" 2>&1"') -Wait -NoNewWindow
  Get-Content -LiteralPath $clog -Raw
}
function RunTests($pExe) {
  $rl = @(& { $ErrorActionPreference = 'Continue'; & $pExe 2>&1 | ForEach-Object { "$_" } })
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = ($rl -join "`n") }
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
  $rows += (Field 'WEIRD' 'ID' 'Integer' 'AsInteger' 'true' 'false' '') + (Field 'WEIRD' 'ODD' 'TFooBar' 'AsString' 'false' 'false' '')
  $n = $cols.Count + 10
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
  if (($r.Code -ne 0) -or -not (Test-Path (Join-Path $o 'uDT.PAS'))) { throw "gen-orm failed: $($r.Out)" }
  $td = Join-Path $work 'tests'
  [IO.Directory]::CreateDirectory($td) | Out-Null
  $tables = 'BINALL,EN,DT,NOCOL,WEIRD'
  $names = @('BINALL', 'EN', 'DT', 'NOCOL') | ForEach-Object { "Test.BinRoundTrip.$_.pas" }

  $r = Run @('repo', 'gen-orm-tests', '--repo', $rp, '--table', $tables)
  Check 'A1 without --tests-dir: exit 1, the message names the flag' (($r.Code -eq 1) -and ($r.Out -match '--tests-dir')) $r.Out

  $r = Run @('repo', 'gen-orm-tests', '--repo', $rp, '--tests-dir', $td, '--table', $tables)
  Check 'A2 a dry run lists the four new units and writes nothing' (($r.Code -eq 0) -and
    (@($names | Where-Object { $r.Out -match ('(?m)^new .*' + [regex]::Escape($_) + '$') }).Count -eq 4) -and
    (@(Get-ChildItem -LiteralPath $td).Count -eq 0) -and ($r.Out -match 'repo gen-orm-tests: 7 new, 0 changed, 0 unchanged, 2 skipped; dry run')) $r.Out

  $r = Run @('repo', 'gen-orm-tests', '--repo', $rp, '--tests-dir', $td, '--table', $tables, '--apply', '--no-backup')
  Check 'A3 --apply writes the four units and lists them under add to project' (($r.Code -eq 0) -and
    (@($names | Where-Object { Test-Path -LiteralPath (Join-Path $td $_) }).Count -eq 4) -and
    (@($names | Where-Object { $r.Out -match ('(?m)^add to project: .*' + [regex]::Escape($_) + '$') }).Count -eq 4) -and
    ($r.Out -match 'repo gen-orm-tests: 7 new, 0 changed, 0 unchanged, 2 skipped; 7 written')) $r.Out
  $tb = Join-Path $td 'Test.BinRoundTrip.BINALL.pas'
  $t = if (Test-Path -LiteralPath $tb) { ReadText $tb } else { '' }
  $gf = Join-Path $golden 'Test.BinRoundTrip.BINALL.golden.txt'
  $g = if (Test-Path -LiteralPath $gf) { ReadText $gf } else { '<no golden file>' }
  Check 'A4 the BINALL test unit equals the golden file' ($t -ceq $g) "(set ORMT2C_KEEP=1 and diff $tb against $gf)"

  # the columns region 19 writes, in its order, against the ones FirstDiff compares and the control changes
  $u = ReadText (Join-Path $o 'uBINALL.PAS')
  $wr = [regex]::Match((Region $u '19'), '(?s)BinWrite\(AWriter: TMicBinaryWriter\);\r\nbegin\r\n(.*?)\r\nend;').Groups[1].Value
  $wCols = @([regex]::Matches($wr, '(?m)^  AWriter\.\w+\((?:Double\()?f(\w+)') | ForEach-Object { $_.Groups[1].Value })
  # 1.67 ORM167: FirstDiff compares every column into Same (one element per column, in order) and names it through COLUMN_NAMES
  $fd = [regex]::Match($t, '(?s)function TOrmFixture\w+\.FirstDiff\(.*?\nend;').Value
  $sameCols = @([regex]::Matches($fd, '(?m)^(?:  Same:= \[|    )\S*?pA\.(\w+)') | ForEach-Object { $_.Groups[1].Value })
  $nameCols = @([regex]::Matches([regex]::Match($t, '(?s)COLUMN_NAMES: TArray<string> = \[(.*?)\];').Groups[1].Value, "'(\w+)'") | ForEach-Object { $_.Groups[1].Value })
  $dCols = if (($sameCols -join ',') -ceq ($nameCols -join ',')) { $sameCols } else { @('mismatch') + $sameCols }
  $cc = [regex]::Match($t, '(?s)procedure TBinRoundTripBINALLTests\.FirstDiffNamesEachColumn;.*?\nend;').Value
  # 1.67 ORM167: the control calls Expect('<column>') after changing one column (Expect asserts FirstDiff and fills B again)
  $cCols = @([regex]::Matches($cc, "(?m)^    (?:Assert\.AreEqual\('(\w+)', FirstDiff\w*\(A, B\)\)|Expect\('(\w+)'\));\r$") | ForEach-Object { $_.Groups[1].Value + $_.Groups[2].Value })
  Check 'A5 FirstDiff and the control cover every column BinWrite writes, in its order' (($wCols.Count -eq 16) -and
    (($wCols -join ',') -ceq ($dCols -join ',')) -and (($wCols -join ',') -ceq ($cCols -join ','))) "w=$($wCols -join ',') d=$($dCols -join ',') c=$($cCols -join ',')"

  Check 'A6 WEIRD: no unit, the skipped line names the column and its type' ((-not (Test-Path -LiteralPath (Join-Path $td 'Test.BinRoundTrip.WEIRD.pas'))) -and
    ($r.Out -match "(?m)^skipped .*Test\.BinRoundTrip\.WEIRD\.pas: column ODD has no Binary form \(VAR_TYPE TFooBar\)")) $r.Out

  $h = @($names | ForEach-Object { Hash (Join-Path $td $_) }) -join ','
  $r = Run @('repo', 'gen-orm-tests', '--repo', $rp, '--tests-dir', $td, '--table', $tables, '--apply', '--no-backup')
  Check 'A7 a second --apply writes nothing' (($r.Code -eq 0) -and ($r.Out -match 'repo gen-orm-tests: 0 new, 0 changed, 7 unchanged, 2 skipped') -and
    ((@($names | ForEach-Object { Hash (Join-Path $td $_) }) -join ',') -eq $h)) $r.Out

  $bad = @($names | Where-Object {
      if (-not (Test-Path -LiteralPath (Join-Path $td $_))) { return $true }
      $b = [IO.File]::ReadAllBytes((Join-Path $td $_))
      (@($b | Where-Object { $_ -gt 127 }).Count -gt 0) -or ([Text.Encoding]::ASCII.GetString($b) -match '(?<!\r)\n')
    })
  Check 'A8 the generated units are 7-bit ASCII with CRLF' ($bad.Count -eq 0) ($bad -join ', ')

  $ud = ReadText (Join-Path $o 'uDT.PAS')
  $r10 = Region $ud '10'
  $r11 = Region $ud '11'
  # INT-166 (ORMGEN6 + ORMT2-C): regions 10 / 11 stream through the StreamOut / StreamIn helpers (uMicStreamFields); the
  # cast to TDateTime is what this check pins, in that form: StreamOut(Result, AStream, TDateTime(fX)).
  Check 'F1 regions 10 / 11 of uDT cast TDate / TTime to TDateTime' ($r10.Contains('StreamOut(Result, AStream, TDateTime(fCLOCK));') -and
    $r10.Contains('StreamOut(Result, AStream, TDateTime(fDAY));') -and $r11.Contains('StreamIn(Result, AStream, TDateTime(fCLOCK));') -and
    $r11.Contains('StreamIn(Result, AStream, TDateTime(fDAY));')) "$r10 $r11"

  if (-not $SkipCompile) {
    $bin = Join-Path $work 'bin'
    $cl = Compile "$stubs\OrmBinTestsRun.dpr" $bin 'run'
    Check 'R1a the generated units and test units compile with the stubs and DUnitX' ($cl -match 'BUILD_EXITCODE=0') (($cl -split "`n" | Select-String 'Error|Fatal' | Select-Object -First 8) -join ' | ')
    $gmsg = @($cl -split "`n" | Where-Object { $_ -match '(?i)(Test\.BinRoundTrip\.\w+|uDT)\.pas\(\d+\).*(Hint|Warning)' })
    Check 'R1b no compiler hint or warning in the test units or uDT' (($cl -match 'BUILD_EXITCODE=0') -and ($gmsg.Count -eq 0)) ($gmsg -join ' | ')
    $exe2 = Join-Path $bin 'OrmBinTestsRun.exe'
    if (Test-Path -LiteralPath $exe2) {
      $rr = RunTests $exe2
      # 1.67 ORM167: + TOrmObject<T>Tests (6 per table with stored columns); the Component round trip of BINALL fails at its
      # first column that is not published-streamable (a generator gap of the Component format, see the 1.67 report); since
      # 1.67 L2C T-12 (c52964953) the record columns (TBcd AMOUNT, TSQLTimeStamp[Offset]) stream by hand in regions 16 / 17,
      # so the first gap is the bytes column BLOB (TBytes), no longer AMOUNT
      Check 'R2 every generated test passes (31) but the Component round trip of BINALL' (($rr.Out -match '(?m)^30 passed, 1 failed\r?$') -and
        ($rr.Out -match '(?s)TOrmObjectBINALLTests\.ComponentRoundTrip.{0,400}?first column that differs: BLOB')) $rr.Out
    } else { Check 'R2 OrmBinTestsRun built' $false $exe2 }

    # the mutant: BinRead of BINALL forgets its last column (TITLE)
    $mo = Join-Path $work 'mutant'
    [IO.Directory]::CreateDirectory($mo) | Out-Null
    $mu = [regex]::Replace($u, '(?m)^  fTITLE\s*:= AReader\.ReadUStr\(''TITLE''\);\r\n', '')
    WriteText (Join-Path $mo 'uBINALL.PAS') $mu
    $o0 = $o
    $o = "$mo;$o0"
    $mbin = Join-Path $work 'mbin'
    $cl = Compile "$stubs\OrmBinTestsRun.dpr" $mbin 'mutant'
    $o = $o0
    $mexe = Join-Path $mbin 'OrmBinTestsRun.exe'
    if (($mu -ne $u) -and ($cl -match 'BUILD_EXITCODE=0') -and (Test-Path -LiteralPath $mexe)) {
      $rr = RunTests $mexe
      Check 'R3 a BinRead without its last column fails the filled round trip, naming TITLE' (($rr.Code -ne 0) -and
        ($rr.Out -match 'FilledRoundTrip') -and ($rr.Out -match 'first column that differs: TITLE')) $rr.Out
    } else { Check 'R3 the mutant was built' $false "changed=$($mu -ne $u) $(($cl -split "`n" | Select-String 'Error|Fatal' | Select-Object -First 4) -join ' | ')" }
  }
}
catch { Check 'no exception' $false $_.Exception.Message }
finally { if ($env:ORMT2C_KEEP) { Write-Host "kept $work" } else { try { [IO.Directory]::Delete($work, $true) } catch { } } }
Write-Host ("v166 ORMT2-C: {0} PASS, {1} FAIL" -f $script:pass, $script:fail)
if ($script:fail -gt 0) { exit 1 } else { exit 0 }
