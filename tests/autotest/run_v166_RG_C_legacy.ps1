#Requires -Version 7.3
<#
  run_v166_RG_C_legacy.ps1 -- lane v166 RG-C: the legacy-database cases the ORM3 rehearsal of repo regen-build found
  (internal verb; REHEARSAL-LOG of lane RG-C), on a PRIVATE embedded Firebird 4 (lib\FirebirdEmbed.ps1; no server):
    U  legacy external functions (DECLARE EXTERNAL FUNCTION: FREE_IT, NULL, BY DESCRIPTOR, BY VALUE, RETURNS PARAMETER n,
       CSTRING ... CHARACTER SET NONE, BLOB) are declared again in the new file: build 0, verify 0, and the
       RDB$FUNCTION_ARGUMENTS shape of the target equals the source's (counted with isql, not by drag-lint);
    E  a zero-length NOT NULL BLOB (sub_type 0 and TEXT) stays zero-length in the new file instead of becoming NULL;
    D  RG-DIALECT: a SQL dialect 1 database is refused with a plain reason by seed-fb, regen-plan and regen-build
       (no FireDAC set_bind message), and regen-build creates nothing;
    P  the pure unit tests (tests\fieldrepo\regen\proc\RegenProcTests.dpr section C: UDF declaration text, orphaned
       grants left out, USAGE on a domain left out) -- neither row can be made on Firebird 4, so those cases are pure only.
  POSITIVE CONTROLS: the isql comparison must report a difference on a copy of the source with the empty BLOB set to
  NULL (the checker can fail), the fixture must hold the empty BLOB and the UDFs it claims (no vacuous pass), and the
  dialect 3 twin of the D fixture must NOT be refused.
  A MISSING toolchain, engine or test exe is a FAIL; the only allowed SKIP is the whole live part on a machine without
  Firebird 4.

  Parameters:
    -Repo       repo root (default: two levels above this script)
    -Exe        the drag-lint.exe to test (default: <Repo>\src\cli\Win64\Debug\drag-lint.exe)
    -SkipBuild  run the RegenProcTests exe already on disk
    -ViaModules (1.67 PIPEMOD-FB) every regen-build runs with --via-modules (modules\dl-data-firebird.exe beside -Exe);
                VM1 then checks that the U build went through the modules
