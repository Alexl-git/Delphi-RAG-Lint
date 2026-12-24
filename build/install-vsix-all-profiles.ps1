<#
  install-vsix-all-profiles.ps1 -- install dist\drag-lint-<package.json version>.vsix
  into EVERY local VS Code profile (the default profile plus each userDataProfiles
  entry of globalStorage\storage.json).

  WHY: 2026-11-11 the "DL" profile's extensions.json pointed drag-lint.drag-lint at a
  deleted 1.6.0 folder and the extension silently never loaded. Called by
  pack-lint-release.ps1 (default ON; -NoProfileInstall there skips it); verified by
  the DLTester fixture DLT.T4fs19.VscodeExtInstalledGuard (-Verify runs it after the installs).

  -WhatIf prints the plan (one `code --install-extension` per profile) and changes
  nothing. -UserDir / -CodeCmd are overridable for tests.
  -Verify: after the installs, runs the native check (tests\dltester\run_dltester.ps1 -NoBuild -Run
  DLT.T4fs19.VscodeExtInstalledGuard; needs a built DLTester1.exe) over the same -UserDir and fails the script
  when it is red. Default off: the check also demands every private engine copy to run the deployed engine,
  which a still-open VS Code window may not have refreshed yet. Skipped under -WhatIf.
  Exit 0 when VS Code's user dir is absent (nothing to install into), 1 when the vsix is
  missing, the code CLI is not on PATH, or any install fails.
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
  [string]$Vsix,
  [string]$UserDir = "$env:APPDATA\Code\User",
  [string]$CodeCmd = 'code',
  [switch]$Verify
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if (-not $Vsix) {
  $ver = (Get-Content (Join-Path $repo 'editors\vscode\drag-lint\package.json') -Raw | ConvertFrom-Json).version
  $Vsix = Join-Path $repo "dist\drag-lint-$ver.vsix"
}
if (-not (Test-Path -LiteralPath $Vsix)) { Write-Host "vsix missing: $Vsix (run editors\vscode\drag-lint\scripts\package.js)" -ForegroundColor Red; exit 1 }
if (-not (Test-Path -LiteralPath $UserDir)) { Write-Host "SKIP: VS Code user dir not found ($UserDir)"; exit 0 }
if (-not (Get-Command $CodeCmd -ErrorAction SilentlyContinue)) { Write-Host "FAIL: '$CodeCmd' not on PATH -- the vsix was NOT installed in any profile (add VS Code's bin folder to PATH or pass -CodeCmd)" -ForegroundColor Red; exit 1 }

$profiles = @($null)   # $null = the default profile
$st = Join-Path $UserDir 'globalStorage\storage.json'
if (Test-Path -LiteralPath $st) {
  foreach ($p in @((Get-Content -LiteralPath $st -Raw | ConvertFrom-Json).userDataProfiles)) {
    if ($p.name) { $profiles += [string]$p.name }
  }
}
$bad = 0
foreach ($p in $profiles) {
  $label = if ($p) { $p } else { '(default)' }
  $cargs = @('--install-extension', $Vsix, '--force')
  if ($p) { $cargs = @('--profile', $p) + $cargs }
  if ($PSCmdlet.ShouldProcess($label, "$CodeCmd $($cargs -join ' ')")) {
    & $CodeCmd @cargs
    if ($LASTEXITCODE -ne 0) { Write-Host "install FAILED in profile $label" -ForegroundColor Red; $bad++ }
  }
}
if ($Verify -and -not $WhatIfPreference -and $bad -eq 0) {
  $env:DLTESTER_VSCODE_USERDIR = $UserDir
  & pwsh -NoProfile -File (Join-Path $repo 'tests\dltester\run_dltester.ps1') -NoBuild -Run 'DLT.T4fs19.VscodeExtInstalledGuard'
  if ($LASTEXITCODE -ne 0) { Write-Host 'VERIFY FAILED: the native VS Code extension check is red' -ForegroundColor Red; $bad++ }
}
exit ([int]($bad -gt 0))
