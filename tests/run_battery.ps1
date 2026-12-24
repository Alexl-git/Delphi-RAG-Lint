<#
  run_battery.ps1 -- THE battery. Runs EVERY runner under tests\, not a subset.

  Why this exists
  ---------------
  "Full battery" was folklore for the whole of Auto-Document Phase 3: six tasks
  in a row reported green against tests\autodoc + tests\autotest only, while
  tests\ held substantially more. The rest had never been run by any task in the
  phase, and one of them (autofix\run_missing_doc_fix.ps1) had been red since
  Task 3 changed the emitter. An unstated definition silently became the
  definition. This script IS the definition, and it prints its own denominator
  before running anything so a shrinking battery is visible instead of silent.

  Deliberately no counts in this comment. The old constraint failed BECAUSE it
  hardcoded a number ("31 tests"); a different hardcoded number is the same
  defect wearing a new value. The printed denominator is the only statement of
  the count that cannot go stale -- read it from the run, not from prose.

  What a runner is
  ----------------
  A runner is a file named run_*.ps1 anywhere under tests\ (RECURSIVE -- a
  non-recursive scan misses tests\lint-project's runners, which live one level
  down in per-case subdirectories; that discrepancy is how two different counts
  could both look right). Enumeration is dynamic. There is deliberately no
  hardcoded list: a literal list is exactly what drifted for six tasks.

  Exclusions
  ----------
  Only the -Exclude patterns below, each with a stated reason. Non-runner .ps1
  helpers (tests\autotest\_manifest_common.ps1, tests\preprocess\lib\oracle.ps1,
  tests\lint-store\enclosing-attribution\verify.ps1) are not
  excluded -- they are simply not named run_*.ps1, so they never enter the set.

  Usage
  -----
    pwsh -File tests\run_battery.ps1                       # the RELEASE tier (default, 1.68; tests\battery-tiers.tsv)
    pwsh -File tests\run_battery.ps1 -Tier weekly          # the slow / environment-bound tier (scheduled)
    pwsh -File tests\run_battery.ps1 -Tier all             # everything
    pwsh -File tests\run_battery.ps1 -Include autodoc,autotest
    pwsh -File tests\run_battery.ps1 -Include callresolve -TimeoutSec 300
    pwsh -File tests\run_battery.ps1 -List                 # enumerate only
    pwsh -File tests\run_battery.ps1 -LogDir C:\TEMP\battery
    pwsh -File tests\run_battery.ps1 -OldExe C:\TEMP\rel-1.62.0-alpha\drag-lint-v1.62.0-alpha-win64\drag-lint.exe

  -OldExe / DRAGLINT_OLD_EXE: the OLD engine for old-vs-new runners. Default = the newest frozen previous-release
  copy under C:\TEMP\rel-*; REFUSED (exit 2) if it is the engine under test (see Resolve-OldEngine). With -Include
  or -Exclude, a SECOND positional word is an error (PositionalBinding off): write -Include a,b, not -Include a b
  (v163: 'b' silently bound to -Exclude and removed the suite it was meant to select).

  -Include / -Exclude match against the repo-relative path with forward slashes
  (e.g. 'tests/autodoc/run_doc_p3_marker.ps1'), so a bare suite name like
  'autodoc' selects the whole suite and a runner name selects one runner.
  Comma-separated lists work (they are split here rather than relying on
  PowerShell array binding, which `pwsh -File` does not do). Both switches print
  a "this is NOT the full battery" banner, in the header AND in the summary.

  A BATTERY NUMBER IS A PROPERTY OF A TREE, NOT OF A COMMIT (register K41)
  -----------------------------------------------------------------------
  A clean checkout of c4b78d0 enumerates 192 executed / 193 found; the working
  tree this phase was done in enumerates 194 / 195, because two runners
  (DLTester DLT.T4fs1.HoverCallsite, DLTester DLT.T4ds5.TypeatGenericMember) are UNTRACKED files
  that exist only there. Every report in the phase quoted the larger pair as if
  it described the commit. So this script now prints WHICH TREE it counted in --
  the path, the commit, whether the tree is dirty, and how many of the runners it
  found are untracked -- and any report quoting the denominator must quote that
  line with it.

  The same divergence has a second half that is not about counting: reproducing a
  green battery in a fresh checkout also needs a `rules` directory beside the exe,
  and without it a batch of runners fails for a reason none of them states. The
  tracked source is rules\ at the repo root (112 files); the copies beside the
  exe are gitignored (.gitignore:14 `Win64/`, :63 `third_party/*/rules/`) and
  nothing stages them, so a clone has none. That is now a LOUD, NAMED
  precondition printed before the first runner starts, instead of N obscure
  failures a hundred lines later.

  Exit codes
  ----------
    0  every runner in the enumerated set passed
    1  at least one FAIL or TIMEOUT
    2  the filters selected ZERO runners -- never reported as green
