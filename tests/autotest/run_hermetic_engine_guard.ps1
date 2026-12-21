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
  # (2.2 PSF22C: run_heavy_initialization.ps1 retired into DLT.T5bs1.HeavyInitialization; its entry is gone.)
  # 152 DDFIX review: the phrase names something other than the engine's manifest, or the guard builds its own engine copies.
  # 1.66 COLLECTOR review: three match only the repo verbs' --no-manifest FLAG (the run manifest a repo rewrite
  # writes), not the exe-side drag-lint.json; two already run their own bare engine copy.
  'run_docs_sync_guard.ps1'                    # '--no-manifest' in the gen-orm-tests flag table (run manifest flag)
  'DLTester DLT.T4gs3.RunFlagVerbMap'                      # names '--no-manifest' in its no-TArgs-field flag list; source scan + `--help` only (help text reads no config)
  # 1.67 FIXWAVE review: six guards flagged by the phrase; each reviewed, none needs Get-HermeticEngine.
  # (2.3 STALENAMES: run_v166_ORMT2_B, run_v152_FIXLIB and run_v167_TAILS167_LINT were retired into DLTester twins; their entries are gone.)
  'run_cond_select_guard.ps1'      # builds its OWN planted engine folder WITHOUT the source manifest (check I1 asserts that)
  'run_cond_select.ps1'            # ManifestGuard.ps1 refuses a manifest that names real DBs; the phrase is the refusal advice
  'DLTester DLT.T170a.LintDisablePrunes'     # 1.68.3 TAILS review: the phrase is a comment saying the ratio no longer depends on the exe-side drag-lint.json (TAILS168 #1)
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

