<#
  Build-Installer.ps1 -- compiles installer\drag-lint.iss into drag-lint-setup-<version>.exe.

  Use this, not ISCC directly: it is what keeps the setup honest.
    * The version comes from DRAGLINT_VERSION (src\core\DRagLint.Core.Model.pas),
      the product's one version number (owner D6) -- never typed twice.
    * The engine being shipped must REPORT that version (`drag-lint.exe --version`).
      A setup labelled 1.29 that installs a 1.28 engine is the failure this stops.
    * Every source file the .iss names must exist before ISCC runs, so a missing
      file is one clear line here instead of an ISCC error halfway through.

  Nothing is installed and nothing is deployed; the only output is the setup exe.

  -DryRun prints the defines and the checks without running ISCC.
  Installed layout v2 (manifest in %APPDATA%\drag-lint) is the DEFAULT setup since 2.1 (phase 5).
  -LayoutV1 builds the old flat-layout setup instead (starter manifest beside the engine).
  -LayoutV2 is still accepted and changes nothing (it was the opt-in before 2.1).
#>
param(
  [string] $EngineDir   = 'C:\Projects\Delphi-RAG-lint\third_party\dll-win64',
  [string] $Plugin32Dir = 'C:\Projects\Delphi-RAG-lint\third_party\dll-win32',
  [string] $YadfDir     = 'C:\Projects\YADF',
  [string] $GraphvizBin = 'C:\Projects\GraphWiz\Graphviz-16.1.0-win64\bin',
  [string] $OutDir      = (Join-Path $PSScriptRoot 'Output'),
  [string] $ToolsDir    = '',  # the folder of dl-field-repo.exe / dl-field-repo-std.exe; '' = src\tools\field-repo
  [string] $HelpIndex   = '',  # the offline feature list; '' = <repo>\WWW\help\dl\index.json
  [string] $VcRedistDir = '',  # folder of vcruntime140.dll (x64); '' = the newest Visual Studio redist folder
  [string] $Vsix = '',          # the VS Code extension; '' = dist\drag-lint-<package.json version>.vsix
  [string] $WebView2Setup = '',  # Microsoft's Evergreen Bootstrapper; '' = third_party\webview2
  [string] $EngineSha256 = '', # when given, the engine must have exactly this hash
  [string] $Iscc        = 'C:\Program Files (x86)\Inno Setup 6\ISCC.exe',
  [string] $IsccLog     = '',  # when given, ISCC runs verbosely and its output (one line per packed file) goes there
  [switch] $DryRun,
  [switch] $LayoutV2,  # accepted for old scripts: v2 is the default since 2.1
  [switch] $LayoutV1
)
$ErrorActionPreference = 'Stop'
$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))

# ---- version (owner D6) ------------------------------------------------------
$model = Join-Path $repo 'src\core\DRagLint.Core.Model.pas'
$m = Select-String -LiteralPath $model -Pattern "^\s*DRAGLINT_VERSION\s*=\s*'([^']+)'" | Select-Object -First 1
if (-not $m) { throw "DRAGLINT_VERSION not found in $model" }
$version = $m.Matches[0].Groups[1].Value

$engine = Join-Path $EngineDir 'drag-lint.exe'
if (-not (Test-Path -LiteralPath $engine -PathType Leaf)) { throw "engine not found: $engine" }
if ($EngineSha256 -ne '') {
  $h = (Get-FileHash -LiteralPath $engine -Algorithm SHA256).Hash
  if ($h -ne $EngineSha256) { throw "the engine at $engine has SHA256 $h, expected $EngineSha256" }
}
if ($Vsix -eq '') {
  $vsixVer = (Get-Content -Raw -LiteralPath (Join-Path $repo 'editors\vscode\drag-lint\package.json') | ConvertFrom-Json).version
  $Vsix = Join-Path $repo "dist\drag-lint-$vsixVer.vsix"  # build\pack-lint-release.ps1 writes it
}
if ($WebView2Setup -eq '') { $WebView2Setup = Join-Path $repo 'third_party\webview2\MicrosoftEdgeWebview2Setup.exe' }
if ($ToolsDir -eq '') { $ToolsDir = Join-Path $repo 'src\tools\field-repo' }
if ($HelpIndex -eq '') { $HelpIndex = Join-Path $repo 'WWW\help\dl\index.json' }
. (Join-Path $repo 'build\VcRuntime.ps1')
$VcRedistDir = Resolve-VcRuntimeDir 'x64' $VcRedistDir
$reported = ((& $engine --version) | Out-String).Trim()
if ($reported -ne "drag-lint $version") {
  throw "the engine at $engine reports '$reported', but DRAGLINT_VERSION is '$version'. Build and deploy that version first, or pass -EngineDir."
}

