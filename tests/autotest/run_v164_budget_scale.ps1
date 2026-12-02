# v164 CLI-TAILS item 4: the per-rule budget scales with the size of the linted file (RuleBudgetScaledMs), so a rule that
# overruns the flat budget on a SMALL file is no longer skipped on a LARGE one (CLI.pas / Storage.SQLite.pas gave
# rule-skipped-budget notes whenever the machine was busy).
#   S1 control: small fixture, seam 600 ms, budget 300 ms -> the rule IS skipped (one note)           (true before and after)
#   S2 the same fixture padded to ~800 KB, same seam and budget -> NOT skipped, no note, finding kept (RED before the fix)
#   S3 padded file, seam 6000 ms, budget 300 ms (cap 8x = 2400 ms) -> skipped again: the scale has a ceiling
# Usage: run_v164_budget_scale.ps1 [-Exe <drag-lint.exe>]
param([string]$Exe = 'third_party\dll-win64\drag-lint.exe')
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if (-not [IO.Path]::IsPathRooted($Exe)) { $Exe = Join-Path $repo $Exe }
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "SKIP: exe not found: $Exe"; exit 77 }
$work = Join-Path $env:TEMP ('v164budgetscale-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($work)
$script:fail = 0
function Check([bool]$Ok, [string]$What) { if ($Ok) { Write-Host "PASS $What" } else { $script:fail++; Write-Host "FAIL $What" } }
function RunLint([string]$File, [string]$Sleep) {
  $cfg = Join-Path $work 'cfg.json'
  [IO.File]::WriteAllText($cfg, '{ "rule_time_budget_ms": 300 }', [Text.Encoding]::ASCII)
  $env:DRAGLINT_TEST_RULE_SLEEP_MS = $Sleep
  try { $out = & { $ErrorActionPreference = 'Continue'; & $Exe lint $File --config $cfg --json 2>$null } }
  finally { Remove-Item Env:\DRAGLINT_TEST_RULE_SLEEP_MS -ErrorAction SilentlyContinue }
  $txt = ($out -join "`n").Trim()
  if ($txt -eq '') { return @() }
  return @(($txt | ConvertFrom-Json | ForEach-Object { $_ }))
}
try {
  $small = Join-Path $work 'BudgetFixture.pas'
  Copy-Item (Join-Path $PSScriptRoot 'fixtures\v152budget\BudgetFixture.pas') $small
  $text = [IO.File]::ReadAllText($small)
  $pad = "{ " + ('x' * 1000) + " }`r`n"
  $big = Join-Path $work 'BigFixture.pas'
  $i = $text.IndexOf("`r`n")
  [IO.File]::WriteAllText($big, $text.Substring(0, $i + 2) + ($pad * 800) + $text.Substring($i + 2), [Text.Encoding]::ASCII)
  Check (([IO.FileInfo]$big).Length -gt 700000) 'S0 control: the padded fixture is about 800 KB'
  $s1 = @(RunLint $small 'writeln-in-gui-app=600')
  Check ((@($s1 | Where-Object { $_.rule -eq 'rule-skipped-budget' }).Count -eq 1) -and -not (@($s1.rule) -contains 'writeln-in-gui-app')) 'S1 small file: the overrunning rule is skipped (one note)'
  $s2 = @(RunLint $big 'writeln-in-gui-app=600')
  Check ((@($s2 | Where-Object { $_.rule -eq 'rule-skipped-budget' }).Count -eq 0) -and (@($s2.rule) -contains 'writeln-in-gui-app')) 'S2 large file: the same overrun is within the scaled budget'
  $s3 = @(RunLint $big 'writeln-in-gui-app=6000')
  Check (@($s3 | Where-Object { $_.rule -eq 'rule-skipped-budget' }).Count -eq 1) 'S3 large file: an overrun past the 8x ceiling is still skipped'
} finally { try { [IO.Directory]::Delete($work, $true) } catch { } }
if ($script:fail -gt 0) { Write-Host "run_v164_budget_scale: FAIL ($script:fail)"; exit 1 }
Write-Host 'run_v164_budget_scale: PASS'; exit 0
