# Guard for the wave v151 registration scaffold (lane FRAME, 1.51.0-alpha).
#
# What it pins:
#   1. the catalog counts (`rules --json`): total, fixable, default-on. With every
#      v151 lane unit empty they equal the 1.50 numbers (317 / 110 / 263); INT
#      raises the three defaults below when it merges rule lanes.
#   2. every scaffold unit exists and is listed in BOTH drag-lint.dpr and .dproj
#      (a unit in only one of them compiles in one build and not the other).
#   3. the hooks are in place: the provider rows at the end of BuiltinRegistry, the
#      OFF list as ONE function, and the TV151Dispatch calls in DoLint, the
#      DoLintAll per-file loop and the DoLintAll project-wide section.
# Positive control (recorded in the v151 ledger, not committed): a probe rule
# declared in a lane Catalog in a scratch build makes check 1 fail with 318.
param(
  [string]$Exe = '',
  [int]$ExpectTotal = 625,   # 1.69 SONAR-4: 617->625 (6 scm + secret-in-config-file + sent-not-handled); 1.69 READ169-ALIAS: 616->617 (interface-object-mixing-across-routines, OFF); 1.69 RC-H-2: 614->616 (setlength-uninitialized-read, thread-writes-global-unlocked, OFF); 1.68 INT: 603->607 (SCAGAPS: source-utf8-without-bom, source-non-ascii, param-name-mismatch, inherited-called-twice); 1.67 INT: 599->603 (DATAMOD-2: 4 project rules, ON by owner ruling); 557->599 = RC-G1 7, RC-G2 5, RC-G3 5, IB-D 1, RC-G4 4, RC-F3 4, RC-G5 3, RC-P 4, RC-F2 3, RC-F1 6 (all OFF until DEFAULTS167); 1.66 INT: 540->557 = RC-E 8 (OFF), R4 8 (5 ON), R5 variant-record-punning (OFF); 1.65 FINISH: 507->540 (engine rules --json);  1.64 INT: +19 = DI 7, REPO.Lookup 2, NOUI 1, REPO.Dfm 6, EnumCand 1 (used-as-enum), Sonar 2 (sql-injection-format, weak-tls-version); 1.63 INT3: +3 = G-60 smell rules (Q2RULES2, OFF); 1.62 INT3: +3 = data-clump, speculative-generality (Q2RULES), lookup-source-filtered (LOOKUP-LINT, OFF); 1.61: +1 doc-engine-refresh (doc-drift split, 87045ec4c; ON, fixable); 1.56 INT: +15 = the live catalog of the merged 1.56 lanes (rules --json: builtin 369, external 112);   # 1.54 FLOW +8, SCHEMA +3, EXPR +6, DFM +7; 1.54 SQL: +2 sql-param-mismatch (ON), query-in-loop (OFF);   # 1.53 FR-LINT: +2 schema-maxlen-drift, schema-length-bound (ON);   # 1.52 (was 423 at 1.51.0)
  [int]$ExpectFixable = 161,   # 1.68 INT: 160->161 (SCAGAPS: param-name-mismatch fixer); 1.67 INT: 154->160 (RC-F1: 6 fixers); 1.67 INT: 151->154 (RC-F2: 3 fixers); 1.67 INT: 147->151 (RC-F3: 4 fixers); 1.66 INT: 136->147 (AUTOFIX-A/B: 11 fixers); 1.65 FINISH: 132->136;  1.61: +1 doc-engine-refresh; live at 1.52 BATTERY152 (125 at 1.51.0-alpha; +6 = fixable-ids.txt)
  [int]$ExpectOn = 486   # 1.69 SONAR-4: 478->486 (all 8 ON); 1.68 DEFAULTS168: 476->474 (+2 ON sql-select-star, processmessages-in-handler; -4 OFF boolean-flag-parameter, data-clump, default-parameter, method-order); 1.67 DECIDE 3b411942e: public-writable-field OFF (474->473); 1.67 INT: 470->474 (DATAMOD-2: 4 rules ON); DEFAULTS167: 418->470 (+52 ON by default: the owner-approved list, tests\autotest ids in the INT lane on-list); 1.66 INT: 413->418 (R4 ON: di-per-thread-in-task, unused-label, rsa-key-too-short, fixed-cipher-iv, cookie-without-secure); 1.65 FINISH: 396->413;  1.64 INT: +10 ON = di-duplicate-registration, di-impl-not-implementing, di-registration-error-swallowed, di-registration-unreachable, di-resolve-in-loop, di-resolve-unregistered, form-no-ui-path, repo-size-drift, sql-injection-format, weak-tls-version (the other 9 ship OFF); 1.61: +1 doc-engine-refresh ON; 1.56 INT: +10 ON (the other 5 new ids ship OFF).   # 1.54 FLOW +3 ON (5 OFF), SCHEMA +2 ON (1 OFF), EXPR +6 ON, DFM +4 ON (3 OFF); 1.54 SQL: +1 sql-param-mismatch ON.   # 1.53 FR-LINT: +2 schema rules ON (owner Q23 D).     # 1.52.2: +1 param-name-prefix ON (owner Q7); 1.52 was 355 (341 at 1.51.0)
)
# 1.69 TEST169 W2-4: engine = -Exe, else $env:DRAGLINT_EXE, else THIS tree's third_party\dll-win64; an engine-less worktree is refused.
if (-not $Exe) { $Exe = $env:DRAGLINT_EXE }
if (-not $Exe) { $Exe = Join-Path $PSScriptRoot '..\..\third_party\dll-win64\drag-lint.exe' }
if (-not [IO.Path]::IsPathRooted($Exe) -and -not (Test-Path -LiteralPath $Exe)) { $Exe = Join-Path $PSScriptRoot "..\..\$Exe" }
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FAIL  engine not found: $Exe -- build it or pass -Exe <path\drag-lint.exe> / set DRAGLINT_EXE" -ForegroundColor Red; exit 2 }
$ErrorActionPreference = "Stop"
$repo = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
Set-Location $repo
[Environment]::CurrentDirectory = $repo
$exe = (Resolve-Path $Exe).Path
$fail = 0
function Assert($name, $cond) {
  if ($cond) { Write-Host "PASS  $name" } else { Write-Host "FAIL  $name" -ForegroundColor Red; $script:fail++ }
}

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
$lanes = 'APP','CMP','DFMA','DFMB','DS','EXC','MEM','OO','RTLCOLL','RTLSTR','STY','THRA','THRB','TXT','TYP'
$units = @('lint\v151\DRagLint.V151.Api.pas', 'lint\v151\DRagLint.V151.Dispatch.pas', 'lint\fixers\DRagLint.Fix.V151.Legacy.pas')
foreach ($l in $lanes) {
  $units += "lint\v151\DRagLint.V151.$l.pas"
  if ($l -ne 'RTLSTR') { $units += "lint\v151\DRagLint.V151.$l.Support.pas" }   # 1.52.1 d227feb3a deleted the empty RTLSTR.Support
  if ($l -eq 'TYP') { $units += "lint\fixers\DRagLint.Fix.V151.$l.pas" }   # 1.52.1 d227feb3a deleted the 14 empty Fix.V151.<lane> scaffolds
}
$dpr = [IO.File]::ReadAllText((Join-Path $repo 'src\cli\drag-lint.dpr'))
$dproj = [IO.File]::ReadAllText((Join-Path $repo 'src\cli\drag-lint.dproj'))
$missing = @()
foreach ($u in $units) {
  $rel = '..\' + $u
  if (-not (Test-Path (Join-Path $repo ('src\' + $u)))) { $missing += "file:$u" }
  if (-not $dpr.Contains("'$rel'")) { $missing += "dpr:$u" }
  if (-not $dproj.Contains("Include=""$rel""")) { $missing += "dproj:$u" }
}
Assert "all $($units.Count) scaffold units exist and are in dpr + dproj ($($missing -join ', '))" ($missing.Count -eq 0)

# 3. hooks
$cat = [IO.File]::ReadAllText((Join-Path $repo 'src\lint\DRagLint.Lint.RuleCatalog.pas'))
Assert "BuiltinRegistry appends the provider rows" ($cat.Contains('L.AddRange(GProviderRows);'))
Assert "OFF list is one function over core + provider rows" ($cat -match 'function BUILTIN_RULES_OFF_BY_DEFAULT: TArray<string>;' -and $cat.Contains('BUILTIN_RULES_OFF_BY_DEFAULT_CORE + GProviderOff'))
$cli = [IO.File]::ReadAllText((Join-Path $repo 'src\cli\DRagLint.CLI.pas'))
Assert "CLI calls TV151Dispatch.CheckFile twice (lint, lint-all loop)" (([regex]::Matches($cli, 'TV151Dispatch\.CheckFile\(')).Count -eq 2)
Assert "CLI calls TV151Dispatch.CheckProject once (lint-all)" (([regex]::Matches($cli, 'TV151Dispatch\.CheckProject\(')).Count -eq 1)
# Each CheckFile/CheckProject call must sit under a gate within the 16 lines above it (1.52.2 PROJ2 added PCtx.LibraryRoots) (1.52 BK-XPROJ
# put a begin..end with the sibling resolver between `if V151Wanted then` and CheckProject):
# `if TV151Dispatch.Wants(..)` (one --rule id) or `if V151Wanted` (lint-all since
# v1511 CLI B16, where --rule may be a list), and V151Wanted must itself be derived
# from the dispatch's own id list. Counting Wants( alone misread the B16 form.
$cliLines = $cli -split "`r?`n"
$ungated = @()
for ($i = 0; $i -lt $cliLines.Count; $i++) {
  if ($cliLines[$i] -match 'TV151Dispatch\.Check(File|Project)\(') {
    $above = ($cliLines[[Math]::Max(0, $i - 16)..($i - 1)] -join "`n")
    if ($above -notmatch '\bif\s+(TV151Dispatch\.Wants\(|V151Wanted\b)') { $ungated += ($i + 1) }
  }
}
$wantedDerived = ($cli -match 'V151Ids:\s*TArray<string>:=\s*TV151Dispatch\.RuleIds;') -and
                 ($cli -match 'V151Wanted:\s*Boolean:=\s*\(Length\(V151Ids\) > 0\) and LintRuleWants\(Nr, V151Ids\);')
Assert "every v151 call is gated by TV151Dispatch.Wants or V151Wanted (ungated lines: $($ungated -join ', '))" ($ungated.Count -eq 0)
Assert "V151Wanted is derived from TV151Dispatch.RuleIds" $wantedDerived

if ($fail -gt 0) { Write-Host "run_v151_frame_guard: $fail FAILED" -ForegroundColor Red; exit 1 }
Write-Host "run_v151_frame_guard: all passed"
exit 0
