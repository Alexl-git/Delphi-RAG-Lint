<#
  run_reparse_libraries_guard.ps1 -- pins tools\reparse-libraries.ps1, the bump
  re-parse runner (owner ruling Q5, 1.43): libraries in parallel and alone,
  projects only after them, catch-up last, one summary file with an ETA.

  It drives the real script against a stub engine (a .bat), so no index is written
  and no engine runs. The stub records START/END per call. The ordering checker
  has its own positive control: fed the 1.42 shape (projects beside the libraries)
  it must report a violation.
#>
param([string]$Scratch = '', [switch]$KeepWorkDir, [string]$Runner = '')

$ErrorActionPreference = 'Stop'
# A child that still runs holds the folder for a moment: three tries, then a warning, never an exception.
function Remove-WorkDir([string]$Path, [switch]$Keep) {
  if (-not $Path -or -not (Test-Path -LiteralPath $Path)) { return }
  if ($Keep) { Write-Host "work dir kept: $Path" -ForegroundColor DarkGray; return }
  foreach ($i in 1..3) { try { [IO.Directory]::Delete($Path, $true); return } catch { if ($i -lt 3) { Start-Sleep -Seconds 1 } } }
  Write-Host "WARNING: could not remove work dir (locked?): $Path" -ForegroundColor Yellow
}
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
# -Runner: another copy of the script (e.g. the pre-fix one, to watch a new block fail).
$runner = if ($Runner -ne '') { $Runner } else { Join-Path $repo 'tools\reparse-libraries.ps1' }
if ($Scratch -eq '') { $Scratch = Join-Path ([IO.Path]::GetTempPath()) "reparse_guard_$PID" }
[void][IO.Directory]::CreateDirectory($Scratch)

$fails = 0; $passes = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { $script:passes++; "PASS $Name" }
  else { $script:fails++; "FAIL $Name $Detail" }
}

$stub = Join-Path $Scratch 'stub-engine.bat'
$stubText = @'
@echo off
setlocal
if "%1"=="resolve-dbs" if not "%STUB_LIBDIR_JSON%"=="" ( echo ["%STUB_LIBDIR_JSON%\\library-%3.sqlite"] & exit /b 0 )
if "%1"=="resolve-dbs" ( echo ["C:\\x\\library-%3.sqlite"] & exit /b 0 )
if not "%1"=="sql" goto nosql
rem F (1.70 FIXACC): an old .before-fresh library holds 7000 files, a part-built one STUB_DBCOUNT.
echo %* | findstr /c:"before-fresh" >nul && ( echo {"rows":[[7000]]} & exit /b 0 )
if "%STUB_DBCOUNT%"=="" ( echo {"rows":[[7000]]} ) else ( echo {"rows":[[%STUB_DBCOUNT%]]} )
exit /b 0
:nosql
echo %* | findstr /c:"--dry-run" >nul && ( echo {"sections":[]} & exit /b 0 )
if "%1"=="logtest" ( set LINE=T%2& call :log& exit /b 0 )
set NAME=catchup
echo %* | findstr /c:"--only Library" >nul && set NAME=library
echo %* | findstr /c:"--only P1" >nul && set NAME=projects
set PLAT=
echo %* | findstr /c:"win32" >nul && set PLAT=win32
echo %* | findstr /c:"win64" >nul && set PLAT=win64
if "%NAME%" NEQ "library" set PLAT=
set LINE=START %NAME% %PLAT% %*
call :log
echo   C:\a\One.pas -^> 14 symbols, 3 refs, 0 errors
echo   C:\a\Two.dfm -^> 1 symbols, 0 refs, 0 errors
ping -n 4 127.0.0.1 >nul
echo   stage: calls -- started 12:00:00
if "%STUB_SEARCH%"=="1" echo   stage: search -- started 12:00:01
if "%STUB_SEARCH%"=="1" echo   stage: search -- still running, 1m00s elapsed, search write 6000 of 1404914, 100/s
if "%STUB_SEARCH%"=="1" ping -n 5 127.0.0.1 >nul
ping -n 3 127.0.0.1 >nul
echo === Library [X] -^> C:\x\l.sqlite : files=2 symbols=15 refs=3 walked=2 attempted=2 up-to-date=0 committed=2 [1.0s, 4 attempted/min] ===
set LINE=END %NAME% %PLAT%
call :log
if "%STUB_FAIL%"=="%PLAT%" if not "%PLAT%"=="" exit /b 7
exit /b 0
:log
rem Parallel stubs append to one file; cmd >> seeks to the end at open, so two writers overwrite each other silently (no error to retry on).
rem Serialise with an atomic mkdir lock (1.61 append race).
:lock
mkdir "%STUB_CALLS%.lock" 2>nul || ( ping -n 1 127.0.0.1 >nul & goto lock )
>>"%STUB_CALLS%" echo %LINE%
rmdir "%STUB_CALLS%.lock"
exit /b 0
'@
[IO.File]::WriteAllText($stub, ($stubText -replace "`r?`n", "`r`n"), (New-Object Text.ASCIIEncoding))

