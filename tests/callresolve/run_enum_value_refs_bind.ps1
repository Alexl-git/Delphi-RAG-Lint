<#
  run_enum_value_refs_bind.ps1 -- ENUM-VALUE references bind
  (docs\INBOX-enum-value-refs-never-bound.md; spec
  docs\superpowers\specs\2026-09-23-enum-value-ref-binding.md).

  ############################################################################
  # THIS GUARD IS COMMITTED **RED**, ON PURPOSE.                             #
  #                                                                          #
  # It was written and committed BEFORE any engine code existed (plan task   #
  # 2 of 9), so that tasks 3-8 are graded against checks nobody could tune   #
  # to the implementation after the fact. On the engine it was committed     #
  # against -- drag-lint 1.16.0-alpha, extractor 1.17.0-alpha, resolver      #
  # **1.5.1-alpha** -- the measured result is:                               #
  #                                                                          #
  #     PASS  1, 2, 6, 7, 8, 10          FAIL  3, 4, 5, 9, 11, 12, 13, 14    #
  #                                                                          #
  # Any OTHER pattern on 1.5.1-alpha means THIS FIXTURE is broken, not the   #
  # engine. Fix the fixture; never relax a check to match what you saw.      #
  #                                                                          #
  # Check 14 was ADDED after the branch was reviewed (fix wave, 2026-09-23)  #
  # and so was never run on 1.5.1-alpha. Its FAIL above is DERIVED, by the   #
  # same argument the header already records for check 13: the whole         #
  # `enum-values:` log line does not exist on 1.5.1-alpha, so a check that   #
  # reads its counters cannot pass there. It is a SEPARATE check rather      #
  # than more assertions inside check 6 precisely so that every existing     #
  # check keeps the 1.5.1-alpha verdict it was actually measured with --     #
  # folding it into check 6 would have turned that measured PASS into a      #
  # FAIL and made the pinned pattern above a claim nobody could check.       #
  ############################################################################

  THE DEFECT. An enum value is referenced bare (`cmdDelta`) or qualified
  (`TCmd.cmdDelta` / `uEnumDecl.cmdDelta`). The bare form is indexed as a
  `read` ref; the qualified form as a `member-access` ref. Neither ever
  acquires a `refs.symbol_id`:

    * the resolve pass streams exactly `kind = 'call' OR kind = 'member-access'`
      (Storage.SQLite.pas:11737-11740), so a `read` ref never reaches
      ResolveOne at all;
    * a `member-access` ref that DOES reach it types its receiver to the enum,
      finds no routine and no property/field (MEMBER_KINDS = [skProperty,
      skField], CallResolver.pas:1743) and falls out unbound.

  So `find-callers --name cmdDelta --resolved` answers 0, FindReferencesTo is
  empty for every enum value, and the charts workstream's cross-process edge
  has to be recovered by a `name_text` string match -- the mechanism
  C:\Projects\CLAUDE.md names as the cause of the 2026-08-13 YADF incident.

  THE OWNER'S RULINGS (2026-09-23), both binding on this guard:
    R-A  **YES** -- `find-callers --resolved` reports an enum-value READ as a
         caller, with `mode = read`, exactly as the 2026-09-16 property ruling
         made a property read a reported caller. Check 9 asserts it.
    R-B  **ACCEPTED** -- the one-time autodoc `Called from:` churn on enum
         values that follows from R-A. Bound sites render PLAIN, never with
         ` ?`. Check 10 asserts the outcome (no double listing); this guard
         never runs `document --apply`, so it triggers none of that churn.
         NOTE, from ruling R9 below: R-B's premise looks WRONG on this
         fixture. The verb is `Used by:`, sites already render plain with no
         ` ?`, and the list comes from an UNGATED name bucket -- so on this
         evidence the enum-value doc render does not change at all and there
         may be no churn to accept. Not settled here; task 6 should measure
         it on real corpus data and tell the owner.
  (Also ruled: rule-0 duplicate collapse ships NOW -- check 13.)

  CHECK -> TASK MAP. Which task is expected to turn each check green:

    check  1  index health ................................. green already
    check  2  ROUTINE CONTROL ............................... green already
    check  3  A1-A5 bare reads bind ........................ task 4
    check  4  B1/B2 qualified (Shape B) bind ............... task 4
    check  5  pvHidden: own-file implementation enum ....... task 4
    check  6  N2-N4 stay NULL, N1 never binds the enum (POSITIVE CONTROL)
    check  7  invariants: no enum in call_edges/member_accesses . green already
    check  8  E1 fence: complement universe untouched ...... green already
    check  9  R-A: find-callers --resolved reports reads ... task 6
    check 10  doc: "Used by:" lists UseIt ONCE (REGRESSION) . green already
    check 11  lint-tree: stale-interface-reference ......... **task 8 (LAST)**
              (AMENDED at task 8, see below)
    check 12  E5: scoped pass NULLs its own universe ....... task 4
    check 13  rule 0: pinned INERT (collapsed = 0, R12) .... task 4
    check 14  declines pinned BY REASON (R2 / R3) .......... fix wave (task 9)

  **Task 8 is the last check to go green** -- it wires `enum_value` into
  LintTree.IsRoutineKind, which the prior art (INBOX-property-refs-never-
  resolve) requires be done LAST, after the resolver binding is proven.

  **CHECK 11 WAS AMENDED WHEN THE GATE WAS WIDENED (task 8, 2026-09-23).**
  Recorded here because the header and the map are what a reader reads first,
  and the amendment happened five hundred lines below them.
  As committed, check 11 counted ONE class of finding. With `enum_value`
  admitted it read `n=5 expected=4`, and the fifth finding was real, not
  leakage: dropping `cmdLoad` shifts every LATER member's ordinal, so
  `cmdDelta` goes 1 -> 0 and its one bound site (A2) reports a CHANGED
  declaration alongside the four REMOVED ones. The check now asserts, in
  addition to what it always did: that the removals are counted AND each names
  `cmdLoad`; that the ordinal-shift finding is present exactly once and names
  `cmdDelta`; that nothing else leaked in (total == removed + changed, every
  finding `stale-interface-reference`); that the JSON still HAS a
  `not_reportable` key; and that `enum_value` is gone from it.
  It was made MORE discriminating, never relaxed to absorb the fifth row.
  (2026-09-23, task 9: the ordinal-shift finding's MESSAGE was corrected --
  a changed enum declaration does not stop the reference compiling, so it no
  longer says it does. The check matches on `has changed the declaration`,
  which is the verb and is unchanged.)

  THE POSITIVE CONTROLS -- do not weaken these, they are what makes the rest
  of the guard mean anything:

    * **Check 6 is the control AGAINST A HARD-WIRED NAME JOIN.** N1-N4 must
      stay NULL forever. If someone "fixes" the binding by joining on
      `name_text` alone, then N2 (a LOCAL spelled like an enum value), N3 (a
      unit CONST spelled like one) and N4 (TWO visible candidates) all bind
      wrongly and check 6 turns red. That is the entire reason those four
      sites exist in the fixture. (Since resolver 1.8.0-alpha, D13, the N1
      WRITE binds to the local it assigns; the check now pins that it binds to
      the local and never to the enum value.)
    * **Check 2 is the control on the FIXTURE.** The routine `DoWork` resolves
      today and must resolve in every later task. If check 2 ever reddens, the
      fixture broke, not the engine -- stop and fix the fixture.
    * **Check 13's MECHANISM assertion is a PINNED MEASUREMENT -- owner ruling
      R12, 2026-09-23 -- and it asserts `collapsed = 0`, not `>= 1`.** Fixture
      B holds two content-identical copies of `uEnumDecl.pas`, so `cmdLoad` has
      two `enum_value` rows with the SAME qualified_name and the SAME
      (start_line, end_line) -- the library-twin shape. The assertion was
      originally written as `collapsed >= 1`, on the assumption that the twins
      would meet as two candidates and rule 0 would fold them.

      THEY CANNOT MEET, AND THAT IS A PROPERTY OF THE ENGINE, NOT OF THIS
      FIXTURE. Two twins share a qualified_name, which implies they share a
      unit name; `unit_uses` resolves a unit name to exactly ONE
      `target_file_id`; and R1 visibility is built from those resolved edges
      (`GetUnitScopeEdges` -> `CandInScope`). So at most one twin is ever
      visible to a given ref, `Visible` never reaches length 2, and
      `CollapseIdenticalEnumCopies` returns at its `Length(AVisible) < 2`
      guard. Measured on `library-Win64`, the only database in the corpus with
      duplicate `enum_value` groups (6, from task 1): all six are
      `Web.WebReq.TRequestNotification.*`, twinned across file 4771
      (`...\source\Internet\Web.WebReq.pas`) and 5883
      (`...\source\data\dsnap\Web.WebReq.pas`); ZERO files carry `unit_uses`
      edges to both twins, and twin 4771 is referenced by nothing at all.
      **Rule 0 is measured INERT on real data, not defeated by this fixture.**

      So the assertion is inverted into a control that can still fail: if
      `collapsed` is ever non-zero, the visibility model or unit-name
      resolution has CHANGED and rule 0 has become reachable. That is a SIGNAL
      TO RE-EVALUATE rule 0 -- read the counters, decide whether it is still
      wanted -- and it is NOT a regression. Do not "fix" it by editing this
      number back; find out what changed first.

      Rule 0 is NOT removed. Owner ruling 4 said build it now, and removing it
      on this evidence is the owner's call; the counters on the `enum-values:`
      line are the audit that ruling asked for.

      The OUTCOME assertion (A1 binds despite the duplicate) stays as it was,
      and the `enum-values:` line must still be PRESENT -- that log line does
      not exist on 1.5.1-alpha, it lands in task 4, and its absence is what
      keeps check 13 red on the engine this file was committed against.
    * **Check 7 is the invariant fence.** `call_edges` stays ROUTINE-ONLY; since 149 RB2
      item 4 an enum binding is `refs.symbol_id` + a member_accesses row (mode read, no
      accessor) and nothing else (spec U3 as amended by the 149 row).

  EXECUTION ORDER -- **owner ruling R2, 2026-09-23, binding on this file.**
  The 1-13 numbering above is a LISTING order, not an execution order. This
  guard runs:

      1, 2, 7, 8, 3, 4, 5, 6, 14, 9, 10, 11, 13, **12 LAST**

  because **check 12 deliberately MUTATES fixture A** (it rewrites
  uEnumDecl2.pas to add `const cmdLoad = 9;` to its interface, then
  re-indexes), and that mutation changes A5's expected state from BOUND to
  NULL. Every check that asserts the UNMUTATED state -- 3, 4, 5, 6, 9, 10, 11
  and 14 -- must therefore run before it. Check 14 reads the counters printed
  by the FIRST (check-1) index of fixture A, which is the unmutated one. Check 13 uses fixture B, a separate
  project and a separate database, so it is unaffected and sits wherever is
  convenient. The mutation point carries this note again in situ, and the
  guard prints its summary IN THE ORDER IT RAN, not in numeric order, so a
  reader can see the ordering was honoured. If this is ever reordered so that
  12 is not last, the guard reports a false GREEN or a false RED on A5 -- the
  "guard incapable of failing" class this repository has a recorded history
  of (tests\autotest, feedback_a_guard_can_be_incapable_of_failing).

  CHECK 12 GOT A SCOPED RUN -- no fallback was needed. Measured 2026-09-23 on
  1.5.1-alpha: the incremental re-index of the 4-file fixture A after the
  uEnumDecl2 edit printed `resolve: calls  starting SCOPED pass over 1 changed
  file(s)`. (The FIRST index of a database is always WHOLE-DB -- "this run
  rewrote more than one file in three" -- which is why check 12 re-indexes an
  already-built DB rather than building one.) The brief's documented fallback
  (assert the NULL-universe statement in ResolveEnumValueRefs' source, a
  WEAKER control) was therefore NOT taken, and must not be substituted while
  the scoped run keeps working.

  NO FIXTURE LINE NUMBER IS HARD-CODED. Every site is located at run time by
  the `{ A1 bind }`-style comment anchor in the fixture text this script just
  wrote (see `LineOf`, which FAILS LOUD if an anchor is not unique). A guard
  pinned to a literal line number silently stops testing what it names the
  moment the fixture is edited.

  ##########################################################################
  # CHECK 10 IS A GREEN-TODAY **REGRESSION GUARD**, NOT FEATURE EVIDENCE.  #
  # It is GREEN on 1.5.1-alpha and must stay green. It proves NOTHING      #
  # about whether enum-value binding works, and NO LATER TASK MAY CITE IT  #
  # AS SUCH. Checks 3, 4, 5, 9, 12 and 13 are the feature evidence.        #
  ##########################################################################

  This check was specified twice and was wrong both times. The corrections
  are recorded here because THE PLAN AND THE SPEC STILL DISAGREE WITH THIS
  FILE, and a later reader must be able to see that the disagreement was
  deliberate and what evidence settled it.

  **Owner ruling R6 (superseded in part by R9).** The spec's surface table
  and the task brief both said `Called from:`. Wrong: Doc.Facts.pas:561-568
  -- RenderFactsBlock picks the verb via CanBeCallTarget, a callable reads
  "Called from:" and everything else reads "Used by:". CanBeCallTarget
  (enum_value) is False and spec U3 / plan ruling 2 freeze it, so an enum
  value renders **`Used by:`**. Relabelled.

  **Owner ruling R9, 2026-09-23 -- THE SPEC'S PREMISE FOR THIS CHECK IS
  FACTUALLY FALSE, and no version of check 10 can detect the binding.**
  Spec line 384 describes today's state as "name-bucket entries with ` ?`".
  Measured on 1.5.1-alpha, 2026-09-23, dry `document --qname`:

    uEnumDecl.TCmd.cmdLoad   -> Used by: uEnumBoth.Both, uEnumUse.UseIt
    uEnumDecl.TCmd.cmdShadow -> Used by: uEnumUse.UseIt
    uEnumDecl.TCmd.cmdDelta  -> Used by: uEnumBoth.Both, uEnumUse.UseIt

  **Zero ` ?` entries.** One plain `Used by:` line each. The mechanism:
  Doc.Facts.pas computes `NameUnambiguous := (not CanBeCallTarget(ASym.Kind))
  or (Distinct.Count > 0)`, unconditionally True for a non-callable kind, so
  `FindUnresolvedNameCallers` -- a pure `name_text` match -- runs **UNGATED**
  for every enum value, whatever the bound-ref bucket found.
  Doc.Facts.pas:1451-1459 says that is deliberate and permanent; the plan
  says the same at its line 692. Consequences, both binding here:

    * An enum value's doc render is **not observably changed by this
      feature at all**. The plan's check-10 row ("RED today, green in 6")
      was derived from the false premise and is CORRECTED to "green today,
      stays green".
    * An earlier round of this guard asserted that `cmdShadow` would list
      nothing and that `cmdDelta` would stop naming `uEnumBoth.Both`. Both
      are UNSATISFIABLE by any task 3-8 implementation, because the name
      bucket that supplies those entries is never gated off. Removed under
      R9. Gating it is real unplanned code that would change doc output
      across every corpus; it is the OWNER'S call, escalated separately,
      and MUST NOT be built to make this check go green.

  **What is left, and why it is still worth running.** The dedupe assertion
  is TRIVIAL today -- one bucket feeds the list, so `uEnumUse.UseIt` cannot
  appear twice. It becomes NON-TRIVIAL at task 6, when `FindResolvedCallers`
  grows its value arm and `UseIt` is present in BOTH the resolved bucket and
  the ungated name bucket. If task 6's arm causes double-listing, check 10
  catches it. That is a real risk created by task 6 and worth a guard -- as a
  REGRESSION guard, which is all it is.

  FIXTURE A (four units, one scratch project):
    uEnumDecl.pas   TCmd = (cmdLoad, cmdDelta, cmdShadow, cmdClash)
                    {$SCOPEDENUMS ON} TScoped = (scOne, scTwo)
                    procedure DoWork                    -- the routine CONTROL
                    implementation: TPriv = (pvHidden)  -- impl-only enum
    uEnumDecl2.pas  TOther = (cmdDelta, cmdOther)       -- a SECOND cmdDelta
    uEnumUse.pas    uses uEnumDecl; const cmdClash = 5; local cmdShadow
                    A1 A2 A3 (bind) N1 N2 N3 (must not) B1 B2 (Shape B)
                    ShadowUnit: N5, a local spelled like uEnumDecl (must not)
                    WithUnit: N6, an undecidable with target (must not)
    uEnumBoth.pas   uses uEnumDecl, uEnumDecl2
                    N4 (two candidates, must not) A4 A5 (bind)
  FIXTURE B (second scratch project, rule 0): uEnumDecl.pas, an IDENTICAL
    copy at dup\uEnumDecl.pas, and uEnumUse.pas.

  Scratch: C:\TEMP\draglint_enum_value_refs_bind_<PID> (created and owned here,
  removed on every exit path).
  Both fixtures are indexed into THIS GUARD'S OWN databases only. Nothing
  here reads or writes the worktree self-index or any corpus database.
