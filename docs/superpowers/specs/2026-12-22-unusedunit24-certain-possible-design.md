# UNUSEDUNIT24 -- certain / possible for unused-unit-in-uses and uses-movable-to-implementation

Lane UNUSEDUNIT24 (2.4, wave 0-D, design only; no compiler). Owner ruling O-FP4 (PLAN-240-FP.md section 6):
two categories. **certain** = auto-fixable. **possible** = a warning that names its reason, never auto-fixed.
Seven side-effect checks, all in 2.4. Replaces FPFIX24-4 P1 "demote to hint".

RED tests: `tests\dltester\areas\v240unusedunit24\DLT.V240unusedunit24.Certainty.pas` (written, not compiled).

## 1. What the rules do today (base v2.3.0)

### unused-unit-in-uses (`TProjectLintRules.Run`, DRagLint.Lint.ProjectRules.pas ~5870-6097)
A uses entry of a `.pas` is a finding when no name the file references (refs NameText + ReceiverText, attribute
names, sibling-.dfm component class names (B6), inline-callee units, InlineNeeds) is in the used unit's export set
(`ExportNamesFor`, type-helper members included). Skips: self, `IsSideEffectUnit` allow-list unless INITDEP says
Dead, IDE-required cx/dx units of a DevExpress .dfm, System/SysInit, an unseen unit (empty export set).

The "possible" sub-kind today is **severity + message text**, there is no field:

| today's shape (message) | severity | fixer | measured rows (dedup.) |
|---|---|---|---|
| `... possible dead import. It HAS an initialization section ... VERIFY BEFORE REMOVING.` (+ `references: X`) | info | declined (`ContainsText(Message,'HAS an initialization section')`) | 1564 |
| `... dead import. Type-helper members ... no initialization section.` | warning | removed | 1727 |
| `... dead import. Its initialization section only assigns the unit's own variables` (`InitSectionInfo = '#'`) | warning | removed | 2 |
| `... dead import. ... registers only into X ... (init-dependency facts)` (`CInitDepDead`) | warning | removed | 0 |

Excluded outright (no finding at all): a unit with a finalization section or class constructor/destructor but no
initialization (`UnitHasSideEffectSection and not HasInit`, D3); FireDAC registration prefixes
(`IsRegistrationUnit`); an init section naming RegisterTestFixture; INITDEP `CInitDepNeeded`.

### uses-movable-to-implementation (`CollectUsesMovableToImplementation`, ~2890)
One `hint` per interface uses entry whose `TUsesAuditor.Audit` verdict is MOVE: refs credited (by resolved
symbol, `UnitsCredited`) to the unit appear only after the `implementation` line. No side-effect check at all.
Fixer `FixUsesMovable` (DRagLint.Fix.ProjectWide.pas:413) moves every finding it can lay out.

### Fix-apply path
`lint|lint-all --fix --fix-rule <id> --apply` -> `FixUnusedUnits` (DRagLint.Fix.Store.pas:304; per file,
stale-span guard, `RemoveUsesEntry`) and `FixUsesMovable`. The only "do not fix" signal is the message substring above.

## 2. Design

### 2.1 The category is a field, not a message substring
* `TLintFinding.Certainty: string` -- `''` (rule has no categories), `'certain'`, `'possible'` (DocInsight on the
  field). `Default()` zeroes it. Serialised to `--json` as `"certainty"` only when set, to the LSP diagnostic
  `data`, **and to the rule cache** (a cache hit must not turn every finding into `''` and silently stop the fix).