# Append race: 8 stubs logging at once must lose no line.
$raceCalls = Join-Path $Scratch 'race-calls.txt'
if (Test-Path $raceCalls) { [IO.File]::Delete($raceCalls) }
$env:STUB_CALLS = $raceCalls
$raceProcs = 1..8 | ForEach-Object { Start-Process cmd.exe -ArgumentList @('/c', "`"$stub`" logtest $_") -PassThru -WindowStyle Hidden }
foreach ($rp in $raceProcs) { [void]$rp.Handle; $rp.WaitForExit() }
$raceLines = if (Test-Path $raceCalls) { @([IO.File]::ReadAllLines($raceCalls) | Where-Object { $_ -match '^T\d$' }) } else { @() }
Check 'E1 append race: 8 parallel stub logs, none lost' ($raceLines.Count -eq 8) "lines=$($raceLines.Count)"

# Violations of the Q5 order in a START/END call list.
function Get-OrderViolations([string[]]$Calls) {
  $v = @()
  $firstLibEnd = -1; $lastLibEnd = -1; $projStart = -1; $projEnd = -1; $cuStart = -1; $libStarts = @()
  for ($i = 0; $i -lt $Calls.Count; $i++) {
    $c = $Calls[$i]
    if ($c -match '^START library') { $libStarts += $i }
    if ($c -match '^END library') { if ($firstLibEnd -lt 0) { $firstLibEnd = $i }; $lastLibEnd = $i }
    if ($c -match '^START projects') { $projStart = $i }
    if ($c -match '^END projects') { $projEnd = $i }
    if ($c -match '^START catchup') { $cuStart = $i }
  }
  if ($libStarts.Count -ne 2) { $v += "library starts=$($libStarts.Count), expected 2" }
  foreach ($s in $libStarts) { if ($firstLibEnd -ge 0 -and $s -gt $firstLibEnd) { $v += 'libraries not parallel: one started after another ended' } }
  if ($projStart -ge 0 -and $projStart -lt $lastLibEnd) { $v += 'projects started before the libraries ended' }
  if ($cuStart -ge 0 -and $cuStart -lt $projEnd) { $v += 'catch-up started before the projects ended' }
  return $v
}

function Invoke-Runner([string]$Tag, [string]$FailPlat = '', [string[]]$Extra = @('-AllowBusy')) {
  $out = Join-Path $Scratch $Tag
  [void][IO.Directory]::CreateDirectory($out)
  $calls = Join-Path $out 'calls.txt'
  if (Test-Path $calls) { [IO.File]::Delete($calls) }
  $env:STUB_CALLS = $calls
  $env:STUB_FAIL = $FailPlat
  $shell = (Get-Process -Id $PID).Path
  $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$runner`"", '-Engine', "`"$stub`"", '-OutDir', "`"$out`"",
    '-WorkDir', "`"$Scratch`"", '-ProjectsCsv', 'P1,P2', '-PollSec', '1', '-SummarySec', '1') + $Extra
  $p = Start-Process $shell -ArgumentList $argList -PassThru -WindowStyle Hidden; $null = $p.Handle
  [void]$p.Handle
  $seen = @{}
  $snaps = New-Object System.Collections.Generic.List[string]
  $sum = Join-Path $out 'SUMMARY.txt'
  $sw = [Diagnostics.Stopwatch]::StartNew()
  while (-not $p.HasExited -and $sw.Elapsed.TotalSeconds -lt 300) {
    if (Test-Path $sum) {
      try {
        $first = [IO.File]::ReadAllLines($sum) | Select-Object -First 1
        if ($first -match 'phase=(\w+)') { $key = $Matches[1]; $all = [IO.File]::ReadAllLines($sum); if (-not $seen.ContainsKey($key) -or $first -match 'eta=\d') { $seen[$key] = $all }; $snaps.Add(($all -join "`n")) }
      } catch { }
    }
    Start-Sleep -Milliseconds 300
  }
  if (-not $p.HasExited) { $p.Kill(); return [pscustomobject]@{ Exit = -1; Calls = @(); Summary = @(); Seen = $seen } }
  $p.WaitForExit()
  [pscustomobject]@{
    Exit = $p.ExitCode
    Calls = if (Test-Path $calls) { @([IO.File]::ReadAllLines($calls)) } else { @() }
    Summary = if (Test-Path $sum) { @([IO.File]::ReadAllLines($sum)) } else { @() }
    Seen = $seen
    Snaps = $snaps
  }
}

