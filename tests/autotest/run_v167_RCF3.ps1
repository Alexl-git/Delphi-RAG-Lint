# positive-control: consecutive-declaration-section
# dl:serial: re-stages <exeDir>\rules (the catalogue every other runner reads); under -Jobs it raced readers (guard run_battery_jobs_guard)
# positive-control: empty-declaration-section
# positive-control: legacy-initialization-section
# positive-control: uses-not-alphabetical
<#
  run_v167_RCF3.ps1 -- lane RC-F3 (1.67, PLAN-RULES-167 P1.3): four declaration-section rules, each with a `lint --fix`
  fixer routed through the compile gate (GATE-A: src\refactor\DRagLint.Refactor.CompileGate.pas).
    consecutive-declaration-section, empty-declaration-section, uses-not-alphabetical
                                   -- coded rules, src\lint\v167\DRagLint.V167.RCF3.pas
    legacy-initialization-section  -- rules\legacy-initialization-section.json/.scm
    fixers                         -- src\lint\fixers\DRagLint.Fix.V167.RCF3.pas (uses-not-alphabetical: RISKY, manual-only)

  R  rule fixtures (tests\fixtures\v167\rcf3\*, tests\lint\empty-declaration-section.pas, tests\lint\legacy-initialization-
     section*.pas), linted from a scratch copy with all four ids enabled: per file and per id the finding LINES equal the
     expected set exactly (every other line is a near-miss that must stay silent); a plain lint reports the three rules ON by
     default since 1.67 (DEFAULTS167: consecutive-declaration-section, empty-declaration-section, legacy-initialization-section 1.71 -- $OnNow) on exactly
     those lines and not the one that ships OFF (positive control: uses-not-alphabetical).
  Per fixer, in a scratch copy of the console project RcfThreeDemo.dpr/.dproj (the unit under test is RcfUnit.pas):
    A  rules --json: fixable=true, default_enabled=true for $OnNow (DEFAULTS167) and false for the other one; fix_manual_only
       only for uses-not-alphabetical
    B  every before*.pas fires the expected count with --enable; WITHOUT --enable it reports nothing for a rule that ships OFF
       and the same count for a rule ON by default (DEFAULTS167)
    C  `lint --fix --fix-rule <id> --apply` (gate on): exit 0, the proof line, the unit BYTE-IDENTICAL to after*.pas, no
       `dlgp` proof line left
    D  reindex: the rule is silent on the fixed unit; a second --fix --apply changes no byte (idempotent)
    E  every decline*.pas still fires, and --fix --apply changes no byte and runs no gate (refusal decided before the gate)
    F  the gate REFUSES the fix of before.pas gated by a SIBLING copy's project -> exit 1, REFUSED (not-compiled), unchanged
  uses-not-alphabetical only:
    G  refuse.pas (two used units declare TThing; the sort rebinds it to a string): with the index the rule is SILENT
       (1.70.1 USESALPHA: an order-dependent pair); linted WITHOUT an index it fires (positive control) and the gate
       REFUSES that fix (compile-error), the unit byte-identical; with --no-compile-gate the same sort IS written
    H  manual-only: a batch `--fix --apply` without --fix-rule changes no byte
  Needs dcc for A-H: SKIPs those (R still runs) when rsvars.bat is missing.
  Parameters: -Exe <engine> (default src\cli\Win64\Debug\drag-lint.exe), -Rsvars, -Only <rule id>, -RulesOnly (part R only).