# ---- every source the .iss names --------------------------------------------
$need = @(
  "$EngineDir\drag-lint.exe", "$EngineDir\drag-lint-config.exe", "$EngineDir\drag-lint-switch.exe",
  "$EngineDir\sqlite3.dll", "$EngineDir\tree-sitter.dll", "$EngineDir\tree-sitter-delphi13.dll", "$EngineDir\tree-sitter-dfm.dll",
  "$EngineDir\ConvRulesEditor.exe", "$EngineDir\drag_lint_graph.exe", "$EngineDir\dclDragLintWizard.bpl",
  "$Plugin32Dir\dclDragLintWizard.bpl",
  "$GraphvizBin\dot.exe", "$GraphvizBin\config8",
  "$YadfDir\Win64\Release\EXE\YADF.exe", "$YadfDir\Win64\Release\EXE\YADFSetup.exe",
  "$YadfDir\Win32\Release\EXE\YADFOT.bpl", "$YadfDir\Win64\Release\EXE\YADFOT.bpl", "$YadfDir\LICENSE",
  "$repo\installer\drag-lint.starter.json", "$repo\installer\drag-lint.starter-v2.json", "$repo\charts\report-pairs.example.json",
  "$EngineDir\drag-lint-open.exe", "$EngineDir\drag-lint-view.exe", "$EngineDir\WebView2Loader.dll",
  "$EngineDir\dl-console.exe", "$EngineDir\console-commands.json", "$EngineDir\dl-project-setup.exe",
  "$ToolsDir\dl-field-repo.exe", "$ToolsDir\dl-field-repo-std.exe",
  "$VcRedistDir\vcruntime140.dll", $HelpIndex,
  "$repo\docs\examples\convrules\casts.castlib", "$repo\convrules\sample.rules", "$repo\convrules\BDE-to-FireDAC.rules",
  "$repo\convrules\vendor\FireDAC_Migrate_BDE.rules", "$repo\convrules\vendor\FireDAC_Rename_Units.rules", "$repo\convrules\vendor\README.md",
  "$repo\installer\licenses\drag-lint-LICENSE.txt", "$repo\installer\licenses\graphviz-EPL-2.0.txt",
  "$repo\installer\licenses\THIRD-PARTY-NOTICES.txt", $Vsix, $WebView2Setup
)
. (Join-Path $repo 'build\PipeModLayout.ps1')
$need += @('bin64\YADF2.exe', 'bin64\method-defaults.ini', 'bin64\tree-sitter.dll', 'bin64\tree-sitter-delphi13.dll', 'YADF2-source.zip', 'LICENSE-YADF2-MPL-2.0.txt' |
  ForEach-Object { "$repo\third_party\yadf2\$_" })
