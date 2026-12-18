# positive-control: loop-index-exceeds-static-array
# positive-control: setfocus-in-formcreate
<#
  run_v165_RCD.ps1 -- 1.65 lane RC-D: the coded rules loop-index-exceeds-static-array (bug-patterns) and
  setfocus-in-formcreate (ui) on tests\fixtures\v165\rcd (PLAN-RULES-166 section 5, RC-D.1 and RC-D.2), the
  setfocus fixer, and the catalog rows of all four RC-D rules (the .scm pair shift-count-out-of-range and
  sizeof-managed-type is proven by tests\lint\run_lint_tests.ps1 -Filter).

  RULES: a fixture line that must report carries "// FIRE <rule>"; every other line must stay silent. Each coded rule
    must fire on every FIRE line (an engine without the rule fails here -- the positive control), stay silent
    everywhere else (the GOOD and near-miss cases included), fire in a plain lint-all (ON by default) and be listed
    by `rules --json` as a warning with default_enabled=true.
  FIXER: FocusForm.pas copied to a work dir and indexed; `lint --fix --fix-rule setfocus-in-formcreate` proposes ONE
    risky edit, --apply writes `ActiveControl := Edit1;`, the rule then reports nothing and a second --fix applies nothing.
  Parameters: -Exe <engine> (default src\cli\Win64\Debug\drag-lint.exe), -WorkDir.
  Exit 0 only when every check passed.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v165-rcd-$PID"
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
try {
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
$Fix = (Resolve-Path "$PSScriptRoot\..\fixtures\v165\rcd").Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
$Src = Join-Path $WorkDir 'src'
New-Item -ItemType Directory $Src | Out-Null
Copy-Item "$Fix\*" $Src
# a UTF-8 BOM in front of a text DFM must not silence setfocus-in-formcreate: FocusBom is FocusForm with the BOM added
[IO.File]::WriteAllText("$Src\FocusBom.pas", ([IO.File]::ReadAllText("$Fix\FocusForm.pas") -replace 'FocusForm', 'FocusBom' -replace 'TfrmFocus', 'TfrmBom'), [Text.Encoding]::ASCII)
$BomBody = [Text.Encoding]::ASCII.GetBytes(([IO.File]::ReadAllText("$Fix\FocusForm.dfm") -replace 'frmFocus', 'frmBom' -replace 'TfrmFocus', 'TfrmBom'))
[IO.File]::WriteAllBytes("$Src\FocusBom.dfm", ([byte[]](0xEF, 0xBB, 0xBF) + $BomBody))
$Db = Join-Path $WorkDir 'p.sqlite'
$Cfg = Join-Path $WorkDir 'cfg.json'
[IO.File]::WriteAllText($Cfg, '{}', [Text.Encoding]::ASCII)
& { $ErrorActionPreference = 'Continue'; & $Exe index $Src --db $Db 2>&1 | ForEach-Object { "$_" } } | Out-Null
$Rules = @('loop-index-exceeds-static-array', 'setfocus-in-formcreate')

function Get-Found([string[]]$Argv) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @Argv --json 2>$null }
  $txt = ($raw | Where-Object { $_ -is [string] }) -join "`n"
  $i = $txt.IndexOf('['); if ($i -lt 0) { return @() }
  return ,@($txt.Substring($i) | ConvertFrom-Json | ForEach-Object { $_ } | Where-Object { $_.rule -ne 'library-rules-not-run' } | ForEach-Object {
    $r = if ($_.rule_id) { $_.rule_id } else { $_.rule }
    $p = if ($_.file_path) { $_.file_path } elseif ($_.path) { $_.path } else { $_.file }
    "{0}:{1} {2}" -f (Split-Path $p -Leaf), $_.start_line, $r })
}
function Get-Wanted([string]$Rule) {
  return ,@(Get-ChildItem $Src -Filter *.pas | ForEach-Object { $f = $_; $n = 0
    [IO.File]::ReadAllLines($f.FullName) | ForEach-Object { $n++; if ($_ -match "// FIRE $Rule\b") { "{0}:{1} {2}" -f $f.Name, $n, $Rule } } })
}

