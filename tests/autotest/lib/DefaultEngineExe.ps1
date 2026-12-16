<#
  DefaultEngineExe.ps1 -- 149 RQ item 7. Prints the default -Exe for a standalone guard run:
    1. this tree's Debug build (what the battery tests), else
    2. this tree's third_party\dll-win64 exe, else
    3. the Debug path, with one line on stderr (so the guard's own "exe not found" FATAL names the expected build).
  It never falls back to the MAIN tree's engine (it did until 1.69): a worktree tests its own code or fails.
  Call as: [string]$Exe = $(& "$PSScriptRoot\lib\DefaultEngineExe.ps1")
#>
$root  = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
$debug = Join-Path $root 'src\cli\Win64\Debug\drag-lint.exe'
$cand  = @($debug, (Join-Path $root 'third_party\dll-win64\drag-lint.exe'))
foreach ($c in $cand) { if (Test-Path -LiteralPath $c) { $c; return } }
[Console]::Error.WriteLine("drag-lint.exe not found in this tree ($($cand -join ', ')): build it (build\build_draglint_win64.bat -NoStage) or pass the engine path.")
$debug

# LENG v158: every engine launched from a guard that dot-sources this helper runs in no-hard-error-popup mode (a missing DLL = exit code, not a dialog).
$dlEc = Join-Path $PSScriptRoot 'EngineCompanions.ps1'; if (Test-Path -LiteralPath $dlEc) { . $dlEc; [void](Set-NoErrorPopup) }
