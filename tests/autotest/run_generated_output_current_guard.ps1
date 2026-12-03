#Requires -Version 7.3
# Run with pwsh (PowerShell 7.3+), not powershell.exe (5.1).
<#
  run_generated_output_current_guard.ps1 -- featuregen must have nothing left to rewrite.

  `featuregen build --check` renders every ported output (src\cli\DRagLint.CLI.HelpText.pas, the
  docs\wiki pages, the README / AI-USAGE dl:registry blocks, features\generated\manifest.json and
  cli-reference.md) in memory and exits 1 when any file differs on disk. A hand-edited or stale
  generated file is silently overwritten by the next `featuregen build`, so the edit (or the CLI
  change whose help text was never regenerated) is lost: this guard fails first.

  Real run: featuregen build --check against -Repo -> must exit 0 with changed=0.
  Positive control (a guard that cannot fail proves nothing): a scratch repo (junctions to the
  repo's folders, a real COPY of src\cli) must go
     unedited                          -> exit 0
     DRagLint.CLI.HelpText.pas edited  -> exit 1 and changed>=1
  GUARD BROKEN (exit 1) if featuregen.exe or the engine is missing, or the control does not behave.

  Parameters:
    -Repo     repo root (default: two levels above this script)
    -Engine   drag-lint.exe whose live surface featuregen reads (default: lib\DefaultEngineExe.ps1)
    -WorkDir  scratch folder for the control (created, removed on exit; unique per process)
#>
[CmdletBinding()]
param([string]$Repo = '',
      [string]$Engine = '',
      [string]$WorkDir = '')
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
if (-not $Engine) { $Engine = [string](& "$PSScriptRoot\lib\DefaultEngineExe.ps1") }
if (-not $WorkDir) { $WorkDir = Join-Path $env:TEMP "drag-lint-generated-current-guard-$PID" }
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $s = if ($Ok) { 'PASS' } else { 'FAIL' }
  $c = if ($Ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $Name, $Detail) -ForegroundColor $c
  if (-not $Ok) { $script:Failed = $true }
}
function Stop-Broken([string]$Msg) { Write-Host "GUARD BROKEN: $Msg" -ForegroundColor Red; exit 1 }
Write-Host '== generated output current guard (featuregen build --check) ==' -ForegroundColor Cyan
. (Join-Path $Repo 'tools\featuregen-ensure.ps1')
try { $exe = Get-FeatureGenExe -Repo $Repo }
catch { Stop-Broken "$($_.Exception.Message) (build\_build_featuregen_local.bat builds it)" }
if (-not (Test-Path -LiteralPath $Engine)) { Stop-Broken "engine not found: $Engine (pass -Engine)" }
function Invoke-Check([string]$RepoDir) {
  $out = & { $ErrorActionPreference = 'Continue'; & $exe build --check --engine $Engine --repo $RepoDir 2>&1 } | Out-String
  $rc = $LASTEXITCODE
  $m = [regex]::Match($out, 'changed=(\d+)')
  [pscustomobject]@{ Rc = $rc; Changed = $(if ($m.Success) { [int]$m.Groups[1].Value } else { -1 }); Out = $out.Trim() }
}
$help = 'src\cli\DRagLint.CLI.HelpText.pas'
if (-not (Test-Path -LiteralPath (Join-Path $Repo $help))) { Stop-Broken "$help missing under $Repo" }
$scratch = Join-Path $WorkDir 'repo'
try {
  # ---- positive control on a scratch repo ------------------------------------------------
  if (Test-Path -LiteralPath $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
  [void][IO.Directory]::CreateDirectory("$scratch\src\cli")
  foreach ($d in Get-ChildItem -LiteralPath $Repo -Force) {
    if ($d.Name -in 'src', '.git') { continue }
    if ($d.PSIsContainer) { New-Item -ItemType Junction -Path "$scratch\$($d.Name)" -Target $d.FullName | Out-Null }
    else { Copy-Item -LiteralPath $d.FullName -Destination "$scratch\$($d.Name)" }
  }
  foreach ($d in Get-ChildItem -LiteralPath "$Repo\src" -Force) {
    if ($d.Name -eq 'cli') { continue }
    if ($d.PSIsContainer) { New-Item -ItemType Junction -Path "$scratch\src\$($d.Name)" -Target $d.FullName | Out-Null }
    else { Copy-Item -LiteralPath $d.FullName -Destination "$scratch\src\$($d.Name)" }
  }
  Copy-Item -Path "$Repo\src\cli\*" -Destination "$scratch\src\cli" -Recurse -Force
  $base = Invoke-Check $scratch
  if ($base.Rc -ne 0) {
    # the real tree may itself be stale; the control needs a clean baseline to prove anything
    Write-Host $base.Out
    Check 'control baseline: the unedited scratch copy exits 0' $false "(rc=$($base.Rc); the real tree is stale, regenerate with featuregen build)"
  } else {
    $hp = Join-Path $scratch $help
    [IO.File]::AppendAllText($hp, "// hand edit`r`n", [Text.Encoding]::ASCII)
    $red = Invoke-Check $scratch
    if (($red.Rc -ne 1) -or ($red.Changed -lt 1)) {
      Stop-Broken "positive control: a hand-edited HelpText.pas gave rc=$($red.Rc) changed=$($red.Changed), expected rc=1 changed>=1"
    }
    Check 'control: unedited scratch repo exits 0' $true "(changed=$($base.Changed))"
    Check 'control: hand-edited HelpText.pas exits 1' $true "(changed=$($red.Changed))"
    # ---- the real tree --------------------------------------------------------------------
    $real = Invoke-Check $Repo
    if ($real.Rc -ne 0) { Write-Host $real.Out }
    Check 'featuregen would rewrite nothing (HelpText.pas, wiki pages, README/AI-USAGE blocks, features\generated)' ($real.Rc -eq 0) "(rc=$($real.Rc) changed=$($real.Changed))"
  }
} finally {
  if (Test-Path -LiteralPath $WorkDir) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { Write-Host "note: could not remove $WorkDir" } }
}
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'PASS' -ForegroundColor Green
exit 0
