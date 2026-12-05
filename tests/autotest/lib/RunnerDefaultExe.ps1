<#
  RunnerDefaultExe.ps1 -- 1.66 TAILS166. Prints the default -Exe for a runner that was written against the
  deployed engine (`if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }`):
    1. $env:DRAGLINT_EXE when it names an existing file (a battery / delta harness pins one engine for all runners),
    2. this tree's third_party\dll-win64\drag-lint.exe (unchanged default in the main tree),
    3. this tree's src\cli\Win64\Debug\drag-lint.exe (a lane worktree has no deployed exe, only its own build),
    4. none of them: one line on stderr says what to do, and the dll-win64 path is printed so the runner's own
       "not found" error still names the deployed engine.
  Unlike DefaultEngineExe.ps1 it never falls back to the MAIN tree's engine: a lane must test its own code or fail.
#>
$root  = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
$dep   = Join-Path $root 'third_party\dll-win64\drag-lint.exe'
$debug = Join-Path $root 'src\cli\Win64\Debug\drag-lint.exe'
if ($env:DRAGLINT_EXE -and (Test-Path -LiteralPath $env:DRAGLINT_EXE)) { $env:DRAGLINT_EXE; return }
foreach ($c in @($dep, $debug)) { if (Test-Path -LiteralPath $c) { $c; return } }
[Console]::Error.WriteLine("drag-lint.exe not found in this tree ($dep, $debug): build it (build\build_draglint_win64.bat -NoStage), set DRAGLINT_EXE, or pass -Exe.")
$dep
