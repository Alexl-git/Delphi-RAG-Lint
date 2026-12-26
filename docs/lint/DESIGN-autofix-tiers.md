# DLAUTOFIX24 -- auto-fix tiers for the loud-but-accurate rules (design, 2026-12-22)

Owner ruling O-FP10 (PLAN-240-FP.md section 6). Lane DLAUTOFIX24, wave 0-D: design + RED tests, nothing
compiled. Implementation resumes after "Delphi back". Base v2.3.0 (1cf002f6a).

## 0. One-paragraph answer

There is no new fixer. drag-lint already has one fix pipeline (`lint --fix`, `lint-all --fix`, IDE Fix it /
Fix all) with per-finding fixers, store-backed renames, sidecar templates, the unwith prover, a compile gate,
`.bak` backups and stale-edit detection. What O-FP10 needs is a **tier** on every planned fix -- `certain`,
`possible` (with a named reason) or `suggestion` -- decided by the safety nets that exist today plus four
new ones, surfaced in `--json`, `rules --json` and the text summary, plus a reviewable `--diff`. A batch
`--fix --apply` writes `certain` only. That is the whole engine change.

## 1. Inventory -- what exists and is reused (2.3.0)

| piece | where | reused for |
|---|---|---|
| fix registry: `RegisterFixer` / `RegisterFileFixer` / `RegisterSidecarFixer`, `IsFixableRule`, `IsRiskyFixRule`, `IsSingleFixOnlyRule`, `MarkFixManualOnly`, `IsFixOptIn`, `NoteFixRefusal` | `src\lint\DRagLint.Lint.Autofix.pas` | the tier classifier sits beside these predicates; suggestion tier = the single-fix-only mechanism (missing-doc) generalised |
| batch planner + JSON rows (`fixable`, `applied`, `preview`, `risky`, `deferred`, `declined`, `dropped_reason`, `projects`) | `DRagLint.CLI.FinalizeAndOutput` (`src\cli\DRagLint.CLI.pas` ~15400-15730) | new row fields `fix_tier`, `possible_reason`, `suggestion` |
| naming renames (local-var-casing, const-casing, field-name-prefix, ...) with safety nets `dfm-referenced`, `dfm-unindexed`, `with-block`, multi-owner discovery (`PlanMultiOwnerNaming`, `rename-owners`, owner `dropped` when a counterpart is unverified/stale) | `DRagLint.CLI.pas` 14400-14665, `src\refactor\DRagLint.Refactor.NamingFix.pas` | every skip / drop becomes `possible` + reason instead of a silent non-fix |
| rename prover: published / streamed field + property checks, text-DFM rewrite, `CheckNameInStrings` | `src\refactor\DRagLint.Refactor.RenameProof.pas` (`TProver.CheckDfmNames` 2711) | the new `name-in-string` and `published` nets call the prover's checks, not a copy |
| `rename --kind symbol` (cross-unit, proof-gated, compile gate) | `DRagLint.Refactor.Rename` | the human path for a `possible` rename: the diff names the exact `rename` command |
| with-statement fixer = unwith plan + BEFORE proof + AFTER proof (re-index into a DB copy) | `src\lint\fixers\DRagLint.Fix.V151.Legacy.pas` `FixWith` 173; `drag-lint unwith` | "only where the resolver is certain" is already its contract; a declined proof becomes `possible / resolver-uncertain` |
| manual-min-max: hit carries a fix only for Integer/Int64 operands and ordered constant bounds | `src\lint\v210\DRagLint.V210.ManualMinMax.pas` | non-fixable hits become `possible / nan-semantics` or `unordered-bounds`; one new net: `name-shadowed` |
| ifthen-to-if-expression fixer with the FIXCOMPILE declines (generic arms, array-concat arms) | `src\lint\fixers\DRagLint.Fix.Expr.pas` | declines become `possible / dcc-shape`; new: literal-arm `IfThen()` must fix (today declined, see 3) |
| is-not-operator: sidecar template `({x} is not {t})`, needs_compiler 37 | `rules\is-not-operator.json` | unchanged; `certain` when the target compiler gate passes, else `possible / target-compiler` |
| raise-bare-exception: store-backed rewrite to the generated class | `FIXABLE_RULE_IDS`, `BuildExceptionRewriteEdits` | moves to the suggestion tier (O-FP10) |
| edit applier: `ExpectText` per edit (stale -> declined), `AtomGroup`, `DeferConflictingFixes`, `.bak` unless `--no-backup` | `src\refactor\DRagLint.Refactor.TextEdit.pas` `TTextEditApplier` 222 | the encoding contract (5.3) is asserted at this one write point |
| compile gate: `--project` + `ApplyEditsGatedRetry`, `--compile-gate/--no-compile-gate`, `--verify-edits` | `DRagLint.CLI.pas` 15680 | user `--fix --apply --project` keeps it; DL self-apply uses build + battery instead (6) |
| refactor-preview/1 (files with unified hunks) | `src\refactor\DRagLint.Refactor.Preview.pas` | `--diff` and `--preview-json` for lint / lint-all `--fix` render the SAME edit set through it |
| YADF formatter (`format`) | `DRagLint.CLI.Format` | NOT in the fix path: a fix must not reformat. Listed only to rule it out (a formatter pass would make every fix diff unreviewable) |
| convert-apply write path | `DRagLint.Convert.Apply` | not reused for code fixes (it rewrites .dfm + retypes; different contract). Its encoding guard (`--raise-encoding`) is the model for 5.3's refusal |
| rule-filtered batch (`lint-all --rule X --fix --apply` touches only X) | LINTFIX22 deddfe695, INBOX-lintall-fix-apply-ignores-rule-filter (closed) | the self-apply batches (6) rely on it; a RED test re-pins it for the tier rules |

