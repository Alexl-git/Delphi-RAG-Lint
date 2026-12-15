# positive-control: enum-raw-literal
# positive-control: enum-explicit-values-no-rtti
# positive-control: const-group-enum
<#
  run_v165_enumrules.ps1 -- 1.65 lane ENUMRULES (PLAN-163 addendum E6 + E7 + const-group-enum) on
  tests\fixtures\v165\enumrules.

  Three AST rules, all hint, all OFF by default (new rules stay OFF until measured):
    enum-raw-literal             an enum value turned into a char (Char / AnsiChar / Chr, with or without Ord) and
                                 compared with / case'd over / assigned a char literal, or an enum cast from the
                                 ordinal of a char literal (TKind(Ord('A'))). The integer-literal forms are
                                 enum-ordinal-cast's (a pure mirror, dropped here).
    enum-explicit-values-no-rtti an enum declaration whose explicit values are not the natural 0..n ordinals.
    const-group-enum             an integer type alias with a gapless family (3+) of integer consts (typed, or named Alias_X = SmallInt(n)).
  A fixture line that must report carries "// FIRE <rule>"; every other line must stay silent.
  Parameters: -Exe <engine> (default src\cli\Win64\Debug\drag-lint.exe), -WorkDir.
  Exit 0 only when every check passed.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v165-enumrules-$PID"
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Stop'
$script:Failed = $false
$script:Checks = 0
function Check($n, $ok, $d = '') {
  $script:Checks++
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $(if ($ok) { '' } else { $d })) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
$Fix = (Resolve-Path "$PSScriptRoot\..\fixtures\v165\enumrules").Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
$Src = Join-Path $WorkDir 'src'
New-Item -ItemType Directory $Src | Out-Null
Copy-Item "$Fix\*" $Src
$Db = Join-Path $WorkDir 'p.sqlite'
$Cfg = Join-Path $WorkDir 'cfg.json'
[IO.File]::WriteAllText($Cfg, '{}', [Text.Encoding]::ASCII)
& { $ErrorActionPreference = 'Continue'; & $Exe index $Src --db $Db 2>&1 | ForEach-Object { "$_" } } | Out-Null

function Get-Raw([string[]]$Argv) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @Argv 2>$null }
  return (($raw | Where-Object { $_ -is [string] }) -join "`n")
}
function Get-Lint([string[]]$Argv) {
  $txt = Get-Raw ($Argv + @('--json'))
  $i = $txt.IndexOf('['); if ($i -lt 0) { return @() }
  return ,@($txt.Substring($i) | ConvertFrom-Json | ForEach-Object { $_ })
}
function RuleOf($f) { if ($f.rule_id) { $f.rule_id } else { $f.rule } }
function Short($f) { $p = if ($f.file_path) { $f.file_path } elseif ($f.path) { $f.path } else { $f.file }; "{0}:{1} {2}" -f (Split-Path $p -Leaf), $f.start_line, (RuleOf $f) }

$Rules = @('enum-raw-literal', 'enum-explicit-values-no-rtti', 'const-group-enum')
$Expect = @{ 'enum-raw-literal' = 7; 'enum-explicit-values-no-rtti' = 3; 'const-group-enum' = 3 }
$All = @{}
foreach ($rule in $Rules) {
  Write-Host "RULE $rule" -ForegroundColor Cyan
  $want = @(Get-ChildItem $Src -Filter *.pas | ForEach-Object { $f = $_; $n = 0
    [IO.File]::ReadAllLines($f.FullName) | ForEach-Object { $n++; if ($_ -match "// FIRE $rule\b") { "{0}:{1} {2}" -f $f.Name, $n, $rule } } })
  $found = @(); foreach ($pf in Get-ChildItem $Src -Filter *.pas) { $found += Get-Lint @('lint', $pf.FullName, '--db', $Db, '--config', $Cfg, '--rule', $rule) }
  $All[$rule] = $found
  $got = @($found | ForEach-Object { Short $_ })
  Check "$rule has $($Expect[$rule]) firing controls" ($want.Count -eq $Expect[$rule]) "($($want.Count))"
  foreach ($w in $want) { Check "fires $w" ($got -contains $w) "(got: $($got -join ', '))" }
  $extra = @($got | Where-Object { $want -notcontains $_ })
  Check "$rule is silent elsewhere (EnumRulesNeg near misses included)" ($extra.Count -eq 0) ($extra -join ', ')
}

