# positive-control: alter-table --to-bytetag
<#
  run_v165_ORMTC_enum_bytetag.ps1 -- 1.65 lane ORMT-C (ORM3 enum tool E3): repo alter-table --to-bytetag plans the
  move of CHAR(1) / SMALLINT enum columns to D_BYTETAG (BINARY(1)) as reviewable isql scripts; it never runs DDL.
  1. compiles tests\fixtures\v165\ormtc\EnumAlterTests.dpr (the planner unit + the enum-gen unit, no FireDAC) and
     runs it: --map parsing, enum-gen ordinals as the default bytes ('A' = 65, -1 = 255), drop-old-column BLOCKED,
     the lossy map BLOCKED, refusals (type, already byte, no map, unmapped database value), the scripts, the report;
  2. drives the verb on the fixture JSON with -Exe (default: the worktree's src\cli\Win64\Debug\drag-lint.exe when
     it exists): exit codes 0 / 1 / 2, the three files, --select ids and file, --apply / --connection refused.
  No database is opened anywhere. dcc rule: waits while 3 or more dcc32 / dcc64 run.
  Exit 0 only when every check passed.
#>
[CmdletBinding()]
param(
  [string]$Exe = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v165-ormtc-$PID"
)
$ErrorActionPreference = 'Stop'
$script:Failed = $false
$script:Checks = 0
function Check($n, $ok, $d = '') {
  $script:Checks++
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $(if ($ok) { '' } else { $d })) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}
$Fix = (Resolve-Path "$PSScriptRoot\..\fixtures\v165\ormtc").Path
$Src = (Resolve-Path "$PSScriptRoot\..\..\src\sql").Path
$RsVars = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat'
if (-not $Exe) {
  $local = Join-Path $PSScriptRoot '..\..\src\cli\Win64\Debug\drag-lint.exe'
  if (Test-Path $local) { $Exe = $local }
}
try {
  if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
  New-Item -ItemType Directory $WorkDir | Out-Null

  # Compiles <dpr> into $WorkDir with dcc64; returns $true on exit 0 (the log is $WorkDir\<name>.log).
  function Invoke-Dcc([string]$Dpr, [string]$Search) {
    for ($i = 0; $i -lt 6; $i++) {
      if (@(Get-Process dcc32, dcc64 -ErrorAction SilentlyContinue).Count -lt 3) { break }
      Start-Sleep -Seconds 60
    }
    $name = [IO.Path]::GetFileNameWithoutExtension($Dpr)
    $bat = Join-Path $WorkDir "b_$name.bat"
    $log = Join-Path $WorkDir "$name.log"
    $lines = @('@echo off', "call `"$RsVars`" >NUL", "cd /d `"$WorkDir`"",
      "dcc64 -Q -B -NSSystem;Winapi;System.Win;Data -U`"$Search`" -I`"$Search`" -E`"$WorkDir`" -N0`"$WorkDir`" `"$Dpr`"",
      'echo BUILD_EXITCODE=%ERRORLEVEL%')
    [IO.File]::WriteAllText($bat, ($lines -join "`r`n") + "`r`n", [Text.Encoding]::ASCII)
    Start-Process cmd.exe -ArgumentList '/c', "`"$bat`"" -RedirectStandardOutput $log -RedirectStandardError "$log.err" -NoNewWindow -Wait | Out-Null
    return ((Get-Content $log -ErrorAction SilentlyContinue) -contains 'BUILD_EXITCODE=0')
  }
  function Get-Errors([string]$Name) {
    return (@(Get-Content (Join-Path $WorkDir "$Name.log") -ErrorAction SilentlyContinue | Where-Object { $_ -match 'Error|Fatal' } | Select-Object -First 5) -join ' | ')
  }
  # Runs the engine; returns @{ rc; out } (stdout and stderr merged as text).
  function Invoke-Verb([string[]]$VerbArgs) {
    $o = & { $ErrorActionPreference = 'Continue'; & $Exe @VerbArgs 2>&1 | ForEach-Object { "$_" } }
    return @{ rc = $LASTEXITCODE; out = ($o -join "`n") }
  }

  Write-Host 'E3 THE PLANNER, THE SCRIPTS, THE REPORT' -ForegroundColor Cyan
  $okH = Invoke-Dcc (Join-Path $Fix 'EnumAlterTests.dpr') $Src
  Check 'H-0 the planner harness compiles' $okH (Get-Errors 'EnumAlterTests')
  if ($okH) {
    $out = & { $ErrorActionPreference = 'Continue'; & (Join-Path $WorkDir 'EnumAlterTests.exe') $Fix 2>&1 | ForEach-Object { "$_" } }
    $out | ForEach-Object { Write-Host $_ }
    Check 'H-1 the harness passed (no FAIL line, PASS summary)' ((-not ($out -match '\[FAIL\]')) -and ($out -match '^PASS \(')) ($out -join ' ')
  }

  if ($Exe) {
    Write-Host 'E3 THE VERB repo alter-table --to-bytetag' -ForegroundColor Cyan
    $Exe = (Resolve-Path $Exe).Path
    $json = Join-Path $Fix 'candidates.json'
    $o1 = Join-Path $WorkDir 'cli1'
    $r = Invoke-Verb @('repo', 'alter-table', '--to-bytetag', '--in', $json, '--map', 'ORDERS.STATUS;TESTS.LEVEL', '--output', $o1)
    Check 'V-1 default selection: exit 1 (drop-old-column BLOCKED), no --repo needed' ($r.rc -eq 1) "(rc $($r.rc)) $($r.out)"
    Check 'V-2 alter.sql, rollback.sql, report.txt written' ((Test-Path "$o1\alter.sql") -and (Test-Path "$o1\rollback.sql") -and (Test-Path "$o1\report.txt"))
    $sql1 = if (Test-Path "$o1\alter.sql") { [IO.File]::ReadAllText("$o1\alter.sql") } else { '' }
    Check 'V-3 the script carries the CASE map and no DROP of the old column' ($sql1.Contains("WHEN 'A' THEN X'41'") -and $sql1.Contains("WHEN -1 THEN X'FF'") -and -not $sql1.Contains('DROP STATUS;')) $sql1
    Check 'V-4 the report is printed with its summary line' ($r.out -match 'summary: columns=2 changes=4 selected=2 blocked-unselected=2 refused=0') $r.out
    $o2 = Join-Path $WorkDir 'cli2'
    $r = Invoke-Verb @('repo', 'alter-table', '--to-bytetag', '--in', $json, '--map', 'ORDERS.STATUS;TESTS.LEVEL', '--select', 'all,drop-old-column:ORDERS.STATUS,drop-old-column:TESTS.LEVEL', '--output', $o2)
    $sql2 = if (Test-Path "$o2\alter.sql") { [IO.File]::ReadAllText("$o2\alter.sql") } else { '' }
    Check 'V-5 --select ids takes the BLOCKED drops: exit 0, DROP + rename in the script' (($r.rc -eq 0) -and $sql2.Contains('ALTER TABLE ORDERS DROP STATUS;') -and $sql2.Contains('ALTER COLUMN LEVEL_BT TO LEVEL;')) "(rc $($r.rc)) $($r.out)"
    $sel = Join-Path $WorkDir 'select.txt'
    [IO.File]::WriteAllText($sel, "all`r`ndrop-old-column:ORDERS.STATUS`r`ndrop-old-column:TESTS.LEVEL`r`n", [Text.Encoding]::ASCII)
    $o3 = Join-Path $WorkDir 'cli3'
    $r = Invoke-Verb @('repo', 'alter-table', '--to-bytetag', '--in', $json, '--map', 'ORDERS.STATUS;TESTS.LEVEL', '--select', $sel, '--output', $o3)
    $sql3 = if (Test-Path "$o3\alter.sql") { [IO.File]::ReadAllText("$o3\alter.sql") } else { '' }
    Check 'V-6 --select <file> gives the same script as the id list' (($r.rc -eq 0) -and ($sql3 -eq $sql2) -and ($sql3 -ne '')) "(rc $($r.rc))"
    $o4 = Join-Path $WorkDir 'cli4'
    $r = Invoke-Verb @('repo', 'alter-table', '--to-bytetag', '--in', $json, '--map', 'ORDERS.STATUS', '--output', $o4, '--apply')
    Check 'V-7 --apply is refused (exit 2), nothing written' (($r.rc -eq 2) -and -not (Test-Path $o4) -and ($r.out -match 'never runs DDL')) "(rc $($r.rc)) $($r.out)"
    $r = Invoke-Verb @('repo', 'alter-table', '--to-bytetag', '--in', $json, '--map', 'ORDERS.STATUS', '--output', $o4, '--connection', 'Database=C:\nope.fdb;User=SYSDBA;Password=x')
    Check 'V-8 --connection is refused (exit 2), nothing written' (($r.rc -eq 2) -and -not (Test-Path $o4)) "(rc $($r.rc)) $($r.out)"
    $o5 = Join-Path $WorkDir 'cli5'
    $r = Invoke-Verb @('repo', 'alter-table', '--to-bytetag', '--in', $json, '--map', 'ITEMS.FLAG', '--output', $o5)
    Check 'V-9 an unmapped database value: exit 2, REFUSED in the report' (($r.rc -eq 2) -and ($r.out -match 'REFUSED ITEMS.FLAG.*Z=1')) "(rc $($r.rc)) $($r.out)"
    Check 'V-12 refusals: only report.txt is written, no alter.sql / rollback.sql, and the exit is non-zero' ((-not (Test-Path "$o5\alter.sql")) -and (-not (Test-Path "$o5\rollback.sql")) -and (Test-Path "$o5\report.txt") -and ($r.out -match 'NOT written')) $r.out
    $r = Invoke-Verb @('repo', 'alter-table', '--to-bytetag', '--map', 'ORDERS.STATUS', '--output', $o5)
    Check 'V-10 no --in: exit 2' (($r.rc -eq 2) -and ($r.out -match 'give --in')) "(rc $($r.rc)) $($r.out)"
    $r = Invoke-Verb @('repo', 'alter-table', '--to-bytetag', '--in', (Join-Path $Fix 'EnumAlterTests.dpr'), '--map', 'ORDERS.STATUS', '--output', $o5)
    Check 'V-11 an input that is not enum-candidates/1: exit 2' (($r.rc -eq 2) -and ($r.out -match 'not a enum-candidates/1')) "(rc $($r.rc)) $($r.out)"
  } else {
    Check 'V-0 an engine is available (pass -Exe or build the worktree): without it V-1..V-12 did not run' $false 'no -Exe and no worktree build'
  }
} finally {
  if (($WorkDir -like "$env:TEMP\drag-lint-v165-ormtc-$PID*") -and (Test-Path -LiteralPath $WorkDir)) {
    if ($script:Failed) { Write-Host "scratch folder kept: $WorkDir" } else { try { [IO.Directory]::Delete($WorkDir, $true) } catch { Write-Host "note: scratch folder kept: $WorkDir" } }
  }
}
if ($script:Failed) { Write-Host ("FAIL ({0} checks)" -f $script:Checks) -ForegroundColor Red; exit 1 }
Write-Host ("PASS ({0} checks)" -f $script:Checks) -ForegroundColor Green
exit 0
