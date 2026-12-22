# META24 -- DESIGN: engine notices leave the findings array (+ two message fixes)

Lane META24 (D4), wave 0-D, branch lane/v240-meta24, base v2.3.0 (1cf002f6a). Written 2026-12-22 without a compiler.
Line numbers are v2.3.0. Tests: tests\dltester\areas\v240meta24 (RED on the base, written not compiled).

## 1. Problem and where notices are made

A notice says something about the RUN, not about the code. Six are emitted today, three different ways:

| Notice | Made at | Shape today | Consumers that skip it today |
|---|---|---|---|
| rule-skipped-budget | V151.Dispatch.CloseBudget (V151.Dispatch.pas:570-590), const Core.LintBudget:47 | a real TLintFinding per skipped FILE (info) -- goes through ShouldKeep, baseline, --fail-on, summary count, text output | none |
| third-party-skipped | Lint.OwnFilter.TOwnFilter.JsonRow (OwnFilter.pas:683); file_path = own-root anchor | JSON row appended by FinalizeAndOutput (CLI.pas:15878) | capture_rule_baseline.ps1:138 only |
| own-roots-malformed | TOwnFilter.MalformedRow (CLI.pas:15880) | JSON row | capture_rule_baseline.ps1:138 only |
| lint-edges | EdgeMode.TEdgeCensus.NoteRow (EdgeMode.pas:166), added CLI.pas:15877 | JSON row, file_path '' | none (DLONLY24 F5 adds one in FindingsMap.Count) |
| library-rules-not-run | CLI.TLibraryRulesNotRun.JsonRow (:23010), via ARunNoteRows (:15886) | JSON row | FindingsMap.pas:319, Explorer.Overlay.pas:136, TwinKit.pas:286, capture_rule_baseline.ps1 |
| shared-unit-checks-withheld | CLI.TSharedChecksWithheld.JsonRow (:23100) | JSON row | same four |

Three defects follow. (1) FPMEAS counts them (rule-skipped-budget judged 20/20 "true"). (2) Every consumer keeps its OWN
partial skip list (2, 2, 2, 4 ids; nobody has all six): Explorer.Overlay counts third-party-skipped (it has a unit-anchor
file_path) as a finding of that unit, FindingsMap counts lint-edges as a finding "in files this index does not hold"
(DLONLY24 G2b). (3) rule-skipped-budget is the only notice that is a finding proper, so it also moves the exit code under
--fail-on info, enters a baseline, and inflates the "N finding(s)" summary.

## 2. Decision: a notices channel, findings array unchanged in shape

Rejected: an object envelope {findings, notices}. Every JSON consumer (plugin Editor/SearchParse, Explorer, FindingsMap,
TwinKit, baseline compare, the CI scripts of users, `lint --json is a bare ARRAY` in every DLTester helper) reads a bare array.
Breaking all of them to remove six rows is the wrong trade.

Chosen:
1. Registry unit `DRagLint.Core.Notices` (new, no dependencies): `NOTICE_RULE_IDS` (the six above), `IsNoticeRule(Id)`,
   `NOTICE_KIND = 'notice'`. One list; consumers call it instead of keeping their own. DocInsight on every public member.
2. **Partition once, in FinalizeAndOutput** (CLI.pas:14847), right after the CollectingDlFindings early exit (:15755 region):
   `Notices:= findings whose RuleId is a notice rule; AFindings:= the rest.` This is the single choke point for lint and
   lint-all, so rule-skipped-budget (a finding made by the rule frame) leaves BEFORE ShouldKeep, baseline write/compare,
   Survivors, --fail-on, the summary count and the text emit. No emission site changes; CloseBudget keeps making its row.
   The rule-cache (Lint.RuleCache) stores per-file findings pre-partition, so cached runs behave the same.
3. Every notice row (the five JSON rows + the converted rule-skipped-budget finding) gets `"kind": "notice"`. The existing
   AddNoteRowPairs (CLI.pas) and the two hand-built rows (OwnFilter.JsonRow, EdgeCensus.NoteRow) add it; finding rows never carry it.