#>
[CmdletBinding(PositionalBinding=$false)]
param(
  # Substring/wildcard filters kept from the enumerated set. Default: everything.
  [string[]]$Include = @(),

  # Substring/wildcard filters removed from the enumerated set. Every entry here
  # MUST carry a reason in the table below -- an undocumented exclusion is the
  # bug this script exists to kill. Passing this ALWAYS raises the same
  # "NOT the full battery" banner -Include raises: -Include visibly collapses the
  # denominator to something obviously small, whereas -Exclude removes a handful
  # from an otherwise-full run and leaves a count that still LOOKS right. That is
  # the more dangerous of the two, so it gets the louder warning, not the quieter.
  [string[]]$Exclude = @(),

  # Per-runner wall-clock budget.
  #
  # 300, not the 180 the 2026-07-27 sweep used. tests\lint\run_lint_tests.ps1
  # takes 194.1 s standalone on this machine and passes 156/156, so at 180 it was
  # killed and reported TIMEOUT -- but only when the machine was busy, so the same
  # commit reported 0 timeouts on one run and 1 on the next. An intermittent red
  # that is really "the cap is below the runner's honest cost" is worse than a
  # slow suite: it teaches a reader to discount timeouts, which is exactly when a
  # real hang gets waved through.
  #
  # This does NOT weaken the guard. A genuinely hung runner is still killed, and
  # killed with its whole process tree, because an orphaned drag-lint.exe holds a
  # .sqlite lock that fails the NEXT runner too. Raise this again only with a
  # measured standalone time for the runner that needed it.
  #
  # RE-MEASURED 2026-08-30, and the 194.1 s above is STALE: in a full serial
  # battery tests\lint\run_lint_tests.ps1 took **261.2 s**, i.e. 87% of this
  # budget on an otherwise quiet box. See $effectiveTimeout below for what that
  # means under -Jobs.
  #
  # RAISED 300 -> 600 ON 2026-09-08, with the measurement this comment block
  # demands rather than a guess. run_lint_tests TIMED OUT at 300.2 s in a full
  # battery, and then took **299.7 s standalone on a verifiably idle box** (zero
  # other drag-lint processes) while passing 162/162. It cleared its own cap by
  # THREE TENTHS OF A SECOND.
  #
  # So the 2026-08-30 figure is stale in the same direction as the 2026-07-27 one
  # before it: the runner has grown ~15% (261.2 -> 299.7 s) and now sits at 99.9%
  # of budget. That is not a flake caused by a busy machine -- it is a cap below
  # the runner's honest cost, which produces a red that depends on the weather
  # and teaches every reader to discount timeouts. This comment block already
  # said that is the worst outcome; the number simply caught up with it.
  #
  # 600, not 320, deliberately: a cap set just above today's measurement buys one
  # session of quiet and then does this again. A genuinely hung runner is still
  # killed, and still killed with its whole process tree.
  [int]$TimeoutSec = 600,

  # How many runners to execute concurrently. DEFAULT 1 -- the serial path is
  # byte-for-byte the loop this driver has always used, and stays the reference
  # every green claim in this repo is measured against.
  #
  # WHAT MADE THIS SAFE was a census, and the census REFUTED the note that asked
  # for it (INBOX-battery-is-single-threaded-on-a-9-thread-box). That note said
  # "Eight runners WRITE the shared staged exe, and those are the whole
  # quarantine", naming run_smoke / run_wiring / run_formsmap among them.
  # Measured 2026-08-30: **ZERO runners write it.** Every one of those eight
  # mentions `build_draglint_win64.bat` in a COMMENT or a Write-Host advice
  # string, or copies the tree-sitter DLLs OUT of dll-win64 into its own scratch
  # dir -- a read. run_engine_hold does take an exclusive `FileShare.None` lock,
  # but on its own $tmp\target.exe, not on the shared engine. The census that
  # produced the eight could not tell code from prose, which is the failure mode
  # this repo has logged repeatedly.
  #
  # BUT THE CENSUS WAS NOT SUFFICIENT EITHER, and the A/B is what proved it.
  # "No runner writes the staged exe" is true and was the wrong question to stop
  # at. run_engine_hold shares a DIFFERENT global -- the machine-wide ide-release
  # sentinel under %LOCALAPPDATA% -- which the census never looked for, and it
  # failed under -Jobs 8 while passing serially. A census can only clear the
  # hazard it was written to look for; only the A/B finds the one nobody thought
  # of. That is why -Jobs stays opt-in.
  #
  # So the quarantine is what the A/B and the documented evidence say it is, and
  # each quarantined runner states its own reason in its header via
  # `# dl:serial:`. The marker lives in the RUNNER, not in a list here, because
  # "I cannot share a machine" is a property of the runner; a driver-side list
  # would drift the first time someone adds a new one.
  #
  # WHAT THE EXISTING -Jobs 8 EVIDENCE ACTUALLY SAYS (re-derived 2026-09-07 from
  # the CSVs, because a session plan had recorded "there are ZERO -Jobs>1 results
  # on disk, so the evidence bar stands at 0 of 3" -- that is wrong; four runs
  # are on disk and were read).
  #
  #   reference  C:\TEMP\draglint_battery_20260830-022813  serial, 413 rows
  #   parallel   ...-001557 / -003233 / -004833            -Jobs 8, 409/410/410
  #
  # Joined by runner name, the real state differences are exactly three, each in
  # ONE of the three parallel runs and none serially:
  #   run_engine_hold   PASS -> FAIL      (the machine-wide sentinel, above)
  #   run_lint_tests    PASS -> TIMEOUT   (shared rules dir + a 261 s runner)
  #   run_store_tests   PASS -> FAIL      (shared rules dir)
  # ALL THREE ARE NOW QUARANTINED, so the historical A/B has been fully acted
  # on. There is no known-and-unaddressed parallel failure.
  #
  # TWO TRAPS IN READING THOSE CSVs, both of which caught this pass first:
  #   * the column is `State`, not `Status`. Grouping on `Status` yields empty
  #     keys and a cheerful "0 differences" that means nothing.
  #   * the parallel runs have FEWER ROWS, and that is NOT a dropped result.
  #     run_battery_jobs_guard, run_exception_class_naming,
  #     run_lsp_switch_params_guard and run_serve_multidb_warning_guard were all
  #     CREATED between 01:05 and 02:27 that morning, i.e. after the parallel
  #     runs and before the 02:28 serial reference. Comparing two batteries
  #     across a changing tree manufactures phantom "missing" runners. (The
  #     driver's genuine dropped-result net is below, and it converts a missing
  #     result into a FAIL row rather than a shrunken denominator.)
  #
  # The default stays 1 -- now because three concurrency-sensitive runners were
  # found the only way they could be found, not because nothing was measured.
  # A fresh A/B on the CURRENT tree has never been run; that, not the flag, is
  # what is missing.
  [int]$Jobs = 1,

  # Enumerate and print the set, run nothing.
  [switch]$List,

  # Minutes between PROGRESS HEARTBEATS. 0 disables them.
  #
  # Why this exists, in the owner's words (2026-09-08): "When battery runs, we
  # need a more prominent message that will be better visible with 10 minute
  # status update, so I won't get confused and think the run is over and ready
  # for the next command."
  #
  # The failure mode is specific and is a property of the SERIAL loop below: it
  # prints '[ 12/486] tests/... ... ' with -NoNewline and then BLOCKS inside
  # WaitForExit until that one runner finishes. tests\doctests\run_doctests_v021
  # alone is ~188 s and tests\lint\run_lint_tests is ~261 s, so the console can
  # sit on a half-written line for four and a half minutes with no cursor
  # movement. That is indistinguishable from a finished run at a prompt, which
  # is exactly the confusion reported.
  #
  # 10 is the owner's number, and it is a PARAMETER rather than a constant so a
  # short -Include run can ask for a tighter beat without editing the driver.
  #
  # [double], not [int], and that is load-bearing rather than cosmetic: it is
  # what makes the feature TESTABLE. run_battery_heartbeat_guard drives it at
  # -HeartbeatMin 0.02 (1.2 s) so it can observe a real beat in seconds instead
  # of needing a ten-minute runner. With an [int] the smallest observable
  # interval would be one minute and the guard would either take minutes or, far
  # more likely, never be written at all.
  [double]$HeartbeatMin = 10,

  # Where per-runner transcripts go. Default: a timestamped dir under $env:TEMP.
  [string]$LogDir = '',

  # Do not run tests\autotest\prepare_battery.ps1 (builds the untracked fixtures,
  # sqlite DBs and exes the guards need; idempotent, fast when they exist).
  [switch]$SkipPrepare,

  # Previous-release engine for old-vs-new runners (see Resolve-OldEngine). Default: newest frozen C:\TEMP\rel-*.
  [string]$OldExe = '',

  # 1.67 TWINVERIFY: opt-in. A file of runner paths (one per line, absolute or repo-relative, '#' comments) whose
  # Delphi twin was proven GREEN beside a GREEN runner on the same engine (VERIFIED.txt). Those runners are left
  # out and the count is printed; the DLTester run covers them. Default '' = unchanged. A missing file = exit 2.
  # Guard: DLTester twin DLT.T4cs1.BatterySkipVerifiedGuard (retired runner run_battery_skipverified_guard.ps1).
  [string]$SkipVerified = '',

  # 1.68 BATTSPLIT: which tier to run. The tier of every runner is DATA in tests\battery-tiers.tsv (runner, tier,
  # reason), generated by tests\autotest\battery_tiers_build.ps1 from the rules in tests\autotest\lib\BatteryTier.ps1.
  #   release  (default) the fast, deterministic checks the release step runs
  #   weekly   GUI drivers, real-DB / library-DB, python / node, load / soak / scaling, multi-second lint-all with
  #            extra rules, and every runner measured at or above the slow threshold; runs on a schedule
  #   all      both tiers = the whole battery
  # A runner the manifest does not list runs in EVERY tier (never lost) and is named on a WARNING line;
  # run_battery_tier_guard fails until it is classified. With -Include and no explicit -Tier the tier filter is off:
  # the caller named the runners it wants. A missing manifest with -Tier release|weekly is exit 2, never a silent
  # full or empty run. Guard: tests\autotest\run_battery_tier_guard.ps1.
  [ValidateSet('release', 'weekly', 'all')]
  [string]$Tier = 'release'
)
# 1.67 INT: the engine's last Graphviz step is %ProgramFiles%\Graphviz\bin\dot.exe (no developer path in the exe, TAILS167 R11).
# The dev machines keep dot.exe under C:\Projects\GraphWiz: hand it to the engine (and every child it spawns) through
# DRAGLINT_DOT when the caller set none. Without dot.exe the graph twins report SKIP with the reason, not FAIL.
if (-not $env:DRAGLINT_DOT) {
  $devDot = @('C:\Projects\GraphWiz\dot.exe') + @(Get-ChildItem 'C:\Projects\GraphWiz' -Directory -ErrorAction SilentlyContinue | ForEach-Object { Join-Path $_.FullName 'bin\dot.exe' }) |
    Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
  if ($devDot) { $env:DRAGLINT_DOT = $devDot; Write-Host "NOTE: DRAGLINT_DOT unset -- using the dev Graphviz $devDot" }
}

# Guards run under pwsh 7: Windows PowerShell 5 dies on the engine's stderr banner (NativeCommandError under
# ErrorActionPreference Stop, set by ~1000 runners). Refuse up front, not a wall of false FAILs (GD 148).
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host ('run_battery: guards run under pwsh 7 (this is PowerShell ' + $PSVersionTable.PSVersion + '); run: pwsh -File tests\run_battery.ps1') -ForegroundColor Red; exit 2 }

$ErrorActionPreference = 'Continue'

# ---------------------------------------------------------------------------
# Documented default exclusions. Format: pattern = one-line reason.
# KEEP THIS AS SHORT AS POSSIBLE. Anything added here is a hole in the battery,
# so a reason that is not "this is not a test" needs a second opinion.
# ---------------------------------------------------------------------------
$DefaultExclusions = [ordered]@{
  'tests/run_battery.ps1' = 'this driver itself -- it is named run_*.ps1 and would recurse into itself forever'
}

$repoRoot  = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path

# Installed layout v2 (spec 2026-11-06, phase 5): every guard runs in the flat v1 layout,
# whatever the engine default or the box says, so a guard that copies the engine beside a
# fixture manifest never reads the real %APPDATA%\drag-lint\drag-lint.json. The layout
# guards set DRAGLINT_LAYOUT per engine run themselves. Children inherit this.
$env:DRAGLINT_LAYOUT = 'v1'