# Hours in a summary's `(left 5h40m)`; 0 for `(left 12m00s)`, -1 when there is none.
function Get-LeftHours([string]$Text) {
  if ($Text -match '\(left (\d+)h(\d\d)m\)') { return [double]$Matches[1] + [double]$Matches[2] / 60 }
  if ($Text -match '\(left \d+m\d\ds\)') { return 0.0 }
  return -1.0
}

# Positive control of the checker: the 1.42 shape.
$shape142 = @('START library win32', 'START library win64', 'START projects', 'END projects', 'END library win64', 'END library win32', 'START catchup')
Check 'control: the 1.42 order is a violation' (@(Get-OrderViolations $shape142).Count -gt 0)
Check 'control: serial libraries are a violation' (@(Get-OrderViolations @('START library win32', 'END library win32', 'START library win64', 'END library win64')).Count -gt 0)

# A: the happy path.
$r = Invoke-Runner 'ok'
Check 'A1 exit 0' ($r.Exit -eq 0) "exit=$($r.Exit)"
$v = @(Get-OrderViolations $r.Calls)
Check 'A2 Q5 order: libraries parallel, then projects, then catch-up' ($v.Count -eq 0 -and $r.Calls.Count -eq 8) (($v -join '; ') + " calls=$($r.Calls.Count)")
Check 'A3 library args' (@($r.Calls | Where-Object { $_ -match '^START library win32 index --all --only Library --platform win32 --jobs 1' }).Count -eq 1) ($r.Calls -join ' | ')
Check 'A4 project args carry the section list' (@($r.Calls | Where-Object { $_ -match '^START projects .*--only P1,P2' }).Count -eq 1) ($r.Calls -join ' | ')
Check 'A5 last summary line is the done marker' ($r.Summary[-1] -ceq 'REPARSE DONE') ($r.Summary -join ' | ')
Check 'A6 first summary line says phase=done' ($r.Summary[0] -match '^REPARSE phase=done ')
$lib = $r.Seen['libraries']
Check 'A7 mid-run line: libraries phase carries a dated ETA' ($null -ne $lib -and $lib[0] -match 'eta=\d{4}-\d\d-\d\dT\d\d:\d\d \(left ') ($lib -join ' | ')
Check 'A8 mid-run progress counts stdout files against the DB total' ($null -ne $lib -and (($lib -join "`n") -match 'parsed 2/7000')) ($lib -join ' | ')
# since 5cbbc5df5 a project group starts when ITS library has ended (win32 here), so win64 may still run beside it
Check 'A9 mid-run: projects are waiting while their library runs' ($null -ne $lib -and ((($lib -join "`n") -match '(?m)^projects\s+waiting') -or (($lib -join "`n") -match '(?m)^library-win32\s+exit=0'))) ($lib -join ' | ')

