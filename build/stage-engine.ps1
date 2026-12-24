<#
  stage-engine.ps1 -- the RECOVERY path for staging drag-lint.exe.

  build_draglint_win64.bat copies the freshly linked exe over the deployed one
  and, until now, gave up with:

      ERROR: failed to stage ...\third_party\dll-win64\drag-lint.exe

  That message names the FILE and not the HOLDER, which is why the real cause
  took several rebuild cycles to identify: a running process holds an EXECUTE
  LOCK on its own image, and the Delphi plugin spawns drag-lint.exe as a
  long-lived LSP child. So an IDE that is merely OPEN blocks the deploy -- the
  compile having succeeded moments earlier, which makes it read as something
  else entirely.

  WHY KILLING ALONE DOES NOT WORK
  -------------------------------
  Both clients respawn the server within about a second of it dying, so
  kill-then-copy loses the race. Measured against VS Code on 2026-08-27: it
  took a kill-loop running for the DURATION of the build to stage cleanly.

  So this does BOTH, in this order:

    1. writes the engine-hold sentinel (via the freshly built exe, which is
       not locked) so the IDE plugin will not RESPAWN;
    2. kills the processes actually running the target image;
    3. retries the copy with a short backoff.

  Step 1 is what makes step 2 stick. Neither works alone.

  WHY IT KILLS BY IMAGE PATH, NOT BY NAME
  ---------------------------------------
  Since extension v1.4 the VS Code client runs a PRIVATE COPY of the engine
  from its globalStorage, so a drag-lint.exe in the process list is not
  necessarily holding the file being staged. Killing by name would take down a
  VS Code session for no reason. Only processes whose ExecutablePath IS the
  target are holders, and only those are killed.

  IT REPORTS WHAT IT DID
  ----------------------
  Every holder is named -- PID and command line -- whether or not the recovery
  succeeds. The whole defect this addresses was a message that did not say who
  was to blame; replacing it with a recovery that also says nothing would fix
  half of it.

  Exit code: 0 when the file is staged, 1 when it is not.
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)] [string] $FreshExe,
  [Parameter(Mandatory = $true)] [string] $Target,
  [int] $TimeoutSec = 45,
  [int] $HoldSeconds = 120,
  [int] $StandDownWaitSec = 30,
  # Narrows the channel-first stop further, to engines holding this database. The stop always addresses
  # only engines that run FROM THE TARGET FOLDER (2.6): they alone can hold the file being staged.
  [string] $StandDownDb = '',
  # LENG v158: the fresh build's tool exes are refreshed in the deployed folder when newer (default: beside -FreshExe).
  [string] $ToolsSourceDir = ''
)
$ErrorActionPreference = 'Stop'

# NORMALISE BOTH PATHS BEFORE ANYTHING COMPARES THEM.
#
# The caller is build_draglint_win64.bat, whose %ROOT% is "%~dp0.." -- so
# $Target arrives as
#     C:\Projects\Delphi-RAG-lint\build\..\third_party\dll-win64\drag-lint.exe
# while Win32_Process.ExecutablePath is always the canonical
#     C:\Projects\Delphi-RAG-lint\third_party\dll-win64\drag-lint.exe
#
# Copy-Item happily resolves the first form, so the ordinary path worked and
# hid this completely. Only the holder comparison broke -- `-ieq` between those
# two strings is never true -- which made Get-Holders return EMPTY every single
# time, on 2026-08-27 against a VS Code LSP child that was demonstrably running
# that exact image. The script then reported "the lock is something else",
# killed nothing, and burned the full 45-second timeout.
#
# That is worse than the message it replaced: the old one merely failed to name
# the holder, this one asserted there wasn't one. GetFullPath, not Resolve-Path
# -- the target may legitimately not exist yet on a first deploy.
$Target   = [System.IO.Path]::GetFullPath($Target)
$FreshExe = [System.IO.Path]::GetFullPath($FreshExe)

# WHO IS ASKED TO STAND DOWN: engines whose exe is in the target folder, nobody else. Until 2.6 this was every
# engine of the user, and the 2.5.0 deploy (2026-12-24) ended three index runs of private engine copies in other
# folders. A fresh exe older than 2.6 refuses --exe-dir (Unknown argument) and asks nobody; the holders are then
# handled by image path below, as for an engine without a channel. NEVER fall back to an unscoped stop here.
# @(...) keeps this an array: splatting a scalar string passes it character by character.
$StandDownScope = @('--exe-dir'; [System.IO.Path]::GetDirectoryName($Target); if ($StandDownDb) { '--db'; $StandDownDb })