#>
param([string]$Exe = '')
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\third_party\dll-win64\drag-lint.exe" }
$ErrorActionPreference = 'Stop'
$script:fail = $false
function Check([string]$n, [bool]$ok, [string]$d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }; $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d) -ForegroundColor $c
  if (-not $ok) { $script:fail = $true }
}

# Per-CHECK roll-up, recorded in the order the checks actually RAN (owner
# ruling R2 above). A check is GREEN only if every assertion under it passed.
$script:checkOrder = @()
$script:checkState = @{}
$script:checkName  = @{}
function CheckN([int]$num, [string]$n, [bool]$ok, [string]$d = '') {
  if (-not $script:checkState.ContainsKey($num)) {
    $script:checkOrder += $num; $script:checkState[$num] = $true; $script:checkName[$num] = $n
  }
  if (-not $ok) { $script:checkState[$num] = $false }
  Check ("check {0}: {1}" -f $num, $n) $ok $d
}

if (-not (Test-Path $Exe)) { Write-Host "FATAL: engine not found: $Exe" -ForegroundColor Red; exit 2 }
$exePath = (Resolve-Path $Exe).Path
$scratch = Join-Path C:\TEMP "draglint_enum_value_refs_bind_$PID"
if (Test-Path $scratch) { Remove-Item -Recurse -Force $scratch }
New-Item -ItemType Directory $scratch | Out-Null
# Per-run scratch (ruling R3), removed on EVERY exit path -- the `exit` calls
# below (a broken fixture anchor, the final verdict) all run this finally.
try {
$dirA = Join-Path $scratch 'A'
$dirB = Join-Path $scratch 'B'
New-Item -ItemType Directory $dirA | Out-Null
New-Item -ItemType Directory $dirB | Out-Null
New-Item -ItemType Directory (Join-Path $dirB 'dup') | Out-Null

# `W` as in DLTester DLT.CR.PropertyRefsResolve (ASCII + CRLF), with the target
# directory as a parameter because this guard writes TWO fixture projects.
function W([string]$dir, [string]$name, [string]$body) {
  [IO.File]::WriteAllText((Join-Path $dir $name), ($body -replace "`r?`n", "`r`n"), [Text.Encoding]::ASCII)
}

# `Sql` as in DLTester DLT.CR.PropertyRefsResolve lines 249-262 -- `sql --json`
# returns columns[] + POSITIONAL rows[][], so each row is mapped onto its
# column names. A failed query (empty stdout) is an EMPTY array. The only
# change is the leading $db parameter: this guard queries two databases.
function Sql([string]$db, [string]$q) {
  $j = (& { $ErrorActionPreference = 'Continue'; & $exePath sql --db $db --query $q --json 2>$null }) -join "`n"
  if ([string]::IsNullOrWhiteSpace($j)) { return ,@() }
  try { $o = $j | ConvertFrom-Json | ForEach-Object { $_ } } catch { return ,@() }
  $cols = @($o.columns | ForEach-Object { $_.name })
  $out = @()
  foreach ($r in @($o.rows)) {
    $h = [ordered]@{}
    for ($i = 0; $i -lt $cols.Count; $i++) { $h[$cols[$i]] = @($r)[$i] }
    $out += [pscustomobject]$h
  }
  return ,$out
}

# ---------------------------------------------------------------------------
# Run-time site location. NEVER hard-code a fixture line number: locate every
# site by the comment anchor the fixture itself carries. A non-unique anchor
# is a FIXTURE defect and aborts with exit 2, which is deliberately distinct
# from a RED (exit 1) -- a broken anchor makes every downstream check
# meaningless rather than merely failing.
# ---------------------------------------------------------------------------
function LineOf([string]$path, [string]$anchor) {
  $lines = [IO.File]::ReadAllText($path) -split "`r`n"
  $hits = @()
  for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i].Contains($anchor)) { $hits += ($i + 1) } }
  if ($hits.Count -ne 1) {
    Write-Host ("FATAL: fixture anchor '{0}' matched {1} line(s) in {2} -- the FIXTURE is broken, not the engine" -f $anchor, $hits.Count, $path) -ForegroundColor Red
    exit 2
  }
  return $hits[0]
}
# The single ref at (file, line, kind, name), with the qualified_name its
# symbol_id joins to. Returns 0 or 1 rows; the checks assert the count too.
function RefRow([string]$db, [string]$file, [int]$line, [string]$kind, [string]$name) {
  $q = "SELECT r.id AS rid, r.symbol_id AS sid, r.receiver_text AS rcv, s.qualified_name AS qn " +
       "FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id " +
       "WHERE f.path = '$file' AND r.start_line = $line AND r.kind = '$kind' AND r.name_text = '$name'"
  return ,(Sql $db $q)
}
function IsBoundTo($rows, [string]$qname) {
  return (@($rows).Count -eq 1 -and $rows[0].qn -eq $qname)
}
function IsNull($rows) {
  return (@($rows).Count -eq 1 -and [string]::IsNullOrEmpty([string]$rows[0].sid))
}
function Resolved([string]$db, [string]$name) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $exePath query find-callers --name $name --resolved --json --db $db 2>$null } | Out-String
  if ($raw.Trim() -eq '') { return @() }
  try { return @(($raw | ConvertFrom-Json | ForEach-Object { $_ })) } catch { return @() }
}