## 2. Tiers (the contract every fix row carries)

| tier | meaning | batch `--fix --apply` | single `--fix-line L --fix-rule R --apply` | IDE Fix all / Fix it |
|---|---|---|---|---|
| `certain` | the fixer planned edits AND every safety net for the rule passed | written | written | Fix all writes; Fix it writes |
| `possible` | a fix is imaginable, but one named net could not prove it safe | never | never (the row names the `rename` / `unwith` command that carries its own proof) | listed, not written |
| `suggestion` | the rule's fix is a design change; DL only says what to do | never | raise-bare-exception: written (single-fix-only, as missing-doc today); concat-in-loop / mutable-global-variable: no edit exists | message + suggestion text |

`risky` stays an independent flag (behaviour-changing by intent, e.g. off-by-one-count); it does not change
the tier. `fixable` keeps its meaning (a fixer is registered). `preview`/`applied` keep theirs; they are now
true only for `certain` rows.

### 2.1 Per-rule tier map (O-FP10)

| rule | tier when the nets pass | nets (-> `possible` with this reason) |
|---|---|---|
| local-var-casing | certain | `rule-fixer-disagree` (rule fires, synthesizer says the name conforms: see 3, `Name_`) |
| const-casing | certain | `cross-project-unverified`, `cross-project-stale`, `cross-project-referenced`, `name-in-string`, `dfm-referenced` |
| identifier-case-mismatch | certain (a re-case never changes a Delphi binding) | `in-asm` (asm blocks are left alone) |
| is-not-operator | certain | `target-compiler` (run targets < 37) |
| ifthen-to-if-expression | certain | `dcc-shape` (FIXCOMPILE declines), `arm-evaluation` (an `IfThen()` arm that calls, dereferences or indexes: IfThen evaluates both arms, the if-expression one) |
| field-name-prefix | certain | `published`, `dfm-streamed`, `dfm-unindexed`, `rtti-mapped`, `name-in-string`, `cross-project-*`, `with-block` |
| with-statement | certain (unwith BEFORE + AFTER proof) | `resolver-uncertain` (any unwith refusal or a failed after-proof; the refusal text is kept) |
| manual-min-max | certain (Integer/Int64 operands, ordered constant bounds) | `nan-semantics` (floating operand), `unordered-bounds`, `name-shadowed` (a `Min`/`Max`/`EnsureRange` other than System.Math's would bind after the uses-add) |
| raise-bare-exception | suggestion | -- |
| mutable-global-variable | suggestion (text: "move behind a function / class var with an accessor") | -- |
| concat-in-loop | suggestion (text: "build with TStringBuilder or collect and string.Join") | -- |

Every other fixable rule: `certain` when its fixer plans edits, `possible / declined` when it declines; no
behaviour change for them beyond the new fields.

2.7: a fix is `certain` only if a fixture with the edge inputs was compiled and run before and after it with the same result, or if it
touches only comments, layout or text that the compiler proves equal; every other fix is `possible` (`UNPROVEN_RULES` lists those that nobody
has run yet: write the fixture, then take the rule off the list). `RESULT_CHANGING_RULES` (`DRagLint.Lint.FixTier.pas`) lists the
fixes that change one everywhere, `ResultMayDiffer` (`DRagLint.Lint.FixProof.pas`) proves the others per place; both give
`possible / result-may-differ`, written when `--fix-rule` names the rule. Conditions per rule: `docs\wiki\autofix-tiers.md`;
fixtures with the edge inputs: `tests\autofix\v270-edge`.

2.8: `commented-out-code` on a comment of several lines is `possible / text-may-be-wanted` (`DRagLint.Lint.CommentBlock.pas`); on one line
it stays `certain`, so `rules --json` keeps `auto` for the rule.

Reasons common to every rename-backed rule (measured on 2.3.0 fixtures, they exist today as stderr notes):
`no-library` (the naming proof needs the platform library: `refused [no-library]`), `not-proved` (an
occurrence the index holds no ref for: `refused [no-ref-occurrence]`), `stale-edit` (today's
`DECLINE_STALE_REASON`). Each stderr refusal maps to exactly one code; the stderr line stays.

### 2.1a Overlapping certain fixes

Two rules can fix the same statement: `if A < B then M:= A else M:= B` is both ifthen-to-if-expression and
manual-min-max. Today `DeferConflictingFixes` keeps whichever came first in the pass (measured: uA kept
manual-min-max, uS kept ifthen) and the loser shows `deferred` -- the result depends on pass order, and the
next run then sees an if-expression. 2.4: a fixed precedence list (more specific first: manual-min-max >
ifthen-to-if-expression; is-not-operator > nonminimal-bool) decides; the loser row gets `superseded_by:
<rule>` and no edit, and is not counted as deferred. Rules not in the list keep today's first-wins.

### 2.2 The four new nets

1. **rtti-mapped** (field-name-prefix, const-casing on a class const): the field or its class (or an ancestor
   in the index) carries an attribute, OR the class is passed to a known RTTI-by-name consumer in the project or
   a counterpart (`TJson.*`, `TJsonSerializer`, `TRttiContext.GetType(...).GetField/GetProperty`, the ORM
   mapping attributes named in `drag-lint-lint.json` key `autofix.rtti_mappers`). Facts read: the attributes
   index fact (already used by debug-display-placeholder) + call edges. No extraction change.
2. **name-in-string**: the old name is a whole string literal anywhere in the project or a counterpart
   (`FindField('Title')`, `GetField('Title')`, a SQL column list). Reuses `TProver.CheckNameInStrings`
   (RenameProof) -- called, not copied.
3. **cross-project-referenced**: for a non-local symbol, every counterpart DB (`--counterpart-db`, `--shared-db`,
   manifest owners) is searched BY NAME (unresolved refs and text count). Any hit -> possible. A counterpart
   that is a folder DB or not fresh -> `cross-project-unverified` / `-stale` (today's `dropped_reason`, renamed
   to a reason code). Locals (local-var-casing) and re-cases (identifier-case-mismatch) skip this net: they
   cannot cross a unit.
4. **name-shadowed** (manual-min-max): after the planned uses-add, the resolver must bind the new `Min` /
   `Max` / `EnsureRange` call to System.Math. A same-named routine in the unit itself, an earlier-in-scope
   unit, or a class member of the enclosing type -> possible.

## 3. Measured on DL self (FPMEAS24A copy, 2.3.0 engine, preview only)

Command (private engine `E:\lanes-scratch\v240\DLAUTOFIX24\engine`, scratch DB copies, read-only on the tree --
`git status --porcelain` identical before/after, 335 s):
`lint-all --db drag-lint.sqlite --counterpart-db DLTester1.sqlite --library-db library-Win64-D13.sqlite
--rule <the 11 ids> --fix --json`

| rule | findings | fixable today (preview=true) | possible today | of which reason |
|---|---|---|---|---|
| identifier-case-mismatch | 119 | 119 | 0 | -- |
| manual-min-max | 125 | 79 | 46 | non-Integer operands / bounds (rule's own fix gate) |
| local-var-casing | 33 | 30 | 3 | rule-fixer-disagree: `Name_`, `ClassName_`, `Text_` (Convert.Apply 2173, 5044) |
| ifthen-to-if-expression | 19 | 2 | 17 | 7 literal-arm `IfThen()` the fixer does not handle (should be certain, RED test), 10 statement shapes it declines |
| is-not-operator | 2 | 2 | 0 | -- |
| const-casing | 1 | 0 | 1 | cross-project-unverified (DLTester1 is a folder DB) |
| field-name-prefix | 0 | -- | -- | DL is clean; corpus B (a user project) has 69 |
| with-statement | 0 | -- | -- | DL is clean; corpus B has 375 |
| raise-bare-exception | 0 | -- | -- | suggestion; corpus B has 68 |
| mutable-global-variable | 20 | -- | -- | suggestion (no fixer) |
| concat-in-loop | 353 | -- | -- | suggestion (no fixer) |
| **total** | **672** | **232** | **67** | + 373 suggestion |

After the 2.4 change the expected DL split is: certain 239 (232 + the 7 literal IfThen), possible 60,
suggestion 373. DLSELFFIX24 must reproduce these numbers before it writes anything (6, step 0).

## 4. CLI surface (for `--help`, README, AI-USAGE and featuregen)

No new verb. Changes on `lint` and `lint-all` (both scopes, same behaviour):

```
drag-lint lint-all --db <db> --fix [--diff | --preview-json] [--json]           (plan; writes nothing)
drag-lint lint-all --db <db> --fix --apply [--project <X.dproj>] [--no-backup]   (writes the CERTAIN tier only)
drag-lint lint     <f.pas> --db <db> --fix [--diff | --preview-json] [--apply]
```

* `--diff` (new on lint / lint-all `--fix`; today only on `format`): prints a unified diff of the certain edits,
  then a `possible:` section (one line per finding: file:line rule reason, and the proof-carrying command, e.g.
  `drag-lint rename --kind symbol --name uA.TBox.Title --to FTitle --plan --db <db>`), then a `suggestion:`
  section. Writes nothing. Exit 0.
* `--preview-json` (today wired for extract-constant only): the same edit set as one refactor-preview/1
  document; possible/suggestion rows go in its `notes`.
* `--json` rows gain `fix_tier` (`certain|possible|suggestion|none`), `possible_reason` (codes in 2.1),
  `superseded_by` (2.1a) and `suggestion` (text, suggestion tier only). `rules --json` gains `fix_tier` per rule: `auto`, `auto-guarded`
  (has nets), `resolver-certain`, `suggestion`, `none`.
* Text summary line: `fix: N certain (applied|planned), M possible (<reason>=k, ...), K suggestion`.
* No `--fix-tier` flag: the tier is not a user dial (a "possible" write is exactly what O-FP10 forbids).
  The `autofix_off` brake and `--rule`/`--disable` narrowing stay as they are.

featuregen: new entry `autofix-tiers` (group `linting`, owner ENGINE, wiki page `autofix-tiers`), surfaces
`cli:lint --fix --diff ;; cli:lint-all --fix --diff ;; cli:rules --json`; add `--diff` and `--preview-json`
to the `lint` and `lint-all` flag lists of `autofix-wave` and `fix-all-in-project`; IDE surfaces unchanged
(owner step: Fix all in project shows possible rows unwritten). README "Autofix" paragraph + AI-USAGE verb
table: the three tiers and `--diff`. `run_docs_sync_guard.ps1` then `featuregen normalise` + `build --all`.

## 5. The fix-safety contract (what the RED tests pin)

1. **Certainty**: a row is `certain` only when the fixer planned edits and every net of its rule passed;
   every other outcome is `possible` with exactly one reason code (the first net that failed). A batch writes
   certain rows only. Positive controls: attribute-mapped field, string-named field, shadowed Min, IfThen with
   a dereferencing arm, floating min/max, with on an unresolvable target, raise-bare-exception -- none written.
2. **DFM / RTTI / cross-project** via counterpart DBs: nets 2.2 (1)-(3) + the existing dfm nets; a counterpart
   that cannot be verified never yields certain.
3. **Encoding**: `TTextEditApplier` keeps each file's bytes outside the edits: line endings as found (CRLF stays
   CRLF, an LF-only file stays LF -- preserve, not normalise), no BOM added or dropped, and an edit text with a
   char > 127 into a 7-bit file refuses that FILE (all its edits) with `possible / encoding` -- never a
   half-written file.
4. **Idempotence**: a second `--fix --apply` on the fixed tree plans 0 certain edits and leaves every byte
   (md5) unchanged.
5. **Re-lint zero**: after apply + incremental reindex, `lint-all --rule <rules fixed>` reports 0 findings at
   the certain sites; the possible and suggestion findings are still reported (their count is unchanged --
   the control that the re-lint actually ran).
6. **Rule filter**: `--rule X --fix --apply` writes only X's certain edits (LINTFIX22, re-pinned).
7. **No behaviour change**: user projects -- the compile gate with `--project`; DL -- build + DLTester
   between batches (6). A fix row is never `certain` because "it compiled": compile is a gate, not a proof.

## 6. Self-apply procedure (DLSELFFIX24 + DLREDOC24)

Runs on a lane worktree of DL after DLAUTOFIX24 is merged into the 2.4 integration branch. Engine = the lane's
private build; DB = `<wt>\_D-RAG` copy made by `index --project <wt>\src\cli\drag-lint.dproj --db <scratch db>`
(never a real DB). Each batch is one commit with a pathspec, so a red battery reverts one batch.

| step | what | gate before the next step |
|---|---|---|
| 0 | `lint-all --fix --json` on the fresh index; compare the tier counts with section 3's expected split (+-0; a drift is explained in NOTES before anything is written) | counts recorded |
| B1 | `--rule identifier-case-mismatch,is-not-operator --fix --apply` (~121 edits, ~94 files; pure re-case + template) | build -NoStage; DLTester areas `fix,v210autofixa,v210autofixb,v210autofixc,v240dlautofix24` |
| B2 | `--rule local-var-casing,const-casing --fix --apply` (~30 renames, 7 files) | build; same areas + `refactor` areas |
| B3 | `--rule ifthen-to-if-expression --fix --apply` (~9 edits) | build; areas |
| B4 | `--rule manual-min-max --fix --apply` (~79 edits, ~71 files, adds System.Math to uses) | build; **full battery** (first full run) |
| B5 | `--rule field-name-prefix,with-statement --fix --apply` (expected 0 on DL; kept so self-LoopZero runs the same list every release) | none if 0 edits |
| R1 (DLREDOC24) | `document --project <wt>\src\cli\drag-lint.dproj --apply --reindex --db <db>` (autodoc facts-only; no stubs) | build; areas `doc1,d2b3,d2b4,v220docrefresh,v220docrefuse` |
| R2 | `index --project ... --db <db>` (incremental), then `lint-all --rule doc-engine-refresh,doc-drift --fix --apply` in folder slices of <= 40 files (src\cli, src\lint, src\refactor, src\index, rest) | build + doc areas after each slice |
| R3 | reindex; `lint-all --rule doc-engine-refresh,doc-drift,doc-malformed-summary,doc-placeholder,missing-doc` -> 0, or each survivor a `dl:ok` with reason (missing-doc 735 on 54 files today: documented by R1 where public; the rest is private/handler and gets the rule's own exemptions or dl:ok) | **full battery** (second full run) |
| E | `lint-all` ALL rules on the changed units (lint rule of the lane); ledger counts per batch: certain applied, possible left (by reason), suggestion left | -- |

Batch size rule: at most ~120 edits or ~100 files per batch, so one build (~40 s) + the targeted areas (~10 min)
fits between batches; two full batteries (~1 h each) for the whole run. A red build or battery: revert that
batch's commit, file the fixer defect as a RED test in `v240dlautofix24`, re-run the batch without the bad
sites (`--disable` is not enough: use `--fix-line` exclusion via a dl:ok with reason only if the fixer cannot be
fixed in the lane).

Every self-LoopZero (loopzero skill, DL itself): after the reindex and before triage, run B1-B5 + R1-R3 as one
step with the same gates; the possible/suggestion rows go into triage like any other finding.

## 7. Tests (written, not compiled -- `tests\dltester\areas\v240dlautofix24`)

`DLT.V240dlautofix24.Tiers` (fixtures uA: naming + modern rules; uS: shadowed Min; uW: with; uE: LF-only file;
uX + counterpart: cross-project const). RED on 2.3.0 = every assertion on `fix_tier` / `possible_reason` /
`suggestion` (the fields do not exist), `--diff` (unknown flag), literal-arm IfThen (fixer declines),
shadowed Min (no net), attribute- and string-named field (no net), cross-project-referenced const (no net).
GREEN on 2.3.0 by design (regression controls): the certain fixes that ship today (re-case, is-not, local
rename, field prefix of a plain field, Integer min/max), CRLF preserved, idempotence, re-lint zero.

Pre-check on the 2.3.0 engine (no compiler needed; the fixtures materialised under the lane scratch and
planned with `lint-all --fix --json`): RED for the right reason -- literal IfThen not previewed; Title (string-
named) previewed as a rename; cMaxItems previewed although the counterpart names it; Tag refused only by
`[no-ref-occurrence]` (an index gap, not a net); min-max vs ifthen winner differs between uA and uS. GREEN as
designed -- Count, itemCount, itemtotal, is-not, with on the local record previewed; with on TPoint (no
library) not previewed. Without `--library-db` every field rename is refused `[no-library]`, so the test copies
the platform library once (as DLT.T4fs13 does).

## 8. Open points for the owner (NOTES.md, not blocking)

* O1: `IfThen(X <> nil, X.Name, '')` -> if-expression removes an access violation (IfThen evaluates both arms).
  Designed as `possible / arm-evaluation` (no behaviour change allowed by O-FP10). A yes makes it certain+risky.
* O2: `Name_` style locals: the rule fires, the fixer says they conform. Designed as `possible /
  rule-fixer-disagree`; the real fix is the rule (accept a trailing underscore) -- FP-CANDIDATES row.

## 9. As built (2.4, after "Delphi back") -- where the build differs from sections 2-8

* Owner rulings (PLAN-240-FP 7): **O1** -- the arm-evaluation net belongs to `ifthen-both-branches` (the rule that
  fires on a non-inert IfThen arm; `ifthen-to-if-expression` fires on two literal arms only). Every such row is
  `possible / arm-evaluation`; the warning gains a sentence where an arm dereferences what the condition guards
  (`IfThen(X <> nil, X.ClassName, '')` -> "a possible access violation"); a NEW on-request fixer rewrites ONE site
  to an if-expression (`--fix-line L --fix-rule ifthen-both-branches`), registered risky (the IDE buffer path never
  runs it). Identical arms (Pattern D) keep their sidecar fix. **O2** -- `local-var-casing` judges the stem without
  trailing underscores (`Name_`, `Text_`, `ClassName_` silent), so the `rule-fixer-disagree` reason is gone.
* **name-shadowed dropped**: `manual-min-max` already writes `System.Math.Min(A, B)` QUALIFIED, so a `Min` of the
  unit (uS) cannot take the call: uS stays `certain`. The RED tests that assumed a bare `Min(...)` were corrected
  (ShadowedMinStaysCertainQualified, BatchQualifiesShadowedMin, and the uA regex).
* **rtti-mapped** reads attributes from the source (on the field line, the line above it, or above its class
  header); the RTTI-consumer call search (`TJson.*`, `GetField(...)`) and the `autofix.rtti_mappers` config key are
  NOT built -- a string-named use is caught by `name-in-string` instead.
* **name-in-string** reads every Pascal file of the run's index (plus the findings' own units) once per run.
* **cross-project-referenced** asks each `--counterpart-db` for a symbol or a reference by that name (refs by name,
  in SQLite). `--shared-db` and manifest owners keep today's multi-owner rename planning (`cross-project-*` from a
  dropped plan).
