#Requires -Version 7.3
<#
  deploy-www-help.ps1 -- DEPLOY step (1.62 TAILS161): regenerate the website help set WWW\help\dl\ on disk.

    pwsh -NoProfile -File tools\deploy-www-help.ps1 [-Repo <main tree root>] [-CheckOnly]

  Why: a release's `featuregen build --all` run inside a lane worktree writes the website set under THAT worktree
  (features\site-format.json "root" is relative to --repo and WWW\ is absent there), so the real WWW\help\dl\ stayed
  stale (1.61: 53 pages stale, 4 missing). Run this against the MAIN tree after the release commit is on main: it
  builds the exe if needed (tools\featuregen-ensure.ps1), runs `build --site` and then `build --site --check`
  (exit 1 = still stale), and prints how many paths changed in the WWW repo for the WEBSITE team to commit there.
  It never stages or commits anything: WWW\ is its own local repo and is never `git add`ed from this one.

  -CheckOnly  writes nothing: only `build --site --check` (exit 1 lists what would change).
  Exit 0 = WWW\help\dl is current; 1 = stale, or the tool / engine / WWW folder is missing (never a pass).
#>
[CmdletBinding()]
param([string]$Repo = (Split-Path -Parent $PSScriptRoot), [switch]$CheckOnly)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$Repo = (Resolve-Path -LiteralPath $Repo).Path
. (Join-Path $PSScriptRoot 'featuregen-ensure.ps1')
$engine = Join-Path $Repo 'third_party\dll-win64\drag-lint.exe'
$www = Join-Path $Repo 'WWW\help\dl'
if (-not (Test-Path -LiteralPath (Join-Path $Repo 'WWW'))) {
  Write-Host "deploy-www-help: BROKEN -- $Repo has no WWW\ folder (a lane worktree?): run this against the main tree" -ForegroundColor Red
  exit 1
}
if (-not (Test-Path -LiteralPath $engine)) {
  Write-Host "deploy-www-help: BROKEN -- engine not found: $engine" -ForegroundColor Red
  exit 1
}
try { $exe = Get-FeatureGenExe -Repo $Repo }
catch {
  Write-Host "deploy-www-help: BROKEN -- $($_.Exception.Message) (build\_build_featuregen_local.bat builds it, or set FEATUREGEN_EXE)" -ForegroundColor Red
  exit 1
}
if (-not $CheckOnly) {
  & $exe build --site --repo $Repo --engine $engine
  if ($LASTEXITCODE -ne 0) {
    Write-Host "deploy-www-help: featuregen build --site failed (exit $LASTEXITCODE)" -ForegroundColor Red
    exit 1
  }
}
& $exe build --site --check --repo $Repo --engine $engine
if ($LASTEXITCODE -ne 0) {
  Write-Host "deploy-www-help: $www is stale (see the list above)" -ForegroundColor Red
  exit 1
}
$wwwGit = Join-Path $Repo 'WWW'
if (Test-Path -LiteralPath (Join-Path $wwwGit '.git')) {
  $changed = @(& git -C $wwwGit status --short -- help/dl)
  Write-Host ("deploy-www-help: {0} path(s) changed in the WWW repo under help/dl -- WEBSITE commits them there" -f $changed.Count)
}
Write-Host 'deploy-www-help: WWW\help\dl is current' -ForegroundColor Green
exit 0
