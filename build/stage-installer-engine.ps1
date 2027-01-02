<#
  stage-installer-engine.ps1 -- ONE command that makes the engine folder installer\Build-Installer.ps1 wants
  (1.68.2 TESTS item 7; REL1681 did this by hand).

  WHY: Build-Installer.ps1 -EngineDir needs a dll-win64 LAYOUT (engine + companions + rules\ + modules\) whose
  drag-lint.exe is the RELEASE build: third_party\dll-win64 holds the 144 MB DEBUG exe, so a setup built from it
  ships 144 MB where the release ships 55 MB (the first 1.68.0 pack did exactly that and was repacked).

  WHAT: copies only the files drag-lint.iss ships from the engine folder (no *.bak-*, no logs, no .lib / .exp / .rsm,
  and NOT the machine's drag-lint.json), puts the Release drag-lint.exe over the Debug one, then proves the copy:
    * every file the .iss names from the engine folder exists,
    * the data-module layout is valid (Test-PipeModLayout -RequireAll),
    * drag-lint.exe --version equals DRAGLINT_VERSION (an old Release build is refused),
    * the exe is not a Debug build by size (-MaxExeMB, default 100),
    * the staged engine indexes, queries and lints a small demo on a bare PATH (build\smoke-engine.ps1).
  Nothing under third_party\ is touched; the only output is the new folder (printed as ENGINEDIR=<path>).

  Usage:
    pwsh -File build\stage-installer-engine.ps1 -OutDir C:\TEMP\rel-1.68.2-alpha\engine [-Build]
      -SourceDir  the dll-win64 layout to copy (default: C:\Projects\Delphi-RAG-lint\third_party\dll-win64, what
                  Build-Installer.ps1 defaults to)
      -EngineExe  the Release drag-lint.exe (default: <repo>\src\cli\Win64\Release\drag-lint.exe)
      -GraphExe   drag_lint_graph.exe. It has NO source or build in this repo (RELRECIPE26, PUBLISH240 gap 3), so a fresh
                  worktree never has one: it is taken from -SourceDir, else from this file, else from the deployed
                  C:\Projects\Delphi-RAG-lint\third_party\dll-win64; the line printed says which.
      -DryRun     check every input (all missing files named at once, with what builds them) and stop: nothing is copied
      -Build      then run installer\Build-Installer.ps1 -EngineDir <OutDir> (extra Build-Installer args: -BuildArgs)
  Exit 0 = staged (and built); 1 = a check failed (one line says which); 2 = usage / missing input.
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)][string] $OutDir,
  [string] $SourceDir = 'C:\Projects\Delphi-RAG-lint\third_party\dll-win64',
  [string] $EngineExe = '',
  [string] $GraphExe  = '',
  [int]    $MaxExeMB  = 100,
  [switch] $DryRun,
  [switch] $Build,
  [string[]] $BuildArgs = @()
)
$ErrorActionPreference = 'Stop'
$null = & (Join-Path $PSScriptRoot '..\tools\lib\WorkTemp.ps1') # TEMP is never the user temp folder
$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
if ($EngineExe -eq '') { $EngineExe = Join-Path $repo 'src\cli\Win64\Release\drag-lint.exe' }
function Stop-Stage([int]$pCode, [string]$pMsg) { Write-Host "STAGE-ENGINE: $pMsg" -ForegroundColor Red; exit $pCode }

