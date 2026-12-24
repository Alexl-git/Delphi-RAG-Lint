# DLTester known issues at the 2.4 freeze (INT24)

Input: the 2.4 freeze battery, 2026-12-23, full DLTester run, EurekaLog, exe mode, on 137150b1f (the INT tip minus
PLUGINFIX24 / LINTSWEEP24 / EXETHEME25B / IDETHEME25 / DLSELFFIX24): **45,485 tests, 201 fail, 134 skip** (2.3.0: 44,191 /
27 / 133). Every red area was then re-run ALONE on the tip build (0eb18e0d7 + the INT24 triage commits, in-process mode),
and a still-red area on the clean main build 1b1b81e96 to tell a pre-existing red from a 2.4 regression.

Classes: ENV = machine / environment; LOAD = load or timing under the sharded battery (green alone); XTEAM = another
team's file; PIN = a pinned fixture that drifted; DESIGN = a code or fixture decision is needed; BYDESIGN = red / skipped
on purpose; OWNER = a step only the owner can do.

Expected reds of the next full battery after INT24: **33** (16 of them the preprocessor oracle checks), listed below.

## Fixed in 2.4

| Area | Was | Fix |
|---|---|---|
| t4fs7 DfmProperties151 C1 / C3 | Red since 2.1 (see KNOWN-ISSUES-2.3). | KNOWN24: fixture rows that still reach the readers; t4fs7 384/384. |
| t210psf14 (87), t4e9 BkScopeui / Plugui / Repprog | Harnesses did not compile: HOUSEPROFB24 made Lint.Config use DRagLint.Project.Settings, IDETHEME25 made ReportProgress use Plugin.ThemeHook. | 1321f5641: LintConfigTests.dpr / ReportProgressTests.dpr list the units, t4e9 -U path adds src\project. |
| selftest ZeroArea, T4fs19 DltesterShards (c), hyg EveryPassTextSaysSkip, t4as5 no bare TEMP | Method-level [Category] not counted; two Assert.Pass texts without SKIP; a GetTempPath scratch; a fixed seam root. | 4bee47d3c. |
| t4fs8 JsonErrorStdout, t5as1 DocDriftWindowMarker (10), v230fpfix23c W2 / W4, v240dlonly24 T4 / T8, v240profilecert24, v250boundperf25, t4fs1 ExceptionUnitWriter, t2m1 Rf2SwallowServiceHint | Tests pinned to pre-2.4 output (CLITAILS25, FPFIX24-8 O-FP1, run notices, IDXEVID24, DLAUTOFIX24 tiers, FPFIX24-1). | 187f28fc7: each test follows the documented 2.4 contract, positive controls kept. |
| t4fs1 ExtractorVersionGuard | Merges after INTRES24 changed the surface hash. | 7c4e0aabb: hash-only re-pin inside the unreleased 2.4.0 (no emitted row changed). |
| v210r22 HelpGuard_RealRegistry | 15 new flags without help. | b807dda16: flag summaries in the entries; 3 positionals join help-gaps.txt. |
| fix DeclineCase, t170i FpBatch2, t170at lint control, t4as4 arrays, t4as3 two comments, t4ds3 stand-in, doc2 d2reap | FPFIX24-1 / -3 / -8, QRULES24, O-FP1 changed what fires. | 15ec5e9d8. |
| t2o1 FpScope d4 / e3, t3s1 h6 / m11, t2c1 / v169sonar2 label order, t4as4 / t4cs5 / t5as4 rule counts, t4ds4 P3 / P6 | 86400 / $FF exempt since FPFIX24-3 / -8 (controls moved to 43200 / $7E); IDXEVID24's new rule unsorted and uncounted. | 97722bdb1, 943a0700e. |
| t3s2 P0, v200upgrade20, t5as5 caps, t4bs6 overlap labels, d2b3 FactLineLengthGuard E5 | PROFILECERT24 skips lanes of default-OFF rules (see DESIGN row), FIELDIMP24 csv field-meta cap, FPFIX24-8 labels, two DLSELFFIX24 marker lines over 1000 chars. | 943a0700e. |
| t4e2 FeaturegenTests, t1682 EnvHelpTable, v220lsps4 TypedRules, t5cs2 T44_lint_pack | 6 frozen help lines; DRAGLINT_REVIEW_TODAY missing from --help; --sites gained chains; RuleTest.pas reads as a test unit. | 9ad6a392e, 9cef55693. |
| parity P1 RepoP1Coverage | ORMGEN24 renamed labels, not the PARITY rows. | 34c8e0c8b. |
| v210r21 GUI (6), v220d01 V1, t220psfhelp src\cli exe | LOAD: dl-console.exe locked by a concurrent shard build; pipemods not staged; exe older than a source. | Green alone / after staging / after a rebuild. |

## Still red, classified

