<#
  run_docdrift_fix_removal.ps1 -- `--fix --apply` must repair a doc-drift finding
  whose correct repair is a DELETION, not only one that is a rewrite.

  THE DEFECT THIS PINS (fixed 2026-08-25). FinalizeAndOutput counted one fix per
  repaired span by counting tekInsertLines edits, on the stated premise that
  "BuildFor emits a delete+insert PAIR per span". That holds for a REWRITE and
  fails for a REMOVAL: when the fresh render has no facts at all, BuildFor emits
  a DELETE ALONE. Zero inserts left FixCount at 0 -- and the apply is gated on
  `FixCount > 0`, so the edit was built, added to the edit list, and then never
  written, while the summary said

      autofix: no fixable findings (of 2 finding(s))

  which is false in both halves: the finding IS fixable and a repair HAD been
  produced. Under DRAGLINT_FIXDOC_TRACE the same run printed
  `FIXDOC OK 1 edit(s)` next to an untouched file, which is what finally located
  it. Silent, and it looks exactly like "the fixer does not support this rule".


  GHOST UNITS CHANGED 2026-09-02, and the reason matters more than the change.
  Both ghosts used to read `Nobody.Nowhere (nowhere.pas)` -- a unit in NEITHER
  database. Since the doc-drift fixability fix, a stored entry naming a unit the
  index does not hold is deliberately NOT auto-fixed: the index cannot vouch for
  its absence, and deleting it is how DataCopy's 43 findings were destroying
  true test-caller facts. So the old ghosts stopped being fixable and every
  assertion here went red.

  What this suite pins is FIXCOUNT ACCOUNTING for a DELETE-alone versus a
  rewrite. WHERE the ghost lives is incidental to that, so the ghosts now name
  their own units -- `uLone.Nobody (uLone.pas)` and `uPair.Nobody (uPair.pas)`.
  Each unit IS in its database, so the absence is vouchable and fixable, while
  the delete-alone shape (uLone has no callers, so the fresh render is empty) is
  preserved exactly. The guard was repointed, not weakened.

  THE TWO SHAPES MUST BE IN SEPARATE RUNS, AND THAT IS THE WHOLE TRICK.
  The first version of this suite put both in ONE lint-all run and PASSED against
  the unfixed build -- worthless as a guard. The rewrite's insert pushed FixCount
  to 1, which opened the `FixCount > 0` apply gate, and the removal edit was
  already in the same Edits array and got written as a passenger. The bug only
  bites when EVERY repair in a run is a removal. So each shape gets its own index
  and its own run:

    uLone.pas   TLone.Solo   -- public, NOBODY calls it, empty body. The fresh
                                render is EMPTY, so the repair is `delete lines
                                N..M` with no insert. This is the case that was
                                broken.
    uPair.pas   TPair.Ping   -- called by Drive in the same unit, so the fresh
                                render is NON-empty and the repair is the
                                ordinary delete+insert PAIR.

  The rewrite case is the regression guard on the fix itself: the new count is
  (inserts + unpaired deletes), so a bug there would either stop counting
  rewrites or start double-counting them. Asserting only the removal would let a
  "count every edit" change pass while inflating every rewrite to 2.

  Both blocks are hand-written to name a caller that cannot exist, so both are
  genuinely stale and neither depends on cross-DB behaviour.

  Run from a NEUTRAL CWD (C:\TEMP), pwsh 7.