# ---- 2.3 STALENAMES: every runner NAME a list or guard cites must exist ------------------
# A retired runner's name left in a list reads as live and hides that the check moved. Scope: the quoted
# 'run_*.ps1' entries of $Reported above, and the first column of every tests\dltester\areas\*\skipped.lst
# (a skipped.lst row means "this runner still exists and was left PowerShell"; check-catalog-sync.ps1 -Fix drops stale rows).
function Get-MissingRunnerNames([string[]]$Names, [string]$Root) {
  $have = @{}
  foreach ($f in Get-ChildItem -LiteralPath $Root -Recurse -File -Filter '*.ps1') { $have[$f.Name] = $true }
  foreach ($n in $Names) {
    $leaf = $n.Trim()
    if ($leaf -notmatch '^run_[A-Za-z0-9_\-]+(\.ps1)?$') { continue }   # 'DLTester DLT.x' entries and prose rows name no .ps1
    if ($leaf -notmatch '\.ps1$') { $leaf += '.ps1' }
    if (-not $have.ContainsKey($leaf)) { $leaf }
  }
}
$missReported = @(Get-MissingRunnerNames $Reported $TestsRoot)
Check 'N1 every runner named in the Reported list exists' ($missReported.Count -eq 0) ("missing=[{0}]" -f ($missReported -join ','))
$skipNames = New-Object System.Collections.Generic.List[string]
foreach ($sf in Get-ChildItem -LiteralPath (Join-Path $TestsRoot 'dltester\areas') -Recurse -File -Filter 'skipped.lst') {
  foreach ($ln in [IO.File]::ReadAllLines($sf.FullName)) {
    if ($ln -match '^\s*(#|$|\()') { continue }
    $skipNames.Add((($ln -split "`t")[0]))
  }
}
$missSkipped = @(Get-MissingRunnerNames $skipNames.ToArray() $TestsRoot)
Check 'N2 every runner named in a skipped.lst exists' ($missSkipped.Count -eq 0) ("missing=[{0}]" -f ($missSkipped -join ','))
$fxN = Join-Path ([IO.Path]::GetTempPath()) ("hermetic_names_fx_$PID")
[void][IO.Directory]::CreateDirectory($fxN)
try {
  [IO.File]::WriteAllText("$fxN\run_present.ps1", "# x`r`n")
  $planted = @(Get-MissingRunnerNames @('run_present', 'run_planted_missing.ps1', 'DLTester DLT.X.Y') $fxN)
  Check 'N3 POSITIVE CONTROL a planted missing runner name is reported, a present one and a DLTester entry are not' (($planted.Count -eq 1) -and ($planted[0] -eq 'run_planted_missing.ps1'))
} finally { [IO.Directory]::Delete($fxN, $true) }
# ---- 2.3 CATROWS23: fixture COMMENT text must not cite a runner that no longer exists ------------------
# tests\fixtures\** comments read "Fixture of tests\autotest\run_x.ps1"; after a runner is retired the comment must
# say "retired runner run_x" (or name the DLTester twin). A bare name reads as live. Same token rule as
# tests\tools\check-catalog-sync.ps1 (which -Fix rewrites them): run_* token, not preceded by 'retired runner '.
function Get-StaleFixtureRunnerNames([string]$FixRoot, [string]$Root) {
  $live = @{}
  foreach ($f in Get-ChildItem -LiteralPath $Root -Recurse -File -Filter 'run_*' | Where-Object { $_.Extension -in '.ps1', '.bat', '.cmd' }) { $live[$f.BaseName] = $true }
  $tok = [regex]'(?<!retired runner )\b(run_[A-Za-z0-9_]+(?:-[A-Za-z0-9]+)*)(?:\.ps1|\.bat|\.cmd)?'
  foreach ($ff in Get-ChildItem -LiteralPath $FixRoot -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -in '.pas', '.dpr', '.inc', '.sql' }) {
    foreach ($ln in [IO.File]::ReadAllLines($ff.FullName)) {
      if ($ln -notmatch '(\{|//|\(\*|^\s*--)') { continue }   # comment lines only
      foreach ($m in $tok.Matches($ln)) {
        $n = $m.Groups[1].Value
        if (-not ($live.ContainsKey($n) -or $live.ContainsKey(($n -replace '-.*$', '')))) { '{0}:{1}' -f $ff.Name, $n }
      }
    }
  }
}
$staleFx = @(Get-StaleFixtureRunnerNames (Join-Path $TestsRoot 'fixtures') $TestsRoot)
Check 'N4 no fixture comment names a retired runner as if it were live' ($staleFx.Count -eq 0) ("stale={0} [{1}]" -f $staleFx.Count, (($staleFx | Select-Object -First 8) -join ','))
$fxC = Join-Path ([IO.Path]::GetTempPath()) ("hermetic_fixnames_fx_$PID")
[void][IO.Directory]::CreateDirectory("$fxC\fixtures\a")
try {
  [IO.File]::WriteAllText("$fxC\run_alive.ps1", "# x`r`n")
  [IO.File]::WriteAllText("$fxC\fixtures\a\u1.pas", "{ Fixture of run_alive.ps1 }`r`n{ Fixture of retired runner run_gone_ok }`r`n{ Fixture of tests\autotest\run_planted_gone.ps1 }`r`n")
  $pl = @(Get-StaleFixtureRunnerNames "$fxC\fixtures" $fxC)
  Check 'N5 POSITIVE CONTROL a planted bare dead runner name in a fixture comment is reported; a live one and a "retired runner" one are not' (($pl.Count -eq 1) -and ($pl[0] -eq 'u1.pas:run_planted_gone'))
} finally { [IO.Directory]::Delete($fxC, $true) }
# the HG1 guards that are still PowerShell must call it (1.69 TEST-CONV3 retired DLTester DLT.T4e4.ReconcileBackupName:
# its DLTester twin DLT.T4e4.ReconcileBackupName runs on the hermetic DLTester engine)
foreach ($n in 'run_explicit_db_strict','run_index_project_nodb_sibling_guard','run_target_compiler_d5') {
  $p = Join-Path $PSScriptRoot "$n.ps1"
  if (-not (Test-Path -LiteralPath $p)) { continue }   # 1.69 TEST-CONV4: retired to a DLTester twin
  Check "C1 $n calls Get-HermeticEngine" ([IO.File]::ReadAllText($p) -match 'Get-HermeticEngine')
}
Write-Host ("run_hermetic_engine_guard: {0}" -f $(if ($script:Failed) { 'FAIL' } else { 'PASS' }))
exit $(if ($script:Failed) { 1 } else { 0 })