#>
param(
  [string]$Exe    = '',
  [string]$Rsvars = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat',
  [string]$Only   = '',
  [switch]$RulesOnly
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Continue'
$script:Failed = $false
$script:Checks = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $script:Checks++
  if ($Ok) { Write-Host "  ok   $Name" } else { $script:Failed = $true; Write-Host "  FAIL $Name $Detail" -ForegroundColor Red }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe  = (Resolve-Path $Exe).Path
$Repo = (Resolve-Path "$PSScriptRoot\..\..").Path
$RulesDst = Join-Path (Split-Path $Exe -Parent) 'rules'
if (-not (Test-Path $RulesDst)) { [IO.Directory]::CreateDirectory($RulesDst) | Out-Null }
Copy-Item "$Repo\rules\*.scm" $RulesDst -Force
Copy-Item "$Repo\rules\*.json" $RulesDst -Force
$Fx   = "$Repo\tests\fixtures\v167\autofix"
$Rx   = "$Repo\tests\fixtures\v167\rcf3"
$Lint = "$Repo\tests\lint"
$StrictCfg = "$Fx\strict\drag-lint-lint.json"
$Tmp  = Join-Path $env:TEMP ('v167rcf3_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
[IO.Directory]::CreateDirectory($Tmp) | Out-Null
$script:Seq = 0
$Ids = @('consecutive-declaration-section', 'empty-declaration-section', 'legacy-initialization-section', 'uses-not-alphabetical')
$IdList = $Ids -join ','
# ON by default: two since 1.67 (DEFAULTS167), legacy-initialization-section since 1.71 (RULESON); uses-not-alphabetical stays OFF
$OnNow = @('consecutive-declaration-section', 'empty-declaration-section', 'legacy-initialization-section')

function Lint-Json([string[]]$Argv) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @Argv 2>$null }
  $txt = ($raw | Where-Object { $_ -is [string] }) -join "`n"
  $i = $txt.IndexOf('['); if ($i -lt 0) { return @() }
  return @($txt.Substring($i) | ConvertFrom-Json | ForEach-Object { $_ })
}

# ---- R: rule fixtures ----
$RuleCases = @(
  @{ File = "$Rx\Sections.pas";          Hits = @{ 'consecutive-declaration-section' = @(11, 34, 60, 68) } },
  @{ File = "$Rx\EmptyUnit.pas";         Hits = @{ 'empty-declaration-section' = @(1) } },
  @{ File = "$Rx\EmptyUnitInit.pas";     Hits = @{ } },
  @{ File = "$Rx\EmptyUnitInclude.pas";  Hits = @{ } },
  @{ File = "$Rx\EmptyUnitAggregator.pas"; Hits = @{ } },
  @{ File = "$Rx\UsesOrder.pas";         Hits = @{ 'uses-not-alphabetical' = @(9, 17) } },
  @{ File = "$Rx\UsesSorted.pas";        Hits = @{ } },
  @{ File = "$Rx\UsesGroups.pas";        Hits = @{ 'uses-not-alphabetical' = @(20, 25) } },
  @{ File = "$Rx\UsesUnsorted.pas";      Hits = @{ 'uses-not-alphabetical' = @(10, 10, 11) } },
  # Gate: linted WITHOUT the strict config -- the default intent gate (threshold 80, 1.70.1 USESALPHA)
  @{ File = "$Rx\UsesSlip.pas";          Hits = @{ 'uses-not-alphabetical' = @(16) }; Gate = $true },
  @{ File = "$Rx\UsesUnsorted.pas";      Hits = @{ };                                  Gate = $true },
  @{ File = "$Rx\UsesProgram.dpr";       Hits = @{ } },
  @{ File = "$Lint\empty-declaration-section.pas";          Hits = @{ 'empty-declaration-section' = @(9, 16, 28, 53, 57) } },
  @{ File = "$Lint\legacy-initialization-section.pas";      Hits = @{ 'legacy-initialization-section' = @(15) } },
  @{ File = "$Lint\legacy-initialization-section-empty.pas"; Hits = @{ 'legacy-initialization-section' = @(7) } },
  @{ File = "$Lint\legacy-initialization-section-good.pas";  Hits = @{ } }
)

