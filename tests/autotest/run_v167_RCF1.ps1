# positive-control: contains-before-remove
# positive-control: empty-argument-list
# positive-control: explicit-tobject-inheritance
# positive-control: free-then-nil-to-freeandnil
# positive-control: pascal-style-result
# positive-control: use-last-element
<#
  run_v167_RCF1.ps1 -- lane RC-F1 (1.67, PLAN-RULES-167 P1.1): six new rules, each with a `lint --fix` fixer routed
  through the compile gate (GATE-A: src\refactor\DRagLint.Refactor.CompileGate.pas).
    contains-before-remove, empty-argument-list, use-last-element  -- JSON "fix" entries in rules\<id>.json
    explicit-tobject-inheritance, free-then-nil-to-freeandnil (risky), pascal-style-result
                                                                    -- coded fixers, src\lint\fixers\DRagLint.Fix.V167.RCF1.pas
  (pascal-style-result is also a coded RULE: src\lint\v167\DRagLint.V167.RCF1.pas.)

  Fixtures tests\fixtures\v167\autofix\<rule>\{before,after,decline}.pas (+ refuse.pas for free-then-nil-to-freeandnil)
  and the console project RcfOneDemo.dpr/.dproj that compiles the unit (so the gate's build proof says "proved").
  Per rule, in a scratch copy that is deleted on every exit path:
    A  rules --json lists the rule fixable=true and default_enabled=false for contains-before-remove and empty-argument-list
       (they ship OFF) and default_enabled=true for the four rules ON by default since 1.67 (DEFAULTS167, $OnNow)
    B  before.pas: the rule fires with --enable; WITHOUT --enable it reports nothing for a rule that ships OFF (positive control),
       and exactly the same findings as the --enable run for a rule ON by default (DEFAULTS167)
    C  `lint --fix --fix-rule <rule> --apply` (gate on): exit 0, "compile gate: proof: ... compiled every rewritten source
       file (1)", the unit is BYTE-IDENTICAL to after.pas, and no `dlgp` proof line is left in any file
    D  reindex: the rule reports nothing on the fixed unit; a second --fix --apply changes no byte (idempotent)
    E  every decline*.pas: --fix --apply changes no byte and runs no gate (the refusal is decided before the gate);
       free-then-nil-to-freeandnil\decline-property.pas: the receiver is a PROPERTY (FreeAndNil(Prop) compiles and leaves
       the field dangling) -> the fixer declines
    F  the gate REFUSES: the same fix of before.pas gated by a SIBLING copy's project (which never compiles this unit)
       -> exit 1, REFUSED (not-compiled), the unit byte-identical
  free-then-nil-to-freeandnil only: G refuse.pas (`T.Free; T := nil;` on a local of an INTERFACE type with a Free method: the static proof
       accepts a declared variable, FreeAndNil(T) does not compile): the gate REFUSES (compile-error), unit byte-identical; with --no-compile-gate the same fix IS written
       (the positive control: the refusal came from the gate, not from the fixer).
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
$Fx  = (Resolve-Path "$PSScriptRoot\..\fixtures\v167\autofix").Path
$Tmp = Join-Path $env:TEMP ('v167rcf1_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
[IO.Directory]::CreateDirectory($Tmp) | Out-Null
$script:Seq = 0
$Rules = @('contains-before-remove', 'empty-argument-list', 'explicit-tobject-inheritance', 'free-then-nil-to-freeandnil',
           'pascal-style-result', 'use-last-element')
if ($Only) { $Rules = @($Rules | Where-Object { $_ -eq $Only }) }
# ON by default since 1.67 (DEFAULTS167); contains-before-remove and empty-argument-list stay OFF
$OnNow = @('explicit-tobject-inheritance', 'free-then-nil-to-freeandnil', 'pascal-style-result', 'use-last-element')

function New-Copy([string]$Rule, [string]$Variant) {
  $script:Seq++
  $d = Join-Path $Tmp ('c' + $script:Seq)
  [IO.Directory]::CreateDirectory($d) | Out-Null
  Copy-Item "$Fx\RcfOneDemo.dpr", "$Fx\RcfOneDemo.dproj" $d
  Copy-Item "$Fx\$Rule\$Variant.pas" (Join-Path $d 'RcfUnit.pas')
  $c = @{ Dir = $d; Proj = (Join-Path $d 'RcfOneDemo.dproj'); Unit = (Join-Path $d 'RcfUnit.pas'); Db = (Join-Path $d 'p.sqlite') }
  Index-Copy $c
  return $c
}
function Index-Copy($C) {
  & { $ErrorActionPreference = 'Continue'; & $Exe index --project $C.Proj --db $C.Db --library-db none *> (Join-Path $C.Dir 'index.log') }
  if ($LASTEXITCODE -ne 0) { throw "index $($C.Dir) exit $LASTEXITCODE" }
}
function Found($C, [string]$Rule, [bool]$Enable = $true) {
  # OFF control: neither --enable nor --rule (a coded V151 rule treats --rule <id> as "run it", like --enable)
  $a = @('lint', '--in', $C.Unit, '--db', $C.Db, '--json')
  if ($Enable) { $a += @('--enable', $Rule, '--rule', $Rule) }
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>$null } | Out-String
  return ([regex]::Matches($raw, '"rule"\s*:\s*"' + [regex]::Escape($Rule) + '"')).Count
}
function Fix($C, [string]$Rule, [string]$Proj, [string[]]$Extra = @()) {
  $a = @('lint', '--in', $C.Unit, '--db', $C.Db, '--enable', $Rule, '--fix', '--fix-rule', $Rule, '--apply', '--no-backup',
         '--rsvars', $Rsvars, '--project', $Proj) + $Extra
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
  foreach ($Rule in $Rules) {
    Write-Host $Rule -ForegroundColor Cyan
    $row = @($cat.rules | Where-Object { $_.id -eq $Rule })
    $isOn = ($OnNow -contains $Rule)
    Check "$Rule A rules --json fixable=true, default_enabled=$($isOn.ToString().ToLower())" (($row.Count -eq 1) -and ([bool]$row[0].fixable) -and ([bool]$row[0].default_enabled -eq $isOn)) ($row | ConvertTo-Json -Compress -Depth 2)
    $After = "$Fx\$Rule\after.pas"
    # B + C + D
    $C = New-Copy $Rule 'before'
    $n = Found $C $Rule
    Check "$Rule B fires on before.pas" ($n -ge 1) "findings=$n"
    $nOpt = $n
    $n = Found $C $Rule $false
    if ($isOn) {
      Check "$Rule B fires without --enable, same findings as the opt-in run (ON by default since 1.67)" (($n -ge 1) -and ($n -eq $nOpt)) "findings=$n opt-in=$nOpt"
    } else {
      Check "$Rule B positive control: silent without --enable (the rule ships OFF)" ($n -eq 0) "findings=$n"
    }
    $hBefore = Hash $C.Unit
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
    # E decline (every decline*.pas of the rule)
    foreach ($Variant in @(Get-ChildItem "$Fx\$Rule" -Filter 'decline*.pas' | ForEach-Object { $_.BaseName })) {
      $D = New-Copy $Rule $Variant
      $hD = Hash $D.Unit
      $r = Fix $D $Rule $D.Proj
      Check "$Rule E $Variant.pas: no byte changed, no gate run" (((Hash $D.Unit) -eq $hD) -and ($r.Out -notmatch 'compile gate: build 1')) "exit $($r.Code) $($r.Out)"
    }
    # F the gate refuses (sibling project never compiles this unit)
    $A = New-Copy $Rule 'before'
    $B = New-Copy $Rule 'before'
    $hA = Hash $A.Unit
    $r = Fix $A $Rule $B.Proj
    Check "$Rule F gate refuses: exit 1, REFUSED (not-compiled)" (($r.Code -eq 1) -and ($r.Out -match 'REFUSED \(not-compiled\)')) "exit $($r.Code) $($r.Out)"
    Check "$Rule F unit byte-identical after the refusal" ((Hash $A.Unit) -eq $hA)
  }
  if ((-not $Only) -or ($Only -eq 'free-then-nil-to-freeandnil')) {
    Write-Host 'free-then-nil-to-freeandnil: the compile-error refusal' -ForegroundColor Cyan
    $Rule = 'free-then-nil-to-freeandnil'
    $G = New-Copy $Rule 'refuse'
    Check "$Rule G refuse.pas fires" ((Found $G $Rule) -eq 1)
    $hG = Hash $G.Unit
    $r = Fix $G $Rule $G.Proj
    Check "$Rule G gate refuses: exit 1, REFUSED (compile-error)" (($r.Code -eq 1) -and ($r.Out -match 'REFUSED \(compile-error\)')) "exit $($r.Code) $($r.Out)"
    Check "$Rule G unit byte-identical after the refusal" ((Hash $G.Unit) -eq $hG)
    $r = Fix $G $Rule $G.Proj @('--no-compile-gate')
    Check "$Rule G positive control: --no-compile-gate writes the breaking fix" ([IO.File]::ReadAllText($G.Unit) -match 'FreeAndNil\(T\);') "exit $($r.Code) $($r.Out)"
  }
}
finally { try { [IO.Directory]::Delete($Tmp, $true) } catch { } }
if ($script:Failed) { Write-Host ("run_v167_RCF1: FAILED ({0} checks)" -f $script:Checks) -ForegroundColor Red; exit 1 }
Write-Host ("run_v167_RCF1: PASS ({0} checks)" -f $script:Checks)
exit 0