4. Where the notices go:
   - **stdout --json (lint, lint-all): findings only.** Nothing else changes in the finding shape.
   - **`--notices-file <path>`** (new, lint and lint-all): a JSON array of the notice rows, written even when empty (`[]`), so
     a script can tell "none" from "flag unknown". Same atomic writer as --output.
   - **stderr, always**: one line `lint-all: notices: N (rule-skipped-budget x2, third-party-skipped, lint-edges) -- see
     --notices-file`; omitted at N = 0. Text mode already prints the human lines (NoteLine / EmitNoteLine); they stay.
   - **SARIF**: each notice becomes `runs[0].invocations[0].toolExecutionNotifications[]` (level `note`, `descriptor.id` =
     rule, `message.text` = the row's message). SARIF has this exact concept; no result is made for a notice.
   - **Escape hatch for one release: `--notices-in-findings`** restores the 2.3 shape (rows appended to the array, rule-skipped-budget
     kept as a finding) so a user's CI script can migrate. Deprecated on arrival; removed in 2.5 (CHANGELOG says so).
5. `rules --json` / catalog: rule-skipped-budget stays in the catalog (a user can still `--disable` it, and the 546 ON count
   is unchanged) but gains `"notice": true`; the text table marks it "(notice)". The other five are not catalog rules.
6. Summary suffixes (SummarySuffix of the three note classes) and the `--fail-on`/exit code are untouched: they were never
   findings, and rule-skipped-budget stops being one.

Exit code / baseline compatibility: a 2.3 baseline that holds a rule-skipped-budget fingerprint is read as before (an extra
unmatched fingerprint is ignored). A run that used to exit 1 under --fail-on info only because of a budget note now exits 0.

## 3. Consumers (checked one by one)

| Consumer | Today | Change |
|---|---|---|
| IDE plugin (Editor.pas:1709, SearchParse.pas:260) | parse `search`/`query` JSON, not lint JSON; the live runner reads text. grep of delphi-plugin for lint 'start_line' found no lint-JSON parser | none (confirm by owner step: Messages window still lists findings; no notice appears as a finding) -- medium confidence |
| MCP `lint` tool (MCP.Server.pas:1872) | in-process FLinter.LintFile/LintFolder + FormatFindings, never the CLI JSON; rule-skipped-budget can still appear there | call IsNoticeRule in FormatFindings: print notices after a `notices:` separator, not as findings. Own small test at resume (M-step R5) |
| baseline write/compare (Lint.Baseline, CLI.pas:15157) | notice findings would be fingerprinted | partition precedes it; test N6 |
| census (EdgeMode) | lint-edges row | row moves with the others; Baseline KEY_EDGES object is separate and unchanged |
| FindingsMap.Count (FindingsMap.pas:319) | own 2-id skip | replace by IsNoticeRule(RuleId) OR a `kind = notice` row (keeps old documents readable); DLONLY24's F5 (skip EDGES_ROW) becomes a subset -- see section 5 |
| Explorer.Overlay.AddFindings (:136) | own 2-id RUN_NOTES | same replacement; fixes the third-party-skipped miscount |
| DLT.TwinKit.ReadFindings (:286) | 2-id skip | IsNoticeRule; the rows are gone from fresh docs, the skip stays for old fixtures |
| tools\measure\capture_rule_baseline.ps1:138 | 4-id -notcontains | add `kind -ne 'notice'` and the two missing ids; keeps working on 2.3 output |
| FPMEAS / FPREMEAS24 sampling | counts every row | needs nothing once the array is findings-only; until then filter `kind`/the registry. Re-count the 2.3 FPMEAS numbers (rule-skipped-budget rows) |
| existing tests that count rows | pin the old shape | listed in section 4 |

## 4. Existing tests that change (at resume, with the implementation, not now)

- v220lsplint (LintEdges.pas): T1 asserts "no lint-edges row without facts, --dl-only adds one"; `JsonWithoutEdgesRow(pJson, pRows)`
  helpers in T1-T6 count that row in the array -> read it from --notices-file (or add --notices-in-findings to keep them as they are:
  cheapest, and they then pin the legacy hatch).
- v170libwarn (NotRun.pas: RowCount / ROW), v171docfix (AfterAutodoc), t2i1 OwnFilter (RowsA..RowsK count rows incl.
  third-party-skipped), v169budget2 / v169dfmflaky / t3s6 / t3s3 (NOTE_RULE = rule-skipped-budget counted in the array), t4bs5
  (findings-map), v210expldeep Data: each reads a notice from the array -> add `--notices-in-findings` or read the notices file.
  Count: 9 areas. One sweep commit, listed in the PR; none is weakened (each keeps asserting the row, in its new place).

## 5. Coordination with DLONLY24 (E:\lanes-scratch\v240\DLONLY24\DESIGN.md)

DLONLY24 touches the lint-edges row in three places; none conflicts if this order holds:
- F5 (FindingsMap.Count skips EDGES_ROW): still needed for documents written by 2.3 (`--mode delta --to old.json`) -> keep it,
  but implement as `IsNoticeRule(RuleId)` (one line, shared). If META24 lands first the F5 line is already there; if DLONLY24
  lands first, META24 replaces its local const. Same function, same file: whoever merges second resolves one hunk.
- F4 (RunLintAll appends --dl-only to the child): unaffected; the child's stdout is findings-only after META24.
- F6 (delta refuses when the two documents' lint-edges "mode" differ) READS the lint-edges row from the document. After META24
  a fresh document has no such row. Required adjustment: the child run of findings-map passes `--notices-file <tmp>` and F6
  compares the mode from the notices files; a 2.3 document keeps the row in the array (read it there). F6 is DLONLY24's optional
  slice; this paragraph is the contract. T4/T5 of DLONLY24 read the census from stderr/JSON: T4's JSON part ("facts_not_used")
  moves to the notices file -- add `--notices-file` there or `--notices-in-findings`.
- EdgeCensus.NoteRow is edited by both (META24: add kind; DLONLY24 F3: facts_not_used key, FactsRead). Disjoint lines.
- Neither lane bumps extractor/resolver. META24 changes no index row.

## 6. Message fixes

M1 circular-uses prints a uses line instead of the cycle (corpus D, EWrkSLCT.pas:8, FPJUDGE24-3 row circular-uses; the
VERDICT row says the anomalous row "carries source text as its message"). Messages are built in two places only:
ProjectRules.pas:776/779 (whole graph, "Circular unit dependency among %d units: ...") and :996 (per member, "Unit %s is
one of %d units..."); CircularUsesForFile (CLI.pas:17140) copies the whole-graph Msg. Neither can produce a source line, so
the line comes from a THIRD producer that I could not identify without the corpus-D DB (E: copy not mounted/readable in
this lane's time box). Leads, most likely first: (a) a `dl:ok`/`drag-lint:ignore` review-marker hint finding on the anchor
line whose message is the marker line text; (b) an include-borne uses entry (HostLine, N-06) where F.Message is taken from a
fallback; (c) the unit-not-in-dpr / F2047 compiler-message path. RESUME STEP R3 = run `lint-all --rule circular-uses --json`
on the corpus-D copy, take the row, dump its rule/message/FixHint, name the producer, fix there. Test M1 pins the contract
on two fixtures (plain cycle; cycle through an include) -- GREEN on 2.3 means the cause needs corpus D's shape, then R3 adds
that shape as a third fixture (EWrkSLCT unit header shape: copy its first 12 lines with names changed).

M2 instability (ClassMetrics.pas:1489): the sentence "depends on many, nothing depends on it" is unconditional but the rule fires
for Ca >= 1 (9 of 20 judged rows). Fix: `if Ca = 0 then 'nothing depends on it' else Format('only %d class(es) depend on it', [Ca])`.
The RuleCatalog title (RuleCatalog.pas:1046) says "depends on many, nothing depends on it" -> "depends on many, few depend on it".
The 5% in corpus B is the corpus's own config (`thresholds.instability = 5`, ThresholdFor(..., 80) at :1359), not an engine
default; the message already prints the threshold, so no code defect -- but 5% flags every class with any Ce. Proposal (owner
decides, not in this lane): a lint-all note when a threshold is below 50, and report corpus B's number as "configured 5". Test M2
pins Ca=1 vs Ca=0 and the printed threshold. Magic-literal dl:ok markers on those lines must be re-hashed.

## 7. Docs (the CLI surface changes: --help, README, AI-USAGE, guard)

- HelpText.pas (BOTH copies, verbs lint and lint-all, Reference at :242/:266/:1373/:1413 and the :1012/:1027 rows): add
  `--notices-file <path>` and `--notices-in-findings` to each verb line; reword "a lint-edges note row" / "note row
  library-rules-not-run" / "rule-skipped-budget note" to "a notice (--notices-file; not in the --json array)".
- README.md lint-all row and the --json paragraph; docs\AI-USAGE.md (JSON section: "the array holds findings only; notices:
  --notices-file, kind notice, SARIF toolExecutionNotifications"); docs\wiki\ (lsp-edges, rule-time-budget, v154-own-filter,
  Run-Lint-All-Full-Report, lint-all-project-phase-speed: each names a row in the array); CHANGELOG 2.4 (breaking-ish note + the
  --notices-in-findings removal in 2.5). Feature entries touching these rows: copy-all-diagnostics, fix-all-in-project,
  run-lint-all-full-report, v152-per-rule-budget -> `featuregen add/normalise/build --all`, registry guard.
- Guard: run_docs_sync_guard.ps1 checks every flag a verb accepts is on its --help line: the two new flags must be on lint and
  lint-all lines in both HelpText copies, in README and AI-USAGE -- the guard goes RED first (positive control) and GREEN with the docs.
- Public text names no internal projects or lane ids. IDE checks stay owner steps (Messages window, Explorer overlay count).

## 8. Tests written (area v240meta24, RED on v2.3.0)

N1 lint-edges, N2 rule-skipped-budget (1 ms budget, positive control proves a skip happened), N3 third-party-skipped, N4 exit code
and stderr summary, N5 SARIF notifications, N6 baseline, N7 kind only on notices, M1 circular-uses message, M2 instability message.
Every N test has a --notices-in-findings positive control, so it cannot pass with the notice absent altogether.
Red reason on 2.3: --notices-file is an unknown flag (exit 2) and the rows are in the array; M2 fails on the unconditional sentence;
M1 may be GREEN (see R3).

## 9. Resume steps (after "Delphi back")

R1 build DLTester; run v240meta24 on the base: record RED per test (expect N1-N7, M2 RED; M1 maybe GREEN).
R2 implement: Core.Notices, partition in FinalizeAndOutput, kind field, --notices-file/--notices-in-findings in ParseArgs + TArgs,
   SARIF notifications (Output.Sarif), stderr line, rules --json "notice", MCP FormatFindings, consumer replacements; DocInsight.
R3 corpus-D repro for EWrkSLCT (section 6), fix, extra fixture.
R4 M2 message + catalog title; re-hash markers.
R5 section 4 sweep + regression (v220lsplint, v170libwarn, t2i1, v169budget2, t3s6, t4bs5, v230lspedge23, DLONLY24's v240dlonly24 if merged).
R6 docs + featuregen + guards (docs-sync, registry, encoding, version guard expected red until INTRES24).
R7 all-rules lint of every changed unit + lint-all; FP-CANDIDATES for FPs. R8 ledger DONE.
Extraction: none. Extractor/resolver/version bumps: none.