# ===========================================================================
# FIXTURE A
# ===========================================================================
W $dirA 'uEnumDecl.pas' @'
unit uEnumDecl;
interface
type
  TCmd = (cmdLoad, cmdDelta, cmdShadow, cmdClash);
  {$SCOPEDENUMS ON}
  TScoped = (scOne, scTwo);
  {$SCOPEDENUMS OFF}
procedure DoWork;
implementation
type
  TPriv = (pvHidden);
procedure DoWork;
begin
  if Ord(pvHidden) = 0 then ;
end;
end.
'@

W $dirA 'uEnumDecl2.pas' @'
unit uEnumDecl2;
interface
type
  TOther = (cmdDelta, cmdOther);
implementation
end.
'@

W $dirA 'uEnumUse.pas' @'
unit uEnumUse;
interface
uses uEnumDecl;
const
  cmdClash = 5;
procedure UseIt;
procedure ShadowUnit;
procedure WithUnit;
implementation
procedure WithUnit;
begin
  with TNotIndexed(nil) do
    if uEnumDecl.cmdShadow = 0 then ; { N6 undecidable WITH target may own uEnumDecl: must NOT bind }
end;
procedure ShadowUnit;
var
  uEnumDecl: TNotIndexed;
begin
  if uEnumDecl.cmdShadow = 0 then ;   { N5 local spelled like the UNIT: must NOT bind }
end;
procedure UseIt;
var
  C: TCmd;
  S: TScoped;
  cmdShadow: Integer;
begin
  C := cmdLoad;                       { A1 bind }
  if C = cmdDelta then DoWork;        { A2 bind + routine CONTROL }
  case C of cmdLoad: ; end;           { A3 bind, case label (HANDLER shape) }
  cmdShadow := 1;                     { N1 write: must NOT bind }
  if cmdShadow > 0 then ;             { N2 read of a LOCAL: R3a }
  if cmdClash > 0 then ;              { N3 read of a unit CONST: R3c }
  S := TScoped.scOne;                 { B1 bind, Shape B type receiver }
  C := uEnumDecl.cmdLoad;             { B2 bind, Shape B UNIT receiver }
end;
end.
'@

W $dirA 'uEnumBoth.pas' @'
unit uEnumBoth;
interface
uses uEnumDecl, uEnumDecl2;
procedure Both;
implementation
procedure Both;
var
  C: TCmd;
  O: TOther;
begin
  if C = cmdDelta then ;              { N4 two visible candidates: R2 }
  O := cmdOther;                      { A4 bind through the second uses }
  C := cmdLoad;                       { A5 bind }
end;
end.
'@

$fDecl = Join-Path $dirA 'uEnumDecl.pas'
$fUse  = Join-Path $dirA 'uEnumUse.pas'
$fBoth = Join-Path $dirA 'uEnumBoth.pas'
$dbA   = Join-Path $scratch 'a.sqlite'

