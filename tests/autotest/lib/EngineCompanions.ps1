<#
  EngineCompanions.ps1 -- dot-source helper: make a worktree-built engine runnable and
  its rules\ catalogue current, the way build\build_draglint_win64.bat does, WITHOUT the
  deploy step (that bat copies into third_party\dll-win64, which a lane must never do).

  WHY THIS EXISTS (1.40 lane guard, GUARD-STANDALONE / RULES-STALE-DIR / GUARD-RED-LSP):
    * A fresh worktree that only ran `msbuild drag-lint.dproj` has src\cli\Win64\Debug\
      drag-lint.exe with NO companions beside it. It starts, prints nothing and exits
      non-zero (no sqlite3.dll / tree-sitter dlls), so `index` writes no DB and a guard
      reports a misleading "FATAL: index produced no library DB" / "test db not found".
    * <exe-dir>\rules is a gitignored COPY of repo rules\; it goes stale (113 files vs 197
      seen) and docs_sync / feature-registry then compare README counts with a stale
      catalogue and fail falsely.

  Initialize-EngineCompanions -Exe <path> [-Repo <root>]
    Acts ONLY when -Exe is <Repo>\src\cli\Win64\Debug\drag-lint.exe (a build output of this
    very tree). Any other exe (the deployed dll-win64 one, a baseline copy) is returned
    untouched: those are somebody else's artefacts, and the stage must never edit them.
    Copies, only when missing or older than the source: tree-sitter*.dll (from
    third_party\dll-win64), casts.castlib, sqlite3.dll (Studio 37.0 bin64).
    Mirrors rules\*.scm|*.json|builtin-symbols.txt|enum-persist-sinks.txt|form-object-without-field.exempt.txt into <exe-dir>\rules,
    deleting orphans (an orphan .scm would load beside its replacement under the same id).
  Returns $true when it staged (or found current), $false when -Exe is not a build output
  of this tree (nothing touched).
#>
function Initialize-EngineCompanions {
  [CmdletBinding()]
  param(
    [Parameter(Mandatory)][string] $Exe,
    [string] $Repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path,
    [string] $SqliteSrc = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin64\sqlite3.dll'
  )
  if (-not (Test-Path -LiteralPath $Exe)) { return $false }
  $exeDir  = Split-Path -Parent (Resolve-Path -LiteralPath $Exe).Path
  $buildDir = Join-Path (Resolve-Path -LiteralPath $Repo).Path 'src\cli\Win64\Debug'
  if (-not (Test-Path -LiteralPath $buildDir)) { return $false }
  if ((Resolve-Path -LiteralPath $exeDir).Path -ne (Resolve-Path -LiteralPath $buildDir).Path) { return $false }

  function CopyIfNewer([string]$Src, [string]$Dst) {
    if (-not (Test-Path -LiteralPath $Src)) { return }
    if ((-not (Test-Path -LiteralPath $Dst)) -or ((Get-Item -LiteralPath $Src).LastWriteTimeUtc -gt (Get-Item -LiteralPath $Dst).LastWriteTimeUtc)) {
      Copy-Item -LiteralPath $Src -Destination $Dst -Force
    }
  }
  foreach ($dll in (Get-ChildItem -LiteralPath (Join-Path $Repo 'third_party\dll-win64') -Filter 'tree-sitter*.dll' -ErrorAction SilentlyContinue)) {
    CopyIfNewer $dll.FullName (Join-Path $exeDir $dll.Name)
  }
  CopyIfNewer (Join-Path $Repo 'docs\examples\convrules\casts.castlib') (Join-Path $exeDir 'casts.castlib')
  CopyIfNewer $SqliteSrc (Join-Path $exeDir 'sqlite3.dll')

  $rulesSrc = Join-Path $Repo 'rules'
  $rulesDst = Join-Path $exeDir 'rules'
  if (Test-Path -LiteralPath $rulesSrc) {
    [void](New-Item -ItemType Directory -Force -Path $rulesDst)
    $want = @(Get-ChildItem -LiteralPath $rulesSrc -File | Where-Object { $_.Extension -in '.scm', '.json' -or $_.Name -in 'builtin-symbols.txt', 'enum-persist-sinks.txt', 'form-object-without-field.exempt.txt' })
    $wantNames = @($want | ForEach-Object { $_.Name })
    foreach ($old in (Get-ChildItem -LiteralPath $rulesDst -File | Where-Object { $_.Extension -in '.scm', '.json' -and $wantNames -notcontains $_.Name })) {
      [IO.File]::Delete($old.FullName)
    }
    foreach ($f in $want) {
      $dst = Join-Path $rulesDst $f.Name
      if ((-not (Test-Path -LiteralPath $dst)) -or ((Get-Item -LiteralPath $dst).Length -ne $f.Length) -or ((Get-Item -LiteralPath $dst).LastWriteTimeUtc -lt $f.LastWriteTimeUtc)) {
        Copy-Item -LiteralPath $f.FullName -Destination $dst -Force
      }
    }
  }
  return $true
}

