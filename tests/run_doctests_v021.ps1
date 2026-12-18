# dl:serial: build_fixture_exe.bat compiles T2..T7 with dcc64 and copies the engine DLLs into the shared tests\fixtures folder -- under -Jobs it races the other fixture runners
<#
  run_doctests_v021.ps1 -- makes the legacy `.bat` doctest suite visible to the
  battery.

  WHY THIS FILE EXISTS. tests\run_battery.ps1 discovers runners by FILENAME
  PATTERN (`run_*.ps1`, recursive). tests\run_v021_doctests.bat is named
  `run_*` but is a `.bat`, so it -- and the 27 fixtures it stitches together --
  were never enumerated, never skipped, never reported. Not a gap anyone chose:
  a gap the discovery mechanism creates silently.

  WHAT THAT COST, concretely. `resolve-uses` shipped a user-visible multi-DB
  defect while carrying a fixture in this very folder. And every one of these
  fixtures hard-coded `third_party\dll\drag-lint.exe` -- the RETIRED Win32 build,
  which still exists and still reports the same version string as the current
  Win64 one. Run as they stood, 15 of 27 sections FAILED; repointed at the
  current engine, ALL 27 PASS. The tests were never rotten. They were aimed at a
  dead binary and nobody could see them fail.

  WHAT THIS DOES NOT COVER. v021 is a strict superset of the v016-v020 drivers
  (verified by comparing their fixture lists), so those are redundant and were
  deleted. But ~34 further fixtures -- T27 through T65, plus T_resolve_uses --
  are called by NO driver at all and remain unassessed; many are IDE-form tests
  (hover/completion/signature/refactor forms, keyboard, notifier, registry
  colours) that cannot run headless. See
  docs\INBOX-68-bat-tests-are-invisible-to-the-battery.md.

  THE POSITIVE CONTROL IS THE SECTION COUNT. The driver is a chain of
  `call ... || set FAILED=1`; if its fixture list were emptied, or every `call`
  silently did nothing, it would still exit 0. Asserting the number of sections
  that actually announced themselves is what stops this wrapper from becoming a
  green light for an empty suite -- which is precisely the failure mode that let
  the .bat suite rot invisibly in the first place.

  Usage: pwsh -File tests/run_doctests_v021.ps1 [-Exe <path>]   (default: DRAGLINT_EXE, else this tree's engine)
  The engine reaches every fixture through EXE, the compiled T27 LSP client included (it used to
  spawn ..\..\third_party\dll-win64\drag-lint.exe, which a worktree does not have).
#>
[CmdletBinding()]
param(
  # Honoured because every fixture now reads `if not defined EXE set EXE=...`,
  # so the battery can point the whole suite at a specific build.
  [string]$Exe = ''
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = & "$PSScriptRoot\autotest\lib\RunnerDefaultExe.ps1" }   # 1.70.1 DOCFIX: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build (as the other runners)
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}

# The driver stitches 27 sections. Pinned, not derived from the driver's own
# text: deriving it would make an emptied driver agree with itself.
$ExpectedSections = 27

$driver = Join-Path $PSScriptRoot 'run_v021_doctests.bat'
if (-not (Test-Path $driver)) { Write-Host "FATAL: driver not found: $driver" -ForegroundColor Red; exit 2 }
if (-not (Test-Path $Exe))    { Write-Host "FATAL: exe not found: $Exe"       -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path

$log = Join-Path $env:TEMP ("drag-lint-doctests-v021-{0}.log" -f $PID)
$env:EXE = $Exe   # every fixture defers to a pre-set EXE
# T2..T7 link the engine units, and DRagLint.Storage.SQLite reaches tree-sitter,
# so a freshly built T7_storage.exe imports tree-sitter.dll and dies with
# 0xC0000135 (DLL not found) unless the engine's own folder is on PATH.
# prepare_battery.ps1 rebuilds them; the stale May-2026 exes never imported it.
$env:PATH = (Split-Path $Exe -Parent) + ';' + $env:PATH

Write-Host 'Running the legacy .bat doctest chain against the current engine' -ForegroundColor Cyan
$p = Start-Process -FilePath 'cmd.exe' -ArgumentList '/c', $driver `
                   -Wait -NoNewWindow -PassThru `
                   -RedirectStandardOutput $log -RedirectStandardError "$log.err"; $null = $p.Handle
$out = @(if (Test-Path $log) { Get-Content $log } else { @() })
Remove-Item Env:\EXE -ErrorAction SilentlyContinue

$sections = @($out | Where-Object { $_ -match '^=== T\d+' })
# A fixture that `type`s a server reply with no trailing newline prints its
# `FAIL: ...` on the SAME line as that reply (T12, T24: `{...}FAIL: enriched
# hover missing`), so a `^FAIL` match missed them and the wrapper reported
# "0 FAIL line(s)" beside a failing exit code (backlog L#30). The marker is
# matched anywhere; each failure is shown from its `FAIL:` on.
$fails    = @($out | Where-Object { $_ -match '(^|[^A-Za-z])FAIL:' } |
                     ForEach-Object { $_.Substring($_.IndexOf('FAIL:')) })

Check 'driver exits 0' ($p.ExitCode -eq 0) ("exit={0}; {1} FAIL line(s): {2}" -f $p.ExitCode, $fails.Count, (($fails | Select-Object -First 6) -join ' | '))

Check ("POSITIVE CONTROL: all {0} sections actually ran" -f $ExpectedSections) `
  ($sections.Count -eq $ExpectedSections) `
  ("sections announced={0} want={1} -- a driver whose fixture list was emptied still exits 0, so the count is what makes this wrapper mean something" -f $sections.Count, $ExpectedSections)

Check 'no section reported FAIL' ($fails.Count -eq 0) (($fails | Select-Object -First 10) -join "`n")

if (Test-Path $log)        { Remove-Item $log        -Force -ErrorAction SilentlyContinue }
if (Test-Path "$log.err")  { Remove-Item "$log.err"  -Force -ErrorAction SilentlyContinue }

Write-Host ''
if ($script:Failed) { Write-Host 'RESULT: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'RESULT: PASS' -ForegroundColor Green
exit 0
