<#
  run_v166_TAILS_runner_default_exe.ps1 -- 1.66 TAILS166 (GH166-B note): runners whose default -Exe was the
  deployed third_party\dll-win64\drag-lint.exe failed in a lane worktree (no deployed exe there) unless -Exe was
  passed. They now call lib\RunnerDefaultExe.ps1: DRAGLINT_EXE, this tree's dll-win64, this tree's Debug build,
  else a clear stderr line.

  A. helper on a fake tree: each candidate wins in its turn; none -> stderr message + dll-win64 path.
  B. sweep: no runner still has the dll-win64-only default line (except the files listed in $Pending, edited by
     unmerged 1.66 branches -- convert them after INT-166).
  No engine needed. pwsh 7.
#>
$ErrorActionPreference = 'Stop'
$fails = 0; $passes = 0
function Check($n, $ok) {
  if ($ok) { $script:passes++ } else { $script:fails++ }
  Write-Host ("  [{0}] {1}" -f $(if ($ok) {'PASS'} else {'FAIL'}), $n) -ForegroundColor $(if ($ok) {'Green'} else {'Red'})
}
$helper = Join-Path $PSScriptRoot 'lib\RunnerDefaultExe.ps1'
Check 'helper exists' (Test-Path $helper)

$w = "$env:TEMP\draglint_rdx_$PID"
[IO.Directory]::CreateDirectory("$w\tests\autotest\lib") | Out-Null
try {
  if (Test-Path $helper) { Copy-Item $helper "$w\tests\autotest\lib\" }
  $fh = "$w\tests\autotest\lib\RunnerDefaultExe.ps1"
  $dep = "$w\third_party\dll-win64\drag-lint.exe"; $dbg = "$w\src\cli\Win64\Debug\drag-lint.exe"; $pin = "$w\pinned\drag-lint.exe"   # exe-freshness: absent (a fake tree under $w, not a build target)
  function Touch($p) { [IO.Directory]::CreateDirectory((Split-Path $p)) | Out-Null; [IO.File]::WriteAllText($p, 'x') }
  function Ask { $saved = $env:DRAGLINT_EXE; try { $out = & { $ErrorActionPreference = 'Continue'; $dlErrFile = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath("$w\err.txt"); [IO.File]::WriteAllText($dlErrFile, ''); & pwsh -NoProfile -Command "& '$fh'" 2>&1 | ForEach-Object { if ($_ -is [Management.Automation.ErrorRecord]) { [IO.File]::AppendAllText($dlErrFile, "$_" + [Environment]::NewLine) } else { $_ } } }; [pscustomobject]@{ Out = "$out".Trim(); Err = (Get-Content "$w\err.txt" -Raw) } } finally { $env:DRAGLINT_EXE = $saved } }
  $env:DRAGLINT_EXE = $null
  $r = Ask; Check 'A1 nothing built: stderr names the fix (build / DRAGLINT_EXE / -Exe)' ("$($r.Err)" -match 'not found' -and "$($r.Err)" -match '-Exe')
  Check 'A1 nothing built: prints the dll-win64 path' ($r.Out -eq $dep)
  Touch $dbg; $r = Ask; Check 'A2 lane worktree (own Debug build only) -> the Debug build' ($r.Out -eq $dbg)
  Touch $dep; $r = Ask; Check 'A3 deployed exe present -> dll-win64 (main-tree default unchanged)' ($r.Out -eq $dep)
  Touch $pin; $env:DRAGLINT_EXE = $pin; $r = Ask; Check 'A4 DRAGLINT_EXE wins' ($r.Out -eq $pin)
  $env:DRAGLINT_EXE = "$w\nope\drag-lint.exe"; $r = Ask; Check 'A5 DRAGLINT_EXE naming no file is ignored' ($r.Out -eq $dep)   # exe-freshness: absent (A5 needs a path that does not exist)
} finally { $env:DRAGLINT_EXE = $null; [IO.Directory]::Delete($w, $true) }

# B. sweep. Files edited by unmerged 1.66 branches keep the old line until INT-166 merged them.
$Pending = @()   # INT-166 (INT-FEAT) converted run_output_caps.ps1 after merging gh-b
$old = 'if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\third_party\' + 'dll-win64\drag-' + 'lint.exe" }'   # split so this file never matches itself (nor reads as an exe literal to run_exe_freshness)
$left = @(Get-ChildItem $PSScriptRoot -Filter 'run_*.ps1' | Where-Object { $Pending -notcontains $_.Name -and ([IO.File]::ReadAllText($_.FullName)).Contains($old) } | ForEach-Object Name)
Check ("B no runner keeps the dll-win64-only default ({0} left{1})" -f $left.Count, $(if ($left.Count) { ': ' + (($left | Select-Object -First 5) -join ', ') } else { '' })) ($left.Count -eq 0)
$new = @(Get-ChildItem $PSScriptRoot -Filter 'run_*.ps1' | Where-Object { ([IO.File]::ReadAllText($_.FullName)).Contains('lib\RunnerDefaultExe.ps1') }).Count
# 1.70: floor is 1, not a quarter -- the helper-calling runners were retired to DLTester twins (31 of 182 remain), so a share is meaningless; the sweep above is the real assertion.
# 1.69: a share, not the 400 of 1.66 -- the runners are being retired into DLTester (1345 with an exe default in 1.68.3, 832 now; a third, then 29 % call the helper).
$dflt = @(Get-ChildItem $PSScriptRoot -Filter 'run_*.ps1' | Where-Object { [IO.File]::ReadAllText($_.FullName) -match '(?m)^if \(-not \$Exe\)' }).Count
Check "B positive control: at least 1 runner with an exe default calls the helper ($new of $dflt)" ($dflt -gt 0 -and $new -ge 1)

Write-Host ("v166 TAILS runner default exe: {0} pass, {1} fail" -f $passes, $fails)
if ($fails) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
