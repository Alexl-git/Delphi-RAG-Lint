#Requires -Version 7
<#
  run_lint_disable_prunes_guard.ps1 -- DISABLEFIX-167.

  WHAT THIS PINS: `lint <file> --disable <ids>` skips the WORK for the disabled
  ids, not only their findings. Before the fix --disable was a report filter
  only: on a 2500-line unit `--disable <every default-on rule>` printed nothing
  and still spent 5.7 s in the .scm rule pass (the same as an unflagged run),
  and the duplicate-code clone pass ran whatever --disable said.

  Cost is read from DRAGLINT_PROFILE's per-phase wall times (`[lint-phase]
  scm-rules`, `[lint-phase] clone`) as a RATIO to the unflagged run of the same
  exe on the same file, so a loaded machine slows both sides alike.

  TAILS168: layout-independent -- the type-oracle lookup (which probes every
  manifest index when a drag-lint.json sits beside the exe) is timed as its own
  `scm-oracle` phase and the flow-store resolution after it as `file-setup`, so
  `scm-rules` is the rule pass only. The built-in per-file
  checkers (ast-checks .. v151) are pinned the same way: skipped when every id
  they can emit is dropped by the run (RuleKeptByRun), still run for a rule a
  dl:ok marker names.

  POSITIVE CONTROLS (a fix that silenced the rules would also be fast):
    - the unflagged run reports findings, pchar-arithmetic among them;
    - `--disable pchar-arithmetic` drops exactly the pchar-arithmetic findings
      and keeps every other finding (answers unchanged, only cost);
    - `--rule duplicate-code` and the unflagged run both report the clones of
      the duplicate fixture; `--disable duplicate-code` reports none.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-disableprune-$PID",
  [double]$MaxRatio = 0.25
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
. (Join-Path $PSScriptRoot 'exe-hint.ps1')   # Get-ExeStartFailureHint (GUARD-0XC07B)
try {
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}

if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
if (Test-Path $WorkDir) { [System.IO.Directory]::Delete($WorkDir, $true) }
New-Item -ItemType Directory $WorkDir | Out-Null

# Fixture 1: the run_lsp_loose_open_scaling_guard.ps1 shape at 2500 lines.
$Lines = 2500
$big = Join-Path $WorkDir 'uBig.pas'
$na = [int]($Lines / 4); $nb = $Lines - $na
$sb = New-Object Text.StringBuilder
[void]$sb.Append("unit uBig;`r`n`r`ninterface`r`n`r`nconst`r`n  CBig: array[0..$($na - 1)] of Integer = (`r`n")
for ($i = 0; $i -lt $na - 1; $i++) { [void]$sb.Append("    $i,`r`n") }
[void]$sb.Append("    $($na - 1));`r`n`r`nprocedure Big;`r`n`r`nimplementation`r`n`r`nprocedure Big;`r`nvar`r`n  X: Integer;`r`n  P: PChar;`r`nbegin`r`n  X := 0;`r`n")
for ($i = 0; $i -lt $nb; $i++) { [void]$sb.Append("  X := X + $i; // step`r`n") }
[void]$sb.Append("  P := P + 1;`r`nend;`r`n`r`nend.`r`n")
[IO.File]::WriteAllText($big, $sb.ToString(), [Text.ASCIIEncoding]::new())

# Fixture 2: distinct copies of one routine body -> duplicate-code findings.
$dup = Join-Path $WorkDir 'uDup.pas'
$sb = New-Object Text.StringBuilder
[void]$sb.Append("unit uDup;`r`n`r`ninterface`r`n`r`nimplementation`r`n`r`n")
for ($k = 0; $k -lt 450; $k++) {
  [void]$sb.Append("procedure P$k(var A, B: Integer; const S: string);`r`nbegin`r`n  if A > B then A := B - Length(S) else B := A + Length(S);`r`n")
  [void]$sb.Append("  while A < B do begin Inc(A, 2); Dec(B); end;`r`n  if S = '' then Exit;`r`n  A := A * B + Ord(S[1]) - Pos('x', S);`r`n  B := (A div 3) mod 7;`r`n  if (A xor B) and 1 = 0 then B := B + Length(S) * 2 else A := A - Ord(S[1]);`r`n  while B > A do begin Dec(B, 3); Inc(A); end;`r`n  A := (B shr 2) + (A shl 1) - Length(S) * 5;`r`nend;`r`n`r`n")
}
[void]$sb.Append("end.`r`n")
[IO.File]::WriteAllText($dup, $sb.ToString(), [Text.ASCIIEncoding]::new())

$script:Run = 0
function Invoke-Lint([string[]]$LintArgs) {
  $script:Run++
  $o = Join-Path $WorkDir "r$($script:Run).out"; $e = Join-Path $WorkDir "r$($script:Run).err"
  $env:DRAGLINT_PROFILE = '1'
  try {
    $p = Start-Process $Exe -ArgumentList $LintArgs -WorkingDirectory $WorkDir -RedirectStandardOutput $o `
      -RedirectStandardError $e -NoNewWindow -PassThru
    $null = $p.Handle; $p.WaitForExit()
  } finally { Remove-Item Env:\DRAGLINT_PROFILE -ErrorAction SilentlyContinue }
  $f = @(); try { $f = @([IO.File]::ReadAllText($o) | ConvertFrom-Json | ForEach-Object { $_ }) } catch { }
  $ph = @{}
  foreach ($m in [regex]::Matches([IO.File]::ReadAllText($e), '\[lint-phase\]\s+(\S+)\s+([0-9.]+) s')) {
    $ph[$m.Groups[1].Value] = [double]::Parse($m.Groups[2].Value, [Globalization.CultureInfo]::InvariantCulture)
  }
  return [pscustomobject]@{ Findings = $f; Phase = $ph }
}
function PhaseOf($r, $name) { if ($r.Phase.ContainsKey($name)) { $r.Phase[$name] } else { 0.0 } }

