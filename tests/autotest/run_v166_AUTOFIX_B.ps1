<#
  run_v166_AUTOFIX_B.ps1 -- lane AUTOFIX-B (1.66): `lint --fix` for unneeded-forward-declaration (F5), missing-inherited-call (F6),
  missing-begin-update (F8), trivial-accessor (F9), loop-off-by-one (F10), stream-position-not-reset (RC-E #25) and the CODED
  pos-arguments-swapped fixer (it declines unless the call has exactly 2 arguments), all routed through the compile gate
  (GATE-A: src\refactor\DRagLint.Refactor.CompileGate.pas; contract C:\TEMP\claude\lanes\v166\GATE-A\CONTRACT.md).
  F8 / F9 / F10 / stream-position are SUGGESTIONS: manual-only, they run only when --fix-rule names them.

  Fixtures tests\fixtures\v166\autofix\<rule>\{before,after,decline}.pas and the console project AfDemo.dpr/.dproj that compiles
  the unit (so the gate's build proof says "proved"). Per rule, in a scratch copy deleted on every exit path:
    A  rules --json lists the rule fixable=true (fix_manual_only=true for the suggestion-only ones)
    B  before.pas: the rule fires (the positive control: an engine without the fixer still passes this and fails C)
    C  `lint --fix --fix-rule <rule> --apply` (gate on): exit 0, "compile gate: proof: ... compiled every rewritten source file
       (1)", the unit is BYTE-IDENTICAL to after.pas, and no `dlgp` proof line is left in any file
    D  reindex: the rule reports nothing on the fixed unit; a second --fix --apply changes no byte (idempotent)
    E  decline.pas: --fix --apply changes no byte and runs no gate (the refusal is decided before the gate)
    F  the gate REFUSES: the same fix of before.pas gated by a SIBLING copy's project (never compiles this unit)
       -> exit 1, REFUSED (not-compiled), the unit byte-identical
    M  manual-only rules: a plain --fix --apply (no --fix-rule) changes no byte
  trivial-accessor: G refuse.pas (a Word field behind an Integer property: `read FValue` is E2008) -> REFUSED (compile-error),
       byte-identical; with --no-compile-gate the breaking fix IS written (the refusal came from the gate, not the fixer).
  loop-off-by-one: K decline-string.pas -- `Length(pS) downto 0` on a 1-based string: no byte changes, no gate runs (REVFIX-166).
  pos-arguments-swapped: H decline3.pas -- `PosEx(pText, ';', 2)` has 3 arguments, the swap would drop the offset and still
       compile: no byte changes, no gate runs; I the 3-argument call stays, the rule still reports it.
  Needs dcc: SKIPs (exit 0) when rsvars.bat is missing.
  Parameters: -Exe <engine> (default src\cli\Win64\Debug\drag-lint.exe), -Rsvars, -Only <rule id> (one rule).
#>
param(
  [string]$Exe    = '',
  [string]$Rsvars = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat',
  [string]$Only   = ''
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Continue'
$script:Failed = $false
$script:Checks = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $script:Checks++
  if ($Ok) { Write-Host "  ok   $Name" } else { $script:Failed = $true; Write-Host "  FAIL $Name $Detail" -ForegroundColor Red }
}
if (-not (Test-Path $Rsvars)) { Write-Host "SKIP: no rsvars.bat ($Rsvars)" -ForegroundColor Yellow; exit 0 }
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
$Fx  = (Resolve-Path "$PSScriptRoot\..\fixtures\v166\autofix").Path
$Tmp = Join-Path $env:TEMP ('v166afb_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
[IO.Directory]::CreateDirectory($Tmp) | Out-Null
$script:Seq = 0
# Manual = the fixer is a suggestion (MarkFixManualOnly): it runs only when --fix-rule names it
$Rules = @(
  @{ Id = 'unneeded-forward-declaration'; Manual = $false },
  @{ Id = 'missing-inherited-call';       Manual = $false },
  @{ Id = 'missing-begin-update';         Manual = $true  },
  @{ Id = 'trivial-accessor';             Manual = $true  },
  @{ Id = 'loop-off-by-one';              Manual = $true  },
  @{ Id = 'stream-position-not-reset';    Manual = $true  })
if ($Only) { $Rules = @($Rules | Where-Object { $_.Id -eq $Only }) }

function New-Copy([string]$Rule, [string]$Variant) {
  $script:Seq++
  $d = Join-Path $Tmp ('c' + $script:Seq)
  [IO.Directory]::CreateDirectory($d) | Out-Null
  Copy-Item "$Fx\AfDemo.dpr", "$Fx\AfDemo.dproj" $d
  Copy-Item "$Fx\$Rule\$Variant.pas" (Join-Path $d 'AfUnit.pas')
  $c = @{ Dir = $d; Proj = (Join-Path $d 'AfDemo.dproj'); Unit = (Join-Path $d 'AfUnit.pas'); Db = (Join-Path $d 'p.sqlite') }
  Index-Copy $c
  return $c
}
function Index-Copy($C) {
  & { $ErrorActionPreference = 'Continue'; & $Exe index --project $C.Proj --db $C.Db --library-db none *> (Join-Path $C.Dir 'index.log') }
  if ($LASTEXITCODE -ne 0) { throw "index $($C.Dir) exit $LASTEXITCODE" }
}
function Found($C, [string]$Rule) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe lint --in $C.Unit --db $C.Db --enable $Rule --rule $Rule --json 2>$null } | Out-String
  return ([regex]::Matches($raw, '"rule"\s*:')).Count
}
function Fix($C, [string]$Rule, [string]$Proj, [string[]]$Extra = @(), [bool]$NamesRule = $true) {
  $a = @('lint', '--in', $C.Unit, '--db', $C.Db, '--enable', $Rule, '--fix')
  if ($NamesRule) { $a += @('--fix-rule', $Rule) }
  $a += @('--apply', '--no-backup', '--rsvars', $Rsvars, '--project', $Proj) + $Extra
  $out = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>&1 | ForEach-Object { "$_" } } | Out-String
  return @{ Code = $LASTEXITCODE; Out = $out }
}
function Hash($p) { return (Get-FileHash $p -Algorithm SHA1).Hash }
function NoMarker($C) {
  foreach ($f in Get-ChildItem $C.Dir -File -Include *.pas, *.dpr -Recurse) { if ([IO.File]::ReadAllText($f.FullName) -match 'dlgp-') { return $false } }
  return $true
}
function Same-Bytes([string]$A, [string]$B) { return ((Hash $A) -eq (Hash $B)) }