# The image name being staged (drag-lint.exe, drag-lint-switch.exe, ...): holders
# are matched on it, and the engine-only ide-release hold-off runs only for the engine.
$ImageName = [System.IO.Path]::GetFileName($Target)

function Try-Copy {
  try { Copy-Item -LiteralPath $FreshExe -Destination $Target -Force -ErrorAction Stop; return $true }
  catch { return $false }
}

# LENG v158: the deploy used to refresh drag-lint.exe ONLY; drag-lint-config.exe and drag_lint_graph.exe sat stale
# in the deployed folder for weeks (10/18, 11/10). Refresh each tool exe the fresh build has NEWER (never downgrade,
# never fail the stage over a tool: a locked tool is reported and skipped).
function Update-ToolExes {
  if ($ImageName -ine 'drag-lint.exe') { return }
  # Where each tool is BUILT: drag-lint-config.exe = src\config\Win64\<Config> (src\config\drag-lint-config.dproj; <Config> is the
  # leaf of the engine's own output dir, Debug/Release). drag_lint_graph.exe has NO build in this repo (only deploy-staged.bat and the
  # installer reference it), so it is refreshed only from -ToolsSourceDir or beside -FreshExe when someone drops a newer one there.
  $repoRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
  $cfg = Split-Path -Leaf (Split-Path -Parent $FreshExe)
  $srcDirs = @(); if ($ToolsSourceDir) { $srcDirs += [System.IO.Path]::GetFullPath($ToolsSourceDir) }
  $srcDirs += (Split-Path -Parent $FreshExe), (Join-Path $repoRoot ("src\config\Win64\" + $cfg))
  # v160 VIEWHOST: the chart viewer host (src\tools\view-host\drag-lint-view.dproj) and the WebView2 loader it needs
  # beside it (spec 3.3 rule 3; checked in under third_party\webview2\x64, never taken from PATH).
  $srcDirs += (Join-Path $repoRoot ("src\tools\view-host\Win64\" + $cfg)), (Join-Path $repoRoot 'third_party\webview2\x64')
  $dstDir = Split-Path -Parent $Target
  foreach ($n in 'drag-lint-config.exe', 'drag_lint_graph.exe', 'drag-lint-view.exe', 'WebView2Loader.dll') {
    $s = @($srcDirs | ForEach-Object { Join-Path $_ $n } | Where-Object { Test-Path -LiteralPath $_ } | Sort-Object { (Get-Item -LiteralPath $_).LastWriteTimeUtc } -Descending | Select-Object -First 1)[0]
    if (-not $s) { continue }
    $d = Join-Path $dstDir $n
    if (-not (Test-Path -LiteralPath $s)) { continue }
    if ((Test-Path -LiteralPath $d) -and ((Get-Item -LiteralPath $s).LastWriteTimeUtc -le (Get-Item -LiteralPath $d).LastWriteTimeUtc)) { continue }
    try { Copy-Item -LiteralPath $s -Destination $d -Force -ErrorAction Stop; Write-Host ("  refreshed tool exe {0}" -f $n) }
    catch { Write-Host ("  could not refresh tool exe {0}: {1}" -f $n, $_.Exception.Message) -ForegroundColor Yellow }
  }
}

# INT v158 (RC QUESTIONS item 4, option b): the recovery path wrote a HoldSeconds engine hold; once the stage succeeded the
# hold has no purpose, and left running it mutes the VS Code extension (it obeys every hold) and the RAD plugin for up to
# HoldSeconds. Resume it. Only the RECOVERY path calls this: the ordinary path wrote no hold, and resuming there could clear
# a hold that reparse-libraries -Fresh is holding on purpose.
#
# v159 HOLD (REV-158 nits 2 + 3): the hold is written under THIS run's own owner name and only that owner's hold is
# resumed -- never one a re-parse, a deploy or the owner holds (a bare `--resume` cleared all of them up to 1.58).
# Nothing is resumed when step 1 wrote no owned hold: a non-PE -FreshExe (skipped), a failed write, or a fresh exe
# older than --owner, whose fallback hold is unowned and lapses on its own after HoldSeconds.
$HoldOwner   = "stage-engine-$PID"
$holdWritten = $false
function Resume-EngineHold {
  if (-not $script:holdWritten) { return }
  try {
    & $FreshExe ide-release --resume --owner $HoldOwner 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) { Write-Host ("  engine hold of {0} resumed (the stage succeeded; other holders keep theirs)" -f $HoldOwner) }
    else { Write-Host ("  could not resume the engine hold of {0} (exit {1}); it lapses after {2}s" -f $HoldOwner, $LASTEXITCODE, $HoldSeconds) -ForegroundColor Yellow }
  } catch { Write-Host "  could not resume the engine hold: $($_.Exception.Message)" -ForegroundColor Yellow }
}
# The ordinary path: nothing holds it and this is one copy.
if (Try-Copy) { Update-ToolExes; exit 0 }

Write-Host ''
Write-Host 'drag-lint: staging blocked -- the target is locked. Diagnosing.' -ForegroundColor Yellow

function Get-Holders {
  # ExecutablePath is the authoritative "is this process running THAT file".
  # A name match would also catch the VS Code client, which since extension
  # v1.4 runs its own private copy and is not a holder.
  @(Get-CimInstance Win32_Process -Filter "Name='$ImageName'" -ErrorAction SilentlyContinue |
      Where-Object { $_.ExecutablePath -and ($_.ExecutablePath -ieq $Target) })
}

$holders = Get-Holders
if ($holders.Count -eq 0) {
  # Locked, but not by a drag-lint process. Antivirus, a backup agent, an
  # indexer or Explorer's thumbnailer can all do this. Say so rather than
  # implying the IDE is at fault -- and retry, because most of those are
  # transient.
  Write-Host '  no drag-lint.exe is running that image; the lock is something else' -ForegroundColor Yellow
  Write-Host '  (antivirus, a backup agent or an indexer will usually let go within seconds)'
} else {
  foreach ($h in $holders) {
    Write-Host ("  holder: PID {0}  {1}" -f $h.ProcessId, $h.CommandLine) -ForegroundColor Yellow
  }
}

# True when APath starts with the 'MZ' signature every Windows executable has.
# Launching anything else named .exe does not merely fail: Windows puts up a
# MODAL "Unsupported 16-Bit Application" box that waits for a click, whatever
# try/catch the caller has. tests\autotest\run_engine_hold.ps1 stages a text
# file named fresh.exe, and each battery run left one such box on screen.
function Test-PeImage([string] $APath) {
  try {
    $fs = [System.IO.File]::OpenRead($APath)
    try {
      $b = New-Object byte[] 2
      return ($fs.Read($b, 0, 2) -eq 2) -and ($b[0] -eq 0x4D) -and ($b[1] -eq 0x5A)
    } finally { $fs.Dispose() }
  } catch { return $false }
}

# 1 -- stop the RESPAWN before stopping the process, or the kill loses the race.
if ((Test-Path -LiteralPath $FreshExe) -and -not (Test-PeImage $FreshExe)) {
  Write-Host "  skipped the engine hold: $FreshExe is not an executable image (no MZ header)" -ForegroundColor Yellow
} elseif ((Test-Path -LiteralPath $FreshExe) -and ($ImageName -ieq 'drag-lint.exe')) {
  try {
    & $FreshExe ide-release --seconds $HoldSeconds --owner $HoldOwner 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) { $holdWritten = $true }
    else {
      # A fresh exe older than v159 refuses --owner (Unknown argument, exit 3): write the bare hold it knows. It is
      # not owned by this run, so it is never resumed here; it lapses after HoldSeconds.
      & $FreshExe ide-release --seconds $HoldSeconds 2>$null | Out-Null
    }
    Write-Host ("  asked the IDE plugin to hold off for {0}s (it respawns on its own afterwards)" -f $HoldSeconds)
  } catch {
    Write-Host "  could not write the engine hold: $($_.Exception.Message)" -ForegroundColor Yellow
  }
}

# 1a -- CHANNEL FIRST (DEC-13, owner 2026-10-28): ask the engines running from the target folder to stand
# down CLEANLY through the control channel before anything is killed. lsp, cycles --fix,
# index (single root, --project, --all) and lint-all all listen; an index run stops
# between files with its database consistent and the same command resumes. `--wait`
# gives a busy engine time to reach a safe point; one that does not comply is left to
# 1b (an indexer) or 2 (the last resort). Engines older than the channel have no pipe
# and fall through exactly as before.
if ($holders.Count -gt 0 -and (Test-Path -LiteralPath $FreshExe) -and ($ImageName -ieq 'drag-lint.exe')) {
  try {
    $sd = (& $FreshExe stop-now @StandDownScope --wait $StandDownWaitSec 2>&1 | Out-String).Trim()
    if ($LASTEXITCODE -eq 3) { Write-Host '  the fresh engine is older than 2.6 and knows no --exe-dir: no engine was asked' -ForegroundColor Yellow }
    Write-Host ("  asked the running engines to stand down (stop-now {0} --wait {1}):" -f ($StandDownScope -join ' '), $StandDownWaitSec)
    foreach ($ln in ($sd -split "`r?`n")) { if ($ln) { Write-Host ("    " + $ln) } }
  } catch {
    Write-Host "  channel stop failed: $($_.Exception.Message)" -ForegroundColor Yellow
  }
  # The exiting reply is sent BEFORE the process is gone: give the stood-down engines a moment to leave.
  $leaveBy = (Get-Date).AddSeconds($(if ($sd -match 'exiting') { 15 } else { 0 }))
  do { $holders = Get-Holders; if ($holders.Count -eq 0) { break }; Start-Sleep -Milliseconds 250 } while ((Get-Date) -lt $leaveBy)
  if ($holders.Count -eq 0) { Write-Host '  every holder stood down through the channel; nothing was killed' -ForegroundColor Green }
}
# 1b -- REFUSE TO KILL AN INDEXING RUN. A holder whose command line is an
# `index` invocation is not an editor waiting to respawn: it is a scan that can
# be hours deep, and a full `index --all` after an extractor bump is a FIVE HOUR
# job. Killing one to save a twelve-second build trades the expensive thing for
# the cheap one.
#
# This happened, which is why the guard exists: on 2026-08-30 a routine rebuild
# during the 1.9.0-alpha reindex hit this path, "recovered" in 3 attempts, and
# destroyed the run -- the build reported success and nothing mentioned the
# reindex at all. The banner's "they are resumable, killing them is safe" is
# true of the WORKERS and false of the intent.
#
# Deliberately NOT overridable by a flag. A build that wants the exe staged
# during an index run should wait, or run against src\cli\Win64\Debug\ --
# every autotest runner takes -Exe, so nothing actually needs the deploy.
$indexers = @($holders | Where-Object { $_.CommandLine -match '(^|\s)index(\s|$)' })
if ($indexers.Count -gt 0) {
  Write-Host ''
  Write-Host 'drag-lint: REFUSING to stage -- an INDEXING run holds the engine.' -ForegroundColor Red
  foreach ($h in $indexers) {
    Write-Host ("  PID {0}  {1}" -f $h.ProcessId, $h.CommandLine) -ForegroundColor Red
  }
  Write-Host ''
  Write-Host '  Killing these would discard the scan, which after an extractor bump is'
  Write-Host '  a ~5 hour job. The compile ABOVE this succeeded; only the deploy is'
  Write-Host '  refused. Either wait for the index run to finish, or test against the'
  Write-Host '  build that already exists and is not held:'
  Write-Host ''
  Write-Host ("    {0}" -f $FreshExe) -ForegroundColor Cyan
  Write-Host ''
  Write-Host '  (every tests/autotest runner takes -Exe, so no deploy is needed to run them)'
  exit 3
}

# 2 -- now the holders can be stopped without immediately coming back.
foreach ($h in $holders) {
  try { Stop-Process -Id $h.ProcessId -Force -ErrorAction Stop; Write-Host ("  stopped PID {0}" -f $h.ProcessId) }
  catch { Write-Host ("  could not stop PID {0}: {1}" -f $h.ProcessId, $_.Exception.Message) -ForegroundColor Yellow }
}

# 3 -- retry. A handle can outlive its process by a moment, and a non-drag-lint
# holder needs time to let go on its own.
$deadline = (Get-Date).AddSeconds($TimeoutSec)
$attempt = 0
while ((Get-Date) -lt $deadline) {
  $attempt++
  Start-Sleep -Milliseconds 250
  if (Try-Copy) {
    Write-Host ("OK: staged after recovery ({0} attempt(s))" -f $attempt) -ForegroundColor Green
    Update-ToolExes
    Resume-EngineHold
    exit 0
  }
}

Write-Host ''
Write-Host "ERROR: still could not stage $Target after ${TimeoutSec}s" -ForegroundColor Red
$still = Get-Holders
if ($still.Count) {
  foreach ($h in $still) { Write-Host ("  still held by PID {0}  {1}" -f $h.ProcessId, $h.CommandLine) -ForegroundColor Red }
  Write-Host '  close the Delphi IDE (or that process) and build again.' -ForegroundColor Red
} else {
  Write-Host '  no drag-lint process holds it; suspect antivirus, a backup agent or an indexer.' -ForegroundColor Red
  Write-Host '  Windows can name the holder: Resource Monitor > CPU > Associated Handles, search for drag-lint.exe' -ForegroundColor Red
}
exit 1
