<#
  run_install_vsix_missing_code_guard.ps1 -- build\install-vsix-all-profiles.ps1 must FAIL
  LOUD (non-zero exit + a message naming the command) when the `code` CLI is not on PATH,
  instead of "SKIP ... exit 0" (v158 SMALL item 1: a release step that installed nothing
  reported success). A VS Code user dir that is absent stays a quiet exit 0.
  Positive control: with a stub CodeCmd that exits 0 the same script exits 0.
#>
$ErrorActionPreference = 'Stop'
$script = Join-Path $PSScriptRoot '..\..\build\install-vsix-all-profiles.ps1'
$tmp = Join-Path $env:TEMP ("vsixguard-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force (Join-Path $tmp 'User') | Out-Null
$vsix = Join-Path $tmp 'fake.vsix'
[IO.File]::WriteAllText($vsix, 'x')
$fail = $false
function Check($n, $ok, $d = '') {
  Write-Host ("  [{0}] {1} {2}" -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $n, $d)
  if (-not $ok) { $script:fail = $true }
}
try {
  $out = & { $ErrorActionPreference = 'Continue'; & powershell -NoProfile -File $script -Vsix $vsix -UserDir (Join-Path $tmp 'User') -CodeCmd 'no-such-code-cmd-xyz' 2>&1 | ForEach-Object { "$_" } } | Out-String
  Check 'missing code -> exit 1' ($LASTEXITCODE -eq 1) "exit=$LASTEXITCODE"
  Check 'message names the command' ($out -match 'no-such-code-cmd-xyz' -and $out -notmatch 'SKIP') $out.Trim()
  $stub = Join-Path $tmp 'stubcode.cmd'
  [IO.File]::WriteAllText($stub, "@exit /b 0`r`n")
  $null = & { $ErrorActionPreference = 'Continue'; & powershell -NoProfile -File $script -Vsix $vsix -UserDir (Join-Path $tmp 'User') -CodeCmd $stub 2>&1 | ForEach-Object { "$_" } }
  Check 'positive control: working code -> exit 0' ($LASTEXITCODE -eq 0) "exit=$LASTEXITCODE"
} finally {
  [IO.Directory]::Delete($tmp, $true)
}
if ($fail) { Write-Host 'FAIL'; exit 1 }
Write-Host 'PASS'; exit 0