# DRAGLINT_OLD_EXE -- the OLD engine for old-vs-new comparisons (v163 runners: fp_tail_facts, LK_PROOF, X6_readers,
# X71_usages_modes). It must be the PREVIOUS RELEASE engine, a frozen copy outside the tree (default: the newest
# C:\TEMP\rel-<ver>\drag-lint-v<ver>-win64\drag-lint.exe whose <ver> is below DRAGLINT_VERSION), NEVER the engine
# under test: an old==new comparison passes whatever the engine does (v163 INT: X71 defaulted to dll-win64).
# Override with -OldExe <path> or a pre-set env DRAGLINT_OLD_EXE. An override that is inside this tree or is
# byte-identical to third_party\dll-win64\drag-lint.exe is REFUSED (exit 2). None found -> variable stays unset and
# the comparing runners SKIP/FAIL loudly; a WARNING line says so.
function Resolve-OldEngine([string]$explicit) {
  $cand = $explicit
  if (-not $cand) { $cand = $env:DRAGLINT_OLD_EXE }
  if (-not $cand) {
    $cur = [version]'0.0.0'
    $mf = Join-Path $repoRoot 'src\core\DRagLint.Core.Model.pas'
    if (Test-Path -LiteralPath $mf) {
      $m = Select-String -LiteralPath $mf -Pattern "DRAGLINT_VERSION\s*=\s*'(\d+\.\d+\.\d+)" | Select-Object -First 1
      if ($m) { $cur = [version]$m.Matches[0].Groups[1].Value }
    }
    $best = $null; $bestV = [version]'0.0.0'
    foreach ($d in (Get-ChildItem -LiteralPath 'C:\TEMP' -Directory -Filter 'rel-*' -ErrorAction SilentlyContinue)) {
      if ($d.Name -notmatch '^rel-(\d+\.\d+\.\d+)') { continue }
      $v = [version]$Matches[1]
      $exe = Join-Path $d.FullName ("drag-lint-v{0}-win64\drag-lint.exe" -f ($d.Name -replace '^rel-',''))   # exe-freshness: absent -- a rel-* release engine under the temp root, never a target of this tree
      if ($v -lt $cur -and $v -gt $bestV -and (Test-Path -LiteralPath $exe)) { $best = $exe; $bestV = $v }
    }
    $cand = $best
  }
  if (-not $cand) { return '' }
  if (-not (Test-Path -LiteralPath $cand)) { Write-Host "run_battery: DRAGLINT_OLD_EXE not found: $cand" -ForegroundColor Red; exit 2 }
  $full = (Resolve-Path -LiteralPath $cand).Path
  $under = $repoRoot.TrimEnd('\') + '\'
  $same = $false; $h = (Get-FileHash -LiteralPath $full -Algorithm SHA256).Hash
  foreach ($rel in 'third_party\dll-win64\drag-lint.exe','src\cli\Win64\Debug\drag-lint.exe') {
    $test = Join-Path $repoRoot $rel
    if ((Test-Path -LiteralPath $test) -and ((Get-FileHash -LiteralPath $test -Algorithm SHA256).Hash -eq $h)) { $same = $true }
  }
  if ($full.StartsWith($under, [StringComparison]::OrdinalIgnoreCase) -or $same) {
    Write-Host "run_battery: REFUSED -- DRAGLINT_OLD_EXE ($full) is the engine under test (inside the tree or byte-identical to the tree's third_party\dll-win64 / src\cli\Win64\Debug engine). Use a frozen previous-release copy." -ForegroundColor Red
    exit 2
  }
  return $full
}
if (-not $List) {
  $oldResolved = @(Resolve-OldEngine $OldExe) | Where-Object { $_ } | Select-Object -Last 1
  if ($oldResolved) { $env:DRAGLINT_OLD_EXE = $oldResolved; Write-Host "  old engine (DRAGLINT_OLD_EXE)                   : $oldResolved" }
  else { Remove-Item Env:\DRAGLINT_OLD_EXE -ErrorAction SilentlyContinue; Write-Host '  WARNING: no previous-release engine found (no rel-* release folder in the temp root); old-vs-new runners will SKIP/FAIL' -ForegroundColor Yellow }
}

# A fresh worktree lacks the untracked artifacts ~7 guards need; create them first.
# DRAGLINT_BATTERY_PREPARED stops a nested battery run (the battery_*_guard
# runners start one) from re-preparing.
if (-not $List -and -not $SkipPrepare -and -not $env:DRAGLINT_BATTERY_PREPARED) {
  $env:DRAGLINT_BATTERY_PREPARED = '1'
  & pwsh -NoProfile -File (Join-Path $PSScriptRoot 'autotest\prepare_battery.ps1')
  if ($LASTEXITCODE -ne 0) { Write-Host 'prepare_battery: some prerequisites are missing; guards that need them will fail.' -ForegroundColor Yellow }
}
$testsRoot = (Resolve-Path $PSScriptRoot).Path

function RelPath([string]$full) {
  $full.Substring($repoRoot.Length + 1).Replace('\', '/')
}

# Flatten a filter list into individual patterns.
#
# Load-bearing under `pwsh -File`, which is how every caller invokes this script:
# -File does NOT parse PowerShell array syntax, so `-Include autodoc,autotest`
# arrives as the SINGLE string 'autodoc,autotest' (and quoting it makes the quote
# characters part of the value). That matched no runner at all, so this script's
# own documented usage example selected ZERO runners and still exited 0 -- a green
# report from an empty battery, which is the precise failure this script exists to
# prevent. Split on commas, and strip stray quotes, so the documented form works.
function SplitPatterns([string[]]$pats) {
  $out = New-Object System.Collections.Generic.List[string]
  foreach ($p in $pats) {
    if ($null -eq $p) { continue }
    foreach ($piece in ($p -split ',')) {
      $t = $piece.Trim().Trim("'", '"')
      if (-not [string]::IsNullOrWhiteSpace($t)) { $out.Add($t) }
    }
  }
  return $out.ToArray()
}

function MatchesAny([string]$rel, [string[]]$pats) {
  foreach ($p in $pats) {
    if ([string]::IsNullOrWhiteSpace($p)) { continue }
    $g = $(if ($p -match '[\*\?]') { $p } else { "*$p*" })
    if ($rel -like $g) { return $true }
  }
  return $false
}

# --- Enumerate (dynamic, recursive, run_*.ps1 only) ------------------------
$allRunners = Get-ChildItem -LiteralPath $testsRoot -Recurse -Filter 'run_*.ps1' -File |
              Sort-Object FullName
$totalFound = $allRunners.Count

$Include = SplitPatterns $Include
$Exclude = SplitPatterns $Exclude

$excludePats = @($DefaultExclusions.Keys) + $Exclude
$excluded    = @($allRunners | Where-Object { MatchesAny (RelPath $_.FullName) $excludePats })
$kept        = @($allRunners | Where-Object { -not (MatchesAny (RelPath $_.FullName) $excludePats) })
if ($Include.Count -gt 0) {
  $kept = @($kept | Where-Object { MatchesAny (RelPath $_.FullName) $Include })
}
# --- Tier (1.68 BATTSPLIT) ----------------------------------------------------
$tierLines = @(); $tierSkipped = 0; $tierUnlisted = @()
$tierActive = ($Tier -ne 'all') -and -not ($Include.Count -gt 0 -and -not $PSBoundParameters.ContainsKey('Tier'))
$tierLabel = $(if ($tierActive) { $Tier } elseif ($Tier -eq 'all') { 'all' } else { 'all (-Include names the runners; pass -Tier to filter)' })
if ($tierActive) {
  $tierManifest = Join-Path $testsRoot 'battery-tiers.tsv'
  if (-not (Test-Path -LiteralPath $tierManifest -PathType Leaf)) {
    Write-Host ("  ERROR: -Tier {0} needs the tier manifest {1}; it is missing. Use -Tier all for the whole battery." -f $Tier, $tierManifest) -ForegroundColor Red
    exit 2
  }
  . (Join-Path $testsRoot 'autotest\lib\BatteryTier.ps1')
  $tierOf = @{}
  foreach ($row in (Read-BatteryTierManifest $tierManifest)) { $tierOf[$row.Runner.ToLowerInvariant()] = $row.Tier }
  $before = $kept.Count
  $kept = @($kept | Where-Object {
    $k = (RelPath $_.FullName).ToLowerInvariant()
    if (-not $tierOf.ContainsKey($k)) { $script:tierUnlisted += (RelPath $_.FullName); $true } else { $tierOf[$k] -eq $Tier } })
  $tierSkipped = $before - $kept.Count
  # Wording: not "skipped N runner" -- the DLT.T4cs1.BatterySkipVerifiedGuard twin owns that phrase for the -SkipVerified line.
  $tierLines = @(("  -Tier {0} : runners skipped by tier = {1} (the other tier in tests\battery-tiers.tsv)" -f $Tier, $tierSkipped))
  foreach ($u in $tierUnlisted) {
    $tierLines += ("  WARNING: {0} has no tier in tests\battery-tiers.tsv -- it runs in every tier; classify it: pwsh -File tests\autotest\battery_tiers_build.ps1 -AddMissing" -f $u)
  }
}
$skipVerifiedLines = @()
if ($SkipVerified) {
  if (-not (Test-Path -LiteralPath $SkipVerified -PathType Leaf)) {
    Write-Host ("  ERROR: -SkipVerified file not found: {0}" -f $SkipVerified) -ForegroundColor Red
    exit 2
  }
  $verified = @{}
  foreach ($l in [IO.File]::ReadAllLines((Resolve-Path -LiteralPath $SkipVerified).Path)) {
    $t = $l.Trim().Replace('\', '/')
    if ($t -eq '' -or $t.StartsWith('#')) { continue }
    $i = $t.ToLowerInvariant().IndexOf('tests/')
    if ($i -gt 0 -and $t[$i - 1] -ne '/') { $i = $t.ToLowerInvariant().IndexOf('/tests/') + 1 }
    if ($i -ge 0) { $verified[$t.Substring($i).ToLowerInvariant()] = $false }
  }
  $before = $kept.Count
  $kept = @($kept | Where-Object {
    $k = (RelPath $_.FullName).ToLowerInvariant()
    if ($verified.ContainsKey($k)) { $verified[$k] = $true; $false } else { $true } })
  $notFound = @($verified.Keys | Where-Object { -not $verified[$_] }).Count
  $skipVerifiedLines = @(
    ("  -SkipVerified {0} : skipped {1} runner(s) proven by their Delphi twin" -f $SkipVerified, ($before - $kept.Count)),
    ("  -SkipVerified listed runners not found in this selection : {0}" -f $notFound))
}

# --- WHICH TREE is this? (register K41) ------------------------------------
# The denominator below is a property of THIS tree. Print the tree beside it so a
# report cannot quote one without the other, and count the enumerated runners
# that are UNTRACKED -- those are exactly the files that make this tree's number
# differ from a clean checkout's.
$gitHead = ''; $gitDirty = ''; $untrackedRunners = @()
try {
  Push-Location $repoRoot
  $gitHead = (& { $ErrorActionPreference = 'Continue'; git rev-parse --short HEAD 2>$null } | Out-String).Trim()
  $porcelain = @(& { $ErrorActionPreference = 'Continue'; git status --porcelain 2>$null })
  $gitDirty = if ($porcelain.Count -gt 0) { "DIRTY ($($porcelain.Count) entr(ies))" } else { 'clean' }
  $trackedSet = @{}
  foreach ($t in @(& { $ErrorActionPreference = 'Continue'; git ls-files -- 'tests' 2>$null })) { $trackedSet[$t.ToLowerInvariant()] = $true }
  if ($trackedSet.Count -gt 0) {
    $untrackedRunners = @($allRunners | Where-Object { -not $trackedSet.ContainsKey((RelPath $_.FullName).ToLowerInvariant()) })
  }
} catch { } finally { Pop-Location }

# --- Print the denominator BEFORE running anything -------------------------
Write-Host ''
Write-Host '=== drag-lint battery ===' -ForegroundColor Cyan
Write-Host ("  tree                                             : {0}" -f $repoRoot) -ForegroundColor Cyan
Write-Host ("  commit / worktree state                          : {0} / {1}" -f `
            $(if ($gitHead) { $gitHead } else { '(git unavailable)' }), `
            $(if ($gitDirty) { $gitDirty } else { 'unknown' })) -ForegroundColor Cyan
Write-Host ("  runners found under tests\ (run_*.ps1, recursive) : {0}" -f $totalFound)
Write-Host ("  ... of which UNTRACKED in this tree              : {0}" -f $untrackedRunners.Count) `
           -ForegroundColor $(if ($untrackedRunners.Count -gt 0) { 'Yellow' } else { 'Gray' })
foreach ($u in $untrackedRunners) {
  Write-Host ("      {0}  -- exists only in THIS tree; a clean checkout does not enumerate it" -f (RelPath $u.FullName)) -ForegroundColor Yellow
}
# LEGACY .bat TESTS -- HOW MANY ARE REACHED, AND HOW MANY ARE STILL DARK.
#
# This battery discovers by FILENAME PATTERN, which silently defines "coverage"
# as "files matching run_*.ps1". 68 .bat integration tests lived under tests\ --
# schema, MCP, LSP, hover, rename, refactor, lint rules, workspace config -- and
# none were skipped or reported; they were simply never seen.
#
# What that cost: `resolve-uses` shipped a user-visible multi-DB defect while
# carrying a fixture here that PASSES, because it puts both units in ONE
# database -- the configuration in which the bug cannot appear. And every
# fixture hard-coded the RETIRED Win32 third_party\dll\drag-lint.exe, which
# still exists and still reports the same version string as the current Win64
# build, so a run against the dead binary was indistinguishable from a real one.
# Run as they stood, 15 of 27 sections FAILED; repointed, all 27 PASS.
#
# Now: tests\run_doctests_v021.ps1 (a real runner, enumerated above) drives
# run_v021_doctests.bat and its 21 .bat fixtures. The v016-v020 drivers were
# strict subsets and are deleted. The REMAINDER is what this line is for -- it
# is not "some old files", it is the part of the suite still nobody can see.
#
# The unreached ones are NOT run here on purpose: their pass/fail status is
# unknown, and running them inside the gate everything else depends on would
# convert that unknown into unattributed red. Triage is its own job -- see
# docs\INBOX-68-bat-tests-are-invisible-to-the-battery.md.
# Counted from the two runners' own contents, so the number cannot drift from
# what is actually driven: whichever fixtures they name are covered, and the
# remainder is what nobody runs.
$legacyBat  = @(Get-ChildItem -Path (Join-Path $repoRoot 'tests') -Filter '*.bat' -Recurse -File -ErrorAction SilentlyContinue)
$covered    = New-Object System.Collections.Generic.HashSet[string]
$v021Driver = Join-Path $repoRoot 'tests\run_v021_doctests.bat'
if (Test-Path $v021Driver) {
  [void]$covered.Add('run_v021_doctests')
  foreach ($m in [regex]::Matches((Get-Content $v021Driver -Raw), 'fixtures\\([A-Za-z0-9_]+)\.bat')) {
    [void]$covered.Add($m.Groups[1].Value)
  }
}
$legacyRunner = Join-Path $repoRoot 'tests\run_legacy_cli_fixtures.ps1'
if (Test-Path $legacyRunner) {
  # Both lists it drives: the T* fixtures under tests\fixtures\ and the
  # root-level drivers (run_phase1_e2e). Matching only 'T...' would leave the
  # latter counted as dark forever -- a banner that under-reports its own
  # coverage trains readers to ignore it.
  foreach ($m in [regex]::Matches((Get-Content $legacyRunner -Raw), "'((?:T|run_)[A-Za-z0-9_]+)'")) {
    [void]$covered.Add($m.Groups[1].Value)
  }
}
$darkNames = @($legacyBat | Where-Object { -not $covered.Contains([IO.Path]::GetFileNameWithoutExtension($_.Name)) })
Write-Host ("  legacy .bat tests                                : {0} ({1} now driven by run_*.ps1)" -f `
            $legacyBat.Count, ($legacyBat.Count - $darkNames.Count))
Write-Host ("  ... still reached by NOTHING (status unknown)    : {0}" -f $darkNames.Count) `
           -ForegroundColor $(if ($darkNames.Count -gt 0) { 'Yellow' } else { 'Gray' })
if ($darkNames.Count -gt 0) {
  Write-Host '      see docs\INBOX-68-bat-tests-are-invisible-to-the-battery.md' -ForegroundColor DarkGray
}
Write-Host ("  excluded by policy                               : {0}" -f $excluded.Count)
foreach ($k in $DefaultExclusions.Keys) {
  Write-Host ("      {0}  -- {1}" -f $k, $DefaultExclusions[$k]) -ForegroundColor DarkGray
}
foreach ($k in $Exclude) {
  Write-Host ("      {0}  -- (caller-supplied -Exclude)" -f $k) -ForegroundColor Yellow
}
# BOTH narrowing switches raise the SAME banner. -Exclude is the more dangerous
# of the two -- it drops a handful from an otherwise-full run and leaves a count
# that still looks right, which is the silent-coverage-loss shape this whole
# script exists to kill -- so it must never be the quieter of the two.
if ($Exclude.Count -gt 0) {
  Write-Host ("  -Exclude filter                                  : {0}" -f ($Exclude -join ', ')) -ForegroundColor Yellow
  Write-Host ('  EXCLUSIONS APPLIED -- this is NOT the full battery.') -ForegroundColor Yellow
  Write-Host ('  Every -Exclude entry needs a stated reason in the report that quotes this run.') -ForegroundColor Yellow
}
if ($Include.Count -gt 0) {
  Write-Host ("  -Include filter                                  : {0}" -f ($Include -join ', ')) -ForegroundColor Yellow
  Write-Host ('  SUBSET RUN -- this is NOT the full battery.') -ForegroundColor Yellow
}
Write-Host ("  tier                                             : {0}" -f $tierLabel) -ForegroundColor Cyan
foreach ($l in $tierLines) { Write-Host $l -ForegroundColor Yellow }
foreach ($l in $skipVerifiedLines) { Write-Host $l -ForegroundColor Yellow }
Write-Host ("  runners to execute                              : {0}" -f $kept.Count) -ForegroundColor Cyan
Write-Host ("  per-runner timeout                               : {0}s" -f $TimeoutSec)

# An empty selection is ALWAYS an error, never a pass. A battery that runs
# nothing and exits 0 reports green while testing nothing -- the exact failure
# this script exists to prevent, so it must not be reachable from this script.
# (It WAS reachable: a mistyped or unparsed -Include silently selected zero.)
if ($kept.Count -eq 0) {
  Write-Host ''
  Write-Host '  ERROR: the filters selected ZERO runners. Refusing to report a green empty battery.' -ForegroundColor Red
  if ($Include.Count -gt 0) { Write-Host ("         -Include: {0}" -f ($Include -join ' | ')) -ForegroundColor Red }
  if ($Exclude.Count -gt 0) { Write-Host ("         -Exclude: {0}" -f ($Exclude -join ' | ')) -ForegroundColor Red }
  Write-Host ('         Patterns match the repo-relative path, e.g. tests/autodoc/run_doc_cap.ps1') -ForegroundColor Red
  Write-Host ''
  exit 2
}

# Per-suite breakdown, so a suite vanishing is visible. v(ADP3 T3d2): a
# runner placed DIRECTLY under tests\ has only 2 path segments
# ('tests/run_x.ps1'), so Split('/')[1] would return the FILENAME itself and
# report it as its own one-off "suite" -- exactly the kind of shape-change
# this breakdown exists to make visible, so it must degrade to a clearly
# labelled bucket instead of masquerading as a normal suite name.
$bySuite = $kept | Group-Object {
  $parts = (RelPath $_.FullName).Split('/')
  if ($parts.Count -gt 2) { $parts[1] } else { '(tests root)' }
} | Sort-Object Name
Write-Host '  by suite:'
foreach ($g in $bySuite) { Write-Host ("      {0,-16} {1}" -f $g.Name, $g.Count) }
Write-Host ''

# --- PRECONDITION: the rule catalogue beside the exe (register K41) ---------
# Several autofix/autotest runners invoke the exe with no --rules-dir, so it
# resolves <exe-dir>\rules. That directory is GITIGNORED and nothing stages it,
# so a fresh checkout has none and those runners fail without ever saying why --
# the same trap that made T4d fix round 1's first blast-radius measurement fake.
# Say it here, once, loudly, naming the tracked source and the fix.
$rulesSrc = Join-Path $repoRoot 'rules'
# third_party\dll-win32\rules was briefly in this list, because the IDE
# plugin fell back to the engine beside its BPL. That fallback is GONE (owner
# ruling 2026-08-26: the engine is 64-bit only), so there is no 32-bit engine
# left to keep a catalogue for. Both entries below ARE test reasons again.
$rulesDsts = @('src\cli\Win64\Debug\rules', 'third_party\dll-win64\rules')
$missingRules = @($rulesDsts | Where-Object {
  $p = Join-Path $repoRoot $_
  (-not (Test-Path -LiteralPath $p)) -or
  (@(Get-ChildItem -LiteralPath $p -File -Filter '*.scm' -ErrorAction SilentlyContinue).Count -eq 0)
})
# CONTENT, not just presence (register K41, extended 2026-08-16). The check
# below asks "is there a corpus beside the exe?"; a directory holding 113 STALE
# .scm files answers yes and prints "present". That happened during the
# bare-except anchor fix: rules\bare-except.scm was edited, the battery reported
# the catalogue present, and every suite silently measured the OLD rule. Nothing
# stages these directories (they are gitignored build outputs that no build
# produces), so drift is the normal state, not the exception.
$staleRules = @()
if ($missingRules.Count -eq 0) {
  foreach ($d in $rulesDsts) {
    $dst = Join-Path $repoRoot $d
    foreach ($srcFile in (Get-ChildItem -LiteralPath $rulesSrc -File -Include '*.scm','*.json' -Recurse -ErrorAction SilentlyContinue)) {
      $dstFile = Join-Path $dst $srcFile.Name
      if (-not (Test-Path -LiteralPath $dstFile)) { $staleRules += ("{0}: MISSING {1}" -f $d, $srcFile.Name); continue }
      if ((Get-FileHash -LiteralPath $srcFile.FullName).Hash -ne (Get-FileHash -LiteralPath $dstFile).Hash) {
        $staleRules += ("{0}: DIFFERS {1}" -f $d, $srcFile.Name)
      }
    }
    # EXTRA, the direction this check could not see (added 2026-08-31, session 56).
    # The loop above walks rules\ and asks "is it beside the exe, and identical?",
    # so it finds MISSING and DIFFERS -- and is structurally blind to a file that
    # exists beside the exe and NO LONGER exists in rules\. That is exactly what
    # RETIRING a rule leaves behind, because build_draglint_win64.bat stages with
    # `copy /Y`, which never deletes.
    #
    # Found retiring hardcoded-absolute-path.scm for the B7 built-in: the .scm sat
    # in third_party\dll-win64\rules and src\cli\Win64\Release\rules after the
    # source file was deleted. On the next deploy the retired external rule would
    # have loaded ALONGSIDE the built-in under the same id and restored the very
    # finding flood the rewrite removed -- while this check printed "matches".
    foreach ($dstFile in (Get-ChildItem -LiteralPath $dst -File -Include '*.scm','*.json' -Recurse -ErrorAction SilentlyContinue)) {
      if (-not (Test-Path -LiteralPath (Join-Path $rulesSrc $dstFile.Name))) {
        $staleRules += ("{0}: ORPHAN {1} (retired from rules\ but still beside the exe)" -f $d, $dstFile.Name)
      }
    }
  }
}
if ($staleRules.Count -gt 0) {
  Write-Host '  *** RULE CATALOGUE BESIDE THE EXE IS STALE ***' -ForegroundColor Red
  foreach ($s in $staleRules | Select-Object -First 12) { Write-Host ("      {0}" -f $s) -ForegroundColor Red }
  if ($staleRules.Count -gt 12) { Write-Host ("      ... and {0} more" -f ($staleRules.Count - 12)) -ForegroundColor Red }
  Write-Host  '      The suites below will measure the OLD rules, and will PASS while doing it.' -ForegroundColor Red
  Write-Host  '      Fix:' -ForegroundColor Red
  foreach ($m in $rulesDsts) {
    Write-Host ("        Copy-Item ""{0}\*.scm"",""{0}\*.json"" ""{1}\{2}\"" -Force" -f $rulesSrc, $repoRoot, $m) -ForegroundColor Red
  }
  Write-Host  '      Continuing anyway -- same reasoning as the presence check below.' -ForegroundColor Red
  Write-Host ''
} elseif ($missingRules.Count -eq 0) {
  Write-Host '  rule catalogue matches rules\ by content     : yes' -ForegroundColor Gray
}
# The CAST LIBRARY beside the exe (1.26.2): build_draglint_win64.bat stages
# docs\examples\convrules\casts.castlib beside both exes, because the converter's
# editor reads it there and its engine pins copy dll-win64. A stale copy keeps a
# cast's old `dfmdata` (or none), and keep-bytes-if-compatible then refuses or
# mis-frames every glyph. Same matched pair as the rules: the build makes it
# right, this proves it stayed right.
$castSrc = Join-Path $repoRoot 'docs\examples\convrules\casts.castlib'
$staleCast = @($rulesDsts | ForEach-Object { Join-Path (Split-Path $_ -Parent) 'casts.castlib' } | Where-Object {
  $p = Join-Path $repoRoot $_
  (-not (Test-Path -LiteralPath $p)) -or ((Get-FileHash -LiteralPath $p).Hash -ne (Get-FileHash -LiteralPath $castSrc).Hash)
})
if ($staleCast.Count -gt 0) {
  Write-Host ('  *** casts.castlib beside the exe is MISSING or STALE: {0} ***' -f ($staleCast -join ', ')) -ForegroundColor Red
  Write-Host ('      Fix: rebuild with build\build_draglint_win64.bat, or Copy-Item "{0}" to each.' -f $castSrc) -ForegroundColor Red
} else {
  Write-Host '  casts.castlib beside the exe matches docs\   : yes' -ForegroundColor Gray
}

if ($missingRules.Count -gt 0) {
  Write-Host '  *** PRECONDITION MISSING: no rule catalogue beside the exe ***' -ForegroundColor Red
  foreach ($m in $missingRules) { Write-Host ("      absent or empty: {0}" -f $m) -ForegroundColor Red }
  Write-Host  '      Runners that invoke the exe without --rules-dir resolve <exe-dir>\rules and' -ForegroundColor Red
  Write-Host  '      will fail WITHOUT naming this as the cause. The tracked source is rules\ at' -ForegroundColor Red
  Write-Host  '      the repo root; the copies beside the exe are gitignored and nothing stages' -ForegroundColor Red
  Write-Host  '      them, so a fresh clone never has them. Fix:' -ForegroundColor Red
  foreach ($m in $missingRules) {
    Write-Host ("        Copy-Item ""{0}\*.scm"",""{0}\*.json"" ""{1}\{2}\"" -Force" -f $rulesSrc, $repoRoot, $m) -ForegroundColor Red
  }
  Write-Host  '      Continuing anyway -- a battery that refuses to start hides more than it saves.' -ForegroundColor Red
  Write-Host ''
} else {
  Write-Host ("  rule catalogue beside the exe                     : present ({0})" -f ($rulesDsts -join ', ')) -ForegroundColor Gray
  Write-Host ''
}

if ($List) {
  foreach ($r in $kept) { Write-Host (RelPath $r.FullName) }
  exit 0
}

if ($LogDir -eq '') {
  $LogDir = Join-Path $env:TEMP ('draglint_battery_' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
}
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
Write-Host ("  logs: {0}" -f $LogDir)
Write-Host ''

# --- Serial quarantine ------------------------------------------------------
# A runner opts OUT of concurrency by carrying a dl:serial marker in its header
# (see tests\README.md for the spelling). Read here, from the runner, so the
# reason travels with the file.
#
# THE PATTERN IS ANCHORED TO LINE START, and that is not cosmetic. Unanchored, it
# matched the marker where run_battery_jobs_guard.ps1 merely QUOTES it while
# explaining what it is -- so the guard whose whole purpose is to pin "a text
# scan cannot tell code from prose" was itself silently quarantined by exactly
# that mistake. Caught by the second -Jobs A/B, which listed it in the serial
# set with "<reason>` in its first 60 lines." as its stated reason.
#
# Only consulted when -Jobs > 1. At the default the whole set is serial anyway,
# and reading the marker would be a behaviour difference for no gain.
function SerialReason([string]$path) {
  foreach ($ln in (Get-Content -LiteralPath $path -TotalCount 60 -ErrorAction SilentlyContinue)) {
    $m = [regex]::Match($ln, '^\s*#\s*dl:serial:\s*(.+?)\s*$')
    if ($m.Success) { return $m.Groups[1].Value }
  }
  return ''
}

# --- The per-runner budget is not load-independent ---------------------------
# MEASURED, not assumed. tests\lint\run_lint_tests.ps1 takes 261.2 s in a full
# SERIAL battery -- 87% of the 300 s budget with the box otherwise idle. Under
# `-Jobs 8` it exceeded 300 s and was killed as a TIMEOUT, which is the one
# thing a concurrency option must not do: manufacture a red that says nothing
# about the code.
#
# So the budget scales with concurrency. A runner sharing 8 ways with 7 siblings
# legitimately takes longer, and this does NOT weaken hang detection -- a
# genuinely hung runner never completes at whatever the budget is, while a slow
# one completes and reports honestly.
#
# x2, not xJobs: the contention is for CPU and disk, not a linear queue, and a
# budget that grows to 40 minutes at -Jobs 8 would let a real hang sit there for
# most of an hour. If a runner still times out under -Jobs, the answer is its
# measured standalone time, not another multiplier.
$effectiveTimeout = $(if ($Jobs -gt 1) { $TimeoutSec * 2 } else { $TimeoutSec })

# Explicit longer budgets for runners whose measured time under load exceeds the
# default. Keyed by runner file name; the value is a FLOOR in seconds (the budget
# is max(default, value)), so -TimeoutSec can still only raise it. The runner's
# checks are untouched. doctests_v021: passes alone, ~1060 s under load (the default
# 600 s killed it as a TIMEOUT on a busy box). 1.42 int1 battery (2026-11-03): doctests_v021
# took 2016 s and fix_fixtures 577 s of 600 under load -- floors raised to ~1.5x / 2x those.
# 1.52.3 INT-FINAL (2026-11-22): run_lint_tests took 1135 s standalone at INT-W2b and 1423 s standalone
# (458/0) on the merged INT-FINAL build -- TIMEOUT at 1200 both in the -Jobs 4 battery and serially;
# floor raised to 2100 (~1.5x the measured standalone time).
$RunnerBudgetSec = @{ 'run_doctests_v021.ps1' = 3000; 'run_lint_tests.ps1' = 2100; 'run_fix_fixtures.ps1' = 1200; 'run_docregions_equivalence.ps1' = 2400; 'run_featuregen_tests.ps1' = 1500; 'run_dltester.ps1' = 14400; 'run_pipemod_paradox.ps1' = 1800 }
# run_featuregen_tests (v164 BATTFIX): builds FeatureGenTests + harvests the live plugin index; 794 s in the 1.63 INT
# battery (-Jobs, budget 1200) and 918 s on 2026-11-29 -> TIMEOUT at the serial 600 s default in 1.64 INT; floor 1500 s.
# run_pipemod_paradox (v167 COLLECTOR): C-MEM alone generates the 2,000,000-row table in 579 s (INT battery, serial), so the 600 s default timed out before the later steps; floor 1800 s.
# run_dltester (v167 TAILS167 R7): DLTester1 is 9082 tests, ~43 min serial; the runner shards it by category, 4 processes at once -> floor 2400 s; raised to 3600 s (60 min) by the 1.68 owner ruling after it timed out at 2400 s in the 1.67 battery.
# 1.69 INT-ROLL7: 3600 s killed the 1.68.3 run as well (battery-times.tsv 3600.7 s), so its results were lost; the full run is now the exe-mode run
# (P4 evidence, +41-51 % measured by GATE-B) -> floor 14400 s, a cap against a hang, not a target; lower it to ~1.5x the first measured run.
# run_docregions_equivalence: 14 engine runs per project over a copy of a real DB; measured standalone 2026-11-16
# 627 s for TableTools370P ALONE (DataCopy + YADF took the first ~550 s of the 600 s default) -> floor 2400 s.

# --- Run ------------------------------------------------------------------
$results = New-Object System.Collections.Generic.List[object]
$sw = [System.Diagnostics.Stopwatch]::StartNew()

# H01 growth guard hook: snapshot the watched TEMP work dirs now, compare at the end. The same rule as
# tests\dltester\common\DLT.TempGrowth.pas (which says what is watched and why); the DLTester twin
# DLT.T4cs1.BatteryTempGrowthGuard runs the lines between the two growth-net markers and compares both.
# growth-net begin
function Get-WatchedTempDirs {
  $roots = @('C:\TEMP', [IO.Path]::GetTempPath().TrimEnd('\')) | Select-Object -Unique
  foreach ($r in $roots) {
    if (Test-Path -LiteralPath $r) {
      Get-ChildItem -LiteralPath $r -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match '^(drag-lint-|draglint_|draglint-|drag_lint_|reparse_guard_|dl-)' -and $_.Name -notmatch '^(drag-lint-(hermetic|cache)|draglint_(firedacload|glyphdecode|checkunit|fixture_dcu)$)' } |
        ForEach-Object { $_.FullName }
    }
  }
}
# growth-net end
$growthBefore = @(Get-WatchedTempDirs)

# --- Progress heartbeat ----------------------------------------------------
# See -HeartbeatMin. Three pieces: a loud START banner, a periodic beat while a
# slow runner blocks the loop, and a loud END banner in the summary.
# 0.0, NOT 0. `[Math]::Max(0, 0.01)` binds the Max(int,int) overload and returns
# an Int32 0, which silently disabled the heartbeat for EVERY fractional
# interval while leaving the 10-minute default working perfectly. Found by
# run_battery_heartbeat_guard reporting beats=0; it would otherwise have shipped
# invisibly, because nothing but a test ever passes a fraction.
$script:HeartbeatEvery = [TimeSpan]::FromMinutes([Math]::Max(0.0, $HeartbeatMin))
$script:LastBeat       = [DateTime]::UtcNow
$script:BeatCount      = 0

function Write-BatteryBanner([string]$Title, [string]$Colour, [string[]]$Lines) {
  # A full-width rule on its own lines. The point is to be findable by EYE in a
  # scrollback of several hundred single-line runner results, so it must not
  # look like one of them.
  $bar = '=' * 78
  Write-Host ''
  Write-Host $bar -ForegroundColor $Colour
  Write-Host ("  {0}" -f $Title) -ForegroundColor $Colour
  foreach ($l in $Lines) { Write-Host ("  {0}" -f $l) -ForegroundColor $Colour }
  Write-Host $bar -ForegroundColor $Colour
  Write-Host ''
}

# Emit a beat if the interval has elapsed. $CurrentRel is the runner currently
# blocking, which is the single most useful fact when the console has been
# still for minutes -- "which one is it stuck on".
#
# Returns $true when it printed, so the SERIAL loop can re-draw the in-progress
# '[ n/N ] rel ... ' prefix it wrote with -NoNewline. Without that re-draw the
# eventual 'PASS (12.3s)' would land at the end of the heartbeat block instead
# of after its own runner's name.
function Test-BatteryHeartbeat([int]$Done, [int]$Total, [string]$CurrentRel, [double]$CurrentSec, [int]$Budget) {
  if ($script:HeartbeatEvery -le [TimeSpan]::Zero) { return $false }
  $now = [DateTime]::UtcNow
  if (($now - $script:LastBeat) -lt $script:HeartbeatEvery) { return $false }
  $script:LastBeat = $now
  $script:BeatCount++

  $elapsed = $sw.Elapsed
  # ETA from the MEAN of what has actually completed. Deliberately not printed
  # at all until something has completed: an ETA extrapolated from zero samples
  # is a fabricated number, and this repo's standing rule is that a reported
  # measurement must be one.
  $eta = 'n/a (no runner has completed yet)'
  if ($Done -gt 0) {
    $remain = [TimeSpan]::FromSeconds(($elapsed.TotalSeconds / $Done) * ($Total - $Done))
    $eta = '{0:N1} min remaining (est), finish ~{1:HH:mm}' -f `
             $remain.TotalMinutes, (Get-Date).Add($remain)
  }
  Write-BatteryBanner ("BATTERY STILL RUNNING -- heartbeat #{0}" -f $script:BeatCount) 'Yellow' @(
    ('elapsed   : {0:N1} min' -f $elapsed.TotalMinutes),
    ('progress  : {0} of {1} runners done, {2} remaining' -f $Done, $Total, ($Total - $Done)),
    ('running   : {0}  ({1:N0}s so far, budget {2}s)' -f $CurrentRel, $CurrentSec, $Budget),
    ('eta       : {0}' -f $eta),
    'This run is NOT finished. Do not type the next command yet.'
  )
  return $true
}

# One runner's execution, identical in both paths. Returns the result object.
# EXTRACTED, NOT DUPLICATED: a serial and a parallel copy of this would be two
# definitions of what "PASS" means, and this repo has been bitten by exactly
# that shape (ResolveIndexProfile deriving the platform default privately).
#
# HELD AS TEXT, not as a scriptblock, because `ForEach-Object -Parallel` REFUSES
# a scriptblock passed through `$using:` -- "Passed-in script block variables are
# not supported ... and can result in undefined behavior". Each side compiles it
# with [scriptblock]::Create, so there is still exactly one definition.
$RunOneText = @'
  param($FullName, $Rel, $LogDir, $RepoRoot, $TimeoutSec)

  $logFile = Join-Path $LogDir (($Rel -replace '[\\/]', '__') + '.log')
  $rsw = [System.Diagnostics.Stopwatch]::StartNew()
  $proc = Start-Process -FilePath 'pwsh' `
            -ArgumentList (@('-NoProfile', '-NonInteractive', '-File', $FullName) + $(if ((Get-Content -LiteralPath $FullName -Raw) -match '\[Parameter\(Mandatory\)\]\[string\]\$Exe\b') { @('-Exe', (Join-Path $RepoRoot 'src\cli\Win64\Debug\drag-lint.exe')) } else { @() })) `
            -WorkingDirectory $RepoRoot -PassThru `
            -RedirectStandardOutput $logFile -RedirectStandardError ($logFile + '.err') `
            -WindowStyle Hidden
  $state = ''
  $code  = $null
  if ($proc.WaitForExit($TimeoutSec * 1000)) {
    $code  = $proc.ExitCode
    $state = $(if ($code -eq 0) { 'PASS' } elseif ($code -eq 77) { 'SKIP' } else { 'FAIL' })
  } else {
    $state = 'TIMEOUT'
    # Kill the whole tree -- runners spawn drag-lint.exe children, and an
    # orphaned one holds a .sqlite lock that fails the NEXT runner too.
    try { $proc.Kill($true) } catch { }
  }
  $rsw.Stop()
  # 1.52.3 TESTS-ENV (c): drop the runner's drag-lint-*-<pid> work dir (3.4 GB library copy) even after a timeout kill.
  . (Join-Path $RepoRoot 'tests\autotest\lib\WorkDirCleanup.ps1'); $null = Remove-RunnerTempDirs $proc.Id
  [pscustomobject]@{
    Runner = $Rel; State = $state; ExitCode = $code
    Seconds = [math]::Round($rsw.Elapsed.TotalSeconds, 1); Log = $logFile; Budget = $TimeoutSec
  }
'@
$RunOne = [scriptblock]::Create($RunOneText)

# The START banner. Printed here rather than at the top of the file on purpose:
# everything above is enumeration and PRECONDITION checking, some of which exits
# (no runners selected -> exit 2; a missing rules\ dir -> a loud refusal). This
# is the last point at which "the battery is now actually executing runners" is
# a true statement.
Write-BatteryBanner 'BATTERY STARTED' 'Cyan' @(
  ('started   : {0:yyyy-MM-dd HH:mm:ss}' -f (Get-Date)),
  ('runners   : {0} to execute (of {1} found)' -f $kept.Count, $totalFound),
  ('mode      : {0}' -f $(if ($Jobs -gt 1) { "-Jobs $Jobs (parallel + serial quarantine)" } else { 'serial (-Jobs 1)' })),
  ('budget    : {0}s per runner' -f $effectiveTimeout),
  ('logs      : {0}' -f $LogDir),
  ('heartbeat : {0}' -f $(if ($script:HeartbeatEvery -gt [TimeSpan]::Zero) { "every $HeartbeatMin min while a runner blocks" } else { 'DISABLED (-HeartbeatMin 0)' })),
  'A full battery takes roughly half an hour. Long silences are NORMAL.'
)

if ($Jobs -gt 1) {
  # --- Parallel phase, then the quarantine serially -------------------------
  $parallelSet = @()
  $serialSet   = @()
  foreach ($r in $kept) {
    $why = SerialReason $r.FullName
    if ($why -ne '') { $serialSet += [pscustomobject]@{ File = $r; Why = $why } }
    else             { $parallelSet += $r }
  }

  Write-Host ''
  Write-Host ("=== -Jobs {0}: {1} concurrent, {2} quarantined serial ===" -f `
              $Jobs, $parallelSet.Count, $serialSet.Count) -ForegroundColor Cyan
  foreach ($s in $serialSet) {
    Write-Host ("      serial: {0,-56} {1}" -f (RelPath $s.File.FullName), $s.Why) -ForegroundColor DarkGray
  }
  Write-Host ''

  $bag = [System.Collections.Concurrent.ConcurrentBag[object]]::new()
  $parallelSet | ForEach-Object -ThrottleLimit $Jobs -Parallel {
    $res = & ([scriptblock]::Create($using:RunOneText)) `
             $_.FullName `
             ($_.FullName.Substring(($using:repoRoot).Length + 1).Replace('\', '/')) `
             $using:LogDir $using:repoRoot ([Math]::Max($using:effectiveTimeout, [int](($using:RunnerBudgetSec)[$_.Name])))
    ($using:bag).Add($res)
    $colour = @{ PASS = 'Green'; SKIP = 'Yellow'; FAIL = 'Red'; TIMEOUT = 'Magenta' }[$res.State]
    Write-Host ("  {0,-7} {1} ({2:N1}s)" -f $res.State, $res.Runner, $res.Seconds) -ForegroundColor $colour
  }
  foreach ($res in $bag) { $results.Add($res) }

  $j = 0
  foreach ($s in $serialSet) {
    $j++
    $rel = RelPath $s.File.FullName
    Write-Host ("[serial {0,2}/{1}] {2} ... " -f $j, $serialSet.Count, $rel) -NoNewline
    $res = & $RunOne $s.File.FullName $rel $LogDir $repoRoot ([Math]::Max($effectiveTimeout, [int]$RunnerBudgetSec[$s.File.Name]))
    $colour = @{ PASS = 'Green'; SKIP = 'Yellow'; FAIL = 'Red'; TIMEOUT = 'Magenta' }[$res.State]
    Write-Host ("{0} ({1:N1}s)" -f $res.State, $res.Seconds) -ForegroundColor $colour
    $results.Add($res)
  }

  # Order the report the way the serial path would, so two runs diff cleanly.
  $ordered = New-Object System.Collections.Generic.List[object]
  $byName  = @{}
  foreach ($res in $results) { $byName[$res.Runner] = $res }
  foreach ($r in $kept) {
    $rel = RelPath $r.FullName
    if ($byName.ContainsKey($rel)) { $ordered.Add($byName[$rel]) }
  }
  # A runner whose result never arrived is a DROPPED result, not a pass. Say so
  # loudly rather than letting the denominator quietly shrink -- "existence is
  # not sufficiency" has cost this repo twice.
  if ($ordered.Count -ne $kept.Count) {
    Write-Host ('  !! {0} runner(s) produced NO result under -Jobs {1}. This is a' -f `
                ($kept.Count - $ordered.Count), $Jobs) -ForegroundColor Red
    Write-Host '  !! driver defect, not a test failure. Re-run with -Jobs 1.' -ForegroundColor Red
    foreach ($r in $kept) {
      $rel = RelPath $r.FullName
      if (-not $byName.ContainsKey($rel)) {
        $ordered.Add([pscustomobject]@{
          Runner = $rel; State = 'FAIL'; ExitCode = $null; Seconds = 0
          Log = '(no result -- dropped by the parallel driver)'
        })
      }
    }
  }
  $results = $ordered
}
else {

$i = 0
foreach ($r in $kept) {
  $i++
  $rel = RelPath $r.FullName
  $logFile = Join-Path $LogDir (($rel -replace '[\\/]', '__') + '.log')
  Write-Host ("[{0,3}/{1}] {2} ... " -f $i, $kept.Count, $rel) -NoNewline

  $rsw = [System.Diagnostics.Stopwatch]::StartNew()
  # Each runner gets its own pwsh process so a crash/exit cannot take the
  # battery with it.
  #
  # CWD = the repo root, and that is the DELIBERATE WORST CASE, not just the
  # prior sweep's convention. From inside C:\Projects the engine's config walk-up
  # finds C:\Projects\.drag-lint.json and emits a '(loaded defaults from ...)'
  # line on stderr -- which is precisely what made run_manifest flake (~4 runs in
  # 40) until its captures were separated. Running from a neutral CWD would hide
  # that entire class of defect from the battery while leaving it live for every
  # developer and every IDE-side invocation, which run from inside the tree.
  #
  # This does NOT contradict tests\README.md's advice to Push-Location C:\TEMP
  # inside a runner: a runner pushes to a neutral CWD so that ITS OWN fixture
  # work is not perturbed by a stray drag-lint-lint.json, and it does so from a
  # known-hostile starting point. The driver supplies the hostility on purpose.
  # DO NOT "fix" this to C:\TEMP -- that would make the flake class invisible.
  $proc = Start-Process -FilePath 'pwsh' `
            -ArgumentList (@('-NoProfile', '-NonInteractive', '-File', $r.FullName) + $(if ((Get-Content -LiteralPath $r.FullName -Raw) -match '\[Parameter\(Mandatory\)\]\[string\]\$Exe\b') { @('-Exe', (Join-Path $repoRoot 'src\cli\Win64\Debug\drag-lint.exe')) } else { @() })) `
            -WorkingDirectory $repoRoot -PassThru `
            -RedirectStandardOutput $logFile -RedirectStandardError ($logFile + '.err') `
            -WindowStyle Hidden; $null = $proc.Handle

  $state = ''
  # POLLED wait, not a single blocking WaitForExit($TimeoutSec * 1000).
  #
  # The timeout semantics are deliberately IDENTICAL -- the budget is still
  # $TimeoutSec of wall clock measured from here, and a runner that outlives it
  # is still killed with its whole tree. The only thing the slices buy is a
  # chance to emit a heartbeat while a 261 s runner would otherwise hold the
  # console silent (see -HeartbeatMin).
  #
  # The deadline is computed ONCE and the remaining budget is re-derived from it
  # each pass, so the slices cannot accumulate drift into a longer effective
  # timeout the way `WaitForExit(1000)` in a counted loop would.
  $deadline = [DateTime]::UtcNow.AddSeconds([Math]::Max($TimeoutSec, [int]$RunnerBudgetSec[$r.Name]))
  $exited   = $false
  while ($true) {
    $remainMs = [int][Math]::Round(([DateTime]::UtcNow - $deadline).TotalMilliseconds * -1)
    if ($remainMs -le 0) { break }
    # 500 ms slices. Two wake-ups a second for the duration of a runner is
    # nothing next to the runner itself, and it keeps the beat responsive enough
    # that run_battery_heartbeat_guard can observe one in seconds rather than
    # needing a runner that outlives a whole slice.
    if ($proc.WaitForExit([Math]::Min($remainMs, 500))) { $exited = $true; break }
    if (Test-BatteryHeartbeat ($i - 1) $kept.Count $rel $rsw.Elapsed.TotalSeconds ([Math]::Max($TimeoutSec, [int]$RunnerBudgetSec[$r.Name]))) {
      # Re-draw the in-progress prefix the heartbeat interrupted, so this
      # runner's own PASS/FAIL still lands after its own name.
      Write-Host ("[{0,3}/{1}] {2} ... " -f $i, $kept.Count, $rel) -NoNewline
    }
  }
  if ($exited) {
    $code  = $proc.ExitCode
    $state = $(if ($code -eq 0) { 'PASS' } elseif ($code -eq 77) { 'SKIP' } else { 'FAIL' })
  } else {
    $state = 'TIMEOUT'
    $code  = $null
    # Kill the whole tree -- runners spawn drag-lint.exe children, and an
    # orphaned one holds a .sqlite lock that fails the NEXT runner too.
    try { $proc.Kill($true) } catch { }
  }
  $rsw.Stop()
  # 1.52.3 TESTS-ENV (c): same sweep as RunOne.
  . (Join-Path $repoRoot 'tests\autotest\lib\WorkDirCleanup.ps1'); $null = Remove-RunnerTempDirs $proc.Id

  $colour = @{ PASS = 'Green'; SKIP = 'Yellow'; FAIL = 'Red'; TIMEOUT = 'Magenta' }[$state]
  Write-Host ("{0} ({1:N1}s)" -f $state, $rsw.Elapsed.TotalSeconds) -ForegroundColor $colour

  $results.Add([pscustomobject]@{
    Runner = $rel; State = $state; ExitCode = $code
    Seconds = [math]::Round($rsw.Elapsed.TotalSeconds, 1); Log = $logFile
    Budget = [Math]::Max($TimeoutSec, [int]$RunnerBudgetSec[$r.Name])
  })
}

}
$sw.Stop()

# --- Report ---------------------------------------------------------------
$pass    = @($results | Where-Object State -eq 'PASS').Count
$fail    = @($results | Where-Object State -eq 'FAIL')
$timeout = @($results | Where-Object State -eq 'TIMEOUT')
# SKIP (exit 77, 2026-10-07): the runner ran, nothing it checked failed, but a
# check it OWNS could not run here -- today only the ORACLE-DIFF checks of
# tests\preprocess, without node or the in-repo JS oracle. Counted apart from
# PASS on purpose: a skipped comparison is not a passed one.
$skip    = @($results | Where-Object State -eq 'SKIP')

Write-Host ''
Write-Host '=== battery summary ===' -ForegroundColor Cyan
Write-Host ("  {0} pass / {1} skip / {2} fail / {3} timeout out of {4} executed  (of {5} found)" -f `
            $pass, $skip.Count, $fail.Count, $timeout.Count, $results.Count, $totalFound)
# K41: the denominator above is a property of THIS tree. Repeated here because a
# report quotes the tail, not the header -- the same reason the narrowing banner
# is repeated below.
Write-Host ("  counted in: {0}  @ {1} ({2}){3}" -f `
            $repoRoot, $(if ($gitHead) { $gitHead } else { '(git unavailable)' }), $gitDirty, `
            $(if ($untrackedRunners.Count -gt 0) { "  -- INCLUDING $($untrackedRunners.Count) UNTRACKED runner(s)" } else { '' })) `
           -ForegroundColor $(if ($untrackedRunners.Count -gt 0) { 'Yellow' } else { 'Cyan' })
Write-Host ("  wall clock: {0:N1} min" -f $sw.Elapsed.TotalMinutes)
# Repeat the narrowing banner in the SUMMARY. A report usually quotes the tail,
# not the header, so a banner that only appears at the top is a banner a narrowed
# run can be reported without.
if ($Exclude.Count -gt 0 -or $Include.Count -gt 0) {
  Write-Host ''
  Write-Host '  *** NARROWED RUN -- this is NOT the full battery. Do not report it as one. ***' -ForegroundColor Yellow
  if ($Exclude.Count -gt 0) { Write-Host ("      -Exclude: {0}" -f ($Exclude -join ', ')) -ForegroundColor Yellow }
  if ($Include.Count -gt 0) { Write-Host ("      -Include: {0}" -f ($Include -join ', ')) -ForegroundColor Yellow }
}

if ($fail.Count -gt 0) {
  Write-Host ''
  Write-Host '  FAIL:' -ForegroundColor Red
  foreach ($f in $fail) { Write-Host ("    {0}  (exit {1})" -f $f.Runner, $f.ExitCode) -ForegroundColor Red }
}
if ($skip.Count -gt 0) {
  Write-Host ''
  Write-Host '  SKIP (exit 77 -- the reason is the runner''s last SKIP: line):' -ForegroundColor Yellow
  foreach ($k in $skip) {
    $why = @(Get-Content -LiteralPath $k.Log -ErrorAction SilentlyContinue | Where-Object { $_ -match '^SKIP:' }) | Select-Object -Last 1
    Write-Host ("    {0}  {1}" -f $k.Runner, $(if ($why) { $why } else { '(no SKIP: line in the log)' })) -ForegroundColor Yellow
  }
}
if ($timeout.Count -gt 0) {
  Write-Host ''
  # Per-runner EFFECTIVE budget (scaled by -Jobs, floored by RunnerBudgetSec), not the base -TimeoutSec.
  Write-Host '  TIMEOUT:' -ForegroundColor Magenta
  foreach ($t in $timeout) { Write-Host ("    {0}  (budget {1}s)" -f $t.Runner, $t.Budget) -ForegroundColor Magenta }
}

$csv = Join-Path $LogDir 'results.csv'
$results | Export-Csv -NoTypeInformation -Encoding utf8 -Path $csv
Write-Host ''
Write-Host ("  results: {0}" -f $csv)

# The END banner -- the counterpart to BATTERY STARTED, and the actual answer to
# "is it finished?". It is the LAST thing printed, so it is what a returning
# reader sees at the bottom of the scrollback, and it states the verdict in a
# word rather than leaving it to be inferred from three counts.
$grown = @(Get-WatchedTempDirs | Where-Object { $growthBefore -notcontains $_ })
$growthOk = ($grown.Count -eq 0)
if ($growthOk) { Write-Host 'TEMP GROWTH GUARD: PASS (no new work dirs)' }
else {
  Write-Host "TEMP GROWTH GUARD: FAIL -- $($grown.Count) new work dir(s) left behind:"
  $grown | ForEach-Object { Write-Host "  $_" }
}
$green = ($fail.Count -eq 0 -and $timeout.Count -eq 0 -and $growthOk)
# 1.66 DTEST-HYG (PLAN-dltester-temp-hygiene-and-progress section 2): one line per runner into the
# results.tsv every DLTester writes, framed by RUN-START / RUN-END, so one file answers "what failed".
. (Join-Path $repoRoot 'tests\autotest\lib\ResultsTsv.ps1')
$tsvRun = 'battery-{0:yyyyMMdd-HHmmss}-{1}' -f (Get-Date).Add(-$sw.Elapsed), $PID
$tsvLines = @(Format-ResultsTsvLine (Get-Date).Add(-$sw.Elapsed) $tsvRun 'run_battery.ps1' '-' 'RUN-START' '-' 0 ('total={0} pid={1}' -f $results.Count, $PID))
foreach ($r in $results) {
  $o = @{ PASS = 'PASS'; SKIP = 'SKIP' }[$r.State]; if (-not $o) { $o = 'FAIL' }
  $area = (Split-Path -Parent $r.Runner) -replace '^tests[\\/]', ''; if (-not $area) { $area = '-' }
  $tsvLines += Format-ResultsTsvLine (Get-Date) $tsvRun 'run_battery.ps1' $area $r.Runner $o ([long]($r.Seconds * 1000)) ($(if ($o -eq 'PASS') { '' } else { '{0} exit={1} log={2}' -f $r.State, $r.ExitCode, $r.Log }))
}
$tsvMs = $sw.ElapsedMilliseconds
$tsvLines += Format-ResultsTsvLine (Get-Date) $tsvRun 'run_battery.ps1' '-' 'RUN-END' '-' $tsvMs ('total={0} pass={1} fail={2} skip={3} ms={4} exit={5}' -f $results.Count, $pass, ($fail.Count + $timeout.Count), $skip.Count, $tsvMs, $(if ($green) { 0 } else { 1 }))
$null = Add-ResultsTsvLines $tsvLines
Write-BatteryBanner `
  $(if (-not $green) { 'BATTERY FINISHED -- RED' } elseif ($skip.Count -gt 0) { "BATTERY FINISHED -- GREEN, $($skip.Count) SKIPPED" } else { 'BATTERY FINISHED -- ALL GREEN' }) `
  $(if ($green) { 'Green' } else { 'Red' }) `
  @(
    ('finished  : {0:yyyy-MM-dd HH:mm:ss}' -f (Get-Date)),
    ('result    : {0} pass / {1} skip / {2} fail / {3} timeout of {4} executed' -f $pass, $skip.Count, $fail.Count, $timeout.Count, $results.Count),
    ('wall clock: {0:N1} min' -f $sw.Elapsed.TotalMinutes),
    ('results   : {0}' -f $csv),
    ('tier      : {0}; skipped by tier: {1}{2}' -f $tierLabel, $tierSkipped, $(if ($tierUnlisted.Count -gt 0) { "; UNLISTED (ran anyway): $($tierUnlisted.Count)" } else { '' })),
    $(if ($Exclude.Count -gt 0 -or $Include.Count -gt 0) { 'NARROWED RUN -- this is NOT the full battery.' } elseif ($tierActive) { "Tier $Tier -- the $(if ($Tier -eq 'release') { 'weekly' } else { 'release' }) tier was not run; -Tier all is the whole battery." } else { 'Full battery -- no -Include/-Exclude narrowing.' }),
    'The run is over. It is safe to type the next command.'
  )

exit $(if ($green) { 0 } else { 1 })
