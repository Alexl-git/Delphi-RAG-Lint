<#
  pack-lint-release.ps1 -Version <X.Y.Z>

  Builds drag-lint.exe Release for Win64 + Win32, deploys the Win64 exe to
  third_party\dll-win64, and stages + zips a self-contained release archive per
  platform that BUNDLES the rules\ folder next to the exe.

  The DL CONSOLE (v170: dl-console.exe, the window for every drag-lint command, and console-commands.json, the command
  data it reads beside the engine) is built Release, staged beside the engine and packed in the Win64 archive; the pack
  stops when either is missing from the finished zip.

  It also ships the COMPONENT CONVERTER, which until 2026-09-09 existed only in
  this checkout: ConvRulesEditor.exe (the visual rule-book editor), the starter
  rule books under convrules\, the casts.castlib that convert-apply --castlib and
  the editor both read, and the converter documentation. The editor is Win64 ONLY
  -- it is built by dcc64 straight from a .dpr with no Win32 configuration -- so
  the win32 archive omits it AND SAYS SO, rather than dropping it silently.

  Output: C:\TEMP\rel-<Version>\drag-lint-v<Version>-win64.zip (and -win32.zip)
  Prints the two zip paths on success. Tag + gh release create are done separately.

  -SkipBuild stages and zips from the binaries ALREADY on disk. It exists so the
  PAYLOAD can be checked without paying for two Release builds -- the half of this
  script that decides what a user receives is the half with no compiler in it, and
  it used to be unverifiable except by cutting a release. It also does NOT refresh
  third_party\dll-win64\drag-lint.exe, so it is safe to run while something else
  is using that engine. Never cut a real release with it: the archive then carries
  whatever was last built, which is not necessarily this checkout.

  The VS Code extension is ALWAYS packaged (dist\drag-lint-<package.json version>.vsix, copied into
  the output folder and printed as VSIX:, a release asset since 1.65). -NoProfileInstall skips only
  the final step that installs it into EVERY local VS Code profile
  (build\install-vsix-all-profiles.ps1; default ON since 2026-11-11, when a profile
  pointing at a deleted folder silently left the extension unloaded).

  -EngineExe <file> -EngineSha256 <hash> pack THAT Win64 engine (the battery-tested one) instead of
  src\cli\Win64\Release\drag-lint.exe. The two go together: the hash is checked on the source and
  again on the packed file, and a mismatch refuses the pack. With -SkipBuild this is a releasable
  archive as far as the Win64 engine goes.

  -EngineExe32 <file> -EngineSha25632 <hash> do the same for the Win32 engine of the win32 archive. Without them the pack
  takes the one it builds itself, and two builds of one source do not have the same hash (2.19.0 had two).

  -BinRoot <checkout> reads the other build outputs (Win32 engine, ConvRulesEditor, drag-lint-switch,
  dl-field-repo*) from another checkout of identical sources. Default: this repo.
  -OutDir <folder> replaces C:\TEMP\rel-<Version>.

  The Microsoft C runtime the parser DLLs import (VCRUNTIME140.dll) is taken from the Visual Studio
  redist folder at pack time (signature and bitness checked) and packed beside the exe; a machine
  without that folder cannot pack. -VcRedistX64 / -VcRedistX86 name the folder explicitly.

  EVERY engine it packs is RUN before its zip is written (build\smoke-engine.ps1: index, query, cycles, lint on a
  small demo, the same counts from win64 and win32); a failure refuses the pack.

  NEEDS <repo>\WWW\help\dl\index.json (the IDE help line's offline feature list, shipped
  as help\dl\index.json beside the exe). WWW is NOT in this git repo (owner 2026-11-20: it is
  its own local repo, ignored here), so a fresh clone does not have it. RELRECIPE26: when the
  checkout has tools\featuregen-ensure.ps1 the script builds the feature-page generator and runs
  `build --all` itself (engine: $env:DRAGLINT_EXE, else -EngineExe, else the deployed engine,
  else this tree's Win64\Debug one); in a tree without that tooling, or when no engine is found,
  it refuses FIRST (exit 1, path named) before the gate and the builds.

  RELRECIPE26 (the 2.4 publish recipe gaps): the build step also builds drag-lint-config.exe
  (msbuild Release Win64, src\config) and dl-project-setup.exe (src\tools\project-setup\build.bat),
  and stages the themed tool set TOGETHER through stage-engine.ps1 into third_party\dll-win64:
  drag-lint-view, drag-lint-config, ConvRulesEditor, dl-field-repo, dl-field-repo-std,
  dl-project-setup and console-commands.json (a deploy that replaces the BPL replaces them all).
  drag_lint_graph.exe has no source in this repo: stage-installer-engine.ps1 takes it from the
  deployed folder and names where it came from. Every payload exe is checked BEFORE staging
  starts; a missing one refuses the pack by name with the recipe that builds it.

  -DryRun runs every pre-check (help index, feature-page gate, C runtime, payload inputs) and
  prints the build / stage plan, then stops: nothing is built, staged, zipped or deleted, no
  output folder is touched. Without -SkipBuild a missing exe is accepted when the recipe that
  builds it exists; with -SkipBuild every payload exe must already be on disk.
#>
[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Version,
      [switch]$SkipBuild,
      [switch]$DryRun,
      [switch]$NoProfileInstall,
      [string]$EngineExe = "",
      [string]$EngineSha256 = "",
      [string]$EngineExe32 = "",
      [string]$EngineSha25632 = "",
      [string]$BinRoot = "",
      [string]$OutDir = "",
      [string]$VcRedistX64 = "",
      [string]$VcRedistX86 = "")

$ErrorActionPreference = "Stop"
$repo = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$rs = "call `"$PSScriptRoot\rsvars64.bat`""
$dproj = Join-Path $repo "src\cli\drag-lint.dproj"

if ($BinRoot -eq "") { $BinRoot = $repo }

function Assert-EngineHash([string]$File, [string]$Sha = $EngineSha256) {
  $h = (Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash
  if ($h -ne $Sha) {
    Write-Host "PACK REFUSED: $File has SHA256 $h, expected $Sha" -ForegroundColor Red
    exit 1
  }
}
if (($EngineExe -eq "") -ne ($EngineSha256 -eq "")) {
  Write-Host "PACK REFUSED: -EngineExe and -EngineSha256 go together" -ForegroundColor Red
  exit 1
}
if ($EngineExe -ne "") {
  if (-not (Test-Path -LiteralPath $EngineExe -PathType Leaf)) { Write-Host "PACK REFUSED: engine not found: $EngineExe" -ForegroundColor Red; exit 1 }
  Assert-EngineHash $EngineExe
}
if (($EngineExe32 -eq "") -ne ($EngineSha25632 -eq "")) {
  Write-Host "PACK REFUSED: -EngineExe32 and -EngineSha25632 go together" -ForegroundColor Red
  exit 1
}
if ($EngineExe32 -ne "") {
  if (-not (Test-Path -LiteralPath $EngineExe32 -PathType Leaf)) { Write-Host "PACK REFUSED: engine not found: $EngineExe32" -ForegroundColor Red; exit 1 }
  Assert-EngineHash $EngineExe32 $EngineSha25632
}

# WWW is a separate local repo since 2026-11-20 (not tracked here): check its one input first.
$helpIndex = Join-Path $repo "WWW\help\dl\index.json"
# The engine the feature pages are harvested from: the same order tools\featuregen-gate.ps1 uses, plus -EngineExe.
$helpEngine = ''
foreach ($cand in @($env:DRAGLINT_EXE, $EngineExe, (Join-Path $repo "third_party\dll-win64\drag-lint.exe"), (Join-Path $repo "src\cli\Win64\Debug\drag-lint.exe"))) {
  if ($cand -and (Test-Path -LiteralPath $cand -PathType Leaf)) { $helpEngine = $cand; break }
}
if ((-not (Test-Path -LiteralPath $helpIndex)) -and (Test-Path -LiteralPath (Join-Path $repo "tools\featuregen-ensure.ps1"))) {
  # RELRECIPE26 (PUBLISH240 gap 4): a fresh worktree has no WWW\; write the file here instead of leaving a hand step.
  if ($helpEngine -eq '') {
    Write-Host "PACK REFUSED: $helpIndex is missing and no engine was found to build it with (set DRAGLINT_EXE, pass -EngineExe, or build src\cli\Win64\Debug\drag-lint.exe)." -ForegroundColor Red
    exit 1
  }
  try {
    . (Join-Path $repo "tools\featuregen-ensure.ps1")
    $genTool = Get-FeatureGenExe -Repo $repo
    Write-Host "WWW\help\dl\index.json is missing: writing it with the feature-page generator (engine $helpEngine)" -ForegroundColor Yellow
    & $genTool build --all --repo $repo --engine $helpEngine | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "build --all exited $LASTEXITCODE" }
  } catch { Write-Host "PACK REFUSED: could not write $helpIndex : $_" -ForegroundColor Red; exit 1 }
}
if (-not (Test-Path -LiteralPath $helpIndex)) {
  Write-Host "PACK REFUSED: $helpIndex is missing. WWW is not in this git repo; run featuregen build --all (it writes WWW\help\dl\ on disk), then re-run." -ForegroundColor Red
  exit 1
}

if ($helpEngine -eq '') {
  Write-Host "PACK REFUSED: no engine for the featuregen gate: set DRAGLINT_EXE (or pass -EngineExe) to a drag-lint.exe of this version; this tree has neither third_party\dll-win64\drag-lint.exe nor src\cli\Win64\Debug\drag-lint.exe." -ForegroundColor Red
  exit 1
}

# GATE (feature registry, 2026-10-05): the manual and the wiki pages in the
# archive are built from generated lists; refuse to pack while they are stale.
# Runs before -SkipBuild is honoured, so a payload check is gated too.
if ((-not $env:DRAGLINT_EXE) -and ($helpEngine -ne '')) { $env:DRAGLINT_EXE = $helpEngine }   # the gate must harvest from the engine the index was written with
& pwsh -NoProfile -File (Join-Path $repo "tools\featuregen-gate.ps1") -Repo $repo
if ($LASTEXITCODE -ne 0) { Write-Host "PACK REFUSED: generated feature pages are not current (or featuregen is missing) -- run featuregen build --all and commit" -ForegroundColor Red; exit 1 }

# The Microsoft C runtime source, before the builds: a machine without it cannot pack.
. (Join-Path $PSScriptRoot "VcRuntime.ps1")
. (Join-Path $PSScriptRoot "PipeModLayout.ps1")   # the data module layout (Copy-PipeModules, Get-PipeModShipped)
try {
  Assert-VcRuntimeFile (Join-Path (Resolve-VcRuntimeDir "x64" $VcRedistX64) "vcruntime140.dll") "x64"
  Assert-VcRuntimeFile (Join-Path (Resolve-VcRuntimeDir "x86" $VcRedistX86) "vcruntime140.dll") "x86"
} catch { Write-Host "PACK REFUSED: $_" -ForegroundColor Red; exit 1 }
# RELRECIPE26: every exe the win64 / win32 archives copy from $BinRoot, with the recipe that builds it. Checked before anything is
# staged: a missing one refuses the pack BY NAME (it used to surface as a bare Copy-Item error half way through the staging).
$payload = @(
  @{ Name = 'drag-lint.exe (win64)';       Rel = 'src\cli\Win64\Release\drag-lint.exe';                 Recipe = 'src\cli\drag-lint.dproj' },
  @{ Name = 'drag-lint.exe (win32)';       Rel = 'src\cli\Win32\Release\drag-lint.exe';                 Recipe = 'src\cli\drag-lint.dproj' },
  @{ Name = 'ConvRulesEditor.exe';         Rel = 'src\tools\convrules-editor\ConvRulesEditor.exe';      Recipe = 'build\_build_convrules_editor_local.bat' },
  @{ Name = 'drag-lint-switch.exe';        Rel = 'third_party\dll-win64\drag-lint-switch.exe';          Recipe = 'src\tools\lsp-switch\drag-lint-switch.dproj' },
  @{ Name = 'drag-lint-view.exe';          Rel = 'src\tools\view-host\Win64\Debug\drag-lint-view.exe';  Recipe = 'build\build_view_host.bat' },
  @{ Name = 'dl-console.exe';              Rel = 'third_party\dll-win64\dl-console.exe';                Recipe = 'build\build_dl_console.bat' },
  @{ Name = 'dl-field-repo.exe';           Rel = 'src\tools\field-repo\dl-field-repo.exe';              Recipe = 'build\_build_field_repo_local.bat' },
  @{ Name = 'dl-field-repo-std.exe';       Rel = 'src\tools\field-repo\dl-field-repo-std.exe';          Recipe = 'build\_build_field_repo_std_local.bat' },
  @{ Name = 'drag-lint-config.exe';        Rel = 'src\config\Win64\Release\drag-lint-config.exe';       Recipe = 'src\config\drag-lint-config.dproj' },
  @{ Name = 'dl-project-setup.exe';        Rel = 'src\tools\project-setup\dl-project-setup.exe';        Recipe = 'src\tools\project-setup\build.bat' },
  @{ Name = 'drag-lint-open.exe';          Rel = 'src\tools\uri-handler\Win64\Release\drag-lint-open.exe'; Recipe = 'src\tools\uri-handler\drag-lint-open.dproj' },
  @{ Name = 'drag_lint_graph.exe';         Rel = 'third_party\dll-win64\drag_lint_graph.exe';           Recipe = 'build\stage-installer-engine.ps1' })
# drag_lint_graph.exe has no source or build in this repo (PUBLISH240 gap 3): a fresh worktree takes the deployed one, and says so.
$graphDeployed = "C:\Projects\Delphi-RAG-lint\third_party\dll-win64\drag_lint_graph.exe"
if (-not (Test-Path -LiteralPath (Join-Path $BinRoot "third_party\dll-win64\drag_lint_graph.exe")) -and (Test-Path -LiteralPath $graphDeployed)) {
  $payload | Where-Object { $_.Name -eq "drag_lint_graph.exe" } | ForEach-Object { $_.Abs = $graphDeployed }
}
function Test-PayloadInputs([bool]$pPlanned) {
  $bad = @()
  foreach ($p in $payload) {
    if (($p.Name -eq 'drag-lint.exe (win64)') -and ($EngineExe -ne '')) { continue }   # the pinned engine was checked above
    $f = if ($p.Abs) { $p.Abs } else { Join-Path $BinRoot $p.Rel }
    if (Test-Path -LiteralPath $f -PathType Leaf) { continue }
    $recipe = Join-Path $repo $p.Recipe
    if ($pPlanned -and ($BinRoot -eq $repo) -and (Test-Path -LiteralPath $recipe)) {
      Write-Host ("  would build {0} -> {1}  (recipe {2})" -f $p.Name, $p.Rel, $p.Recipe)
      continue
    }
    $bad += ("PACK REFUSED: missing {0}: {1} (built by {2})" -f $p.Name, $f, $p.Recipe)
  }
  if ($bad.Count -gt 0) { foreach ($b in $bad) { Write-Host $b -ForegroundColor Red }; exit 1 }
}
if ($DryRun) {
  Write-Host "DRY RUN: pre-checks passed (help index, feature pages current, C runtime). Payload inputs:"
  Test-PayloadInputs (-not $SkipBuild)
  if (-not $SkipBuild) {
    Write-Host "  would stage together through stage-engine.ps1 into third_party\dll-win64: drag-lint.exe, drag-lint-switch.exe, dl-console.exe, drag-lint-view.exe, drag-lint-config.exe, ConvRulesEditor.exe, dl-field-repo.exe, dl-field-repo-std.exe, dl-project-setup.exe, console-commands.json"
  }
  Write-Host "DRY RUN OK: nothing was built, staged, zipped or deleted."
  exit 0
}
if ($SkipBuild) {
  $skipNote = if ($EngineExe -ne '') { 'Win64 engine pinned by hash' } else { 'NOT a releasable archive' }
  Write-Host "-SkipBuild: staging from the binaries already on disk ($skipNote)" -ForegroundColor Yellow
} else {

foreach ($plat in 'Win64','Win32') {
  $out = cmd /c "$rs && msbuild /t:Build /p:Config=Release /p:Platform=$plat /v:minimal `"$dproj`"" 2>&1
  $err = $out | Select-String -Pattern "\bError\b|E2\d{3}|F2\d{3}|Fatal"
  if ($err) { Write-Host "$plat BUILD FAILED:"; $err | Select-Object -First 10; exit 1 }
  Write-Host ("{0}: {1}" -f $plat, ($out | Select-Object -Last 1))
}
# keep the canonical Win64 exe (used by tests / IDE plugin) in sync. Staged through
# stage-engine.ps1, never a bare Copy-Item: a running engine (IDE plugin LSP child,
# another session's query) holds an execute lock on its image, and on 2026-10-16 a
# bare copy failed this step twice after both Release builds had succeeded.
# stage-engine writes the ide-release hold, stops only processes running THIS
# image, and retries. Manual equivalent: `drag-lint ide-release --seconds 900`
# then `drag-lint stop-now --exe-dir <folder of that exe> --wait 30`.
& pwsh -NoProfile -File (Join-Path $repo "build\stage-engine.ps1") -FreshExe (Join-Path $repo "src\cli\Win64\Release\drag-lint.exe") -Target (Join-Path $repo "third_party\dll-win64\drag-lint.exe")
if ($LASTEXITCODE -ne 0) { Write-Host "PACK STOPPED: could not stage the Win64 exe into third_party\dll-win64 (holders named above)"; exit 1 }