# Every site, located from the fixture text written above. The A/B/N labels
# are the spec's; `exp` is the qualified_name the site must bind to, or $null
# for a site that must stay NULL.
#
# `why` is the RULE REASON the resolver must give for a declining site, and it
# is the fixture's statement of intent, NOT a transcript of a run. Check 14
# sums these into the expected `enum-values:` decline counters, so they are
# derived from the fixture the way check 9's and check 11's counts already are.
# Each one is read straight off the fixture text above:
#   N2 cmdShadow -- UseIt declares a LOCAL `cmdShadow: Integer`, so exactly one
#                   candidate is visible and R3(a) declines it   -> shadowed
#   N3 cmdClash  -- uEnumUse's own interface declares `cmdClash = 5`, a
#                   unit-level const, so R3(c) declines it       -> shadowed
#   N4 cmdDelta  -- uEnumBoth uses BOTH declaring units, so TWO candidates are
#                   visible (uEnumDecl.TCmd, uEnumDecl2.TOther) -> ambiguous
# N1 carries NO reason: it is a `write` ref and ENUM_UNIVERSE admits only
# `read`, so it never enters the candidate stream and is not a decline.
# `not-visible` is expected ZERO: every candidate name in fixture A has at
# least one declaration reachable through a uses edge or in its own file.
$L = @{
  A1 = @{ f = $fUse;  l = (LineOf $fUse  '{ A1 bind }');                      k = 'read';          n = 'cmdLoad';   exp = 'uEnumDecl.TCmd.cmdLoad' }
  A2 = @{ f = $fUse;  l = (LineOf $fUse  '{ A2 bind + routine CONTROL }');    k = 'read';          n = 'cmdDelta';  exp = 'uEnumDecl.TCmd.cmdDelta' }
  A3 = @{ f = $fUse;  l = (LineOf $fUse  '{ A3 bind, case label');            k = 'read';          n = 'cmdLoad';   exp = 'uEnumDecl.TCmd.cmdLoad' }
  A4 = @{ f = $fBoth; l = (LineOf $fBoth '{ A4 bind through the second uses }'); k = 'read';       n = 'cmdOther';  exp = 'uEnumDecl2.TOther.cmdOther' }
  A5 = @{ f = $fBoth; l = (LineOf $fBoth '{ A5 bind }');                      k = 'read';          n = 'cmdLoad';   exp = 'uEnumDecl.TCmd.cmdLoad' }
  B1 = @{ f = $fUse;  l = (LineOf $fUse  '{ B1 bind, Shape B type receiver }'); k = 'member-access'; n = 'scOne';   exp = 'uEnumDecl.TScoped.scOne' }
  B2 = @{ f = $fUse;  l = (LineOf $fUse  '{ B2 bind, Shape B UNIT receiver }'); k = 'member-access'; n = 'cmdLoad'; exp = 'uEnumDecl.TCmd.cmdLoad' }
  N1 = @{ f = $fUse;  l = (LineOf $fUse  '{ N1 write: must NOT bind }');      k = 'write';         n = 'cmdShadow'; exp = $null }
  N2 = @{ f = $fUse;  l = (LineOf $fUse  '{ N2 read of a LOCAL: R3a }');      k = 'read';          n = 'cmdShadow'; exp = $null; why = 'shadowed'  }
  N3 = @{ f = $fUse;  l = (LineOf $fUse  '{ N3 read of a unit CONST: R3c }'); k = 'read';          n = 'cmdClash';  exp = $null; why = 'shadowed'  }
  N4 = @{ f = $fBoth; l = (LineOf $fBoth '{ N4 two visible candidates: R2 }'); k = 'read';         n = 'cmdDelta';  exp = $null; why = 'ambiguous' }
  # N5 (ruling R14, resolver 1.9.0-alpha): `uEnumDecl.cmdShadow` where uEnumDecl
  # is a LOCAL of an unindexed type -- the compiler reads the local, not the
  # unit. Receiver typing answers 0 exactly as for a unit, so rung 3c's unit
  # branch must apply the nearer-value gate. No `why`: it is a member-access,
  # outside the Shape A candidate stream and its decline counters. cmdShadow,
  # not cmdLoad: an UNBOUND cmdLoad ref is listed by name as an unverified
  # ( ?) caller in cmdLoad's "Used by:", which check 10 forbids -- correct doc
  # behaviour for an unbound name, but not what check 10 is about.
  N5 = @{ f = $fUse;  l = (LineOf $fUse  '{ N5 local spelled like the UNIT'); k = 'member-access'; n = 'cmdShadow'; exp = $null; why = 'unit-gate' }
  # N6 (MINOR 2 of the batch-D review): the same site under `with TNotIndexed(nil)`.
  # The with target cannot be typed, so it may declare a member named uEnumDecl;
  # the gate declines. N5 and N6 are the two declines the enum-values line counts
  # as `unit receiver declined (nearer value or with target)` -- check 6.
  N6 = @{ f = $fUse;  l = (LineOf $fUse  '{ N6 undecidable WITH target');    k = 'member-access'; n = 'cmdShadow'; exp = $null; why = 'unit-gate' }
  PV = @{ f = $fDecl; l = (LineOf $fDecl 'Ord(pvHidden)');                    k = 'read';          n = 'pvHidden';  exp = 'uEnumDecl.TPriv.pvHidden' }
}

Write-Host ''
Write-Host ('== fixture A: sites located from the fixture text (no line number is hard-coded) ==') -ForegroundColor DarkGray
foreach ($k in @('A1','A2','A3','A4','A5','B1','B2','N1','N2','N3','N4','N5','N6','PV')) {
  Write-Host ("   {0,-3} {1}:{2,-3} {3,-13} {4}" -f $k, (Split-Path $L[$k].f -Leaf), $L[$k].l, $L[$k].k, $L[$k].n) -ForegroundColor DarkGray
}

Write-Host ''
Write-Host '== check 1: fixture A indexes clean ==' -ForegroundColor Cyan
$idxOut = & { $ErrorActionPreference = 'Continue'; & $exePath index $dirA --db $dbA 2>&1 | ForEach-Object { "$_" } } | Out-String
$idxExit = $LASTEXITCODE
CheckN 1 'index exits 0' ($idxExit -eq 0) "exit=$idxExit"
# '0 errors' as a bare -match ALSO matches "10 errors" and "20 errors" -- the
# assertion would read a flood of parse errors as a clean index. The digit
# boundary is what makes it an assertion. Inherited from the template this file
# was cloned from; fixed here rather than carried (task 9).
# The failure detail is $idxOut, not '': a failure with no payload cannot
# localise itself, and every other check in this file passes something real.
CheckN 1 'index reported no parse errors' ($idxOut -match '(?<!\d)0 errors') $idxOut

Write-Host ''
Write-Host '== check 2: ROUTINE CONTROL -- green today and in EVERY later task ==' -ForegroundColor Cyan
$dw = @((@(Resolved $dbA 'DoWork')) | Where-Object { $_.target_qname -eq 'uEnumDecl.DoWork' })
CheckN 2 'DoWork: exactly 1 resolved caller' ($dw.Count -eq 1) ($dw | ConvertTo-Json -Compress)
CheckN 2 'DoWork: the caller is uEnumUse.UseIt' ($dw.Count -eq 1 -and $dw[0].caller_qname -eq 'uEnumUse.UseIt') ($dw | ConvertTo-Json -Compress)
CheckN 2 'DoWork: certain' ($dw.Count -eq 1 -and $dw[0].confidence -eq 'certain') ($dw | ConvertTo-Json -Compress)

Write-Host ''
Write-Host '== check 7: INVARIANTS -- call_edges stays routine-only, member_accesses property/field-only ==' -ForegroundColor Cyan
$ceEnum = Sql $dbA "SELECT COUNT(*) AS n FROM call_edges ce JOIN symbols s ON s.id = ce.target_symbol_id WHERE s.kind = 'enum_value'"
CheckN 7 '0 enum values in call_edges.target_symbol_id' (@($ceEnum).Count -eq 1 -and [int]$ceEnum[0].n -eq 0) ($ceEnum | ConvertTo-Json -Compress)
# 149 RB2 item 4 (147 B1 leftover, owner row): a bound enum value IS a use edge now -- a
# member_accesses row, mode 'read', on refs.symbol_id, with NO accessor and NO call edge. The
# fence moves from "no row" to "no row of any other shape"; the positive half is that rows exist.
$maEnum = Sql $dbA ("SELECT COUNT(*) AS n FROM member_accesses ma JOIN symbols s ON s.id = ma.member_symbol_id JOIN refs r ON r.id = ma.ref_id " +
                    "WHERE s.kind = 'enum_value' AND (ma.mode <> 'read' OR ma.accessor_symbol_id IS NOT NULL OR r.symbol_id <> ma.member_symbol_id)")
CheckN 7 'enum values in member_accesses are mode read, no accessor, on refs.symbol_id' (@($maEnum).Count -eq 1 -and [int]$maEnum[0].n -eq 0) ($maEnum | ConvertTo-Json -Compress)
$maEnumN = Sql $dbA "SELECT COUNT(*) AS n FROM member_accesses ma JOIN symbols s ON s.id = ma.member_symbol_id WHERE s.kind = 'enum_value'"
CheckN 7 'bound enum values DO own a member_accesses row (149 RB2 item 4)' (@($maEnumN).Count -eq 1 -and [int]$maEnumN[0].n -gt 0) ($maEnumN | ConvertTo-Json -Compress)

