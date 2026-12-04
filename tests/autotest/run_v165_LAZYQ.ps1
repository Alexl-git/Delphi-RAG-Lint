# v165 LAZYQ: rule-query loading contracts.
#   P1 control: a fixture rule with a KNOWN predicate loads and fires exactly where it should (2 hits)
#   P2 a fixture rule with a misspelt predicate (#mathc?) is a RULE-LOAD-FAIL naming the predicate (RED before: it loaded)
#   P3 that rule reports nothing (RED before: an unknown predicate passed, so it matched EVERY identifier)
#   P4 audit: every shipped rules\*.scm loads with no RULE-LOAD-FAIL (positive control: >= 100 rules counted)
#   L1 lazy compile: --rule <id> compiles ONE query and reports none of the broken rules it never runs (RED before: all compiled)
#   L2 a broken query is reported once, at first use, beside a good rule that still fires
#   L3 a broken rule the literal pre-filter skips for the file is never compiled, never reported (RED before)
# Usage: run_v165_LAZYQ.ps1 [-Exe <drag-lint.exe>]
param([string]$Exe = 'third_party\dll-win64\drag-lint.exe')
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if (-not [IO.Path]::IsPathRooted($Exe)) { $Exe = Join-Path $repo $Exe }
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "SKIP: exe not found: $Exe"; exit 77 }
$work = Join-Path $env:TEMP ('v165lazyq-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($work)
$script:fail = 0
function Check([bool]$Ok, [string]$What) { if ($Ok) { Write-Host "PASS $What" } else { $script:fail++; Write-Host "FAIL $What" } }
function RunLint([string]$File, [string]$RulesDir) {
  $out = & { $ErrorActionPreference = 'Continue'; & $Exe lint $File --rules-dir $RulesDir 2>&1 | ForEach-Object { "$_" } }
  return @($out)
}
try {
  $rules = Join-Path $work 'rules'
  [void][IO.Directory]::CreateDirectory($rules)
  [IO.File]::WriteAllText((Join-Path $rules 'zz-good.scm'), "((identifier) @warn (#match? @warn `"(?i)^zzmarker`$`"))`r`n", [Text.Encoding]::ASCII)
  [IO.File]::WriteAllText((Join-Path $rules 'zz-typo.scm'), "((identifier) @warn (#mathc? @warn `"(?i)^zzmarker`$`"))`r`n", [Text.Encoding]::ASCII)
  $fx = Join-Path $work 'Fx.pas'
  [IO.File]::WriteAllText($fx, "unit Fx;`r`n`r`ninterface`r`n`r`nprocedure ZzMarker;`r`n`r`nimplementation`r`n`r`nprocedure ZzMarker;`r`nvar`r`n  A, B: Integer;`r`nbegin`r`n  A:= 1;`r`n  B:= A;`r`nend;`r`n`r`nend.`r`n", [Text.Encoding]::ASCII)

  $o = RunLint $fx $rules
  Check (@($o | Where-Object { $_ -match '\] zz-good:' }).Count -eq 2) 'P1 control: the known-predicate rule fires on both ZzMarker identifiers'
  Check (@($o | Where-Object { $_ -match 'RULE-LOAD-FAIL .*zz-typo\.scm: .*unknown predicate "#mathc\?"' }).Count -eq 1) 'P2 a misspelt predicate is a RULE-LOAD-FAIL naming it'
  Check (@($o | Where-Object { $_ -match '\] zz-typo:' }).Count -eq 0) 'P3 the misspelt rule reports nothing (it used to match every identifier)'

  # Lazy compile (owner ruling 2026-12-02): a query compiles on first use, so RULE-LOAD-FAIL moves to first use.
  [IO.File]::WriteAllText((Join-Path $rules 'zz-broken.scm'), "((exprCall (nosuchnode)) @warn`r`n", [Text.Encoding]::ASCII)
  [IO.File]::WriteAllText((Join-Path $rules 'zz-absent.scm'), "((nosuchnode) @warn (#match? @warn `"(?i)^zzabsent`$`"))`r`n", [Text.Encoding]::ASCII)
  # --rule takes a catalogue id only: zz-picked borrows one through its sidecar.
  [IO.File]::WriteAllText((Join-Path $rules 'zz-picked.scm'), "((identifier) @warn (#match? @warn `"(?i)^zzmarker`$`"))`r`n", [Text.Encoding]::ASCII)
  [IO.File]::WriteAllText((Join-Path $rules 'zz-picked.json'), '{ "id": "writeln-in-gui-app" }', [Text.Encoding]::ASCII)
  $env:DRAGLINT_PROFILE = '1'
  try { $l1 = @(& { $ErrorActionPreference = 'Continue'; & $Exe lint $fx --rules-dir $rules --rule writeln-in-gui-app 2>&1 | ForEach-Object { "$_" } }) }
  finally { $env:DRAGLINT_PROFILE = $null }
  Check (@($l1 | Where-Object { $_ -match '\] writeln-in-gui-app:' }).Count -eq 2) 'L1 control: --rule writeln-in-gui-app fires zz-picked twice'
  Check (@($l1 | Where-Object { $_ -match 'RULE-LOAD-FAIL' }).Count -eq 0) 'L1 --rule writeln-in-gui-app never compiles (or reports) the broken rules it does not run'
  Check (@($l1 | Where-Object { $_ -match '^\[rule-load\] 1 rules compiled' }).Count -eq 1) 'L1 profile: exactly one query compiled for --rule writeln-in-gui-app'
  $o2 = RunLint $fx $rules
  Check (@($o2 | Where-Object { $_ -match 'RULE-LOAD-FAIL .*zz-broken\.scm: tree-sitter query compile failed' }).Count -eq 1) 'L2 the broken rule is reported once, at first use'
  Check (@($o2 | Where-Object { $_ -match 'RULE-LOAD-FAIL .*zz-absent\.scm' }).Count -eq 0) 'L3 a broken rule the literal pre-filter skips for this file is never compiled, never reported'
  Check (@($o2 | Where-Object { $_ -match '\] zz-good:' }).Count -eq 2) 'L2 control: the good rule still fires beside the broken ones'

  $ship = Join-Path $repo 'rules'
  $n = @(Get-ChildItem -LiteralPath $ship -Filter *.scm -Recurse).Count
  $o4 = RunLint $fx $ship
  $fails = @($o4 | Where-Object { $_ -match 'RULE-LOAD-FAIL' })
  Check (($n -ge 100) -and ($fails.Count -eq 0)) ("P4 audit: all {0} shipped rules load (RULE-LOAD-FAIL lines: {1}) {2}" -f $n, $fails.Count, ($fails -join ' | '))
} finally { try { [IO.Directory]::Delete($work, $true) } catch { } }
if ($script:fail -gt 0) { Write-Host "run_v165_LAZYQ: FAIL ($script:fail)"; exit 1 }
Write-Host 'run_v165_LAZYQ: PASS'; exit 0
