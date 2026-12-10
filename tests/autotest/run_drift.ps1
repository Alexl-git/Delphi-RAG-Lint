param([string]$Exe = '')   # TAILS168: an explicit -Exe reaches the engine instead of being ignored
. "$PSScriptRoot\_manifest_common.ps1" -Exe $Exe   # gives $Exe + Check (mirror run_manifest.ps1's dot-source+capture)
try {
$rootA = "$PSScriptRoot\..\fixtures\reconcile"      # has .pas files
$rootB = "$PSScriptRoot\..\fixtures\manifest\proj"  # different folder, NOT indexed into the drift DB -- but HAS .pas files
$rootC = "$PSScriptRoot\..\fixtures\drift-nosrc"    # exists on disk, but contains NO .pas/.inc/.dfm -- not drift
$db = "$env:TEMP\drift_$PID.sqlite"
if (Test-Path $db) { Remove-Item -Force $db }
& { $ErrorActionPreference = 'Continue'; & $Exe index "$rootA" --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
Check 'index rootA exits 0' ($LASTEXITCODE -eq 0)
$d1 = & { $ErrorActionPreference = 'Continue'; & $Exe selftest drift --db $db --root "$rootA" --root "$rootB" 2>&1 | ForEach-Object { "$_" } } | Out-String
Check 'rootB missing'   ($d1 -match 'MISSING.*proj')
Check 'rootA not missing'(-not ($d1 -match 'MISSING.*reconcile'))
Check 'drift count 1'   ($d1 -match 'DRIFT-MISSING 1')
$d2 = & { $ErrorActionPreference = 'Continue'; & $Exe selftest drift --db $db --root "$rootA" 2>&1 | ForEach-Object { "$_" } } | Out-String
Check 'rootA clean'     ($d2 -match 'DRIFT-OK')
# rootC has no source on disk (.txt only) -- must NOT be flagged as drift
$d3 = & { $ErrorActionPreference = 'Continue'; & $Exe selftest drift --db $db --root "$rootB" --root "$rootC" 2>&1 | ForEach-Object { "$_" } } | Out-String
Check 'rootB (has .pas) flagged'      ($d3 -match 'MISSING.*proj')
Check 'rootC (no source) NOT flagged' (-not ($d3 -match 'MISSING.*drift-nosrc'))
Write-Host ''
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
} finally {
  # D23: this run's scratch is $PID-suffixed; remove it so per-run folders do not pile up in TEMP.
  foreach ($d23 in @("$env:TEMP\drift_$PID.sqlite", "$env:TEMP\drift_$PID.sqlite-wal", "$env:TEMP\drift_$PID.sqlite-shm")) { if (Test-Path -LiteralPath $d23) { Remove-Item -LiteralPath $d23 -Recurse -Force -ErrorAction SilentlyContinue } }
}