# D: -Platforms through `pwsh -File` arrives as ONE comma string (wave 151 incident, O10): the script splits it.
$r = Invoke-Runner 'commas' '' @('-AllowBusy', '-Platforms', 'win32,win64')
$v = @(Get-OrderViolations $r.Calls)
Check 'D1 one comma string = two parallel libraries, exit 0' ($r.Exit -eq 0 -and $v.Count -eq 0 -and $r.Calls.Count -eq 8) ("exit=$($r.Exit) " + ($v -join '; ') + " calls=$($r.Calls.Count)")
Check 'D2 each platform got its own library call' (@($r.Calls | Where-Object { $_ -match '^START library win32 index --all --only Library --platform win32 ' }).Count -eq 1 -and @($r.Calls | Where-Object { $_ -match '^START library win64 index --all --only Library --platform win64 ' }).Count -eq 1) ($r.Calls -join ' | ')
# E (1.52.2): the library `search` stage counts in the ETA. 1.52.1 wrote ~1.4M search rows per
# library at ~100/s while SUMMARY said "left 1h19m". Here 6000 of 1404914 rows took 60 s, so the
# search alone has ~3.9 h left; the old ETA capped every post-parse stage at -PostParseMin (60 min).
# v160 REPARSE: the 1.52.1 rate (100/s) is passed EXPLICITLY here -- this block pins the mechanism;
# E7 below pins the default, which since 1.54 SEARCHFAST is the bulk-fill rate.
$env:STUB_SEARCH = '1'
try { $r = Invoke-Runner 'search' '' @('-AllowBusy', '-SearchRowsPerSec', '100') } finally { $env:STUB_SEARCH = '' }
$inSearch = @($r.Snaps | Where-Object { $_ -match '^REPARSE phase=libraries .*eta=\d' -and $_ -match '(?m)^library-\S+\s+running .*stage=search' })
$hours = if ($inSearch.Count -gt 0) { Get-LeftHours $inSearch[0] } else { -1 }
Check 'E1 exit 0' ($r.Exit -eq 0) "exit=$($r.Exit)"
Check 'E2 a mid-search summary was seen' ($inSearch.Count -gt 0) (@($r.Snaps)[-1])
Check 'E3 mid-search ETA includes the search rows left (>= 4 h)' ($hours -ge 4) "left=$hours h; $(if ($inSearch.Count) { $inSearch[-1] })"
Check 'E4 the library line shows the search progress' ($inSearch.Count -gt 0 -and $inSearch[-1] -match 'stage=search 6000/1404914 rows') "$(if ($inSearch.Count) { $inSearch[-1] })"
# E5: before any stage starts, the estimate already counts the search (7000 files x 200 rows / 100/s = 3.9 h).
$pre = @($r.Snaps | Where-Object { $_ -match '^REPARSE phase=libraries .*eta=\d' -and $_ -notmatch 'stage=' })
Check 'E5 parse-time ETA includes the search estimate (>= 4 h)' ($pre.Count -gt 0 -and (Get-LeftHours $pre[0]) -ge 4) "$(if ($pre.Count) { $pre[0] })"
Check 'E6 control: the old ETA shape (left 59m) reads as < 4 h' ((Get-LeftHours 'eta=2026-11-20T10:00 (left 2h17m)') -lt 4 -and (Get-LeftHours '(left 59m00s)') -eq 0)
# E7 (v160 REPARSE): since 1.54 SEARCHFAST the stage bulk-fills -- 1,404,929 rows in 38-71 s (1.56b in
# place, 1.57 / 1.59 fresh, both libraries), i.e. >= 20,000 rows/s. A default of 100/s added a phantom
# ~3.9 h to every pre-stage ETA (1.57: "left 7h01m" at 4 min for a 2h21m run). Pin the default.
$ast = [System.Management.Automation.Language.Parser]::ParseFile($runner, [ref]$null, [ref]$null)
$rateParam = $ast.ParamBlock.Parameters | Where-Object { $_.Name.VariablePath.UserPath -eq 'SearchRowsPerSec' }
$rateDefault = if ($rateParam -and $rateParam.DefaultValue) { [double]$rateParam.DefaultValue.SafeGetValue() } else { -1 }
Check 'E7 the default search rate is the bulk-fill rate (>= 10000 rows/s), not the 1.52.1 trigger rate' ($rateDefault -ge 10000) "default=$rateDefault"

