# v240idxevid24 -- positive-evidence index rule + sweep tier 1 (design, 2.4)

Status: design-ready, NOT built (no compiler on 2026-12-22). Tests and fixtures are written; they are RED on
2.3.0 for the reasons given per test. Owner ruling: O-FP8 (index rule report by evidence, sweep OFF).
Research base: the 2.4 guard study (61 judged accesses, 5 TP, 3 unsure, 53 FP; option E + tier 1).
Real-site evidence for the counts below (customer paths) is kept OUTSIDE the repo, in the lane folder
(NOTES.md, scratch\evidence-pred2.tsv).

## 1. What changes

| | rule | default | what it reports |
|---|---|---|---|
| (a) new | `fixed-array-counter-unchecked` | ON, warning, bug-patterns | a step counter or a copy of a count indexing a FIXED-SIZE array, no capacity test on any path |
| (b) changed | `index-possibly-out-of-range` | ON -> **OFF** | unchanged prover ("prove both sides or report"), plus tier 1 (six AST-local guard shapes); defers to (a) |

Both ids live in the same checker unit and share one walk: the evidence rule is a positive filter on the
accesses the prover could not prove, so it can only report a subset of today's sweep findings.

## 2. The new rule

**Id** `fixed-array-counter-unchecked`. **Category** bug-patterns. **Severity** warning. **ON**. No autofix in 2.4
(where the capacity test goes -- skip, Break, raise, grow -- is a design decision; listed for 2.5).

**Fires** at an access `A[i]` when ALL hold:
1. `A` is a fixed-size array: declared `array [Lo .. Hi] of` (TDeclInfo.Kind = dkArray, bounds known as
   literals or constants), field / local / unit var of THIS unit. Dynamic arrays, strings, lists: never
   (they are the sweep's or another rule's). Another unit's array (Ctx.Foreign): out of scope in 2.4.