$need += @(Get-PipeModShipped | ForEach-Object { Join-Path $EngineDir $_.Rel })
$missing = @($need | Where-Object { -not (Test-Path -LiteralPath $_ -PathType Leaf) })
if (-not (Test-Path -LiteralPath "$EngineDir\rules" -PathType Container)) { $missing += "$EngineDir\rules\" }
if ($missing.Count) { throw ("missing source file(s):`n  " + ($missing -join "`n  ")) }
# v167 PIPEMOD: the data modules ship as staged (modules\ x64, modules\x86\ x86, no test-only fake, nothing else).
$pmProblems = @(Test-PipeModLayout -EngineDir $EngineDir -RequireAll)
if ($pmProblems.Count) { throw ("data module layout of ${EngineDir}:`n  " + ($pmProblems -join "`n  ")) }

# The C runtime: the .iss ships exactly vcruntime140.dll in bin\, so nothing that goes to bin\ may
# import any other C runtime DLL (Graphviz brings its own in bin\graphviz\bin).
Assert-VcRuntimeFile "$VcRedistDir\vcruntime140.dll" 'x64'
$binPe = @('drag-lint.exe','drag-lint-config.exe','drag-lint-switch.exe','drag-lint-open.exe','drag-lint-view.exe','dl-console.exe','sqlite3.dll','tree-sitter.dll',
  'tree-sitter-delphi13.dll','tree-sitter-dfm.dll','ConvRulesEditor.exe','drag_lint_graph.exe' | ForEach-Object { Join-Path $EngineDir $_ })
$binPe += "$ToolsDir\dl-field-repo.exe", "$ToolsDir\dl-field-repo-std.exe", "$VcRedistDir\vcruntime140.dll"
$vcMissing = @(Get-VcRuntimeNeeded $binPe)
if ($vcMissing.Count) { throw ("C runtime DLL(s) needed in bin\ that drag-lint.iss does not ship: " + ($vcMissing -join ', ')) }
$fmt2Missing = @(Get-VcRuntimeNeeded @('YADF2.exe', 'tree-sitter.dll', 'tree-sitter-delphi13.dll' | ForEach-Object { "$repo\third_party\yadf2\bin64\$_" }) | Where-Object { $_ -ne 'vcruntime140.dll' })
if ($fmt2Missing.Count) { throw ("C runtime DLL(s) needed in bin\yadf2\ that drag-lint.iss does not ship: " + ($fmt2Missing -join ', ')) }
$yadfMissing = @(Get-VcRuntimeNeeded @("$YadfDir\Win64\Release\EXE\YADF.exe", "$YadfDir\Win64\Release\EXE\YADFSetup.exe"))
if ($yadfMissing.Count) { throw ("C runtime DLL(s) needed in yadf\ that drag-lint.iss does not ship: " + ($yadfMissing -join ', ')) }

# The BPLs must be the ones the IDE loads: the Win32 plugin from dll-win32 is the
# one registered on the build machine, the Win64 one sits beside the engine.
# A BPL older than the engine it ships with is worth a warning, not a stop.
$bplAge = (Get-Item "$EngineDir\drag-lint.exe").LastWriteTime - (Get-Item "$Plugin32Dir\dclDragLintWizard.bpl").LastWriteTime
if ($bplAge.TotalDays -gt 7) { Write-Warning ("the Win32 plugin BPL is {0:N0} days older than the engine" -f $bplAge.TotalDays) }
# The Win64 BPL (64-bit IDE) has no build script of its own and was once packed six weeks
# stale (2026-10-13), so it gets the same check.
$bpl64Age = (Get-Item "$EngineDir\drag-lint.exe").LastWriteTime - (Get-Item "$EngineDir\dclDragLintWizard.bpl").LastWriteTime
if ($bpl64Age.TotalDays -gt 7) { Write-Warning ("the Win64 plugin BPL is {0:N0} days older than the engine" -f $bpl64Age.TotalDays) }

# The one foreign program the setup runs: it must be Microsoft's own, unchanged.
$sig = Get-AuthenticodeSignature -LiteralPath $WebView2Setup
if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch '^CN=Microsoft Corporation,') {
  throw "$WebView2Setup is not signed by Microsoft Corporation ($($sig.Status))"
}

# Numeric x.y.z.0 for the Windows version resource (Inno needs four numeric fields).
$numMatch = [regex]::Match($version, '^(\d+)\.(\d+)\.(\d+)')
if (-not $numMatch.Success) { throw "DRAGLINT_VERSION '$version' does not start with x.y.z" }
$numericVersion = ($numMatch.Groups[1..3] | ForEach-Object { $_.Value }) -join '.'
$numericVersion += '.0'

$defines = [ordered]@{
  AppVersion = $version; NumericVersion = $numericVersion; EngineDir = $EngineDir; Plugin32Dir = $Plugin32Dir; YadfDir = $YadfDir
  GraphvizBin = $GraphvizBin; RepoRoot = $repo; OutDir = $OutDir
  ToolsDir = $ToolsDir; HelpIndex = $HelpIndex; VcRedistDir = $VcRedistDir
  Vsix = $Vsix; WebView2Setup = $WebView2Setup
}
if ($LayoutV1) { $defines['LayoutV1'] = '1' }   # 2.1: drag-lint.iss defines LayoutV2 unless LayoutV1 is set
"drag-lint installer $version"
$defines.GetEnumerator() | ForEach-Object { "  /D{0}={1}" -f $_.Key, $_.Value }
if ($DryRun) { 'dry run: all sources present, ISCC not run'; return }

if (-not (Test-Path -LiteralPath $Iscc -PathType Leaf)) { throw "Inno Setup compiler not found: $Iscc" }
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$isccArgs = @($defines.GetEnumerator() | ForEach-Object { "/D$($_.Key)=$($_.Value)" }) + @(Join-Path $PSScriptRoot 'drag-lint.iss')
if ($IsccLog -ne '') { & $Iscc @isccArgs *> $IsccLog } else { & $Iscc '/Qp' @isccArgs }
if ($LASTEXITCODE -ne 0) { throw "ISCC failed with exit code $LASTEXITCODE" }
$setup = Join-Path $OutDir "drag-lint-setup-$version.exe"
"built: $setup ({0:N1} MB)" -f ((Get-Item -LiteralPath $setup).Length / 1MB)
