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
    * the exe is not a Debug build by size (-MaxExeMB, default 100).
  Nothing under third_party\ is touched; the only output is the new folder (printed as ENGINEDIR=<path>).

  Usage:
    pwsh -File build\stage-installer-engine.ps1 -OutDir C:\TEMP\rel-1.68.2-alpha\engine [-Build]
      -SourceDir  the dll-win64 layout to copy (default: C:\Projects\Delphi-RAG-lint\third_party\dll-win64, what
                  Build-Installer.ps1 defaults to)
      -EngineExe  the Release drag-lint.exe (default: <repo>\src\cli\Win64\Release\drag-lint.exe)
      -Build      then run installer\Build-Installer.ps1 -EngineDir <OutDir> (extra Build-Installer args: -BuildArgs)
  Exit 0 = staged (and built); 1 = a check failed (one line says which); 2 = usage / missing input.
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)][string] $OutDir,
  [string] $SourceDir = 'C:\Projects\Delphi-RAG-lint\third_party\dll-win64',
  [string] $EngineExe = '',
  [int]    $MaxExeMB  = 100,
  [switch] $Build,
  [string[]] $BuildArgs = @()
)
$ErrorActionPreference = 'Stop'
$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
if ($EngineExe -eq '') { $EngineExe = Join-Path $repo 'src\cli\Win64\Release\drag-lint.exe' }
function Stop-Stage([int]$pCode, [string]$pMsg) { Write-Host "STAGE-ENGINE: $pMsg" -ForegroundColor Red; exit $pCode }

foreach ($p in @($SourceDir, $EngineExe)) {
  if (-not (Test-Path -LiteralPath $p)) { Stop-Stage 2 "missing input: $p" }
}
$full = [IO.Path]::GetFullPath($OutDir)
if ($full.TrimEnd('\') -ieq ([IO.Path]::GetFullPath($SourceDir)).TrimEnd('\')) { Stop-Stage 2 '-OutDir is the source folder' }
if ($full -like "$([IO.Path]::GetFullPath((Join-Path $repo 'third_party')))*") { Stop-Stage 2 '-OutDir must be outside third_party\' }

# The files drag-lint.iss ships from the engine folder (Build-Installer.ps1 names the same set).
$files = @('drag-lint-config.exe', 'drag-lint-switch.exe', 'sqlite3.dll', 'tree-sitter.dll', 'tree-sitter-delphi13.dll', 'tree-sitter-dfm.dll',
  'ConvRulesEditor.exe', 'drag_lint_graph.exe', 'dclDragLintWizard.bpl', 'drag-lint-open.exe', 'drag-lint-view.exe', 'WebView2Loader.dll',
  'dl-console.exe', 'console-commands.json')
. (Join-Path $repo 'build\PipeModLayout.ps1')

[IO.Directory]::CreateDirectory($full) | Out-Null
foreach ($f in $files) {
  $src = Join-Path $SourceDir $f
  if (-not (Test-Path -LiteralPath $src -PathType Leaf)) { Stop-Stage 1 "source file missing: $src" }
  Copy-Item -LiteralPath $src -Destination (Join-Path $full $f) -Force
}
foreach ($d in @('rules', 'modules')) {
  $srcD = Join-Path $SourceDir $d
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

Write-Host ("STAGE-ENGINE: OK version={0} exe={1:N1} MB files={2}" -f $version, $mb, @(Get-ChildItem -LiteralPath $full -Recurse -File).Count)
Write-Host "ENGINEDIR=$full"
if ($Build) {
  & (Join-Path $repo 'installer\Build-Installer.ps1') -EngineDir $full @BuildArgs
  if ($LASTEXITCODE) { exit $LASTEXITCODE }
}
exit 0