$rules = & $Exe rules --json 2>$null | Out-String | ConvertFrom-Json
$on = @($rules.rules | Where-Object default_enabled | ForEach-Object id)
Check 'CONTROL: rules --json lists default-on rules' ($on.Count -gt 100) "count=$($on.Count)"

$base = Invoke-Lint @('lint', $big, '--json')
$basePchar = @($base.Findings | Where-Object { $_.rule -eq 'pchar-arithmetic' }).Count
Check 'CONTROL: the unflagged run reports findings' ($base.Findings.Count -gt 0) "count=$($base.Findings.Count)"
Check 'CONTROL: the unflagged run reports pchar-arithmetic' ($basePchar -gt 0) "count=$basePchar"

$noP = Invoke-Lint @('lint', $big, '--json', '--disable', 'pchar-arithmetic')
$noPchar = @($noP.Findings | Where-Object { $_.rule -eq 'pchar-arithmetic' }).Count
Check '--disable pchar-arithmetic drops its findings' ($noPchar -eq 0) "count=$noPchar"
Check '--disable pchar-arithmetic keeps every other finding' ($noP.Findings.Count -eq ($base.Findings.Count - $basePchar)) "got=$($noP.Findings.Count) want=$($base.Findings.Count - $basePchar)"

$all = Invoke-Lint @('lint', $big, '--json', '--disable', ($on -join ','))
Check '--disable <every default-on rule> reports nothing' ($all.Findings.Count -eq 0) "count=$($all.Findings.Count)"
$bScm = PhaseOf $base 'scm-rules'; $aScm = PhaseOf $all 'scm-rules'
# TAILS168 #1: the type-oracle lookup (manifest index probes, +1.3 s next to the
# dll-win64 manifest) is its own phase, so scm-rules times the rule pass alone and
# the ratio below no longer depends on which drag-lint.json sits beside the exe.
Check 'CONTROL: the profile times the type-oracle lookup apart (scm-oracle)' ($base.Phase.ContainsKey('scm-oracle') -and $all.Phase.ContainsKey('scm-oracle') -and $all.Phase.ContainsKey('file-setup')) "phases=$($base.Phase.Keys -join ',')"
Check 'CONTROL: the unflagged run spends measurable time in scm-rules' ($bScm -ge 0.5) "scm-rules=$bScm s"
Check "--disable <every default-on rule> skips the .scm pass (under $MaxRatio x the unflagged scm-rules)" ($aScm -lt $bScm * $MaxRatio) "disabled=$aScm s unflagged=$bScm s"
# TAILS168 #2: the built-in per-file checkers (ast-checks .. v151) honour --disable too.
$NotBuiltin = @('setup', 'library-store', 'scm-oracle', 'scm-rules', 'file-setup', 'clone', 'after-checkers', 'end')
function BuiltinOf($r) { $s = 0.0; foreach ($k in $r.Phase.Keys) { if ($NotBuiltin -notcontains $k) { $s += $r.Phase[$k] } }; $s }
$bBi = BuiltinOf $base; $aBi = BuiltinOf $all
Check 'CONTROL: the unflagged run spends measurable time in the built-in checkers' ($bBi -ge 0.5) "builtin=$([math]::Round($bBi, 3)) s"
Check "--disable <every default-on rule> skips the built-in checkers (under $MaxRatio x the unflagged built-in phases)" ($aBi -lt $bBi * $MaxRatio) "disabled=$([math]::Round($aBi, 3)) s unflagged=$([math]::Round($bBi, 3)) s"