#>
[CmdletBinding()]
param([string]$Exe = '')
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
try {

$ErrorActionPreference = 'Stop'; $fail = $false
function Check($n,$ok,$d){ Write-Host ("[{0}] {1}" -f (@('FAIL','PASS')[[int]$ok]),$n) -ForegroundColor (@('Red','Green')[[int]$ok]); if(-not $ok){ if($d){Write-Host "      $d" -ForegroundColor DarkGray}; $script:fail=$true } }

$exePath = (Resolve-Path $Exe).Path
$scratch = Join-Path C:\TEMP "draglint_ddfix_removal_$PID"
if (Test-Path $scratch) { Remove-Item $scratch -Recurse -Force }
New-Item -ItemType Directory -Path $scratch | Out-Null

function Write-Ascii($p,$t) {
  [System.IO.File]::WriteAllText($p, (($t -replace "`r`n","`n") -replace "`n","`r`n"),
    (New-Object System.Text.UTF8Encoding($false)))
}

New-Item -ItemType Directory -Path (Join-Path $scratch 'lone') | Out-Null
New-Item -ItemType Directory -Path (Join-Path $scratch 'pair') | Out-Null

# --- REMOVAL case: no caller, empty body -> the fresh render has no facts -----
# ALONE in its own index, so this run's ONLY repair is a deletion.
Write-Ascii (Join-Path $scratch 'lone\uLone.pas') @'
unit uLone;

interface

type
  TLone = class
  public
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: uLone.Nobody (uLone.pas)</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Solo;
  end;

implementation

procedure TLone.Solo;
begin
end;

end.
'@

# --- REWRITE case: a real caller, so the render is non-empty ------------------
Write-Ascii (Join-Path $scratch 'pair\uPair.pas') @'
unit uPair;

interface

type
  TPair = class
  public
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: uPair.Nobody (uPair.pas)</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Ping;
  end;

procedure Drive;

implementation

procedure TPair.Ping;
begin
end;

procedure Drive;
var
  P: TPair;
begin
  P := TPair.Create;
  P.Ping;
  P.Free;
end;

end.
'@

$loneDir = Join-Path $scratch 'lone'
$pairDir = Join-Path $scratch 'pair'
$lone    = Join-Path $loneDir 'uLone.pas'
$pair    = Join-Path $pairDir 'uPair.pas'
$loneDb  = Join-Path $scratch 'lone.sqlite'
$pairDb  = Join-Path $scratch 'pair.sqlite'

Push-Location C:\TEMP
try {
  & { $ErrorActionPreference = 'Continue'; & $exePath index $loneDir --db $loneDb 2>&1 | ForEach-Object { "$_" } } | Out-Null
  & { $ErrorActionPreference = 'Continue'; & $exePath index $pairDir --db $pairDb 2>&1 | ForEach-Object { "$_" } } | Out-Null

  # SANITY: each block is genuinely reported as drifted before any fix. Without
  # this, everything below is satisfied by an engine that reports nothing.
  $repL = (& { $ErrorActionPreference = 'Continue'; & $exePath lint-all --db $loneDb --quiet 2>&1 | ForEach-Object { "$_" } } | Out-String)
  $repP = (& { $ErrorActionPreference = 'Continue'; & $exePath lint-all --db $pairDb --quiet 2>&1 | ForEach-Object { "$_" } } | Out-String)
  Check 'SANITY: the removal-case block is reported as doc-drift' ($repL -match 'doc-drift|doc-engine-refresh') $repL
  Check 'SANITY: the rewrite-case block is reported as doc-drift' ($repP -match 'doc-drift|doc-engine-refresh') $repP

  # === THE DEFECT: a run whose ONLY repair is a DELETION ===================
  # 1.52 BK-GATE B23 (owner ruling 2026-11-18): lint/lint-all --fix --apply --db on a unit no project builds is REFUSED (no-project); this fixture is a loose dir index, so it opts out with --no-compile-gate.
  $outL = (& { $ErrorActionPreference = 'Continue'; & $exePath lint-all --db $loneDb --fix --apply --no-compile-gate 2>&1 | ForEach-Object { "$_" } } | Out-String)
  Check 'REMOVAL run does NOT report "no fixable findings"' `
        ($outL -notmatch 'no fixable findings') `
        (($outL -split "`r?`n" | Where-Object { $_ -match 'autofix' }) -join ' / ')
  Check 'REMOVAL run reports edits APPLIED' `
        ($outL -match 'autofix: applied \d+ edit') `
        (($outL -split "`r?`n" | Where-Object { $_ -match 'autofix' }) -join ' / ')
  Check 'REMOVAL: the unaccountable block is actually deleted from the file' `
        (-not ((Get-Content $lone -Raw) -match '\.Nobody')) `
        (Get-Content $lone -Raw)

  # === REGRESSION GUARD on the fix itself: the ordinary rewrite still works =
  # The new count is (inserts + unpaired deletes). A bug there would either stop
  # counting rewrites or double-count them, and this is what would notice.
  # 1.52 BK-GATE B23 (owner ruling 2026-11-18): lint/lint-all --fix --apply --db on a unit no project builds is REFUSED (no-project); this fixture is a loose dir index, so it opts out with --no-compile-gate.
  $outP = (& { $ErrorActionPreference = 'Continue'; & $exePath lint-all --db $pairDb --fix --apply --no-compile-gate 2>&1 | ForEach-Object { "$_" } } | Out-String)
  Check 'REWRITE run still applies its repair' `
        ($outP -match 'autofix: applied \d+ edit') `
        (($outP -split "`r?`n" | Where-Object { $_ -match 'autofix' }) -join ' / ')
  $pairTxt = (Get-Content $pair -Raw)
  Check 'REWRITE: the stale caller is replaced by the real one' `
        (($pairTxt -notmatch '\.Nobody') -and ($pairTxt -match 'uPair\.Drive')) `
        $pairTxt

  # === CONVERGENCE =========================================================
  # Reindex first: doc-drift's population comes from ListDocumentedSymbols, i.e.
  # the INDEX, and the source has just changed under it. A repair that merely
  # swapped one stale block for another would surface here as drift that never
  # clears.
  & { $ErrorActionPreference = 'Continue'; & $exePath index $loneDir --db $loneDb 2>&1 | ForEach-Object { "$_" } } | Out-Null
  & { $ErrorActionPreference = 'Continue'; & $exePath index $pairDir --db $pairDb 2>&1 | ForEach-Object { "$_" } } | Out-Null
  $afterL = (& { $ErrorActionPreference = 'Continue'; & $exePath lint-all --db $loneDb --quiet 2>&1 | ForEach-Object { "$_" } } | Out-String)
  $afterP = (& { $ErrorActionPreference = 'Continue'; & $exePath lint-all --db $pairDb --quiet 2>&1 | ForEach-Object { "$_" } } | Out-String)
  Check 'CONVERGENCE: no doc-drift remains in either file after reindex' `
        (($afterL -notmatch 'doc-drift|doc-engine-refresh') -and ($afterP -notmatch 'doc-drift|doc-engine-refresh')) `
        ((($afterL + $afterP) -split "`r?`n" | Where-Object { $_ -match 'doc-drift|doc-engine-refresh' }) -join ' / ')
} finally { Pop-Location }

if($fail){ Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
} finally {
  # D23: this run's scratch is $PID-suffixed; remove it so per-run folders do not pile up in TEMP.
  foreach ($d23 in @((Join-Path C:\TEMP "draglint_ddfix_removal_$PID"))) { if (Test-Path -LiteralPath $d23) { Remove-Item -LiteralPath $d23 -Recurse -Force -ErrorAction SilentlyContinue } }
}