#>
[CmdletBinding()]
param([string]$Repo = '',
      [string]$Exe = '',
      [switch]$SkipBuild,
      [switch]$ViaModules)
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
if (-not $Exe) { $Exe = Join-Path $Repo 'src\cli\Win64\Debug\drag-lint.exe' }
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib\FirebirdEmbed.ps1')
Write-Host ('== v166 RG-C legacy database cases of repo regen-build' + $(if ($ViaModules) { ' --via-modules' } else { '' }) + ' ==') -ForegroundColor Cyan
$script:pass = 0
$script:fail = 0
function Check([string]$name, [bool]$ok, [string]$detail = '') {
  if ($ok) { $script:pass++; Write-Host "PASS $name" }
  else { $script:fail++; Write-Host ("FAIL $name" + $(if ($detail) { " -- $detail" } else { '' })) -ForegroundColor Red }
}
$work = Join-Path ([IO.Path]::GetTempPath()) ('drag-lint-v166-rgc-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
$saved = @($env:FIREBIRD, $env:DL_TEST_FB_EMBED, $env:PATH)
try {
  # ---- P: the pure unit tests (section C of RegenProcTests)
  $bat = Join-Path $Repo 'build\_build_fieldrepo_regenproc_tests_local.bat'
  $bin = Join-Path $Repo 'tests\fieldrepo\regen\proc\RegenProcTests.exe'
  if (-not $SkipBuild) {
    if (-not (Test-Path -LiteralPath $bat)) { Write-Host "V166 RG-C: FAIL -- build script missing: $bat" -ForegroundColor Red; exit 1 }
    $blog = Join-Path $work 'build.log'
    Start-Process -FilePath cmd.exe -ArgumentList (('/c ' + [char]34 + [char]34 + $bat + [char]34 + ' > ' + [char]34 + $blog + [char]34 + ' 2>&1' + [char]34)) -Wait -NoNewWindow
    $bl = Get-Content -LiteralPath $blog -Raw
    if (($bl -notmatch 'BUILD_EXITCODE=0') -or ($bl -match '\[dcc\w*\] Error|: error |Fatal: ')) {
      $bl -split "`n" | Where-Object { $_ -match 'Error|Fatal|BUILD_EXITCODE' } | Select-Object -First 20 | ForEach-Object { Write-Host "  $_" }
      Write-Host 'V166 RG-C: FAIL -- RegenProcTests did not build' -ForegroundColor Red
      exit 1
    }
  }
  if (-not (Test-Path -LiteralPath $bin)) { Write-Host "V166 RG-C: FAIL -- test exe not found: $bin" -ForegroundColor Red; exit 1 }
  if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "V166 RG-C: FAIL -- drag-lint.exe not found: $Exe" -ForegroundColor Red; exit 1 }
  $embed = New-FirebirdEmbed (Join-Path $work 'fb')
  if ($embed) { $env:DL_TEST_FB_EMBED = $embed; $env:FIREBIRD = $embed; $env:PATH = $embed + ';' + $env:PATH }
  $plog = Join-Path $work 'proc.log'
  & { $ErrorActionPreference = 'Continue'; & $bin *> $plog }
  $ptext = Get-Content -LiteralPath $plog -Raw
  foreach ($c in 'C1', 'C2', 'C3', 'C4', 'C5', 'C6', 'C7', 'C8', 'C9') {
    Check "P RegenProcTests $c" ($ptext -match "(?m)^PASS $c ") 'line missing or failed'
  }
  Check 'P RegenProcTests whole run fail=0' ($ptext -match 'SUMMARY pass=\d+ fail=0\b') (($ptext -split "`n" | Where-Object { $_ -match '^FAIL|^SUMMARY' }) -join ' / ')

  if (-not $embed) { Write-Host 'SKIP live part: no Firebird 4 on this machine'; throw 'skip' }
  $isql = Join-Path $embed 'isql.exe'
  function Isql([string]$db, [string]$sql, [switch]$NoDb) {
    $in = Join-Path $work ('isql-' + [guid]::NewGuid().ToString('N') + '.sql')
    [IO.File]::WriteAllText($in, "SET HEADING OFF;`r`n" + $sql + "`r`nQUIT;`r`n", [Text.Encoding]::ASCII)
    $a = if ($NoDb) { @('-q', '-i', $in) } else { @('-user', 'SYSDBA', '-q', '-i', $in, $db) }
    $r = & { $ErrorActionPreference = 'Continue'; & $isql @a 2>&1 }
    return @($r | ForEach-Object { ("$_" -replace '\s+', ' ').Trim() } | Where-Object { $_ -ne '' })
  }
  function Dl([string[]]$a) {
    if ($ViaModules -and ($a.Count -gt 1) -and ($a[1] -eq 'regen-build')) { $a = $a + @('--via-modules') }
    $out = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>&1 }
    return [pscustomobject]@{ Code = $LASTEXITCODE; Text = (($out | ForEach-Object { "$_" }) -join "`n") }
  }
  Push-Location -LiteralPath $work  # no project config resolves here

  # ---- U + E: one dialect 3 fixture with legacy UDFs and empty BLOBs
  $u = Join-Path $work 'u'
  [IO.Directory]::CreateDirectory($u) | Out-Null
  $src = Join-Path $u 'src.fdb'
  $tgt = Join-Path $u 'tgt.fdb'
  $fixture = @"