# F (1.70 FIXACC job 3): a RESUMED -Fresh run. ACCEPT-170's SUMMARY said "parsed 4228/2782": the
# total was counted on the part-built library (2782 files built by the 13:36 start), the parsed
# count is what the 13:39 restart parsed (the other 4228 of 7010). Here the old library holds 7000
# files and the part-built one 2800, so this run's total is 4200, never 2800.
. (Join-Path $repo 'tools\reparse-fresh-move.ps1')
$libDir = Join-Path $Scratch 'libF'
[void][IO.Directory]::CreateDirectory($libDir)
$libDb = Join-Path $libDir 'library-win32.sqlite'
[IO.File]::WriteAllText($libDb, 'part-built')
[IO.File]::WriteAllText("$libDb.before-fresh", 'old library')
$outF = Join-Path $Scratch 'resume'
[void][IO.Directory]::CreateDirectory($outF)
Write-FreshMarker $libDb $outF
$env:STUB_LIBDIR_JSON = $libDir.Replace('\', '\\'); $env:STUB_DBCOUNT = '2800'
try { $r = Invoke-Runner 'resume' '' @('-AllowBusy', '-Fresh', '-Platforms', 'win32') } finally { $env:STUB_LIBDIR_JSON = ''; $env:STUB_DBCOUNT = '' }
$libLine = @($r.Summary | Where-Object { $_ -match '^library-win32 ' }) | Select-Object -First 1
Check 'F1 resumed -Fresh run exits 0 and says resuming' ($r.Exit -eq 0 -and (($r.Summary -join "`n") -match 'FRESH win32: resuming')) ($r.Summary -join ' | ')
Check 'F2 resumed total = old library files less the part-built ones (parsed 2/4200)' ($libLine -match 'parsed 2/4200 ') "$libLine"
Check 'F3 the note names built / total / left' (($r.Summary -join "`n") -match '2800 of 7000 files already built, 4200 left') ($r.Summary -join ' | ')

# G (1.70 FIXACC job 1): -OldCopyDir copies every _D-RAG database, a HIDDEN _D-RAG folder included
# (the engine hides it; the 1.69 / 1.70 starters' Get-ChildItem without -Force skipped 12 DBs).
$hidDir = Join-Path $Scratch 'projH\_D-RAG'
$visDir = Join-Path $Scratch 'projV\_D-RAG'
foreach ($d in @($hidDir, $visDir)) { [void][IO.Directory]::CreateDirectory($d) }
(Get-Item -LiteralPath $hidDir -Force).Attributes = 'Directory, Hidden'
$hidDb = Join-Path $hidDir 'H.sqlite'; $visDb = Join-Path $visDir 'V.sqlite'
[IO.File]::WriteAllText($hidDb, 'hidden v1'); [IO.File]::WriteAllText("$hidDb-wal", 'hidden wal')
[IO.File]::WriteAllText($visDb, 'visible v1')
$old = Join-Path $Scratch 'oldG'
function Get-OldName([string]$Path) { Join-Path $old ($Path.Substring(3).Replace('\', '~')) }
Check 'G0 control: a plain Get-ChildItem walk misses the hidden folder' (@(Get-ChildItem -LiteralPath $Scratch -Recurse -Depth 6 -Filter H.sqlite -ErrorAction SilentlyContinue).Count -eq 0)
$r = Invoke-Runner 'oldcopy' '' @('-AllowBusy', '-OldCopyDir', $old)
Check 'G1 exit 0' ($r.Exit -eq 0) "exit=$($r.Exit)"
Check 'G2 the hidden _D-RAG database was copied (with its -wal)' ((Test-Path -LiteralPath (Get-OldName $hidDb)) -and (Test-Path -LiteralPath ((Get-OldName $hidDb) + '-wal'))) (@(Get-ChildItem -LiteralPath $old -Force -ErrorAction SilentlyContinue | ForEach-Object Name) -join ' | ')
Check 'G3 the visible _D-RAG database was copied' (Test-Path -LiteralPath (Get-OldName $visDb))
Check 'G4 the summary counts the copies' (($r.Summary -join "`n") -match 'OLD COPY: 2 project database\(s\) copied') ($r.Summary -join ' | ')
[IO.File]::WriteAllText($hidDb, 'hidden v2 (re-parsed)')
$r = Invoke-Runner 'oldcopy' '' @('-AllowBusy', '-OldCopyDir', $old)
Check 'G5 a re-run never overwrites the old side' ((Test-Path -LiteralPath (Get-OldName $hidDb)) -and ([IO.File]::ReadAllText((Get-OldName $hidDb)) -eq 'hidden v1') -and (($r.Summary -join "`n") -match 'OLD COPY: 0 project database\(s\) copied to .*, 2 already there kept')) ($r.Summary -join ' | ')

# B: a failed library stops the run before its projects (P1 and P2 belong to win32, so win32 is the one to fail).
$r = Invoke-Runner 'fail' 'win32'
Check 'B1 exit 1' ($r.Exit -eq 1) "exit=$($r.Exit)"
Check 'B2 projects never started' (@($r.Calls | Where-Object { $_ -match '^START (projects|catchup)' }).Count -eq 0) ($r.Calls -join ' | ')
Check 'B3 the other library still ran to its end' (@($r.Calls | Where-Object { $_ -match '^END library win64' }).Count -eq 1) ($r.Calls -join ' | ')
Check 'B4 the summary names the failure' (($r.Summary[-1] -match '^REPARSE FAILED: library-win32=7 ') -and ($r.Summary -notcontains 'REPARSE DONE')) ($r.Summary -join ' | ')

# C: alone means alone. A renamed cmd.exe is a process that looks like a busy engine.
$fakeDir = Join-Path $Scratch 'busy'
[void][IO.Directory]::CreateDirectory($fakeDir)
$fake = Join-Path $fakeDir 'drag-lint.exe'
[IO.File]::Copy((Join-Path $env:SystemRoot 'System32\cmd.exe'), $fake, $true)
$busy = Start-Process $fake -ArgumentList 'index', '/c', 'ping -n 60 127.0.0.1' -PassThru -WindowStyle Hidden; $null = $busy.Handle
try {
  $r = Invoke-Runner 'busy' '' @()
  Check 'C1 refuses with exit 3' ($r.Exit -eq 3) "exit=$($r.Exit)"
  Check 'C2 nothing was started' ($r.Calls.Count -eq 0) ($r.Calls -join ' | ')
  Check 'C3 the summary says why' ($r.Summary[0] -match '^REPARSE REFUSED') ($r.Summary -join ' | ')
  $r = Invoke-Runner 'busyok' '' @('-AllowBusy')
  Check 'C4 -AllowBusy runs and records it' ($r.Exit -eq 0 -and (($r.Summary -join "`n") -match 'NOT ALONE')) ($r.Summary -join ' | ')
} finally {
  if (-not $busy.HasExited) { & { $ErrorActionPreference = 'Continue'; & taskkill /PID $busy.Id /T /F 2>&1 | ForEach-Object { "$_" } } | Out-Null }
}

Remove-WorkDir $Scratch -Keep:$KeepWorkDir
"run_reparse_libraries_guard: $passes passed, $fails failed"
if ($fails -gt 0) { exit 1 }
exit 0