try {
  $cat = (& { $ErrorActionPreference = 'Continue'; & $Exe rules --json 2>$null } | Out-String) | ConvertFrom-Json | ForEach-Object { $_ }
  foreach ($Spec in $Rules) {
    $Rule = $Spec.Id
    Write-Host $Rule -ForegroundColor Cyan
    $row = @($cat.rules | Where-Object { $_.id -eq $Rule })
    Check "$Rule A rules --json fixable=true" (($row.Count -eq 1) -and ([bool]$row[0].fixable)) ($row | ConvertTo-Json -Compress)
    if ($Spec.Manual) { Check "$Rule A fix_manual_only=true" (($row.Count -eq 1) -and ([bool]$row[0].fix_manual_only)) ($row | ConvertTo-Json -Compress) }
    $After = "$Fx\$Rule\after.pas"
    # B + M + C + D
    $C = New-Copy $Rule 'before'
    $n = Found $C $Rule
    Check "$Rule B fires on before.pas" ($n -ge 1) "findings=$n"
    $hBefore = Hash $C.Unit
    if ($Spec.Manual) {
      $r = Fix $C $Rule $C.Proj @() $false
      Check "$Rule M plain --fix (no --fix-rule) changes no byte" ((Hash $C.Unit) -eq $hBefore) "exit $($r.Code) $($r.Out)"
    }
    $r = Fix $C $Rule $C.Proj
    Check "$Rule C exit 0" ($r.Code -eq 0) "exit $($r.Code) $($r.Out)"
    Check "$Rule C proof line" ($r.Out -match 'compile gate: proof: build 2 compiled every rewritten source file \(1\)') $r.Out
    Check "$Rule C unit byte-identical to after.pas" (Same-Bytes $C.Unit $After) "(before hash kept: $((Hash $C.Unit) -eq $hBefore))"
    Check "$Rule C no proof line left" (NoMarker $C)
    Index-Copy $C
    $n = Found $C $Rule
    Check "$Rule D rule silent on the fixed unit" ($n -eq 0) "findings=$n"
    $h1 = Hash $C.Unit
    $r2 = Fix $C $Rule $C.Proj
    Check "$Rule D second --fix: exit 0, no byte changed" (($r2.Code -eq 0) -and ((Hash $C.Unit) -eq $h1)) "exit $($r2.Code) $($r2.Out)"
    # E decline
    $D = New-Copy $Rule 'decline'
    Check "$Rule E decline.pas still fires (the decline is the fixer's, not a silent rule)" ((Found $D $Rule) -ge 1)
    $hD = Hash $D.Unit
    $r = Fix $D $Rule $D.Proj
    Check "$Rule E decline.pas: no byte changed, no gate run" (((Hash $D.Unit) -eq $hD) -and ($r.Out -notmatch 'compile gate: build 1')) "exit $($r.Code) $($r.Out)"
    # F the gate refuses (sibling project never compiles this unit)
    $A = New-Copy $Rule 'before'
    $B = New-Copy $Rule 'before'
    $hA = Hash $A.Unit
    $r = Fix $A $Rule $B.Proj
    Check "$Rule F gate refuses: exit 1, REFUSED (not-compiled)" (($r.Code -eq 1) -and ($r.Out -match 'REFUSED \(not-compiled\)')) "exit $($r.Code) $($r.Out)"
    Check "$Rule F unit byte-identical after the refusal" ((Hash $A.Unit) -eq $hA)
  }
  if ((-not $Only) -or ($Only -eq 'trivial-accessor')) {
    Write-Host 'trivial-accessor: the compile-error refusal' -ForegroundColor Cyan
    $Rule = 'trivial-accessor'
    $G = New-Copy $Rule 'refuse'
    Check "$Rule G refuse.pas fires" ((Found $G $Rule) -eq 1)
    $hG = Hash $G.Unit
    $r = Fix $G $Rule $G.Proj
    Check "$Rule G gate refuses: exit 1, REFUSED (compile-error)" (($r.Code -eq 1) -and ($r.Out -match 'REFUSED \(compile-error\)')) "exit $($r.Code) $($r.Out)"
    Check "$Rule G unit byte-identical after the refusal" ((Hash $G.Unit) -eq $hG)
    $r = Fix $G $Rule $G.Proj @('--no-compile-gate')
    Check "$Rule G positive control: --no-compile-gate writes the breaking fix" ([IO.File]::ReadAllText($G.Unit) -match 'read FValue') "exit $($r.Code) $($r.Out)"
  }
  if ((-not $Only) -or ($Only -eq 'loop-off-by-one')) {
    # REVFIX-166 (REV-166 should-fix 2): `Length(pS) downto 0` on a 1-based STRING -- the old fix `Length(pS) - 1 downto 0`
    # compiles, still reads pS[0] and skips the last character. The array shapes of before.pas (C above) stay fixed.
    Write-Host 'loop-off-by-one: a 1-based string is declined' -ForegroundColor Cyan
    $Rule = 'loop-off-by-one'
    $K = New-Copy $Rule 'decline-string'
    Check "$Rule K decline-string.pas fires (Length(pS) downto 0 on a string)" ((Found $K $Rule) -ge 1)
    $hK = Hash $K.Unit
    $r = Fix $K $Rule $K.Proj
    Check "$Rule K string: no byte changed, no gate run (no Length(pS) - 1)" (((Hash $K.Unit) -eq $hK) -and ($r.Out -notmatch 'compile gate: build 1')) "exit $($r.Code) $($r.Out)"
  }
  if ((-not $Only) -or ($Only -eq 'pos-arguments-swapped')) {
    Write-Host 'pos-arguments-swapped: coded fixer, exactly 2 arguments' -ForegroundColor Cyan
    $Rule = 'pos-arguments-swapped'
    $H = New-Copy $Rule 'decline3'
    Check "$Rule H decline3.pas fires (PosEx(pText, ';', 2) has 3 arguments)" ((Found $H $Rule) -ge 1)
    $hH = Hash $H.Unit
    $r = Fix $H $Rule $H.Proj
    Check "$Rule H 3-argument call: no byte changed, no gate run" (((Hash $H.Unit) -eq $hH) -and ($r.Out -notmatch 'compile gate: build 1')) "exit $($r.Code) $($r.Out)"
    Check "$Rule I the offset survives: PosEx(pText, ';', 2) still in the unit" ([IO.File]::ReadAllText($H.Unit) -match "PosEx\(pText, ';', 2\)")
    $P = New-Copy $Rule 'before'
    $r = Fix $P $Rule $P.Proj
    Check "$Rule J 2-argument calls are still swapped (exit 0, Pos(';', pText))" (($r.Code -eq 0) -and ([IO.File]::ReadAllText($P.Unit) -match "Pos\(';', pText\)")) "exit $($r.Code) $($r.Out)"
  }
}
finally { try { [IO.Directory]::Delete($Tmp, $true) } catch { } }
if ($script:Failed) { Write-Host ("run_v166_AUTOFIX_B: FAILED ({0} checks)" -f $script:Checks) -ForegroundColor Red; exit 1 }
Write-Host ("run_v166_AUTOFIX_B: PASS ({0} checks)" -f $script:Checks)
exit 0