Write-Host ''
Write-Host '== check 8: E1 fence -- the unresolved-call COMPLEMENT universe is untouched ==' -ForegroundColor Cyan
# The enum names come from the DB, not a literal list, so a fixture edit
# cannot quietly narrow what this fence looks for.
$enumNames = @((Sql $dbA "SELECT DISTINCT name FROM symbols WHERE kind = 'enum_value' ORDER BY name") | ForEach-Object { $_.name })
CheckN 8 'fixture health: the DB carries the expected enum values (fence has something to look for)' ($enumNames.Count -ge 8) ($enumNames -join ',')
$acRaw  = (& { $ErrorActionPreference = 'Continue'; & $exePath ambiguous-calls --db $dbA --json 2>$null }) -join "`n"
$acExit = $LASTEXITCODE
# The fence is "no enum value is named", which an EMPTY $acRaw satisfies
# trivially -- so a failed, renamed or refused `ambiguous-calls` would report
# GREEN with the E1 fence never evaluated. Prove the verb actually ran before
# reading anything into its silence. A clean fixture legitimately emits `[]`,
# so the test is that it PARSES as JSON, not that it is non-empty (verified
# 2026-09-23: good DB -> exit 0, `[]`; missing DB -> exit 2, 63 bytes of
# non-JSON error text).
CheckN 8 'ambiguous-calls actually ran (exit 0) -- an empty result must not pass by default' ($acExit -eq 0) "exit=$acExit raw=$acRaw"
$acParsed = $false
try { $null = $acRaw | ConvertFrom-Json | ForEach-Object { $_ }; $acParsed = $true } catch { $acParsed = $false }
CheckN 8 'ambiguous-calls returned parseable JSON' $acParsed "raw=$acRaw"
$acHit = @($enumNames | Where-Object { $acRaw -match ("\b" + [regex]::Escape($_) + "\b") })
CheckN 8 'ambiguous-calls names NO fixture enum value' ($acHit.Count -eq 0) ("hits=" + ($acHit -join ',') + " raw=" + $acRaw)
$uniPath = Join-Path $PSScriptRoot 'run_callsite_kind_universe.ps1'
$uniOut  = Join-Path $scratch 'universe.out.log'
$uniErr  = Join-Path $scratch 'universe.err.log'
$uniProc = Start-Process pwsh -ArgumentList '-NoProfile', '-File', $uniPath, '-Exe', $exePath `
             -Wait -PassThru -NoNewWindow -RedirectStandardOutput $uniOut -RedirectStandardError $uniErr; $null = $uniProc.Handle
CheckN 8 'run_callsite_kind_universe.ps1 PASS when invoked from this guard' ($uniProc.ExitCode -eq 0) "exit=$($uniProc.ExitCode) log=$uniOut"

Write-Host ''
Write-Host '== check 3: A1-A5, bare reads bind (Shape A) ==' -ForegroundColor Cyan
foreach ($k in @('A1','A2','A3','A4','A5')) {
  $s = $L[$k]
  $r = RefRow $dbA $s.f $s.l $s.k $s.n
  CheckN 3 ("{0} ({1}:{2}) is one {3} ref of '{4}'" -f $k, (Split-Path $s.f -Leaf), $s.l, $s.k, $s.n) (@($r).Count -eq 1) ($r | ConvertTo-Json -Compress)
  CheckN 3 ("{0} binds to {1}" -f $k, $s.exp) (IsBoundTo $r $s.exp) ($r | ConvertTo-Json -Compress)
}

Write-Host ''
Write-Host '== check 4: B1/B2, qualified reads bind (Shape B) ==' -ForegroundColor Cyan
$rB1 = RefRow $dbA $L.B1.f $L.B1.l 'member-access' 'scOne'
CheckN 4 'B1: scOne is one member-access ref' (@($rB1).Count -eq 1) ($rB1 | ConvertTo-Json -Compress)
CheckN 4 'B1: receiver_text is the TYPE TScoped' (@($rB1).Count -eq 1 -and $rB1[0].rcv -eq 'TScoped') ($rB1 | ConvertTo-Json -Compress)
CheckN 4 'B1: binds to uEnumDecl.TScoped.scOne' (IsBoundTo $rB1 'uEnumDecl.TScoped.scOne') ($rB1 | ConvertTo-Json -Compress)
$rB2 = RefRow $dbA $L.B2.f $L.B2.l 'member-access' 'cmdLoad'
CheckN 4 'B2: cmdLoad is one member-access ref' (@($rB2).Count -eq 1) ($rB2 | ConvertTo-Json -Compress)
CheckN 4 'B2: receiver_text is the UNIT uEnumDecl' (@($rB2).Count -eq 1 -and $rB2[0].rcv -eq 'uEnumDecl') ($rB2 | ConvertTo-Json -Compress)
CheckN 4 'B2: binds to uEnumDecl.TCmd.cmdLoad' (IsBoundTo $rB2 'uEnumDecl.TCmd.cmdLoad') ($rB2 | ConvertTo-Json -Compress)

Write-Host ''
Write-Host '== check 5: pvHidden -- own file, IMPLEMENTATION section (R1) ==' -ForegroundColor Cyan
$rPV = RefRow $dbA $L.PV.f $L.PV.l 'read' 'pvHidden'
CheckN 5 'pvHidden: one read ref inside uEnumDecl DoWork' (@($rPV).Count -eq 1) ($rPV | ConvertTo-Json -Compress)
CheckN 5 'pvHidden: binds to uEnumDecl.TPriv.pvHidden' (IsBoundTo $rPV 'uEnumDecl.TPriv.pvHidden') ($rPV | ConvertTo-Json -Compress)

Write-Host ''
Write-Host '== check 6: N1-N6 stay NULL -- POSITIVE CONTROL against a hard-wired name join ==' -ForegroundColor Cyan
Write-Host '   (a name-only binding turns N2 (local), N3 (unit const), N4 (two candidates), N5 (local spelled like the unit) and N6 (undecidable with) RED)' -ForegroundColor DarkGray
foreach ($k in @('N1','N2','N3','N4','N5','N6')) {
  $s = $L[$k]
  $r = RefRow $dbA $s.f $s.l $s.k $s.n
  CheckN 6 ("{0} ({1}:{2}) is one {3} ref of '{4}'" -f $k, (Split-Path $s.f -Leaf), $s.l, $s.k, $s.n) (@($r).Count -eq 1) ($r | ConvertTo-Json -Compress)
  if ($k -eq 'N1') {
    # Resolver 1.8.0-alpha (D13) binds bare WRITES, and N1 writes a LOCAL that
    # shadows the enum value -- so its symbol_id is now that local, not NULL.
    # What N1 guards is unchanged: a write never binds to the ENUM VALUE.
    CheckN 6 ("{0} binds to the shadowing LOCAL, never the enum value (D13)" -f $k) (@($r).Count -eq 1 -and $r[0].qn -eq 'uEnumUse.UseIt.cmdShadow') ($r | ConvertTo-Json -Compress)
  } elseif ($k -in @('N2','N3')) {
    # B-28 (value-read stream): a READ of the shadowing local (N2) / own-unit const (N3)
    # now binds to that VALUE. The guard is unchanged: never the enum value.
    $want = @{ N2 = 'uEnumUse.UseIt.cmdShadow'; N3 = 'uEnumUse.cmdClash' }[$k]
    CheckN 6 ("{0} binds to the shadowing value {1}, never the enum value (B-28)" -f $k, $want) (@($r).Count -eq 1 -and $r[0].qn -eq $want) ($r | ConvertTo-Json -Compress)
  } else {
    CheckN 6 ("{0} symbol_id IS NULL" -f $k) (IsNull $r) ($r | ConvertTo-Json -Compress)
  }
}
$wBound = Sql $dbA "SELECT COUNT(*) AS n FROM refs r JOIN symbols s ON s.id = r.symbol_id WHERE r.kind = 'write' AND s.kind = 'enum_value'"
CheckN 6 'no write ref anywhere is bound to an enum value (spec N1: write is never an enum candidate)' (@($wBound).Count -eq 1 -and [int]$wBound[0].n -eq 0) ($wBound | ConvertTo-Json -Compress)
# The unit-receiver gate (R14) declines SILENTLY at the ref, so its count on the
# enum-values line is the only trace -- N5 (a local) and N6 (a with target),
# derived from the why keys. -1 when the label is absent, so a renamed or
# dropped counter reddens instead of passing as zero.
$expGate = @($L.Keys | Where-Object { $L[$_].why -eq 'unit-gate' }).Count
$gateLn  = (@(($idxOut -split "`r?`n") | Where-Object { $_ -match 'enum-values:' -and $_ -match 'bare read' }) -join ' ')
$gotGate = if ($gateLn -match 'unit receiver declined \(nearer value or with target\) (\d+)') { [int]$Matches[1] } else { -1 }
CheckN 6 ("the enum-values line counts {0} unit-receiver decline(s) (N5 local, N6 with)" -f $expGate) ($gotGate -eq $expGate) ("got=$gotGate line=$gateLn")

# ---------------------------------------------------------------------------
# CHECK 14 -- THE DECLINE COUNTERS, PINNED BY REASON.
#
# WHY IT EXISTS. ResolveEnumValueRead is certain-or-nothing: a DECLINE writes
# nothing, to refs.symbol_id or anywhere else. Checks 3/4/5/6 can therefore
# only ever assert that a site is NULL or not NULL -- they cannot tell "NULL
# because R2 found two candidates" from "NULL because R3 found a shadow" from
# "NULL because the ref never reached the rules at all". That last case is not
# hypothetical: at task 5 this branch found 8 qualified refs that did not bind
# while all three counters read 0, precisely because they never entered the
# stream. The `enum-values:` counters are the ONLY observable of the reason,
# and until now nothing asserted them -- so re-ordering R2 ahead of R3, or
# incrementing the wrong counter, left every check in this file green.
#
# WHERE THE EXPECTED NUMBERS COME FROM. From the fixture, via the `why` keys
# on the site table above and its `exp`/`k` keys -- never from reading a run
# and writing down what it printed. See the commentary on `why`.
# The counters are read from $idxOut, the FIRST (unmutated) index of fixture A
# captured by check 1; check 12 mutates the fixture and runs last.
#
# WHAT REDDENS IT. Swapping the Inc(FEnumStats.Ambiguous) and
# Inc(FEnumStats.Shadowed) calls (2 / 1 instead of 1 / 2); labelling the
# zero-candidate decline `ambiguous` (not-visible 0 -> 1, ambiguous 1 -> 0);
# R3(a) or R3(c) ceasing to fire, which both binds an N site and drops
# `shadowed`; a Shape-B hit the store fails to persist (the reconciliation
# line flips to WARNING); and renaming any counter label, which makes EvNum
# return -1 rather than silently matching a neighbouring number.
# ---------------------------------------------------------------------------
function EvNum([string]$text, [string]$pattern) {
  # -1, never 0, when the LABEL is absent: a renamed or dropped counter must
  # redden the assertion instead of passing as "none of those happened".
  if ($text -match $pattern) { return [int]$Matches[1] }
  return -1
}
Write-Host ''
Write-Host '== check 14: DECLINE COUNTERS pinned BY REASON (R2 ambiguous / R3 shadowed) ==' -ForegroundColor Cyan
Write-Host '   (a decline writes nothing anywhere, so these counters are its only trace)' -ForegroundColor DarkGray
$expAmbiguous = @($L.Keys | Where-Object { $L[$_].why -eq 'ambiguous'   }).Count
$expShadowed  = @($L.Keys | Where-Object { $L[$_].why -eq 'shadowed'    }).Count
$expNotVis    = @($L.Keys | Where-Object { $L[$_].why -eq 'not-visible' }).Count
$expBareBound = @($L.Keys | Where-Object { $L[$_].k -eq 'read'          -and $null -ne $L[$_].exp }).Count
$expQualBound = @($L.Keys | Where-Object { $L[$_].k -eq 'member-access' -and $null -ne $L[$_].exp }).Count
# Every candidate either binds or takes exactly one of the three decline rungs,
# so the fixture's own totals must close. Stated as a SUM, not as a literal.
$expCands     = $expBareBound + $expNotVis + $expAmbiguous + $expShadowed
Write-Host ("   derived from the fixture: candidates={0} bare-bound={1} qualified-bound={2} not-visible={3} ambiguous={4} shadowed={5}" -f `
             $expCands, $expBareBound, $expQualBound, $expNotVis, $expAmbiguous, $expShadowed) -ForegroundColor DarkGray
