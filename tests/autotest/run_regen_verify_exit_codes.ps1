# Guard: repo regen-verify never dies uncaught (lane FIX165 item 1).
# A missing or unreachable --target / --source used to escape as "FATAL: EIBNativeException", exit 3; the contract in --help
# is exit 0 equal, 1 findings, 2 refused or error. Builds a plan from the schema-8 fixture DDL (no database needed), then:
#   missing target  -> exit 2, a reason on stderr, no FATAL
#   missing source  -> exit 2, a reason on stderr, no FATAL
#   control: the same database twice and a stale plan directory are still exit 2 (the exit-code reading works)
# Private embedded Firebird client (lib\FirebirdEmbed.ps1). No Firebird 4 on the machine = exit 77 (SKIP).
# Usage: pwsh -File tests/autotest/run_regen_verify_exit_codes.ps1 [-Exe <path>]
[CmdletBinding()]
param([string]$Exe = '',
      [string]$WorkDir = "$env:TEMP\drag-lint-fix165-regenverify-$PID")
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\g8-common.ps1"
. (Join-Path $PSScriptRoot 'lib\FirebirdEmbed.ps1')
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
New-Item -ItemType Directory -Force $WorkDir | Out-Null
$saved = $env:FIREBIRD
try {
  $embed = New-FirebirdEmbed (Join-Path $WorkDir 'fb')
  if (-not $embed) { Write-Host 'SKIP: no Firebird 4 client on this machine'; exit 77 }
  $env:FIREBIRD = $embed
  $ddl = Join-Path $PSScriptRoot '..\fieldrepo\regen\verify\source-ddl.sql'   # 1.67: an isql script; source.sql's lone-^ convention is refused by seed-fb --ddl
  $repo = Join-Path $WorkDir 'r.sqlite'
  $plan = Join-Path $WorkDir 'plan'
  function Invoke-Dl([string[]]$DlArgs) {
    $o = & { $ErrorActionPreference = 'Continue'; & $Exe @DlArgs 2>&1 | ForEach-Object { "$_" } }
    return [pscustomobject]@{ Code = $LASTEXITCODE; Text = ($o -join "`n") }
  }
  Check 'repo init exits 0' ((Invoke-Dl @('repo', 'init', '--repo', $repo)).Code -eq 0)
  Check 'seed-fb --ddl exits 0' ((Invoke-Dl @('repo', 'seed-fb', '--repo', $repo, '--ddl', $ddl, '--apply')).Code -eq 0)
  Check 'regen-plan exits 0' ((Invoke-Dl @('repo', 'regen-plan', '--repo', $repo, '--output', $plan)).Code -eq 0)
  $a = "Database=$WorkDir\a.fdb;User_Name=SYSDBA;Password=masterkey"
  $b = "Database=$WorkDir\b.fdb;User_Name=SYSDBA;Password=masterkey"
  $v = Invoke-Dl @('repo', 'regen-verify', '--plan-dir', $plan, '--source', $a, '--target', $b)
  Check 'missing databases: exit 2' ($v.Code -eq 2) "(got $($v.Code))"
  Check 'missing databases: a reason, no FATAL' (($v.Text -match 'repo regen-verify:') -and ($v.Text -notmatch 'FATAL')) $v.Text
  $same = Invoke-Dl @('repo', 'regen-verify', '--plan-dir', $plan, '--source', $a, '--target', $a)
  Check 'missing source and target named alike: exit 2, no FATAL' (($same.Code -eq 2) -and ($same.Text -notmatch 'FATAL')) $same.Text
  $stale = Invoke-Dl @('repo', 'regen-verify', '--plan-dir', (Join-Path $WorkDir 'nope'), '--source', $a, '--target', $b)
  Check 'control: a stale plan directory is exit 2 with its own reason' (($stale.Code -eq 2) -and ($stale.Text -match 'plan hash')) $stale.Text
} finally { $env:FIREBIRD = $saved; try { [IO.Directory]::Delete($WorkDir, $true) } catch { Write-Host "note: scratch kept: $WorkDir" } }
Write-Host ''
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }