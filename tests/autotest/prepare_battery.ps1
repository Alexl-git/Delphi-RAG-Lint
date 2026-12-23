<#
  prepare_battery.ps1 -- create the UNTRACKED artifacts the battery's guards need,
  so a fresh git worktree does not fail ~7 guards on files that merely were never
  built. Idempotent: an artifact that already exists is left alone (-Force
  rebuilds all). Called by tests\run_battery.ps1 before it runs anything
  (skip with -SkipPrepare there).

  Artifacts (all gitignored; each is a guard prerequisite, not a product):
    tests\calls.sqlite                       run_mcp_protocol_guard
        = engine `index tests\fixtures\Calls.pas` (same as run_phase1_e2e.bat)
    tests\autotest\fixtures\lspproxy\Win64\Debug\LspStubServer.exe
                                             run_lsp_proxy_*_guard (dcc64)
    src\tools\lsp-switch\Win64\Debug\drag-lint-switch.exe
                                             run_lsp_switch_params_guard (msbuild)
    src\tools\uri-handler\Win64\Debug\drag-lint-open.exe
                                             run_uri_handler / run_protocol_verb (msbuild)
    tests\fixtures\T2..T7 *.exe              run_v021_doctests.bat (dcc64)
    src\cli\_D-RAG\drag-lint.sqlite          self-index several guards query
        = engine `index --project src\cli\drag-lint.dproj` (slow: minutes)
    src\delphi-plugin\_D-RAG\dclDragLintWizard.sqlite
                                             run_menu_drift_guard (plugin self-index)
        = engine `index --project src\delphi-plugin\dclDragLintWizard.dproj`; refreshed
          INCREMENTALLY on every run (a stale one makes that guard GUARD BROKEN)

  The ENGINE (src\cli\Win64\Debug\drag-lint.exe) is NOT built here -- run
  build\build_draglint_win64.bat first. Without it the two engine-made
  artifacts are reported as MISSING (exit 1), never silently skipped.

  Run from any CWD, pwsh 7. Exit 0 = every artifact present, 1 = something missing.
