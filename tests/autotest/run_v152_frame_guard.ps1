# Guard for the wave v152 scaffold (lane FRAME, 1.52.0-alpha).
#
# What it pins:
#   1. the catalog counts (`rules --json`): total, fixable, default-on. With every
#      v152 lane unit empty they equal the 1.51.1 numbers (423 / 125 / 341); INT
#      raises the three defaults below when it merges rule lanes.
#   2. every scaffold unit exists and is listed in BOTH drag-lint.dpr and .dproj
#      (a unit in only one of them compiles in one build and not the other).
#   3. (F2) the v152 lanes are registered in the ONE provider mechanism
#      (DRagLint.V151.Dispatch): each TV152<ID>Rules appears in BuildLanes with all
#      five entry points; no second dispatcher exists.
#   4. (F2) CLI.pas: one dispatch line per new verb calling its own unit
#      (check-init, repo, explain, rules disable / enable).
#   5. (F2) the section-5 config keys are read by DRagLint.Lint.Config.
# Positive control (recorded in the v152 ledger, not committed): a probe rule
# declared in a v152 lane Catalog in a scratch build makes check 1 fail with 424.
param(
  [string]$Exe = '',
  [string]$Repo = "",
  [int]$ExpectTotal = 625,   # 1.69 SONAR-4: 617->625 (6 scm + secret-in-config-file + sent-not-handled); 1.69 READ169-ALIAS: 616->617 (interface-object-mixing-across-routines, OFF); 1.69 RC-H-2: 614->616 (setlength-uninitialized-read, thread-writes-global-unlocked, OFF); 1.68 INT: 603->607 (SCAGAPS: source-utf8-without-bom, source-non-ascii, param-name-mismatch, inherited-called-twice); 1.67 INT: 599->603 (DATAMOD-2: 4 project rules, ON by owner ruling); 557->599 = RC-G1 7, RC-G2 5, RC-G3 5, IB-D 1, RC-G4 4, RC-F3 4, RC-G5 3, RC-P 4, RC-F2 3, RC-F1 6 (all OFF until DEFAULTS167); 1.66 INT: 540->557 = RC-E 8 (OFF), R4 8 (5 ON), R5 variant-record-punning (OFF); 1.65 FINISH: 507->540 (engine rules --json);  1.64 INT: +19 (see run_v151_frame_guard.ps1); 1.63 INT3: +3 = G-60 smell rules (Q2RULES2, OFF); 1.62 INT3: +3 = data-clump, speculative-generality (Q2RULES), lookup-source-filtered (LOOKUP-LINT, OFF); 1.61: +1 doc-engine-refresh (doc-drift split, 87045ec4c; ON, fixable); 1.56 INT: +15 = the live catalog of the merged 1.56 lanes (rules --json: builtin 369, external 112);   # 1.54 FLOW +8, SCHEMA +3, EXPR +6, DFM +7; 1.54 SQL: +2 sql-param-mismatch (ON), query-in-loop (OFF);   # 1.53 FR-LINT: +2 schema-maxlen-drift, schema-length-bound (ON);   # INT: +2 unconnected-control, hanging-handler (UNCONN, ON), +1 unit-used-by-no-unit (PROJ2, ON), +2 doc-placeholder (ON) + doc-malformed-summary (OFF) (DOCPOL), +1 extract-constant (XCONST, OFF, fixable; magic-literal family +3 fixable), +1 rule-skipped-budget (BUDGET, ON), +2 ATLA rules (ON), +1 member-could-be-private (ATLB, OFF), +1 index-possibly-out-of-range (IDXRANGE2), +1 review-marker-remeasured (MARK)
  [int]$ExpectFixable = 161,   # 1.68 INT: 160->161 (SCAGAPS: param-name-mismatch fixer); 1.67 INT: 154->160 (RC-F1: 6 fixers); 1.67 INT: 151->154 (RC-F2: 3 fixers); 1.67 INT: 147->151 (RC-F3: 4 fixers); 1.66 INT: 136->147 (AUTOFIX-A/B: 11 fixers); 1.65 FINISH: 132->136;  1.61: +1 doc-engine-refresh; +1 parameter-type-too-wide (PTW)
  [int]$ExpectOn = 486   # 1.69 SONAR-4: 478->486 (all 8 ON); 1.68 DEFAULTS168: 476->474 (+2 ON sql-select-star, processmessages-in-handler; -4 OFF boolean-flag-parameter, data-clump, default-parameter, method-order); 1.67 DECIDE 3b411942e: public-writable-field OFF (474->473); 1.67 INT: 470->474 (DATAMOD-2: 4 rules ON); DEFAULTS167: 418->470 (+52 ON by default: the owner-approved list, tests\autotest ids in the INT lane on-list); 1.66 INT: 413->418 (R4 ON: di-per-thread-in-task, unused-label, rsa-key-too-short, fixed-cipher-iv, cookie-without-secure); 1.65 FINISH: 396->413;  1.64 INT: +10 ON (see run_v151_frame_guard.ps1); 1.61: +1 doc-engine-refresh ON; 1.56 INT: +10 ON (the other 5 new ids ship OFF).   # 1.54 FLOW +3 ON (5 OFF), SCHEMA +2 ON (1 OFF), EXPR +6 ON, DFM +4 ON (3 OFF); 1.54 SQL: +1 sql-param-mismatch ON.   # 1.53 FR-LINT: +2 schema rules ON (owner Q23 D).   # 1.52.2: +1 param-name-prefix ON (owner Q7). 1.52: +1 index-possibly-out-of-range ON again (IDXRANGE3: FPM2 FP classes fixed, 0 FP / 12); +1 parameter-type-too-wide ON (PTW); +2 UNCONN ON; +1 unit-used-by-no-unit ON; +1 doc-placeholder ON; +1 rule-skipped-budget ON; +2 ATLA ON; index-possibly-out-of-range OFF (FP gate), review-marker-remeasured ON; +4 DEFAULTS (3 lint + datamodule-form-global)
)
# 1.69 TEST169 W2-4: engine = -Exe, else $env:DRAGLINT_EXE, else THIS tree's third_party\dll-win64; an engine-less worktree is refused.
if (-not $Exe) { $Exe = $env:DRAGLINT_EXE }
if (-not $Exe) { $Exe = Join-Path $PSScriptRoot '..\..\third_party\dll-win64\drag-lint.exe' }
if (-not [IO.Path]::IsPathRooted($Exe) -and -not (Test-Path -LiteralPath $Exe)) { $Exe = Join-Path $PSScriptRoot "..\..\$Exe" }
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FAIL  engine not found: $Exe -- build it or pass -Exe <path\drag-lint.exe> / set DRAGLINT_EXE" -ForegroundColor Red; exit 2 }
$ErrorActionPreference = "Stop"
$repo = if ($Repo -ne "") { (Resolve-Path $Repo).Path } else { (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path }
Set-Location $repo
[Environment]::CurrentDirectory = $repo
$exe = (Resolve-Path $Exe).Path
$fail = 0
function Assert($name, $cond) {
  if ($cond) { Write-Host "PASS  $name" } else { Write-Host "FAIL  $name" -ForegroundColor Red; $script:fail++ }
}
function Src($rel) { [IO.File]::ReadAllText((Join-Path $repo $rel)) }

# 1. counts
$raw = & { $ErrorActionPreference = 'Continue'; & $exe rules --json --rules-dir rules 2>$null }
$json = ($raw -join "`n") | ConvertFrom-Json | ForEach-Object { $_ }
$total = [int]$json.summary.total
$fixable = @($json.rules | Where-Object { $_.fixable }).Count
$on = @($json.rules | Where-Object { $_.default_enabled }).Count
Assert "rules total = $ExpectTotal (got $total)" ($total -eq $ExpectTotal)
Assert "rules fixable = $ExpectFixable (got $fixable)" ($fixable -eq $ExpectFixable)
Assert "rules default-on = $ExpectOn (got $on)" ($on -eq $ExpectOn)
$dups = @($json.rules | Group-Object id | Where-Object { $_.Count -gt 1 })
Assert "no duplicate rule id in the catalog" ($dups.Count -eq 0)

# 2. units in dpr and dproj
$lanes = 'UNCONN','DOCPOL','XCONST','PTW','PROJ2','APP2','ATLA','ATLB','RTTI5','FPS','DEFAULTS'
$units = @()
foreach ($l in $lanes) {
  $units += "lint\v152\DRagLint.V152.$l.pas"
  if ($l -notin 'DEFAULTS','FPS','PTW') { $units += "lint\v152\DRagLint.V152.$l.Support.pas" }   # 1.52.1 d227feb3a deleted the empty DEFAULTS/FPS Support
  if ($l -in 'XCONST','PTW') { $units += "lint\fixers\DRagLint.Fix.V152.$l.pas" }   # 1.52.1 d227feb3a deleted the 9 empty Fix.V152.<lane> scaffolds
}
foreach ($s in '','.Types','.Render','.Roots','.Events','.Intra','.Fields','.Receiver','.Handlers') { $units += "query\DRagLint.Query.HappensBefore$s.pas" }
foreach ($s in 'Schema','FbImport','TextBackup','SchemaSeed','FbTypes','CsvMemTable','ParamArray','OrmGen','DataServiceGen') { $units += "sql\DRagLint.FieldRepo.$s.pas" }
$cliUnits = 'CheckInit','Repo','Explain','RuleScope'
$dpr = Src 'src\cli\drag-lint.dpr'
$dproj = Src 'src\cli\drag-lint.dproj'
$missing = @()
foreach ($u in $units) {
  $rel = '..\' + $u
  if (-not (Test-Path (Join-Path $repo ('src\' + $u)))) { $missing += "file:$u" }
  if (-not $dpr.Contains("'$rel'")) { $missing += "dpr:$u" }
  if (-not $dproj.Contains("Include=""$rel""")) { $missing += "dproj:$u" }
}
foreach ($c in $cliUnits) {
  $f = "DRagLint.CLI.$c.pas"
  if (-not (Test-Path (Join-Path $repo "src\cli\$f"))) { $missing += "file:$f" }
  if (-not $dpr.Contains("'$f'")) { $missing += "dpr:$f" }
  if (-not $dproj.Contains("Include=""$f""")) { $missing += "dproj:$f" }
}
Assert "all $($units.Count + $cliUnits.Count) v152 scaffold units exist and are in dpr + dproj ($($missing -join ', '))" ($missing.Count -eq 0)

# 3. (F2) one provider mechanism: the v152 lanes sit in V151.Dispatch's BuildLanes
$disp = Src 'src\lint\v151\DRagLint.V151.Dispatch.pas'
$notWired = @()
foreach ($l in $lanes) {
  $c = "TV152${l}Rules"
  $row = "Lane('$l',"
  $hooks = "$c.Catalog, $c.CheckFile, $c.CheckDfm, $c.CheckRawBytes, $c.CheckProject)"
  if (-not ($disp.Contains($row) -and $disp.Contains($hooks) -and $disp -match "DRagLint\.V152\.$l\b")) { $notWired += $l }
}
Assert "every v152 lane is a BuildLanes row of V151.Dispatch with its five hooks ($($notWired -join ', '))" ($notWired.Count -eq 0)
$provCalls = @(Get-ChildItem (Join-Path $repo 'src') -Recurse -Filter *.pas | Where-Object { [IO.File]::ReadAllText($_.FullName) -match 'RegisterProviderRules\(' -and $_.Name -ne 'DRagLint.Lint.RuleCatalog.pas' })
Assert "RegisterProviderRules is called from ONE unit, V151.Dispatch (got: $(($provCalls | ForEach-Object Name) -join ', '))" (($provCalls.Count -eq 1) -and ($provCalls[0].Name -eq 'DRagLint.V151.Dispatch.pas'))

# 4. (F2) CLI.pas: one dispatch line per new verb, each calling its own unit
$cli = Src 'src\cli\DRagLint.CLI.pas'
$verbs = [ordered]@{
  "Args.Command = 'check-init'" = 'RunCheckInit('
  "Args.Command = 'repo'"       = 'RunRepoVerb('
  "Args.Command = 'explain'"    = 'RunExplain('
  "(Args.Command = 'rules') and MatchText(Args.SubCommand, ['disable', 'enable'])" = 'RunRuleScope('
}
foreach ($k in $verbs.Keys) {
  $hits = @($cli -split "`r?`n" | Where-Object { $_.Contains($k) -and $_.Contains($verbs[$k]) })
  Assert "CLI dispatch: $k -> $($verbs[$k]) on exactly one line (got $($hits.Count))" ($hits.Count -eq 1)
}
$ruleScopeIdx = $cli.IndexOf('RunRuleScope(LowerCase(Args.SubCommand)')
$doRulesIdx = $cli.IndexOf("Args.Command = 'rules'             then Result:= DoRules")
Assert "rules disable/enable is dispatched BEFORE the plain rules verb" (($ruleScopeIdx -gt 0) -and ($doRulesIdx -gt $ruleScopeIdx))
foreach ($flag in '--at','--explain','--max-routines','--repo','--replace','--reason') {
  Assert "ParseArgs knows $flag" ($cli.Contains("A = '$flag'"))
}
Assert "ParseArgs: --scope under `rules` goes to RuleScope" ($cli.Contains("(A = '--scope') and (Result.Command = 'rules')"))

# 5. (F2) section-5 config keys are read by Lint.Config
$cfg = Src 'src\lint\DRagLint.Lint.Config.pas'
foreach ($key in 'rule_overrides','exclude_units','form_object_without_field','exempt_classes','use_default_list','rule_time_budget_ms') {
  Assert "Lint.Config reads ""$key""" ($cfg.Contains("'$key'"))
}
Assert "DEFAULT_RULE_TIME_BUDGET_MS = 2000 (PLAN D9)" ($cfg -match 'DEFAULT_RULE_TIME_BUDGET_MS\s*=\s*2000;')

if ($fail -gt 0) { Write-Host "run_v152_frame_guard: $fail FAILED" -ForegroundColor Red; exit 1 }
Write-Host "run_v152_frame_guard: all passed"
exit 0