$evA = @(($idxOut -split "`r?`n") | Where-Object { $_ -match 'enum-values:' -and $_ -match 'bare read' })
CheckN 14 'the UNMUTATED fixture-A index printed exactly one "enum-values:" counter line' ($evA.Count -eq 1) (($idxOut -split "`r?`n" | Where-Object { $_ -match 'enum-values:' }) -join ' | ')
$evTxt   = ($evA -join ' ')
$gotBare = EvNum $evTxt '(\d+) of \d+ bare read'
$gotCand = EvNum $evTxt '\d+ of (\d+) bare read'
$gotQual = EvNum $evTxt '(\d+) qualified bound'
$gotNV   = EvNum $evTxt 'not-visible (\d+)'
$gotAmb  = EvNum $evTxt 'ambiguous (\d+)'
$gotShad = EvNum $evTxt 'shadowed (\d+)'
CheckN 14 ("Shape A: {0} of {1} bare reads bound (A1-A5 + pvHidden; N2/N3/N4 decline)" -f $expBareBound, $expCands) ($gotBare -eq $expBareBound -and $gotCand -eq $expCands) ("bound=$gotBare candidates=$gotCand line=$evTxt")
CheckN 14 ("Shape B: {0} qualified bound (B1, B2)" -f $expQualBound) ($gotQual -eq $expQualBound) ("qualified=$gotQual line=$evTxt")
CheckN 14 ("R1: not-visible = {0} -- every candidate name in fixture A has a reachable declaration" -f $expNotVis) ($gotNV -eq $expNotVis) ("not-visible=$gotNV line=$evTxt")
CheckN 14 ("R2: ambiguous = {0} -- N4 only (uEnumBoth sees TCmd.cmdDelta and TOther.cmdDelta)" -f $expAmbiguous) ($gotAmb -eq $expAmbiguous) ("ambiguous=$gotAmb line=$evTxt")
CheckN 14 ("R3: shadowed = {0} -- N2 (local, R3a) and N3 (unit const, R3c)" -f $expShadowed) ($gotShad -eq $expShadowed) ("shadowed=$gotShad line=$evTxt")
# The printed numbers must also close among THEMSELVES. This is what catches a
# counter that is incremented on a path the candidate loop never counted, or a
# candidate that falls out of the resolver taking no rung at all.
CheckN 14 'the printed counters reconcile: bound + not-visible + ambiguous + shadowed = candidates' (($gotBare -ge 0) -and ($gotBare + $gotNV + $gotAmb + $gotShad) -eq $gotCand) ("$gotBare + $gotNV + $gotAmb + $gotShad vs $gotCand")
# The store/resolver reconciliation the stage prints on its own line: a Shape-B
# binding the write path dropped shows up HERE and nowhere else.
$evRec = @(($idxOut -split "`r?`n") | Where-Object { $_ -match 'enum-values:' -and $_ -match 'total bound' })
CheckN 14 'the resolver/store reconciliation line is present and is NOT the WARNING form' ($evRec.Count -eq 1 -and ($evRec -join ' ') -notmatch 'WARNING') (($evRec -join ' | '))