<#
  Initialize-DeployedEngineStage -Repo <root>   (GD 148, 1.39 #9)
    ~1000 guards default -Exe to <Repo>\third_party\dll-win64\drag-lint.exe, which a fresh worktree does not have
    (the deploy step is the controller's). When that exe is missing and this tree's own build output
    <Repo>\src\cli\Win64\Debug\drag-lint.exe exists, copy it plus its companions (*.dll, casts.castlib, rules\)
    into the worktree's OWN third_party\dll-win64 (gitignored), so a worktree battery does not start with
    hundreds of "exe not found". In the MAIN checkout an existing dll-win64 exe is NEVER touched (that is the
    deployed artefact); in a WORKTREE one whose bytes differ from the build is replaced (v159 BATT), unless
    -KeepDeployedExe.
    NEVER copies a drag-lint.json (1.67 ENGSTAGE-SAFE, the Copy-EngineFolder rule of MANIFEST-SAFE M5): the build
    folder's one is left behind, and a manifest already in dll-win64 is not touched.
    Returns $true when it staged, $false when nothing was done.
#>
function Initialize-DeployedEngineStage {
  [CmdletBinding()]
  param([string] $Repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path, [switch] $KeepDeployedExe)
  $dst = Join-Path $Repo 'third_party\dll-win64'
  $built = Join-Path $Repo 'src\cli\Win64\Debug'
  # LENG v158: in a git WORKTREE (.git is a FILE) the dll-win64 is this tree's own, so a stale staged exe is refreshed from the
  # build; in the main checkout (.git is a directory) it is the deployed artefact and is never touched. -KeepDeployedExe = old behaviour.
  $isWorktree = Test-Path -LiteralPath (Join-Path $Repo '.git') -PathType Leaf
  # v159 BATT: "stale" = the staged bytes are not the build's bytes. The 1.58 rule compared mtimes, so a main-tree
  # deploy copied in AFTER this tree's build (Copy-Item keeps the newer source mtime) survived and the battery
  # measured the main exe. Size first, then SHA256 -- an mtime says nothing about which binary it is.
  $builtExe = Join-Path $built 'drag-lint.exe'
  $dstExe = Join-Path $dst 'drag-lint.exe'
  $stale = $isWorktree -and -not $KeepDeployedExe -and (Test-Path -LiteralPath $builtExe) -and (Test-Path -LiteralPath $dstExe) -and
    (((Get-Item -LiteralPath $builtExe).Length -ne (Get-Item -LiteralPath $dstExe).Length) -or
     ((Get-FileHash -LiteralPath $builtExe -Algorithm SHA256).Hash -ne (Get-FileHash -LiteralPath $dstExe -Algorithm SHA256).Hash))
  if ((Test-Path -LiteralPath (Join-Path $dst 'drag-lint.exe')) -and -not $stale) { return $false }
  if (-not (Test-Path -LiteralPath (Join-Path $built 'drag-lint.exe'))) { return $false }
  [void](New-Item -ItemType Directory -Force -Path $dst)
  # 1.67 ENGSTAGE-SAFE (same rule as Copy-EngineFolder, MANIFEST-SAFE M5): never stage a drag-lint.json.
  foreach ($f in (Get-ChildItem -LiteralPath $built -File | Where-Object { $_.Extension -in '.exe', '.dll' -or $_.Name -eq 'casts.castlib' })) {
    Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $dst $f.Name) -Force
  }
  if (Test-Path -LiteralPath (Join-Path $built 'rules')) {
    Copy-Item -LiteralPath (Join-Path $built 'rules') -Destination $dst -Recurse -Force
  }
  return $true
}

<#
  Set-NoErrorPopup -- LENG v158. Put THIS process (and every child it launches) into
  no-hard-error-popup mode: SEM_FAILCRITICALERRORS | SEM_NOGPFAULTERRORBOX | SEM_NOOPENFILEERRORBOX.
  An engine copy that lost a companion DLL then dies with exit code 0xC0000135 instead of a
  modal "drag-lint.exe - System Error" box that stalls an unattended battery for hours.
  Idempotent; returns the resulting error mode.
#>
function Set-NoErrorPopup {
  [CmdletBinding()] param()
  if (-not ('DlErrMode.Native' -as [type])) {
    Add-Type -Namespace DlErrMode -Name Native -MemberDefinition @"
[System.Runtime.InteropServices.DllImport("kernel32.dll")] public static extern uint SetErrorMode(uint uMode);
"@
  }
  $want = [uint32]0x8007   # FAILCRITICALERRORS 1 | NOGPFAULTERRORBOX 2 | NOALIGNMENTFAULTEXCEPT 4 | NOOPENFILEERRORBOX 0x8000
  $old = [DlErrMode.Native]::SetErrorMode($want)
  [void][DlErrMode.Native]::SetErrorMode([uint32]($old -bor $want))
  return [uint32]($old -bor $want)
}

<#
  Test-EngineCompanions -Exe <path> [-RequireConfig]   (LENG v158; -RequireConfig 1.62 TESTINFRA3)
    An engine copy is only runnable with sqlite3.dll and at least one tree-sitter*.dll beside it.
    -RequireConfig also demands drag-lint.json beside the exe: a copy without it runs without the platform library
    and gives other counts (G79 / LINTSCOPE). Off by default: a bare build output legitimately lacks it.
    Returns [pscustomobject] Ok / Missing (names) / Message. Never throws, never launches the exe.
#>
function Test-EngineCompanions {
  [CmdletBinding()] param([Parameter(Mandatory)][string] $Exe, [switch] $RequireConfig)
  $missing = New-Object System.Collections.Generic.List[string]
  if (-not (Test-Path -LiteralPath $Exe -PathType Leaf)) {
    $missing.Add('the exe itself')
    return [pscustomobject]@{ Ok = $false; Missing = $missing.ToArray(); Message = "engine exe not found: $Exe" }
  }
  $dir = Split-Path -Parent (Resolve-Path -LiteralPath $Exe).Path
  if (@(Get-ChildItem -LiteralPath $dir -Filter 'tree-sitter*.dll' -File -ErrorAction SilentlyContinue).Count -eq 0) { $missing.Add('tree-sitter*.dll') }
  if (-not (Test-Path -LiteralPath (Join-Path $dir 'sqlite3.dll'))) { $missing.Add('sqlite3.dll') }
  if ($RequireConfig -and -not (Test-Path -LiteralPath (Join-Path $dir 'drag-lint.json'))) { $missing.Add('drag-lint.json') }
  if ($missing.Count -gt 0) {
    return [pscustomobject]@{ Ok = $false; Missing = $missing.ToArray(); Message = ("engine copy {0} has no companion DLLs beside it: {1}. Copy the WHOLE engine folder (Copy-EngineFolder), not drag-lint.exe alone." -f $Exe, ($missing -join ', ')) }
  }
  return [pscustomobject]@{ Ok = $true; Missing = @(); Message = 'ok' }
}

<#
  Assert-EngineCompanions -Exe <path> [-ExitCode 2] [-RequireConfig]   (LENG v158)
    Fails LOUD before an engine copy is launched: prints the message and `exit`s the calling script
    with a non-zero code when a companion DLL is missing. Also switches on no-popup mode, so a DLL
    that disappears later is an exit code, not a dialog.
#>
function Assert-EngineCompanions {
  [CmdletBinding()] param([Parameter(Mandatory)][string] $Exe, [int] $ExitCode = 2, [switch] $RequireConfig)
  [void](Set-NoErrorPopup)
  $r = Test-EngineCompanions -Exe $Exe -RequireConfig:$RequireConfig
  if (-not $r.Ok) { Write-Host ("ENGINE COMPANIONS MISSING: " + $r.Message) -ForegroundColor Red; exit $ExitCode }
}

<#
  Copy-EngineFolder -Source <engine dir> -Dest <dir> [-IncludeManifest <manifest you wrote>]   (LENG v158; M5 1.67)
    Copies the WHOLE engine folder -- exe, every DLL, tool exes, casts.castlib and rules\ -- so a lane / battery
    copy is never exe-alone. Skips *.bak*, logs and IDE package files.
    NEVER copies the source folder's drag-lint.json (1.67 MANIFEST-SAFE M5, incident 2026-12-05: a lane copy of
    dll-win64 kept the real manifest, and a fixture's `index --all` re-indexed 5 real ORM3 DBs). A caller whose run
    needs a manifest writes its own and passes it as -IncludeManifest: that file is copied to <Dest>\drag-lint.json.
    Refused (throws): the source folder's own drag-lint.json, and any ...\third_party\dll-win*\drag-lint.json.
    Returns the path of <Dest>\drag-lint.exe.
#>
function Copy-EngineFolder {
  [CmdletBinding()] param([Parameter(Mandatory)][string] $Source, [Parameter(Mandatory)][string] $Dest, [string] $IncludeManifest = '')
  if ($IncludeManifest) {
    $own = [IO.Path]::GetFullPath($IncludeManifest)
    if (-not (Test-Path -LiteralPath $own -PathType Leaf)) { throw "Copy-EngineFolder: -IncludeManifest $own does not exist" }
    if ($own -ieq [IO.Path]::GetFullPath((Join-Path $Source 'drag-lint.json'))) { throw "Copy-EngineFolder: -IncludeManifest names the source folder's own drag-lint.json ($own); write a manifest of your own" }
    if ($own -match '\\third_party\\dll-win(32|64)\\drag-lint\.json$') { throw "Copy-EngineFolder: -IncludeManifest names a deployed / tracked engine manifest ($own); write a manifest of your own" }
  }
  [void](New-Item -ItemType Directory -Force -Path $Dest)
  foreach ($f in (Get-ChildItem -LiteralPath $Source -File | Where-Object { ($_.Name -notmatch '\.bak|\.log$|\.bpl$|\.dcp$|\.rsm$|\.txt$') -and ($_.Name -ne 'drag-lint.json') })) {
    Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $Dest $f.Name) -Force
  }
  if ($IncludeManifest) { Copy-Item -LiteralPath $own -Destination (Join-Path $Dest 'drag-lint.json') -Force }
  if (Test-Path -LiteralPath (Join-Path $Source 'rules')) {
    Copy-Item -LiteralPath (Join-Path $Source 'rules') -Destination $Dest -Recurse -Force
  }
  return (Join-Path $Dest 'drag-lint.exe')
}

# LENG v158: dot-sourcing this helper switches on no-popup mode.
[void](Set-NoErrorPopup)
