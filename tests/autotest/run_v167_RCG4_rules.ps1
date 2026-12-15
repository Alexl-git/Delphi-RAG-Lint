# positive-control: dfm-input-control-on-form-root
# dl:serial: re-stages <exeDir>\rules (the catalogue every other runner reads); under -Jobs it raced readers (guard run_battery_jobs_guard)
# positive-control: explicit-default-property-reference
# positive-control: unused-guard-interface
# positive-control: dfm-component-unused
<#
  run_v167_RCG4_rules.ps1 -- 1.67 lane RC-G4 (PLAN-RULES-167 P2.4, G4.1-G4.4): four index-backed rules; explicit-default-property-reference is ON by default
  since 1.67 (DEFAULTS167, $OnNow below), the other three stay OFF.

    dfm-input-control-on-form-root       G4.1  CheckDfm      tests\fixtures\v167\rcg4\RootInput\
    explicit-default-property-reference  G4.2  CheckFile     tests\fixtures\v167\rcg4\DefaultProp\
    unused-guard-interface               G4.3  CheckFile     tests\fixtures\v167\rcg4\Guard\
    dfm-component-unused                 G4.4  CheckProject  tests\fixtures\v167\rcg4\DfmUnused\  (lint-all only)

  Every fixture project is COPIED to a temp folder and indexed there into a scratch DB (with the platform library, so
  external targets and library ancestry resolve); nothing under the repo or a real project DB is written.
  Expected lines: `// FIRE` in a .pas; a `{ FIRE }` field marks the form-file object of that name (G4.4); G4.1 lists
  its objects below. Checks per rule: (1) exactly the expected (file, line) pairs report, near-miss negatives stay
  silent; (2) the same run without --enable reports 0 of a rule that ships OFF (positive control)
  and exactly the FIRE lines of a rule ON by default (explicit-default-property-reference); (3) without an index the rule
  reports 0 (every check returns nil without a Store); (4) overlap: on every FIRE line the near rules the spec names
  stay silent with every catalog id enabled; (5) `rules --json` lists the id, its category / severity and its default_enabled ($OnNow).
  Parameters: -Exe <engine> (default src\cli\Win64\Debug\drag-lint.exe), -LibDb <platform library DB>
  (default C:\Projects\.drag-lint\library-Win32-D13.sqlite; read only). Exit 0 only when every check passed.
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$LibDb = '')
$ErrorActionPreference = 'Stop'
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
if (-not $LibDb) { $LibDb = 'C:\Projects\.drag-lint\library-Win32-D13.sqlite' }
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
if (-not (Test-Path $LibDb)) { Write-Host "FATAL: library DB not found: $LibDb" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
$Repo = (Resolve-Path "$PSScriptRoot\..\..").Path
$RulesDst = Join-Path (Split-Path $Exe -Parent) 'rules'
if (-not (Test-Path $RulesDst)) { New-Item -ItemType Directory $RulesDst | Out-Null }
Copy-Item "$Repo\rules\*.scm" $RulesDst -Force
Copy-Item "$Repo\rules\*.json" $RulesDst -Force
$Fix = "$Repo\tests\fixtures\v167\rcg4"
$Work = Join-Path $env:TEMP "drag-lint-v167-rcg4-$PID"
New-Item -ItemType Directory $Work | Out-Null
try {

function Invoke-Json([string[]]$Argv) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @Argv 2>$null }
  $txt = ($raw | Where-Object { $_ -is [string] }) -join "`n"
  $i = $txt.IndexOf('['); if ($i -lt 0) { return @() }
  return @($txt.Substring($i) | ConvertFrom-Json | ForEach-Object { $_ })
}
function Get-Lint([string]$File, [string]$Db, [string[]]$Extra = @()) {
  $argv = @('lint', $File, '--json') + $Extra
  # TAILS168: the library is named explicitly, so the answer does not depend on a drag-lint.json beside -Exe
  if ($Db) { $argv += @('--db', $Db, '--library-db', $LibDb) }
  return Invoke-Json $argv
}
function Get-LintAll([string]$Proj, [string[]]$Extra = @()) {
  $out = Join-Path $Work "$Proj.lintall.json"
  if (Test-Path $out) { [IO.File]::Delete($out) }
  $argv = @('lint-all', '--db', (Join-Path $Work "$Proj.sqlite"), '--project', (Join-Path $Work "$Proj\$Proj.dpr"),
    '--json', '--output', $out, '--library-db', $LibDb) + $Extra
  $null = & { $ErrorActionPreference = 'Continue'; & $Exe @argv *>&1 }
  if (-not (Test-Path $out)) { return @() }
  return @(Get-Content $out -Raw | ConvertFrom-Json | ForEach-Object { $_ })
}
function Key($f) { '{0}:{1}' -f (Split-Path $f.file_path -Leaf), $f.start_line }
function Keys($list, $rule) { @($list | Where-Object { $_.rule -eq $rule } | ForEach-Object { Key $_ } | Sort-Object -Unique) }
function Fire-Lines([string]$Pas) {
  $n = 0; $r = @()
  foreach ($l in [IO.File]::ReadAllLines($Pas)) { $n++; if ($l -match '//\s*FIRE\b') { $r += ('{0}:{1}' -f (Split-Path $Pas -Leaf), $n) } }
  return $r
}
function Object-Line([string]$Dfm, [string]$Name) {
  $n = 0
  foreach ($l in [IO.File]::ReadAllLines($Dfm)) { $n++; if ($l -match ('^\s*object\s+' + [regex]::Escape($Name) + '\s*:')) { return ('{0}:{1}' -f (Split-Path $Dfm -Leaf), $n) } }
  return ''
}
function Same($a, $b) { ((@($a) | Sort-Object) -join ',') -eq ((@($b) | Sort-Object) -join ',') }
function Near-On($list, $near, $keys) {
  @($list | Where-Object { ($near -contains $_.rule) -and ($keys -contains (Key $_)) } | ForEach-Object { '{0}@{1}' -f $_.rule, (Key $_) })
}

