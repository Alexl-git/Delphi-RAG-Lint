<#
  run_v162_shutdown_av.ps1 -- v1.62 SHUTDOWN-AV: the plugin's rtl370 shutdown AV, reproduced
  outside the IDE, and the JoinOrPin contract that removes it.

  WHAT IT COVERS.
  A. ThreadJoinTests.exe: DRagLint.Core.ThreadJoin.JoinOrPin joins a finished thread, abandons a
     blocked one, counts it, pins the module, traces one line; ThreadJoinSummary text.
  C. GhostTextStopTests.exe: TGhostTextServer.Stop joins its accept thread inside 1.5 s while a child
     spawned with bInheritHandles=True is alive, and the port is free again (field log 08:17).
  B. TeardownHost.exe (Win32, built with the rtl runtime package like bds.exe) loads
     TeardownProbe.bpl, whose initialization starts a worker of a class in that package and whose
     finalization joins it through JoinOrPin with a 100 ms budget; the host unloads the package
     (as the IDE does at exit) and then wakes the worker. Without the pin the worker resumes in an
     unmapped image and rtl370's ThreadProc faults: the owner's "AV in module rtl370.bpl". With it
     the host prints SURVIVED and the probe image is still mapped.

  RED BASELINE (2026-12-01, PinModuleOf stubbed to return False): see REPORT-FINAL.md.
  Spawns only its own processes, touches no database -- not dl:serial.

  Usage: pwsh -File tests\plugin\run_v162_shutdown_av.ps1 [-WorkDir <dir>]
#>
[CmdletBinding()]
param(
  [string]$WorkDir = "$env:TEMP\drag-lint-shutdown-av-$PID"
)
$ErrorActionPreference = 'Stop'
$script:Fails = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { Write-Host "PASS $Name" } else { Write-Host "FAIL $Name $Detail" -ForegroundColor Red; $script:Fails++ }
}

$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
$bat  = Join-Path $repo 'build\_build_teardown_tests_local.bat'
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
[void][IO.Directory]::CreateDirectory($WorkDir)

$log = Join-Path $WorkDir 'build.log'
$p = Start-Process cmd.exe -ArgumentList "/c `"`"$bat`" `"$WorkDir`"`"" -RedirectStandardOutput $log `
       -RedirectStandardError "$log.err" -NoNewWindow -Wait -PassThru; $null = $p.Handle
$b = Get-Content $log -Raw
Check 'teardown probe, host and tests build (Win32)' (($b -match 'BUILD_EXITCODE=0') -and ($b -notmatch '\) Error: ')) "see $log"
if ($b -notmatch 'BUILD_EXITCODE=0') { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }

# A. JoinOrPin contract
$out = & { $ErrorActionPreference = 'Continue'; & (Join-Path $WorkDir 'ThreadJoinTests.exe') 2>&1 } | Out-String
$out.Trim().Split("`n") | ForEach-Object { Write-Host "  $($_.TrimEnd())" }
Check 'A: ThreadJoinTests all pass' (($LASTEXITCODE -eq 0) -and ($out -match 'RESULT pass=\d+ fail=0')) "exit=$LASTEXITCODE"

# B. unload with a live worker (rtl370.bpl comes from the Studio bin folder, as in the IDE)
$env:PATH = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin;' + $env:PATH
$hp = Start-Process (Join-Path $WorkDir 'TeardownHost.exe') -WorkingDirectory $WorkDir -NoNewWindow -PassThru `
        -RedirectStandardOutput (Join-Path $WorkDir 'host.log') -RedirectStandardError (Join-Path $WorkDir 'host.err')
$null = $hp.Handle
if (-not $hp.WaitForExit(30000)) { $hp.Kill(); Check 'B: host finished within 30 s' $false; }
$h = Get-Content (Join-Path $WorkDir 'host.log') -Raw
$h.Trim().Split("`n") | ForEach-Object { Write-Host "  $($_.TrimEnd())" }
Check 'B: package loaded and unloaded' (($h -match 'LOADED') -and ($h -match 'UNLOADED'))
Check 'B: no access violation after the unload' ($h -notmatch 'AV at ') (($h -split "`n" | Where-Object { $_ -match 'AV at ' }) -join ' ')
Check 'B: host survived (exit 0)' (($hp.ExitCode -eq 0) -and ($h -match 'SURVIVED')) "exit=$($hp.ExitCode)"
Check 'B: probe image stays mapped (pinned)' ($h -match 'STILL MAPPED=Y')

# C. ghost-text Stop with an inheriting child alive (the 08:17 field case)
$out = & { $ErrorActionPreference = 'Continue'; & (Join-Path $WorkDir 'GhostTextStopTests.exe') 2>&1 } | Out-String
$out.Trim().Split("`n") | ForEach-Object { Write-Host "  $($_.TrimEnd())" }
Check 'C: GhostTextStopTests all pass' (($LASTEXITCODE -eq 0) -and ($out -match 'RESULT pass=\d+ fail=0')) "exit=$LASTEXITCODE"

if ($script:Fails -eq 0) { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
Write-Host "FAIL ($script:Fails)" -ForegroundColor Red; exit 1