<#
  run_doc_p3_store19.ps1 -- Auto-Document Phase 3, Task 10: schema v19 -- four additive
  symbol_facts columns + storage plumbing (MutatesParams, UiAffinity, Touches, Wiring).

  Exercises the hidden `doc-facts-selftest --db <db>` verb: indexes a fixture into a
  fresh DB, verifies the schema columns exist with correct type and version, then
  round-trips the four new fields via doc-facts-selftest.

  Run from a NEUTRAL CWD (C:\TEMP), pwsh 7.
#>
[CmdletBinding()]
param([string]$Exe = '')
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\third_party\dll-win64\drag-lint.exe" }
try {

$ErrorActionPreference = 'Continue'
function Check($n,$ok){ Write-Host ("[{0}] {1}" -f (@('FAIL','PASS')[[int]$ok]),$n) -ForegroundColor (@('Red','Green')[[int]$ok]); if(-not $ok){$script:Failed=$true} }
$script:Failed = $false

$exePath = (Resolve-Path $Exe).Path
. "$PSScriptRoot\..\DlSqlite.ps1"; Import-DlSqlite -Dll (Join-Path (Split-Path -Parent $exePath) 'sqlite3.dll')
$fixture = (Resolve-Path (Join-Path $PSScriptRoot 'fixtures\docp3\store19.pas')).Path

$scratch = Join-Path C:\TEMP "draglint_docp3store19_$PID"
if (Test-Path $scratch) { Remove-Item $scratch -Recurse -Force }
New-Item -ItemType Directory -Path $scratch | Out-Null
$target = Join-Path $scratch 'store19.pas'
$db     = Join-Path $scratch 'docp3store19.sqlite'
Copy-Item $fixture $target -Force

Push-Location C:\TEMP
try {
  # Index fixture into fresh scratch DB
  & { $ErrorActionPreference = 'Continue'; & $exePath index $scratch --db $db 2>$null } | Out-Null
  Check 'index exits 0' ($LASTEXITCODE -eq 0)

  # Verify schema columns exist with correct type
  $cols = @{}
  foreach ($r in [DlSqlite]::Query($db, 'PRAGMA table_info(symbol_facts)')) { $cols[[string]$r[1]] = [string]$r[2] }
  $ver = [int][DlSqlite]::Scalar($db, "SELECT value FROM schema_meta WHERE key='schema_version'")
  $schemaResult = @(
    $cols.ContainsKey('mutates_params'), ($cols['mutates_params'] -eq 'TEXT'),
    $cols.ContainsKey('ui_affinity'),    ($cols['ui_affinity'] -eq 'TEXT'),
    $cols.ContainsKey('touches'),        ($cols['touches'] -eq 'TEXT'),
    $cols.ContainsKey('wiring'),         ($cols['wiring'] -eq 'TEXT'),
    ($ver -ge 19)) | ForEach-Object { [string]$_ }
  Check 'mutates_params column exists' ($schemaResult[0] -eq 'True')
  Check 'mutates_params is TEXT' ($schemaResult[1] -eq 'True')
  Check 'ui_affinity column exists' ($schemaResult[2] -eq 'True')
  Check 'ui_affinity is TEXT' ($schemaResult[3] -eq 'True')
  Check 'touches column exists' ($schemaResult[4] -eq 'True')
  Check 'touches is TEXT' ($schemaResult[5] -eq 'True')
  Check 'wiring column exists' ($schemaResult[6] -eq 'True')
  Check 'wiring is TEXT' ($schemaResult[7] -eq 'True')
  Check 'schema_version = 19' ($schemaResult[8] -eq 'True')

  # Round-trip the four new fields via doc-facts-selftest
  $out = & { $ErrorActionPreference = 'Continue'; & $exePath doc-facts-selftest --db $db 2>$null }
  $exitCode = $LASTEXITCODE
  $raw = ($out -join "`n")

  Check 'doc-facts-selftest exits 0' ($exitCode -eq 0)

  # The selftest should print MUT=, UIA=, TCH=, WIR= lines with the round-tripped values
  # For now, just verify the output contains them (values will be empty for this fixture)
  Check 'MUT= line present (MutatesParams)' ($raw -match 'MUT=')
  Check 'UIA= line present (UiAffinity)' ($raw -match 'UIA=')
  Check 'TCH= line present (Touches)' ($raw -match 'TCH=')
  Check 'WIR= line present (Wiring)' ($raw -match 'WIR=')

} finally { Pop-Location }

if($script:Failed){ Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
} finally {
  # D23: this run's scratch is $PID-suffixed; remove it so per-run folders do not pile up in TEMP.
  foreach ($d23 in @((Join-Path C:\TEMP "draglint_docp3store19_$PID"))) { if (Test-Path -LiteralPath $d23) { Remove-Item -LiteralPath $d23 -Recurse -Force -ErrorAction SilentlyContinue } }
}
