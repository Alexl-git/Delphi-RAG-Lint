<#
  run_v167_EXTCATCH_UBA1.ps1 -- an inline variable is not in scope inside its own declaration (1.67 EXT-CATCH row UBA-1,
  docs\INBOX-used-before-assignment-inline-var-initializer.md).

  `var Syn:= Lines(SYN)`: dcc binds SYN in the initializer to the OUTER constant (the inline var's scope starts after
  its declaration; dcc64 prints 0 warnings, and binding the new local would be E2010). The same holds for a `for var`
  loop header: `for var I := 0 to I do` reads the OUTER I in `to I` (a dcc64 probe prints 0123 with I = 3).
  Before the fix the resolver bound those reads to the NEW local, so used-before-assignment fired an error on a
  correct line.

  Fixture tests\fixtures\v167\extcatch\uba\UbaShadow.pas:
    const SYN line 11, CNT line 12; var I line 14 (unit level)
    P: line 23 `var Syn:= Lines(SYN)` (SYN col 19); line 26-27 `var Cnt:= Length(Lines(` / `CNT))` (CNT 27:5);
       line 24 `Length(Syn)`; line 28 `var A:= Cnt; Write(A);` (Cnt 28:11, A 28:22)
    Q: line 35 `for var I := 0 to I do` (header I col 21); line 36 `Write(I)`; line 37 `var Z:= Y` (Y never assigned)
  X* = the contract (RED before EXT-CATCH UBA-1).  P* = positive controls (green before and after).
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_v167_extcatch_uba1_$PID"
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
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\v167\extcatch\uba\*') $Work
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

$reads = Sql ("SELECT r.name_text AS name, r.start_line AS line, r.start_col AS col, COALESCE(s.kind, '') AS skind, " +
              "COALESCE(s.start_line, 0) AS sline FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.kind = 'read'")
Check 'instrument: read refs read back (>= 8)' ($reads.Count -ge 8) "got $($reads.Count)"
function ReadAt([string]$Name, [int]$Line, [int]$Col) {
  $m = @($reads | Where-Object { $_.name -ieq $Name -and [int]$_.line -eq $Line -and [int]$_.col -eq $Col })
  if ($m.Count -eq 1) { return $m[0] } return $null
}
function Show($R) { if ($null -eq $R) { return '<no such ref>' } "bound to kind='$($R.skind)' decl line=$($R.sline)" }
function Want([string]$N, [string]$Name, [int]$Line, [int]$Col, [string]$Kind, [int]$DeclLine) {
  $r = ReadAt $Name $Line $Col
  Check $N (($null -ne $r) -and $r.skind -eq $Kind -and [int]$r.sline -eq $DeclLine) ((Show $r) + " expected kind '$Kind' decl line $DeclLine")
}

# lint-all --json is a bare array with start_line.
$lintRaw = (& { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $Db --json 2>$null }) -join "`n"
$uba = @()
try { $uba = @(($lintRaw | ConvertFrom-Json | ForEach-Object { $_ }) | Where-Object { $_.rule -eq 'used-before-assignment' }) } catch { }
$ubaLines = @($uba | ForEach-Object { [int]$_.start_line }) | Sort-Object

# ---- positive controls (green before and after) ----
Want 'P1 Length(Syn) after the declaration reads the inline local Syn (line 23)' 'Syn' 24 13 'local_var' 23
Want 'P2 Write(A) after `;` on the declaration line reads the inline local A' 'A' 28 22 'local_var' 28
Want 'P3 the next declaration reads Cnt, the inline local of line 26' 'Cnt' 28 11 'local_var' 26
Want 'P4 Write(I) in the loop body reads the for-var I (line 35)' 'I' 36 11 'local_var' 35
Check 'P5 used-before-assignment still fires on Y (line 37, never assigned)' ($ubaLines -contains 37) ("findings at lines: " + ($ubaLines -join ','))

# ---- contract (RED before UBA-1) ----
Want 'X1 SYN inside `var Syn:= Lines(SYN)` reads the unit const SYN (line 11)' 'SYN' 23 19 'const' 11
Want 'X2 CNT on the initializer''s second line reads the unit const CNT (line 12)' 'CNT' 27 5 'const' 12
Want 'X3 `to I` in the for-var header reads the unit var I (line 14)' 'I' 35 21 'var' 14
Check 'X4 no used-before-assignment on the declarations of lines 23 / 26 / 35' (-not (($ubaLines -contains 23) -or ($ubaLines -contains 26) -or ($ubaLines -contains 35))) ("findings at lines: " + ($ubaLines -join ','))

if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
Write-Host ("v167 EXT-CATCH UBA-1: {0} passed, {1} failed" -f $script:nPass, $script:nFail)
if ($script:nFail) { exit 1 }
exit 0
} catch { Write-Host "FATAL: $_" -ForegroundColor Red; exit 2 }