Write-Host 'MESSAGES' -ForegroundColor Cyan
$m7 = @($All['enum-explicit-values-no-rtti'] | Where-Object { $_.message -match 'TTest' }) | Select-Object -First 1
Check 'E7 names the type, the first explicit value and RTTI' (($null -ne $m7) -and ($m7.message -match 'Elem1 = -2') -and ($m7.message -match 'RTTI') -and ($m7.severity -eq 'hint')) "($($m7 | ConvertTo-Json -Compress))"
$mc = @($All['const-group-enum'] | Where-Object { $_.message -match 'TInspLevel' }) | Select-Object -First 1
Check 'const-group-enum names the alias, the count and the range' (($null -ne $mc) -and ($mc.message -match '4 consts') -and ($mc.message -match '-1\.\.2')) "($($mc | ConvertTo-Json -Compress))"
$m6 = @($All['enum-raw-literal'] | Where-Object { $_.message -match "Char\(AVerd\) = 'A'" }) | Select-Object -First 1
Check 'E6 quotes the offending expression' ($null -ne $m6) "($(@($All['enum-raw-literal'] | ForEach-Object { $_.message }) -join ' | '))"

Write-Host 'OVERLAP (C1)' -ForegroundColor Cyan
$ord = @(Get-Lint @('lint', (Join-Path $Src 'EnumRulesNeg.pas'), '--db', $Db, '--config', $Cfg, '--rule', 'enum-ordinal-cast'))
Check 'positive control: Ord(AVerd) = 2 is enum-ordinal-cast territory and still reports there (E6 stays silent on it)' (@($ord).Count -ge 1) "($(@($ord).Count))"

Write-Host 'DEFAULT OFF + CATALOG' -ForegroundColor Cyan
$plain = @(); foreach ($pf in Get-ChildItem $Src -Filter *.pas) { $plain += Get-Lint @('lint', $pf.FullName, '--db', $Db, '--config', $Cfg) }
$leak = @($plain | Where-Object { $Rules -contains (RuleOf $_) })
Check 'no new rule fires without --rule / --enable (the plain run did report other rules)' (($leak.Count -eq 0) -and ($plain.Count -gt 0)) "($($plain.Count) findings, $($leak.Count) leaked)"
$cat = (Get-Raw @('rules', '--json')) | ConvertFrom-Json | ForEach-Object { $_ }
foreach ($rule in $Rules) {
  $row = @($cat.rules | Where-Object { $_.id -eq $rule })
  Check "rules lists $rule as a hint, OFF by default" (($row.Count -eq 1) -and ($row[0].default_severity -eq 'hint') -and (-not $row[0].default_enabled)) "($($row | ConvertTo-Json -Compress))"
}
$en = @(); foreach ($pf in Get-ChildItem $Src -Filter *.pas) { $en += Get-Lint @('lint', $pf.FullName, '--db', $Db, '--config', $Cfg, '--enable', 'enum-explicit-values-no-rtti') }
Check '--enable turns a rule on without --rule (enum-explicit-values-no-rtti: 3)' (@($en | Where-Object { (RuleOf $_) -eq 'enum-explicit-values-no-rtti' }).Count -eq 3) "($(@($en).Count))"

Write-Host ("`n{0} checks" -f $script:Checks)
if ($script:Failed) { Write-Host 'FAILED' -ForegroundColor Red; exit 1 }
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }   # v165 FINISH r11: a green run leaves no work dir (battery TEMP GROWTH GUARD); a red one keeps it as evidence
Write-Host 'ALL PASSED' -ForegroundColor Green
exit 0