2. `i` is a bare local (CheckIndexFlow's existing scope: no field / global index; no expression index).
3. Evidence, one of:
   - **E1 step counter**: the routine steps `i` (`Inc(i)`, `Inc(i, k)`, `i := i + k`) inside a loop that
     encloses the access, and the reaching write before that loop is a constant (`i := 0`). The loop's own
     condition does not compare `i` (a `for` over another collection, `while not DS.Eof`, `repeat .. until`
     on a timer, `while L.Count > 0`).
   - **E2 count copy**: the reaching write is `i := V` where `V` is a variable this unit steps somewhere
     (`Inc(V)` / `V := V + 1`) -- a count -- and neither `i` nor `V` is compared on the path from that write
     to the access.
4. **No capacity test**: no condition on any path from the reaching write to the access compares `i` (E1)
   or `i` / `V` (E2) with anything (`<`, `<=`, `>`, `>=`, `<>`, `InRange`), no `Exit` / `Break` / `raise`
   guard on them, and the loop header does not bound `i` by `High(A)` / `Length(A)` / `Hi`. A comparison
   AFTER the access in the same loop trip does not count (it does not protect this access; it protects the
   next trip only when it leaves -- `if i > High(A) then Break` after `Inc(i)` and before the next access
   is on the path and counts).
5. **Not capacity by type**: the declared type of `i` (E1) or `V` (E2) is not a subrange inside `Lo .. Hi`
   (`N: 0 .. 100` on `array [0 .. 100]`).

Everything else stays silent in this rule: for counters, parameters (contract), call-derived and lookup
indexes, an index compared with a count field (`while (I <= FCount) ..`, the class-invariant shape) -- those
stay in the OFF sweep.

**Message** (one finding, at the ACCESS):
- E1: `'%s' is stepped at line %d and indexes the fixed-size array %s[%s .. %s] at line %d with no capacity
  check on any path -- test it against High(%s) before the access (in %s)`
- E2: `'%s' copies the count %s (line %d) and indexes the fixed-size array %s[%s .. %s] at line %d with no
  test of either against the array's bounds -- test it against Low(%s) / High(%s) first (in %s)`

## 3. Units and routines

| unit | change |
|---|---|
| `src\diagnostics\DRagLint.Diagnostics.BoundsNilChecks.pas` | `RULE_INDEX_EVIDENCE` const beside RULE_INDEX_RANGE (:110). New `TBnRun.IndexEvidence(AProc, ACtx; out AStep, ASrc): TIdxEvidence` (ieNone / ieStep / ieCountCopy) and `TBnRun.EmitEvidenceFinding`. Call site: CheckIndexAccess after the last prover attempt (:2621) and BEFORE the Foreign exit (:2624): `if (not ACtx.Foreign) and (ACtx.Info.Kind = dkArray) then Ev:= IndexEvidence(..)`; if Ev <> ieNone, emit the evidence finding and skip EmitIndexFinding when the evidence rule is enabled for the run (see 3.1). Inputs already there: ACtx.Writes (CollectIdxWrites :8031), ACtx.Info (dkArray Lo/Hi), Locals / IdxInfo (:8022), ClimbGuards' condition facts. New helpers: `StepsInLoop` (E1), `CountSource` (E2: reaching write `i := V`, V stepped in the unit -- one file-level scan for `Inc(V)`, cached per file), `ComparedOnPath` (any relational test of a name between write and access), `SubrangeWithin` (declared type text of the local / field, `a .. b` or a named subrange in this unit) |
| `src\lint\DRagLint.Lint.RuleCatalog.pas` | BuiltinRegistry :1086: add `B('fixed-array-counter-unchecked', 'bug-patterns', 'warning', '<title>', True)`; flip `index-possibly-out-of-range` to `False` (OFF) and re-title it as the proof-failure sweep |
| `src\cli\DRagLint.CLI.pas` | LINT_GATE_BOUNDS_NIL :16179: `array[0..5]`, add the new id (the checker runs when either id is on) |
| `src\cli\DRagLint.CLI.HelpText.pas` | :1010 sweep line `default OFF (2.4; the ON rule is fixed-array-counter-unchecked)`; new line for the evidence rule + wiki pointer |

### 3.1 Dedupe (the sweep defers)

When both ids are enabled, an access reported by the evidence rule is not also reported by the sweep;
when only the sweep runs (`--rule index-possibly-out-of-range`), it reports as today. The checker today does
not see the enabled set (the driver filters ids). Preferred: pass the enabled set the way the exception class
is passed (`IndexGuardExceptionClass`, Lint.Config :1462) -- a unit-level `IndexEvidenceEnabled` set by the
driver before the run. Fallback if that seam is awkward: the driver drops a sweep row whose (file, access
line) equals an evidence row. Pinned by SweepDefersToEvidence + SweepAloneKeepsTheFive.

## 4. Sweep tier 1 (index-possibly-out-of-range, OFF)

The six AST-local changes of the guard study, unchanged in scope:

| id | change | routine | fixture line |
|---|---|---|---|
| T1a | sentinel test also `idx > k` (k >= -1) and `idx >= k` (k >= 0) | CompareFacts :2065-2066 | SILENT T1a / HIT C1a, C1a2 |
| T1b | `idx := M[j]`, M declared an integer array (index map) = call-derived | CallDerived :3426-3447 | SILENT T1b / HIT C1b |
| T1c | call to a same-file procedure whose body always raises = leave (depth 1) | IsLeaveStmt :2126 (+ BuildCallIndex :5272) | SILENT T1c / HIT C1c |
| T1d | `Assert(Length(A) = Length(B))`, `Assert.AreEqual(Length(A), Length(B))` = equal-length guard | EqualLenGuard :4947 / LeaveGuardsBefore :5015 | SILENT T1d / HIT C1d |
| T1e | upper side guarded against THIS array + every reaching write is a copy of an unwritten parameter / an unsigned source / an up-step -> lower holds; also `idx + k <op> E` compares | CheckIndexAccess :2617-2621 (helper beside NonNegOf :5724); CompareFacts :2054-2062 | SILENT T1e / HIT C1e |
| T1f | no unwritten-parameter hint inside a one-statement routine reading / writing `Field[param]` | EmitIndexFinding :2552-2556 | SILENT T1f / HIT C1f |

Base check (2.3.0 engine, `lint uIdxTier1.pas --json --rule index-possibly-out-of-range`, 2026-12-22):
13 findings = the 6 SILENT lines + the 7 HIT controls. So every tier-1 test is RED for the right reason and
every control is green on base.

## 5. IDXBOUND24 (PLAN-240 row) -- replaced or merged?

IDXBOUND24 targets a DIFFERENT rule: `index-before-bounds-check` (rules\index-before-bounds-check.scm, the
2.3 IDXBOUND23 query rule, OFF, 0/20: the `(S[I] = c) and (I < Length(S)) and (S[I+1] = d)` idiom). Its
"stays OFF unless 18/20" text is right for THAT rule. What O-FP8 replaces is only the coupling "the ON state
of index-possibly-out-of-range waits for IDXBOUND24": that state is decided here (sweep OFF, evidence rule
ON). Recommendation: keep IDXBOUND24 as its own row with its own acceptance (S[I+1] fixture); no code is
shared; this lane does not touch the .scm rule. Plan-row edit: IDXBOUND24 "goal" names
`index-before-bounds-check` explicitly; PLAN-240-FP Appendix A row index-possibly-out-of-range disposition
-> "IDXEVID24 (2.4): OFF + tier 1; evidence rule ON; tiers 2/3 -> 2.5/2.6".