Write-Host 'TRIGGER AND CONTROL CASES' -ForegroundColor Cyan
foreach ($Rule in $Rules) {
  $want = Get-Wanted $Rule
  $got  = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg, '--rule', $Rule)
  Check "$Rule has firing controls" ($want.Count -gt 0)
  foreach ($w in $want) { Check "fires $w" ($got -contains $w) }
  $extra = @($got | Where-Object { $want -notcontains $_ })
  Check "$Rule is silent elsewhere (the near-miss and good control cases included)" ($extra.Count -eq 0) ($extra -join ', ')
}

Write-Host 'DEFAULT RUN' -ForegroundColor Cyan
$all = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg)
foreach ($Rule in $Rules) { Check "$Rule fires in a plain lint-all (ON by default)" (@($all | Where-Object { $_ -match " $Rule$" }).Count -ge 1) }

Write-Host 'THE CATALOG' -ForegroundColor Cyan
$cat = (& { $ErrorActionPreference = 'Continue'; & $Exe rules --json 2>$null } | Out-String) | ConvertFrom-Json | ForEach-Object { $_ }
$Cats = [ordered]@{ 'loop-index-exceeds-static-array' = 'bug-patterns'; 'setfocus-in-formcreate' = 'ui'; 'shift-count-out-of-range' = 'bug-patterns'; 'sizeof-managed-type' = 'bug-patterns' }
foreach ($r in $Cats.Keys) {
  $row = @($cat.rules | Where-Object { $_.id -eq $r })
  Check "rules lists $r as a $($Cats[$r]) warning, default_enabled=true" (($row.Count -eq 1) -and ($row[0].category -eq $Cats[$r]) -and ($row[0].default_severity -eq 'warning') -and ([bool]$row[0].default_enabled -eq $true)) "($($row | ConvertTo-Json -Compress))"
}

Write-Host 'THE SETFOCUS FIXER' -ForegroundColor Cyan
$F = Join-Path $Src 'FocusForm.pas'
function Run([string[]]$a) { & { $ErrorActionPreference = 'Continue'; & $Exe lint $F --db $Db --config $Cfg @a 2>&1 | ForEach-Object { "$_" } } }
function Count-Rule { $x = Get-Found @('lint', $F, '--db', $Db, '--config', $Cfg, '--rule', 'setfocus-in-formcreate'); $x.Count }
Check 'rule fires once on FocusForm.pas before the fix' ((Count-Rule) -eq 1) "got $(Count-Rule)"
$dry = Run @('--fix', '--fix-rule', 'setfocus-in-formcreate')
Check 'dry run proposes exactly one edit' (@($dry | Where-Object { $_ -match '^\s+replace L' }).Count -eq 1) ($dry -join ' | ')
Check 'dry run flags the fix risky' (($dry -join "`n") -match 'risky')
Run @('--fix', '--fix-rule', 'setfocus-in-formcreate', '--apply', '--no-compile-gate') | Out-Null
$t = [IO.File]::ReadAllText($F)
Check 'the OnCreate call became ActiveControl := Edit1;' ($t -match '(?m)^\s*ActiveControl := Edit1;')
Check 'the FormShow call and the unbound TOther call are untouched' (([regex]::Matches($t, 'SetFocus')).Count -eq 2)
& { $ErrorActionPreference = 'Continue'; & $Exe index $Src --db $Db 2>&1 | ForEach-Object { "$_" } } | Out-Null
Check 'the rule is silent after the fix' ((Count-Rule) -eq 0) "got $(Count-Rule)"
$again = Run @('--fix', '--fix-rule', 'setfocus-in-formcreate', '--apply', '--no-compile-gate')
Check 'second --fix applies nothing' (-not (($again -join "`n") -match 'applied [1-9]')) ($again -join ' | ')

if ($script:Failed) { Write-Host ("FAIL ({0} checks)" -f $script:Checks) -ForegroundColor Red; exit 1 }
Write-Host ("PASS ({0} checks)" -f $script:Checks) -ForegroundColor Green
exit 0
} finally {
  if (($WorkDir -like "$env:TEMP\drag-lint-v165-rcd-$PID*") -and (Test-Path -LiteralPath $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
}
