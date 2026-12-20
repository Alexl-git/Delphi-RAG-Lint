<#
  run_v163_RG_FIB_consumer.ps1 -- PLAN-163 N1 (lane RG-FIB): the FIB$ registry tables in the field repository.
    A. builds (dcc64) and runs tests\fieldrepo\v163\rg-fib\FibTests.dpr: import-fb fills FIB_VERSION from FIB$VERSION
       (schema 8; ignored below 8 and for DL_ENUMVALUES), the text backup keeps it, the consumer generator
       (DRagLint.FieldRepo.FibConsumer) for const and dfm;
    B. text backup round trip: fib8.dlrepo.txt (a schema-8 text, FIB_VERSION set on three rows) restores into a missing file
       (1.67: that creates the current schema 12) and backs up to the same bytes bar the schema number (#DLREPO 12,
       META_VALUE=12) and the empty DL_DATASET_HOMES, DL_FIELD_PROVENANCE and DL_GRID_VIEW_EVENTS trailers;
    C. `repo gen-fib-consumer` for the four tables x --mode const|dfm: two runs give identical bytes, `repo check-const`
       says current, FibConsumerProbe.dpr compiles against the eight units (dcc32 AND dcc64), runs, and prints
       exactly probe-expected.txt (every row found by its own key, a missing key not found, FIB_VERSION values);
    D. the CLI refusals: no --table, DL_META, unknown table, bad --mode, bad --unit, no --output, missing folder,
       dfm --unit other than the file name = exit 2 and no file; a missing repository = exit 1;
    E. live import through a PRIVATE embedded Firebird 4 (lib\FirebirdEmbed.ps1; scratch database built from
       fib-import.sql): `repo import-fb` puts FIB_VERSION=4 / 6 / 9 into the repository, NULL stays absent.
       No Firebird 4 installed -> E is SKIP (printed), everything else still runs.

  A MISSING Delphi toolchain or engine exe is a FAIL here, never a skip.
  Parameters:
    -Repo  repo root (default: two levels above this script)
    -Exe   drag-lint.exe that has gen-fib-consumer (default: <Repo>\src\cli\Win64\Debug\drag-lint.exe)