## 6. Predicted counts on the FPMEAS copies

Method (no compiler, so a prediction, not a measurement): every `index-possibly-out-of-range` finding of the
FPMEAS24A..D lint-all JSON (562 rows = 176 / 16 / 24 / 346, equal to Appendix A), then a source-text filter
for rules 1-4 above (fixed-size declaration in the same file; step / count copy; no comparison of the index
between its reaching write and the access). Re-measure after the build with the real rule.

| corpus | sweep 2.3 (ON) | static-array subset | predicted evidence rule | sweep default 2.4 |
|---|---|---|---|---|
| A (DL self) | 176 | 10 | 0 | 0 (OFF) |
| B | 16 | 7 | 2 | 0 |
| C | 24 | 6 | 0 | 0 |
| D | 346 | 150 | ~35 (33 E1 + 2 E2) | 0 |
| **total** | **562** | **173** | **~37 (range 30-45)** | **0** |

Predicted precision: of the ~37, 33 match a judged-TP shape (the five TPs' own shapes repeated: 20 summed
counters, 4 port appends, 5 dataset walks into a 51-slot array, 2 two-step appends, 1 per-page append, 1 count
copy into a 1-based array), 3 unsure (a counter bounded by a domain sum, an append after `Inc` of a subrange
count), 1 FP (a constant table indexed by a table walk in a self-test) -> about 17.8/20 per finding (33/37). Clustering: one unit holds 25 of the 37, so a per-unit
or per-routine sample will read lower; judge 20 sites spread over units. Recall on the judged sample:
5 of 5 TPs. Corpus A drops from 176 default findings to 0.

## 7. rules\ metadata, docs, registry

- `rules\compliance.json`: `"fixed-array-counter-unchecked": {"cwe": ["CWE-129", "CWE-787", "CWE-193"], "cert": ["ARR30-C"]}`.
- `rules\sonar-labels.json`: `"fixed-array-counter-unchecked": {"type": "reliability"}`.
- `tests\lint\fixed-array-counter-unchecked.pas` + `.expected` + `.config.json` (copy of uIdxEvidReal, 5 rows).
- `docs\wiki\fixed-array-counter-unchecked.md` (new): what fires (E1 / E2), what is silent (the S list), the
  fix, why it is ON and the sweep OFF. `docs\wiki\index-possibly-out-of-range.md`: OFF from 2.4, tier 1 shapes,
  "use --enable for an audit", points to the new rule.