function Run-RuleFixtures {
  Write-Host 'R rule fixtures' -ForegroundColor Cyan
  # r: the strict policy (drag-lint-lint.json, threshold 0) the RC-F3 fixtures were written for; rg: the default gate
  $work = Join-Path $Tmp 'r'
  $gateWork = Join-Path $Tmp 'rg'
  [IO.Directory]::CreateDirectory($work) | Out-Null
  [IO.Directory]::CreateDirectory($gateWork) | Out-Null
  Copy-Item $StrictCfg $work
  foreach ($case in $RuleCases) {
    $name = Split-Path $case.File -Leaf
    $copy = Join-Path $(if ($case.Gate) { $gateWork } else { $work }) $name
    if ($case.Gate) { $name += ' (default threshold)' }
    Copy-Item $case.File $copy -Force
    $found = Lint-Json @('lint', $copy, '--enable', $IdList, '--json')
    foreach ($id in $Ids) {
      if ($Only -and ($Only -ne $id)) { continue }
      $want = @()
      if ($case.Hits.ContainsKey($id)) { $want = @($case.Hits[$id] | Sort-Object) }
      $got = @($found | Where-Object { $_.rule -eq $id } | ForEach-Object { [int]$_.start_line } | Sort-Object)
      Check "R $name ${id}: lines [$($want -join ',')]" (($want -join ',') -eq ($got -join ',')) "got [$($got -join ',')]"
    }
    $plain = Lint-Json @('lint', $copy, '--json')
    $bad = @()
    foreach ($id in $Ids) {
      $wantP = @(); if (($OnNow -contains $id) -and $case.Hits.ContainsKey($id)) { $wantP = @($case.Hits[$id] | Sort-Object) }
      $gotP = @($plain | Where-Object { $_.rule -eq $id } | ForEach-Object { [int]$_.start_line } | Sort-Object)
      if (($wantP -join ',') -ne ($gotP -join ',')) { $bad += "$id want [$($wantP -join ',')] got [$($gotP -join ',')]" }
    }
    Check "R $name plain lint: the two ON-by-default ids on exactly their lines, the OFF id silent (DEFAULTS167, RULESON 1.71)" ($bad.Count -eq 0) ($bad -join '; ')
  }
}

# ---- A-H: fixers through the gate ----
$FixCases = @(
  @{ Id = 'consecutive-declaration-section'; Before = @{ 'before' = 6 };                      Decline = @{ 'decline' = 3 } },
  @{ Id = 'empty-declaration-section';       Before = @{ 'before' = 2 };                      Decline = @{ 'decline' = 3 } },
  @{ Id = 'legacy-initialization-section';   Before = @{ 'before' = 1; 'before-empty' = 1 };  Decline = @{ 'decline' = 1; 'decline-oneline' = 1 } },
  @{ Id = 'uses-not-alphabetical';           Before = @{ 'before' = 2; 'before-oneline' = 1 }; Decline = @{ 'decline' = 2 } }
)