# ConvRulesEditor.exe (Win64). The batch compiles the VCL-style .res with brcc32
# FIRST and gates on it, because dcc64 cannot compile a .rc and a stale .res would
# otherwise be linked in while the build still printed success.
#
# Gated on BOTH the batch's exit code and the BUILD_EXITCODE=0 line it echoes. A
# batch file's own exit code is easy to lose across `cmd /c`, and the failure this
# guards is the one the repo has already paid for once: a build script reporting
# green for code that was never compiled.
$edBat = Join-Path $repo "build\_build_convrules_editor_local.bat"
$edOut = cmd /c "`"$edBat`" stage" 2>&1  # stage: keep dll-win64's editor in step with the drag-lint.exe synced above
if (($LASTEXITCODE -ne 0) -or -not ($edOut | Select-String -SimpleMatch "BUILD_EXITCODE=0" -Quiet)) {
  Write-Host "ConvRulesEditor BUILD FAILED:"; $edOut | Select-Object -Last 15; exit 1
}
Write-Host "ConvRulesEditor: built Win64"

# drag-lint-switch.exe (Win64 only: the .dproj has no Win32 platform). Built Release and
# staged into dll-win64 through stage-engine.ps1 like the engine, so the deployed copy
# never goes stale again (it lacked --params / --vscode on 2026-10-27).
$swProj = Join-Path $repo "src\tools\lsp-switch\drag-lint-switch.dproj"
$swOut = cmd /c "$rs && msbuild /t:Build /p:Config=Release /p:Platform=Win64 /v:minimal `"$swProj`"" 2>&1
$swErr = $swOut | Select-String -Pattern "\bError\b|E2\d{3}|F2\d{3}|Fatal"
if ($swErr) { Write-Host "drag-lint-switch BUILD FAILED:"; $swErr | Select-Object -First 10; exit 1 }
& pwsh -NoProfile -File (Join-Path $repo "build\stage-engine.ps1") -FreshExe (Join-Path $repo "src\tools\lsp-switch\Win64\Release\drag-lint-switch.exe") -Target (Join-Path $repo "third_party\dll-win64\drag-lint-switch.exe")
if ($LASTEXITCODE -ne 0) { Write-Host "PACK STOPPED: could not stage drag-lint-switch.exe into third_party\dll-win64"; exit 1 }
Write-Host "drag-lint-switch: built Win64"