$Catalog = @((& { $ErrorActionPreference = 'Continue'; & $Exe rules --json 2>$null } | Out-String | ConvertFrom-Json | ForEach-Object { $_ }).rules)
$AllIds = ($Catalog | ForEach-Object { $_.id }) -join ','

Write-Host '== setup: copy + index the four fixture projects (platform library for the resolve pass)'
foreach ($p in 'RootInput', 'DefaultProp', 'Guard', 'DfmUnused') {
  Copy-Item (Join-Path $Fix $p) (Join-Path $Work $p) -Recurse
  $null = & { $ErrorActionPreference = 'Continue'; & $Exe index --project (Join-Path $Work "$p\$p.dpr") --db (Join-Path $Work "$p.sqlite") --library-db $LibDb *>&1 }
  Check "index $p" (Test-Path (Join-Path $Work "$p.sqlite")) "no DB written"
}
$NoIdx = Join-Path $Work 'noidx'
New-Item -ItemType Directory $NoIdx | Out-Null

Write-Host '== catalog'
# ON by default since 1.67 (DEFAULTS167); the other three stay OFF
$OnNow = @('explicit-default-property-reference')
$expect = @{
  'dfm-input-control-on-form-root'      = @('structure', 'hint');
  'explicit-default-property-reference' = @('structure', 'hint');
  'unused-guard-interface'              = @('resource-lifetime', 'warning');
  'dfm-component-unused'                = @('dead-code', 'hint') }
foreach ($id in $expect.Keys) {
  $row = $Catalog | Where-Object { $_.id -eq $id }
  Check "rules --json: $id" ($row -and ($row.category -eq $expect[$id][0]) -and ($row.default_severity -eq $expect[$id][1]) -and ([bool]$row.default_enabled -eq ($OnNow -contains $id))) "row=$($row | ConvertTo-Json -Compress -Depth 2)"
}