# Fixture 3: a built-in finding (raise-in-finally) with and without a dl:ok marker.
# Skipping a checker must not change an answer: the unmarked file loses exactly the
# disabled rule; the marked file keeps its marker verdict, because a rule a marker
# names is still computed (RuleKeptByRun) so the marker stays accounted.
$rifBody = "`r`n`r`ninterface`r`n`r`nuses System.SysUtils;`r`n`r`nprocedure P;`r`n`r`nimplementation`r`n`r`nprocedure P;`r`nbegin`r`n  try`r`n    Sleep(1);`r`n  finally`r`n    raise Exception.Create('x');MARK`r`n  end;`r`nend;`r`n`r`nend.`r`n"
$rifN = Join-Path $WorkDir 'uRifN.pas'; $rifM = Join-Path $WorkDir 'uRifM.pas'
[IO.File]::WriteAllText($rifN, 'unit uRifN;' + $rifBody.Replace('MARK', ''), [Text.ASCIIEncoding]::new())
[IO.File]::WriteAllText($rifM, 'unit uRifM;' + $rifBody.Replace('MARK', ' // dl:ok raise-in-finally -- REVIEWED 2026-12-08: fixture'), [Text.ASCIIEncoding]::new())
function RulesOf($r) { (@($r.Findings | ForEach-Object { "$($_.rule)@$($_.start_line)" }) | Sort-Object) -join ' ' }
$nBase = Invoke-Lint @('lint', $rifN, '--json'); $nOff = Invoke-Lint @('lint', $rifN, '--json', '--disable', 'raise-in-finally')
$nRif = @($nBase.Findings | Where-Object { $_.rule -eq 'raise-in-finally' }).Count
Check 'CONTROL: the unmarked fixture reports raise-in-finally' ($nRif -gt 0) "count=$nRif"
$want = (@($nBase.Findings | Where-Object { $_.rule -ne 'raise-in-finally' } | ForEach-Object { "$($_.rule)@$($_.start_line)" }) | Sort-Object) -join ' '
Check '--disable raise-in-finally drops exactly its findings' ((RulesOf $nOff) -eq $want) "got=[$(RulesOf $nOff)] want=[$want]"
$mBase = Invoke-Lint @('lint', $rifM, '--json'); $mOff = Invoke-Lint @('lint', $rifM, '--json', '--disable', 'raise-in-finally')
Check '--disable of a marked rule leaves the marker verdicts unchanged' ((RulesOf $mOff) -eq (RulesOf $mBase)) "disabled=[$(RulesOf $mOff)] unflagged=[$(RulesOf $mBase)]"

$dBase = Invoke-Lint @('lint', $dup, '--json')
$dRule = Invoke-Lint @('lint', $dup, '--json', '--rule', 'duplicate-code')
$dOff  = Invoke-Lint @('lint', $dup, '--json', '--disable', 'duplicate-code')
$cBase = @($dBase.Findings | Where-Object { $_.rule -eq 'duplicate-code' }).Count
$cRule = @($dRule.Findings | Where-Object { $_.rule -eq 'duplicate-code' }).Count
$cOff  = @($dOff.Findings  | Where-Object { $_.rule -eq 'duplicate-code' }).Count
Check 'CONTROL: --rule duplicate-code reports the clones' ($cRule -gt 0) "count=$cRule"
Check 'CONTROL: the unflagged run reports the clones' ($cBase -gt 0) "count=$cBase"
Check '--disable duplicate-code reports no clones' ($cOff -eq 0) "count=$cOff"
$bClone = PhaseOf $dBase 'clone'; $oClone = PhaseOf $dOff 'clone'
if ($bClone -ge 0.2) {
  Check "--disable duplicate-code skips the clone pass (under $MaxRatio x the unflagged clone phase)" ($oClone -lt $bClone * $MaxRatio) "disabled=$oClone s unflagged=$bClone s"
} else {
  Write-Host "  [INFO] clone phase too short to compare ($bClone s); output checks above still hold"
}

if ($script:Failed) { Write-Host 'run_lint_disable_prunes_guard: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'run_lint_disable_prunes_guard: PASS' -ForegroundColor Green
exit 0
} finally {
  if (Test-Path $WorkDir) { try { [System.IO.Directory]::Delete($WorkDir, $true) } catch { } }
}
