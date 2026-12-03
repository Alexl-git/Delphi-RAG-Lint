<#
  OldEngineBelow.ps1 -- v164 BATTFIX2. Prints a frozen release engine OLDER than -Below for a runner whose
  "old" checks need a specific pre-release index (the v163 runners need a PRE-1.63 engine).
  run_battery sets DRAGLINT_OLD_EXE to the PREVIOUS release, which is right for old-vs-new runners but on the
  1.64 battery is 1.63 itself -- a 1.63 index HAS the facts, so the "pre-1.63 stays doubt" checks failed.
    1. -Exe (default $env:DRAGLINT_OLD_EXE) when its --version is below -Below, else
    2. the newest sibling release engine below -Below: <root>\rel-<ver>\drag-lint-v<ver>-win64\drag-lint.exe,
       <root> taken from the -Exe path itself (no temp-root literal here), else
    3. '' -- the caller takes its own no-old-engine path (SKIP / closed-gate only), never a wrong-version run.
  Call as: [string]$Old = $(& "$PSScriptRoot\lib\OldEngineBelow.ps1" -Below '1.63.0')
#>
param([string]$Exe = $env:DRAGLINT_OLD_EXE, [Parameter(Mandatory)][string]$Below)
$lim = [version]$Below
function Get-DlVersion([string]$pExe) {
  $v = & { $ErrorActionPreference = 'Continue'; & $pExe --version 2>$null } | Select-Object -First 1
  if ("$v" -match '(\d+\.\d+\.\d+)') { return [version]$Matches[1] }
  return $null
}
if (-not $Exe -or -not (Test-Path -LiteralPath $Exe)) { ''; return }
$v0 = Get-DlVersion $Exe
if ($v0 -and $v0 -lt $lim) { (Resolve-Path -LiteralPath $Exe).Path; return }
$relDir = Split-Path -Parent (Split-Path -Parent (Resolve-Path -LiteralPath $Exe).Path)
$root = Split-Path -Parent $relDir
$best = ''; $bestV = [version]'0.0.0'
foreach ($d in (Get-ChildItem -LiteralPath $root -Directory -Filter 'rel-*' -ErrorAction SilentlyContinue)) {
  if ($d.Name -notmatch '^rel-(\d+\.\d+\.\d+)') { continue }
  $v = [version]$Matches[1]
  $cand = Join-Path $d.FullName ("drag-lint-v{0}-win64\drag-lint.exe" -f ($d.Name -replace '^rel-', ''))   # exe-freshness: absent -- a frozen release engine beside DRAGLINT_OLD_EXE, never a target of this tree
  if ($v -lt $lim -and $v -gt $bestV -and (Test-Path -LiteralPath $cand)) { $best = $cand; $bestV = $v }
}
$best