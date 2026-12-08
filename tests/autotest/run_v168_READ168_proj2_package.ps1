<#
  run_v168_READ168_proj2_package.ps1 -- unit-used-by-no-unit (V152.PROJ2) treats a .dpk `contains` listing
  (1.68: unit_uses rows of section 'package', GitHub #28, contract row 4 EXT168-GH28DPK) like the .dpr's listing:
  a LISTING, not a use. Lane READ168; reader row from C:\TEMP\claude\lanes\v168\NOTES-168.md (EXT168-PARSE).

  Fixture tests\fixtures\v168\gh28dpk\ (shared with run_v168_EXT_GH28DPK.ps1):
    P.dpr   uses A, B; the program body calls DoA only.
    Pk.dpk  contains A, B.
  X1  B is listed by P.dpr and Pk.dpk only and nothing names it -> "Unit "B" is listed only by P.dpr" (RED on the
      4f1aa886e build: the package row counted as a use and the finding vanished).
  P1  A is named by the program body (DoA) -> no finding for A (control: the rule still exempts a used unit).
  P2  the package rows exist (else X1 would pass on a 1.65 index for the wrong reason).
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_v168_read168_proj2_$PID"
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
$Work = Join-Path $WorkDir 'fx'
New-Item -ItemType Directory $Work -Force | Out-Null
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\v168\gh28dpk\*') $Work
$Db = Join-Path $WorkDir 'fx.sqlite'
$ixLog = (& { $ErrorActionPreference = 'Continue'; & $Exe index $Work --db $Db 2>&1 | ForEach-Object { "$_" } }) -join "`n"
Check 'index built' (Test-Path $Db) $ixLog

$pk = (& { $ErrorActionPreference = 'Continue'; & $Exe sql --query "SELECT COUNT(*) FROM unit_uses WHERE section = 'package'" --db $Db --json 2>$null }) -join "`n"
$pkN = -1; try { $pkN = [int](($pk | ConvertFrom-Json | ForEach-Object { $_ }).rows[0][0]) } catch { }
Check 'P2 the index holds the .dpk contains rows (section package)' ($pkN -eq 2) "rows=$pkN $pk"

$raw = (& { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $Db --json 2>$null }) -join "`n"
$f = @(); try { $f = @($raw | ConvertFrom-Json | ForEach-Object { $_ } | Where-Object { $_.rule_id -eq 'unit-used-by-no-unit' -or $_.rule -eq 'unit-used-by-no-unit' }) } catch { }
$msgs = @($f | ForEach-Object { [string]$_.message })
Check 'X1 B (listed by P.dpr and Pk.dpk, named by nobody) is reported "listed only by P.dpr"' (@($msgs | Where-Object { $_ -match 'Unit "B" is listed only by P\.dpr' }).Count -eq 1) ($msgs -join ' | ')
Check 'P1 A (called by the program body) is not reported' (@($msgs | Where-Object { $_ -match '"A"' }).Count -eq 0) ($msgs -join ' | ')

if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
Write-Host ("v168 READ168 proj2 package: {0} passed, {1} failed" -f $script:nPass, $script:nFail)
if ($script:nFail) { exit 1 }
exit 0
} catch { Write-Host "FATAL: $_" -ForegroundColor Red; exit 2 }
