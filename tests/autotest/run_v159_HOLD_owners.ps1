<#
  run_v159_HOLD_owners.ps1 -- per-owner engine holds (v159 HOLD; REV-158 nits 2, 3, 4).

  1. Two holders (a build and a re-parse) do not release each other's hold:
     `ide-release --owner X` / `--resume --owner X` touch only X's hold.
  2. A hold written by a 1.58 engine (the bare engine-hold file) is honoured and
     survives an owned resume; the bare file always carries the LONGEST live
     deadline, so a 1.58 reader (an IDE that still has the 1.58 plugin loaded,
     an older VS Code extension) still sees every hold.
  3. build\stage-engine.ps1 resumes ONLY the hold it wrote. BEHAVIOUR test: the
     recovery path is driven for real (a fresh drag-lint.exe, a locked target),
     not matched as text. Positive control: the same run against a copy of
     stage-engine.ps1 with the resume call deleted must leave the hold behind.

  4. (REV-159 S3, A7) a reader holding the bare file open does not leave a stale
     hold: the writer retries, and a write that still fails changes nothing.

  Nothing real is held: LOCALAPPDATA is redirected to a work folder for this
  process and every child, and the target is a file this runner locks (no
  drag-lint process holds it, so stage-engine stands nothing down and kills
  nothing).

  Usage: pwsh -File tests\autotest\run_v159_HOLD_owners.ps1 [-Exe <drag-lint.exe>] [-Stager <stage-engine.ps1>]