#>
[CmdletBinding()]
param([string]$Repo = '',
      [string]$Exe = '')
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
if (-not $Exe) { $Exe = Join-Path $Repo 'src\cli\Win64\Debug\drag-lint.exe' }
$ErrorActionPreference = 'Stop'
Write-Host '== v163 RG-FIB: FIB$ tables in the repository, generated consumers ==' -ForegroundColor Cyan
$script:fail = 0
function Check([string]$name, [bool]$ok, [string]$detail = '') {
  if ($ok) { Write-Host "  PASS $name" } else { $script:fail++; Write-Host "  FAIL $name $detail" -ForegroundColor Red }
}
function Run([string[]]$a) {
  $o = & { $ErrorActionPreference = 'Continue'; & $script:Bin @a 2>&1 | ForEach-Object { "$_" } }
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = (($o | ForEach-Object { "$_" }) -join "`n") }
}
function Invoke-Bat([string]$bat, [string]$log) {
  Start-Process -FilePath cmd.exe -ArgumentList (('/c ' + [char]34 + [char]34 + $bat + [char]34 + ' > ' + [char]34 + $log + [char]34 + ' 2>&1' + [char]34)) -Wait -NoNewWindow
  $t = Get-Content -LiteralPath $log -Raw
  return ($t -match 'BUILD_EXITCODE=0') -and ($t -notmatch '\[dcc\w*\] Error|: error | Error: | Fatal: ')
}
$rsvars = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat'
$src = Join-Path $Repo 'tests\fieldrepo\v163\rg-fib'
$sql = Join-Path $Repo 'src\sql'
$work = Join-Path ([IO.Path]::GetTempPath()) ('dl-v163-rgfib-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
$savedFb = $env:FIREBIRD
# 1.69 INBOX3 (INBOX-test-temp-dl-folder-leak): every child (FibTests.exe writes dl-rgfib-<pid>) gets TEMP inside
# $work, and $work goes in the finally below -- a killed child leaves nothing in the real TEMP.
$savedTemp = $env:TEMP; $savedTmp = $env:TMP
[IO.Directory]::CreateDirectory((Join-Path $work 'tmp')) | Out-Null
$env:TEMP = Join-Path $work 'tmp'; $env:TMP = $env:TEMP
$script:Bin = $Exe
try {
  if (-not (Test-Path -LiteralPath $rsvars)) { Write-Host 'RG-FIB: FAIL -- rsvars.bat not found (no Delphi toolchain)' -ForegroundColor Red; exit 1 }
  if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "RG-FIB: FAIL -- engine exe not found: $Exe" -ForegroundColor Red; exit 1 }

  # ---- A: unit tests ----
  $tdir = Join-Path $work 'tests'
  [IO.Directory]::CreateDirectory("$tdir\dcu") | Out-Null
  Copy-Item -LiteralPath (Join-Path $src 'FibTests.dpr') -Destination $tdir
  $bat = Join-Path $work 'bt.bat'
  [IO.File]::WriteAllText($bat, "@echo off`r`ncall `"$rsvars`"`r`ncd /D `"$tdir`"`r`ndcc64 -B -NUdcu -E. -U`"$sql`" -NSSystem;Winapi;System.Win;Data;FireDAC FibTests.dpr`r`necho BUILD_EXITCODE=%errorlevel%`r`n")
  $built = Invoke-Bat $bat (Join-Path $work 'bt.log')
  Check 'A0 FibTests.dpr builds' $built "(log: $work\bt.log)"
  if ($built) {
    $log = Join-Path $work 'tests.log'
    & { $ErrorActionPreference = 'Continue'; & "$tdir\FibTests.exe" *> $log }
    $code = $LASTEXITCODE
    $sum = Select-String -LiteralPath $log -Pattern '^SUMMARY ' | Select-Object -Last 1
    Select-String -LiteralPath $log -Pattern '^FAIL' | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red }
    Check 'A1 unit tests: SUMMARY present, fail=0, exit 0' (($null -ne $sum) -and ($code -eq 0) -and ($sum.Line -match 'fail=0\b')) "$($sum.Line)"
    if ($sum) { Write-Host "  $($sum.Line)" }
  }

  # ---- B: text backup round trip ----
  $fx = Join-Path $src 'fib8.dlrepo.txt'
  $rf = Join-Path $work 'r8.dlrepo'
  $r = Run @('repo', 'restore', '--repo', $rf, '--in', $fx)
  Check 'B1 restore of the schema-8 fixture' ($r.Code -eq 0) $r.Out
  $bk = Join-Path $work 'r8.txt'
  $r = Run @('repo', 'backup', '--repo', $rf, '--output', $bk)
  $expect = [IO.File]::ReadAllText($fx).Replace('#DLREPO 8', '#DLREPO 12').Replace('META_VALUE=8', 'META_VALUE=12') + "#end DL_DATASET_HOMES 0`r`n#end DL_FIELD_PROVENANCE 0`r`n#end DL_GRID_VIEW_EVENTS 0`r`n#end DL_DATASET_ORIGINS 0`r`n"
  $same = (Test-Path -LiteralPath $bk) -and ([IO.File]::ReadAllText($bk) -ceq $expect)
  Check 'B2 backup gives the fixture back byte for byte bar #DLREPO 12, META_VALUE=12 and the empty DL_DATASET_HOMES, DL_FIELD_PROVENANCE and DL_GRID_VIEW_EVENTS trailers (FIB_VERSION kept)' (($r.Code -eq 0) -and $same -and [IO.File]::ReadAllText($fx).StartsWith('#DLREPO 8')) $r.Out
  Check 'B3 positive control: the fixture carries three FIB_VERSION lines' (@(Select-String -LiteralPath $fx -Pattern '^FIB_VERSION=').Count -eq 3)

  # ---- C: generated consumers, compiled and run ----
  $gen = Join-Path $work 'gen'
  $gen2 = Join-Path $work 'gen2'
  [IO.Directory]::CreateDirectory($gen) | Out-Null
  [IO.Directory]::CreateDirectory($gen2) | Out-Null
  $tables = @(@{ t = 'DL_FIELDS_INFO'; u = 'uFibFieldsInfo' }, @{ t = 'FIB$DATASETS_INFO'; u = 'uFibDatasetsInfo' },
              @{ t = 'DL_ENUMVALUES'; u = 'uFibEnumvalues' }, @{ t = 'dl_error_messages'; u = 'uFibErrorMessages' })
  $files = @()
  $genOk = $true
  foreach ($tb in $tables) {
    foreach ($m in @(@{ mode = 'const'; suf = '' }, @{ mode = 'dfm'; suf = 'Dm' })) {
      $unit = $tb.u + $m.suf
      foreach ($dir in @($gen, $gen2)) {
        $r = Run @('repo', 'gen-fib-consumer', '--repo', $rf, '--table', $tb.t, '--mode', $m.mode, '--output', (Join-Path $dir "$unit.pas"))
        if ($r.Code -ne 0) { $genOk = $false; Write-Host "  $($r.Out)" -ForegroundColor Red }
      }
      $files += "$unit.pas"
      if ($m.mode -eq 'dfm') { $files += "$unit.dfm" }
    }
  }
  Check 'C1 gen-fib-consumer writes 8 units + 4 forms (exit 0 each)' ($genOk -and (@($files | Where-Object { Test-Path -LiteralPath (Join-Path $gen $_) }).Count -eq 12))
  $same = $true
  foreach ($f in $files) {
    $a = Join-Path $gen $f; $b = Join-Path $gen2 $f
    if (-not ((Test-Path $a) -and (Test-Path $b) -and [System.Linq.Enumerable]::SequenceEqual([IO.File]::ReadAllBytes($a), [IO.File]::ReadAllBytes($b)))) { $same = $false }
  }
  Check 'C2 two runs give identical bytes (12 files)' $same
  $ascii = $true
  foreach ($f in $files) {
    $by = [IO.File]::ReadAllBytes((Join-Path $gen $f))
    for ($i = 0; $i -lt $by.Length; $i++) {
      if (($by[$i] -gt 126) -or (($by[$i] -eq 10) -and (($i -eq 0) -or ($by[$i - 1] -ne 13)))) { $ascii = $false; break }
    }
  }
  Check 'C3 every file is 7-bit ASCII with CRLF' $ascii
  $cur = $true
  foreach ($f in ($files | Where-Object { $_ -like '*.pas' })) {
    $r = Run @('repo', 'check-const', '--repo', $rf, '--unit-file', (Join-Path $gen $f))
    if ($r.Code -ne 0) { $cur = $false; Write-Host "  $f -> $($r.Out)" -ForegroundColor Red }
  }
  Check 'C4 repo check-const: every consumer is current' $cur
  $want = [IO.File]::ReadAllLines((Join-Path $src 'probe-expected.txt'))
  foreach ($dcc in @('dcc32', 'dcc64')) {
    $pdir = Join-Path $work "probe_$dcc"
    [IO.Directory]::CreateDirectory("$pdir\dcu") | Out-Null
    Copy-Item -LiteralPath (Join-Path $src 'FibConsumerProbe.dpr') -Destination $pdir
    $cb = Join-Path $work "c_$dcc.bat"
    [IO.File]::WriteAllText($cb, "@echo off`r`ncall `"$rsvars`"`r`ncd /D `"$pdir`"`r`n$dcc -B -NUdcu -E. -U`"$gen`" -R`"$gen`" -NSSystem;Winapi;System.Win;Data;FireDAC FibConsumerProbe.dpr`r`necho BUILD_EXITCODE=%errorlevel%`r`n")
    $clog = Join-Path $work "compile_$dcc.log"
    $ok = (Invoke-Bat $cb $clog) -and (Test-Path -LiteralPath (Join-Path $pdir 'FibConsumerProbe.exe'))
    Check "C5 $dcc`: the probe compiles against the 8 generated units" $ok "(log: $clog)"
    if ($ok) {
      $got = @(& { $ErrorActionPreference = 'Continue'; & (Join-Path $pdir 'FibConsumerProbe.exe') 2>&1 | ForEach-Object { "$_" } })
      Check "C6 $dcc`: the probe exits 0 (every self-check ok)" ($LASTEXITCODE -eq 0) ($got -join ' | ')
      $eq = ($want.Count -eq $got.Count) -and ((Compare-Object $want $got -SyncWindow 0 -CaseSensitive).Count -eq 0)
      Check "C7 $dcc`: probe output equals probe-expected.txt ($($want.Count) lines)" $eq ($got -join ' | ')
    }
  }

  # ---- D: CLI refusals ----
  $d = Join-Path $work 'cli'
  [IO.Directory]::CreateDirectory($d) | Out-Null
  $o = Join-Path $d 'uX.pas'
  $cases = @(
    @{ n = 'D1 no --table'; a = @('--output', $o) },
    @{ n = 'D2 DL_META (not a FIB$ table)'; a = @('--table', 'DL_META', '--output', $o) },
    @{ n = 'D3 unknown table'; a = @('--table', 'NOPE', '--output', $o) },
    @{ n = 'D4 bad --mode'; a = @('--table', 'DL_ENUMVALUES', '--mode', 'xml', '--output', $o) },
    @{ n = 'D5 --unit not an identifier'; a = @('--table', 'DL_ENUMVALUES', '--unit', '1bad', '--output', $o) },
    @{ n = 'D6 no --output'; a = @('--table', 'DL_ENUMVALUES') },
    @{ n = 'D7 missing output folder'; a = @('--table', 'DL_ENUMVALUES', '--output', (Join-Path $d 'no\uX.pas')) },
    @{ n = 'D8 dfm with --unit other than the file name'; a = @('--table', 'DL_ENUMVALUES', '--mode', 'dfm', '--unit', 'uOther', '--output', $o) })
  foreach ($c in $cases) {
    $r = Run (@('repo', 'gen-fib-consumer', '--repo', $rf) + $c.a)
    Check "$($c.n) -> exit 2" ($r.Code -eq 2) "exit $($r.Code): $($r.Out)"
  }
  Check 'D9 no refused call wrote a file' (@(Get-ChildItem -LiteralPath $d -File).Count -eq 0)
  $r = Run @('repo', 'gen-fib-consumer', '--repo', (Join-Path $d 'none.dlrepo'), '--table', 'DL_ENUMVALUES', '--output', $o)
  Check 'D10 missing repository -> exit 1' ($r.Code -eq 1) "exit $($r.Code): $($r.Out)"

  # ---- E: live import through a private embedded Firebird ----
  . (Join-Path $PSScriptRoot 'lib\FirebirdEmbed.ps1')
  $embed = New-FirebirdEmbed (Join-Path $work 'fb')
  if (-not $embed) {
    Write-Host '  SKIP E no Firebird 4 on this machine'
  } else {
    $env:FIREBIRD = $embed
    Get-ChildItem -LiteralPath (Split-Path $Exe) -File | Where-Object { $_.Extension -eq '.dll' -or $_.Name -eq 'drag-lint.exe' } | ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $embed }
    $script:Bin = Join-Path $embed 'drag-lint.exe'
    $fdb = Join-Path $work 'fib.fdb'
    $cs = Join-Path $work 'create.sql'
    [IO.File]::WriteAllText($cs, ([IO.File]::ReadAllText((Join-Path $src 'fib-import.sql'))).Replace('$FDB$', $fdb))
    $null = & { $ErrorActionPreference = 'Continue'; & "$embed\isql.exe" -q -i $cs 2>&1 | ForEach-Object { "$_" } }
    Check 'E0 the scratch FIB$ database exists' (Test-Path -LiteralPath $fdb)
    $ri = Join-Path $work 'imp.dlrepo'
    $r = Run @('repo', 'import-fb', '--repo', $ri, '--connection', "Database=$fdb;User_Name=SYSDBA;Password=x")
    Check 'E1 repo import-fb exits 0' ($r.Code -eq 0) $r.Out
    $ib = Join-Path $work 'imp.txt'
    $null = Run @('repo', 'backup', '--repo', $ri, '--output', $ib)
    $t = if (Test-Path -LiteralPath $ib) { [IO.File]::ReadAllText($ib) } else { '' }
    Check 'E2 DL_FIELDS_INFO T1|F1 FIB_VERSION=4' ($t -match '(?s)\[DL_FIELDS_INFO T1\|F1\][^\[]*?FIB_VERSION=4\r?\n')
    Check 'E3 DL_FIELDS_INFO T1|F2 (FIB$VERSION NULL) has no FIB_VERSION' ($t -match '(?s)\[DL_FIELDS_INFO T1\|F2\]((?!FIB_VERSION)[^\[])*#end DL_FIELDS_INFO 2')
    Check 'E4 DL_DATASETS_INFO 1 FIB_VERSION=6' ($t -match '(?s)\[DL_DATASETS_INFO 1\][^\[]*?FIB_VERSION=6\r?\n')
    Check 'E5 DL_ERROR_MESSAGES INTEG_1 FIB_VERSION=9' ($t -match '(?s)\[DL_ERROR_MESSAGES INTEG_1\][^\[]*?FIB_VERSION=9\r?\n')
    Check 'E6 DL_ENUMVALUES imported (1 row)' ($t -match '#end DL_ENUMVALUES 1')
    $script:Bin = $Exe
  }
}
finally {
  $env:FIREBIRD = $savedFb
  $env:TEMP = $savedTemp; $env:TMP = $savedTmp
  if (-not (($script:fail -gt 0) -and ($env:DLTESTER_KEEP_TEMP -eq '1'))) {
    try { [IO.Directory]::Delete($work, $true) } catch { Write-Host "  NOTE temp folder not deleted: $work -- $($_.Exception.Message)" }
  }
}
if ($script:fail -gt 0) { Write-Host "RG-FIB: FAIL ($script:fail)" -ForegroundColor Red; exit 1 }
Write-Host 'RG-FIB: PASS' -ForegroundColor Green
exit 0
