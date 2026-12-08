<#
  run_v168_EXT_ANONREC_RES.ps1 -- the RESOLVER half of contract row 7 (EXT168-ANONREC) beyond X4: a member access
  through a CLASS FIELD whose type is an inline record binds to the field under that declaration.
  Contract: C:\TEMP\claude\lanes\v168\EXT168-PREP\CONTRACT.txt row 7; lane EXT168-RES (resolver: DeclaredTypeId).

  NEEDS EXT168-PARSE's parse fix (the inline record's fields hang under the declaration, qualified
  uAnonRes.THolder.FData.DA): on a branch without it X1/X2 stay RED whatever the resolver does.

  Fixture tests\fixtures\v168\anonrec-res\uAnonRes.pas:
    THolder.Fill   FData.DA := 1;       (line 21, the enclosing class's field -- TypeReceiver kind 2)
    UseIt          pH.FData.DB := 'x';  (line 30, a chain through a parameter -- the chained-value walk)
  P1 = positive control (green on 1.65 and after). X* = RED until EXT168-PARSE + EXT168-RES are merged.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_v168_ext_anonrec_res_$PID"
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
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\v168\anonrec-res\*') $Work
$Db = Join-Path $WorkDir 'fx.sqlite'
$ixLog = (& { $ErrorActionPreference = 'Continue'; & $Exe index $Work --db $Db 2>&1 | ForEach-Object { "$_" } }) -join "`n"
Check 'index built' (Test-Path $Db) $ixLog

# sql --json rows are POSITIONAL arrays: map them onto columns[].name.
function Sql([string]$Q) {
  $raw = (& { $ErrorActionPreference = 'Continue'; & $Exe sql --query $Q --db $Db --json --limit 0 2>$null }) -join "`n"
  $out = New-Object System.Collections.Generic.List[object]
  try { $j = $raw | ConvertFrom-Json | ForEach-Object { $_ } } catch { return ,@() }
  $cols = @($j.columns | ForEach-Object { $_.name })
  foreach ($r in $j.rows) { $h = @{}; for ($i = 0; $i -lt $cols.Count; $i++) { $h[$cols[$i]] = $r[$i] }; $out.Add($h) }
  return ,$out.ToArray()
}
$acc = Sql ("SELECT r.name_text AS name, r.start_line AS line, COALESCE(s.qualified_name, '') AS sym " +
            "FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.kind = 'member-access'")
Check 'instrument: member-access refs read back (>= 3)' ($acc.Count -ge 3) "got $($acc.Count)"
function Want([string]$N, [string]$Name, [int]$Line, [string]$Q) {
  $m = @($acc | Where-Object { $_.name -eq $Name -and [int]$_.line -eq $Line })
  Check $N (($m.Count -eq 1) -and $m[0].sym -eq $Q) ("rows=$($m.Count) sym='$(if ($m.Count) { $m[0].sym })' expected '$Q'")
}

Want 'P1 pH.FData (a plain class field) bound to uAnonRes.THolder.FData' 'FData' 30 'uAnonRes.THolder.FData'
Want 'X1 FData.DA inside a method -> the inline record field uAnonRes.THolder.FData.DA' 'DA' 21 'uAnonRes.THolder.FData.DA'
Want 'X2 pH.FData.DB through a chain -> uAnonRes.THolder.FData.DB' 'DB' 30 'uAnonRes.THolder.FData.DB'

if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
Write-Host ("v168 EXT ANONREC-RES: {0} passed, {1} failed" -f $script:nPass, $script:nFail)
if ($script:nFail) { exit 1 }
exit 0
} catch { Write-Host "FATAL: $_" -ForegroundColor Red; exit 2 }