#Requires -Version 7.3
# dl:serial: compiles generated units with dcc64 in the temp tree -- one dcc build at a time
<#
  run_v167_ORM167_T11.ps1 -- 1.67 lane ORM167 (ORM redo T11, the rest ORMT2-C left): `repo gen-orm-tests` writes, per
  table, Test.BinRoundTrip.<T>.pas with a second fixture TOrmObject<T>Tests (MStreams Writer / Reader, the TComponent
  stream, Assign, the interface Assign as a deep copy, Initialize) and, per keyed table, Test.ServerLoad.<T>.pas
  (TDataService_<T>_SERVER.Load: a miss leaves the object unchanged; NULL columns stay NULL through Load + Save).
  Fixture: BINALL / EN / DT / NOCOL as DLTester DLT.T4e10.V166OrmT2C; NUL = ID key + NAME (string) + QTY
  (Integer, NULL_FLAG 1 = NOT NULL) + SEEN (TDateTime) + STATUS (enumeration); TKEY = a TDateTime key (no SERVER test).
    T1  gen-orm-tests plans the object unit of every streamable table and the SERVER unit of every keyed one; NOCOL and
        TKEY get a 'no SERVER Load test' line naming why
    T2  the object unit exports TOrmFixture<T> (Fill / FirstDiff; only when the table gets a SERVER test) and declares
        TOrmObject<T>Tests with its six tests
    T3  the SERVER unit of NUL: constant SQL (key :P0), every nullable non-key column set NULL and read back, never QTY
    T4  the generated units are 7-bit ASCII with CRLF line ends
    T5  WIDE (a key + 70 nullable columns): the SQL constants are wrapped literals (no dl:ok), no line over 1020 chars
    R1  the object test units compile with the stubs and DUnitX, no hint or warning in them
    R2  OrmT11TestsRun: every test passes except the known Component gap of BINALL (record / bytes / stream columns are
        not published-streamable -- generator finding for the Component format)
    R3  mutants of uNUL: Assign without QTY, the interface Assign without SEEN, Initialize without NAME, Reader without
        STATUS -- each fails its own test, and the message names that column
    S1  the SERVER test units compile with the _SERVER units (gen-dataservice --save-form current: .Value binds, so a
        prepared Firebird parameter keeps its type), the stubs and uOrmTestDb (embedded Firebird)
    S2  on a private embedded Firebird (22 = the 20 object tests of EN / NUL the units pull in + 2): the miss tests pass; NullSurvivesLoadSave FAILS for NUL naming NAME and for EN naming
        STATUS (today's ReadRow / WriteParams turn NULL into a value: owner decision H6 is open -- category OrmNull)
    S3  a Load that reads the row on a miss too fails LoadMissLeavesObjectUnchanged
    S4  the NULL test can pass: a uNUL_SERVER whose WriteParams binds NULL for an empty column passes it
  Run: pwsh -File tests\autotest\run_v167_ORM167_T11.ps1 [-Exe <drag-lint.exe>] [-SkipCompile]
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
Write-Host '== v167 ORM167: gen-orm-tests -- object contracts + SERVER Load (ORM redo T11 rest) ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$stubs = (Resolve-Path "$PSScriptRoot\..\fieldrepo\ormgen").Path
. (Join-Path $PSScriptRoot 'lib\FirebirdEmbed.ps1')
$work = Join-Path ([IO.Path]::GetTempPath()) ('dl-v167-orm167-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
$ansi = [Text.Encoding]::GetEncoding(1252)
function Run([string[]]$a) {
  $o = & { $ErrorActionPreference = 'Continue'; '' | & $Exe @a 2>&1 | ForEach-Object { "$_" } }
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = (($o | ForEach-Object { "$_" }) -join "`n") }
}
function ReadText($f) { [IO.File]::ReadAllText($f, $ansi) }
function WriteText($f, $t) { [IO.File]::WriteAllText($f, $t, $ansi) }
function Field($table, $name, $varType, $asType, $pk, $isEnum, $enumType, $calc = 'false', $nullFlag = '') {
  @("[DL_FIELDS_INFO $table|$name]", 'VISIBLE=true', 'TRIGGERED=false', 'BG_COLOR=false', 'FG_COLOR=false', 'UNIQUE_FLAG=false',
    'FIELD_KIND=1', "PRIMARY_KEY=$pk", 'CUSTOM_TYPE=false', "ISCALCULATED=$calc", 'ISLOOKUP=false', "ISENUM=$isEnum",
    "VAR_TYPE=$varType", "FIELD_AS_TYPE=$asType") + $(if ($enumType) { "ENUMTYPE=$enumType" }) + $(if ($nullFlag) { "NULL_FLAG=$nullFlag" }) + @('')
}
# dcc64 over one program with the stubs and the generated units on the unit path; returns the log text
function Compile($pDpr, $pBin, $pTag, $pPath) {
  [IO.Directory]::CreateDirectory($pBin) | Out-Null
  $cbat = Join-Path $work "compile-$pTag.bat"
  $clog = Join-Path $work "compile-$pTag.log"
  [IO.File]::WriteAllText($cbat, ("@echo off`r`ncall `"C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat`"`r`n" +
    "dcc64 -B -Q -NU`"$pBin`" -E`"$pBin`" -U`"$pPath`" -NSSystem;Winapi;System.Win;Data;Vcl `"$pDpr`"`r`necho BUILD_EXITCODE=%errorlevel%`r`n"), [Text.Encoding]::ASCII)
  Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $cbat + '" > "' + $clog + '" 2>&1"') -Wait -NoNewWindow
  Get-Content -LiteralPath $clog -Raw
}
function RunTests($pExe) {
  $rl = @(& { $ErrorActionPreference = 'Continue'; & $pExe 2>&1 | ForEach-Object { "$_" } })
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = ($rl -join "`n") }
}
function Errors($pLog) { (($pLog -split "`n" | Select-String 'Error|Fatal' | Select-Object -First 8) -join ' | ') }
# True when the DUnitX log names test pTest as failed with a message matching pRegex
function FailedWith($pOut, $pTest, $pRegex) { $pOut -match ("(?s)" + [regex]::Escape($pTest) + ".{0,400}?" + $pRegex) }
try {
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
  $rows += (Field 'NUL' 'ID' 'Integer' 'AsInteger' 'true' 'false' '' 'false' '1') + (Field 'NUL' 'SEEN' 'TDateTime' 'AsDateTime' 'false' 'false' '') +
    (Field 'NUL' 'NAME' 'string' 'AsString' 'false' 'false' '') + (Field 'NUL' 'QTY' 'Integer' 'AsInteger' 'false' 'false' '' 'false' '1') +
    (Field 'NUL' 'STATUS' 'TOrderStatus' 'AsByte' 'false' 'true' 'TOrderStatus')
  $rows += (Field 'TKEY' 'STAMP' 'TDateTime' 'AsDateTime' 'true' 'false' '') + (Field 'TKEY' 'VAL' 'Integer' 'AsInteger' 'false' 'false' '')
  # WIDE: a key and 70 nullable columns (the ORM3 FOLDERS shape: one SET list longer than a Pascal line may be)
  $rows += (Field 'WIDE' 'ID' 'Integer' 'AsInteger' 'true' 'false' '')
  foreach ($i in 1..70) { $rows += (Field 'WIDE' ('COLUMN_{0:D2}' -f $i) 'Integer' 'AsInteger' 'false' 'false' '') }
  $n = $cols.Count + 15 + 71
  $out = foreach ($l in [IO.File]::ReadAllLines($bk)) {
    if ($l -match '^#end DL_FIELDS_INFO 0$') { $rows; "#end DL_FIELDS_INFO $n" }
    elseif ($l -match '^#end DL_META (\d+)$') { '[DL_META schema_read_at_utc]', 'META_VALUE=2026-12-06T00:00:00Z', '', "#end DL_META $([int]$Matches[1] + 1)" }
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
  $srv = Join-Path $work 'srv'
  $cli = Join-Path $work 'cli'
  $td = Join-Path $work 'tests'
  foreach ($d in $o, $srv, $cli, $td) { [IO.Directory]::CreateDirectory($d) | Out-Null }
  $r = Run @('repo', 'gen-orm', '--repo', $rp, '--code-dir', $o, '--table', 'BINALL,EN,DT,NOCOL,NUL,TKEY,WIDE', '--apply', '--no-backup')
  if (($r.Code -ne 0) -or -not (Test-Path (Join-Path $o 'uNUL.PAS'))) { throw "gen-orm failed: $($r.Out)" }
  $r = Run @('repo', 'gen-dataservice', '--repo', $rp, '--server-dir', $srv, '--client-dir', $cli, '--code-dir', $o, '--table', 'EN,NUL', '--save-form', 'current', '--apply', '--no-backup')
  if (($r.Code -ne 0) -or -not (Test-Path (Join-Path $srv 'uNUL_SERVER.PAS'))) { throw "gen-dataservice failed: $($r.Out)" }

  $r = Run @('repo', 'gen-orm-tests', '--repo', $rp, '--tests-dir', $td, '--table', 'BINALL,EN,DT,NOCOL,NUL,TKEY,WIDE', '--apply', '--no-backup')
  $objUnits = @('BINALL', 'EN', 'DT', 'NOCOL', 'NUL', 'TKEY', 'WIDE') | ForEach-Object { "Test.BinRoundTrip.$_.pas" }
  $srvUnits = @('BINALL', 'EN', 'DT', 'NUL', 'WIDE') | ForEach-Object { "Test.ServerLoad.$_.pas" }
  Check 'T1a the object unit of every table and the SERVER unit of every keyed table are written' (($r.Code -eq 0) -and
    (@($objUnits + $srvUnits | Where-Object { Test-Path -LiteralPath (Join-Path $td $_) }).Count -eq 12) -and
    ($r.Out -match 'repo gen-orm-tests: 12 new, 0 changed, 0 unchanged, 2 skipped; 12 written')) $r.Out
  Check 'T1b NOCOL and TKEY: no SERVER unit, the line says why' (($r.Out -match '(?m)^skipped .*Test\.ServerLoad\.NOCOL\.pas: no SERVER Load test: the table has no key column') -and
    ($r.Out -match '(?m)^skipped .*Test\.ServerLoad\.TKEY\.pas: no SERVER Load test: key column STAMP is not an integer or a string \(VAR_TYPE TDateTime\)') -and
    -not (Test-Path -LiteralPath (Join-Path $td 'Test.ServerLoad.TKEY.pas'))) $r.Out

  $tn = ReadText (Join-Path $td 'Test.BinRoundTrip.NUL.pas')
  $intf = [regex]::Match($tn, '(?s)\binterface\b(.*?)\bimplementation\b').Groups[1].Value
  $six = @('MStreamsRoundTrip', 'ComponentRoundTrip', 'AssignCopiesEveryColumn', 'AssignSharesNoObject', 'AssignInterfaceIsDeepCopy', 'InitializeResetsEveryColumn')
  Check 'T2 the object unit exports TOrmFixtureNUL (Fill / FirstDiff) and declares TOrmObjectNULTests with its six tests' (
    ($intf -match 'TOrmFixtureNUL = class') -and ($intf -match '(?m)^    class procedure Fill\(pObj: TmcNUL\); static;\r$') -and
    ($intf -match '(?m)^    class function FirstDiff\(pA, pB: TmcNUL\): string; static;\r$') -and
    ($intf -match 'TOrmObjectNULTests = class') -and (@($six | Where-Object { $intf -match "(?m)^    procedure $_;\r$" }).Count -eq 6) -and
    ($tn -match 'TDUnitX\.RegisterTestFixture\(TOrmObjectNULTests\);') -and
    ((ReadText (Join-Path $td 'Test.BinRoundTrip.NOCOL.pas')) -notmatch 'TOrmFixture') -and
    ([regex]::Match((ReadText (Join-Path $td 'Test.BinRoundTrip.TKEY.pas')), '(?s)\binterface\b(.*?)\bimplementation\b').Groups[1].Value -notmatch 'TOrmFixture')) $intf
  $sn = ReadText (Join-Path $td 'Test.ServerLoad.NUL.pas')
  Check 'T3 the SERVER unit of NUL: constant SQL, key :P0, the nullable non-key columns set NULL and read back, never QTY (NOT NULL)' (
    $sn.Contains("SQL_DELETE = 'DELETE FROM NUL WHERE ID = :P0';") -and
    $sn.Contains("SQL_SET_NULL = 'UPDATE NUL SET NAME = NULL, SEEN = NULL, STATUS = NULL WHERE ID = :P0';") -and
    $sn.Contains("SQL_NULLS = 'SELECT NAME IS NULL, SEEN IS NULL, STATUS IS NULL FROM NUL WHERE ID = :P0';") -and
    $sn.Contains("NULL_COLUMNS: TArray<string> = ['NAME', 'SEEN', 'STATUS'];") -and $sn.Contains('ExecSQL(SQL_SET_NULL, [A.ID]);') -and
    ($sn -notmatch 'QTY') -and $sn.Contains("[Category('OrmNull')]") -and ($sn -notmatch "\+ KEY_WHERE|' \+ pColumn") -and
    ((ReadText (Join-Path $td 'Test.ServerLoad.EN.pas')) -match "(?s)NullSurvivesLoadSave")) $sn
  $wn = ReadText (Join-Path $td 'Test.ServerLoad.WIDE.pas')
  $long = @($wn -split "`r`n" | Where-Object { $_.Length -gt 1020 })
  $setLines = @($wn -split "`r`n" | Where-Object { $_ -match "^  SQL_SET_NULL = 'UPDATE WIDE SET COLUMN_01 = NULL, .*' \+$" })
  Check 'T5 WIDE (70 nullable columns): SQL_SET_NULL / SQL_NULLS are wrapped constants of literals (no dl:ok needed), no line over 1020 characters (F2069)' (
    ($long.Count -eq 0) -and ($setLines.Count -eq 1) -and ($wn -match "(?s)SQL_SET_NULL = .*COLUMN_70 = NULL WHERE ID = :P0';\r\n") -and
    ($wn -match "(?m)^  SQL_NULLS = 'SELECT COLUMN_01 IS NULL, .*' \+\r$") -and ($wn -notmatch 'dl:ok') -and ($wn -match "'COLUMN_70'\];")) "long=$($long.Count) set=$($setLines.Count)"
  $bad = @($objUnits + $srvUnits | Where-Object {
      $f = Join-Path $td $_
      if (-not (Test-Path -LiteralPath $f)) { return $false }
      $b = [IO.File]::ReadAllBytes($f)
      (@($b | Where-Object { $_ -gt 127 }).Count -gt 0) -or ([Text.Encoding]::ASCII.GetString($b) -match '(?<!\r)\n')
    })
  Check 'T4 the generated units are 7-bit ASCII with CRLF' ($bad.Count -eq 0) ($bad -join ', ')

  if (-not $SkipCompile) {
    $bin = Join-Path $work 'bin'
    $cl = Compile "$stubs\OrmT11TestsRun.dpr" $bin 'obj' "$stubs;$o;$td"
    Check 'R1a the object test units compile with the stubs and DUnitX' ($cl -match 'BUILD_EXITCODE=0') (Errors $cl)
    $gmsg = @($cl -split "`n" | Where-Object { $_ -match '(?i)Test\.BinRoundTrip\.\w+\.pas\(\d+\).*(Hint|Warning)' })
    Check 'R1b no compiler hint or warning in the test units' (($cl -match 'BUILD_EXITCODE=0') -and ($gmsg.Count -eq 0)) ($gmsg -join ' | ')
    $exe2 = Join-Path $bin 'OrmT11TestsRun.exe'
    if (Test-Path -LiteralPath $exe2) {
      $rr = RunTests $exe2
      Write-Host ($rr.Out -split "`n" | Select-String -Pattern 'passed, |Fail|first column|left this|shares' | Select-Object -First 30 | ForEach-Object { "  $_" } | Out-String)
      # 1.67 ORMFIX: L2C T-12 (c52964953) streams record columns (TBcd AMOUNT, TSQLTimeStamp[Offset]) by hand in regions 16 / 17,
      # so the Component gap now starts at the first bytes column (TBytes BLOB); it was AMOUNT before T-12
      Check 'R2 every object test passes but the Component round trip of BINALL' (($rr.Out -match '(?m)^\d+ passed, 1 failed\r?$') -and
        (FailedWith $rr.Out 'TOrmObjectBINALLTests.ComponentRoundTrip' 'first column that differs: BLOB')) $rr.Out
    } else { Check 'R2 OrmT11TestsRun built' $false $exe2 }

    # the mutants: one column dropped from each of regions 4, 5, 3 and 11 of uNUL
    $u = ReadText (Join-Path $o 'uNUL.PAS')
    $mu = $u
    $mu = [regex]::Replace($mu, "(?m)^(\{\`$REGION 'DB-RAD 4[^\r\n]*\r\n(?:(?!\{\`$ENDREGION)[^\r\n]*\r\n)*?)[^\r\n]*\bfQTY\b[^\r\n]*\r\n", '$1')
    $mu = [regex]::Replace($mu, "(?m)^(\{\`$REGION 'DB-RAD 5[^\r\n]*\r\n(?:(?!\{\`$ENDREGION)[^\r\n]*\r\n)*?)[^\r\n]*\bfSEEN\b[^\r\n]*\r\n", '$1')
    $mu = [regex]::Replace($mu, "(?m)^(\{\`$REGION 'DB-RAD 3[^\r\n]*\r\n(?:(?!\{\`$ENDREGION)[^\r\n]*\r\n)*?)[^\r\n]*\bfNAME\b[^\r\n]*\r\n", '$1')
    $mu = [regex]::Replace($mu, "(?m)^(\{\`$REGION 'DB-RAD 11[^\r\n]*\r\n(?:(?!\{\`$ENDREGION)[^\r\n]*\r\n)*?)[^\r\n]*\bfSTATUS\b[^\r\n]*\r\n", '$1')
    $mo = Join-Path $work 'mutant'
    [IO.Directory]::CreateDirectory($mo) | Out-Null
    WriteText (Join-Path $mo 'uNUL.PAS') $mu
    $mbin = Join-Path $work 'mbin'
    $cl = Compile "$stubs\OrmT11TestsRun.dpr" $mbin 'mutant' "$mo;$stubs;$o;$td"
    $mexe = Join-Path $mbin 'OrmT11TestsRun.exe'
    $nDropped = ([regex]::Matches($u, '\r\n')).Count - ([regex]::Matches($mu, '\r\n')).Count
    if (($nDropped -eq 4) -and ($cl -match 'BUILD_EXITCODE=0') -and (Test-Path -LiteralPath $mexe)) {
      $rr = RunTests $mexe
      Check 'R3a Assign without QTY fails AssignCopiesEveryColumn, naming QTY' (FailedWith $rr.Out 'TOrmObjectNULTests.AssignCopiesEveryColumn' 'did not copy: QTY') $rr.Out
      Check 'R3b the interface Assign without SEEN fails AssignInterfaceIsDeepCopy, naming SEEN' (FailedWith $rr.Out 'TOrmObjectNULTests.AssignInterfaceIsDeepCopy' 'did not copy: SEEN') ''
      Check 'R3c Initialize without NAME fails InitializeResetsEveryColumn, naming NAME' (FailedWith $rr.Out 'TOrmObjectNULTests.InitializeResetsEveryColumn' 'new object: NAME') ''
      Check 'R3d a Reader without STATUS fails MStreamsRoundTrip, naming STATUS' (FailedWith $rr.Out 'TOrmObjectNULTests.MStreamsRoundTrip' 'differs: STATUS') ''
    } else { Check 'R3 the mutant was built (4 lines dropped)' $false "dropped=$nDropped $(Errors $cl)" }

    # SERVER: a private embedded Firebird, the DDL of EN and NUL, the database created by uOrmTestDb
    $emb = New-FirebirdEmbed (Join-Path $work 'fb')
    $sbin = Join-Path $work 'sbin'
    $cl = Compile "$stubs\OrmServerTestsRun.dpr" $sbin 'srv' "$stubs;$o;$srv;$td"
    Check 'S1 the SERVER test units compile with the generated _SERVER units, the stubs and uOrmTestDb' ($cl -match 'BUILD_EXITCODE=0') (Errors $cl)
    $sexe = Join-Path $sbin 'OrmServerTestsRun.exe'
    if (-not $emb) { Check 'S2 a Firebird 4 to embed is installed' $false '' }
    elseif (Test-Path -LiteralPath $sexe) {
      $ddl = Join-Path $work 'orm.ddl'
      [IO.File]::WriteAllLines($ddl, @('CREATE TABLE EN (ID INTEGER NOT NULL PRIMARY KEY, STATUS SMALLINT)',
        'CREATE TABLE NUL (ID INTEGER NOT NULL PRIMARY KEY, NAME VARCHAR(60), QTY INTEGER NOT NULL, SEEN TIMESTAMP, STATUS SMALLINT)'))
      $env:DL_ORMTEST_FBLIB = Join-Path $emb 'fbclient.dll'
      $env:DL_ORMTEST_FDB = Join-Path $work 'orm.fdb'
      $env:DL_ORMTEST_DDL = $ddl
      try { $rr = RunTests $sexe } finally { $env:DL_ORMTEST_FBLIB = $null; $env:DL_ORMTEST_FDB = $null; $env:DL_ORMTEST_DDL = $null }
      Write-Host ($rr.Out -split "`n" | Select-String -Pattern 'passed, |Fail|NULL column|returned|changed column|LOG' | Select-Object -First 20 | ForEach-Object { "  $_" } | Out-String)
      Check 'S2a the miss tests pass; NullSurvivesLoadSave fails for NUL naming NAME and for EN naming STATUS (H6: category OrmNull)' (
        ($rr.Out -match '(?m)^22 passed, 2 failed\r?$') -and (FailedWith $rr.Out 'TServerLoadNULTests.NullSurvivesLoadSave' 'NULL column NAME') -and
        (FailedWith $rr.Out 'TServerLoadENTests.NullSurvivesLoadSave' 'NULL column STATUS')) $rr.Out
      # S3: a Load that reads the (empty) row on a miss as well
      $base = ReadText (Join-Path $srv 'uMicServerDataService.PAS')
      $mb = $base.Replace("      Result:= not FQryLoad.IsEmpty;`r`n      if Result then`r`n        ReadRow(pObj);", "      Result:= not FQryLoad.IsEmpty;`r`n      ReadRow(pObj);")
      $ms = Join-Path $work 'srvmutant'
      [IO.Directory]::CreateDirectory($ms) | Out-Null
      WriteText (Join-Path $ms 'uMicServerDataService.PAS') $mb
      $msbin = Join-Path $work 'msbin'
      $cl = Compile "$stubs\OrmServerTestsRun.dpr" $msbin 'srvmutant' "$ms;$stubs;$o;$srv;$td"
      $msexe = Join-Path $msbin 'OrmServerTestsRun.exe'
      if (($mb -ne $base) -and ($cl -match 'BUILD_EXITCODE=0') -and (Test-Path -LiteralPath $msexe)) {
        $env:DL_ORMTEST_FBLIB = Join-Path $emb 'fbclient.dll'
        $env:DL_ORMTEST_FDB = Join-Path $work 'orm.fdb'
        $env:DL_ORMTEST_DDL = $ddl
        try { $rr = RunTests $msexe } finally { $env:DL_ORMTEST_FBLIB = $null; $env:DL_ORMTEST_FDB = $null; $env:DL_ORMTEST_DDL = $null }
        Check 'S3 a Load that reads a row on a miss fails LoadMissLeavesObjectUnchanged' ((FailedWith $rr.Out 'TServerLoadNULTests.LoadMissLeavesObjectUnchanged' 'changed column') -and
          (FailedWith $rr.Out 'TServerLoadENTests.LoadMissLeavesObjectUnchanged' 'changed column')) $rr.Out
      } else { Check 'S3 the Load mutant was built' $false "changed=$($mb -ne $base) $(Errors $cl)" }
      # S4 (the NULL test can pass): a uNUL_SERVER whose WriteParams binds NULL for an empty NAME / SEEN / STATUS
      $su = ReadText (Join-Path $srv 'uNUL_SERVER.PAS')
      $sg = $su.Replace('FQrySave.Params[1].Value:= pObj.NAME ;', "if pObj.NAME = '' then FQrySave.Params[1].Clear else FQrySave.Params[1].Value:= pObj.NAME ;").
        Replace('FQrySave.Params[3].Value:= pObj.SEEN ;', 'if pObj.SEEN = 0 then FQrySave.Params[3].Clear else FQrySave.Params[3].Value:= pObj.SEEN ;').
        Replace('Set1Byte(FQrySave.Params[4], pObj.STATUS.ToByte);', 'if pObj.STATUS.ToByte = 0 then FQrySave.Params[4].Clear else Set1Byte(FQrySave.Params[4], pObj.STATUS.ToByte);')
      $ng = Join-Path $work 'srvnull'
      [IO.Directory]::CreateDirectory($ng) | Out-Null
      WriteText (Join-Path $ng 'uNUL_SERVER.PAS') $sg
      $ngbin = Join-Path $work 'ngbin'
      $cl = Compile "$stubs\OrmServerTestsRun.dpr" $ngbin 'srvnull' "$ng;$stubs;$o;$srv;$td"
      $ngexe = Join-Path $ngbin 'OrmServerTestsRun.exe'
      $nRepl = ([regex]::Matches($sg, '\.Clear else ')).Count
      if (($nRepl -eq 3) -and ($cl -match 'BUILD_EXITCODE=0') -and (Test-Path -LiteralPath $ngexe)) {
        $env:DL_ORMTEST_FBLIB = Join-Path $emb 'fbclient.dll'
        $env:DL_ORMTEST_FDB = Join-Path $work 'orm.fdb'
        $env:DL_ORMTEST_DDL = $ddl
        try { $rr = RunTests $ngexe } finally { $env:DL_ORMTEST_FBLIB = $null; $env:DL_ORMTEST_FDB = $null; $env:DL_ORMTEST_DDL = $null }
        Check 'S4 a Save that binds NULL for an empty column passes NullSurvivesLoadSave of NUL (EN still fails)' (($rr.Out -match '(?m)^23 passed, 1 failed\r?$') -and
          (FailedWith $rr.Out 'TServerLoadENTests.NullSurvivesLoadSave' 'NULL column STATUS') -and -not (FailedWith $rr.Out 'TServerLoadNULTests.NullSurvivesLoadSave' 'NULL column')) $rr.Out
      } else { Check 'S4 the NULL-binding mutant was built' $false "replaced=$nRepl $(Errors $cl)" }    } else { Check 'S2 OrmServerTestsRun built' $false $sexe }
  }
}
catch { Check 'no exception' $false $_.Exception.Message }
finally { if ($env:ORM167_KEEP) { Write-Host "kept $work" } else { try { [IO.Directory]::Delete($work, $true) } catch { } } }
Write-Host ("v167 ORM167 T11: {0} PASS, {1} FAIL" -f $script:pass, $script:fail)
if ($script:fail -gt 0) { exit 1 } else { exit 0 }
