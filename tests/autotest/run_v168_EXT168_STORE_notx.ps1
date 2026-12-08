<#
  run_v168_EXT168_STORE_notx.ps1 -- 'no transaction is active' masking (1.68 EXT168-STORE, contract rides-the-bump B;
  docs\INBOX-index-no-transaction-active.md). The store test hook DRAGLINT_STORE_TEST_LOSE_TX_FILE makes SQLite end
  the transaction behind FireDAC's back at C.pas's commit (what SQLITE_FULL / IOERR / BUSY / NOMEM / INTERRUPT do).
  Contract: the ORIGINAL error is reported (ERROR indexing C.pas), never replaced by a rollback / commit error;
  the files of the lost batch are counted as failed and named; the walk goes on (D.pas stored); a re-run stores all.
  P* = positive controls.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_v168_store_notx_$PID"
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
try {
$ErrorActionPreference = 'Continue'
$script:nPass = 0; $script:nFail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { $script:nPass++; Write-Host "[PASS] $Name" -ForegroundColor Green }
  else { $script:nFail++; Write-Host "[FAIL] $Name" -ForegroundColor Red; if ($Detail) { Write-Host "      $Detail" -ForegroundColor DarkGray } }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
$Fx = Join-Path $WorkDir 'fx'
[IO.Directory]::CreateDirectory($Fx) | Out-Null
foreach ($u in 'A', 'B', 'C', 'D') {
  $t = "unit u$u;`r`n`r`ninterface`r`n`r`nprocedure Proc$u;`r`n`r`nimplementation`r`n`r`nprocedure Proc$u;`r`nbegin`r`nend;`r`n`r`nend.`r`n"
  [IO.File]::WriteAllText((Join-Path $Fx "$u.pas"), $t, [Text.Encoding]::ASCII)
}
function Run-Index([string]$Db, [string]$Hook) {
  $env:DRAGLINT_STORE_TEST_LOSE_TX_FILE = $Hook
  try { $out = (& { $ErrorActionPreference = 'Continue'; & $Exe index $Fx --db $Db 2>&1 | ForEach-Object { "$_" } }) -join "`n"; $code = $LASTEXITCODE }
  finally { $env:DRAGLINT_STORE_TEST_LOSE_TX_FILE = $null }
  return @{ Out = $out; Code = $code }
}
function Procs([string]$Db) {
  $raw = (& { $ErrorActionPreference = 'Continue'; & $Exe sql --query "SELECT name FROM symbols WHERE kind = 'procedure' AND parent_id IN (SELECT id FROM symbols WHERE kind = 'unit') ORDER BY name" --db $Db --json --limit 0 2>$null }) -join "`n"
  try { $j = $raw | ConvertFrom-Json | ForEach-Object { $_ } } catch { return '' }
  return (@($j.rows | ForEach-Object { $_[0] }) -join ',')
}

# ---- positive control: no hook ----
$dbP = Join-Path $WorkDir 'clean.sqlite'
$p = Run-Index $dbP ''
Check 'P1 clean run exits 0' ($p.Code -eq 0) $p.Out
Check 'P2 clean run stores all four units' ((Procs $dbP) -eq 'ProcA,ProcB,ProcC,ProcD') (Procs $dbP)

# ---- the hook: SQLite ends the batch at C.pas's commit ----
$db = Join-Path $WorkDir 'lost.sqlite'
$r1 = Run-Index $db 'C.pas'
$o = $r1.Out
Check 'X1 no FATAL (the run is not killed by a rollback / commit on a dead transaction)' ($o -notmatch 'FATAL') $o
Check 'X2 no "no transaction is active" / "no such savepoint" replaces the error' ($o -notmatch 'no transaction is active|no such savepoint') $o
Check 'X3 the ORIGINAL error is reported for C.pas' ($o -match 'ERROR indexing [^\r\n]*C\.pas: [^\r\n]*SQLite ended the transaction') $o
$before = @(([regex]'(?m)[\\/]([AB])\.pas -> ').Matches($o)).Count
Check 'X4 the files of the lost batch are named as failed (A.pas, B.pas: 2)' (($before -eq 2) -and ($o -match 'ERROR [^\r\n]*2 file\(s\)[^\r\n]*batch')) $o
Check 'X5 the walk goes on after the loss: D.pas stored, A/B/C not' ((Procs $db) -eq 'ProcD') (Procs $db)
Check 'X6 the run fails (non-zero exit: failed files)' ($r1.Code -ne 0 -and $r1.Code -ne 3) "exit $($r1.Code)"
$r2 = Run-Index $db ''
Check 'X7 a re-run without the hook re-parses the lost files: exit 0, all four stored' (($r2.Code -eq 0) -and ((Procs $db) -eq 'ProcA,ProcB,ProcC,ProcD')) "exit $($r2.Code) procs=$(Procs $db)`n$($r2.Out)"

if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
Write-Host ("v168 EXT168-STORE notx: {0} passed, {1} failed" -f $script:nPass, $script:nFail)
if ($script:nFail) { exit 1 }
exit 0
} catch { Write-Host "FATAL: $_" -ForegroundColor Red; exit 2 }