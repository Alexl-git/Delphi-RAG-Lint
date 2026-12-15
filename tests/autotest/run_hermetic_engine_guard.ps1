<#
  run_hermetic_engine_guard.ps1 -- 152 HG1 static meta-guard (no engine is run).
  A guard that asserts or relies on an ABSENT manifest ("no drag-lint.json", a --db-less run,
  config discovery) is only meaningful when the engine it drives has no drag-lint.json beside it.
  A machine manifest outranks a fixture, so such a guard must call Get-HermeticEngine
  (tests\autotest\lib\HermeticEngine.ps1) on its -Exe, or it passes or turns vacuous for the wrong reason.

  RULE. Every tests\**\run_*.ps1 that (a) takes an -Exe parameter, (b) says "no|without|absent
  ... drag-lint.json|manifest" in its text and (c) does not call Get-HermeticEngine is FLAGGED.
  A flagged guard fails the run unless it is in $Reported below: guards the 152 HG1 lane reviewed (HG3 converted 27; the 2 layout-v2 guards are reviewed in) that
  build their OWN manifest-less engine copy or otherwise need no conversion, closed by evidence (the
  151 and 152 INT batteries run every guard with a drag-lint.json beside the exe). The list is a
  ratchet: a NEW flagged guard fails until it calls Get-HermeticEngine or is reviewed in.
  POSITIVE CONTROL: a fixture guard with the phrase and without the call must be flagged; one with the call must not.
  Usage: pwsh -File run_hermetic_engine_guard.ps1   (any cwd)
#>
[CmdletBinding()]
param([string]$TestsRoot = '')
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $TestsRoot) { $TestsRoot = (Join-Path $PSScriptRoot '..') }
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  Write-Host ("  [{0}] {1} {2}" -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $n, $d) -ForegroundColor $(if ($ok) { 'Green' } else { 'Red' })
  if (-not $ok) { $script:Failed = $true }
}
$Reported = @(
  # 152 HG3: empty -- all 29 guards HG1 pinned here now call Get-HermeticEngine. A guard that truly cannot
  # convert is listed here with a one-line reason: 'run_x.ps1'  # reason
  # 152 INT: the two layout-v2 guards copy exe + dlls + rules into their own WorkDir engine and write their
  # own manifests (already hermetic); converting them moved their "real drag-lint.json beside the exe
  # untouched" watch onto the hermetic copy, so HG3's conversion of these two was reverted.
  'run_heavy_initialization.ps1'  # v151 INT: names drag-lint.json only to explain why its control passes --library-db none -- it no longer depends on the manifest
  'run_no_manifest_warning.ps1'               # 1.52.2: tests the absent-manifest warning itself, on its own bare engine copy
  'run_installed_layout_v2_guard.ps1'         # own manifest-less engine copy; watches the real exe dir
  'run_installed_layout_v2_phase2_guard.ps1'  # own manifest-less engine copies; watches the real exe dir
  # 152 DDFIX review: the phrase names something other than the engine's manifest, or the guard builds its own engine copies.
  'run_v152_BK-GATE.ps1'       # 'no manifest/DB knows' is about PROJECT membership, not the exe-side drag-lint.json
  'run_v152_BK-TAILS-LSP.ps1'  # runs from its scratch dir so no CWD .drag-lint.json is walked; never reads the exe-side manifest
  'run_v152_BK-TOOLING2B.ps1'  # New-Engine copies exe + rules and writes each copy's OWN drag-lint.json (already hermetic)
  'run_ref_type_rules.ps1'     # v162 INT3: TESTINFRA3 -RequireConfig FAILS loudly when the engine folder has no drag-lint.json; the phrase is the failure message, the guard needs the real manifest by design
  # 1.66 COLLECTOR review: three match only the repo verbs' --no-manifest FLAG (the run manifest a repo rewrite
  # writes), not the exe-side drag-lint.json; two already run their own bare engine copy.
  'run_docs_sync_guard.ps1'                    # '--no-manifest' in the gen-orm-tests flag table (run manifest flag)
  'run_v166_ORMN.ps1'                          # '--no-manifest' passed to repo gen-orm / update-orm (run manifest flag)
  'run_v166_ORMT2_B.ps1'                       # M8 tests the repo --no-manifest run-manifest flag, not the engine manifest
  'run_flag_verb_map.ps1'                      # names '--no-manifest' in its no-TArgs-field flag list; source scan + `--help` only (help text reads no config)
  'run_v166_GH31.ps1'                          # copies exe + dlls into WorkDir\engine (no drag-lint.json) and runs that bare copy
  'run_v166_TAILS_reconcile_stale_reason.ps1'  # copies exe + dlls + rules into $w\eng (no drag-lint.json); only its --config manifest adds globs
  # 1.67 FIXWAVE review: six guards flagged by the phrase; each reviewed, none needs Get-HermeticEngine.
  'run_cond_select_guard.ps1'      # builds its OWN planted engine folder WITHOUT the source manifest (check I1 asserts that)
  'run_cond_select.ps1'            # ManifestGuard.ps1 refuses a manifest that names real DBs; the phrase is the refusal advice
  'run_v152_FIXLIB.ps1'            # check (d) 'no --library-db' is about the flag; it reads the manifest platform library BY DESIGN
  'run_v167_ORM167_O2_lint.ps1'    # '--no-manifest' passed to repo gen-orm / gen-dataservice (run manifest flag)
  'run_v167_RG_D.ps1'              # 'no-such-manifest.json' is a nonexistent --config fixture name, not the exe-side manifest
  'run_v167_TAILS167_LINT.ps1'     # 'no manifest section' = the DB copy has no section; every call passes an explicit --db copy
  'run_lint_disable_prunes_guard.ps1'     # 1.68.3 TAILS review: the phrase is a comment saying the ratio no longer depends on the exe-side drag-lint.json (TAILS168 #1)
  'run_reconcile_project_or_library.ps1'  # 1.68.3 TAILS review: 'no-include manifest' is its own --config fixture; every call passes --config and an explicit project (_manifest_common.ps1 prologue)
  'run_lintall_json_stdout_clean.ps1'  # 1.67 COLLECTOR: 'hermetic, no manifest' describes its --library-db none flag (L2-TESTFIX T-07); it reads no exe-side manifest
)