function New-Copy([string]$Rule, [string]$Variant) {
  $script:Seq++
  $d = Join-Path $Tmp ('c' + $script:Seq)
  [IO.Directory]::CreateDirectory($d) | Out-Null
  Copy-Item "$Fx\RcfThreeDemo.dpr", "$Fx\RcfThreeDemo.dproj" $d
  Copy-Item "$Fx\rcf3-support\*.pas" $d
  Copy-Item "$Fx\$Rule\$Variant.pas" (Join-Path $d 'RcfUnit.pas')
  Copy-Item $StrictCfg $d
  $c = @{ Dir = $d; Proj = (Join-Path $d 'RcfThreeDemo.dproj'); Unit = (Join-Path $d 'RcfUnit.pas'); Db = (Join-Path $d 'p.sqlite') }
  Index-Copy $c
  return $c
}
function Index-Copy($C) {
  & { $ErrorActionPreference = 'Continue'; & $Exe index --project $C.Proj --db $C.Db --library-db none *> (Join-Path $C.Dir 'index.log') }
  if ($LASTEXITCODE -ne 0) { throw "index $($C.Dir) exit $LASTEXITCODE" }
}
function Found($C, [string]$Rule, [bool]$Enable = $true, [bool]$Loose = $false) {
  # OFF control: neither --enable nor --rule (a coded V151 rule treats --rule <id> as "run it", like --enable)
  # $Loose: no --db, so no index (uses-not-alphabetical then cannot see an order-dependent pair)
  $a = @('lint', '--in', $C.Unit) + $(if ($Loose) { @() } else { @('--db', $C.Db) }) + @('--json')
  if ($Enable) { $a += @('--enable', $Rule, '--rule', $Rule) }
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>$null } | Out-String
  return ([regex]::Matches($raw, '"rule"\s*:\s*"' + [regex]::Escape($Rule) + '"')).Count
}
function Fix($C, [string]$Rule, [string]$Proj, [string[]]$Extra = @(), [bool]$Named = $true, [bool]$Loose = $false) {
  $a = @('lint', '--in', $C.Unit) + $(if ($Loose) { @() } else { @('--db', $C.Db) }) + @('--enable', $Rule, '--fix')
  if ($Named) { $a += @('--fix-rule', $Rule) }
  $a += @('--apply', '--no-backup', '--rsvars', $Rsvars, '--project', $Proj) + $Extra
  $out = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>&1 | ForEach-Object { "$_" } } | Out-String
  return @{ Code = $LASTEXITCODE; Out = $out }
}
function Hash($p) { return (Get-FileHash $p -Algorithm SHA1).Hash }
function NoMarker($C) {
  foreach ($f in Get-ChildItem $C.Dir -File -Include *.pas, *.dpr -Recurse) { if ([IO.File]::ReadAllText($f.FullName) -match 'dlgp-') { return $false } }
  return $true
}