Write-Host ''
Write-Host '== check 9: R-A -- find-callers --resolved reports an enum-value READ as a caller ==' -ForegroundColor Cyan
# ONE ROW PER SITE, not per caller. MEASURED on DLTester DLT.CR.PropertyRefsResolve's
# `Count` case (2026-09-23, engine 1.16.0-alpha): Count returns 3 rows across
# 2 callers because CountIt holds two accesses on one line. So UseIt owns
# A1 + A3 + B2 = 3 rows and Both owns A5 = 1 row. Both counts are DERIVED from
# the site table above, never written as a literal.
$cmdLoadSites  = @($L.Keys | Where-Object { $L[$_].exp -eq 'uEnumDecl.TCmd.cmdLoad' })
$useItSites    = @($cmdLoadSites | Where-Object { $L[$_].f -eq $fUse })
$bothSites     = @($cmdLoadSites | Where-Object { $L[$_].f -eq $fBoth })
$cl = @((@(Resolved $dbA 'cmdLoad')) | Where-Object { $_.target_qname -eq 'uEnumDecl.TCmd.cmdLoad' })
CheckN 9 ("cmdLoad: {0} resolved rows, one per bound site" -f $cmdLoadSites.Count) ($cl.Count -eq $cmdLoadSites.Count) ("n=$($cl.Count) expected=$($cmdLoadSites.Count) " + ($cl | ConvertTo-Json -Compress))
CheckN 9 'cmdLoad: caller set is exactly {uEnumUse.UseIt, uEnumBoth.Both}' ((@($cl | ForEach-Object { $_.caller_qname } | Sort-Object -Unique) -join ',') -eq 'uEnumBoth.Both,uEnumUse.UseIt') (@($cl | ForEach-Object { $_.caller_qname } | Sort-Object -Unique) -join ',')
CheckN 9 ("cmdLoad: uEnumUse.UseIt owns {0} rows (A1, A3, B2)" -f $useItSites.Count) (@($cl | Where-Object { $_.caller_qname -eq 'uEnumUse.UseIt' }).Count -eq $useItSites.Count) ($cl | ConvertTo-Json -Compress)
CheckN 9 ("cmdLoad: uEnumBoth.Both owns {0} row (A5)" -f $bothSites.Count) (@($cl | Where-Object { $_.caller_qname -eq 'uEnumBoth.Both' }).Count -eq $bothSites.Count) ($cl | ConvertTo-Json -Compress)
CheckN 9 'cmdLoad: every row confidence=certain' ($cl.Count -gt 0 -and @($cl | Where-Object { $_.confidence -eq 'certain' }).Count -eq $cl.Count) ($cl | ConvertTo-Json -Compress)
CheckN 9 'cmdLoad: every row mode=read (R-A)' ($cl.Count -gt 0 -and @($cl | Where-Object { $_.mode -eq 'read' }).Count -eq $cl.Count) ($cl | ConvertTo-Json -Compress)
$cd = @(Resolved $dbA 'cmdDelta')
CheckN 9 'cmdDelta: exactly 1 resolved row (A2 only -- N4 declined under R2)' ($cd.Count -eq 1) ($cd | ConvertTo-Json -Compress)
CheckN 9 'cmdDelta: that row is uEnumUse.UseIt -> uEnumDecl.TCmd.cmdDelta' ($cd.Count -eq 1 -and $cd[0].caller_qname -eq 'uEnumUse.UseIt' -and $cd[0].target_qname -eq 'uEnumDecl.TCmd.cmdDelta') ($cd | ConvertTo-Json -Compress)
CheckN 9 'cmdDelta: uEnumBoth.Both is NEVER reported' (@($cd | Where-Object { $_.caller_qname -eq 'uEnumBoth.Both' }).Count -eq 0) ($cd | ConvertTo-Json -Compress)
$co = @(Resolved $dbA 'cmdOther')
CheckN 9 'cmdOther: exactly 1 resolved row, uEnumBoth.Both -> uEnumDecl2.TOther.cmdOther' ($co.Count -eq 1 -and $co[0].caller_qname -eq 'uEnumBoth.Both' -and $co[0].target_qname -eq 'uEnumDecl2.TOther.cmdOther') ($co | ConvertTo-Json -Compress)

Write-Host ''
Write-Host '== check 10: doc REGRESSION guard -- GREEN TODAY, not feature evidence (ruling R9) ==' -ForegroundColor Cyan
Write-Host '   (trivial dedupe today; becomes non-trivial at task 6 when the value arm lands)' -ForegroundColor DarkGray
# DRY RUN ONLY -- no --apply. R-B accepts the corpus churn, but this guard
# must never cause any of it. --qname targets the VALUE, not its parent type
# (verified 2026-09-23: --qname on a sibling value, cmdShadow, renders a
# DIFFERENT usage set). The verb is "Used by:", not "Called from:" (R6), and
# this check asserts ONLY the dedupe, never the membership of the list (R9).
# See the header for why the plan's and the spec's claims about this check
# are corrected here.
$docRaw = (& { $ErrorActionPreference = 'Continue'; & $exePath document --qname 'uEnumDecl.TCmd.cmdLoad' --db $dbA 2>$null }) -join "`n"
$usedBy = @(($docRaw -split "`r?`n") | Where-Object { $_ -match 'Used by:' })
$ubText = ($usedBy -join ' ')
CheckN 10 'cmdLoad has a "Used by:" line at all' ($usedBy.Count -ge 1) $docRaw
$useItHits = @([regex]::Matches($ubText, [regex]::Escape('uEnumUse.UseIt'))).Count
CheckN 10 'cmdLoad "Used by:" names uEnumUse.UseIt EXACTLY once, never twice (the task-6 double-listing risk)' ($useItHits -eq 1) "hits=$useItHits line=$ubText"
CheckN 10 'cmdLoad "Used by:" carries no " ?" unverified marker' ($usedBy.Count -ge 1 -and $ubText -notmatch '\s\?') "line=$ubText"