| Test | Class | Next step (owner) |
|---|---|---|
| misc preprocessor oracle (16: AsmQuotes, IncludeModes, IncludeResolve, OracleCorpus) | BYDESIGN | DRAGLINT_PP_ORACLE points at the sibling grammar repo, not vendored (owner ruling 2026-12-22); the checks report 'oracle absent' and do NOT count as passes. |
| t170at FieldrepoOrmgenRun upgrade (03), new / old program (08, 14) | PIN | Same red on main and on 2.2.0: the ORM generator output drifted from the legacy upgrade fixture. ORMGEN owner: re-pin the fixture or fix the generator. |
| t170a LintDisablePrunes (08, 10), v171factspeed H1 | DESIGN | Red identically on main (not load): timing ratios under 0.25 x and the helpers-stage row count. Owner of each area: re-measure on an idle box, then re-pin or fix. |
| T4fs19 ReviewmarkerYadfMirror, v169allowfix YadfMirror | XTEAM | YADF re-copies DRagLint.Lint.ReviewMarker.pas into its vendor folder (docs\CROSS-TEAM-BUGS.md). Keep red until YADF confirms. |
| T4fs19 VscodeInstalled (13) | ENV | The VS Code private engine copy is 1.70.0-alpha. OWNER: delete the stale copy under the VS Code extension folder, re-run. |
| v169int ShutdownSeen | BYDESIGN | Source shape; the 2.1.0 engine is silent too. No fix planned. |
| t220psfhelp ExeFreshness (third_party\dll-win64) | BYDESIGN | The battery runs -NoStage: the deployed exe is older than src\doc\DRagLint.Doc.Drift.pas. Passes after the 2.4 deploy (controller step). |
| v210r22 ConfirmTest (5: Dialog_AsksAndCancelWritesNothing, Always_SkipsTheQuestion / CancelRemembersNothing / SurvivesRestart, Revoke_RestoresTheQuestion) 'GuiDriver: no menu 0' | DESIGN | 2.4 regression, green on main: EXETHEME25 (f10f251cc) applies a VCL style to dl-console, and the style hook detaches the native menu (GetMenu = 0), so the GuiDriver cannot reach File / Run items; the native-menu loss also hides the menu from UI Automation. EXETHEME owner: keep a native menu bar (TStyleManager.FormBorderStyle fbsSystemStyle for this form, or a test-only switch) or give the driver another way in. |
| parity P4 RepoExeRowsHaveEvidence (908 in the battery) | DESIGN | Not a per-shard artefact: the named twins (review marker, plugin units, rule catalog, sarif, searchparse ...) are white-box tests that spawn no engine in ANY mode, yet their PARITY.tsv rows say `exe`. INTPS24 / parity owner: relabel those rows (`none`) or let P4 exempt a twin whose PS original never spawned the engine. Run alone without exe-mode evidence it reports 32,969 (no evidence lines at all). |
| parity P5 (t220psf22a2 V158RcFreshHold names pwsh.exe) | DESIGN | P5PWSH24: make the check shell-agnostic. |
| t3s8 T2 scoped == whole, v220lsps8 OnSave T9 / T10 | DESIGN | Intermittent (green alone in INT24); LSP owner: wait on didSave instead of a fixed sleep. |
| t4e2 Fbconn / RgB, t4fs9, t4e10, t4e1, t3s3 | ENV | Embedded Firebird client DLL + security db on the test box (KNOWN-ISSUES-2.2). |
| Default `lint-all` on a pre-1.63 index no longer stops with the older-index sentence (exit 1 and a note instead of exit 2) | DESIGN | PROFILECERT24 (0bbd41883) skips the lanes of default-OFF rules, and an OFF rule was the default run's only reader of the missing table. t3s2 P0 / v200upgrade20 now enable variant-record-punning to keep testing the stop. Owner ruling: accept the note, or make the default run check the index version itself. |
| cyclefix_dryrun PS runner | DESIGN | KEPT: T4fs13 W4 needs a library-copy redesign before the PS runner can retire. |
| CASTCRACK23 own-cracker skip has no fixture | DESIGN | Needs a store; CASTFN24 adds the with-store fixture. |
| Publish ACCEPT ORM3 CLIENT log control | ENV | Index DLTester1 once per platform in a fixed order before the re-parse (controller step in the publish recipe). |
| Publish ACCEPT library: 30 .dfm event sites resolved -> by-name (Win32 list PUBLISH240\accept\lost2-win32.txt, e.g. JVCL Main.dfm:118 julGrabber.OnProgress) | BYDESIGN | Confirmed in 2.5 (ACCEPTFOLLOW25), Win32 and Win64: all 30 had no call site in 2.3 (`ref_id` NULL), all 30 are now paired with a real call of that event (e.g. JvUrlListGrabber.pas:934) and keep the same handler. A row paired through a component class found by name is `by-name` (docs\wiki\Index-DB-Schema.md); pinned by v240eventidx24 F3. |
| Publish ACCEPT library: call_edges -1 at JvJCLUtils.pas:8371 (call to the other DrawTextW overload in the same unit: 2.3 ambiguous edge, 2.4 none) | FIXED in 2.5 | X6NUM24 regression: an unresolved used unit (JclBase, JclStrings ...) that may cut the used overloads off made an only-AMBIGUOUS pick undecided. ACCEPTFOLLOW25: only a certain pick can be undecided; the edge is back, ambiguous, now on the PWideChar overload dcc64 calls (2.3 named the caller itself). Area v250acceptfollow25. |

## Deploy checklist (PUBLISH240)

| Item | Class | Step |
|---|---|---|
| Themed stand-alone exes ship WITH the 2.4 plugin BPL | OWNER / deploy | The 2.4 plugin passes --theme / --ui-font / --code-font to drag-lint-view, dl-console, drag-lint-config, ConvRulesEditor, dl-field-repo and dl-project-setup; a 2.3 drag-lint-view.exe exits 2 on those switches. Replace all six exes together with dclDragLintWizard.bpl in one deploy, never the BPL alone. |
| Plugin BPL packaging | check | dclDragLintWizard.dpk contains DRagLint.Core.DirWalk, OwnRoots, Settings, DragLint.Plugin.Theme/ThemeHook: BPL build W1033 = 0 (INT24, 2026-12-23). |