- README rule counts: total +1; ON count unchanged (+1 new ON, -1 sweep OFF) -- take both from
  `rules --json` after the build; docs-sync guard. `docs\AI-USAGE.md` :1377 row updated + new row.
- featuregen: `featuregen add --id v240-fixed-array-counter-unchecked --title "Fixed-array counter without
  capacity check" --group <lint rules group of v152-index-possibly-out-of-range> --owner ENGINE --summary ..
  --intro .. --wiki-page fixed-array-counter-unchecked --surface "cli:lint --rule fixed-array-counter-unchecked"`;
  edit `features\entries\v152-index-possibly-out-of-range.json` (default OFF, tier 1); `featuregen normalise`,
  `featuregen build --all --engine <lane exe>`; `featuregen verify --id v240-fixed-array-counter-unchecked --by ENGINE`.
- CHANGELOG 2.4: "index-possibly-out-of-range is OFF by default; the new ON rule fixed-array-counter-unchecked
  reports ..." (behaviour change: users who relied on the sweep must `--enable` it).
- Extraction: none. No DRAGLINT_EXTRACTOR_VERSION bump (lint logic only, existing readers).

## 8. Tests (DLTester area v240idxevid24, written, not compiled)

| unit | test | RED on 2.3 because |
|---|---|---|
| Evidence | RealBugFires x5 (TP1..TP5) | rule id unknown: 0 findings |
| Evidence | RealBugsOnlyFive | 0 != 5 |
| Evidence | ControlFires x3 (H1..H3) | 0 findings |
| Evidence | GuardedShapesSilent (S1..S9, only 3 H rows) | 0 != 3 (passes vacuously only together with ControlFires, which fails) |
| Evidence | DefaultRunsEvidenceNotSweep | sweep ON: 5 sweep rows, 0 evidence rows |
| Evidence | RuleDefaults | no row for the new id; sweep default_enabled true |
| Evidence | SweepDefersToEvidence | 0 evidence rows, 5 sweep rows |
| Evidence | SweepAloneKeepsTheFive | GREEN on base (positive control: deferring must not remove sweep recall) |
| Evidence | SweepKeepsComparedIndex | GREEN on base (positive control) |
| Evidence | MessageNamesBoundsAndFix | no finding |
| Tier1 | GuardIsSilent x6 (T1a..T1f) | each line reported once on base (checked) |
| Tier1 | ControlFires x7 | GREEN on base (positive controls, checked) |

Fixtures: `tests\fixtures\v240\idxevid24\uIdxEvidReal.pas` (the five real bugs, reduced and renamed),
`uIdxEvidControls.pas` (H1..H3 fire, S1..S9 silent), `uIdxTier1.pas`. Area registered in
`tests\dltester\DLTester1.dpr`. Run: `run_dltester.ps1 -NoBuild -Include v240idxevid24`; expect a NON-ZERO
count (12 test methods, 29 cases with the TestCase expansions: Evidence 16, Tier1 13).

## 9. Resume steps after "Delphi back"

1. Build the lane exe (`build\build_draglint_win64.bat -NoStage`), build DLTester, run the area: record RED.
2. Implement section 3 + 4, GREEN; re-run the 2.3 controls in the same area.
3. lint-all on the four FPMEAS corpora with the lane engine (DB copies): real counts vs section 6; 20-sample
   judgement of the evidence rule; acceptance >= 18/20 per finding or the owner decides (OFF + report).
4. Docs / registry / metadata (section 7); docs-sync + feature-registry guards; all-rules lint on the
   changed units.