* Reasons after the fixers: `operand-type` (new: manual-min-max operands not proven Integer / Int64), set by the rule
  in a new `TLintFinding.NoFixReason` field (never serialised; not part of extraction).
* `--preview-json` on `lint-all --fix` is NOT added (the verb is outside PREVIEW_JSON_VERBS; `lint --fix
  --preview-json` already renders every planned edit). The encoding refusal of 5.3 is the applier's existing
  ansi-misfit guard; no new code.
* Code: `src\lint\DRagLint.Lint.FixTier.pas` (tables, nets, tier book), the `--fix` step of
  `DRagLint.CLI.FinalizeAndOutput` (pre-fix nets, `ResolveFixTiers`, `FixTierSummaryLine`, `EmitFixDiff`).

## 10. Proofs per place (2.8)

* `DRagLint.Lint.FixPlace.WhyPossible(finding)` answers '' when the fix of a result-changing rule changes nothing at this place, else the
  reason. `TFixNets.PreReason` asks it for the rules of RESULT_CHANGING_RULES / _MORE / UNPROVEN_RULES. The rules with a proof are in
  PROVED_AT_PLACE; the others have one sentence in NEVER saying what the fix always changes.
* `DRagLint.Lint.FixUsesOrder` proves that a moved unit leaves the order of the initialization code alone. Model: depth-first post-order
  over the uses clauses. If each unit with code that M brings in is already brought in by an earlier unit A of the clause (and neither
  reaches the host), the units left for M run no code, so their position is not felt. A library unit counts as one with code and is not
  followed: it has to be named by a project unit on the way of A.
* An "act" is a node that may run foreign code or store through a reference (`CollectActs`). No proof asks the purity fact of the index: it has been wrong. Plain RTL functions and the
  members of a container this routine created and keeps are no acts.
* A bare RTL name (`StrToInt`, `TStringList`, `FreeAndNil`, `Exception`) counts as the RTL's only when no unit of the project declares it
  and every other used unit is known to a library that does not declare it either (`IsRtlName`).
* Fixtures: `tests\autofix\v280-edge`, area `v280fixproof28`. A new proof needs a Fix.. routine and at least five Keep.. routines.
* Not proved: programs in which another thread writes the field or list of a loop; inlined assembler; platforms other than Win32 / Win64.