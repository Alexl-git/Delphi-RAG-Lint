<#
  run_v158_RC_fresh_hold.ps1 -- reparse-libraries -Fresh moves a library that an
  editor holds open, by asking it to let go first (v158 RC-4).

  On 2026-11-29 00:5x a VS Code language server held both library files (Restart
  Manager) and -Fresh refused: `ide-release` reached only the Delphi IDE plugin.
  tools\reparse-fresh-move.ps1 Move-LibraryAside now writes the engine hold,
  retries the move while the holders stand down, and clears the hold after.

  FAKE library files only, in a scratch folder named after this process; the
  hold sentinel is redirected there through LOCALAPPDATA, so the real IDE and
  VS Code are never held. A holder process stands in for the editor: it keeps
  the fake DB open (no FILE_SHARE_DELETE, like SQLite) and closes it once it
  sees an active hold -- or never, for the negative case.

  Usage: pwsh -File tests\autotest\run_v158_RC_fresh_hold.ps1 [-Exe <drag-lint.exe>]
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_v158_fresh_hold_$PID"
)
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL'; $script:Failed = $true }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d)
}
$savedLocal = $env:LOCALAPPDATA
try {
  [void][IO.Directory]::CreateDirectory($WorkDir)
  $env:LOCALAPPDATA = Join-Path $WorkDir 'appdata'
  [void][IO.Directory]::CreateDirectory($env:LOCALAPPDATA)
  $sentinel = Join-Path $env:LOCALAPPDATA 'drag-lint\engine-hold'
  . "$PSScriptRoot\..\..\tools\reparse-fresh-move.ps1"

  function New-FakeLibrary([string]$name) {
    $db = Join-Path $WorkDir "$name.sqlite"
    [IO.File]::WriteAllText($db, 'fake library')
    [IO.File]::WriteAllText("$db-wal", 'fake wal')
    return $db
  }
  # A stand-in editor: holds $db open; with -Honour it lets go once a hold is active.
  function Start-Holder([string]$db, [switch]$Honour, [int]$MaxSec = 40) {
    $ready = "$db.holding"
    $code = @'
param($db, $sentinel, $honour, $maxSec, $ready)
$fs = [IO.File]::Open($db, 'Open', 'ReadWrite', 'ReadWrite')
[IO.File]::WriteAllText($ready, 'x')
$t0 = Get-Date
while (((Get-Date) - $t0).TotalSeconds -lt $maxSec) {
  if ($honour -eq 'yes' -and (Test-Path -LiteralPath $sentinel)) {
    $d = 0L
    if ([long]::TryParse(([IO.File]::ReadAllText($sentinel)).Trim(), [ref]$d) -and $d -gt [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) { break }
  }
  Start-Sleep -Milliseconds 200
}
$fs.Dispose()
'@
    $scriptFile = Join-Path $WorkDir ("holder-{0}.ps1" -f [IO.Path]::GetFileNameWithoutExtension($db))
    [IO.File]::WriteAllText($scriptFile, $code)
    $h = if ($Honour) { 'yes' } else { 'no' }
    $p = Start-Process pwsh -ArgumentList @('-NoProfile', '-File', $scriptFile, $db, $sentinel, $h, $MaxSec, $ready) -PassThru -WindowStyle Hidden; $null = $p.Handle
    $t0 = Get-Date
    while (-not (Test-Path -LiteralPath $ready) -and ((Get-Date) - $t0).TotalSeconds -lt 20) { Start-Sleep -Milliseconds 100 }
    return $p
  }

  Write-Host ''
  Write-Host 'run_v158_RC_fresh_hold -- -Fresh asks the holders of a library to let go' -ForegroundColor Cyan

  # (a) nobody holds it: moved at once, no hold written
  $a = New-FakeLibrary 'library-A'
  $ra = Move-LibraryAside -LibraryDb $a -Engine $Exe -WaitSec 10
  Check '(a) unheld: moved' ($ra.Moved -and (Test-Path "$a.before-fresh") -and (Test-Path "$a.before-fresh-wal") -and -not (Test-Path $a)) $ra.Error
  Check '(a) unheld: no hold was written' (-not $ra.Held -and -not (Test-Path $sentinel))

  # (b) an editor that honours the hold: moved after it lets go; the hold is cleared after
  $b = New-FakeLibrary 'library-B'
  $hb = Start-Holder $b -Honour
  $probe = $null; try { [IO.File]::Move($b, "$b.probe"); $probe = 'moved' } catch { $probe = 'refused' }
  if ($probe -eq 'moved') { [IO.File]::Move("$b.probe", $b) }
  Check '(b) positive control: the holder blocks a plain move' ($probe -eq 'refused') $probe
  $rb = Move-LibraryAside -LibraryDb $b -Engine $Exe -WaitSec 30
  Check '(b) held, honoured: moved' ($rb.Moved -and (Test-Path "$b.before-fresh") -and (Test-Path "$b.before-fresh-wal") -and -not (Test-Path $b)) $rb.Error
  Check '(b) a hold was written' $rb.Held
  Check '(b) and cleared after the move' (-not (Test-Path $sentinel))
  try { $hb.WaitForExit(10000) | Out-Null } catch { }

  # (c) a holder that never lets go: refused, nothing half-moved, the hold cleared
  $c = New-FakeLibrary 'library-C'
  $hc = Start-Holder $c -MaxSec 20
  $rc = Move-LibraryAside -LibraryDb $c -Engine $Exe -WaitSec 4
  Check '(c) held, ignored: refused' (-not $rc.Moved -and $rc.Error -ne '') $rc.Error
  Check '(c) nothing half-moved' ((Test-Path $c) -and (Test-Path "$c-wal") -and -not (Test-Path "$c.before-fresh") -and -not (Test-Path "$c.before-fresh-wal"))
  Check '(c) the hold was cleared' (-not (Test-Path $sentinel))
  # Kill only asks: wait until the process is gone, or its file still blocks the clean-up below (left the work dir in the 1.69.1 battery)
  try { $hc.Kill(); $hc.WaitForExit(10000) | Out-Null } catch { }

  # (d) reparse-libraries.ps1 -Fresh uses it (not its own one-shot move)
  $src = [IO.File]::ReadAllText("$PSScriptRoot\..\..\tools\reparse-libraries.ps1")
  Check '(d) reparse-libraries -Fresh calls Move-LibraryAside' ($src -match 'Move-LibraryAside\s+-LibraryDb')
} finally {
  $env:LOCALAPPDATA = $savedLocal
  # INT v158: leave nothing behind (tests\autotest\run_battery_temp_growth_guard.ps1 failed the battery on two leftovers).
  try { [IO.Directory]::Delete($WorkDir, $true) } catch { Write-Host "  work dir not removed: $($_.Exception.Message)" }
}
Write-Host ''
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
