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

  D. (v1.63 SHUT2, H2) TeardownHost queue: the probe queues a closure through ForceQueueOwned;
     its finalization's StopOwnedQueue withdraws it, so the host's CheckSynchronize after the unload
     never calls into the unmapped image.
  E. (v1.63 SHUT2, H3) TeardownHost replace: the loaded BPL cannot be overwritten in place; a rename
     + new file leaves the mapped image running -- 'BPL replaced on disk' cannot cause the AV.

  G. (v1.66 IDE-AV) TeardownHost anon: the probe starts an anonymous worker through
     CreateOwnedAnonymousThread; its finalization's StopOwnedThreads abandons it with the module pinned.
  H. (v1.66 IDE-AV) static: no TThread.CreateAnonymousThread left in src\delphi-plugin.

  RED BASELINE (2026-12-01, PinModuleOf stubbed to return False): see REPORT-FINAL.md.
  RED BASELINE G/H (2026-12-03, owned-thread API stubbed untracked): lanes\v166\IDE-AV\REPORT-IDE-AV.md.
  F. (v1.63 SHUT2) static: seven teardown finalizations carry BEGIN/END telemetry lines.
  RED BASELINE D (2026-12-01, owned-queue API stubbed to TThread.ForceQueue(nil)): SHUT2 REPORT-FINAL.md.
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
if ($b -notmatch 'BUILD_EXITCODE=0') { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }   # work dir kept on a build failure (the build log is the evidence)

# A. JoinOrPin contract
$out = & { $ErrorActionPreference = 'Continue'; & (Join-Path $WorkDir 'ThreadJoinTests.exe') 2>&1 } | Out-String
$out.Trim().Split("`n") | ForEach-Object { Write-Host "  $($_.TrimEnd())" }
Check 'A: ThreadJoinTests all pass' (($LASTEXITCODE -eq 0) -and ($out -match 'RESULT pass=\d+ fail=0')) "exit=$LASTEXITCODE"

# B / D / E: TeardownHost scenarios (rtl370.bpl comes from the Studio bin folder, as in the IDE)
$env:PATH = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin;' + $env:PATH
function Invoke-Host([string]$Tag, [string]$Mode) {
  $hl = Join-Path $WorkDir "host-$Mode.log"
  $hp = Start-Process (Join-Path $WorkDir 'TeardownHost.exe') -ArgumentList $Mode -WorkingDirectory $WorkDir -NoNewWindow -PassThru `
          -RedirectStandardOutput $hl -RedirectStandardError "$hl.err"
  $null = $hp.Handle
  if (-not $hp.WaitForExit(30000)) { $hp.Kill(); Check "${Tag}: host finished within 30 s" $false }
  $h = Get-Content $hl -Raw
  $h.Trim().Split("`n") | ForEach-Object { Write-Host "  $($_.TrimEnd())" }
  Check "${Tag}: package loaded and unloaded" (($h -match 'LOADED') -and ($h -match 'UNLOADED'))
  Check "${Tag}: no access violation after the unload" ($h -notmatch 'AV at ') (($h -split "`n" | Where-Object { $_ -match 'AV at ' }) -join ' ')
  Check "${Tag}: host survived (exit 0)" (($hp.ExitCode -eq 0) -and ($h -match 'SURVIVED')) "exit=$($hp.ExitCode)"
  return $h
}
# B. unload with a live worker
$h = Invoke-Host 'B' 'thread'
Check 'B: probe image stays mapped (pinned)' ($h -match 'STILL MAPPED=Y')
# D. (v1.63 SHUT2, H2) a closure the package queued is withdrawn before the unload
$h = Invoke-Host 'D' 'queue'
Check 'D: nothing pinned, the image really unmapped' ($h -match 'STILL MAPPED=N')
# G. (v1.66 IDE-AV) an ANONYMOUS worker still blocked in package code at the unload (before E: E replaces the BPL on disk): StopOwnedThreads
#    abandons it with the module pinned, so it wakes in mapped code
$h = Invoke-Host 'G' 'anon'
Check 'G: probe image stays mapped (pinned)' ($h -match 'STILL MAPPED=Y')
# E. (v1.63 SHUT2, H3 ruled out) BPL replaced on disk while loaded: in-place overwrite refused,
#    rename + new file allowed, the loaded image keeps running (worker wakes after the unload)
$h = Invoke-Host 'E' 'replace'
Check 'E: in-place overwrite of a loaded BPL is refused' ($h -match 'OVERWRITE REFUSED=Y')
Check 'E: rename + replace succeed' (($h -match 'RENAMED=Y') -and ($h -match 'REPLACED=Y'))
# H. (v1.66 IDE-AV) static: no plugin unit starts an untracked anonymous thread
$plain = @(Get-ChildItem (Join-Path $repo 'src\delphi-plugin') -Filter *.pas | Select-String -Pattern 'TThread\.CreateAnonymousThread' |
  ForEach-Object { "$($_.Filename):$($_.LineNumber)" })
Check 'H: every plugin anonymous thread is owned (CreateOwnedAnonymousThread)' ($plain.Count -eq 0) ($plain -join ' ')

# C. ghost-text Stop with an inheriting child alive (the 08:17 field case)
$out = & { $ErrorActionPreference = 'Continue'; & (Join-Path $WorkDir 'GhostTextStopTests.exe') 2>&1 } | Out-String
$out.Trim().Split("`n") | ForEach-Object { Write-Host "  $($_.TrimEnd())" }
Check 'C: GhostTextStopTests all pass' (($LASTEXITCODE -eq 0) -and ($out -match 'RESULT pass=\d+ fail=0')) "exit=$LASTEXITCODE"

# F. (v1.63 SHUT2) diagnosable teardown: every plugin finalization that stops a thread, a child or
#    a server is bracketed in the telemetry log, so the last BEGIN with no END names where a
#    shutdown died (REPORT-1 fix 4: these seven had no line at all)
foreach ($u in 'JobQueue', 'LiveMetrics', 'StructureCache', 'CliAsync', 'ProcRun', 'OpenSourceServer', 'FanOut') {
  $src = [IO.File]::ReadAllText((Join-Path $repo "src\delphi-plugin\DragLint.Plugin.$u.pas"))
  $fin = $src.Substring([Math]::Max(0, $src.LastIndexOf("`nfinalization")))
  Check "F: $u finalization is bracketed BEGIN/END" (($fin -match "'$($u): finalization BEGIN'") -and ($fin -match "'$($u): finalization END'"))
}
# TEMP GROWTH GUARD: remove the work dir on a passing run (kept on failure as evidence)
if ($script:Fails -eq 0) { try { if (Test-Path -LiteralPath $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) } } catch { }; Write-Host 'PASS' -ForegroundColor Green; exit 0 }
Write-Host "FAIL ($script:Fails)" -ForegroundColor Red; exit 1