Write-Host '== G4.1 dfm-input-control-on-form-root'
$id = 'dfm-input-control-on-form-root'
$db = Join-Path $Work 'RootInput.sqlite'
$root = Join-Path $Work 'RootInput\uRoot.pas'
$want = @('Edit1', 'Memo1', 'ComboBox1', 'CheckBox1', 'cxTextEdit1' | ForEach-Object { Object-Line (Join-Path $Work 'RootInput\uRoot.dfm') $_ })
$got = Get-Lint $root $db @('--enable', $id)
Check 'G4.1 fires on the five root input controls, nothing else (panel children, button, label, TcxLabel silent)' (Same (Keys $got $id) $want) "got=$((Keys $got $id) -join ' ') want=$($want -join ' ')"
$got = Get-Lint (Join-Path $Work 'RootInput\uFrame.pas') $db @('--enable', $id)
Check 'G4.1 near-miss: an edit on a frame root is silent' ((Keys $got $id).Count -eq 0) "got=$((Keys $got $id) -join ' ')"
$got = Get-Lint $root $db
Check 'G4.1 positive control: rule OFF -> 0' ((Keys $got $id).Count -eq 0) "got=$((Keys $got $id) -join ' ')"
Copy-Item (Join-Path $Work 'RootInput\uRoot.*') $NoIdx
$got = Get-Lint (Join-Path $NoIdx 'uRoot.pas') '' @('--enable', $id)
Check 'G4.1 without an index -> 0' ((Keys $got $id).Count -eq 0) "got=$((Keys $got $id) -join ' ')"
$got = Get-Lint $root $db @('--enable', $AllIds)
$other = @($got | Where-Object { ($_.rule -ne $id) -and ($want -contains (Key $_)) } | ForEach-Object { '{0}@{1}' -f $_.rule, (Key $_) })
Check 'G4.1 overlap: every other id silent on the FIRE lines' ($other.Count -eq 0) "other=$($other -join ' ')"

Write-Host '== G4.2 explicit-default-property-reference'
$id = 'explicit-default-property-reference'
$db = Join-Path $Work 'DefaultProp.sqlite'
$pas = Join-Path $Work 'DefaultProp\uDefaultProp.pas'
$want = Fire-Lines $pas
$got = Get-Lint $pas $db @('--enable', $id)
Check 'G4.2 fires on L.Items[..], SL.Strings[..], B.Item[..], L.Items [..] only (TCollection.Items, Self, cast, with silent)' (Same (Keys $got $id) $want) "got=$((Keys $got $id) -join ' ') want=$($want -join ' ')"
$got = Get-Lint $pas $db
Check 'G4.2 ON by default (1.67 DEFAULTS167): a plain lint without --enable reports exactly the FIRE lines' (($want.Count -gt 0) -and (Same (Keys $got $id) $want)) "got=$((Keys $got $id) -join ' ') want=$($want -join ' ')"
Copy-Item $pas $NoIdx
$got = Get-Lint (Join-Path $NoIdx 'uDefaultProp.pas') '' @('--enable', $id)
Check 'G4.2 without an index -> 0' ((Keys $got $id).Count -eq 0) "got=$((Keys $got $id) -join ' ')"
$got = Get-Lint $pas $db @('--enable', $AllIds)
$other = @($got | Where-Object { ($_.rule -ne $id) -and ($want -contains (Key $_)) } | ForEach-Object { '{0}@{1}' -f $_.rule, (Key $_) })
Check 'G4.2 overlap: every other id silent on the FIRE lines' ($other.Count -eq 0) "other=$($other -join ' ')"

