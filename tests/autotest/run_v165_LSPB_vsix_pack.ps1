#Requires -Version 7
<#
  run_v165_LSPB_vsix_pack.ps1 -- LSP-B (1.65): the VS Code extension packs into a .vsix on a
  box whose extension folder has NO node_modules (1.64 shipped without a .vsix for exactly that).

  Copies editors\vscode\drag-lint (minus node_modules) under a temp fake repo root with a
  LICENSE, runs `node scripts\package.js`, and checks:
    (a) exit 0;
    (b) <root>\dist\drag-lint-<package.json version>.vsix exists;
    (c) it is a zip holding extension/package.json and the runtime dependency
        extension/node_modules/vscode-languageclient;
    (d) it does NOT hold the devDependency @vscode/vsce (dev deps stay out of the vsix).
  Needs node + npm (npm ci restores from package-lock.json; the npm cache or registry).
  Never publishes anything.
#>
[CmdletBinding()]
param([string]$WorkDir = "$env:TEMP\draglint_v165_vsix_pack_$PID")
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { Write-Host "  PASS $Name" -ForegroundColor Green }
  else { Write-Host "  FAIL $Name  $Detail" -ForegroundColor Red; $script:Failed = $true }
}
$src = Join-Path $PSScriptRoot '..\..\editors\vscode\drag-lint'
$repo = Join-Path $PSScriptRoot '..\..'
try {
  if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
  $ext = Join-Path $WorkDir 'editors\vscode\drag-lint'
  $null = New-Item -ItemType Directory -Force $ext
  Copy-Item (Join-Path $repo 'LICENSE') (Join-Path $WorkDir 'LICENSE')
  Get-ChildItem -LiteralPath $src -Force | Where-Object { $_.Name -ne 'node_modules' } |
    ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $ext -Recurse -Force }
  Check 'fixture has no node_modules' (-not (Test-Path (Join-Path $ext 'node_modules')))
  $log = Join-Path $WorkDir 'pack.log'
  $null = & { $ErrorActionPreference = 'Continue'; & node (Join-Path $ext 'scripts\package.js') *> $log }
  $code = $LASTEXITCODE
  Check '(a) package.js exits 0' ($code -eq 0) "exit=$code; log $log"
  $ver = (Get-Content (Join-Path $ext 'package.json') -Raw | ConvertFrom-Json | ForEach-Object { $_ }).version
  $vsix = Join-Path $WorkDir "dist\drag-lint-$ver.vsix"
  Check '(b) vsix produced' (Test-Path $vsix) $vsix
  if (Test-Path $vsix) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zf = [IO.Compression.ZipFile]::OpenRead($vsix)
    try { $names = @($zf.Entries | ForEach-Object { $_.FullName }) } finally { $zf.Dispose() }
    Check '(c1) vsix holds extension/package.json' ($names -contains 'extension/package.json')
    Check '(c2) vsix holds vscode-languageclient' (@($names | Where-Object { $_ -like 'extension/node_modules/vscode-languageclient/*' }).Count -gt 0)
    Check '(d) vsix does not hold @vscode/vsce' (@($names | Where-Object { $_ -like 'extension/node_modules/@vscode/vsce/*' }).Count -eq 0)
  }
} catch { Check 'no exception' $false $_.Exception.Message }
finally { if (-not $script:Failed -and (Test-Path $WorkDir)) { try { [IO.Directory]::Delete($WorkDir, $true) } catch {} } }
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'PASS' -ForegroundColor Green; exit 0