#>
[CmdletBinding()]
param(
  [string]$Exe = '',
  [switch]$Force,
  [switch]$SkipSelfIndex,
  # LENG v158: by default a worktree's staged third_party\dll-win64 exe is refreshed from THIS tree's build;
  # -KeepDeployedExe keeps the old behaviour (an existing staged exe is never replaced).
  [switch]$KeepDeployedExe,
  # -Only calls,stub : build just those prerequisites (a standalone guard runner needs two, not the
  # doctest/plugin/self-index set). Implies -SkipSelfIndex.
  [ValidateSet('calls','stub','switch')][string[]]$Only
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
if ($Only) { $SkipSelfIndex = $true }
$ErrorActionPreference = 'Continue'
$root  = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$rsvars = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat'
$work  = Join-Path $env:TEMP ("draglint-prepare-" + $PID)
New-Item -ItemType Directory -Force -Path $work | Out-Null
$script:missing = New-Object System.Collections.Generic.List[string]
# The engine must be runnable (sqlite3/tree-sitter beside it) before any step below indexes with it.
. (Join-Path $PSScriptRoot 'lib\EngineCompanions.ps1')
[void](Initialize-EngineCompanions -Exe $Exe)
# LENG v158: no modal error dialogs, and fail loud when a companion DLL is missing beside the engine.
if (Test-Path -LiteralPath $Exe) { Assert-EngineCompanions -Exe $Exe } else { [void](Set-NoErrorPopup) }
# a worktree has no deployed engine: stage this trees own build into its third_party\dll-win64 so default-Exe guards run (GD 148)
[void](Initialize-DeployedEngineStage -Repo $root -KeepDeployedExe:$KeepDeployedExe)

function Say([string]$m) { Write-Host "[prepare_battery] $m" }

# Run a 3-line wrapper .bat (rsvars -> cd -> command) with output to a log, per
# the delphi-build recipe. Returns the log path.
function Invoke-Wrapped([string]$Name, [string]$Cmd) {
  $bat = Join-Path $work "$Name.bat"
  $log = Join-Path $work "$Name.log"
  $lines = @('@echo off', ('call "{0}" >NUL' -f $rsvars), ('cd /d "{0}"' -f $root), $Cmd)
  [IO.File]::WriteAllText($bat, (($lines -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
  Start-Process -FilePath $bat -Wait -NoNewWindow -RedirectStandardOutput $log -RedirectStandardError "$log.err"
  $script:lastLog = $log
  return $log
}

function Need([string]$Path, [string]$What, [scriptblock]$Make) {
  if ((Test-Path -LiteralPath $Path) -and -not $Force) { Say "ok      $What"; return }
  Say "building $What"
  & $Make
  if (Test-Path -LiteralPath $Path) { Say "created $What" }
  else {
    Say "MISSING $What ($Path)"; $script:missing.Add($What)
    if ($script:lastLog -and (Test-Path -LiteralPath $script:lastLog)) { Select-String -LiteralPath $script:lastLog -Pattern 'Error|Fatal' | Select-Object -First 5 | ForEach-Object { Say ('  ' + $_.Line) } }
  }
}

# --- calls.sqlite --------------------------------------------------------
$calls = Join-Path $root 'tests\calls.sqlite'
if ((-not $Only) -or ($Only -contains 'calls')) { Need $calls 'tests\calls.sqlite' {
  if (Test-Path -LiteralPath $Exe) {
    if (Test-Path -LiteralPath $calls) { [IO.File]::Delete($calls) }
    $null = & { $ErrorActionPreference = 'Continue'; & $Exe index (Join-Path $root 'tests\fixtures\Calls.pas') --db $calls 2>&1 | ForEach-Object { "$_" } }
  } else { Say "  engine not built: $Exe (run build\build_draglint_win64.bat)" }
} }

# --- LspStubServer.exe -----------------------------------------------------
$stubDir = Join-Path $root 'tests\autotest\fixtures\lspproxy'
$stub = Join-Path $stubDir 'Win64\Debug\LspStubServer.exe'
if ((-not $Only) -or ($Only -contains 'stub')) { Need $stub 'LspStubServer.exe' {
  New-Item -ItemType Directory -Force -Path (Join-Path $stubDir 'Win64\Debug') | Out-Null
  $dcu = Join-Path $work 'dcu-stub'; New-Item -ItemType Directory -Force -Path $dcu | Out-Null
  $null = Invoke-Wrapped 'stub' ('dcc64 -NU"{0}" -E"{1}" -U"{2}" "{3}\LspStubServer.dpr"' -f $dcu, (Join-Path $stubDir 'Win64\Debug'), $stubDir, $stubDir)
} }

# --- drag-lint-switch.exe (also -Only switch: the three lsp_switch guards self-prepare it) ----
$sw = Join-Path $root 'src\tools\lsp-switch\Win64\Debug\drag-lint-switch.exe'
if ((-not $Only) -or ($Only -contains 'switch')) { Need $sw 'drag-lint-switch.exe' {
  $null = Invoke-Wrapped 'switch' 'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal src\tools\lsp-switch\drag-lint-switch.dproj'
} }

if (-not $Only) {

# --- drag-lint-open.exe (X-06) ---------------------------------------------
# Built from THIS tree (1.69): it used to be copied from the main checkout, i.e. another tree's binary.
$openExe = Join-Path $root 'src\tools\uri-handler\Win64\Debug\drag-lint-open.exe'
Need $openExe 'drag-lint-open.exe' {
  $null = Invoke-Wrapped 'open' 'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal src\tools\uri-handler\drag-lint-open.dproj'
}

# --- T2..T7 doctest fixtures -----------------------------------------------
$fx = Join-Path $root 'tests\fixtures'
$srcDirs = ((Get-ChildItem -LiteralPath (Join-Path $root 'src') -Directory | ForEach-Object { $_.FullName }) + (Join-Path $root 'third_party\delphi-tree-sitter')) -join ';'
foreach ($t in 'T2_typecheck','T3_regions','T4_xmldoc','T5_pasdoc','T6_dispatch','T7_storage') {
  $fxExe = Join-Path $fx "$t.exe"
  Need $fxExe "$t.exe" {
    $dcu = Join-Path $work "dcu-$t"; New-Item -ItemType Directory -Force -Path $dcu | Out-Null
    $null = Invoke-Wrapped $t ('dcc64 "-NSSystem;System.Win;Winapi;Data" -NU"{0}" -E"{1}" -U"{2}" "{3}\{4}.dpr"' -f $dcu, $fx, $srcDirs, $fx, $t)
  }
}

# --- v164 test exes (R0/R1/R2 field-repo lint) + DLTester1 (DTEST0) -------
# Each lane bat is itself a 3-line rsvars wrapper; run it from Invoke-Wrapped so its output lands in a log.
foreach ($t in @(@{ Exe = 'V164RepoFactsTests';  Bat = '_build_v164_repofacts_tests_local.bat' },
                 @{ Exe = 'V164RepoDfmTests';    Bat = '_build_v164_repodfm_tests_local.bat' },
                 @{ Exe = 'V164RepoLookupTests'; Bat = '_build_v164_repolookup_tests_local.bat' },
                 @{ Exe = 'V165RepoExtTests';    Bat = '_build_v165_repoext_tests_local.bat' },
                 @{ Exe = 'V165RepoExt2Tests';   Bat = '_build_v165_repoext2_tests_local.bat' })) {
  $tExe = Join-Path $root ('tests\' + $t.Exe + '.exe')
  Need $tExe ($t.Exe + '.exe') { $null = Invoke-Wrapped $t.Exe ('call "{0}"' -f (Join-Path $root ('build\' + $t.Bat))) }
}
$dlt = Join-Path $root 'tests\dltester\Win64\Debug\DLTester1.exe'
Need $dlt 'DLTester1.exe' { $null = & { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -File (Join-Path $root 'tests\dltester\build_dltester.ps1') -Tester DLTester1 2>&1 } | ForEach-Object { "$_" } }

# BATTERYPREREQ25: DLTester1.exe can exist without its sibling stub-engine.exe (an older build): build_dltester.ps1 step 2b makes it.
$stubEng = Join-Path $root 'tests\dltester\Win64\Debug\stub-engine.exe'
Need $stubEng 'stub-engine.exe' { $null = & { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -File (Join-Path $root 'tests\dltester\build_dltester.ps1') -Tester DLTester1 2>&1 } | ForEach-Object { "$_" } }

# --- battery inputs (tests\dltester\battery\battery-inputs.tsv, kind=input) ---
# Optional data a twin SKIPs without. Provided under $env:DL_BATTERY_INPUTS (default C:\TEMP\battery-inputs); DLBattery.exe sets each twin's
# env var to it. A source that is not there is reported MISSING-INPUT (not an error of this script: the battery lists it as INPUT-MISSING).
$inRoot = if ($env:DL_BATTERY_INPUTS) { $env:DL_BATTERY_INPUTS } else { 'C:\TEMP\battery-inputs' }
[void][IO.Directory]::CreateDirectory($inRoot)
$loaderSrc = 'C:\Projects\Loader2019'
$loaderDst = Join-Path $inRoot 'Loader2019'
if (Test-Path -LiteralPath $loaderDst) { Say 'ok      input Loader2019 copy' }
elseif (Test-Path -LiteralPath $loaderSrc) { Copy-Item -LiteralPath $loaderSrc -Destination $loaderDst -Recurse -Force; Say "created input Loader2019 copy ($loaderDst)" }
else { Say "MISSING-INPUT Loader2019 copy: $loaderSrc is not there (CYC loader-gate twin will SKIP)" }
$dfmDst = Join-Path $inRoot 'tree-sitter-dfm.dll'
if (Test-Path -LiteralPath $dfmDst) { Say 'ok      input old tree-sitter-dfm.dll' }
elseif ($env:DRAGLINT_OLD_EXE -and (Test-Path -LiteralPath (Join-Path (Split-Path -Parent $env:DRAGLINT_OLD_EXE) 'tree-sitter-dfm.dll'))) {
  Copy-Item -LiteralPath (Join-Path (Split-Path -Parent $env:DRAGLINT_OLD_EXE) 'tree-sitter-dfm.dll') -Destination $dfmDst -Force
  Say "created input old tree-sitter-dfm.dll (from beside DRAGLINT_OLD_EXE)"
} else { Say 'MISSING-INPUT old tree-sitter-dfm.dll: no previous-release engine (DRAGLINT_OLD_EXE) to copy it from (grammar A/B twin will SKIP)' }
if (Test-Path -LiteralPath (Join-Path $inRoot 'CLIENT-Micronite2027.sqlite')) { Say 'ok      input CLIENT-Micronite2027.sqlite' }
else { Say "MISSING-INPUT CLIENT-Micronite2027.sqlite: owner-supplied frozen clone, put it in $inRoot (checks that need it will SKIP)" }
}
# --- self-index ----------------------------------------------------------
if (-not $SkipSelfIndex) {
  $self = Join-Path $root 'src\cli\_D-RAG\drag-lint.sqlite'
  Need $self 'src\cli\_D-RAG\drag-lint.sqlite (self-index)' {
    if (Test-Path -LiteralPath $Exe) {
      New-Item -ItemType Directory -Force -Path (Split-Path $self) | Out-Null
      $o = & { $ErrorActionPreference = 'Continue'; & $Exe index --project (Join-Path $root 'src\cli\drag-lint.dproj') --db $self 2>&1 | ForEach-Object { "$_" } } | Out-String
      if (-not (Test-Path -LiteralPath $self)) { Say ('  engine output tail: ' + (($o -split "`n" | Select-Object -Last 3) -join ' | ')) }
    } else { Say "  engine not built: $Exe" }
  }
  # Plugin self-index (run_menu_drift_guard). Unlike the artifacts above it is
  # refreshed on EVERY run, incrementally (seconds when nothing changed): an
  # existing-but-stale index would make the guard refuse with exit 3.
  $plug = Join-Path $root 'src\delphi-plugin\_D-RAG\dclDragLintWizard.sqlite'
  if (Test-Path -LiteralPath $Exe) {
    New-Item -ItemType Directory -Force -Path (Split-Path $plug) | Out-Null
    Say 'refreshing src\delphi-plugin\_D-RAG\dclDragLintWizard.sqlite (plugin self-index, incremental)'
    $o = & { $ErrorActionPreference = 'Continue'; & $Exe index --project (Join-Path $root 'src\delphi-plugin\dclDragLintWizard.dproj') --db $plug 2>&1 | ForEach-Object { "$_" } } | Out-String
    if (-not (Test-Path -LiteralPath $plug)) { Say ('  engine output tail: ' + (($o -split "`n" | Select-Object -Last 3) -join ' | ')) }
  } else { Say "  engine not built: $Exe" }
  if (Test-Path -LiteralPath $plug) { Say 'ok      plugin self-index' }
  else { Say "MISSING plugin self-index ($plug)"; $script:missing.Add('plugin self-index') }
}

if (Test-Path -LiteralPath $work) { [IO.Directory]::Delete($work, $true) }
if ($script:missing.Count -gt 0) {
  Say ("MISSING: " + ($script:missing -join ', ') + ' -- guards that need them will fail')
  exit 1
}
Say 'all battery prerequisites present'
exit 0
