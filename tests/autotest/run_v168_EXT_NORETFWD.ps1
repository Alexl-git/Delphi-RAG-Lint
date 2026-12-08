<#
  run_v168_EXT_NORETFWD.ps1 -- a routine declared apart from its body (forward) whose IMPLEMENTATION header carries
  'noreturn' stores that directive (symbols.directives + symbol_extras.noreturn), the System.RunErrorAt shape
  (1.68 extraction row EXT168-NORETFWD = R5 row X-R5-1). Contract: C:\TEMP\claude\lanes\v168\EXT168-PREP\CONTRACT.txt row 5.

  Fixture tests\fixtures\v168\noretfwd\NrFwd.pas:
    Fail1  interface header 'noreturn', body plain            -- positive control (declaration carries it)
    Fail2  'forward;' without noreturn (line 10), body header 'noreturn' (line 25)  -- the contract
  P* = positive controls, green on 1.65 and after.  X* = the extraction contract, RED until EXT168-PARSE lands.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_v168_ext_noretfwd_$PID"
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
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\v168\noretfwd\*') $Work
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

$syms = Sql ("SELECT s.qualified_name AS q, s.start_line AS line, COALESCE(s.impl_start_line, 0) AS impl, " +
             "COALESCE(s.directives, '') AS dir, COALESCE(x.noreturn, 0) AS nr " +
             "FROM symbols s LEFT JOIN symbol_extras x ON x.symbol_id = s.id WHERE s.kind IN ('procedure', 'function')")
Check 'instrument: routines read back (3)' ($syms.Count -eq 3) "got $($syms.Count)"
function Sym([string]$Q) { $m = @($syms | Where-Object { $_.q -eq $Q }); if ($m.Count -eq 1) { return $m[0] } return $null }
function Show($S) { if ($null -eq $S) { return '<no single row>' } "line=$($S.line) impl=$($S.impl) directives='$($S.dir)' noreturn=$($S.nr)" }
function HasNoreturn([string]$Dir) { return (@($Dir -split '[\s,;]+' | Where-Object { $_ -eq 'noreturn' }).Count -gt 0) }

$f1 = Sym 'NrFwd.Fail1'
$f2 = Sym 'NrFwd.Fail2'
$rn = Sym 'NrFwd.Run'
# ---- positive controls (green today) ----
Check 'P1 Fail1 (interface header noreturn): directives noreturn' (($null -ne $f1) -and (HasNoreturn $f1.dir)) (Show $f1)
Check 'P2 Fail1: symbol_extras.noreturn = 1' (($null -ne $f1) -and [int]$f1.nr -eq 1) (Show $f1)
Check 'P3 Run is not noreturn' (($null -ne $rn) -and [int]$rn.nr -eq 0 -and -not (HasNoreturn $rn.dir)) (Show $rn)
Check 'P4 Fail2 forward + body = ONE symbol row (decl line 10, impl line 25)' (($null -ne $f2) -and [int]$f2.line -eq 10 -and [int]$f2.impl -eq 25) (Show $f2)

# ---- contract (RED until 1.68 extraction) ----
Check 'X1 Fail2 (noreturn only on the body header): directives noreturn' (($null -ne $f2) -and (HasNoreturn $f2.dir)) (Show $f2)
Check 'X2 Fail2: symbol_extras.noreturn = 1' (($null -ne $f2) -and [int]$f2.nr -eq 1) (Show $f2)

if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
Write-Host ("v168 EXT NORETFWD: {0} passed, {1} failed" -f $script:nPass, $script:nFail)
if ($script:nFail) { exit 1 }
exit 0
} catch { Write-Host "FATAL: $_" -ForegroundColor Red; exit 2 }