#>
[CmdletBinding()]
param(
  [string] $Exe     = '',
  [string] $Stager  = '',
  [string] $WorkDir = ''
)
if (-not $Exe)     { $Exe     = "$PSScriptRoot\..\..\third_party\dll-win64\drag-lint.exe" }
if (-not $Stager)  { $Stager  = "$PSScriptRoot\..\..\build\stage-engine.ps1" }
if (-not $WorkDir) { $WorkDir = "$env:TEMP\draglint_v159_hold_owners_$PID" }
$ErrorActionPreference = 'Stop'
$Exe    = [IO.Path]::GetFullPath($Exe)
$Stager = [IO.Path]::GetFullPath($Stager)
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $s = if ($Ok) { 'PASS' } else { 'FAIL' }
  if (-not $Ok) { $script:Failed = $true }
  Write-Host ("  [{0}] {1} {2}" -f $s, $Name, $Detail)
}
function NowEpoch { [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() }

$savedLocal = $env:LOCALAPPDATA
try {
  [void][IO.Directory]::CreateDirectory($WorkDir)
  $env:LOCALAPPDATA = Join-Path $WorkDir 'appdata'
  $holdDir  = Join-Path $env:LOCALAPPDATA 'drag-lint'
  $mirror   = Join-Path $holdDir 'engine-hold'
  [void][IO.Directory]::CreateDirectory($holdDir)

  function Run([string[]]$A) {
    $out = & { $ErrorActionPreference = 'Continue'; & $Exe @A 2>&1 | ForEach-Object { "$_" } }
    [pscustomobject]@{ Out = ($out -join "`n"); Code = $LASTEXITCODE }
  }
  function Status {
    $r = Run @('ide-release', '--status', '--json')
    if ($r.Code -ne 0) { return $null }
    try { return ($r.Out | ConvertFrom-Json | ForEach-Object { $_ }) } catch { return $null }
  }
  function Owners($s) { if ($s -and $s.holds) { @($s.holds | ForEach-Object { $_.owner }) } else { @() } }
  function Clear-Holds {
    if (Test-Path -LiteralPath $holdDir) { [IO.Directory]::Delete($holdDir, $true) }
    [void][IO.Directory]::CreateDirectory($holdDir)
  }
  # What a 1.58 engine writes: one ASCII deadline in the bare file, nothing else.
  function Write-LegacyHold([int]$Secs) { [IO.File]::WriteAllText($mirror, [string]((NowEpoch) + $Secs)) }
  function Mirror-Deadline {
    if (-not (Test-Path -LiteralPath $mirror)) { return 0L }
    $d = 0L; if ([long]::TryParse(([IO.File]::ReadAllText($mirror)).Trim(), [ref]$d)) { return $d } else { return -1L }
  }

  Write-Host ''
  Write-Host "run_v159_HOLD_owners -- engine: $Exe" -ForegroundColor Cyan
  Write-Host '-- part A: per-owner holds (CLI)' -ForegroundColor Cyan

  # A1 two owners do not release each other
  Clear-Holds
  $r1 = Run @('ide-release', '--seconds', '300', '--owner', 'build-1')
  $r2 = Run @('ide-release', '--seconds', '300', '--owner', 'reparse-1')
  Check 'A1 two owned holds are written' (($r1.Code -eq 0) -and ($r2.Code -eq 0)) "$($r1.Code)/$($r2.Code) $($r1.Out)"
  $null = Run @('ide-release', '--resume', '--owner', 'build-1')
  $s = Status
  Check "A1 build-1's resume leaves reparse-1's hold" (($null -ne $s) -and $s.held -and ((Owners $s) -contains 'reparse-1') -and -not ((Owners $s) -contains 'build-1')) "held=$($s.held) owners=$((Owners $s) -join ',')"
  $null = Run @('ide-release', '--resume', '--owner', 'reparse-1')
  $s = Status
  Check 'A1 the last owner resumes: not held, no bare file left' (($null -ne $s) -and -not $s.held -and -not (Test-Path -LiteralPath $mirror)) "held=$($s.held)"

  # A2 a 1.58 hold survives an owned hold + resume
  Clear-Holds
  Write-LegacyHold 300
  $null = Run @('ide-release', '--seconds', '60', '--owner', 'build-2')
  $null = Run @('ide-release', '--resume', '--owner', 'build-2')
  $s = Status
  Check 'A2 a 1.58 hold survives an owned hold and its resume' (($null -ne $s) -and $s.held -and ($s.seconds_left -ge 250)) "held=$($s.held) left=$($s.seconds_left)"
  Check 'A2 status names it the unowned hold' ((Owners $s) -contains 'unowned') ((Owners $s) -join ',')

  # A3 the bare file carries the LONGEST live deadline (what a 1.58 reader sees)
  Clear-Holds
  Write-LegacyHold 100
  $null = Run @('ide-release', '--seconds', '600', '--owner', 'build-3')
  $d = Mirror-Deadline
  Check 'A3 the bare file is one deadline, the longest live one' ($d -ge ((NowEpoch) + 590)) "deadline-now=$($d - (NowEpoch))"
  $null = Run @('ide-release', '--resume', '--owner', 'build-3')
  $s = Status
  Check 'A3 after the owner resumes, the shorter 1.58 hold is still there' (($null -ne $s) -and $s.held -and ($s.seconds_left -le 100) -and ($s.seconds_left -ge 50)) "held=$($s.held) left=$($s.seconds_left)"

  # A4 a bare --resume clears only the unowned hold
  Clear-Holds
  Write-LegacyHold 300
  $null = Run @('ide-release', '--seconds', '200', '--owner', 'build-4')
  $null = Run @('ide-release', '--resume')
  $s = Status
  Check 'A4 a bare --resume leaves an owned hold' (($null -ne $s) -and $s.held -and ((Owners $s) -contains 'build-4') -and -not ((Owners $s) -contains 'unowned')) "held=$($s.held) owners=$((Owners $s) -join ',')"
  $md = (Mirror-Deadline) - (NowEpoch)
  Check 'A4 and the bare file now carries the owned deadline' (($md -gt 0) -and ($md -le 200)) "deadline-now=$md"

  # A5 --resume --all clears every hold
  $null = Run @('ide-release', '--seconds', '200', '--owner', 'other-5')
  $r = Run @('ide-release', '--resume', '--all')
  $s = Status
  Check 'A5 --resume --all clears every hold' (($r.Code -eq 0) -and ($null -ne $s) -and -not $s.held -and ((Owners $s).Count -eq 0) -and -not (Test-Path -LiteralPath $mirror)) "rc=$($r.Code) held=$($s.held) owners=$((Owners $s) -join ',')"

  # A6 an owner name that is not a plain token is refused, and writes nothing
  Clear-Holds
  $r = Run @('ide-release', '--seconds', '60', '--owner', '..\evil')
  Check 'A6 an invalid --owner is refused' (($r.Code -ne 0) -and -not (Test-Path -LiteralPath $mirror)) "rc=$($r.Code)"
  # positive control for A6: a valid name on the same path is accepted
  $r = Run @('ide-release', '--seconds', '60', '--owner', 'ok_name.7')
  Check 'A6 positive control: a valid --owner is accepted' (($r.Code -eq 0) -and (Test-Path -LiteralPath $mirror)) "rc=$($r.Code)"

  # A7 (REV-159 S3) a reader with the bare file open (the IDE plugin's status timer reads it deny-write)
  # must not leave a stale hold. Short read: the resume retries and lands. Long read (past the retries):
  # the resume FAILS, the owner's own hold is still there, and its retry clears everything -- the old
  # deadline is never adopted as `unowned`.
  function Start-Resume([string]$Owner, [string]$Tag) {
    $p = Start-Process -FilePath $Exe -ArgumentList @('ide-release', '--resume', '--owner', $Owner) -PassThru -NoNewWindow `
      -RedirectStandardOutput (Join-Path $WorkDir "$Tag.out") -RedirectStandardError (Join-Path $WorkDir "$Tag.err")
    $null = $p.Handle
    return $p
  }
  Clear-Holds
  $null = Run @('ide-release', '--seconds', '300', '--owner', 'hold-7')
  $fs = [IO.File]::Open($mirror, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
  $p = Start-Resume 'hold-7' 'a7a'
  Start-Sleep -Milliseconds 600
  $fs.Dispose()
  $p.WaitForExit()
  $s = Status
  Check 'A7 a resume while a reader holds the bare file briefly retries and lands' (($p.ExitCode -eq 0) -and ($null -ne $s) -and -not $s.held -and ((Owners $s).Count -eq 0)) "rc=$($p.ExitCode) held=$($s.held) owners=$((Owners $s) -join ',')"
  Clear-Holds
  $null = Run @('ide-release', '--seconds', '300', '--owner', 'hold-7')
  $fs = [IO.File]::Open($mirror, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
  $p = Start-Resume 'hold-7' 'a7b'
  Start-Sleep -Milliseconds 4000
  $fs.Dispose()
  $p.WaitForExit()
  Check 'A7 a resume blocked past its retries reports failure' ($p.ExitCode -ne 0) "rc=$($p.ExitCode)"
  $s = Status
  Check 'A7 after the failed resume the owner still holds (nothing half-applied)' (($null -ne $s) -and ((Owners $s) -contains 'hold-7') -and -not ((Owners $s) -contains 'unowned')) "owners=$((Owners $s) -join ',')"
  $r = Run @('ide-release', '--resume', '--owner', 'hold-7')
  $s = Status
  Check 'A7 the retried resume clears the hold (no unowned adoption)' (($r.Code -eq 0) -and ($null -ne $s) -and -not $s.held -and ((Owners $s).Count -eq 0) -and -not (Test-Path -LiteralPath $mirror)) "rc=$($r.Code) held=$($s.held) owners=$((Owners $s) -join ',')"
  # A8 (v160 RACE, the REV-159 S3 residual) an owner SHORTENING its own longest hold while a reader blocks the bare
  # file past the retries: the call fails, and the old longer deadline must not turn into an `unowned` hold (1.59
  # wrote the owner file first, so the bare file was left LONGER than every owned deadline and got adopted).
  Clear-Holds
  $null = Run @('ide-release', '--seconds', '300', '--owner', 'hold-8')
  $fs = [IO.File]::Open($mirror, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
  $p = Start-Process -FilePath $Exe -ArgumentList @('ide-release', '--seconds', '60', '--owner', 'hold-8') -PassThru -NoNewWindow `
    -RedirectStandardOutput (Join-Path $WorkDir 'a8.out') -RedirectStandardError (Join-Path $WorkDir 'a8.err')
  $null = $p.Handle
  Start-Sleep -Milliseconds 4000
  $fs.Dispose()
  $p.WaitForExit()
  Check 'A8 a shortening hold blocked past its retries reports failure' ($p.ExitCode -ne 0) "rc=$($p.ExitCode)"
  $s = Status
  Check 'A8 after the failed shortening the owner holds its OLD deadline, nothing unowned' (($null -ne $s) -and ((Owners $s) -contains 'hold-8') -and -not ((Owners $s) -contains 'unowned') -and ($s.seconds_left -ge 250)) "owners=$((Owners $s) -join ',') left=$($s.seconds_left)"
  $r = Run @('ide-release', '--seconds', '60', '--owner', 'hold-8')
  $s = Status
  Check 'A8 the retried shortening lands: one owner, the short deadline, in the bare file too' (($r.Code -eq 0) -and ($null -ne $s) -and ((Owners $s).Count -eq 1) -and ($s.seconds_left -le 60) -and (((Mirror-Deadline) - (NowEpoch)) -le 60)) "rc=$($r.Code) owners=$((Owners $s) -join ',') left=$($s.seconds_left)"
  # A8b a LENGTHENING hold blocked the same way also fails, and leaves no unowned hold either
  $null = Run @('ide-release', '--resume', '--all')
  $null = Run @('ide-release', '--seconds', '60', '--owner', 'hold-8')
  $fs = [IO.File]::Open($mirror, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
  $p = Start-Process -FilePath $Exe -ArgumentList @('ide-release', '--seconds', '300', '--owner', 'hold-8') -PassThru -NoNewWindow `
    -RedirectStandardOutput (Join-Path $WorkDir 'a8c.out') -RedirectStandardError (Join-Path $WorkDir 'a8c.err')
  $null = $p.Handle
  Start-Sleep -Milliseconds 4000
  $fs.Dispose()
  $p.WaitForExit()
  $s = Status
  Check 'A8b a blocked lengthening fails and adopts nothing' (($p.ExitCode -ne 0) -and ($null -ne $s) -and ((Owners $s) -contains 'hold-8') -and -not ((Owners $s) -contains 'unowned')) "rc=$($p.ExitCode) owners=$((Owners $s) -join ',')"
  Write-Host '-- part B: stage-engine.ps1 resumes only the hold it wrote (behaviour)' -ForegroundColor Cyan
  # A fresh engine and a deploy folder, both able to RUN (the DLLs are hard links, not copies).
  $exeDir = Split-Path -Parent $Exe
  function New-EngineDir([string]$Dir, [switch]$WithExe) {
    [void][IO.Directory]::CreateDirectory($Dir)
    foreach ($n in 'sqlite3.dll', 'tree-sitter.dll', 'tree-sitter-delphi13.dll', 'tree-sitter-dfm.dll') {
      $s = Join-Path $exeDir $n
      if (Test-Path -LiteralPath $s) { New-Item -ItemType HardLink -Path (Join-Path $Dir $n) -Target $s | Out-Null }
    }
    if ($WithExe) { New-Item -ItemType HardLink -Path (Join-Path $Dir 'drag-lint.exe') -Target $Exe | Out-Null }
  }
  $freshDir = Join-Path $WorkDir 'fresh'
  New-EngineDir $freshDir -WithExe
  $fresh = Join-Path $freshDir 'drag-lint.exe'

  # Mutant: the same stager with its resume CALL deleted (the function definition stays).
  $mutantDir = Join-Path $WorkDir 'mutant\build'
  [void][IO.Directory]::CreateDirectory($mutantDir)
  $mutant = Join-Path $mutantDir 'stage-engine.ps1'
  $stText = [IO.File]::ReadAllText($Stager)
  $mText  = [regex]::Replace($stText, '(?m)^\s*Resume-EngineHold\s*$', '')
  [IO.File]::WriteAllText($mutant, $mText)
  Check 'B0 the mutant differs from the stager (a resume call line was deleted)' ($mText -ne $stText) ''

  $script:Run = 0
  function Invoke-RecoveryStage([string]$Script) {
    $script:Run++
    $deploy = Join-Path $WorkDir ("deploy-{0}" -f $script:Run)
    New-EngineDir $deploy
    $target = Join-Path $deploy 'drag-lint.exe'
    [IO.File]::WriteAllText($target, 'OLD')
    # Lock it the way a running image does; this runner is not a drag-lint process, so nothing is killed.
    $stream = [IO.File]::Open($target, 'Open', 'ReadWrite', 'None')
    $job = Start-Job -ScriptBlock {
      param($p, $f, $t, $la)
      $env:LOCALAPPDATA = $la
      & { $ErrorActionPreference = 'Continue'; pwsh -NoProfile -File $p -FreshExe $f -Target $t -TimeoutSec 20 -HoldSeconds 300 2>&1 | ForEach-Object { "$_" } }
      "STAGE_EXIT=$LASTEXITCODE"
    } -ArgumentList $Script, $fresh, $target, $env:LOCALAPPDATA
    $early = @(); $until = (Get-Date).AddSeconds(40)
    # Release once the stager has written its hold (its next line), so the recovery path is certain.
    while (((Get-Date) -lt $until) -and ($job.State -eq 'Running')) {
      $early += @(Receive-Job $job)
      if (($early -join "`n") -match 'hold off for|could not write the engine hold') { break }
      Start-Sleep -Milliseconds 200
    }
    $stream.Close(); $stream.Dispose()
    $null = Wait-Job $job -Timeout 60
    $out = (@($early) + @(Receive-Job $job)) -join "`n"
    Remove-Job $job -Force -ErrorAction SilentlyContinue
    $staged = (Get-Item -LiteralPath $target).Length -gt 1000
    [pscustomobject]@{ Out = $out; Staged = $staged; Recovered = ($out -match 'staged after recovery') }
  }

  # B1 no hold before: the stage leaves none behind
  Clear-Holds
  $b = Invoke-RecoveryStage $Stager
  Check 'B1 the recovery path ran and staged' ($b.Recovered -and $b.Staged) (($b.Out -replace '\s+', ' '))
  $s = Status
  Check 'B1 no hold is left after a successful recovery' (($null -ne $s) -and -not $s.held -and ((Owners $s).Count -eq 0)) "held=$($s.held) owners=$((Owners $s) -join ',')"

  # B2 another owner's hold (a re-parse) survives the stage
  Clear-Holds
  $null = Run @('ide-release', '--seconds', '900', '--owner', 'reparse-b2')
  $b = Invoke-RecoveryStage $Stager
  $s = Status
  Check 'B2 the recovery path ran' $b.Recovered ''
  Check "B2 the re-parse's hold survives the stage's resume" (($null -ne $s) -and $s.held -and ($s.seconds_left -ge 800) -and ((Owners $s) -contains 'reparse-b2')) "held=$($s.held) left=$($s.seconds_left) owners=$((Owners $s) -join ',')"
  Check 'B2 and the stage left no hold of its own' (@(Owners $s | Where-Object { $_ -ne 'reparse-b2' }).Count -eq 0) ((Owners $s) -join ',')

  # B3 a 1.58 hold (the owner's `ide-release --seconds 900` from an old engine) survives the stage
  Clear-Holds
  Write-LegacyHold 900
  $b = Invoke-RecoveryStage $Stager
  $s = Status
  Check 'B3 the recovery path ran' $b.Recovered ''
  Check 'B3 a 1.58 hold survives the stage' (($null -ne $s) -and $s.held -and ($s.seconds_left -ge 800)) "held=$($s.held) left=$($s.seconds_left)"

  # B4 positive control: with the resume call deleted, the stage's hold is left behind -- B1 can fail
  Clear-Holds
  $b = Invoke-RecoveryStage $mutant
  $s = Status
  Check 'B4 positive control: the mutant ran the recovery path' $b.Recovered ''
  Check 'B4 positive control: without the resume call a hold is left behind' (($null -ne $s) -and $s.held) "held=$($s.held)"
} finally {
  $env:LOCALAPPDATA = $savedLocal
  try { [IO.Directory]::Delete($WorkDir, $true) } catch { Write-Host "  work dir not removed: $($_.Exception.Message)" }
}
Write-Host ''
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