Write-Host '== G4.3 unused-guard-interface'
$id = 'unused-guard-interface'
$db = Join-Path $Work 'Guard.sqlite'
$pas = Join-Path $Work 'Guard\uUse.pas'
$want = Fire-Lines $pas
$got = Get-Lint $pas $db @('--enable', $id)
Check 'G4.3 fires on AcquireLock(..); FLocker.Lock; BeginBatch; only (kept result, IFoo, Integer, constructor silent)' (Same (Keys $got $id) $want) "got=$((Keys $got $id) -join ' ') want=$($want -join ' ')"
$got = Get-Lint $pas $db
Check 'G4.3 positive control: rule OFF -> 0' ((Keys $got $id).Count -eq 0) "got=$((Keys $got $id) -join ' ')"
Copy-Item $pas $NoIdx
$got = Get-Lint (Join-Path $NoIdx 'uUse.pas') '' @('--enable', $id)
Check 'G4.3 without an index -> 0' ((Keys $got $id).Count -eq 0) "got=$((Keys $got $id) -join ' ')"
$got = Get-LintAll 'Guard' @('--enable', $AllIds)
$near = Near-On $got @('function-result-ignored', 'ignored-must-use-result', 'discarded-effect-free-result') $want
Check 'G4.3 overlap: function-result-ignored / ignored-must-use-result / discarded-effect-free-result silent on the FIRE lines (lint-all, all ids)' ($near.Count -eq 0) "near=$($near -join ' ')"
Check 'G4.3 overlap run reported the rule itself on the FIRE lines' (Same (Keys $got $id) $want) "got=$((Keys $got $id) -join ' ')"

Write-Host '== G4.4 dfm-component-unused'
$id = 'dfm-component-unused'
$want = @()
foreach ($u in 'uDfm', 'uDm') {
  foreach ($l in [IO.File]::ReadAllLines((Join-Path $Work "DfmUnused\$u.pas"))) {
    if ($l -match '^\s*(\w+)\s*:\s*\w+\s*;\s*\{\s*FIRE\s*\}') { $want += Object-Line (Join-Path $Work "DfmUnused\$u.dfm") $Matches[1] }
  }
}
Check 'G4.4 fixture names five FIRE objects' ($want.Count -eq 5) "want=$($want -join ' ')"
$got = Get-LintAll 'DfmUnused' @('--enable', $id)
Check 'G4.4 fires on qryOld, tmrIdle, alUnused, actDead, qryLonely only (links, events, code refs, FindComponent, cross-form link, used nested action, controls, grid parts, fields silent)' (Same (Keys $got $id) $want) "got=$((Keys $got $id) -join ' ') want=$($want -join ' ')"
$got = Get-LintAll 'DfmUnused'
Check 'G4.4 positive control: rule OFF -> 0' ((Keys $got $id).Count -eq 0) "got=$((Keys $got $id) -join ' ')"
$got = Get-Lint (Join-Path $Work 'DfmUnused\uDfm.pas') (Join-Path $Work 'DfmUnused.sqlite') @('--enable', $id)
Check 'G4.4 is lint-all only: per-file lint reports 0' ((Keys $got $id).Count -eq 0) "got=$((Keys $got $id) -join ' ')"
$got = Get-LintAll 'DfmUnused' @('--enable', $AllIds)
$pasKeys = @()
foreach ($u in 'uDfm', 'uDm') {
  $n = 0
  foreach ($l in [IO.File]::ReadAllLines((Join-Path $Work "DfmUnused\$u.pas"))) { $n++; if ($l -match '\{\s*FIRE\s*\}') { $pasKeys += "$u.pas:$n" } }
}
$near = Near-On $got @('unused-public-symbol', 'unused-private-member', 'unconnected-control', 'form-object-without-field') ($want + $pasKeys)
Check 'G4.4 overlap / step-0: unused-public-symbol, unused-private-member, unconnected-control, form-object-without-field silent on the FIRE objects' ($near.Count -eq 0) "near=$($near -join ' ')"

} finally {
  if (Test-Path $Work) { [IO.Directory]::Delete($Work, $true) }
}
Write-Host ("run_v167_RCG4_rules: {0} checks, {1}" -f $script:Checks, $(if ($script:Failed) { 'FAIL' } else { 'PASS' }))
if ($script:Failed) { exit 1 }
exit 0
