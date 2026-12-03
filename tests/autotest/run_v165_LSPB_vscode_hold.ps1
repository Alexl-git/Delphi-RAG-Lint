<#
  run_v165_LSPB_vscode_hold.ps1 -- LSP-B (1.65): the VS Code extension honours the engine
  hold (`drag-lint ide-release`) for the RESPAWN too, and a `stop-now` stand-down of
  `lsp --proxy` (draglint/standDown) keeps it down.

  Runs editors\vscode\drag-lint\test\enginehold.test.js (closeDecision, mayStart,
  STAND_DOWN_METHOD, and the wiring in extension.js: closed(), the notification,
  restartServer and activate), then every other test\*.test.js of the extension so a
  change here cannot break a sibling. Up to 1.64 no battery runner ran enginehold.test.js.
  Needs node only (no node_modules: the tests stub nothing from vscode).
#>
[CmdletBinding()]
param([string]$Dir = '')
$ErrorActionPreference = 'Stop'
# Default resolved HERE, not in param(): Windows PowerShell 5 run with -File leaves $PSScriptRoot empty inside a param block.
if (-not $Dir) { $Dir = Join-Path $PSScriptRoot '..\..\editors\vscode\drag-lint' }
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { Write-Host "  PASS $Name" -ForegroundColor Green }
  else { Write-Host "  FAIL $Name  $Detail" -ForegroundColor Red; $script:Failed = $true }
}
$tests = @(Get-ChildItem (Join-Path $Dir 'test') -Filter '*.test.js' | Sort-Object Name)
Check 'enginehold.test.js present' (@($tests | Where-Object Name -eq 'enginehold.test.js').Count -eq 1)
foreach ($t in $tests) {
  $out = & { $ErrorActionPreference = 'Continue'; & node $t.FullName 2>&1 | ForEach-Object { "$_" } } | Out-String
  Check "$($t.Name) passes" ($LASTEXITCODE -eq 0) ($out.Trim())
}
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'PASS' -ForegroundColor Green; exit 0
