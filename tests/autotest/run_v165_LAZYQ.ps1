# v165 LAZYQ: rule-query loading contracts.
#   P1 control: a fixture rule with a KNOWN predicate loads and fires exactly where it should (2 hits)
#   P2 a fixture rule with a misspelt predicate (#mathc?) is a RULE-LOAD-FAIL naming the predicate (RED before: it loaded)
#   P3 that rule reports nothing (RED before: an unknown predicate passed, so it matched EVERY identifier)
#   P4 audit: every shipped rules\*.scm loads with no RULE-LOAD-FAIL (positive control: >= 100 rules counted)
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

  $ship = Join-Path $repo 'rules'
  $n = @(Get-ChildItem -LiteralPath $ship -Filter *.scm -Recurse).Count
  $o4 = RunLint $fx $ship
  $fails = @($o4 | Where-Object { $_ -match 'RULE-LOAD-FAIL' })
  Check (($n -ge 100) -and ($fails.Count -eq 0)) ("P4 audit: all {0} shipped rules load (RULE-LOAD-FAIL lines: {1}) {2}" -f $n, $fails.Count, ($fails -join ' | '))
} finally { try { [IO.Directory]::Delete($work, $true) } catch { } }
if ($script:fail -gt 0) { Write-Host "run_v165_LAZYQ: FAIL ($script:fail)"; exit 1 }
Write-Host 'run_v165_LAZYQ: PASS'; exit 0