$phrase = '(?i)\b(no|without|absent)\b[^\r\n]{0,30}(drag-lint\.json|manifest)'
function Get-FlaggedGuards([string]$Root) {
  $self = 'run_hermetic_engine_guard.ps1'
  foreach ($f in Get-ChildItem -LiteralPath $Root -Recurse -File -Filter 'run_*.ps1') {
    if ($f.Name -eq $self) { continue }
    $t = [IO.File]::ReadAllText($f.FullName)
    if ($t -notmatch '\[string\]\s*\$Exe\b') { continue }
    if ($t -notmatch $phrase) { continue }
    if ($t -match 'Get-HermeticEngine') { continue }
    $f.Name
  }
}
$flagged = @(Get-FlaggedGuards $TestsRoot)
$new = @($flagged | Where-Object { $Reported -notcontains $_ })
Check 'H1 no unreviewed guard relies on an absent manifest without Get-HermeticEngine' ($new.Count -eq 0) ("flagged-new=[{0}]" -f ($new -join ','))
# 1.69 TEST-CONV4: a reported guard whose .ps1 was retired (DLTester twin took over) cannot be flagged any more; only live files must stay flagged
$stale = @($Reported | Where-Object { ($flagged -notcontains $_) -and (Test-Path -LiteralPath (Join-Path $TestsRoot $_)) })
Check 'H2 every reported guard is still flagged (list stays honest)' ($stale.Count -eq 0) ("no-longer-flagged=[{0}]" -f ($stale -join ','))

# ---- positive control on a fixture tree ------------------------------------------------
$fx = Join-Path ([IO.Path]::GetTempPath()) ("hermetic_guard_fx_$PID")
[void][IO.Directory]::CreateDirectory($fx)
try {
  [IO.File]::WriteAllText("$fx\run_bad.ps1", "param([string]`$Exe = 'x')`r`n# Default -Exe has no drag-lint.json beside it.`r`n")
  [IO.File]::WriteAllText("$fx\run_good.ps1", "param([string]`$Exe = 'x')`r`n# no drag-lint.json`r`n`$Exe = Get-HermeticEngine `$Exe`r`n")
  [IO.File]::WriteAllText("$fx\run_unrelated.ps1", "param([string]`$Exe = 'x')`r`n# plain`r`n")
  $fxFlag = @(Get-FlaggedGuards $fx)
  Check 'P1 POSITIVE CONTROL fixture without the call is flagged' ($fxFlag -contains 'run_bad.ps1')
  Check 'P2 CONTROL fixture with the call / without the phrase is not flagged' (($fxFlag -notcontains 'run_good.ps1') -and ($fxFlag -notcontains 'run_unrelated.ps1'))
} finally { [IO.Directory]::Delete($fx, $true) }

# the five HG1 guards must call it
foreach ($n in 'run_cli_followups_guard','run_explicit_db_strict','run_index_project_nodb_sibling_guard','run_reconcile_backup_name','run_target_compiler_d5') {
  $p = Join-Path $PSScriptRoot "$n.ps1"
  if (-not (Test-Path -LiteralPath $p)) { continue }   # 1.69 TEST-CONV4: retired to a DLTester twin
  Check "C1 $n calls Get-HermeticEngine" ([IO.File]::ReadAllText($p) -match 'Get-HermeticEngine')
}
Write-Host ("run_hermetic_engine_guard: {0}" -f $(if ($script:Failed) { 'FAIL' } else { 'PASS' }))
exit $(if ($script:Failed) { 1 } else { 0 })