# v230 ELCOND23: a release ships drag-lint-view.exe and dl-console.exe WITH EurekaLog error reports: DL_EUREKALOG=1 makes both
# build bats fail when ecc32 is missing instead of quietly building without it. Set DL_EUREKALOG=0 beforehand to pack without.
if (-not $env:DL_EUREKALOG) { $env:DL_EUREKALOG = '1' }
# drag-lint-view.exe (v160 VIEWHOST): WebView2 chart viewer host; shipped with WebView2Loader.dll beside the engine.
$vhOut = cmd /c ""$(Join-Path $repo 'build\build_view_host.bat')"" 2>&1
if (($LASTEXITCODE -ne 0) -or ($vhOut | Select-String -Pattern '\bError\b|E2\d{3}|F2\d{3}|Fatal' -Quiet)) { Write-Host "drag-lint-view BUILD FAILED:"; $vhOut | Select-Object -Last 15; exit 1 }
Write-Host "drag-lint-view: built Win64"

# dl-console.exe (v170 CONSOLE-S2D): the stand-alone DL Console, Win64 Release, staged into dll-win64 through stage-engine.ps1
# like the engine and the switch; its command data (features\generated\console-commands.json, kept current by the gate above)
# is read by the console BESIDE the engine and is copied into the archive next to it.
$dcOut = cmd /c "`"$(Join-Path $repo 'build\build_dl_console.bat')`" Release" 2>&1
if (($LASTEXITCODE -ne 0) -or ($dcOut | Select-String -Pattern '\bError\b|E2\d{3}|F2\d{3}|Fatal' -Quiet)) { Write-Host "dl-console BUILD FAILED:"; $dcOut | Select-Object -Last 15; exit 1 }
& pwsh -NoProfile -File (Join-Path $repo "build\stage-engine.ps1") -FreshExe (Join-Path $repo "src\tools\dl-console\Win64\Release\dl-console.exe") -Target (Join-Path $repo "third_party\dll-win64\dl-console.exe")
if ($LASTEXITCODE -ne 0) { Write-Host "PACK STOPPED: could not stage dl-console.exe into third_party\dll-win64"; exit 1 }
Write-Host "dl-console: built Win64 Release"

# Field repository editor (1.52 TTD): dl-field-repo.exe (DevExpress cxGrid, the default)
# and dl-field-repo-std.exe (TDBGrid fallback). Win64 only; gated like ConvRulesEditor.
foreach ($frBat in '_build_field_repo_local.bat','_build_field_repo_std_local.bat') {
  $frOut = cmd /c "`"$(Join-Path $repo "build\$frBat")`"" 2>&1
  if (($LASTEXITCODE -ne 0) -or -not ($frOut | Select-String -SimpleMatch "BUILD_EXITCODE=0" -Quiet)) {
    Write-Host "$frBat BUILD FAILED:"; $frOut | Select-Object -Last 15; exit 1
  }
}
Write-Host "dl-field-repo + dl-field-repo-std: built Win64"