$deployed = 'C:\Projects\Delphi-RAG-lint\third_party\dll-win64'
$missing = @()
if (-not (Test-Path -LiteralPath $SourceDir)) { $missing += "-SourceDir folder: $SourceDir" }
if (-not (Test-Path -LiteralPath $EngineExe -PathType Leaf)) { $missing += "-EngineExe drag-lint.exe: $EngineExe (build Release from this checkout: build\pack-lint-release.ps1 or msbuild src\cli\drag-lint.dproj /p:Config=Release /p:Platform=Win64)" }
if ($missing.Count) { foreach ($m in $missing) { Write-Host "STAGE-ENGINE: missing input: $m" -ForegroundColor Red }; exit 2 }
$full = [IO.Path]::GetFullPath($OutDir)
if ($full.TrimEnd('\') -ieq ([IO.Path]::GetFullPath($SourceDir)).TrimEnd('\')) { Stop-Stage 2 '-OutDir is the source folder' }
if ($full -like "$([IO.Path]::GetFullPath((Join-Path $repo 'third_party')))*") { Stop-Stage 2 '-OutDir must be outside third_party\' }

# The files drag-lint.iss ships from the engine folder (Build-Installer.ps1 names the same set).
$files = @('drag-lint-config.exe', 'drag-lint-switch.exe', 'sqlite3.dll', 'tree-sitter.dll', 'tree-sitter-delphi13.dll', 'tree-sitter-dfm.dll',
  'ConvRulesEditor.exe', 'drag_lint_graph.exe', 'dclDragLintWizard.bpl', 'drag-lint-open.exe', 'drag-lint-view.exe', 'WebView2Loader.dll',
  'dl-console.exe', 'console-commands.json', 'dl-project-setup.exe')
. (Join-Path $repo 'build\PipeModLayout.ps1')

# drag_lint_graph.exe has no source here: resolve it once, and say where it comes from (PUBLISH240 gap 3).
$sources = @{}
foreach ($f in $files) { $sources[$f] = Join-Path $SourceDir $f }
if (-not (Test-Path -LiteralPath $sources['drag_lint_graph.exe'] -PathType Leaf)) {
  foreach ($g in @($GraphExe, (Join-Path $deployed 'drag_lint_graph.exe'))) {
    if ($g -and (Test-Path -LiteralPath $g -PathType Leaf)) { $sources['drag_lint_graph.exe'] = $g; break }
  }
}
$absent = @($files | Where-Object { -not (Test-Path -LiteralPath $sources[$_] -PathType Leaf) })
if ($absent.Count) {
  foreach ($a in $absent) {
    $how = if ($a -eq 'drag_lint_graph.exe') { 'no source in this repo: pass -GraphExe, or deploy it to ' + $deployed } else { 'build + stage it with build\pack-lint-release.ps1 (or pass a -SourceDir that has it)' }
    Write-Host ("STAGE-ENGINE: source file missing: {0} (looked at {1}; {2})" -f $a, $sources[$a], $how) -ForegroundColor Red
  }
  exit 1
}
if ($sources['drag_lint_graph.exe'] -ne (Join-Path $SourceDir 'drag_lint_graph.exe')) { Write-Host ("STAGE-ENGINE: drag_lint_graph.exe taken from {0} (not in -SourceDir)" -f $sources['drag_lint_graph.exe']) }
# rules\ is synced into dll-win64 by build_draglint_win64.bat; a fresh worktree has not run it, and <repo>\rules is what that sync copies (RELRECIPE26).
$rulesSrc = Join-Path $SourceDir 'rules'
if (-not (Test-Path -LiteralPath $rulesSrc -PathType Container)) {
  $rulesSrc = Join-Path $repo 'rules'
  if (Test-Path -LiteralPath $rulesSrc -PathType Container) { Write-Host "STAGE-ENGINE: rules\ taken from $rulesSrc (not in -SourceDir)" }
}
if (-not (Test-Path -LiteralPath $rulesSrc -PathType Container)) { Stop-Stage 1 "source folder missing: $(Join-Path $SourceDir 'rules') (and no $rulesSrc)" }
if (-not (Test-Path -LiteralPath (Join-Path $SourceDir 'modules') -PathType Container)) { Stop-Stage 1 "source folder missing: $(Join-Path $SourceDir 'modules')" }
if ($DryRun) { Write-Host ("STAGE-ENGINE: DRY RUN OK: {0} files + rules\ + modules\ + the Release engine would be staged into {1}; nothing was copied" -f $files.Count, $full); exit 0 }
[IO.Directory]::CreateDirectory($full) | Out-Null
foreach ($f in $files) { Copy-Item -LiteralPath $sources[$f] -Destination (Join-Path $full $f) -Force }
foreach ($d in @('rules', 'modules')) {
  $srcD = if ($d -eq 'rules') { $rulesSrc } else { Join-Path $SourceDir $d }
  if (-not (Test-Path -LiteralPath $srcD -PathType Container)) { Stop-Stage 1 "source folder missing: $srcD" }
  $dst = Join-Path $full $d
  if (Test-Path -LiteralPath $dst) { [IO.Directory]::Delete($dst, $true) }
  Copy-Item -LiteralPath $srcD -Destination $dst -Recurse -Force
}
# The tree-sitter and sqlite dll companions were copied from $files above; only the (Release) exe is swapped in here.
Copy-Item -LiteralPath $EngineExe -Destination (Join-Path $full 'drag-lint.exe') -Force

# ---- prove the copy ------------------------------------------------------------------------------------------
$model = Join-Path $repo 'src\core\DRagLint.Core.Model.pas'
$m = Select-String -LiteralPath $model -Pattern "^\s*DRAGLINT_VERSION\s*=\s*'([^']+)'" | Select-Object -First 1
if (-not $m) { Stop-Stage 2 "DRAGLINT_VERSION not found in $model" }
$version = $m.Matches[0].Groups[1].Value
$exe = Join-Path $full 'drag-lint.exe'
$reported = ((& $exe --version 2>$null) | Out-String).Trim()
if ($reported -notmatch "drag-lint $([regex]::Escape($version))$") { Stop-Stage 1 "the engine reports '$reported', DRAGLINT_VERSION is '$version' (build Release from this checkout first)" }
$mb = (Get-Item -LiteralPath $exe).Length / 1MB
if ($mb -gt $MaxExeMB) { Stop-Stage 1 ("drag-lint.exe is {0:N0} MB (> {1} MB): that is the Debug build, pass the Release exe with -EngineExe" -f $mb, $MaxExeMB) }
$pm = @(Test-PipeModLayout -EngineDir $full -RequireAll)
if ($pm.Count) { Stop-Stage 1 ('data module layout: ' + ($pm -join '; ')) }

# The setup ships vcruntime140.dll from the Visual Studio redist folder, not from here: lend it to the smoke run only.
. (Join-Path $repo 'build\VcRuntime.ps1')
$smokeDir = Join-Path ([IO.Path]::GetTempPath()) "dl-stage-smoke-$PID"
[IO.Directory]::CreateDirectory($smokeDir) | Out-Null
try {
  Copy-Item -LiteralPath $exe -Destination $smokeDir
  foreach ($f in 'sqlite3.dll', 'tree-sitter.dll', 'tree-sitter-delphi13.dll', 'tree-sitter-dfm.dll') { Copy-Item -LiteralPath (Join-Path $full $f) -Destination $smokeDir }
  Copy-Item -LiteralPath (Join-Path $full 'rules') -Destination $smokeDir -Recurse
  [void](Add-VcRuntime -Stage $smokeDir -Arch 'x64')
  & (Join-Path $repo 'build\smoke-engine.ps1') -EngineDir $smokeDir
  $smokeExit = $LASTEXITCODE
} finally { [IO.Directory]::Delete($smokeDir, $true) }
if ($smokeExit -ne 0) { Stop-Stage 1 'the staged engine does not work (SMOKE FAIL lines above)' }

Write-Host ("STAGE-ENGINE: OK version={0} exe={1:N1} MB files={2}" -f $version, $mb, @(Get-ChildItem -LiteralPath $full -Recurse -File).Count)
Write-Host "ENGINEDIR=$full"
if ($Build) {
  & (Join-Path $repo 'installer\Build-Installer.ps1') -EngineDir $full @BuildArgs
  if ($LASTEXITCODE) { exit $LASTEXITCODE }
}
exit 0