Write-Host ''
Write-Host '== check 11: lint-tree sees a removed ENUM MEMBER (TASK 8, the LAST to go green) ==' -ForegroundColor Cyan
$base = Join-Path $scratch 'base.json'
& { $ErrorActionPreference = 'Continue'; & $exePath lint-tree --unit $fDecl --db $dbA --write-baseline $base --format json *> $null }
CheckN 11 'baseline written' (Test-Path $base) ''
$buf = Join-Path $scratch 'uEnumDecl.buf.pas'
$srcDecl = [IO.File]::ReadAllText($fDecl)
[IO.File]::WriteAllText($buf, ($srcDecl -replace 'cmdLoad, ', ''), [Text.Encoding]::ASCII)
CheckN 11 'buffer really dropped cmdLoad from TCmd' ([IO.File]::ReadAllText($buf) -match '(?m)^\s*TCmd = \(cmdDelta, cmdShadow, cmdClash\);') (([IO.File]::ReadAllText($buf) -split "`r`n" | Where-Object { $_ -match 'TCmd' }) -join ' ')
$lt = & { $ErrorActionPreference = 'Continue'; & $exePath lint-tree --unit $fDecl --db $dbA --buffer $buf --baseline $base --format json 2>$null } | Out-String
$lj = $null; try { $lj = $lt | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
CheckN 11 'lint-tree returned JSON' ($null -ne $lj) $lt
if ($null -ne $lj) {
  # TWO finding CLASSES arrive the moment the gate admits enum_value, and they
  # are counted SEPARATELY because they answer different questions:
  #   REMOVED -- "no longer declares ...cmdLoad", one per BOUND cmdLoad site.
  #   CHANGED -- dropping cmdLoad shifts every LATER member's ordinal, so
  #              cmdDelta goes 1 -> 0 and its one bound site (A2) reports a
  #              changed declaration. That is a TRUE consequence of the edit.
  # It is pinned below rather than absorbed: the original filter here was
  #   rule -eq 'stale-interface-reference' -or message -match 'no longer declares'
  # which swept the cmdDelta finding into a count whose own label says "one per
  # BOUND site (A1, A3, B2, A5)" -- a cmdLoad claim -- and so read n=5
  # expected=4 the first time the gate was widened (2026-09-23, task 8).
  $stale   = @($lj.findings | Where-Object { $_.message -match 'no longer declares' })
  $changed = @($lj.findings | Where-Object { $_.message -match 'has changed the declaration' })
  CheckN 11 ("removing cmdLoad reports {0} stale references, one per BOUND site (A1, A3, B2, A5)" -f $cmdLoadSites.Count) ($stale.Count -eq $cmdLoadSites.Count -and @($stale | Where-Object { $_.message -match 'cmdLoad' }).Count -eq $cmdLoadSites.Count) ("n=$($stale.Count) expected=$($cmdLoadSites.Count) " + ($lj.findings | ConvertTo-Json -Compress -Depth 4))
  CheckN 11 'the ORDINAL SHIFT is reported too: cmdDelta (1 -> 0) at its one bound site A2' ($changed.Count -eq 1 -and $changed[0].message -match 'cmdDelta') ("n=$($changed.Count) " + ($changed | ConvertTo-Json -Compress -Depth 4))
  CheckN 11 'nothing else leaked in: every finding is rule stale-interface-reference and is one of those two classes' ((@($lj.findings).Count -eq ($stale.Count + $changed.Count)) -and (@($lj.findings | Where-Object { $_.rule -ne 'stale-interface-reference' }).Count -eq 0)) ("total=$(@($lj.findings).Count) removed=$($stale.Count) changed=$($changed.Count)")
  # VACUITY FENCE, added task 9. `-contains` on a MISSING key is False, so a
  # renamed or dropped `not_reportable` would make the assertion below pass for
  # a reason that has nothing to do with enum_value -- the guard would go green
  # on a schema change that removed the very evidence it reads. Assert the key
  # is present first; only then does its content mean anything.
  CheckN 11 'the lint-tree JSON still HAS a not_reportable key (the fence that stops the next assertion passing vacuously)' (@($lj.PSObject.Properties.Name) -contains 'not_reportable') (@($lj.PSObject.Properties.Name) -join ',')
  CheckN 11 'enum_value is no longer in not_reportable' (-not (@($lj.not_reportable) -contains 'enum_value')) (@($lj.not_reportable) -join ',')
}

# ===========================================================================
# FIXTURE B -- rule 0, content-identical duplicate declarations.
# A SEPARATE project and a SEPARATE database, so it is unaffected by the
# fixture-A mutation that check 12 is about to make, and may run here.
# ===========================================================================
Write-Host ''
Write-Host '== check 13: rule 0 -- duplicate uEnumDecl copies (pinned INERT, R12) ==' -ForegroundColor Cyan
Copy-Item $fDecl (Join-Path $dirB 'uEnumDecl.pas')
Copy-Item $fDecl (Join-Path $dirB 'dup\uEnumDecl.pas')
Copy-Item $fUse  (Join-Path $dirB 'uEnumUse.pas')
$dbB = Join-Path $scratch 'b.sqlite'
$idxB = & { $ErrorActionPreference = 'Continue'; & $exePath index $dirB --db $dbB 2>&1 | ForEach-Object { "$_" } } | Out-String
CheckN 13 'fixture B indexes clean' (($LASTEXITCODE -eq 0) -and ($idxB -match '(?<!\d)0 errors')) "exit=$LASTEXITCODE"
# FIXTURE HEALTH FIRST: without two identical twins, rule 0 has nothing to
# collapse and the outcome assertion below would be vacuous.
$twins = Sql $dbB "SELECT s.id, s.qualified_name AS qn, s.start_line AS sl, s.end_line AS el, f.path FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.kind = 'enum_value' AND s.name = 'cmdLoad' ORDER BY f.path"
CheckN 13 'fixture B really holds TWO cmdLoad enum_value rows (the library-twin shape)' (@($twins).Count -eq 2) ($twins | ConvertTo-Json -Compress)
CheckN 13 'the twins share qualified_name AND (start_line, end_line)' (@($twins).Count -eq 2 -and $twins[0].qn -eq $twins[1].qn -and $twins[0].sl -eq $twins[1].sl -and $twins[0].el -eq $twins[1].el) ($twins | ConvertTo-Json -Compress)
# THE MECHANISM ASSERTION -- a PINNED MEASUREMENT under owner ruling R12, see
# the header for the library-Win64 evidence. Two twins share a unit name,
# unit_uses resolves a unit name to ONE file, and R1 is built from those
# resolved edges -- so at most one twin is ever visible and rule 0 is INERT.
# `collapsed` is therefore pinned at 0. A non-zero value is a SIGNAL TO
# RE-EVALUATE rule 0 (the visibility or unit-resolution model changed and it
# has become reachable), NOT a regression -- do not edit the number back.
# The line must still be PRESENT: that is what keeps check 13 red on
# 1.5.1-alpha, where the enum-values line does not exist at all.
$evLine = @(($idxB -split "`r?`n") | Where-Object { $_ -match 'enum-values:' })
CheckN 13 'MECHANISM: the index output carries an "enum-values:" stage line' ($evLine.Count -ge 1) (($idxB -split "`r?`n" | Where-Object { $_ -match 'resolve:' }) -join ' | ')
$collapsed = -1
if ($evLine.Count -ge 1 -and (($evLine -join ' ') -match 'collapsed\D{0,20}(\d+)')) { $collapsed = [int]$Matches[1] }
CheckN 13 'MECHANISM (pinned, R12): "enum-values:" reports collapsed = 0 -- rule 0 measured inert; non-zero = re-evaluate rule 0, not a regression' ($collapsed -eq 0) ("collapsed=$collapsed line=" + ($evLine -join ' '))
# THE OUTCOME.
$bUseFile = Join-Path $dirB 'uEnumUse.pas'
$bA1Line  = LineOf $bUseFile '{ A1 bind }'
$rBA1 = RefRow $dbB $bUseFile $bA1Line 'read' 'cmdLoad'
CheckN 13 'OUTCOME: A1 in project B binds to uEnumDecl.TCmd.cmdLoad despite the duplicate' (IsBoundTo $rBA1 'uEnumDecl.TCmd.cmdLoad') ($rBA1 | ConvertTo-Json -Compress)

# ===========================================================================
# ###   CHECK 12 RUNS LAST -- OWNER RULING R2, 2026-09-23.                ###
# ###                                                                     ###
# ###   It MUTATES fixture A: uEnumDecl2.pas gains `const cmdLoad = 9;`   ###
# ###   in its INTERFACE, which makes A5 (in uEnumBoth.Both, which uses   ###
# ###   uEnumDecl2) shadowed under R3c and therefore NULL. Checks 3, 4,   ###
# ###   5, 6, 9, 10 and 11 all assert the UNMUTATED state of fixture A    ###
# ###   and have run above. DO NOT MOVE THIS BLOCK EARLIER: doing so      ###
# ###   makes A5 report a false GREEN or a false RED depending on where   ###
# ###   it lands, which is the "guard incapable of failing" failure mode. ###
# ###                                                                     ###
# ###   The edit adds a NAME, not a TYPE, precisely so the re-index stays ###
# ###   SCOPED (a WHOLE-DB pass would mask the trap via ClearCallEdges,   ###
# ###   which NULLs every refs.symbol_id anyway). Measured SCOPED on      ###
# ###   1.5.1-alpha, so the brief's weaker source-inspection fallback was ###
# ###   not needed and must not be substituted.                           ###
# ===========================================================================
Write-Host ''
Write-Host '== check 12: E5 -- a SCOPED re-resolve NULLs its own universe (MUTATES fixture A; runs LAST) ==' -ForegroundColor Cyan
W $dirA 'uEnumDecl2.pas' @'
unit uEnumDecl2;
interface
type
  TOther = (cmdDelta, cmdOther);
const
  cmdLoad = 9;
implementation
end.
'@
$incOut = & { $ErrorActionPreference = 'Continue'; & $exePath index $dirA --db $dbA 2>&1 | ForEach-Object { "$_" } } | Out-String
CheckN 12 'incremental index exits 0' ($LASTEXITCODE -eq 0) "exit=$LASTEXITCODE"
CheckN 12 'the calls stage ran SCOPED (a WHOLE-DB pass would mask the trap)' ($incOut -match 'starting SCOPED pass') (($incOut -split "`r?`n" | Where-Object { $_ -match 'resolve: calls' }) -join ' | ')
$rA5b = RefRow $dbA $L.A5.f $L.A5.l 'read' 'cmdLoad'
CheckN 12 'A5 is now NULL: uEnumDecl2 interface const cmdLoad shadows it (R3c)' (IsNull $rA5b) ($rA5b | ConvertTo-Json -Compress)
$rA1b = RefRow $dbA $L.A1.f $L.A1.l 'read' 'cmdLoad'
CheckN 12 'A1 is STILL bound: it is nulled by the scoped universe and re-binds (uEnumUse cannot see uEnumDecl2)' (IsBoundTo $rA1b 'uEnumDecl.TCmd.cmdLoad') ($rA1b | ConvertTo-Json -Compress)
$rA4b = RefRow $dbA $L.A4.f $L.A4.l 'read' 'cmdOther'
CheckN 12 'A4 is STILL bound: cmdOther is untouched by the edit' (IsBoundTo $rA4b 'uEnumDecl2.TOther.cmdOther') ($rA4b | ConvertTo-Json -Compress)

# ===========================================================================
Write-Host ''
Write-Host '== SUMMARY, in the order the checks RAN (owner ruling R2: 12 is last) ==' -ForegroundColor Cyan
foreach ($num in $script:checkOrder) {
  $ok = $script:checkState[$num]
  $s = if ($ok) { 'PASS' } else { 'FAIL' }; $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  check {0,2}  {1}" -f $num, $s) -ForegroundColor $c
}
$passed = @($script:checkOrder | Where-Object { $script:checkState[$_] } | Sort-Object)
$failed = @($script:checkOrder | Where-Object { -not $script:checkState[$_] } | Sort-Object)
Write-Host ("  PASS: " + ($passed -join ', ')) -ForegroundColor Green
Write-Host ("  FAIL: " + ($failed -join ', ')) -ForegroundColor Red
Write-Host '  On resolver 1.5.1-alpha the EXPECTED result is PASS 1,2,6,7,8,10 / FAIL 3,4,5,9,11,12,13,14.' -ForegroundColor DarkGray
Write-Host '  (14 was added after the branch was reviewed; its FAIL there is DERIVED -- the' -ForegroundColor DarkGray
Write-Host '   "enum-values:" line it reads does not exist on 1.5.1-alpha. See the header.)' -ForegroundColor DarkGray
Write-Host '  Any other pattern there means the FIXTURE is broken, not the engine.' -ForegroundColor DarkGray

Write-Host ''
if ($script:fail) { Write-Host 'ENUM-VALUE-REFS-BIND: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'ENUM-VALUE-REFS-BIND: PASS' -ForegroundColor Green
exit 0
} finally {
  if (Test-Path $scratch) { [System.IO.Directory]::Delete($scratch, $true) }
}