# Data modules (1.67 PIPEMOD, SPEC-PIPEMOD 9): dl-data-firebird + dl-data-csv + dl-data-excel (Win64) and dl-data-paradox (Win32, BDE),
# built and staged into dll-win64\modules\ (+ modules\x86\) through stage-engine.ps1. Gated on the exit code AND the
# batch's own last line (every module also prints a BUILD_EXITCODE=0, so that line alone proves nothing).
$pmOut = cmd /c "`"$(Join-Path $repo 'build\build_pipemod_all.bat')`" `"$(Join-Path $repo 'third_party\dll-win64')`"" 2>&1
if (($LASTEXITCODE -ne 0) -or -not ($pmOut | Select-String -SimpleMatch "PIPEMOD_ALL_EXITCODE=0" -Quiet)) {
  Write-Host "data modules BUILD / STAGE FAILED:"; $pmOut | Select-Object -Last 15; exit 1
}
Write-Host "data modules: built + staged (firebird, csv, excel Win64; paradox Win32)"

# drag-lint-config.exe (RELRECIPE26, PUBLISH240 gap 1): neither this script nor build_draglint_win64.bat built it, so a deploy shipped the last
# one that happened to be on disk. Win64 Release; output src\config\Win64\Release.
$cfProj = Join-Path $repo "src\config\drag-lint-config.dproj"
$cfOut = cmd /c "$rs && msbuild /t:Build /p:Config=Release /p:Platform=Win64 /v:minimal `"$cfProj`"" 2>&1
$cfErr = $cfOut | Select-String -Pattern "\bError\b|E2\d{3}|F2\d{3}|Fatal"
if ($cfErr) { Write-Host "drag-lint-config BUILD FAILED:"; $cfErr | Select-Object -First 10; exit 1 }
Write-Host "drag-lint-config: built Win64 Release"

# drag-lint-open.exe (the drag-lint:// URI handler): only the engine build bat built it, so a fresh worktree pack left the installer
# engine folder and the zip one exe short (found by the RELRECIPE26 real run). Win64 Release.
$uhProj = Join-Path $repo "src\tools\uri-handler\drag-lint-open.dproj"
$uhOut = cmd /c "$rs && msbuild /t:Build /p:Config=Release /p:Platform=Win64 /v:minimal `"$uhProj`"" 2>&1
$uhErr = $uhOut | Select-String -Pattern "\bError\b|E2\d{3}|F2\d{3}|Fatal"
if ($uhErr) { Write-Host "drag-lint-open BUILD FAILED:"; $uhErr | Select-Object -First 10; exit 1 }
Write-Host "drag-lint-open: built Win64 Release"