function Run-Fixers {
  $cat = (& { $ErrorActionPreference = 'Continue'; & $Exe rules --json 2>$null } | Out-String) | ConvertFrom-Json | ForEach-Object { $_ }
  foreach ($case in $FixCases) {
    $Rule = $case.Id
    if ($Only -and ($Only -ne $Rule)) { continue }
    Write-Host $Rule -ForegroundColor Cyan
    $row = @($cat.rules | Where-Object { $_.id -eq $Rule })
    $manual = ($Rule -eq 'uses-not-alphabetical')
    $isOn = ($OnNow -contains $Rule)
    Check "$Rule A rules --json fixable=true, default_enabled=$($isOn.ToString().ToLower())" (($row.Count -eq 1) -and ([bool]$row[0].fixable) -and ([bool]$row[0].default_enabled -eq $isOn)) ($row | ConvertTo-Json -Compress -Depth 2)
    Check "$Rule A fix_manual_only=$manual" (($row.Count -eq 1) -and ([bool]$row[0].fix_manual_only -eq $manual)) ($row | ConvertTo-Json -Compress -Depth 2)
    foreach ($Variant in $case.Before.Keys) {
      $After = "$Fx\$Rule\" + $Variant.Replace('before', 'after') + '.pas'
      $C = New-Copy $Rule $Variant
      $n = Found $C $Rule
      Check "$Rule B $Variant.pas fires $($case.Before[$Variant])" ($n -eq $case.Before[$Variant]) "findings=$n"
      $n = Found $C $Rule $false
      if ($isOn) {
        Check "$Rule B $Variant.pas fires $($case.Before[$Variant]) without --enable (ON by default since 1.67)" ($n -eq $case.Before[$Variant]) "findings=$n"
      } else {
        Check "$Rule B $Variant.pas positive control: silent without --enable" ($n -eq 0) "findings=$n"
      }
      $r = Fix $C $Rule $C.Proj
      Check "$Rule C $Variant.pas exit 0" ($r.Code -eq 0) "exit $($r.Code) $($r.Out)"
      Check "$Rule C $Variant.pas proof line" ($r.Out -match 'compile gate: proof: build 2 compiled every rewritten source file \(1\)') $r.Out
      Check "$Rule C $Variant.pas unit byte-identical to $(Split-Path $After -Leaf)" ((Hash $C.Unit) -eq (Hash $After))
      Check "$Rule C $Variant.pas no proof line left" (NoMarker $C)
      Index-Copy $C
      $n = Found $C $Rule
      Check "$Rule D $Variant.pas rule silent on the fixed unit" ($n -eq 0) "findings=$n"
      $h1 = Hash $C.Unit
      $r2 = Fix $C $Rule $C.Proj
      Check "$Rule D $Variant.pas second --fix: exit 0, no byte changed" (($r2.Code -eq 0) -and ((Hash $C.Unit) -eq $h1)) "exit $($r2.Code) $($r2.Out)"
    }
    foreach ($Variant in $case.Decline.Keys) {
      $D = New-Copy $Rule $Variant
      $n = Found $D $Rule
      Check "$Rule E $Variant.pas still fires $($case.Decline[$Variant])" ($n -eq $case.Decline[$Variant]) "findings=$n"
      $hD = Hash $D.Unit
      $r = Fix $D $Rule $D.Proj
      Check "$Rule E $Variant.pas: no byte changed, no gate run" (((Hash $D.Unit) -eq $hD) -and ($r.Out -notmatch 'compile gate: build 1')) "exit $($r.Code) $($r.Out)"
    }
    $A = New-Copy $Rule 'before'
    $B = New-Copy $Rule 'before'
    $hA = Hash $A.Unit
    $r = Fix $A $Rule $B.Proj
    Check "$Rule F gate refuses: exit 1, REFUSED (not-compiled)" (($r.Code -eq 1) -and ($r.Out -match 'REFUSED \(not-compiled\)')) "exit $($r.Code) $($r.Out)"
    Check "$Rule F unit byte-identical after the refusal" ((Hash $A.Unit) -eq $hA)
    if ($manual) {
      $G = New-Copy $Rule 'refuse'
      Check "$Rule G refuse.pas silent with the index (RcfAlpha and RcfZeta both declare TThing: the order matters)" ((Found $G $Rule) -eq 0)
      Check "$Rule G positive control: refuse.pas linted without an index fires 1" ((Found $G $Rule $true $true) -eq 1)
      $hG = Hash $G.Unit
      $r = Fix $G $Rule $G.Proj @() $true $true
      Check "$Rule G gate refuses: exit 1, REFUSED (compile-error)" (($r.Code -eq 1) -and ($r.Out -match 'REFUSED \(compile-error\)')) "exit $($r.Code) $($r.Out)"
      Check "$Rule G unit byte-identical after the refusal" ((Hash $G.Unit) -eq $hG)
      $r = Fix $G $Rule $G.Proj @('--no-compile-gate') $true $true
      Check "$Rule G positive control: --no-compile-gate writes the sort" ([IO.File]::ReadAllText($G.Unit) -match 'RcfAlpha,\s+RcfZeta;') "exit $($r.Code) $($r.Out)"
      $H = New-Copy $Rule 'before'
      $hH = Hash $H.Unit
      $r = Fix $H $Rule $H.Proj @() $false
      Check "$Rule H manual-only: a batch --fix without --fix-rule changes no byte" ((Hash $H.Unit) -eq $hH) "exit $($r.Code) $($r.Out)"
    }
  }
}

try {
  Run-RuleFixtures
  if (-not $RulesOnly) {
    if (Test-Path $Rsvars) { Run-Fixers } else { Write-Host "SKIP A-H: no rsvars.bat ($Rsvars)" -ForegroundColor Yellow }
  }
}
finally { try { [IO.Directory]::Delete($Tmp, $true) } catch { } }
if ($script:Failed) { Write-Host ("run_v167_RCF3: FAILED ({0} checks)" -f $script:Checks) -ForegroundColor Red; exit 1 }
Write-Host ("run_v167_RCF3: PASS ({0} checks)" -f $script:Checks)
exit 0