CREATE DATABASE '$src' USER 'SYSDBA' PASSWORD 'x' PAGE_SIZE 8192 DEFAULT CHARACTER SET UTF8;
DECLARE EXTERNAL FUNCTION SUBSTR CSTRING(255) CHARACTER SET UTF8 NULL, SMALLINT, SMALLINT RETURNS CSTRING(255) CHARACTER SET UTF8 FREE_IT ENTRY_POINT 'IB_UDF_substr' MODULE_NAME 'ib_udf';
DECLARE EXTERNAL FUNCTION SNVL VARCHAR(100) CHARACTER SET UTF8 BY DESCRIPTOR, VARCHAR(100) CHARACTER SET UTF8 BY DESCRIPTOR, VARCHAR(100) CHARACTER SET UTF8 BY DESCRIPTOR RETURNS PARAMETER 3 ENTRY_POINT 'sNvl' MODULE_NAME 'fbudf';
DECLARE EXTERNAL FUNCTION DIV INTEGER, INTEGER RETURNS DOUBLE PRECISION BY VALUE ENTRY_POINT 'IB_UDF_div' MODULE_NAME 'ib_udf';
DECLARE EXTERNAL FUNCTION STRING2BLOB VARCHAR(300) CHARACTER SET UTF8 BY DESCRIPTOR, BLOB RETURNS PARAMETER 2 ENTRY_POINT 'string2blob' MODULE_NAME 'fbudf';
DECLARE EXTERNAL FUNCTION STRLEN CSTRING(32767) CHARACTER SET NONE RETURNS INTEGER BY VALUE ENTRY_POINT 'IB_UDF_strlen' MODULE_NAME 'ib_udf';
DECLARE EXTERNAL FUNCTION I64NULLIF NUMERIC(18,4) BY DESCRIPTOR, NUMERIC(18,4) BY DESCRIPTOR RETURNS NUMERIC(18,4) BY DESCRIPTOR ENTRY_POINT 'iNullIf' MODULE_NAME 'fbudf';
CREATE TABLE T_BLOB (ID INTEGER NOT NULL PRIMARY KEY, B0 BLOB SUB_TYPE 0, BT BLOB SUB_TYPE TEXT, VC VARCHAR(10), CH CHAR(3));
INSERT INTO T_BLOB VALUES (1, '', '', '', '');
INSERT INTO T_BLOB VALUES (2, NULL, NULL, NULL, NULL);
INSERT INTO T_BLOB VALUES (3, 'x', 'y', 'z', 'w');
COMMIT;
"@
  $null = Isql '' $fixture -NoDb
  $udfShape = "SELECT TRIM(F.RDB`$FUNCTION_NAME) || '|' || TRIM(F.RDB`$MODULE_NAME) || '|' || TRIM(F.RDB`$ENTRYPOINT) || '|' || F.RDB`$RETURN_ARGUMENT || '|' || A.RDB`$ARGUMENT_POSITION || '|' || A.RDB`$MECHANISM || '|' || A.RDB`$FIELD_TYPE || '|' || COALESCE(A.RDB`$FIELD_SUB_TYPE, 0) || '|' || A.RDB`$FIELD_LENGTH || '|' || COALESCE(A.RDB`$FIELD_SCALE, 0) || '|' || COALESCE(A.RDB`$CHARACTER_SET_ID, -1) FROM RDB`$FUNCTIONS F JOIN RDB`$FUNCTION_ARGUMENTS A ON A.RDB`$FUNCTION_NAME = F.RDB`$FUNCTION_NAME WHERE COALESCE(F.RDB`$SYSTEM_FLAG, 0) = 0 ORDER BY 1;"
  $blobShape = "SELECT ID || '|' || IIF(B0 IS NULL, 'N', OCTET_LENGTH(B0)) || '|' || IIF(BT IS NULL, 'N', OCTET_LENGTH(BT)) || '|' || IIF(VC IS NULL, 'N', OCTET_LENGTH(VC)) || '|' || IIF(CH IS NULL, 'N', OCTET_LENGTH(CH)) FROM T_BLOB ORDER BY ID;"
  $srcUdf = Isql $src $udfShape
  $srcBlob = Isql $src $blobShape
  Check 'U0 fixture holds 6 legacy UDFs (no vacuous pass)' ((@($srcUdf | ForEach-Object { ($_ -split '\|')[0] } | Sort-Object -Unique)).Count -eq 6) ($srcUdf -join ' ; ')
  Check 'E0 fixture holds a zero-length NOT NULL BLOB (no vacuous pass)' ($srcBlob -contains '1|0|0|0|3') ($srcBlob -join ' ; ')
  $S = "Database=$src;User_Name=SYSDBA;Password=unused"
  $T = "Database=$tgt;User_Name=SYSDBA;Password=unused"
  $repo = Join-Path $u 'u.dlrepo'
  $plan = Join-Path $u 'plan'
  $r = Dl @('repo', 'init', '--repo', $repo)
  $r = Dl @('repo', 'seed-fb', '--connection', $S, '--repo', $repo, '--apply')
  Check 'U1 seed-fb on the UDF fixture' ($r.Code -eq 0) $r.Text
  $r = Dl @('repo', 'regen-plan', '--repo', $repo, '--source', $S, '--output', $plan)
  Check 'U2 regen-plan' ($r.Code -eq 0) $r.Text
  $procSql = if (Test-Path -LiteralPath (Join-Path $plan '70-procedural.sql')) { Get-Content -LiteralPath (Join-Path $plan '70-procedural.sql') -Raw } else { '' }
  Check 'U3 70-procedural.sql declares the legacy UDFs' (([regex]::Matches($procSql, 'DECLARE EXTERNAL FUNCTION')).Count -eq 6) 'expected 6 DECLARE EXTERNAL FUNCTION statements'
  $r = Dl @('repo', 'regen-build', '--plan-dir', $plan, '--source', $S, '--target', $T, '--apply')
  Check 'U4 regen-build --apply exit 0 (built and verified)' ($r.Code -eq 0) (($r.Text -split "`n" | Where-Object { $_ -match 'FAILED|MISS|differs|refused' } | Select-Object -First 8) -join ' / ')
  if ($ViaModules) {
    $jt = Get-Content -LiteralPath (Join-Path $plan 'journal.txt') -Raw
    Check 'VM1 the U build went through dl-data-firebird (journal MODULE role=sink / role=source, BATCH lines)' ($jt.Contains(' MODULE role=sink kind=firebird ') -and $jt.Contains(' MODULE role=source kind=firebird ') -and $jt.Contains(' BATCH table='))
  }
  $tgtUdf = if (Test-Path -LiteralPath $tgt) { Isql $tgt $udfShape } else { @() }
  Check 'U5 target RDB$FUNCTION_ARGUMENTS shape equals the source (isql)' ((($srcUdf -join "`n") -eq ($tgtUdf -join "`n")) -and ($srcUdf.Count -gt 0)) ("source $($srcUdf.Count) rows, target $($tgtUdf.Count) rows")
  $tgtBlob = if (Test-Path -LiteralPath $tgt) { Isql $tgt $blobShape } else { @() }
  Check 'E1 zero-length BLOB / string values stay zero-length, NULL stays NULL (isql)' ((($srcBlob -join ';') -eq ($tgtBlob -join ';')) -and ($srcBlob.Count -eq 3)) ("source " + ($srcBlob -join ';') + " target " + ($tgtBlob -join ';'))
  $r = Dl @('repo', 'regen-verify', '--plan-dir', $plan, '--source', $S, '--target', $T)
  Check 'U6 regen-verify on its own: exit 0' ($r.Code -eq 0) (($r.Text -split "`n" | Select-Object -Last 4) -join ' / ')
  # positive control: the same comparison must SEE a NULL-ed empty BLOB
  $pc = Join-Path $u 'pc.fdb'
  Copy-Item -LiteralPath $src -Destination $pc
  $null = Isql $pc 'UPDATE T_BLOB SET B0 = NULL WHERE ID = 1; COMMIT;'
  $pcBlob = Isql $pc $blobShape
  Check 'E2 POSITIVE CONTROL: the comparison reports a NULL-ed empty BLOB as different' (($srcBlob -join ';') -ne ($pcBlob -join ';')) ($pcBlob -join ';')
  # (a file hash cannot show it: every Firebird attachment rewrites the header page of the file it opens)
  Check 'U7 the source content is unchanged (UDF and BLOB shapes before = after)' (((Isql $src $udfShape) -join ';') -eq ($srcUdf -join ';') -and ((Isql $src $blobShape) -join ';') -eq ($srcBlob -join ';'))

  # ---- D: RG-DIALECT -- a SQL dialect 1 database is refused with a plain reason
  $d = Join-Path $work 'd'
  [IO.Directory]::CreateDirectory($d) | Out-Null
  $d1 = Join-Path $d 'dialect1.fdb'
  $d3 = Join-Path $d 'dialect3.fdb'
  foreach ($pair in @(@($d1, 1), @($d3, 3))) {
    $null = Isql '' ("SET SQL DIALECT $($pair[1]);`r`nCREATE DATABASE '$($pair[0])' USER 'SYSDBA' PASSWORD 'x' DEFAULT CHARACTER SET NONE;`r`nCREATE TABLE T1 (ID INTEGER NOT NULL PRIMARY KEY, N NUMERIC(9,2));`r`nINSERT INTO T1 VALUES (1, 1.25);`r`nCOMMIT;") -NoDb
  }
  $dialectText = 'is a SQL dialect 1 database'
  $r = Dl @('repo', 'init', '--repo', (Join-Path $d 'd1.dlrepo'))
  $r = Dl @('repo', 'seed-fb', '--connection', "Database=$d1;User_Name=SYSDBA;Password=unused", '--repo', (Join-Path $d 'd1.dlrepo'), '--apply')
  Check 'D1 seed-fb refuses a dialect 1 database with the plain reason' (($r.Code -ne 0) -and $r.Text.Contains($dialectText) -and -not $r.Text.Contains('set_bind')) (($r.Text -split "`n" | Select-Object -First 3) -join ' / ')
  $r = Dl @('repo', 'regen-plan', '--repo', $repo, '--source', "Database=$d1;User_Name=SYSDBA;Password=unused", '--output', (Join-Path $d 'plan1'))
  Check 'D2 regen-plan refuses a dialect 1 source with the plain reason' (($r.Code -eq 2) -and $r.Text.Contains($dialectText)) (($r.Text -split "`n" | Select-Object -First 3) -join ' / ')
  $r = Dl @('repo', 'init', '--repo', (Join-Path $d 'd3.dlrepo'))
  $r = Dl @('repo', 'seed-fb', '--connection', "Database=$d3;User_Name=SYSDBA;Password=unused", '--repo', (Join-Path $d 'd3.dlrepo'), '--apply')
  Check 'D3 POSITIVE CONTROL: the dialect 3 twin is NOT refused' (($r.Code -eq 0) -and -not $r.Text.Contains($dialectText)) (($r.Text -split "`n" | Select-Object -First 3) -join ' / ')
  # regen-build: the plan of U, its source file swapped for the dialect 1 database (same path, so the plan matches)
  $swapDir = Join-Path $work 'swap'
  [IO.Directory]::CreateDirectory($swapDir) | Out-Null
  Copy-Item -LiteralPath $plan -Destination (Join-Path $swapDir 'plan') -Recurse
  $journal = Join-Path $swapDir 'plan\journal.txt'
  if (Test-Path -LiteralPath $journal) { [IO.File]::Delete($journal) }
  Copy-Item -LiteralPath $src -Destination (Join-Path $u 'src-kept.fdb')
  Copy-Item -LiteralPath $d1 -Destination $src -Force
  $tgt2 = Join-Path $swapDir 'tgt2.fdb'
  $r = Dl @('repo', 'regen-build', '--plan-dir', (Join-Path $swapDir 'plan'), '--source', $S, '--target', "Database=$tgt2;User_Name=SYSDBA;Password=unused", '--apply')
  Check 'D4 regen-build refuses a dialect 1 source with the plain reason (exit 2)' (($r.Code -eq 2) -and $r.Text.Contains($dialectText)) (($r.Text -split "`n" | Select-Object -First 3) -join ' / ')
  Check 'D5 regen-build created no target for the dialect 1 source' (-not (Test-Path -LiteralPath $tgt2))
  Pop-Location
} catch {
  if ("$_" -ne 'skip') { Write-Host "V166 RG-C: FAIL -- $_" -ForegroundColor Red; exit 1 }
} finally {
  $env:FIREBIRD = $saved[0]
  $env:DL_TEST_FB_EMBED = $saved[1]
  $env:PATH = $saved[2]
  try { [IO.Directory]::Delete($work, $true) } catch { Write-Host "note: scratch folder kept: $work" }
}
Write-Host "SUMMARY pass=$($script:pass) fail=$($script:fail)"
if ($script:fail -gt 0) { Write-Host 'V166 RG-C: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'V166 RG-C: PASS' -ForegroundColor Green
exit 0