# dl-project-setup.exe (gap 2): dcc32 Win32 exe, src\tools\project-setup\build.bat (the 2.4 plugin passes --theme to it). Gated like the editor.
$psOut = cmd /c "`"$(Join-Path $repo 'src\tools\project-setup\build.bat')`"" 2>&1
if (($LASTEXITCODE -ne 0) -or -not ($psOut | Select-String -SimpleMatch "BUILD_EXITCODE=0" -Quiet)) {
  Write-Host "dl-project-setup BUILD FAILED:"; $psOut | Select-Object -Last 15; exit 1
}
Write-Host "dl-project-setup: built Win32"

# The themed tool set, staged TOGETHER (gap 5): a deploy that replaces the BPL replaces every one of these, and a half-refreshed set
# (new view host, old console) disagrees on the --theme / IDE-theme contract. Each goes through stage-engine.ps1 (never a bare copy).
foreach ($tool in @(
    @('src\tools\view-host\Win64\Debug\drag-lint-view.exe', 'drag-lint-view.exe'),
    @('src\config\Win64\Release\drag-lint-config.exe',      'drag-lint-config.exe'),
    @('src\tools\convrules-editor\ConvRulesEditor.exe',     'ConvRulesEditor.exe'),
    @('src\tools\field-repo\dl-field-repo.exe',             'dl-field-repo.exe'),
    @('src\tools\field-repo\dl-field-repo-std.exe',         'dl-field-repo-std.exe'),
    @('src\tools\project-setup\dl-project-setup.exe',       'dl-project-setup.exe'),
    @('src\tools\uri-handler\Win64\Release\drag-lint-open.exe', 'drag-lint-open.exe'),
    @('features\generated\console-commands.json',           'console-commands.json'))) {
  & pwsh -NoProfile -File (Join-Path $repo "build\stage-engine.ps1") -FreshExe (Join-Path $repo $tool[0]) -Target (Join-Path $repo ("third_party\dll-win64\" + $tool[1]))
  if ($LASTEXITCODE -ne 0) { Write-Host ("PACK STOPPED: could not stage {0} into third_party\dll-win64" -f $tool[1]); exit 1 }
}
Write-Host "themed tool set staged together: view, config, editor, field repo (+std), project setup, console-commands.json"

}  # end -SkipBuild

# Every exe the archives copy must be on disk NOW (after the builds, or as it stands with -SkipBuild): refuse by name, before $rel is touched.
Test-PayloadInputs $false

$rel = if ($OutDir -ne "") { $OutDir } else { "C:\TEMP\rel-$Version" }
if (Test-Path $rel) { Remove-Item $rel -Recurse -Force }
$zips = @()
$engines = @()
foreach ($plat in 'win64','win32') {
  if ($plat -eq 'win64') { $exe = "src\cli\Win64\Release\drag-lint.exe"; $dll = "third_party\dll-win64" }
  else                   { $exe = "src\cli\Win32\Release\drag-lint.exe"; $dll = "third_party\dll-win32" }
  $stg = Join-Path $rel "drag-lint-v$Version-$plat"
  New-Item -ItemType Directory -Path (Join-Path $stg "rules"), (Join-Path $stg "docs\lint"),
                                     (Join-Path $stg "docs\converter"),
                                     (Join-Path $stg "convrules\vendor") -Force | Out-Null
  if (($plat -eq 'win64') -and ($EngineExe -ne "")) {
    Copy-Item -LiteralPath $EngineExe -Destination (Join-Path $stg "drag-lint.exe")
    Assert-EngineHash (Join-Path $stg "drag-lint.exe")
  } elseif (($plat -eq 'win32') -and ($EngineExe32 -ne "")) {
    Copy-Item -LiteralPath $EngineExe32 -Destination (Join-Path $stg "drag-lint.exe")
    Assert-EngineHash (Join-Path $stg "drag-lint.exe") $EngineSha25632
  } else {
    Copy-Item (Join-Path $BinRoot $exe) $stg
  }
  foreach ($d in 'tree-sitter-delphi13.dll','tree-sitter-dfm.dll','tree-sitter.dll') { Copy-Item (Join-Path $repo "$dll\$d") $stg }
  # sqlite3.dll: the engine loads it dynamically; without it a clean machine gets FTS5=False
  # and "-314 Cannot load vendor library". x64: Studio's bin64 (3.45.3). x86: the repo's own copy of the same
  # version from sqlite.org (build\README.md) -- Studio's x86 file is SQLite of 2015 without FTS5, `index` dies on it.
  $sqliteSrc = if ($plat -eq 'win64') { 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin64\sqlite3.dll' } else { Join-Path $repo 'third_party\dll-win32\sqlite3.dll' }
  if (-not (Test-Path -LiteralPath $sqliteSrc)) { Write-Host "PACK FAILED: $sqliteSrc missing"; exit 1 }
  Copy-Item $sqliteSrc $stg
  # VCRUNTIME140.dll (+ whatever else of the C runtime the engine and the parser DLLs import).
  $arch = if ($plat -eq 'win64') { 'x64' } else { 'x86' }
  $vcRedist = if ($plat -eq 'win64') { $VcRedistX64 } else { $VcRedistX86 }
  try { $vcAdded = @(Add-VcRuntime -Stage $stg -Arch $arch -RedistDir $vcRedist) }
  catch { Write-Host "PACK FAILED: $_" -ForegroundColor Red; exit 1 }
  Write-Host ("  C runtime beside the {0} engine: {1}" -f $plat, ($vcAdded -join ', '))
  # format-method (2.12): the method formatter is a program of its own (MPL-2.0) with parser DLLs of its own, so it has a folder
  # of its own, with its licence texts and its source.
  $fmt = Join-Path $stg 'yadf2'
  New-Item -ItemType Directory -Path $fmt -Force | Out-Null
  Copy-Item (Join-Path $repo ('third_party\yadf2\bin{0}\*' -f $plat.Substring(3))) $fmt
  Copy-Item (Join-Path $repo 'third_party\yadf2\LICENSE-*.txt'), (Join-Path $repo 'third_party\yadf2\YADF2-source.zip') $fmt
  try { [void](Add-VcRuntime -Stage $fmt -Arch $arch -RedistDir $vcRedist) }
  catch { Write-Host "PACK FAILED: $_" -ForegroundColor Red; exit 1 }
  Copy-Item (Join-Path $repo "rules\*.scm") (Join-Path $stg "rules")
  Copy-Item (Join-Path $repo "rules\*.json") (Join-Path $stg "rules")
  Copy-Item (Join-Path $repo "rules\rule-examples.jsonl") (Join-Path $stg "rules")
  Copy-Item (Join-Path $repo "rules\compiler-needs.tsv") (Join-Path $stg "rules")
  Copy-Item (Join-Path $repo "rules\builtin-symbols.txt") (Join-Path $stg "rules")
  Copy-Item (Join-Path $repo "rules\enum-persist-sinks.txt") (Join-Path $stg "rules")
  Copy-Item (Join-Path $repo "rules\form-object-without-field.exempt.txt") (Join-Path $stg "rules")
  Copy-Item (Join-Path $repo "rules\README.md") (Join-Path $stg "rules")
  # The IDE help line's offline feature list: the plugin reads <engine dir>\help\dl\index.json
  # first (spec 2026-10-23-ide-help-line 3.2); the website does not serve the JSON.
  New-Item -ItemType Directory -Path (Join-Path $stg "help\dl") -Force | Out-Null
  Copy-Item $helpIndex (Join-Path $stg "help\dl\index.json")
  foreach ($f in 'README.md','CHANGELOG.md','LICENSE','INSTALL.md') { Copy-Item (Join-Path $repo $f) $stg }
  if (Test-Path (Join-Path $repo "docs\AI-USAGE.md")) { Copy-Item (Join-Path $repo "docs\AI-USAGE.md") (Join-Path $stg "docs") }
  # "Three Ways to Read Delphi" -- background on the parsing layer this engine is
  # built on. Shipped in BOTH forms on purpose: the .md renders anywhere, and the
  # .html is the styled version the article was authored as, which is the one worth
  # reading offline. NOT copied blind -- a missing file here would fail the pack.
  foreach ($a in 'PARSING-LAYERS.md','PARSING-LAYERS.html') {
    $src = Join-Path $repo "docs\$a"
    if (Test-Path $src) { Copy-Item $src (Join-Path $stg "docs") }
    else { Write-Host "  WARNING: docs\$a is missing -- not in this release" -ForegroundColor Yellow }
  }
  # Wiki-blocks authoring guide (1.52): user-facing, so it ships in both archives.
  Copy-Item (Join-Path $repo "docs\wiki\Wiki-Blocks-Authoring.md") (Join-Path $stg "docs")
  Copy-Item (Join-Path $repo "docs\lint\REPORT-1-delphi-lint-landscape.md") (Join-Path $stg "docs\lint")
  Copy-Item (Join-Path $repo "docs\lint\REPORT-2-draglint-implementation-plan.md") (Join-Path $stg "docs\lint")

  # --- component converter ---------------------------------------------------
  # Copied WITHOUT a Test-Path guard on purpose: $ErrorActionPreference is Stop, so
  # a missing source fails the pack loudly. The one fail-open block in this script
  # (PARSING-LAYERS, above) is a deliberate exception and is announced when it fires;
  # everything here is required, and a release that quietly lost the rule books would
  # ship an editor with nothing to open.
  #
  # Rule books and the DSL reference go in BOTH archives: convert-scaffold /
  # convert-validate / convert-apply are CLI verbs, so a win32 user authors and
  # applies the same books, just without the GUI.
  Copy-Item (Join-Path $repo "docs\CONVERSION-RULES.md")         (Join-Path $stg "docs")
  Copy-Item (Join-Path $repo "docs\converter\convrules-dsl.md")  (Join-Path $stg "docs\converter")
  Copy-Item (Join-Path $repo "convrules\sample.rules")           (Join-Path $stg "convrules")
  Copy-Item (Join-Path $repo "convrules\BDE-to-FireDAC.rules")   (Join-Path $stg "convrules")
  Copy-Item (Join-Path $repo "convrules\vendor\*")               (Join-Path $stg "convrules\vendor")
  # Read beside the exe by the editor (ResolveCastLib) and named explicitly by
  # `convert-apply --castlib`, so it belongs at the archive ROOT on both platforms.
  Copy-Item (Join-Path $repo "docs\examples\convrules\casts.castlib") $stg
  # convrules-catalog.index is DELIBERATELY NOT copied. It stores ABSOLUTE paths
  # into this build machine's checkout, so shipping it hands the user a coverage
  # index that points at folders they do not have. The editor rebuilds it for the
  # real folder on the first "Rescan rules"; an absent index is the correct state.

  # The licence texts of the parts made by others that this archive holds (the setup has the same folder).
  New-Item -ItemType Directory -Path (Join-Path $stg "licenses") -Force | Out-Null
  # The whole folder, as the setup takes it: a new text cannot be left out.
  Copy-Item (Join-Path $repo "installer\licenses\*.txt") (Join-Path $stg "licenses")

  if ($plat -eq 'win64') {
    Copy-Item (Join-Path $BinRoot "src\tools\convrules-editor\ConvRulesEditor.exe") $stg
    Copy-Item (Join-Path $BinRoot "third_party\dll-win64\drag-lint-switch.exe") $stg
    Copy-Item (Join-Path $BinRoot "src\tools\view-host\Win64\Debug\drag-lint-view.exe") $stg
    Copy-Item (Join-Path $BinRoot "third_party\dll-win64\dl-console.exe") $stg
    # every end-user program ships in BOTH the zip and the setup (owner 2026-12-23): config, project setup, URI handler, graph viewer.
    Copy-Item (Join-Path $BinRoot "src\config\Win64\Release\drag-lint-config.exe") $stg
    Copy-Item (Join-Path $BinRoot "src\tools\project-setup\dl-project-setup.exe") $stg
    Copy-Item (Join-Path $BinRoot "src\tools\uri-handler\Win64\Release\drag-lint-open.exe") $stg
    $graphSrc = $payload | Where-Object { $_.Name -eq "drag_lint_graph.exe" }
    Copy-Item $(if ($graphSrc.Abs) { $graphSrc.Abs } else { Join-Path $BinRoot $graphSrc.Rel }) $stg
    Copy-Item (Join-Path $repo "features\generated\console-commands.json") $stg
    Copy-Item (Join-Path $repo "third_party\webview2\x64\WebView2Loader.dll") $stg
    Copy-Item (Join-Path $BinRoot "src\tools\field-repo\dl-field-repo.exe") $stg
    Copy-Item (Join-Path $BinRoot "src\tools\field-repo\dl-field-repo-std.exe") $stg
    if (@(Add-VcRuntime -Stage $stg -Arch 'x64' -RedistDir $VcRedistX64).Count -gt 0) { Write-Host "  C runtime: the tools needed more DLLs, added" }
    # The manual documents a GUI, so it ships only where the GUI does -- a manual
    # for an exe that is not in the archive is worse than no manual.
    Copy-Item (Join-Path $repo "docs\converter\convrules-editor-manual.md") (Join-Path $stg "docs\converter")
    # Data modules (1.67 PIPEMOD): modules\*.exe (PE32+) and modules\x86\dl-data-paradox.exe (PE32) from the staged
    # dll-win64; layout checked, each copy hash-asserted against its source and bitness-asserted. Never the test-only fake.
    try { $pmPacked = @(Copy-PipeModules -EngineDir (Join-Path $BinRoot "third_party\dll-win64") -Stage $stg) }
    catch { Write-Host "PACK FAILED: $_" -ForegroundColor Red; exit 1 }
    Write-Host ("  data modules: {0}" -f ($pmPacked -join ', '))
  } else {
    Write-Host "  note: ConvRulesEditor.exe is Win64-only -- omitted from the win32 archive" -ForegroundColor Yellow
    Write-Host "  note: dl-console.exe (and its console-commands.json) is Win64-only -- omitted from the win32 archive" -ForegroundColor Yellow
    Write-Host "  note: drag-lint-switch.exe is Win64-only (no Win32 platform in its .dproj) -- omitted from the win32 archive" -ForegroundColor Yellow
    Write-Host "  note: the data modules (modules\) belong to the Win64 engine -- omitted from the win32 archive" -ForegroundColor Yellow
  }
  # Run what is about to be zipped: index + query + cycles + lint a small demo on a bare PATH, and give the same
  # counts as every engine staged before it (win64 is the first). A failure refuses the pack, no zip is written.
  $engines += $stg
  & (Join-Path $PSScriptRoot "smoke-engine.ps1") -EngineDir $engines
  if ($LASTEXITCODE -ne 0) { Write-Host "PACK REFUSED: the $plat engine does not work (SMOKE FAIL lines above)" -ForegroundColor Red; exit 1 }
  $z = Join-Path $rel "drag-lint-v$Version-$plat.zip"
  Compress-Archive -Path $stg -DestinationPath $z
  Write-Host ("{0} -> {1:N0} bytes" -f $plat, (Get-Item $z).Length)
  # The editor ships in EVERY release (owner request 2026-09-30): open the finished
  # Win64 zip and require ConvRulesEditor.exe beside drag-lint.exe. Read from the
  # archive, not the staging folder, because the zip is what a user receives.
  if ($plat -eq 'win64') {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zf = [IO.Compression.ZipFile]::OpenRead($z)
    try { $names = @($zf.Entries | ForEach-Object { $_.FullName.Replace('\','/') }) }
    finally { $zf.Dispose() }
    $root = "drag-lint-v$Version-$plat"
    $pmNeed = @(Get-PipeModShipped | ForEach-Object { $_.Rel.Replace('\','/') })
    # The literal list below is parsed by featuregen (live surface: release payload exes) -- keep it a quoted list.
    foreach ($need in 'drag-lint.exe','ConvRulesEditor.exe','drag-lint-switch.exe','drag-lint-view.exe','WebView2Loader.dll','sqlite3.dll','vcruntime140.dll','dl-field-repo.exe','dl-field-repo-std.exe','dl-console.exe','drag-lint-config.exe','dl-project-setup.exe','drag-lint-open.exe','drag_lint_graph.exe') {
      if ($names -notcontains "$root/$need") {
        Write-Host "PACK FAILED: $z does not contain $root/$need" -ForegroundColor Red
        exit 1
      }
    }
    # data files of the payload (not exes: the registry check B reads the exe list above, so these are named apart)
    foreach ($data in 'console-commands.json', 'yadf2/YADF2.exe', 'yadf2/method-defaults.ini', 'yadf2/vcruntime140.dll', 'yadf2/YADF2-source.zip', 'yadf2/LICENSE-YADF2-MPL-2.0.txt') {
      if ($names -notcontains "$root/$data") {
        Write-Host "PACK FAILED: $z does not contain $root/$data" -ForegroundColor Red
        exit 1
      }
    }
    foreach ($need in $pmNeed) {
      if ($names -notcontains "$root/$need") {
        Write-Host "PACK FAILED: $z does not contain $root/$need" -ForegroundColor Red
        exit 1
      }
    }
    # Owner requirement (2026-12-23): users without Delphi 13 / the BPL run DL without the IDE. The engine in the zip is 64-bit and the Paradox
    # module is 32-bit (BDE); read both from the FINISHED zip, not the staging folder.
    $zf = [IO.Compression.ZipFile]::OpenRead($z)
    try {
      foreach ($chk in @(@("drag-lint.exe", 64), @("modules/x86/dl-data-paradox.exe", 32))) {
        $es = $zf.GetEntry("$root/" + $chk[0]).Open()
        try { $hd = New-Object byte[] 4096; [void]$es.Read($hd, 0, 4096) } finally { $es.Dispose() }
        $mach = [BitConverter]::ToUInt16($hd, [BitConverter]::ToInt32($hd, 0x3C) + 4)
        $bits = if ($mach -eq 0x8664) { 64 } elseif ($mach -eq 0x14C) { 32 } else { 0 }
        if ($bits -ne $chk[1]) { Write-Host ("PACK FAILED: {0} in {1} is {2}-bit, must be {3}-bit" -f $chk[0], $z, $bits, $chk[1]) -ForegroundColor Red; exit 1 }
      }
    } finally { $zf.Dispose() }
    if (@($names | Where-Object { $_ -match '/dl-data-fake\.exe$' }).Count) { Write-Host "PACK FAILED: $z contains the test-only dl-data-fake.exe" -ForegroundColor Red; exit 1 }
    Write-Host ("  verified: win64 zip holds drag-lint.exe, ConvRulesEditor.exe, drag-lint-switch.exe, dl-field-repo.exe, dl-field-repo-std.exe, dl-console.exe + console-commands.json and " + ($pmNeed -join ', '))
  }
  $zips += $z
}
# v165 LSP-B: the .vsix is a release asset, so it is packaged on EVERY pack (1.64 shipped
# without one: packaging sat behind the profile install and vsce was not installed).
# package.js restores node_modules with `npm ci` itself. -NoProfileInstall skips only the install.
& node (Join-Path $repo "editors\vscode\drag-lint\scripts\package.js")
if ($LASTEXITCODE -ne 0) { Write-Host "PACK STOPPED: vsix packaging failed" -ForegroundColor Red; exit 1 }
$vsixVer = (Get-Content (Join-Path $repo 'editors\vscode\drag-lint\package.json') -Raw | ConvertFrom-Json).version
$vsixSrc = Join-Path $repo "dist\drag-lint-$vsixVer.vsix"
if (-not (Test-Path -LiteralPath $vsixSrc)) { Write-Host "PACK STOPPED: $vsixSrc not produced" -ForegroundColor Red; exit 1 }
$vsix = Join-Path $rel "drag-lint-$vsixVer.vsix"
Copy-Item -LiteralPath $vsixSrc -Destination $vsix -Force
if (-not $NoProfileInstall) {
  & pwsh -NoProfile -File (Join-Path $PSScriptRoot "install-vsix-all-profiles.ps1")
  if ($LASTEXITCODE -ne 0) { Write-Host "PACK STOPPED: vsix install into a VS Code profile failed (-NoProfileInstall skips this step)" -ForegroundColor Red; exit 1 }
}
Write-Host ("ZIPS: " + ($zips -join " "))
Write-Host ("VSIX: " + $vsix)