* `TLintFinding.Reasons: string` -- comma list of reason codes (below) for a possible finding; `''` otherwise.
* Message: certain = `Unit 'X' ... -- dead import.` (the reason the fixer may act on: "linked anyway" or "no
  effect"); possible = `Unit 'X' ... -- POSSIBLE dead import (<code>: <detail>[; <code>: <detail>]). Not
  auto-fixed: <one-line why>.` The code list is stable text (tests match it); the detail names the evidence
  (callee, class, line, directive).
* Severity: unused-unit-in-uses = `warning` for BOTH (owner: possible = a warning naming the reason; today's
  `info` goes). uses-movable-to-implementation keeps `hint` for both (no severity change on 1064 rows without an
  owner yes; see NOTES question Q1).
* Fixers key on `Certainty = 'certain'` only. `FixUnusedUnits` drops the `ContainsText` test. `FixUsesMovable`
  declines `possible`. A finding with `Certainty = ''` (old cache, foreign producer) is declined: fail CLOSED.

### 2.2 The "linked anyway" gate (decides most of today's 1564 info rows)
Removing an import can only lose a side effect if it UNLINKS the unit. If the unit stays reachable from the project
through another edge, its initialization, finalization, class constructors, registrations, streamed classes and
`{$R}` resources all stay in the exe. So checks 1, 2, 3, 7 apply only to a unit that is **not anchored**:

* anchored = reachable from the project roots (every project file, `.dpr` included -- `ReachWithout`'s root set)
  over uses edges, with the edge `host -> U` removed **and every other edge that is itself an unused-unit candidate
  removed** (the fixer applies all certain removals in one run; an anchor must survive the batch). Library edges
  come from the library store (`UsesOfUnit`). Implementation: `ReachWithoutEdges(ACanon, AExcluded)` beside
  `ReachWithout`, computed once per run after the candidate pass (two-pass: collect candidates, then classify).
* init-order caveat: when U is anchored but the HOST has its own initialization/finalization section and U has an
  effect (check 1), removal can reorder initialization -> possible `init-order`.

### 2.3 The seven checks

| # | check | applies to | class | facts it reads | reason code |
|---|---|---|---|---|---|
| 1 | init / finalization / class ctor-dtor that calls or assigns into ANOTHER unit; own-unit-only = harmless | unused (not anchored); movable: n/a (moving keeps the link) | **index-fact** | `skInitialization`/`skFinalization` child markers, `refs.enclosing_symbol_id` (ResolveSectionEnclosing, resolver >= 1.20.0-alpha), class methods `is_class_method=1` ctor/dtor, `init_deps` (INITDEP) | `init-effect` |
| 2 | registration call (RegisterClass(es), RegisterComponents, Register*Wizard, RegisterStyleHook, TStyleManager.*, RegisterFileFormat, FDPhys driver links, kbmMWRegister*, ...) | unused (not anchored) | **index-fact** (same section refs, NameText against a catalogue `rules\registration-calls.txt`; `IsRegistrationUnit` prefixes fold in) | refs in the sections of check 1 | `registration` |
| 3 | class streamed by a .dfm (any project .dfm, not only the sibling) | unused (not anchored); movable: the host's sibling .dfm streams a class of U and the interface declares no field of it | **index-fact** | `dfm_objects.class_name` / DFM component `signature`, U's class symbols | `dfm-streamed` |
| 4 | interposer class (`TX = class(Other.TX)`) | movable: U declares an interposer whose name the host's INTERFACE references; unused: U declares one and the host's sibling .dfm streams that name (today B6 already calls it used -> 0 expected) | **index-fact** | `type_ancestors` ordinal 0, last segment = own name | `interposer` |
| 5 | name shadowing / resolution change | movable: a name the host references is a top-level export of U and is bound (`refs.symbol_id`) to another unit; moving U later in scope order can rebind it. unused: no current finding changes (a referenced export already counts as use; the reverse FN is a 2.5 recall item) | **index-fact** | refs.symbol_id -> symbols.file_id; U's top-level symbols | `shadowing` |
| 6 | use under an unparsed `{$IFDEF}` | both: the HOST has an inactive region (`pp_regions.active=0`) in the section that matters (whole file for unused; interface for movable) whose raw text names U or one of U's exports; also a uses entry that itself sits inside a conditional region | **index-fact + source read** (regions from the index; the inactive bytes are not parsed, so their tokens come from the host text the lint pass already reads; unreadable host = possible) | `pp_regions`, host source | `inactive-branch` |
| 7 | `{$R}` / `{$RESOURCE}` in the used unit | unused (not anchored); movable: n/a | **source read** today (pp_directives records only conditional/define/include). Alternative **extraction change** (emit R/RESOURCE rows into `pp_directives`) = extractor bump -> NOT in this lane; queued for the INTRES/2.6 bump slot. Same scan as `V151.DFMA.HasFormResourceDirective`, cached per unit, run only for non-anchored candidates | U's source | `resource` |

Extraction change needed: **none for 2.4** (check 7 by source read). Flag: if INTRES24 prefers check 7 from the
index, that is an extractor change (pp_directives rows) and rides the ONE 2.4 extractor bump.

A candidate with no possible reason is **certain**. Every doubt is possible, never certain: facts from a resolver
older than 1.20.0-alpha, a unit in no store, a used unit whose source cannot be read when check 7 needs it,
incomplete `init_deps` (`?` target) on a non-anchored unit.

### 2.4 What changes for each of today's shapes
* info "HAS an initialization section" -> certain when anchored (and no 4/5/6), else possible with the named reason.
* finalization-only / class-ctor-only units (excluded today) -> now REPORTED: certain when their sections are own-unit-only or the unit is anchored, else possible.
* warning "no initialization section" -> certain unless 3/6/7 (not anchored) or 6 fires.
* movable -> certain unless 3/4/5/6.

## 3. Measured today, predicted after (FPMEAS24A-D JSON, engine 2.3.0, DB copies E:\lanes-scratch\v240\_dbs)

Raw rows: unused-unit-in-uses 6933 (P_INIT 3656, plain 3275, idle 2) = plan total; uses-movable 1064 = plan total
(positive control on the extraction). Deduplicated by (rule, file, unit) across corpora: 3293 / 972.

| unused-unit-in-uses (3293 dedup.) | rows | predicted |
|---|---|---|
| P_INIT, anchored in the project or in the VCL/Data.DB/System.Classes library closure | 1537 | certain |
| P_INIT, not anchored (14 also carry `{$R}`) | 27 | possible (init-effect / registration / resource) |
| plain, anchored | 1617 | certain |
| plain, not anchored, U declares a dfm-streamed class | 9 | possible (dfm-streamed) |
| plain, not anchored, no dfm class, no `{$R}` | 101 | certain |
| idle | 2 | certain |
| host file has ANY inactive region (upper bound for check 6, before the text scan) | 112 | some -> possible |

**Prediction: possible 36..148, certain 3145..3257 of 3293** (today: 1729 fixable, 1564 declined). Top P_INIT
units: Data.FmtBcd 279, Data.SqlTimSt 251, Data.DB 153, FireDAC.Comp.Client 147, System.Classes 144,
Spring.Container 140 -- all anchored (Data.DB links FmtBcd/SqlTimSt itself).
Proxy limits: "anchored" = another project file lists U as a non-flagged import, or U is in the library closure of
Vcl.Forms + System.Classes + Data.DB (107 units); the real gate walks the project's own graph. Init-order caveat not
measured.

| uses-movable-to-implementation (1064 raw) | rows | predicted |
|---|---|---|
| host references a top-level export name of U bound to another unit (check 5 upper bound, all sections) | 171 | possible (shadowing) |
| U declares an interposer | 0 | -- |
| host has an inactive region (check 6 upper bound, dedup.) | 31 | some -> possible |

**Prediction: possible ~171..200 (16-19 %), certain ~860..890.**

Scripts: inline PowerShell over the FPMEAS JSON + `drag-lint sql` on the copies; data in
`E:\lanes-scratch\v240\UNUSEDUNIT24\scratch\` (findings.csv, uu-reach.csv, pinit-lib64.json, reach.txt, mv-*.json).

## 4. Tests (RED on v2.3.0, written not compiled)
`DLT.V240unusedunit24.Certainty` -- one scratch project, indexed with the lane engine, `lint-all --json` and
`lint-all --fix --apply`. Checks (c = control):

| id | asserts | RED today because |
|---|---|---|
| json_parsed (c) | both rules fire, JSON parsed, rows > 0 | -- (vacuity guard) |
| certainty_on_every_row | every row of both rules carries `certainty` | no field |
| c1_init_effect_possible | uInitCalls (init calls uSink.DoIt) -> possible, `init-effect`, names DoIt | info, no field |
| c1_fin_own_only_certain | uIdleFin (init + finalization, own vars only) -> certain | info "HAS an initialization" |
| c1_ctor_own_only_certain | uCtorOwn (class ctor, own class var only) -> reported, certain | not reported (D3) |
| c1_ctor_effect_possible | uCtorCalls (class ctor calls uSink.DoIt) -> possible, `init-effect` | not reported |
| c2_registration_possible | uRegCls (init RegisterClass) -> possible, `registration`, names RegisterClass | info, no reason code |
| c2_anchored_certain | uRegAnch (same body, used by uUser) -> certain, "linked" | info |
| c8_init_order_possible | uHostInit (own init) lists anchored uRegAnch -> possible, `init-order` | info, no code |
| c3_dfm_possible | uWidget (TWidget streamed by uOther.dfm, no field) -> possible, `dfm-streamed`, names TWidget | warning, fixable |
| c3_ctl_certain (c) | uWidget2 (not streamed) -> certain | -- |
| c6_inactive_possible | uCond (CondFunc named only inside `{$IFDEF DL_NEVER_DEFINED}`) -> possible, `inactive-branch` | warning, fixable |
| c6_ctl_certain (c) | uCond2 (same host, not named in the region) -> certain | -- |
| c7_resource_possible | uRes (`{$R uRes.res}`) -> possible, `resource` | warning, fixable |
| c7_ctl_certain (c) | uNoRes -> certain | -- |
| m4_interposer_possible | uInterp (`TPanelX = class(uBase.TPanelX)`, host interface names TPanelX) -> possible, `interposer` | hint, no field |
| m5_shadow_possible | uShA (exports Fmt, host's Fmt bound to uShB) -> possible, `shadowing`, names Fmt | hint, no field |
| m_ctl_certain (c) | uPlainM -> certain | -- |
| fix_keeps_possible | after `--fix --fix-rule unused-unit-in-uses --apply`: every possible unit still in uHostU, uWidget2/uCond2/uNoRes/uIdleFin gone | fixer removes uWidget/uCond/uRes |
| fix_removed_some (c) | the fixer removed at least the certain controls (not dead) | -- |
| mfix_keeps_possible | after the movable fix: uPlainM below `implementation`, uInterp and uShA still above it | fixer moves all three |

## 5. Not in this lane / open
* Q1 (owner): uses-movable possible severity -- keep `hint` (design default) or raise to `warning` per the literal ruling.
* unused-unit shadowing FN (a unit "used" only by a name bound elsewhere) -- recall work, 2.5.
* Hub files touched at implementation: DRagLint.Core.Model.pas (field), DRagLint.Lint.ProjectRules.pas,
  DRagLint.Fix.Store.pas, DRagLint.Fix.ProjectWide.pas, JSON/LSP/rule-cache writers; docs (rule text in
  rules catalogue / README / AI-USAGE / registry entry for the new `certainty` JSON key).
* No extractor or resolver bump.

## 6. Shared-root hosts (UNUSEDSHARED24, 2026-12-23, controller ruling after UNUSEDPROOF24)

The anchor gate and the init-dependency facts see ONE project. A host in a shared root (ORM3 COMMON, reached via the
search path and compiled by CLIENT and SERVER) can have a CLIENT-certain removal drop a unit from SERVER's link
(proved: Vcl.FileCtrl via GLBLOAD.PAS). Rule: the project folders are the folders of the index's .dpr / .dpk files; a
host under none of them adds reason `shared-unit` when the removed unit has an initialization / finalization / class
constructor or that is unknown (unit in no index, pre-1.20 resolver). A unit with none of them stays certain. A folder
index without a project file has no project folder (unchanged). The anchored "stays linked" text names only what the
unit links (initialization / registrations / streamed classes / resources). Tests: DLTester area v240unusedshared24 (8).
ORM3 CLIENT (DB copy + Win32 library copy): certain 2758 -> 1205, possible 18 -> 1571 (shared-unit 1558; OBJECTS 1537).
Open: judge shared hosts against the sibling project DBs (TSharedScope listing set) to win most of those back.

## 7. Cross-project anchor for shared hosts (UNUSEDXPROJ25, 2.5)

Section 6 costs ~1550 certain rows on ORM3 CLIENT (RTL / VCL / FireDAC / Spring imports in generated OBJECTS). A
shared-host row whose removed unit has sections (or unknown sections) is certain again when (a) the unit stays linked
through another unit of THIS project and (b) TSharedScope.Judge over the host path finds at least one other manifest
project that compiles the host, every one fresh, and in each of them the unit stays linked once this run's candidate
edges are gone (the same anchor walk on the sibling index, TLinkGraph). The certain text names those projects. A
project that would drop the unit is named in the shared-unit evidence ('<name> links it only through this unit'); a
missing / stale sibling index names that instead. No other consumer in the manifest (svNotShared) = possible, as in 2.4.
Tests: DLTester area v250unusedxproj25 (7). No extraction change.