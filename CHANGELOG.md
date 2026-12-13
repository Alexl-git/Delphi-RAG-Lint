# Changelog

All notable changes to Delphi-RAG-Lint. This project is **alpha -- expect
breaking changes** until v2.0.

## v1.69.0-alpha -- unreleased

- CHANGE (ORM168 / ORMGEN-2, owner design OQ14 warn never refuse): `repo gen-orm` no longer REFUSES a table whose existing unit declares a hand-written type outside the DB-RAD regions that the generated code names (iFOLDERS `TLotStatusCode`): the pair is planned, a `<file>: WARNING, ...run repo update-orm` line is printed, `--apply` exits 0 and the old unit is kept as `.BCKn`. The summary counts it as `N warned`, not `skipped`. Generator output stays lint-clean (tests\dltester\areas\v169orm168: every rule 0 on the generated fixture units, positive control on LintBad.pas).
- NEW (SONAR-3, SQ-7): `metrics --duplication` (opt-in) adds the duplicated-lines percentage to the metrics output -- JSON member `duplication` {min_tokens, files_scanned, lines, duplicated_lines, duplicated_percent, duplicated_blocks, duplicated_files}, one text line -- from the duplicate-code engine at its default 150 tokens (blocks = the lint-all duplicate-code findings). Measured on ORM3 SERVER 3.6 % (32 s) and CLIENT 3.0 % (29 s) index copies.
- LINT (SONAR-3, SQ-10 family 1): `taint-ssrf` (CWE-918, warning, OFF) -- a tainted value reaching the URL argument of TIdHTTP.Get / Post / Put / Head / Options / Patch, THTTPClient.Get / Post / Put / Head / Options / Patch / Trace / GetRange / GetRequest, TNetHTTPClient.* or the TNetHTTPRequest.URL write; rows in rules\taint-sinks.json. The Delete verbs are not catalogued (they match System.Delete on an unresolved receiver: the one hit measured on ORM3 SERVER and CLIENT copies). 0 findings on both after that.
- FIX (FORMS-REACH-1): `forms-csv` root detection takes the FIRST form `Application.CreateForm` of the `.dpr` block that reaches `Application.Run` (the VCL main form), not the last; a column-0 `begin` / `procedure` / `function` starts a new block, so a bootstrap procedure above the main block still never wins (ORM3 CLIENT: TfrmMAIN, unchanged). The IDE plugin expected forms-csv algorithm v9 while the engine writes v10, so every Reports > Forms for testers (CSV)... run showed the stale-exe box; it now expects v10.
- NEW (FORMS-REACH-1, P1026-2h slice 1): `forms-csv` proves launch paths. Three columns are appended after Notes (the 14 before stay as they were): **Launch proof** `PROVED` / `UNPROVED`, **Proved launch path** (the root's `Application.CreateForm` line in the `.dpr`, then every hop with its `file:line`: a direct `TfrmX.Create`, a factory that creates the form, a class method of it, or its global instance created in the `.dpr`) and **Unproved reason** (metaclass hand-over, virtual / interface dispatch hop, class used as a value, text-scan-only edge, no chain from the root, popup, no launch site). `--unproved <f.csv>` writes the UNPROVED list (`Form,Unit,Unproved reason,Evidence`); stderr ends with `forms-csv: launch proof: N proved, M unproved`. Polymorphic launches stay UNPROVED until FORMS-REACH-2. `compare` reads the extended header. ORM3 CLIENT (DB copy, CLIENT index alone): 38 proved, 20 unproved (16 dispatch hop, 4 no launch site).
- FIX (EXT169-CFG): a manifest section whose only root is a `.dpr` (DragLint-Tests, DragLint-CorpusScan, DragLintGraph-Tests, OCRPDF-App, DragLint-ConvRulesEditor, DragLint-ConvRulesTests) now gets the same build under `index --all` as under `index --project X.dpr`, so switching between them no longer re-parses the DB. Those six DBs re-parse once with the 1.69 block.
- NEW (EXT169-CFG): `--no-user-defaults` / env `DRAGLINT_NO_USER_DEFAULTS=1` / a `drag-lint.no-user-defaults` file beside the exe: the engine reads no `.drag-lint.json` above the working directory (engine copies, lanes, A/B runs).
- LINT (RC-H-1): two rules from the 2026-12 rule-source research (#27, #28), narrow first cut, both OFF and both need `--db` (they read DECLARED types from the index, no inference). NEW `implicit-ansi-string-conversion` (bug-patterns, warning, CWE-176): a bare identifier declared `string` / `UnicodeString` assigned to a name declared `AnsiString` (any code page) / `RawByteString` / `ShortString` / `string[N]` (`Result` and inline `var` included), or passed to such a value / const parameter of a non-overloaded routine of the same unit; explicit casts are left to unicode-to-ansi-cast (#18), `with` bodies are skipped. NEW `inconsistent-lock-protection` (bug-patterns, warning, CWE-362 / CWE-667): per class and unit, a field written inside a `TCriticalSection` Enter / Leave (Acquire / Release) or `TMonitor.Enter` / `Exit` region in one method and outside any region in another (writes: `:=`, `Self.F :=`, Inc / Dec / Include / Exclude); constructors, destructors, AfterConstruction / BeforeDestruction are not counted, and a method every same-unit call site of which holds a lock is not reported. Rule count 607 -> 609 (474 on, 161 fixable unchanged). Measured on DB copies (lint-all, both rules): DL (724 files) 0 implicit-ansi-string-conversion, 2 inconsistent-lock-protection -- 1 plausible (LSP Server FLastOpenPath: under FWorkLock in AnnounceProxyOpen, bare in HandleDidOpenOrSave), 1 false positive (Proxy.Merge FPublishPending: a pump-thread-only field written under a lock in passing); ORM3 CLIENT (593 files) 0 / 0 -- its one false positive before the caller-held rule (uGageLineQueue.FlushPendingLocked, only ever called under the lock) is gone. No extractor change. Tests: fixtures `tests\fixtures\v169\rch1` (AnsiConv 6 FIRE / 12 NEAR-MISS, LockFields 7 FIRE / 11 NEAR-MISS), DLTester area `v169rch1` (13 tests). Wiki page v169-rch1-rules.
- NEW (SHOW-GRAPH): Show as Graph. The Call Graph tab of the drag-lint panel has a **Show as Graph** button, a depth box (1/2/3) and right-click items (`Show as Graph`, `Show <routine> as Graph` re-roots on the clicked routine); `drag-lint > Uses & Dependencies > Show as Graph` draws the call graph, a call tree, interface implementors and the circular uses, `Generate & Export > Show Graph (unit dependencies)...` the unit graph. The picture opens in the drag-lint Chart window, else as a PNG.
- NEW (CHART-REPORT, GDK-2 / GRAPHIFY-4): `drag-lint report --db <db>` -- codebase health of the OWN code in one bounded page: god nodes (routines whose distinct callers + callees reach max(10, mean + 3 sd), with a role hub / widely-used / orchestrator), god units, and surprising connections between folders (against-flow: the minor direction of one-way traffic; rare-link: two sizeable unrelated folders joined by <= 2 calls). Library stubs (units the project file does not name, Program Files, third_party / vendor) are never nodes; the excluded line counts them. `--limit N`, `--json` (report/1), `--format dot` / `--render <folder>` draw the folder map through the shared DOT writer. Metrics: wiki page `report`.
- NEW (SHOW-GRAPH): one shared DOT writer for `butterfly`, `reverse-calltree`, `implementors`, `graph` and `cycles`: two call sites of one caller become ONE edge labelled `x2`; nodes read `Class.Method` with the unit on a second line (tooltip = the full name); nodes are coloured by unit with a legend; the root is outlined in dark red.
- NEW (SHOW-GRAPH): `cycles --format dot` -- each cycle a ring, its interface uses edges (what the fix moves to the implementation section) red and bold.
- FIX (CYC169, CYC-C C5): `cycles --fix` / `--plan` no longer refuse `type-unresolved` for an R2 member typed by a System-unit type outside the built-in list (`TArray<T>`, `UInt32`, `TDate`, ...): the leaf needs no uses entry for it, as every unit sees System. Before, the cut was refused even with `--library-db`, whose reason still asked for it; a type no index can read (a unit the compiler finds only as a `.dcu`) still refuses `type-unresolved`, and the reason now says so when a library was read. CYC-C C8 (an event property assigned inside `with X as TClass do`: `OnX := Handler` with Handler a consumer method, `OnX := nil`) was already cut correctly on 1.68.3 (setter carried, handler still binds to Self, same program output); `OnX := M` with M a method of the `with` target refuses `class-method` as documented. All pinned by real writes through the compile gate, rebuilt with dcc64 and run (stdout byte-identical): DLTester area `v169cyc` (7 tests; RED on 1.68.3: the 3 System-type cuts exit 1 and the .dcu control's reason asked for `--library-db`). No extractor change.
- NEW (SHOW-GRAPH): `--render <folder>` on those five verbs: Graphviz lays the DOT out into a chart bundle (`index.html`, `graph.svg`, `graph.png`), stdout `BUNDLE <folder>`; without Graphviz exit 3, `graph.dot` written and named.

## v1.68.3-alpha -- 2026-12-11

Tail release on top of 1.68.2-alpha. No re-parse is needed: the extractor and resolver are unchanged.

- FIX: `lint-all` no longer crashes (`EInOutArgumentException`) when a `.dpr` lists a unit reference that is not a path; the peer scan skips it.
- FIX: the DLTester shard `t4e10` hang is fixed (root cause: `InsertAfterUses` mutated its `const` parameter, corrupting the heap; guard `DLT.T1682.InsertAfterUses`). The 1.68.2 known issue is closed.
- TEST: `run_lint_own_roots` and the frame-guard twins use one rule-count unit and a duplicate-code fixture past the 150-token default; `ScratchCopy` creates its destination folder; the V152 budget index timeout is 15 minutes.
- TEST: new DLTester twins for `run_lh_types`, `run_stage_stall_guard`, `run_lsp_loose_open_scaling_guard` and the LSP part of `run_v1541_CONSOLE`; the 1.68.3 skip list (`-SkipVerified`) names runners proven by their Delphi twin: the list grew from 1009 to 1569 runners (+560), which takes about 22 minutes of PowerShell runner time out of the release-tier battery (the release tier, excluding the DLTester run: 107 min in 1.68.1 -> 86 min, 20 % saved).
- FIX: `run_release_pack_payload_guard` skips `WWW\` paths when `WWW\` is absent; the hermetic guard reviews two more runners.

## v1.68.2-alpha -- 2026-12-10

Tail release on top of 1.68.1-alpha. No re-parse is needed: the extractor and resolver are unchanged.

- FIX: `index --all` and `index --project` now stamp the same fingerprint on a project section that lists more than one root (a closure section takes its first .dproj root), so switching between them no longer re-parses the whole DB (~14 min).
- FIX: `hides-ancestor-virtual` no longer fires on a private or strict private shadow (it cannot hide a method for a caller).
- FIX: `overwrite-before-read` no longer says "never read afterwards" for a last store; the message wording is corrected.
- TEST: new DLTester areas `idx1682`, `fp1682` and `t1682`; the expected rule counts live in one unit; a guard checks that every `DRAGLINT_*` environment variable read in `src\` is in the `--help` table; the battery timeout guard covers `-Tier all`.
- FIX: the dcc gate in the t4e10 tests has one bounded, named budget and names the step that timed out.
- KNOWN ISSUE: the DLTester shard `t4e10` can hang (a test-harness defect, not a product defect; hang reproduced and a dump taken, see docs\INBOX-t4e10-hang.md).
- FIX: `featuregen check` warns loudly, naming `--engine`, when the default engine is absent; `run_dltester.ps1` refuses an engine-less worktree; `build\stage-installer-engine.ps1` stages the Release exe for the installer.
- CLEANUP: 158 `dl:ok` markers that suppressed nothing (`duplicate-code` under the 150-token default, `routine-nesting-depth`) were removed.

## v1.68.1-alpha -- 2026-12-10

Tail release on top of 1.68.0-alpha. No re-parse is needed: the extractor and resolver are unchanged.

- TEST: the DLTester suite (the Delphi twins of the PowerShell test runners) grew by many more twins in this release, each checked against its runner for the same checks and proven to fail when the behaviour is broken. A temp-folder cleanup now also removes trees deeper than MAX_PATH (npm `node_modules`).
- FIX: the test-runner self-test no longer fails on a registry-duplicate probe; a duplicate method name in the test registry now prints the method and the declaring units and exits with code 3 instead of a runtime error.
- CLEANUP: five unreferenced helper scripts were removed.
- FIX: the 1.68 battery tier list classifies the three runners added in 1.68 and drops a stale row.
- DOCS: `DRAGLINT_FRESH_MB_PER_JOB` is now in the `--help` environment-variable table.
- DOCS: the 1.68 changelog line for `rtti-unavailable` said the rule is OFF by default; it ships ON.
- FIX: `featuregen` warns on stderr when it falls back to the default engine because no `--engine` was given.
- FIX: three test runners exit with code 2 at once when the engine is missing, and one no longer prompts for a mandatory engine path (it hung).
- DOCS: public help pages no longer cite internal project names.
- TEST: the marker-unused fixture is large enough to stay under the 150-token `duplicate-code` default.

## v1.68.0-alpha -- 2026-12-10

- LINT (FP168-MISC-B, ORM3S-8): `sql-injection-concat` no longer fires where SQL wants an IDENTIFIER -- a literal ending in ` FROM ` / ` JOIN ` / ` INTO ` / ` UPDATE ` / ` TABLE ` / ` SET ` / ` ORDER BY ` / ` GROUP BY `, the column list after `INTO <table> (`, or an alias qualifier (`g.`). No database binds a table or column name as a parameter, so the rule's advice could not be followed there (the quoted-identifier case has been exempt since 2026-08-10). Value positions (`= `, `IN (`, `LIKE `, `VALUES (`) still fire. Measured: ORM3 SERVER uPipeSessionBuilder.pas 11 -> 0 (MEASURE-168A judged 11/11 false), DL 0. Fixture tests\lint\sql-injection-concat-ident.pas (7 silent, 5 positive controls).
- LINT (FP168-MISC-B, FP151-5, owner ruling OQ10): `taint-command-injection` whose tainted value is checked with `FileExists` / `DirectoryExists` / `TFile.Exists` / `TDirectory.Exists` earlier in the sink routine (the sink line names the checked identifier or a local assigned from it) is reported at severity **hint**, with a message saying so. The finding stays: an existence test is not a sanitizer. A test on a different value is no guard. Test run_v168_FP151_5_cmdguard (3 guarded, 2 positive controls).
- LINT (DEFAULTS168): rule defaults set from measurement on DB copies of DL, ORM3 CLIENT / SERVER and YADF (MEASURE-ON2 / ON3 + a default-state run of the LoopZero flood rules). ON by default: `sql-select-star` (9 findings on DL, 9 of 9 true), `processmessages-in-handler` (6 on CLIENT, 6 of 6 true). OFF by default (design-tier floods, cleared only by `dl:ok` in LoopZero): `boolean-flag-parameter` (DL 566, CLIENT 49, SERVER 30), `data-clump` (DL 382; half the sample context parameters), `default-parameter` (DL 331, CLIENT 285; costs only across a package / DLL boundary), `method-order` (CLIENT 273, SERVER 192; pure layout). Thresholds: `routine-nesting-depth` max_depth 1 -> 2, max_nested 3 -> 6 (DL 216 -> 49); `duplicate-code` 90 -> 150 tokens (DL 180 -> 25, CLIENT 270 -> 99, SERVER 59 -> 16). Each changed rule carries its measured reason: `rules --json` `default_reason`, `explain` `Default why:` (TRuleCatalog `DefaultReasonFor`). Default-on 476 -> 474. Old behaviour: `--enable <rule>` / `"thresholds"` in the lint config. Wiki `rule-defaults-168`; pinned by DLTester `DLT.Lint.Defaults168` (11 tests).
- LINT (SCAGAPS): four rules from a gap comparison with StaticCodeAnalyser, each proven missing first. NEW `source-utf8-without-bom` (bug-patterns, warning, ON): a BOM-less UTF-8 unit with non-ASCII text in code or a string literal and no `{$CODEPAGE UTF8}` -- dcc reads it as ANSI and the literal compiles garbled (comments alone are silent). NEW `source-non-ascii` (policy, hint, OFF): a byte that is not 7-bit ASCII, one per line, and a byte order mark at 1:1. NEW `param-name-mismatch` (documentation, hint, ON, with `--fix`): an implementation parameter named differently from its declaration (paired by qualified name, count and types; case-only and omitted parameter lists silent); the fix renames it in the header and body and declines on a name clash, `with`, `asm` or a nested routine naming it. NEW `inherited-called-twice` (bug-patterns, warning, ON): the same ancestor routine called twice as a statement on one path (exclusive if / case / except arms, loops, an earlier branch that exits, and expression reads are silent). `field-by-name-in-loop`: its ParamByName part is ON by default now (`thresholds.field-by-name-in-loop.param_by_name` 0 switches it off). Not added: `raise-outside-except` -- a bare `raise;` outside a handler is dcc64 error E2145, a rule would only repeat the compiler. FIX `invisible-char`: a UTF-16 LE / BE unit no longer reports its byte order mark as U+FEFF at 1:1. Rule count 603 -> 607, 473 -> 476 on by default, 160 -> 161 fixable. Measured on scratch copies (lint-all, the five rules + source-non-ascii enabled): YADF 0 findings of every new rule; ORM3 SERVER 0 / 0 / 0 for the three ON rules, source-non-ascii 1 (OFF), ParamByName-in-loop 10 (11 field-by-name-in-loop in all). No extractor change. Tests: tests\lint\param-name-mismatch / inherited-called-twice (+ the DLTester lint twin), tests\autofix\fixtures\param-name-mismatch (2 cases), run_v151_TXT_chars + twin T3s8 24 -> 37 checks, run_v154_SQL + twin T2i1 pin the ParamByName default. Wiki page v168-sca-gap-rules.
- LINT (LINTPERF, LINTPERF2): `lint-all` on ORM3 SERVER / CLIENT finishes again (1.67 / 1.68-int: the taint stage ran 7-9 h and was killed). Root cause: the taint walker evaluated a value site inside a routine once per PATH that reached it -- no per-site answer was kept -- so a chain of calls passing one variable as a var argument twice (`Mix(S, S)` ...) cost 2^N evaluations; the 1.67 parameter-chain rows (EXT-PARAMCHAIN) and the three new taint rules (RC-G5) put ORM3's long routines on that path. `TTaintWalker.EvalRows` now keeps each site's COMPLETE answer (no cycle read, no depth cap while it was computed) for the rest of the round. SERVER taint pass 882 s -> 96 s, DL 217 s -> 184 s, same findings and same sinks / keys / hits (only the `library hops` work counter drops). Also: the taint store reads go through per-run caches (DL taint 1756 s -> 212 s); three shared-unit checks (`unused-global`, `read-never-assigned`, `member-could-be-private`) read each sibling index's refs ONCE for every suspect name (new `TSiblingRefsByName`) instead of one full refs scan per suspect (YADF: the pass profiled as `doc-drift`, really `member-could-be-private`, 2656 s -> 107 s; `read-never-assigned` 165 s -> 24 s); `unused-global`'s comment scan no longer copies a string per character; `tls-verification-disabled` compiles its patterns once per file; `parameter-type-too-wide` hashes each file once per planner. No extractor change. DLTester area `lintperf` (17 tests; the `Mix(S, S)` x 24 budget test RED at 60 s before the site memo) replaces `run_v168_LINTPERF.ps1`.

- LINT (LINTPERF3): `lint-all`'s project phase reads each index row once. `ui-call-in-console-or-service` compiled its dialog pattern once per routine body LINE (one compiled pattern, dialog lines read once per file now); the uses auditor behind `uses-movable-to-implementation` / `unused-unit-in-uses` read one symbol per query (a file at a time now); the DI reachability walk scanned every reference once per BFS level and looked names up with a full symbol scan (call index read once, names memoised); `init-order-hazard`, `finalization-after-dependency`, `heavy-initialization` and `global-set-in-init-never-freed` each built their own unit / reference graph (one shared graph, children and reach walks memoised); `duplicate-global-decl` re-read every global declaration site per compared group; `handler-never-raised` (OOA2) ran a recursive refs query per handled class per FILE (memoised for the run: `V151BeginRun` / `V151RunGeneration`). ORM3 SERVER, 1.66 rule set, same layout: project-rules 1242 -> 835 s (the four init-section rules 500 -> 130 s, uses-movable 94 -> 33 s, duplicate-global-decl 94 -> 32 s), OOA2 per file 257 s -> under 7 s, v151 project checks ~220 -> 76 s, total 3019 -> 2527 s (inside the 45-minute cap again); YADF 633 -> 597 s. Findings sets: YADF 250 = 250 identical; SERVER 15000 vs 14989, and every difference is the wall-clock per-rule budget: 13 `rule-skipped-budget` notes of `handler-type-never-raised` are gone (it no longer overruns 2 s per file), one new note is noise, and one `unit-missing-from-uses` finding the slower run lost under that budget is back (every engine reports it in a one-file lint). A `--library-db` that sits beside a `--db` copy is no longer discovered as a sibling project (a lane folder holding the platform library made every cross-project pass scan it: YADF `unused-global` 52 -> 4 s; only dropped third-party findings change). `DRAGLINT_PROFILE`: the per-file slot `DeadCodeChecker.Check` is split into `DeadCodeChecker.Check` / `L0/G0 checker units` / `V151Dispatch.CheckFile` with the costliest v151 lanes listed, and the v151 CheckProject lanes get their own `v151 project checks` phase (they were charged to `doc-drift`). No extractor change. DLTester area `lintperf` +11 tests (`DLT.Lintperf.ProjectPhase`; RED 7 on the previous source / engine).
- LIBRARY (LIBMIGRATE): the platform libraries were renamed `library-Win32.sqlite` / `library-Win64.sqlite` -> `library-Win32-D13.sqlite` / `library-Win64-D13.sqlite`; a `libraryDb` in `%LOCALAPPDATA%\drag-lint\context-defaults.json` that still named the old, now missing file left the LSP on `[no-library]` without a word. Now, when a configured `libraryDb` is missing and its `-D13` successor exists in the same folder (same platform), the engine and the LSP use it, rewrite `context-defaults.json` once (the original kept as `context-defaults.json.bak`, a `%NAME%` prefix kept) and say so in one line: stderr for the CLI (any verb that resolves a library), stderr plus `window/logMessage` for the LSP. Neither file present = today's behaviour. One shared routine (`DRagLint.Core.ContextDefaults.MigrateLegacyLibraryDefaults`) serves both. DLTester area `libmig` (6 tests; RED 4/6 on the previous engine).
- TESTS (BATTSPLIT, BATTFIX2): the battery runs in two tiers. `tests\run_battery.ps1 -Tier release|weekly|all` (default `release`) reads `tests\battery-tiers.tsv` (runner, tier, reason, measured seconds), generated by `tests\autotest\battery_tiers_build.ps1` from rules (GUI driver, real project / library DB, python, node, load / soak / scaling, lint-all with extra rules >= 15 s, measured >= 20 s) plus the override list `tests\battery-tier-overrides.tsv`. Release tier 1627 runners, weekly 438. Pinned to release whatever their time, each with its reason in the tsv: `run_lint_tests`, `run_doctests_v021`, `run_dltester` (battery budget raised to 60 min). Projection on the 1.67 timings: release ~248 min serial, ~165 min with `-SkipVerified`; weekly ~382 min (Sunday 01:00 on the INT tip, plus one run the day before each freeze). An unlisted runner runs in every tier and fails `run_battery_tier_guard.ps1` (positive controls: planted unlisted / duplicate / bad-tier / stale rows and an empty weekly tier). The summary prints the tier and the count skipped by tier; `-SkipVerified` unchanged; `-Include` without `-Tier` keeps the named runners. The release step (`tools\publish-release.ps1` step 4) runs `-Tier release`.
- LINT (TAILS168 #1): `DRAGLINT_PROFILE` times the .scm type-oracle lookup (`scm-oracle`) and the per-file store resolution (`file-setup`) apart from `scm-rules`, so the rule-pass time no longer includes the manifest index probes (+1.3 s beside the deployed drag-lint.json); run_lint_disable_prunes_guard is layout-independent.
- LINT (TAILS168 #2): `lint` and `lint-all` skip a built-in per-file checker (ast-checks .. v151 lanes) when every rule id it can emit is dropped by the run (--disable, config, default OFF); a rule a dl:ok marker names still runs. `lint <file> --disable <every default-on rule>`: built-in checker time 3.97 s -> 0.32 s; findings unchanged.
- TESTS (TAILS168 #3): run_v167_RCG4_rules passes --library-db to lint / lint-all and defaults to library-Win32-D13 (21/27 -> 27/27 without a drag-lint.json beside -Exe); run_cycles_plan_partb_speed and run_query_decl_contains default to library-Win32-D13 (their library arm was silently skipped); the five heritage runners, run_all_m1_tests and nine _manifest_common runners (run_reconcile, run_reconcile_project_or_library, run_manifest, ...) honour -Exe.
- DOCS (TAILS168 #6, WEBFIX2): internal lane names and docs\INBOX citations removed from public help (lint-rules-167, v167-rc-f1 / rc-f3 / rc-g5, repo-regen-db, Circular-Dependency-Report, Type-Name-Prefix-Origin).
- HAPPENS-BEFORE (HB-LOGIN, G-67, 1.52 question HBEVORD-Q1): a modal login form shown before Application.Run. New event `app-modal:<program>|*` (every place where the statements before Application.Run can pump messages -- ShowModal, ProcessMessages, a dialog -- written in the program block or inside a routine it calls, at any depth through resolved call edges) and preset `happens-before --preset before-login --a <event>` (B = app-modal:*: does A happen before the login form shows?). The handler-order heuristic of check-init / happens-before (ruling HB5) now also sees such a pump inside a ROUTINE the prefix calls and leaves the handlers unordered (a check-init SET with relied-on-handler-order across a login routine becomes MAY-BE-UNSET; the why names the pump and the call chain). Read-only, no new index fact. Runner run_v168_HBLOGIN.ps1.
- INDEX (LIBFRESH): `index --all --fresh` rebuilds every platform library from scratch in one command: one child engine per platform, all in parallel (`--sequential`; `--platform <p>`; fewer at once with a WARNING when free RAM is under ~3 GB per child, `DRAGLINT_FRESH_MB_PER_JOB`), each building `<db>.fresh` beside the live DB, which keeps answering; on success the old files move to `<db>.before-fresh` (one generation; `--no-keep` deletes it) and the new file takes the live name. A failed, killed or stopped child leaves the live DB untouched and its `.fresh` file for a re-run to resume per file; children die with the parent (kill-on-close job). Preflight refuses (exit 2) a held DB (`ide-release`, then `stop-now --db <db>`), another index run on it, or a drive without room for the new DB (old size + 25 %, 4 GB when none). A progress line per platform every `--progress-sec` (default 60: files / total from the old DB, ETA), a summary line each; exit 1 when any platform failed, 4 on stop-now; `--dry-run` prints the plan and the verdicts and writes nothing. Replaces the manual move-aside recipe and `tools\reparse-libraries.ps1 -Fresh` for the library phase. Test: run_library_fresh.ps1 (34 checks).
- LINT (GAPS168, G-68): `rtti-unavailable` sub-kind `anonymous-field-type` judges PUBLIC fields too (owner answer to 1.52 Q17: "also public"), and the section-less lead of a class (public, or published under {$M+}); the message says `public field` / `published field`. Typed constants of a `const` section and `class var` fields inside a class are no longer read as fields. The rule ships ON by default (this line said OFF in 1.68.0; corrected in 1.68.1 -- `drag-lint rules --json` reports default_enabled true). Fixture tests\lint\rtti-unavailable.pas + run_v152_RTTI5 (and its DLTester twin) gain the public / section-less / class var / typed-const cases.
- LINT (GAPS168, G-69): `unconnected-control` widened. Limits that fell: (1) the index evidence is by SYMBOL where the index binds the reference -- a same-named control used by ANOTHER form no longer hides a dead one (unresolved references still count; no class / field in the index = the old by-name answer); (2) the class list grows by 58 classes: list / tree views, string / draw grids, TValueListEditor, TColorBox, TScrollBar, THotKey, TToggleSwitch, TSearchBox, TNumberBox, button groups, the data-aware TDB* and TcxDB* editors (wired by DataSource / DataField / DataBinding), more DevExpress editors and bar items. Limits that stay: a handler only called directly (live code), `inherited` controls, embedded frame instances, strings / comments counting as a use, hanging-handler by name. Fixtures: tests\lint\unconnected-control.* (+3 hits, +2 twins), unconnected-control.xunit\XuOther (homonym); run_v152_UNCONN 52/0.
- LINT (GAPS168, G-73): database columns are taint sources ON by default (second-order injection). `db-field-asstring` / `db-field-value` lose `"enabled": false`; new rows `db-field-aswidestring`, `db-field-asansistring`, `db-field-asvariant`, `db-dataset-fieldvalues`; all weak (warning). The walk reads the member chained after a call -- `Q.FieldByName('N').AsString`, `Q.Fields[0].AsString` (the extractor row points at FieldByName) -- and matches owner-qualified catalogue names against the LIBRARY member a site is bound to (refs.external_target), which every real project needs; typed accessors (`AsInteger` ...) stay clean. Opt out with `taint.disable`. Measured on ORM3 copies: a 17-unit seeded sample (units with SQL / shell sinks and DB reads) gave 0 findings before and 1 after (DrawingPages.pas:154, DB path -> ShellExecute after DirectoryExists, judged FP); a whole-project lint-all of the 5 default taint rules did not finish in 7.4 h on the 1.67 engine either. Test run_v168_GAPS168_dbtaint (T1-T5). G73FIX (owner ruling): the six database-column rows carry `"categories": ["sql"]`, so a DB column feeds SQL injection ONLY -- under the command-injection and path-traversal rules the value is trusted and the branch stops clean (the column -> ShellExecute FP above is gone); a non-DB source still reaches those sinks (positive control). Test T6/T7 (RED on the previous catalogue: a column reached ShellExecute and DeleteFile).

## v1.67.0-alpha -- 2026-12-08

- MARKERS (MARKER-FIX): `review-marker-unused` judges a marker for a project-composition rule (`unit-used-by-no-unit`, `ancestor-not-in-project`, `dependent-project-not-recompiled`, ...) against the `--shared-db` peers too, so a marker that a peer project's finding still needs is no longer reported unused (G1). `shared-unit --add-project <name>` is repeatable: every name is added, in order, a name already listed is skipped, one write (G3; before, only the last one counted).
- MANIFEST (MANIFEST-SAFE): a local drag-lint.json now replaces the installed one; sections are no longer merged. A `.drag-lint.json` that declares its own `"indexes"` block replaces outDir, exclude and sections of the explicit / %APPDATA% / exe-side manifest whole (owner ruling 2026-12-06, after a test folder's local sections were appended to the real ones and `index --all` re-indexed real DBs); its `settings` / `docs` keys still override key by key; a `.drag-lint.json` without `"indexes"` (CLI defaults only) changes no section. One stderr note names both files, once per run (not per `--jobs` worker). `manifest where` shows the local file and its effect (JSON key `local`); `selftest manifest-merge` runs the real loader. Precedence of the indexes block: local with `"indexes"` > explicit > %APPDATA% (layout v2) > beside the exe.
- LINT (RC-G1): 7 rules, all OFF: ctor-dtor-name, dpr-declares-routine, grouped-declaration, legacy-object-type, type-alias-not-distinct, class-too-large (threshold 1500 implementation lines; a size rule, skips generated code), routine-nesting-depth (max_depth 1, max_nested 3). Page lint-rules-167.
- LINT (RC-G2): 5 rules, all OFF: directive-not-restored, report-memory-leaks-in-release, case-without-else, manual-rounding, kdf-low-iterations (CWE-916).
- LINT (RC-G3): 5 rules, all OFF: file-exists-toctou (CWE-367), dunitx-expected-exception-without-fail, inline-declaration-captured-by-anonymous, monitor-wait-not-in-loop, raise-in-hash-or-tostring.
- REPO (TT-1): repo read-dfm: fields of datasets with no Firebird table get a dataset home (schema 9, DL_DATASET_HOMES, TABLE_NAME `@Form.Dataset`); `--project-dfms --db <index>` reads every DFM of the project index; data-field properties (Required, EditMask, ReadOnly, Precision, non-string Size) go to FIELD_PROPS; write-dfm / gen-calc / gen-handlers use the home; gen-orm / gen-dataservice / gen-const skip homes, alter-table refuses one; repo check reports a home whose DFM is gone (dataset-home-missing). Repository schema 8 -> 9 (`repo migrate --apply`). Page tt1-dataset-homes.
- REPO (TT-2): repo write-grid / read-dfm: grid columns for the fields of a dataset home -- write-grid finds the table of a view on a memory table with no table (its dataset home), on a query with SQL only or on a CopyDataSet / AttachedTo dataset without --table, and adds data, calculated, internal-calculated, lookup and aggregate columns (cxGrid table / banded / layout views and TDBGrid); read-dfm stores the grid columns of such views under the home / linked table instead of an empty TABLE_NAME, so read-grid and read-dfm agree.
- REPO (RG-D): database regeneration is PUBLIC -- `repo regen-plan` / `regen-build` / `regen-verify`: registry status shipped, --help without "internal", README / AI-USAGE rows, wiki repo-regen-db rewritten as the whole procedure (backup, seed / refresh-schema, plan, dry run, build, swap card). A verified `regen-build --apply` with a --source prints the owner's next steps (a verified repo backup, regen-verify --for-swap on that plan directory, the swap card by hand); connection strings stay placeholders, --json unchanged. drag-lint never replaces, renames or shuts down a database: the swap stays an owner step.
- LINT config (IB-A, INBOX-151 #18): STRING options. First key `header`: the file-header template as text (a string or an array of lines) or the path of a template file relative to the config folder; a missing template file is reported once per unit; `drag-lint-header.txt` stays the fallback when the key is absent or empty; a profile that names it replaces the top-level value.
- LINT config (IB-A, INBOX-151 #3): dedicated key `disallowed.dfm_properties` for `disallowed-dfm-property`: entries `Class.Property` or `Class.Property=Value` (`*` = any class), with `reason` / `except`; a malformed name is a config error. The older `dfm:` prefix in `disallowed.names` keeps working (both lists are read); the shipped Connected / Active default yields to an entry in either list.
- LINT --fix (IB-C, INBOX-151 #9): fix-all (no --fix-rule) opens the platform library ONCE per fix run and shares it between the with, parameter-type-too-wide and naming fixers -- one "no --library-db given" NOTE instead of two (the library itself has been opened since 1.52 FIXLIB).
- TESTS (IB-C, INBOX-151 #5 / #9): run_v152_FIXLIB gains (c) the write went through the compile gate and (d) fix-all with no --library-db; run_v1522_Q5_unit_not_in_dpr_closure gains T4-T6 / L4-L6 (lint-all without --project, lint --project and the index --project report each name the shared-folder unit once and never the library unit).
- LINT (IB-D, INBOX-151 #1): new rule ui-call-reachable-in-console-or-service (OFF): from console programs, service programs, TService methods and the initialization sections of the units they use, one index walk finds dialogs reached through other units -- across interface and virtual dispatch and at any depth. The ON rule ui-call-in-console-or-service keeps its 8-hop static-call pass and its findings; the new rule adds only the sites that pass did not report. lint-all only.
- LINT-ALL (TAILS167-LINT T1): a project-dependent rule (ifdef-undefined-symbol, platform-divergent-define, repo-* / schema-* / lookup-*) is never dropped silently: a DB copy resolves its project from the program file the index recorded; what still cannot run is named in a `note: N project rule(s) not run` line and counted in the summary.
- LINT-ALL (T2): `--rule <list>` with review-marker-reason-unreviewed / review-marker-malformed in the list no longer switches narrowing off (YADF copy: 156 CPU s -> 3 CPU s for a two-rule list; same findings).
- LINT-ALL (T3): the default text report goes to `<temp>\drag-lint\reports\<db base>\`, never beside --project / the DB (the source tree).
- REPO (T4): `repo seed-fb --ddl` refuses a script that ends its statements with a lone `^` line without SET TERM (exit 1, file + line, nothing written) instead of storing corrupt domain facts; ordinary DDL inside a SET TERM block is now read (only PSQL bodies are skipped).
- LINT false positives (FP-F1, rules still default OFF): else-after-exit on an else-if chain arm only when every earlier arm leaves too; missing-const-param skips methods that may implement an interface method (const there breaks F2063 / E2211); method-could-be-static skips RTTI-attributed methods (DUnitX [Test]) and sees Self in nested routines; loop-control-flag skips fixpoint flags reset in the body, flags set only in a nested loop, Result and flags read after the loop; default-encoding-io no longer fires on the TFile text API, TStreamReader / TStreamWriter.Create (UTF-8 by default), type-name receivers or an encoding passed as a call / variable; mutable-global-variable reports interface-section vars and public class vars only; commented-out-code skips examples indented under comment prose and DB-RAD generated routines. The else-after-exit, missing-const-param and method-could-be-static fixers decline the same shapes.
- LINT false positives (FP-F2, rules still default OFF): data-clump -- a parameter list a contract fixes (event handlers with Sender, interface methods and their implementations, overrides) and thin forwarders (<= 6 lines) are not carriers; rtti-unavailable -- a property DefineProperties streams through a named reader / writer is the covered-by-hand info, not the lost-from-stream warning; opaque-to-analysis -- members of a library-typed with subject, calls on a local / parameter of a non-project type, unit-qualified casts, helpers of intrinsic types, for-in over an untyped receiver and library routines written in another case are no longer opaque; unsafe-typecast-without-is -- `X is not T` / `not (X is T)` guards, an object the routine built with `T.Create*` and `inherited NewInstance` count as guards; feature-envy -- receivers bound by their declared type, own fields / methods count as own use, a call and its member access count once.
- LINT false positives (FP-F3, rules still default OFF): redundant-begin-end reports only a begin..end whose single statement is simple or fits on one line; prefer-case is silent for string / float / Variant / pointer / object selectors and a member-of-variable constant; undocumented-check-suppression accepts a comment right after the directive; manual-rounding reports Trunc / Int only (Floor(X + 0.5) is correct half-up) and not a provably non-negative sum; todo-comment skips tool stubs (-o YADF, -c MM), a marker quoted after other comment text and a TODO that continues a wrapped sentence; inherited-order exempts a TThread descendant's destructor; default-parameter reports only declarations visible to other units; unneeded-forward-declaration skips Type Library import units; negated-condition-with-else is silent on else-if chain links, the `if not (X is T) then inherited` Assign idiom and one variant of an {$IFDEF} pair.
- LINT false positives (FP-F4): class-too-large ignores short Get / Set accessors (<= 6 lines) and skips generated accessor classes (threshold `class-too-large.accessor-pct`, default 90, 101 disables); inline-declaration-captured-by-anonymous reports only closures that outlive the iteration (stored, queued, TTask.Run, *Async*); di-service-locator exempts container parameters, unit-level lazy accessors and TService start-up handlers; regex-redos-literal reports only ambiguous loops (new analyser, also catches `((a+)a)+`; a group fenced by a character its repetitions cannot take is linear and silent); copy-paste-assignment (and its fixer) stays silent when the paired member does not exist.
- LINT (RC-G4): 4 index-backed rules, all OFF: dfm-input-control-on-form-root, explicit-default-property-reference, unused-guard-interface (CWE-667), dfm-component-unused (lint-all only). They read the project index and report nothing without one. Page v167-rc-g4.
- LINT (RC-F3): consecutive-declaration-section, empty-declaration-section, legacy-initialization-section, uses-not-alphabetical (all OFF): four declaration-section hints with a lint --fix through the compile gate; the uses sort is risky + manual-only. Fixable rules 147 -> 151. Page v167-rc-f3.
- INDEX (L1-HASHED, owner OD-4): `settings.conditionalCopies` auto now holds project copies only for a libraryResolve section or a --library-db run (M2022 DB +33 % without it); new value `on` forces copies.
- INDEX (L1-HASHED H-01): include-variant merge keeps expr_ordinal -1 on a lookup miss (latent; no emitted-row change).
- QUERY (L6-SQLJOIN): `query --text` finds SQL split over several `Q.SQL.Add(...)` lines or a SQL.Text / CommandText concatenation (new extracted row kind `sql-joined`; `--kind sql-joined` selects them, `--source sql` includes them; rides the 1.67 extractor re-parse).
- LINT (NOISEFIX, FP fixes): float-equality-comparison exempts a literal-0 operand; global-form-variable counts only the .dfm root class as a form and exempts its IDE-generated variable; public-field only in the interface section; locale-sensitive-conversion skips Format / FloatToStr feeding Writeln(ErrOutput) or a *Log( sink; local-field-prefix exempts F-prefixed dataset-field locals; god-class / high-response skip designer forms (high-response also DUnitX [TestFixture] classes); older DB-RAD generator units (hash-less region) drop god-class / unit-too-large / high-response / duplicate-code; unit-used-by-no-unit exempts [TestFixture] units; duplicate-code streams an over-cap hash bucket instead of skipping it.
- LINT (NOISEFIX, defaults): review-marker-unused does not judge a dl:ok for a rule the run does not keep; review-marker-remeasured ships OFF (one stderr summary line; still listed for a narrowed `--rule X` run); public-writable-field ON by default (owner 2026-12-07; overlaps public-field).
- FIELD REPOSITORY (L2C/L2E): the ORM generator writes lint-clean units; upgrade-orm inserts regions 17/19 behind the AssignTo body (method-order clean); rtti-unavailable warning has a positive control.
- TESTS (PY-ZERO): 91 PowerShell runners and 4 .bat drivers no longer need python (sql verb / DlSqlite); new guard run_no_python_guard.ps1.
- LINT (RC-G5): three taint sinks on the interprocedural taint engine, all OFF: taint-format-string (CWE-134), taint-open-redirect (CWE-601), taint-regex-injection (CWE-1333; TRegEx.Escape / TPerlRegEx.EscapeRegExChars sanitize). Page v167-rc-g5. Known gap (1.68 extraction): a parameter-rooted member chain emits no ref rows, so a WebBroker / Indy request PARAMETER is silent for every taint rule.
- LINT (RC-P, PRO-GAPS): 4 .scm rules, all OFF: type-name-suffix, inline-declaration-explicit-type, explicit-bitwise-not, cast-before-free (a field operand is typed only through the lint-all type oracle). Page v167-rc-p.
- LINT (RC-F2): superfluous-semicolon, tab-character (threshold tab-character.tab-width, default 8), trailing-whitespace -- three OFF structure hints with compile-gated autofixes. Fixable rules 151 -> 154. Page v167-rc-f2.
- LINT (RC-F1): contains-before-remove, empty-argument-list, explicit-tobject-inheritance, free-then-nil-to-freeandnil (fixer risky), pascal-style-result, use-last-element -- six hints with lint --fix fixers through the compile gate; a fixer that cannot prove its rewrite keeps the behaviour returns no edit. Fixable rules 154 -> 160. Page v167-rc-f1.
- LINT: ui-call-in-console-or-service no longer reports a call chain whose "dialog" is only a dialog name in a comment or string (the host walk reads the masked text; the CLI's own drag-lint.dpr false positive is gone).
- LINT: prefer-case stays silent when a compared-with side is a variable the source declares (local, parameter, inline var, unit var) -- a case label must be a constant (new .scm predicate #not-declared-var?).
- PURITY: the scoped purity run's library stamp no longer includes the library -wal write time (any reader touched it and forced a whole-database run); it uses the -wal size and header salts.
- CHARTS: the last Graphviz dot.exe candidate is %ProgramFiles%\Graphviz\bin\dot.exe (the installer default); set DRAGLINT_DOT or settings.json "dot" for another location.
- TESTS: run_dltester.ps1 shards an unfiltered run by DUnitX category (-ShardJobs, -Categories, -PlanOnly; battery floor 2400 s); run_lint_tests.ps1 stages rules in a private folder (--rules-dir) and is safe to run concurrently.
- LINT DEFAULTS (DEFAULTS167): 52 rules switched ON by default, each measured precise on DB copies of DL, YADF, ORM3 CLIENT and ORM3 SERVER (1.19 M lines; MEASURE-ON, then re-measured after the FP-F1..F4 fixes, and the RC lanes' own measurements): boolean-flag-parameter, component-fixed-pixels, component-palette-icon, control-fixed-bounds, ctor-dtor-name, cycle-participant-unit, dfm-default-component-name, dpr-declares-routine, field-could-be-local, file-exists-toctou, identifier-case-mismatch, index-loop-to-for-in, legacy-tlist, local-shadows-field, method-order, nested-try-depth, raise-in-except-without-inner, redundant-field-init, repo-caption-drift, repo-derived-field-editable, repo-grid-column-unknown-field, routine-nesting-depth, string-if-chain, trivial-accessor, var-param-never-written, variant-in-loop, virtual-never-overridden, write-only-property, missing-const-param, default-encoding-io, commented-out-code, mutable-global-variable, loop-control-flag, method-could-be-static, data-clump, rtti-unavailable, redundant-begin-end, prefer-case, undocumented-check-suppression, default-parameter, unneeded-forward-declaration, negated-condition-with-else, class-too-large, explicit-default-property-reference, consecutive-declaration-section, empty-declaration-section, superfluous-semicolon, trailing-whitespace, pascal-style-result, use-last-element, explicit-tobject-inheritance, free-then-nil-to-freeandnil. Default-ON rules 418 -> 470. Kept OFF on purpose: todo-comment (duplicates compiler-magic-comments, which is ON), di-service-locator (overlaps the DI hot-path rule on the same Resolve lines), dead-store-before-out-arg and fan-in (cost gates: the out-aware liveness solve and ComputeAllFanIn run only when the rule is on), else-after-exit (useful 53 %), unused-guard-interface and every zero-finding rule (unproven), empty-argument-list (78 %), the 1.67 taint sinks, tab-character (6 per 1,000 lines). Turn any of them off per project with `"disabled": [...]` in drag-lint-lint.json or `--disable <id>`.
- DATAMODULE (DATAMOD-1): `datamodule report <module>` -- what a data module (or form) holds and who uses it: components by role and by connection / transaction, per-dataset tables / fields / SQL / events / code calls / .dfm bindings, consumers in code and in .dfm files, links to other modules, unused data components, DataSet assigned in code. Read-only, no re-parse.
- USAGES / IMPACT (DATAMOD-1, gap G1): `usages` and `impact` count the .dfm properties that name a component (DataSet = dmMain.qryCust, Connection = frmMain.IBD, Styles.Content = dmStyles.cxStyle1): usages group `dfm_bindings`, impact `dfm bindings: N in M .dfm file(s)`; the LSP draglint/usages reply and the IDE Find Usages tree show the same group. Loader2025 `usages --name IBD`: 0 -> 308; ORM3 client `usages --name dmStyles`: 0 -> 311.
- DATAMODULE (DATAMOD-2): `datamodule list [--all]` -- one line of sizes per data module (components, datasets, consumers, unused ...), biggest first; --all adds forms holding data components and code-built holders. `datamodule report` answers a class or unit with no .dfm whose fields are datasets (ORM3 ViewModels, kind code) instead of refusing it.
- CHARTS (DATAMOD-2): `ask datamodule-map --target <module>` (question 46) -- the module's components by role, who binds / calls each, links to other modules, unused components marked; IDE Reports menu row.
- LINT (DATAMOD-2): four project-wide rules, ON by default (owner ruling): datamodule-too-large (info), datamodule-component-unused (hint), datamodule-ui-unit-in-uses (warning), dataset-shared-by-unrelated-forms (hint); thresholds in the wiki page datamodule-rules.
- USAGES / FIND-CALLERS (DATAMOD-2): `usages --rw` and `query find-callers` (plain and --resolved) list the .dfm properties that bind a component; find-callers exits 0 for a component bound only from .dfm files. datamodule-form-global names the module's .dfm bindings to the form (Connection = frmMain.IBD) and carries the form variable as its related location.
- PIPEMOD (CORE, experimental): shared units of protocol dl-data 1 (frames, typed rows, chain, driver interface, module skeleton with standalone CLI, streaming seed-CSV dialect) and the dl-data-fake test module (Win64 + Win32; test-only, never staged).
- DATA (PIPEMOD-HOST, experimental, opt-in): `drag-lint data modules | probe | list | export | resume | discard` drives the plug-in data modules (dl-data-<kind>.exe, protocol dl-data 1). Modules are found through data.modules.<kind> in the manifest, then <engine>\modules\, then <engine>\modules\x86\ (never PATH); an installed module of another version is refused. `data export` relays the rows of a source module into the CSV module (a NEW folder of TABLE.csv + export.json) in batches of 1000, one commit + one flushed BATCH journal line each, checking counts and the table chain of both ends; `data resume` continues an interrupted export from the last committed batch (spec 3.8 rules); `data discard` deletes only a job-owned folder. Each module runs without a console inside a job object (KILL_ON_JOB_CLOSE): none outlives drag-lint. No credential on the command line.
- REPO (PIPEMOD-FB, experimental, opt-in): `repo regen-build --via-modules` -- the rows of a regeneration move through the new data module dl-data-firebird.exe (Win64, protocol dl-data 1; code copied from the in-engine pump, which stays the default until 1.68): one read-only snapshot in the source module, one prepared insert per row and one REAL commit per batch of 1000 rows in the target module, which writes only into a database carrying this plan's INCOMPLETE mark; new journal lines MODULE / TABLE-BEGIN / BATCH / TABLE-DONE. RG_BATCH_ROWS is now 1000 (was 2000) for both paths. The regen row seam gains IRegenRowSourceResumable / IRegenRowSinkResumable and PumpTableJournaled (the resume rules of SPEC-PIPEMOD 3.8; --resume itself is 1.68).
- DATA MODULES (PIPEMOD-BUILD / CSV / PDX, experimental): dl-data-firebird.exe and dl-data-csv.exe (Win64) ship in <engine dir>\modules\, dl-data-paradox.exe (Win32, read-only, needs an installed BDE) in modules\x86\. Built by build\build_pipemod_all.bat (called at the end of build_draglint_win64.bat), staged through stage-engine.ps1, installed to {app}\bin\modules by the setup and packed into the win64 zip (hash- and bitness-checked). No BDE and no Firebird client are shipped. The test-only dl-data-fake.exe is never staged, packed or installed.
- LINT fix (TAILS167B B3): field-free-without-nil autofix declines inside a `with` body. There the name can bind to a PROPERTY of the with subject; FreeAndNil(Prop) compiles in Delphi 13 (the const [ref] argument gets a temporary) but frees the object without running the setter, leaving the property's field dangling. The finding is still reported; only the rewrite is withheld.
- LINT (TAILS167B B4): referenced-never-set -- a private field written as `Result.<field> :=` inside a function whose declared return type is the field's class (a factory method of another class or a plain routine of the same unit) now counts as written (was reported "read but never written"). A same-named field of another class is never credited; nested routines and anonymous methods keep their own Result.
- DATA (TAILS167B B5): `drag-lint stop-now --db <output folder>` stands a running data export / resume down: the batch in flight is acknowledged, both modules are cancelled, the journal ends CANCELLED, the run exits 4 (stood down) and `data resume` continues it. Ctrl+C / Ctrl+Break is tested (exit 2, E_CANCELLED, resumable). stop-now: an engine that takes the status request and never answers is skipped after 5 s ("no reply within 5000 ms") instead of holding stop-now forever; the shutdown request waits at most --wait + 75 s.
- DATA MODULES (TAILS167B B2): dl-data-csv no longer holds a long blob field in memory: the reader streams it back from the file when it is sent (peak working set for a 96 MiB blob 16 MiB, was 810 MiB; for a 5 MiB blob 16 MiB, was 51 MiB).
- VS Code extension (TAILS167B B1): the private engine copy also mirrors modules\ (and modules\x86\), so `data` and `repo regen-build --via-modules` run through the copy find the dl-data modules.
- TESTS (PIPEMOD-CONF): PIPEMOD conformance suite -- one check list (C-HELLO, C-FRAME, C-LIST, C-READ, C-WRITE, C-RESUME, C-CANCEL, C-RO, C-OWN, C-CRED, C-TMP, C-DEAD, C-OLD, C-CLI, C-MEM) every data module must pass, in process (DLTester area pipemod) and out of process (run_pipemod_conformance.ps1, kinds fake / csv / paradox); every group has a positive control on the fake. The B frame of a referenced blob now fits 1 MiB including its header (chains of blobs over 1 MiB - 9 bytes differ from pre-fix builds).
- TESTS (COPYBIND-167): new runner run_v167_COPYBIND (fixture tests\fixtures\v167\copybind, 29 checks); reparse_acceptance.ps1 attributes init_deps rows by text -- a row naming a COND-SEL copy unit is a copy row, and an old '?' row the new index replaced by rows into copies is a copy row of the old side (selftest section H); run_cond_oracle X3b: a library ROUTINE typed by the copied class binds to the copy (O3 / O4), X8 counts 6 edges.
- INTERNAL (LOOPZERO-DL): self-LoopZero of drag-lint on the 1.67 default-ON set -- lint-all 6,135 -> 3,956 findings (warnings 506 -> 358, the rest triaged): three autodoc passes, autofix waves (redundant-begin-end, length-zero-compare, nonminimal-bool, collapsible-if, ifthen-to-if-expression, index-loop-to-for-in, unused-local, unused-unit-in-uses, method-could-be-static, missing-const-param, ...), 13 bare raises -> specific RTL exception classes, 29 reviewed dl:ok markers. Fixes on the way: a row loop in DRagLint.CLI.Export whose Continue skipped Q.Next (could spin forever), shadowed handlers, destructor nil guards, thread top-level try..except, used-before-assignment, a checked stdout WriteFile.
- DOCS (DOC-LFR): library-first-resolve page -- a resolve pass without a library store keeps the library targets of the last library run (1.52 EXTR H1); new runner run_v167_DOCLFR_nolib_keeps_library_targets pins it for library reads and type_use targets.
- INDEX (PTR167, resolver; rides the 1.67 re-parse): the bare type text of a System built-in (Pointer, Cardinal, Integer, ...) no longer binds or types a project's GENERIC type of the same name. Spring4D declares Pointer<T> = record (Spring.pas); every bare Pointer in a project that indexes Spring.pas -- P: Pointer, : Pointer results, Pointer(X) casts, SizeOf(Pointer), the element of a TList / array of Pointer -- was bound to Spring.Pointer<T> (type_use refs, ref_types, ref_subscript_types). Pointer<Integer> with its argument still binds the generic; a project's own non-generic type beside a generic twin still wins. Measured on DB copies: Loader2025 253 refs / 3724 ref_types / 101 subscript facts, M2022 253 / 14183 / 370 (+1 call edge ambiguous -> certain: EurekaLog Info(O: TObject) now picks the TObject overload), YADF 0.
- TESTS (PTR167): run_v167_PTR167 (18 checks; fixture tests\fixtures\v167\ptr167): RED 11/7 before the fix, GREEN 18/0. It supersedes run_v169_EXT_COPY_PTR + tests\fixtures\v169\copy_ptr of lane/v169-ext-prep (same contract, narrower; not merged).
- REPO (ORMT3-ENUMREAD): gen-orm / update-orm region 19 (BinRead) reads an enumeration with `fX:= AReader.ReadEnumByte<TEnum>('X');` (ORM3 COMMON hg rev 53 c4a6454d6f08: range-checked, EMicStreamError above High(T)); TEnum.FromByte fell back silently on a bad byte. Write side unchanged (Write(fX.ToByte)).
- REPO (ORM redo T11 rest): `repo gen-orm-tests` also tests the MStreams Writer / Reader, the TComponent stream, Assign and the interface Assign (deep copy), Initialize, and writes Test.ServerLoad.<T>.pas per keyed table (Load miss leaves the object unchanged; NULL survives Load + Save, category OrmNull). The field repository's NULL_FLAG is read (TOrmBinField.NotNull).
- REPO (ORMGEN7, lint-clean output): generated test units use named fixture constants, bit-exact double / timestamp comparison, constant SQL (wrapped constants carry an emitted dl:ok), a fixture class TOrmFixture<T>; _CLIENT units of a keyless table no longer call Format without a specifier; enumeration stream handlers lose '_' (method-pascalcase); the server DI unit is uDIContainerConfig; the client DI unit and a long RegisterDependenciesServer carry an emitted dl:ok; generated units and regenerated region bodies carry no trailing whitespace (DEFAULTS167 turned trailing-whitespace on; region hashes ignore whitespace and update-orm keeps a whitespace-only difference byte for byte); the CLIENT base unit writes its two if / else positively (negated-condition-with-else). duplicate-code on generated per-table code stays (clone by design; needs a project rule_overrides row).
- TESTS (ORM167): run_v167_ORM167_T11 (17 checks, dcc64 + private embedded Firebird) and run_v167_ORM167_O2_lint (5 checks); changed expectations in run_v166_ORMT2_A, run_v166_ORMT2_C, run_v165_ORMT_A3 and the BINALL goldens.
- FIXES (NRFIX): noreturn-contract reads the declaration header for a call that comes before a split routine's body.
- PERFORMANCE (REDFIX2): duplicate-code's over-cap bucket stream skips the shifted windows of a self-similar run (LSP loose-open of a 10k-line file 171 s -> 27 s CPU).
- LINT (DISABLEFIX): `--disable` narrows what lint RUNS, not only what it reports, so a disabled rule costs no time; guard run_lint_disable_prunes_guard.ps1.

## v1.66.0-alpha -- 2026-12-05

- SAFETY (GATE-A): the compile gate PROVES what build 2 compiled -- every changed .pas/.dpr/.dpk carries a `{$MESSAGE HINT 'dlgp-..'}` line through build 2 (msbuild /p:DCC_Hints=true); a rewritten unit whose hint is missing is `REFUSED (not-compiled)`, exit 1, rolled back (before 1.66 a project that does not compile the edited unit built clean and the gate kept the edit, even one that does not compile). New stderr line `compile gate: proof: build 2 compiled every rewritten source file (N)`. Every gated verb except `cycles --fix`.
- SAFETY (GATE-B): LSP `textDocument/rename` with the client setting `renameCompileGate: true` (default off) builds the edits on a scratch mirror of the project through the compile gate first; a refusal is error -32803 naming the kind (compile-error, not-compiled, dirty-baseline, build-timeout, scratch-unavailable, no-project). `rename --apply`, the naming `lint --fix` and the multi-project rename are pinned on GATE-A's proof.
- LINT --fix (AUTOFIX-A/B): new fixers through the compile gate -- missing-begin-end, redundant-begin-end, inherited-without-ancestor, redundant-field-init, unneeded-forward-declaration; risky: missing-inherited-call, pos-arguments-swapped (now coded; declines unless exactly 2 arguments -- the 1.65 json fix dropped a PosEx offset); manual-only (`--fix-rule`): missing-begin-update, trivial-accessor, loop-off-by-one, stream-position-not-reset. Fixable rules 136 -> 147.
- LINT (RC-E): 8 rules, all OFF: hardcoded-crypto-key (CWE-321), raise-in-except-without-inner, regex-redos-literal (CWE-1333), double-checked-locking (CWE-609), stream-position-not-reset, task-captures-modified-local (CWE-362), oncalcfields-sets-datafield, onchange-assigns-own-control (both read the .dfm beside the unit).
- LINT (R4): di-per-thread-in-task (ON, project-wide), di-registered-never-resolved (OFF), nested-try-depth (OFF), unused-label (ON), negated-condition-with-else (OFF), rsa-key-too-short (ON, CWE-326), fixed-cipher-iv (ON, CWE-329), cookie-without-secure (ON, CWE-614 / CWE-1004); the ON rules found 0 on the ORM3 SERVER / CLIENT copies.
- LINT (R5): variant-record-punning (OFF, CWE-843): a variant-part field read through the receiver that last wrote another branch of the same variant part. noreturn-contract's "falls off its end" follows dcc64 W1080 ({$WARN INVALID_NORETURN OFF}, {$WARNINGS OFF}, try..finally around a noreturn call, same-unit callee with a noreturn implementation header); 5 false findings in the RTL / FireDAC gone.
- LINT (FP166): dataset-open-without-close skips a member dataset closed before its open and in-memory datasets (ORM3 SERVER 133 -> 0); unused-parameter skips default-section methods of form / frame / data-module descendants.
- GITHUB (GH166-A/B): #23 `impact` on a property or field walks its resolved accesses (also MCP get_impact); #25 `info` verdict files-changed + `stale_files` in --json; #26 a file over --max-file-kb is warned on stderr, counted on the Done line and named by outline / query / find-callers; #27 `hover` names the overloads of a qname, `--line N` picks one; #28 a .dpr uses line is PROJECT FILE in `query unit-usage`; #29 `query find-callers --qname Unit.TClass.Method`, context banner fixed; #30 an unknown name says `no symbol <name>`; #31 query verbs no longer print the no-manifest lint warning.
- SBOM (SBOM-VEX): `sbom --vex` code_not_reachable follows the call graph -- a reference inside library code nothing in the project reaches no longer forces in_triage (conservative roots; walk capped at 500 routines).
- CHARTS (CH2a, CH2b): `ask table-relations` (FK / stored relation / lookup ER page of the field repository), `ask form-data-map` (datasets, sources, master-detail, bound controls, lookups of one form), `ask findings-map` (treemap of lint findings per unit; --mode severity, --to delta), `ask thread-map` (thread entries and the UI, globals and DI resolves they reach); IDE report questions 41 -> 45.
- REPO (ORMT2-D): `repo upgrade-orm-headers --fix-callers --db <index>` also rewrites the resolved AssignI calls on a converted Tmc / Imc pair in any file of the indexed project.
- REPO (ORMT2-E): `repo update-orm` keeps hand code in a numbered region WITHOUT a hash (every TableTools / pre-1.55 unit) -- it is listed REFUSED instead of silently overwritten; legacy generator output (OrmLegacyForm + 24 named TableTools line forms) still regenerates. BEHAVIOUR CHANGE: `update-orm --apply` can exit 1 on legacy units.
- REPO (ORMT2-A, ORMT2-C): `repo gen-orm` writes BinWrite / BinRead per table for the ORM3 Binary object format (DB-RAD regions 18 / 19; an enumeration is one byte) and `repo update-orm` inserts the pair into older units; `repo gen-orm-tests --tests-dir <folder>` writes one DUnitX round-trip unit per table. Field order = wire format: deploy SERVER + CLIENT together after a column change. Fix: regions 10 / 11 with a TDate / TTime column compile again (TDateTime(fX)).
- REPO (ORMGEN6): generated ORM stream code goes through StreamOut / StreamIn helpers (uMicStreamFields): generated units' cyclomatic 42 -> 0, cognitive 24 -> 0; the DI registration is written once; `repo update-orm` writes the missing uMicStreamFields.pas (the helper gen-orm writes) when a planned unit names it and neither the code folder nor the index has it -- an existing helper is never touched (ORMSF166).
- REPO (ORMN166): every ORM verb (gen-orm, update-orm, gen-dataservice, upgrade-orm-headers, adopt-regions) refuses a flag it does not take with exit 3 `Unknown argument: <flag>` (gen-orm still accepts --server-dir / --client-dir, which the IDE plugin passes); update-orm / gen-dataservice / adopt-regions / upgrade-orm-headers write each unit through a temp file and one replace.
- REPO (internal, RG-C): regen-plan / regen-build / regen-verify rehearsed on two ORM3 copies (2,863 and 1,784,985 rows, regen-verify 0): legacy UDFs declared again, orphaned grants and USAGE-on-domain rows left out and listed, zero-length BLOBs kept, SQL dialect 1 databases refused plainly.
- IN-PROCESS (INPROC): every Run resets the run-level caches keyed by the store's address (DLTester, IDE plugin, MCP host): no more ping-pong of `Registered as:` tags between two indexes in one process; index lock released when Run returns; review markers inside ''' strings ignored.
- IDE (IDE-AV): 16 fire-and-forget anonymous threads in the plugin are owned (CreateOwnedAnonymousThread) and joined at unload, else the BPL stays loaded -- the shutdown AV at rtl370+132A3E class is closed (the original one was fixed in 1.62).
- CLI (TAILS166): `reconcile-project` says WHY a unit is STALE (`[built-in pattern "*_OLD*"]`, `[date stamp _YYYYMMDD]`, `[indexes.exclude glob "*BACKUP*"]`; `reason` per stale item in --json) and reconciles a .dproj whose <MainSource> is a package (.dpk; --apply writes nothing for it); `outline --file <path> --db <db>` for a path the DB does not index outlines that file from a fresh parse and says so on stderr instead of answering from the indexed namesake.
- FIXES (TAILS166-R/F, REV-165 nits): catch-all-not-handled matches a handled-name part on a word boundary; assign-override-unsafe-cast ignores `class of`; memory-op-count treats var/out parameters as unknown size; loop-var-too-narrow --fix keeps no process-global state; loop-index-out-of-range / setfocus-in-formcreate skip a High/Low/Length-guarded index and read a UTF-8 BOM DFM; regen-build no longer advises --discard when it failed before the target existed; regen-plan counts two identical unnamed constraints; a one-column seed CSV keeps an empty value as NULL; MCP find_callers receiver_type searches every served DB; `query regions` skips a locked file with a warning; the LSP proxy lints only file: URIs of existing .pas/.dpr/.dpk/.inc; property-accessor-name is silent for an inherited virtual Get/Set accessor; self lint-all errors of the 1.65 acceptance run fixed (doc-param-not-in-signature x2 in OrmGen.pas, a used-before-assignment false positive in ChartsTests).
- FIXES (REVFIX-166, REV-166 blocker): `repo upgrade-orm-headers` (and `--fix-callers`) REFUSES a unit that holds a character above 127 instead of writing it back with '?' (an i / u unit refuses both units of its pair and none of its callers is rewritten; the dry run lists `REFUSED ... above 127`, --apply exits 1 and leaves the bytes); gen-orm / update-orm / upgrade-orm-headers --apply keep an existing unit's on-disk letter case (uOrders.pas is no longer renamed uORDERS.PAS); `lint --fix` loop-off-by-one declines `Length(X)` unless X is a 0-based dynamic array (on a 1-based string the old fix still read S[0] and skipped the last character); the DLTester crashed-run sweep deletes only run-id folders that carry dltester-run.marker, never other folders of a shared DLTESTER_TEMP.
- FIXES (AUTOFIX-FIX): `lint --fix` declines where a 1.66 fixer changed behaviour or broke the build -- else-after-exit and identical-then-else no longer unwrap a block that declares an inline var / const / for-var (the managed inline var outlived the block, so output order changed); missing-const-param declines a method of a class that may implement an interface (the fixed code did not compile, F2063 / E2211); method-could-be-static declines attributed methods and methods of attributed classes (RTTI surface, a policy). The checkers still report these shapes.
- IN-PROCESS (TAILS166-D/I): a host that runs DRagLint.CLI.Run in its own process (DLTester) opens no control channel, so a stop-now / shutdown from another session no longer ends it; the "skipped N unverified caller edge(s)" note is written at the end of every Run, not at process exit; the fix test seams (IsUnderTemp) cover %LOCALAPPDATA%\Temp and 8.3 / long spellings.
- TESTS (TAILS166-H, -D, MCP-REST): run_concept_search, refactor\run_find_unit and run_smoke checks that could not fail made falsifiable; 421 runners default -Exe through tests\autotest\lib\RunnerDefaultExe.ps1 (DRAGLINT_EXE, this tree's dll-win64, else its own Debug build); TDLWorkDir.Drop names a folder it could not delete; new run_post_edit_hook_guard.ps1.
- INDEX: no extraction change and no re-parse in 1.66 (extractor hash re-pinned for a stderr-only Core.Indexer change, version unchanged).
- TESTS: DLTester1 gains the DTEST2a..2o twin areas (t2o1 last, 218 tests) and the inproc area; DLINT made the tests\dltester tree lint-clean (255 -> 72 findings in 1.66 files, the rest reviewed).
- REPO (ORMT2-B, ORM redo T8 / T10): `repo verify-preserve` proves an ORM generator run changed nothing outside the generator's regions (`outside_changed=<n>` per unit; `--before` / `--after` folders or files, or `--run <id>`; uses changes listed, line ends counted; exit 1 on a change). Every `--apply` of gen-orm / update-orm / gen-dataservice / upgrade-orm-headers / adopt-regions records a run (`<repo folder>\dl-orm-runs\<id>\manifest.json` + before-bytes; `--run-dir`, `--no-manifest`) and `repo restore --run <id> [--apply]` undoes it; a file changed since the run is REFUSED.
- INDEX (RE-PARSE REQUIRED, EXT168-PIN): EXTRACTOR + RESOLVER 1.67.0-alpha, index schema 29 -- every index (project and library) re-parses once, fresh, on its first index run after this release; heavy CPU for a while on large projects and the libraries. One bump for the whole 1.67 extraction block: address-taken routines get an 'address' call edge, not a call (GitHub #24); calls through procedure-typed slots bind the slot; .dfm events without the On prefix (GitHub #22); .dpk contains entries as unit uses (GitHub #28); noreturn on a forward's implementation; anonymous / routine-local inline record fields and casts to a routine-local type bind; overloads keep their own local types; 'class abstract'; conditional indexing (define-symbol sets, project copies shadowing the library); a project copy of a library unit answers like the library -- `List[i].Member` through TList / TObjectList / TDictionary / Spring IList binds the element type's member, `TArray<X>` / `TList<X>.Create` never name the copy's non-generic TArray / TList, members of copied types the project cannot bind keep the library name, and a project routine named like a copied RTL routine (BoolToStr, StrToFloatDef, Sign) is not made ambiguous (COPYBIND-167); per-compiler library DBs; parameter-rooted member chains in data_flows; case-insensitive binding lookups; library class-ref types in any case; an inline variable is not in scope inside its own declaration -- `var Syn:= Lines(SYN)` and a `for var I := 0 to I do` header read the OUTER name, as dcc does, so the read binds there and used-before-assignment no longer reports an error on the line (EXT-CATCH UBA-1); a type name the project does not declare (`Memo1: TMemo`) gets its library target -- refs.external_target = the one library class / interface / record of the name the unit can see (own uses first, then the unit used last; `TList<..>` only a generic declaration), refs.external_kind = 'type' (EXT-CATCH TYU-1); a SCOPEDENUMS value no longer hides the name (`TJSONMappers.TObj.TObject` in the project copy of System.JSON had kept every `TObject` without a target), a declaration in a project copy of a library unit hides it only inside that unit, and a type in the implementation section of a used library unit is no longer offered (TYU1B). The purity stage no longer takes a callee's effects from an address taken (`M := pB.Bump`) and scores a cast to a type (`TMyEnum(I)`, `PBytes(P)`) as nothing; the calls-stage log counts address edges on their own (`calls address: N edge(s)`, parenless `..., N address edge(s)`). Older indexes (schema 23-28) still open for reading.

## v1.65.0-alpha -- 2026-12-03

- INDEX (extraction, one re-parse): EXTRACTOR + RESOLVER 1.65.0-alpha. Library-bound call sites bind more often (X1-X5, refs.external_target); an anonymous method and a class member hide outer names correctly in const folding (X6, X7); nested {$I} includes compose and arg counts are per top-level item (X8, X9, X11); a bare or Self field access inside a method records its access mode (X18, refs.access_mode); a class body whose owner is out of order is still indexed (ClassBodyOrphanOwner); symbol_facts.dfm_event binds to the DFM root class or its ancestor, not to any same-named method of the unit (EXT-DFMEV); an attributed constructor keeps kind constructor and a parameterless overload gets its own impl line (EXT-CTOR); symbol docs and memos written insert-first (X13).
- INDEX (SUBFIX-165, resolver 1.65.1-alpha, resolve-only): a subscript whose index holds a parenthesised sub-expression (`A[(3 - 1)].F`, `IDs[High(IDs)].F`) keeps its element type, ref_subscript_types row and member binding again -- the X2/X3 cast fallback read the '(' inside [ ] as a call / cast head. 1.63 was right; an index resolved by 1.65.0-alpha re-derives on its next index run (no re-parse).
- INDEX: the extractor and resolver version guards hash code only -- a comment-only edit no longer needs a re-pin (X16); `reconcile-project` reads a .dpk (`--apply` writes nothing for it).
- LINT (RC-A..D, PLAN-RULES-166): new rules, ON: fillchar-args-swapped (+risky fix), memory-op-count-exceeds-buffer, loop-var-too-narrow (+risky widen-to-Integer fix), thread-configured-after-start, thread-start-in-constructor, assign-override-unsafe-cast, compare-result-equals-literal (+risky fix), waitfor-result-ignored, loop-index-exceeds-static-array, setfocus-in-formcreate (+risky fix to ActiveControl), shift-count-out-of-range, sizeof-managed-type; OFF: sql-add-without-clear, waitfor-synchronize-deadlock. ignored-must-use-result also covers TryStrToCurr / UInt / UInt64 / Bool / Time, TryEncodeDate / Time, qualified Locate / FindKey / FindField and TDictionary.TryGetValue. Measured at INT on ORM3 CLIENT, YADF and Loader copies: 0 findings each.
- LINT (D3a, D3b): dependency-injection rules, ON: di-captive-dependency (a singleton injected with a transient or per-thread dependency), di-resolve-in-hot-handler (hint; Resolve in OnCalcFields / OnGetText / OnDrawCell / OnTimer / Paint handlers), di-register-after-build, di-build-missing.
- LINT (R3a, R3b): field-repository rules, OFF, silent without a field repository: repo-derived-field-editable, repo-handler-orphan, repo-key-field-drift, repo-generator-drift, repo-enum-drift, repo-displayformat-drift, repo-visible-drift, repo-field-unused, repo-constraint-without-message.
- LINT (S2a, S2b): secret-literal-value (security, ON, .pas literals); catch-all-not-handled (OFF; fallback-value handlers exempt per owner ruling pending); division-by-zero-flow (OFF; a literal 0 assigned to a local reaching a divisor).
- LINT (ENUMRULES): enum-raw-literal, enum-explicit-values-no-rtti, const-group-enum (all OFF).
- LINT (LAZYQ): rule queries compile lazily (`lint --rule <id>` compiles one query, not all); an unknown predicate in a .scm rule is a RULE-LOAD-FAIL instead of silently matching everything (114 shipped rules audited, 0 typos); lint-all findings collect in a list (no quadratic append) -- byte-identical output.
- LINT (FP165): uses-movable-to-implementation no longer calls a member-only import movable; param-name-prefix skips parameters of a class method that implements an interface method (ORM3 SERVER 1739 -> 1413); sql-injection-concat keeps a digits-only local digits-only through Format; unsafe-shellexecute accepts CreateProcess(nil, '"' + Exe + '" ' + Args).
- LINT (FIX165): project-wide rules that gate on the run's wanted set no longer compute rules the run does not report; begin-end-pair-not-in-finally treats any non-crDefault Screen.Cursor as a section start; lint-all warns about a missing platform library under --quiet and --json too.
- REPO (ORM redo): gen-orm / gen-dataservice / update-orm honour enumeration columns (Low(T) default, stored False, DB-RAD 16 / 17 DefineProperties byte stream; SMALLINT enums saved with ToInteger); Template spec 1.3 items A5, A7 (TBytes length-prefixed -- WIRE FORMAT CHANGE: regenerate client and server together), A9-A11, A13-A16; update-orm inserts regions 16 / 17 into older units (or keeps the identifier stream and says 'skipped').
- REPO: `repo adopt-regions` wraps generator-identical members of existing ORM units in hashed DB-RAD A- regions (strict, legacy forms named, or --include-edited); `--json` plan document for gen-orm, update-orm, gen-dataservice, upgrade-orm-headers and adopt-regions.
- REPO: `repo alter-table --to-bytetag` plans CHAR(1) / SMALLINT enum columns -> D_BYTETAG as alter.sql / rollback.sql / report.txt; never runs DDL.
- REPO (internal): `repo regen-build` builds a NEW local Firebird database from a reviewed regen-plan (journal, --discard; ARRAY columns refused); `repo regen-verify` exits 2 with a reason for a missing database (was an uncaught exit 3).
- REPO: `repo write-grid` writes internal-calculated and aggregate fields as read-only columns and unbound graphic / text columns read-only.
- QUERY (ORMQ165): `query regions` lists indexed symbols per {$REGION} id; `query find-callers --receiver-type <mask>` (also MCP find_callers receiver_type) filters call sites by the receiver's static type.
- CHARTS: `ask container-map` (one chart of the Spring4D container: registrations, interfaces by state, resolve sites) and `ask field-journey --target TABLE.FIELD` (one database column end to end); IDE report questions 39 -> 41.
- LSP: `lsp --proxy --merge-diagnostics` lints on didOpen / didSave, so drag-lint findings show for files DelphiLSP never publishes for; `lsp --proxy` listens on the maintenance control channel (stop-now stands it down, client gets draglint/standDown); VS Code extension 1.6.16 honours ide-release and is packed as a .vsix by pack-lint-release.ps1.
- CLI: `document` clears its per-database fact cache, so a second --db in one process no longer reuses the first one's callers; enum-gen TryFromByte compiles without W1023 under dcc64.
- TESTS: DLTester1 gains the lint fixture area (470 cases), 75 call-resolve twins and the doccache area; old runners stay until a full battery is green.

## v1.64.0-alpha -- 2026-12-02

- LINT (D1, PLAN-RULES-165): form-no-ui-path (new project-wide rule, warning, ON, lint-all only): reports a form of a program that the forms-csv walker cannot reach from the main form, minus popupForms, metaclass registries / factories / Spring4D RegisterType / FindClass by name and forms the .dpr creates or shows. It opens the index read-only (a lint never writes the project index).
- LINT (D1): four project-wide Spring4D container rules, category dependency-injection (new), ON: di-resolve-unregistered (a reachable Resolve<I> of an interface no registration names; generic parameters are wildcards, TryResolve and dead resolve sites skipped), di-duplicate-registration (one finding per pair of reachable registering routines), di-registration-unreachable (a routine holding registrations that nothing reaches), di-impl-not-implementing (RegisterType<TFoo>.Implements<IBar>, TFoo does not implement IBar). No re-parse: built on di_bindings / di refs / call graph / heritage already in the index.
- LINT (D2): three more dependency-injection rules: di-resolve-in-loop and di-registration-error-swallowed (ON), di-service-locator (OFF). di-registration-error-swallowed reports one finding per swallowing helper instead of one per call site.
- LINT (S1): two security rules, ON: sql-injection-format (Format(..) with a %s in a value position of SQL text; no report for a %s in an identifier position: GEN_ID(%s,1), after FROM / INTO / UPDATE / JOIN / TABLE, select list, ORDER BY / GROUP BY) and weak-tls-version (SSL 2 / SSL 3 / TLS 1.0 / TLS 1.1 constants).
- LINT (R1, R2): eight field-repo rules, silent without a field repository: repo-size-drift (ON); repo-caption-drift, repo-grid-column-unknown-field, repo-persistent-field-unknown, repo-required-not-honoured, repo-update-table-drift, repo-lookup-keyfields-drift, repo-lookup-dataset-missing (OFF; MEASURE-164 has not shown their yield on real code yet).
- LINT: used-as-enum (OFF): a variable, field, property or dataset field the unit only compares with a closed set of 2-10 code literals is an enum candidate.
- REPO (E1): `repo enum-candidates` -- the columns, fields and properties that are really enums, scored from code, DFMs, the repository and the live database; read-only. `--repo` reads the boolean ISENUM column; a candidate with one distinct value is dropped.
- REPO (E4): `repo enum-gen` -- generates Delphi enums + record helpers (ToByte/FromByte, ToInteger/FromInteger, ToString/FromString, ToCaption, IsValid, TryFrom*) and DUnitX round-trip tests from the enum-candidates output. Ordinal = stored code ('A' = 65, -1 = 255), gaps become named fillers, out of range raises E<Unit>EnumRange (one exception class per generated unit), existing legacy enums are skipped, database values outside the set are reported.
- REPO (RG-PLAN, RG-VERIFY; internal): `repo regen-plan` / `repo regen-verify` -- a reviewable regeneration plan for a NEW Firebird database (DDL in gbak order, load map, report, plan hash; data-losing changes BLOCKED until selected by id) and a read-only verify (schema, procedural objects, rows, content digests, sequences, key indices; --for-swap checks the backup rule and prints the swap card). regen-build follows in 1.65.
- REPO (FR-TAILS): `repo gen-events` and `repo read-grid` take an FDGridProvider TFDGPGridTableView (provider-dialect handlers / DescribeKey table, stored as TcxGridDBTableView); `repo write-grid` writes a calculated field's new column read-only (Options.Editing = False; TDBGrid ReadOnly = True).
- REPO (FIX164): field repository: seed keeps quoted mixed-case table and column names (regen-plan no longer BLOCKS them); enum-gen: one range exception per generated unit (E<Unit>EnumRange); repo enum-candidates: --repo reads the boolean ISENUM column; single-value candidates are dropped.
- LINT (FIX164): missing-inherited-ctor no longer reports record or record-helper constructors; concat-in-loop gives the same answer with and without --db for array, set, TBytes and Variant targets.
- LINT (FIX164): form-no-ui-path no longer writes the project index: its forms-csv walker opens the DB read-only and skips Migrate.
- LINT (FIX164): sql-injection-format no longer reports a %s in an identifier position (GEN_ID(%s,1), after FROM/INTO/UPDATE/JOIN/TABLE, select list, ORDER BY / GROUP BY); di-registration-error-swallowed reports one finding per swallowing helper instead of one per call site.
- DEFAULTS (MEASURE-164, final): ON form-no-ui-path, repo-size-drift, di-resolve-unregistered, di-registration-unreachable, di-duplicate-registration, di-impl-not-implementing, di-resolve-in-loop, di-registration-error-swallowed, weak-tls-version, sql-injection-format. OFF repo-caption-drift, repo-grid-column-unknown-field, repo-persistent-field-unknown, repo-required-not-honoured, repo-update-table-drift, repo-lookup-keyfields-drift, repo-lookup-dataset-missing, di-service-locator, used-as-enum. The catalog is 507 rules in 20 categories.
- CLI: `usages` marks an access that both reads and writes: text `[readwrite]` / `[var]` (a var argument), JSON field `access`.
- CLI: `stop-now --all` is now refused with an error (exit 2); stop-now already asks every reachable engine, `--db` narrows it. The hidden alias `shutdown --all` is still accepted.
- CLI: `redundant-cast --fix` also fixes a cast on a single subscript `A[i]` (typed through ref_subscript_types); a pre-1.63 index still refuses it.
- LINT: rule-skipped-budget scales the per-rule budget with the unit size (one base per 256 KB, cap 8x), so a huge unit is not reported as skipped.
- MCP: the server registers 20 tools; `find_usages` is now documented (README, AI-USAGE, mcp-server help).
- FIX (HOTFIX-RANGE, 1.63 re-parse verdict valid): the resolve pass no longer raises ERangeError (and rolls back the whole calls pass) when a source line was shortened on disk while its index ran; a column outside the line is refused as LocateArgument already did. No rows change on a run that did not raise.
- TESTS: DLTester1.exe, a white-box Delphi test harness (tests\dltester); shared compiled rule queries (TQueryRuleLoader.ShareCompiled, warm lint ~0.15 s); 3 runners twinned. The encoding guard also finds a bare CR; new guards: generated output current (featuregen build --check), index-db diff coverage; battery: -OldExe resolves the newest frozen release, `-Include a b` no longer binds to -Exclude.
## v1.63.0-alpha -- 2026-12-02

Extractor and resolver fingerprints change (both 1.63.0-alpha): every index is re-parsed on first use after this release. Heavy CPU for a while on large projects.

Field repository schema 8: 1.63 creates NEW repositories at schema 8, and a schema-7 file becomes schema 8 through `repo migrate --apply` or a `repo restore` into a new file from a #DLREPO 7 / 8 backup. Opening a repository never migrates it (a schema 1-7 file stays as it is and 1.63 reads it). Once a file is at schema 8, the 1.61 / 1.62 engines and IDE plugins refuse it (`Unsupported repository schema: user_version is 8, expected 1..7`) and cannot restore a #DLREPO 8 backup: keep the `.before-migrate-*.txt` backup (or the old file) if an older engine must still read it.

- EXTRACTION (X1, EMIT): a kept symbol is updated in memory (no-op / positions-only / full UPDATE); re-indexing position-moving edits is several times faster (in-place symbols 0.76-1.16 s -> 0.08-0.16 s on 800 classes).
- EXTRACTION (X2, PP): an include that supplies a routine body or an expression no longer breaks the host parse (same-length placeholder, no line shift); X8: incremental index notices include / transitive-constant inputs.
- EXTRACTION (X6, FACTS): new facts for the lookup proof -- read / write mode of a library member access (X6-1), operand order of a string concat / Format (X6-2), folded string value assigned to a member such as `SQL.Text` (X6-3), argument count of a call with non-literal arguments (X6-5); X7-1: `usages` / `find-callers` bucket read-write and var-argument accesses as writes.
- RESOLVER (X3, X4, X5, X9, RES): WriteB-style calls with expression arguments bind (G-79 residual); cast refs bind library types; `A[i].X` binds through the element type (rename of `L[i].X` on an own generic default property); overload narrowing compares parameter types by symbol, not by text.
- GUARDS (EXT-PIN): the extractor-version guard also hashes the Storage emit SQL / column constants, the symbol-claim routines and Storage.Schema.pas.
- PERF (FOLD-STORE): Indexing one big unit is no longer quadratic: routine bodies find their declaration through a name index and the field-lineage pass stops copying every symbol per routine (1600 classes: parse 8.4 s -> 0.7 s, emit 17.0 s -> 4.4 s); an in-place re-index writes symbol_facts at fresh-index speed (INSERT OR IGNORE, REPLACE only for a re-put). Rows identical. DRAGLINT_PROFILE prints a facts-put line. (FOLD-STORE F2/F3/F4)
- RESOLVER (FOLD-RES): Resolver: members reached through a subscript on a library-typed value bind to the library (Q.Fields[0].AsString, Params[n], Rows[0]; SERVER +4326 bindings); new fact ref_subscript_types gives A[i] its element type, so redundant-cast / is-always-true see subscript operands; a library member typed by its own generic parameter no longer binds to an unrelated type named T.
- RESOLVER (FOLD-PROBE): a class-reference type (`class of X`) used as a type binds its type_use refs, so `ItemClasses[I].Create` over a classref array reaches the constructor.
- EXTRACTION (FOLD-VREC): symbol_extras.variant_path records the storage path of a variant-record field (branch ordinals and anonymous-record container names).
- EXTRACTION (FOLD-FLOW): field-source data_flows rows carry the read position (src_line / src_col, was 0); a qualified unit variable `U.G` or a Self / bare / inherited field passed to a var / out parameter gets a global / field argout row.
- REPO (LK-PROOF): `repo lookup-source` code proof reads the 1.63 index facts. A read of Filter/Filtered is no longer a doubt; SQL set in code is tested like DFM SQL; Open's argument count comes from the index (fixes a 1.62 false proof for `Open(` + line break); the .dpr CreateForm order breaks a tie between data modules; table loaders are auto-detected and provable from their TABLE= / WHERE= payload. New `--server-unit <file>` proves the ORM3 server's lookup route from region DL-LOOKUP-TABLES. An older index, and the no-index path, answer as 1.62.
- REPO (RG-MODEL): field repository schema 8 -- column facts, FIB_VERSION, enum ordinal / legacy code / caption, DL_TABLES_INFO / DL_INDICES / DL_INDEX_SEGMENTS / DL_ENUM_TYPES; `repo migrate` takes a schema-7 file to 8; #DLREPO 8. `repo refresh-schema` / `seed-fb` capture the schema-8 facts (column position, own default, COMPUTED BY, identity, precision, charset, collation, COMMENT ON, CHECK text, constraint index, sequence options, global temporary / external tables, indices) from a live database or `--ddl` and stamp DL_META schema_facts_version = 8; `repo check` gains 9 schema-8 rules.
- REPO (RG-FIB): `repo import-fb` fills FIB_VERSION (schema 8); new `repo gen-fib-consumer --table T --mode const|dfm`.
- REPO (RG-PROC): procedural-object regeneration engine (RegenProc: generate from the model; RegenProcFb: read back, rebuild on Firebird and compare); no verb yet, the `repo regen` verbs come with 1.64.
- REPO (FR3-WRITE): `repo write-grid` writes into an FDGridProvider TFDGPGridTableView: new columns are TFDGPGridColumn, the table comes from DescribeKey TABLE=, and the handler macros of unbound entries are expanded in the provider dialect (`TFDGPGridTableView(view).FieldValue(record, 'F')`, Null-safe `.AsX` map). Writes, unknown members and a unit without System.Variants are blocked. Covered by a compile + load + run test.
- REPO (FR-BUGS): `repo describe --json` emits LF in PROPERTIES; seed stores generator values above 2^31; `repo restore` of a #DLREPO 7 backup yields schema 8.
- REPO (REV-FR): `repo read-grid` stores an auto-created layout group (TdxLayoutAutoCreatedGroup) so `write-grid` writes it back as auto-created, not as a bordered group; `repo gen-events` remarks each field of an inherited-form view whose column only the ancestor declares; layout-view gen-events covered by a compile + load test.
- SDK (FR3-FDGP2): the Pascal reader DragLint.RepoDescribe accepts repository schema 8 (no newer-schema remark). FDGridProvider designer: re-apply repository attributes to existing columns with a tabbed diff (FDGP hg 3e0ca8ff0383).
- SDK (LK-IFACE): lookup layer SDK (sdk\pascal\lookup): interface, in-memory fake, conformance suite LC01-LC11.
- RULES (Q2RULES2, G-60): new OFF-by-default hint rules `replace-temp-with-query`, `primitive-obsession`, `derived-variable`. Rule count 485 -> 488.
- METRICS (Q2RULES2 G-53, METRICS-PERF): Halstead volume / difficulty / effort and a 0..100 maintainability index per routine (sum / max / mean / min above routine level), JSON `halstead_*` + `maintainability(_min)`, text column `mi` -- opt-in `metrics --halstead`; the default `metrics` run is not slower than 1.62 (tree walk by cursor).
- RULES (FP-TAIL163): hardcoded-string skips DUnit/DUnitX assertion text, programmer-error exception constructors and `CodeLocation:` diagnostics outside dialogs; method-pascalcase skips handlers bound by After* / Before* DFM events; global-formatsettings-modified also reports Inc / var-argument writes of FormatSettings members (lint-all, 1.63 index); find-callers tags [readwrite] / [var].
- RULES (LINT-BUGS): review-marker-unused reports a dead `// dl:ok` trailing a `///` line; value-param-assigned catches Inc / Dec / var-argument writes of a by-value record parameter's fields; missing-const-param covers read-only plain records.
- LINT (EXT-READERS): redundant-cast proves a cast to a library type whose operand is a library property or field (`TStrings(Memo.Lines)`, `TComponent(Owner)`) from the platform library index; such a site was silent before.
- REVFIX (REV-MISC): bare-except no longer counts a `raise` inside a string or comment; `cycles --fix` explains the F2039 self-lock; site `DRAGLINT_PROFILE` splits callers / impact.
- SITE (SITE-PERF): resolved callers are read once per symbol and impact walks over the cache (site build about 20 % faster on a 1168-page index).
- PLUGIN (SHUT2): closures the IDE plugin queued for the main thread are withdrawn before the plugin unloads (a pending one could run in the unloaded BPL: access violation in rtl370.bpl at IDE exit). The teardown log brackets seven more finalizations and its last line adds `queued pending=N`.
- PLUGIN (LK-MENU): the Field Repository field dialog shows the lookup tier and a Lookup source column (`repo lookup-source`); the General options page names `fieldrepo.lookup.tier`.
- TESTS (TESTINFRA4): re-parse acceptance table tool (tests\autotest\reparse_acceptance.ps1); 5 load-flaky runners run serial; run_mcp_config_verb no longer aborts on a locked ~\.claude.json.
- REVFIX (REV-163): `repo lookup-source` no longer PROVES a holder nothing opens -- not Active in the DFM and no opening mention in the indexed code -> RANKED, unchecked, reason `never opened` (was PROVED + a warning). Field lineage no longer adds a spurious `unknown field` reason for a code-declared field read (`Z := FAmt.AsFloat`). X6-3 SQL text folds constants per routine (two routines with their own `const cSQL` each get their own text; a shadowing local var is a doubt); an include ending in `,` right after `(` stays blank (no parse error in an enum / argument list).
- FIX (INT.6, f51be965c): `lint` / `lint-all` with a 1.63 engine on an index written by 1.62 or older no longer dies FATAL (EConvertError, exit 3) in redundant-cast and the other subscript-type checks: the new ref_subscript_types columns are read only when present (not NULL).
## v1.62.0-alpha -- 2026-12-01

Extractor and resolver fingerprints are unchanged: no re-parse after this release.

- REPO (FR3-CLI): `repo describe` -- per-field attributes of one repository table as JSON / text for the FDGridProvider; `--table`, `--form` / `--view` overlay, `--kinds`, a source per attribute; docs\wiki\repo-describe.md. FR3-SDK: the Pascal reader of the same contract (sdk\pascal\DragLint.RepoDescribe.pas) with a live parity runner.
- REPO (LOOKUP-RES): `repo lookup-source` verb (which holder / dataset feeds each lookup field of a form), settings key `fieldrepo.lookup`. LOOKUP-LAYER: `repo gen-lookup-layer --impl none|orm3` also writes the ORM3 units (refuses \COMMON\OBJECTS). LOOKUP-LOCAL: write-dfm lookup fallback tiers 1 / 2, generated TFDTable / TFDQuery (LookupLocal). LOOKUP-LINT: new OFF-by-default rule `lookup-source-filtered`.
- REPO (GRIDPROP): `repo write-grid --columns <names|*>` lists differing properties of chosen existing columns as unchecked changes, written only via `--select`; `--apply` alone still only adds; plan JSON gains selection / propertyChanges / dfmText; IDE diff dialog; a band-less banded column is placed instead of written invisible. ORM3-FILL: caption rule (repository caption wins unless it equals the field name), read-only snapshot import.
- RULES (Q2RULES): new OFF-by-default rules `data-clump`, `speculative-generality`; `lint-all` prints an estimated-repair-time line. G-65 retired.
- RULES (FP): missing-doc no longer repeats an undocumented property's Get/Set accessors; method-pascalcase skips lowercase `<component><Event>(Sender: TObject)` handlers bound in the DFM; with-hides-outer-symbol lists every further hidden name per with block as `(+N more: ...)`; side-effect-in-short-circuit no longer reports `X := X` and `Fetch(..)`; object-leak silent on RTL records (TRttiContext, TRectF, TPointF, TSizeF, TSize) and threads whose constructor chain sets FreeOnTerminate; overwrite-before-read no longer reports `X := nil` on an inferred-type inline var; OOA2 reads ANSI sources as cp1252 regardless of locale.
- CONFIG (FP-WITH2): unused-unit-in-uses: new config key `ide_required_units` (unit-name prefixes the IDE re-adds for a form with components; default cx, dx). large-magic-number skips a number in a statement call that also passes a string literal (table row helpers).
- LINT (INITLIB): heavy-initialization follows a library property's read / write accessor; a bare Reset bound to a non-System routine is no longer file I/O.
- LINT (CASTLIB): redundant-cast proves library enums, non-procedural aliases and unshadowed intrinsic scalars by name.
- PERF (PERF3): library units are not linted nor sent to the LSP; `lint <file>` is PTW + fan-in scoped (ORM3 live lint about 27 % faster); doc-drift reads once (198 s -> 9 s).
- TESTS (TESTINFRA3): EngineCompanions `-RequireConfig`; battery log-count guard; companion guard hardened (it could not fail before). PYCONV: runners converted from python to PowerShell with unchanged counts.
- SAFETY (OWED-FIX): `find-unit --apply` and `safe-delete --apply` are gated by default (build with `--project <X.dproj>`, `--rsvars`, `--build-timeout`; rolled back on a failed build; `--no-compile-gate` writes unbuilt); `unwith`, `find-unit` and `safe-delete` stand down on `shutdown --db`; `unwith` refuses a `with` in a generated region and passes `--rsvars` to the gate.
- CHARTS (G77S5): dot.exe uses a persistent font cache; `ask` / site several times faster, SVG unchanged; `PANGOCAIRO_BACKEND=win32` disables it.
- PLUGIN (SHUTDOWN-AV): fixed an IDE shutdown access violation in rtl370.bpl. The ghost-text listener was inheritable, so a running engine child kept `accept()` blocked; the plugin abandoned the thread and the BPL unloaded under it. The listener is now private, the accept loop polls, and every bounded plugin join pins the BPL if it times out.
- REPO (ORMGEN5): `gen-orm` / `gen-dataservice` refuse a table with an untyped column; client DI lists only referenced units. Units carrying a generator `DB-RAD` region marker are exempt from the six size rules (cyclomatic-complexity, cognitive-complexity, god-class, duplicate-code, unit-too-large, method-too-long); other rules still apply.
- RULES (FP-WITH2): `with-hides-outer-symbol` lists every further hidden name per with block as `(+N more: ...)`; `magic-literal` ignores wide hex, long-precision float coefficients, numbers in string-bearing calls and layout-property assignments; `hardcoded-string` skips SQL fragments, ReadBoolean/WriteBoolean keys and Dbg* calls.
- RULES (LOOKUP-LINT): new OFF-by-default rule `lookup-source-filtered` -- a lookup field whose dataset holder is also filtered or ranked among the `repo lookup-source` candidates; accepted by a `dl:ok` marker (hash included). Rule count 484 -> 485.
- REVFIX (REV-162 review fixes, plugin/lint): GhostText `Stop` no longer leaves the accept thread using freed objects (server + lock are leaked on purpose when it is abandoned; ThreadJoin docs say the pin covers code, not objects); `ide_required_units` is per config (TLintConfig.EffectiveIdeRequiredUnits), no global, no unlocked write; `large-magic-number` row exemption only for field-definition rows; DFM-bound handler lookup is one file-id query (400 units 33.7 s -> 5.4 s); `side-effect-in-short-circuit` treats a Boolean callee with unknown effects as no fetch; generated-code size/complexity findings dropped only inside DB-RAD regions.
- REVFIX (REV-162 review fixes, lookup/GRIDPROP): generated ORM3 server cache always bumps the table version (apply the 2-line change in uDLLookupCache_SERVER); lookup scan cache notices ancestor-form edits; one shared lookup-row predicate; gen-lookup-layer refuses non-plain table/key names and COMMON\OBJECTS under any spelling; Write-to-Grid keeps bytes > 127 in TDBGrid Columns; picker OK with nothing ticked = 1.61 insert-missing-columns write; lookup-source-filtered skips an unopenable DFM.

## v1.61.0-alpha -- 2026-11-30

Extractor and resolver fingerprints change: every DB re-parses once (fresh) after this release.

- RESOLVER (G79): same-arity overloads are decided by the exact declared type of a plain-identifier argument, built-in types included (string, Integer, Int64, ...); ORM3 TABZMemoryStream.WriteB / Read, about 3.8k sites per DB, go from ambiguous to certain (ORM3 copy: ambiguous 3,957 -> 129; re-measured on the fresh 1.61 re-parse, real DBs: CLIENT ambiguous 3,957 -> 129, certain 25,706 -> 29,534; SERVER ambiguous 3,962 -> 134, certain 28,511 -> 32,339). A for-in over a class field of an anonymous array type binds its implied GetEnumerator / MoveNext / Current to the for-in intrinsics.
- RESOLVER (EXTFIX, EXT-PIN): a for-in over an iterable named Current / MoveNext / GetEnumerator no longer reads the implied enumerator refs as explicit calls; call resolve, purity, `rename` and the rename proof all use the receiver-aware check, and renaming a field literally named like the enumerator member is no longer refused `[conflicting-binding]` at the loop.
- PERF (EMIT): re-parse in place no longer rewrites unchanged rows: Access2010.pas 364 s -> 45 s (fresh 42 s).
- PERF (PERF2): `heavy-initialization` reads each library name and each library file's unit name once: rule 555 s -> 22.8 s, `lint-all` on drag-lint's own index 561 -> 56 s for that rule, findings byte-identical.
- FIELD REPOSITORY slice 2 (FRAME2, FR2-VIEWS, FR2-FIELDS): repository schema 7 (`repo migrate --apply`): grid containers (bands / layout groups, DL_GRID_CONTAINERS), column placement (CONTAINER_NAME / ROW_INDEX / COL_INDEX / LAYOUT), LOOKUP_DATASET, LOOKUP_CACHE, FIELD_PROPS. `repo read-grid` reads TcxGridDBBandedTableView and TcxGridDBLayoutView; `repo write-grid` writes them: banded columns get Position.BandIndex / ColIndex / RowIndex and missing Bands items, layout items get their TcxGridLayoutItem in the group, missing groups are created (add only). A schema-6 repository is refused for these views; run `repo migrate --apply`. `--json` adds column container / rowIndex / colIndex / layout and a containers array (read-grid and write-grid).
- FIELD REPOSITORY (FR2-FIELDS): `repo read-dfm` / `write-dfm`: lookup, calc, internal-calc and aggregate fields keep their LookupDataSet, LookupCache and every other stated property (schema 7); write-dfm wires a new lookup to the stored dataset when two datasets read its table.
- NEW `repo gen-calc` (FR2-CALC): writes a dataset's stored calc bodies into one volatile `OnCalcFields` region in dependency order, with macros expanded. It refuses calc cycles, converts hashed regions, and takes `--select` of plan ids. `gen-handlers` skips such handlers; `repo read-dfm` blanks the volatile region like a hashed one.
- NEW `repo gen-events` (FR2-EVENTS, R5): stored column event code (OnGetDisplayText, OnCustomDrawCell; OnGetDataText, OnGetProperties, OnGetCellHint from the CLIENT survey) becomes a new hashed DLFR handler in the form unit and the event is assigned in the DFM; table, banded and layout views; add only.
- NEW `repo fib-readers` (FIBINV): FIB$ reader inventory -- every routine naming a FIB$ table / generator, classed write / read / pipe / name / message (`--all`: comment mentions); `--db` | `--project`, `--json`, `--output`; read-only.
- IDE (FR2-MENU, TTOTA): Field Repository > Generate Calculated-Field Handlers... and Generate Grid Column Events...; Write Field Info into Dataset now changes the open form in the designer (not saved; File > Revert undoes it), with the old disk path as fallback.
- `gen-orm` (ORMGEN4): refuses a table whose existing unit declares, outside the DB-RAD regions, a type the generated code names; names the file, the type and `update-orm`. SchemaSeed keeps a DEFAULTVAL domain comment.
- `site` (SITE2, G-77 S4): every routine / property lists its resolved callers (= `find-callers --resolved`) and impact (= `impact`, depth 3), its .dfm event and the tables it reads / writes; a form lists its .dfm wiring; class / interface pages get a collaboration (has-a) chart; a re-run into the same folder is incremental (changed files only, unchanged charts reused, gone pages removed; new flag `--full`). Outside-project chart nodes are grey; an ancestor of unknown kind gets no '?' in its tooltip.
- `sbom --vex` (SBOMVEX): VEX statements beside the SBOM.
- Chart panel (CHART2): docking, undocking or moving the drag-lint Chart window no longer leaves a dead viewer; it restarts on the active tab. `drag-lint-view.exe` now accepts commands only from the IDE that started it.
- `lint --fix --apply` through the compile gate (GATE) now listens on the control channel: `drag-lint shutdown --db <db>` stops its build, rolls the fixes back, exit 1 (as extract-method).
- `noreturn-contract` (NORETURN): warns when a routine declared noreturn falls off its end or leaves by Exit.
- Lint false positives (FP-WITH, FP-SCOPE, FP-ORM3B): `with-hides-outer-symbol` reports once per with block; `doc-placeholder` once per generated unit (with the count). `param-name-prefix` accepts a digit after the prefix; `unused-unit-in-uses` skips cx / dx units of a form with DevExpress components; `unused-global` skips Type Library import units; `large-magic-number` skips layout-call arguments and indexed table cells; `magic-literal` skips $0 / $1 / 0.0 / 1.0 / 00 and field defaults in Initialize. `bare-except` is silent when a handler re-raises on a condition; `try-except-swallowed` accepts a handler that passes its exception variable to a callee; `trivial-accessor` skips accessors that implement an interface method; the OOA2 rules read ANSI (cp1252) sources instead of skipping them with EEncodingError.
- doc-drift split (DOCDRIFT): stale engine-written facts blocks and marked summaries now report as `doc-engine-refresh` (info, ON, fixable); `lint --rule doc-drift --fix` no longer refreshes them, use `--rule doc-engine-refresh`. `lint-all --rule doc-drift` about 1.5x faster on drag-lint's own index (1806 -> 1172 s, upper bound under load).
- Migration (DOCDRIFT): doc-drift split: facts-block-stale / harvest-drift are now doc-engine-refresh -- add it to configs that disable doc-drift, and re-mark `dl:ok doc-drift` markers that covered them.
- Fixed (LINTSCOPE): a copy of a project index lints like the original -- config and ownRoots / excludeRoots come from the project it was indexed from (ORM3 copy no longer lints 4 FDGridProvider files).
- Fixed (LINTSCOPE): `lint <file> --db` finds its config like `lint-all` (file walk, then the DB folder, then the indexed project), so per-file results match lint-all (uPLANLIST.PAS param-name-prefix 20 -> 0).
- Fixed (LINTSCOPE): `lint <file> --enable <rule>` opts in an OFF opt-in-gated project rule (e.g. `is-never-true`) and judges its `dl:ok` markers, as `--rule` and `lint-all` do.
- Fixed (NITS, TESTINFRA2): library names in `duplicate-global-decl`, legacy marker span, doubled-quote connection strings; reparse-guard append race; `-Exe` on three rename / purity runners.

## v1.60.0-alpha -- 2026-11-30

- SITE (G-77 S3): new verb `site` -- a static offline API reference site from a project index: hub with unit / class tree and search, a page per unit and class / interface with DocInsight text, members and one chart in the shared viewer; byte-identical output for the same index; `--max-pages` caps large projects. Needs Graphviz `dot.exe`.
- CHARTS (G-77 S2, CHARTFRAME / VIEWHOST): IDE `drag-lint > Reports` charts open in the dockable **drag-lint Chart** window (`drag-lint-view.exe`, WebView2): a tab per chart, click a row to open its line, recentre on a node, back / forward; falls back to the browser without the viewer or the WebView2 Runtime. New host `drag-lint-view.exe` (+ `WebView2Loader.dll`, env `DRAGLINT_VIEW_NO_RUNTIME`) is built by `build_view_host.bat`, staged beside the engine and shipped by the installer / release pack.
- FIELD REPOSITORY (FRAME, FR-READ, FR-WRITE, FR-MENU): repository schema 6 (`repo migrate --apply`): grid column caption / width / event names / view class and unbound column entries. `repo read-grid` reads TcxGridDBTableView / TDBGrid columns and unbound entries into the repository; `repo write-grid` adds missing grid columns (data / calc / lookup fields, unbound graphic / text entries) to a TcxGridDBTableView or TDBGrid (add only, dry run, backups). IDE: field-repository menu rows 07-10 renamed, rows 11-13 read / write grids. `repo read-dfm` no longer plans deletes of TDBGrid rows read-grid stored and leaves read-grid's TABLE_NAME / FIELD_NAME of unbound columns alone (read-dfm / read-grid stability, runner `run_v160_FRMENU_stability`).
- Fixed (RACE): `repo read-dfm` no longer fails with "The specified path was not found" when a project-tree folder is deleted while it looks for ancestor / module DFMs (load-dependent); it never climbs into the system temp folder or a drive root to find a project folder, and a junction loop no longer duplicates module DFMs. `ide-release`: an owner shortening its own hold while a reader blocks the hold file no longer leaves a phantom unowned hold; `--status` lists `unowned` only for a bare deadline later than every owned one.
- PERF: `enum-ordinal-persisted` reads full refs only of files with a persistence-sink ref (SQL pre-filter); about 2x faster (18.0 -> 9.7 s on drag-lint's own index), findings unchanged; `DRAGLINT_PROFILE` prints its scan count. Measured: a full `lint-all` on drag-lint's own index takes about 52 minutes and `--json` writes its one document at the end (0 bytes meanwhile is normal).
- FP (ORM3): `sql-injection-concat` no longer treats F inside `ExecSQL('..' + F)` as rewritten by the call; `used-before-assignment` accepts a static array filled over a same-range static array; `duplicate-global-decl` no longer calls `^T` identical when T names declarations it did not compare; `hardcoded-connection-string` ignores keywords with no value in the literal (log text, `%s` placeholders).
- FP (NOISE): `compiler-magic-comments`: prose mentions of TODO / FIXME / HACK / XXX / BUG no longer fire (the marker must open the comment or a block-comment line, or be a work item). `review-marker-stale`: a 1.51.0-format routine-metric marker whose routine now measures lower than recorded is accepted with the remeasured hint. `param-name-prefix` skips override, external imports, IDE event handlers and qualified implementation headers.
- ORMGEN (ORMGEN3): `repo gen-dataservice` keeps existing base units (target folder, `--code-dir`, index); compiler intrinsics never resolve to library enum values; Firebird defaults (`NOW`, domain comments, quoted numbers, `x'00'`) generate compilable code.
- TOOLS: `reparse-libraries.ps1` uses the 1.54 bulk-fill rate (20000 rows/s) for the search-stage ETA, so early ETAs are no longer about 4 h too high (the in-place slowdown is in the parse-phase emit; fresh re-parse is the recipe).
- TESTS (TESTINFRA): `run_docs_sync_guard` check 9b (every flag of a repo verb is on its `--help` block, with a built-in positive control), retry loops in the cyclefix scratch cleanups and the missing-uses code-action guard, `run_v156_UIM` finds the engine like the other runners.
- VS CODE: extension 1.6.15 -- a failed automatic engine-copy swap is retried on the next tick.
- Resolver baseline hash-only re-pin (REV-159 N1 was already in the deployed 1.59 build); no extractor or resolver version change, NO re-parse in 1.60.
## v1.59.0-alpha -- 2026-11-29

- TESTS (BATT): `run_exe_freshness` run from a git worktree maps a rooted literal naming the MAIN checkout onto the worktree's own copy (it used to fail on the main tree's deploy state); a worktree's staged `third_party\dll-win64` exe is replaced whenever its bytes differ from the tree's build (the mtime rule kept a newer main-tree copy); `run_lsp_full_rules_guard` / `run_lsp_library_margin_guard` count only their OWN `FullRulesChildStub` as an orphan (by image path: a sibling runner's live stub made the -Jobs 4 flake); `run_stage_progress_guard` P5 holds the search stage open with `DRAGLINT_TEST_SEARCH_HOLD_MS` over a bulk-size fixture (a ~20 ms stage vs a ~16 ms beat was a scheduling race).
- Fixed: a baseline fingerprint now uses one canonical path (expanded, lowercase), so a baseline written by `lint <relative>` is honoured by `lint-all`, `lint <full path>` and the IDE, and the other way round; baselines written before 1.59 (absolute paths) keep matching. New public `TBaseline.FingerprintOf`.
- Fixed: `lint-all --changed-since <rev>` now also narrows the `review-marker-*` findings to the changed lines.
- IDE (NITS): the Structure panel "new only" filter fingerprints the EDITOR BUFFER line text (`FilterNewFindingsBuffer`), not the saved file, so an edited unsaved line reads as new at once; test-dpr magic literals REV-158 named carry `dl:ok` reviews.
- LINT (ASKFP): `unit-missing-from-uses` no longer reports a member call whose receiver is longer than the 512 chars the parser records (the 13th link of a long `.Replace(..)` chain in `DRagLint.Charts.Ask.pas` read as "'Replace' is declared in unit IBX.IBServices"): the checker also judges "after a dot" from the source text, across line breaks, a `..` range excepted. Lint-only; no extractor change, no re-parse. Guard `run_unit_missing_long_receiver.ps1`.
- LINT (RECV): two more readers took an empty receiver_text for "no receiver" when the parser had dropped a > 512-char receiver of a member call continued on the next line (T-11): `ambiguous-unit-reference` no longer reports `<long chain>.Twin(..)` as the uses-order case, and `heavy-initialization` judges `<long chain>.Reset` / `.ExecSQL` as members (no file-system false positive, the database finding is kept); a call with a member-access row at the same position is qualified. Guards `run_ambiguous_unit_long_receiver` 3/0, `run_heavy_init_long_receiver` 5/0. Lint-only, no extractor bump; the resolver binding such a call to a same-named global (index-time) is reported to the controller, not changed.

- INDEX (RESOLVE): a member call whose receiver chain starts on an earlier line and is longer than the 512 chars the parser records (`S` / `.Replace(..)` x12 / `.MCall(..)`) no longer binds as a BARE call to an unrelated same-named routine; it is declined. The purity stage no longer moves a library member's Self effect onto the caller through such a call. **Extractor 1.57.0 -> 1.59.0 and resolver 1.56.0 -> 1.59.0: every index re-parses once.** Guards `tests\callresolve\run_chain_continued_bind.ps1`, `tests\autotest\run_v159_RESOLVE_purity_chain.ps1`.
- ENGINE (USESFIX): `uses-fix` verifies a move when `--project` is a relative path (run from the project folder). The verify compile ran dcc after changing to its own config folder, so a relative project lost the project folder from the search path and every move was declined with `F2613 Unit '<sibling>' not found`. `CompileUnitInContext` now makes the unit, project and shadow paths absolute first (also fixes `check-unit` with a relative `--project`). Test `run_v159_USESFIX.ps1`.
- ENGINE (HOLD): per-owner engine holds (REV-158 nits 2-4). `ide-release --owner NAME` writes that owner's hold (`%LOCALAPPDATA%\drag-lint\engine-hold.d\<NAME>`) and `--resume --owner NAME` ends only it, so a build and a re-parse no longer release each other's hold; a bare `--resume` ends only the unowned hold, `--resume --all` ends every hold, `--status --json` lists them under `holds`. Backward compatible: the bare `engine-hold` file still carries the longest live deadline, so a 1.58 plugin / VS Code extension sees every hold, and a hold a 1.58 engine wrote is adopted as `unowned` instead of being dropped. `build\stage-engine.ps1` holds as `stage-engine-<pid>` and resumes only that hold, and only when it wrote one (a non-PE or pre-1.59 fresh exe: nothing resumed); `tools\reparse-fresh-move.ps1` holds as `reparse-fresh-<pid>`. Behaviour test `tests\autotest\run_v159_HOLD_owners.ps1` drives the real recovery path (positive control: the stager with its resume call deleted leaves a hold).
- VS CODE (RC2): opt-in `dragLint.engineStaleAction` = `auto` swaps the engine copy by itself when a newer build is deployed, only with no dirty Pascal editor, the window idle `dragLint.engineUpdateIdleMinutes` (default 5) and no engine hold; default `notify` is the 1.58 behaviour (relaxes DEC-14 on opt-in only). Extension 1.6.14.
- CHARTS (G-77 S2 layout, owner Q158-G77-2): chart pages open in **Fit width** with a 9 pt label floor -- a tall chart grows downward and the mouse wheel scrolls it; Ctrl+wheel zooms; **Fit whole** toggles the overview; sideways scroll only when a chart is wider than the view at the floor. `DotLayout` re-lays a layout wider than 1600 SVG units when a rank-direction flip or a fan-out stagger (`StaggeredFanOuts`, Graphviz unflatten's rule in our own DOT text) makes it at least 10% narrower; charts it cannot narrow keep their bytes (ORM3 and drag-lint architecture charts unchanged; +1.3-1.6 s for the extra measuring run on such a chart).
- ORMGEN (ORMGEN2, owner Q158-ORM-2/3/4): generated ORM code lint-clean on the acceptance set (fixture 11 -> 0). S4: fresh `_SERVER` / `_CLIENT` units are thin overrides of two generic base classes the generator also writes (`uMicServerDataService` / `uMicClientDataService`, ORM3 keeps them in COMMON; new thin regions 8K / 9K); `repo gen-dataservice` plans both. S5: `money-as-float` stays silent on declarations inside a generated `DB-RAD` region (column mirrors; NUMERIC/DECIMAL statistics, never mapped to Currency). S6: every generated uses clause lists exactly the units the unit names a symbol of -- `repo gen-orm` / `gen-dataservice` / `update-orm` take `--db` / `--library-db` and ask the index where a symbol is declared; with the index `update-orm` also drops unused TableTools boilerplate units from existing units (`uses -X` / `uses +X` in the dry run). A wide `Tmc<T>` data class gets a hashed `dl:ok high-response` marker (its accessors grow with the table).
- REVFIX (REV-159 review fixes): INDEX N1 -- a bare call under a line like `Foo; { don't } // done.` binds again (an apostrophe in a brace comment no longer hides the `//`; folded into the 1.59 extractor bump, no second re-parse). LINT S4 -- `unit-missing-from-uses` reports a bare call under a `// sentence.` comment again. LINT S6 -- `money-as-float` skips `DLFR` regions as it skips `DB-RAD` ones. Baseline S5 -- a 1.58 baseline written with a RELATIVE path (`lint src\X.pas --write-baseline`) still matches (the pre-1.59 fingerprint is accepted too). ENGINE S3 -- `ide-release` retries a hold write the IDE plugin's reader blocks, and a failed `--resume --owner X` leaves X's own hold, never a stale `unowned` one. ORMGEN S1/S2 -- `update-orm --db` removes a TableTools unit only with positive evidence (every name resolves; a case label, a unit-qualified name or an unknown / ambiguous name keeps it, reported as `uses ?-X (kept: ...)`), and a uses clause holding `{$IFDEF}` or a comment is never rewritten (`uses ?-X` / `?+X`). DOCS D1 -- `--db` / `--library-db` of `repo gen-orm` / `update-orm` / `gen-dataservice` in `--help`, README, AI-USAGE and the registry.

## v1.58.0-alpha -- 2026-11-29

- ENGINE (LENG): engine copies are whole-folder copies with a companion-DLL check (`Assert-EngineCompanions`), no Windows error popups in the test helpers, the battery stages the exe built in the worktree, and `stage-engine` refreshes `drag-lint-config.exe` from its build folder. New guard `run_engine_companion_dlls_guard.ps1`.
- IDE (NITS, REV-157 nits 2-6, 8): `dl:ok` / census marker fixes in SearchForm, ProcRun and DfmWritePlan; LiveMetrics `WaitForSingleObject` result checked and `JsonDocStart` used; Core.Model 1.57 history entry.
- IDE (SMALL): `SymbolSearch` rows parsed by the new unit `DragLint.Plugin.SymbolRow` (a `place=` line no longer breaks a row); the NewFindings baseline text is cached by file mtime.
- INSTALL (SMALL): `install-vsix-all-profiles.ps1` fails loudly when `code` is missing (guard `run_install_vsix_missing_code_guard.ps1`).
- DOCS (SMALL): feature registry entry for the field-repository GridCopy.
- LSP (RC-1): `lsp --proxy` clears a stuck dirty mark on `didChangeWatchedFiles` and re-lints a shown URI, so a VS Code reload no longer leaves stale diagnostics.
- VS CODE (RC-2, RC-4): the stale-engine notice is on by default (15 min) and compares the RUNNING copy's build; the extension obeys the engine hold (`lib/enginehold.js`). Extension 1.6.13.
- IDE (RC-3): `CliAsync` withdraws queued deliveries when a stop passes its budget; late workers queue nothing.
- TOOLS (RC-4): `reparse-libraries -Fresh` moves the library aside under the engine hold (`tools\reparse-fresh-move.ps1`), retrying about 90 s.
- LINT (RC-5): `lint` on a worktree DB copy mirrors the sibling DBs under the worktree root (shared-unit scope); no extractor change.
- TOOLS (INT): `build\stage-engine.ps1` resumes the engine hold it wrote once a recovery stage succeeded (`ide-release --resume`).
- ORMGEN (ORMGEN S1-S3, S7): generated ORM code uses `pName` parameters, `_SERVER` query fields, if-expression / try-finally template bodies; fixture findings 66 -> 11; the battery asserts every rule is 0 (open slices excepted) and takes `-LibraryDb`.
- CHARTS (G77 S1): the chart viewer is one versioned source (`DRagLint.Charts.Viewer.pas`): full-height fit-to-window layout with re-fit on resize, host-owned tabs, recentre / back / forward bridge, `nodes[]` with real qnames in `meta.json`; `DotLayout` keeps wide layouts within 2:1.
## v1.57.0-alpha -- 2026-11-29

- INDEX (NITS-X): `call_literal_args` gains `lit_kind` `'ident'` for an identifier argument the file does not declare, and a literal's value is decoded part by part. This is the 1.57 extractor bump (`DRAGLINT_EXTRACTOR_VERSION` 1.56.0 -> 1.57.0): every index re-parses once.
- IDE (PLUG, G-55): the Structure form gains a "new only" filter.
- IDE (PLUG, G-54): the Structure form shows live routine metrics.
- IDE (W1-5): `SearchForm.ShowResult` and `DLParseQnameFile` read the first line that starts with `[` or `{` (new `ProcRun.JsonDocStart`) instead of assuming byte 1, so the 1.56 place notes no longer make `query --json` read as `drag-lint error (exit 0)`.
- IDE (W1-1): the Structure outline fetch is an owned thread queued on itself and stopped in finalization (no `Queue(nil)` into an unloaded package).
- CLI (W1-4): `--quiet` suppresses the TS-N place notes of `query --name/--text/--qname` and `find-unit`.
- LINT (REV-F N3): `dfm-control-overlap` backdrop list names ScrollBox, not the substring 'Box', so a control inside a TListBox / TComboBox / TCheckBox is reported.
- LINT (REV-F N4): `lock-order-inversion` documents the known false negative of F8.
- INTERNAL (NITS-P, REV-F N6/N7, W1-2/W1-3): by-routine readers use an indexed `col = :param` term; one public `REPO_SCHEMA_VERSION_DERIVED` replaces four local copies of schema 5; documentation and `dl:ok` reviews for Baseline.Filter and DataFlowExc (no code change).
## v1.56.0-alpha -- 2026-11-27

- LINT (LINTFIX-B): lint cleanups in code outside query / charts / report / cli (fixes, reviewed dl:ok markers re-stamped, stale markers removed); no behaviour change.
- LINT (G32, G-32): new rule `math-single-overload` (warning, OFF): `Max` / `Min` / `Power` on Single arguments or float literals whose result goes to a Double, Extended or Real. Wiki: v156-math-dfm-rules.
- LINT (DFM-R, G-35 / G-36): new rules `dfm-god-handler` (hint, OFF, threshold 5) and `dfm-control-overlap` (info, OFF), form-file checks. Wiki: v156-math-dfm-rules.
- LINT (LEAKFP): `TFormatSettings.Create` (an RTL record) is no longer reported as a leaked object by the object-leak checks.
- LINT (LINTFIX-A): lint cleanups in query / charts / report code; Hbv presets of happens-before moved to `DRagLint.Query.HappensBefore.Judge.pas`; no behaviour change.
- LINT (FP-1, false-positive triage on three real projects): `field-could-be-local` is silent for a write-only field, a field whose first write is conditional, an accumulator (`F := F + [X]`) and a field with a same-name reference the index could not bind (one project: 137 findings -> 0, 1 of them had been true; recall on loop / try-nested temporaries is lower); `ambiguous-unit-reference` is silent for identical constants, a redirect `X = Unit.X` and the same `external` export declared twice. `class-passed-as-interface` is unchanged: it still reports a fresh instance passed to a `const` interface parameter.
- LINT (MEM-A, G-01): new rule `container-items-leak` (resource-lifetime, warning, ON): new objects added to a local container that does not own them and are never freed. Wiki: v156-mem-rules.
- LINT (MEM-B, G-63 host): new rule `class-passed-as-interface` (resource-lifetime, warning, OFF); `fresh-instance-as-argument` moved from a `.scm` rule to a built-in rule that needs an index (info, OFF; default state unchanged), its old `.scm` / `.json` fixtures are removed; `indexof-result-unchecked` also checks a stored `IndexOf` result (ON, no index needed).
- LINT (THR-R, G-05): new rule `lock-order-inversion` (bug-patterns, warning, ON, `lint-all` only): two places take the same two locks in opposite order, directly or through a called routine (4 calls deep), so two threads can deadlock. Silent for locks that are not exact (locals, parameters, other objects), try-enters, a re-entered lock, readers on both sides, and two orders under a common gate lock. Wiki: v156-lock-order-rule.
- LINT (FA-1): new rule `noreturn-contract` (bug-patterns, ON): warns about code after a call to a routine that never returns, and hints at a never-returning routine that is not marked (only when the indexed RTL declares `Abort` noreturn; no auto-fix). The compiler already reports the other shapes (W1080, E2037, E2211), so the rule does not mirror them. The flow graph used by the flow rules now ends a block at a confirmed noreturn call, as at `raise`. Wiki: v156-noreturn-contract.
- LINT (OOA-1, G-06 / G-15): new rules `ambiguous-unit-reference` (bug-patterns, warning, ON, `lint-all` only: a bare name that two directly used project units both declare, reported once per unit and name at its first bare reference) and `assignment-narrows` (bug-patterns, warning, ON, per file: an integer assigned to a narrower integer type; floats are not checked). Wiki: v156-oo-a-rules.
- LINT (OOA-2): new rules `abstract-method-not-overridden` (a leaf class that leaves an inherited abstract method open; silent for abstract classes, intermediates, RTL ancestors, overloads) and `handler-type-never-raised` (an exception handler for a project type that nothing raises or builds), both ON. Wiki: v156-oo-a-rules.
- LINT (OOB-1, G-23 / G-25): new rules `field-could-be-local` (hint, OFF, per file: a private or strict private field whose references all sit in one routine and are written first) and `repeated-string-literal` (hint, OFF, `lint-all`: a literal of 9 or more characters at 5 or more sites, reported once at the first site; files with "test" in the name are ignored). Wiki: v156-oob-rules.
- LINT (OOB-2, G-26 / G-30): new rules `dunitx-attribute-hygiene` (reads the index) and `variant-in-loop` (parse tree only). Wiki: v156-oob-rules.
- LINT (TAINT-1 / TAINT-2): three new taint rules `taint-deserialization` (error), `taint-html-output` (error) and `taint-log` (warning, OFF; on with `--enable`); `rules\taint-sinks.json` now has 35 rows; XPath (CWE-643) and LDAP (CWE-90) sinks are rows of the existing `taint-command-injection` (no new id), and a finding prints the sink row's own CWE. Wiki: taint-analysis.
- LINT (FA-2): taint: a tainted value raised in an exception (`raise E.Create(tainted)`) and written to a sink by the handler that catches it (`on E: T do Q.SQL.Text := E.Message`) is now reported at that sink, under the existing taint rule ids. The flow graph now analyses the `else` part of an except block (it had no block, so its statements produced no data-flow rows and no flow findings).
- LINT (G62R, G-62): `ui-call-in-console-or-service` follows resolved, certain call edges (up to 8 hops) back from a routine with UI affinity or a dialog call to a console `.dpr` main-block call site or a method of a `TService` descendant; the message carries the chain `A -> B -> C`. Findings the old text pass reports are unchanged. Index only (a file lint still runs the text pass).
- LINT (RF-1): `duplicate-global-declaration` compares the types a declaration refers to one level deep instead of skipping it as "NOT compared": a different referenced type is not a duplicate. An undeclared named type is still not compared.
- LINT (RF-2): the `try-except-swallowed` message gets a hint when the file is a service or console program (mentions `SvcMgr`, `TService` or `{$APPTYPE CONSOLE}`); detection is unchanged.
- LINT (VCS-1, G-50): `lint-all --changed-since <rev>` keeps only the findings on lines changed since a git or hg revision (changed-lines API `DRagLint.Query.Vcs`). Refuses with exit 2: unknown revision, no working copy, both `.git` and `.hg` in one folder, several changesets, tool not on PATH.
- CLI (SBOM-1, G-49): new verb `sbom`: CycloneDX 1.6 JSON software bill of materials from the project index and the library index, with an editable library catalogue `rules\sbom-libraries.json` (must ship beside the exe) and the SHA-512 of `--exe`. SBOM-2: `--map <file.map>` marks which units the linker linked (`drag-lint:linked`, `notLinkedUnit`); `--bsi [--creator <name>] [--creator-email <addr>]` writes the BSI TR-03183-2 fields and names what it cannot fill per component (`drag-lint:bsi:unfilled`, never invented). No VEX (flag not accepted).
- CLI (MET-1): new verb `metrics --db <db> [--level] [--in] [--top] [--save] [--trend] [--json]`: read-only size and complexity rows per routine, class, unit and folder (cyclomatic, body lines, parameters, fan-in / fan-out), repeated parameter groups and one-implementor / one-descendant types; `--save` appends a snapshot beside the index, `--trend` compares the last two.
- CLI (HB4, G-56): new verb `happens-before`: `--a <event> --b <event>` answers YES / NO / MAY; events are write, read, call, extcall and site; presets `randomize`, `format-settings`, `before-app-run`. HB5: order is also proved across the initialization chain, the program block, handler order and call chains (`program-order`), and a site of B that no routine performing A can reach answers MAY `a-in-other-routine` at once (pre-check). HB6: in-force events `use:<QName>`, `free:<QName>` / `final-free:<QName>` / `held:<QName>` (a state that lasts from a site of A until a re-assignment or any other mention of the lock) with presets `use-after-free`, `finalization`, `lock-held-when`; reasons `b-never-after-a`, `b-may-run-after-a`; limits `aliases-not-followed`, `callbacks-not-modelled`. No new flag.
- CLI (QE-3): new verb `migrate-reports <file-or-folder>... [--project <P.dproj>] [--dry-run] [--json]`: rewrites the old PowerShell-style `COMMAND` line of saved reports (`.txt`) to the CLI style; forms CSV and chart DOT snapshots carry no command line and are reported current; anything ambiguous is left alone and listed.
- CLI (QE-1 / QE-2): report headers and `compare --command` are read in either style (`-Target T -Cap 20` of 1.55 and earlier, or `--target T --cap 20`); the engine now writes the CLI style, `compare --json` command fields are CLI style, a question saved in two styles is not a "command differs" warning, a line whose only change is the spelling of a flag is an unchanged line, and a differing argument warning names the flag (`--depth: 3 vs 5`). An unquoted `--x` token is now a name, not a value.
- CLI (TS-N): `query --name` / `--text` and `find-unit` take `--place library|project|repository`; every JSON row gains `place`, text rows end in ` place=<p>`; repository rows (`repo-field` / `repo-table`, `--text` source `repo`) come from the field-repository copy in the project index and have id 0 and start_line 0, so a reader that requires id > 0 must filter `place=repository`; notes on stderr.
- CLI (CON-Q): `query --concept` searches three places (project, repository, library): `place` and `tier` on every hit, ` place=<p>` appended to each text line; new hit kinds `repo-field`, `repo-table`, `dfm-caption`; the links of a field (persistent fields, grid columns, edit controls, forms, code, by name only) with `--place` and `--links N`; notes on stderr and in `places[]`. Readers that require `line >= 1` must filter place = repository. Wiki: caption-concepts.
- CLI (CON-I): `index --project` copies the project's field repository into the index and links each field to its persistent fields, grid columns, edit controls and `FieldByName` / `FindField` / `FieldValues` literals; refreshed when the repository file hash changes (no re-parse).
- CLI (IDX-U): `outline` prints `region` rows (id, line, end_line, depth; text and JSON; `--kind` without `region` drops them); `usages --width wide` / `very-wide` prints `group file:line:col` per site; `find-callers` also lists plain field WRITE sites, text rows tagged `[read]` / `[write]`, so counts and rows change for names that have writes; `sql` returns `&` literally instead of expanding it as a FireDAC macro.
- CLI (FP-PR): `unused-unit-in-uses` no longer reports a unit used only through an attribute written in short or unit-qualified form (`[Inject]`, `[Spring.Container.Common.Inject]`), or a unit needed only for inline expansion (H2443). ORM3 SERVER copy: 2193 -> 1895 findings.
- CLI (USESFIX): `uses-fix` now moves / removes the LAST entry of a uses clause (`Unit;`) and an entry sharing its line with `uses` or other units (was always skipped: "move did not verify / not a clean entry", nothing compiled). The skip reason is split: `not a clean entry: line N ...` (shape, nothing compiled) vs `move|remove did not verify: <compiler message>`.
- CLI (GLYPH): `glyph_stitch` advertised in `info`; `--glyph-stitch` documented in `--help` for `convert-apply` and `convert-validate`; registry entry convert-glyph-stitch.
- FIELD REPOSITORY (GC-S): schema 5: grid column editor properties (`PROPERTIES_CLASS_NAME`, `PROPERTIES`) and per-field `NOTES` / `DERIVED_KIND`. `repo migrate --apply` brings a 1.52 - 1.55 file to schema 5; text backups are `#DLREPO 5`.
- FIELD REPOSITORY (GC-R): `repo read-dfm` reads the in-place editor of every stored grid column into `DL_GRID_COLUMNS.PROPERTIES_CLASS_NAME` / `PROPERTIES` (schema 5): the `Properties.*` lines as the form has them, multi-line values whole; a changed editor is one update per value; a schema-4 repository is read as before with one warning. Wiki: grid-column-editors.
- FIELD REPOSITORY (GC-W / GC-H): `repo write-dfm` writes the in-place editor of a grid column (`PropertiesClassName` + `Properties.*`) from `DL_GRID_COLUMNS.PROPERTIES_CLASS_NAME` / `PROPERTIES`; a new graphical column carries it; it also offers a missing `OnGetDisplayText` / `OnCustomDrawCell` on a grid column the form already has, as an unchecked change (select its id to apply); an assigned handler is never replaced.
- FIELD REPOSITORY (ANCDFM): `repo read-dfm` follows a dataset into the DFM of the ancestor form or data module. A link source (`AttachedTo`, `AttachTable`, `CloneCursor`, `CopyDataSet`, `CopyData`, `AppendData`, `Data :=`), a `LookupDataSet` and the dataset behind a grid view's data source that the module only inherits (or does not mention) are read as the form has them at run time: the ancestor class comes from the unit beside the DFM, the ancestor DFM is the one DFM of the same folder with that root class (text or binary; several levels), and what the descendant states wins. No unit, no class declaration, no DFM or two DFMs gives a warning and nothing is picked; a followed dataset is a warning line `X.dfm tbl: read from the ancestor Y.dfm`. FireDAC's `T.AttachTable(S.Table, ...)` now links T to dataset S (was: unresolved). Read time only, no re-parse. Wiki: repo-read-dfm-ancestor.
- FIELD REPOSITORY (BK-Q / BK-Z): `repo backup` / `repo restore` take `--format text|sql|zip` (text stays the default); a SQL backup round-trips (backup of a restore equals the original byte for byte). Wiki: repo-backup-formats.
- FIELD REPOSITORY (GCP-C): new sub-verb `repo copy-grid` (`--event`, `--from-column`, `--to-column`): copies events, columns, or one event between grid views of a form. Wiki: repo-copy-grid.
- FIELD REPOSITORY (FUSAGE): new sub-verb `repo field-usage --fields "A,B" [--json] [--db f | --project p]`: one line `{"usage":[{"field":"ID","kinds":[...]}]}` with kinds `dfm`, `grid`, `lookup`, `code`; unused fields are omitted; exit 0 ok, 1 no or unopenable index, 2 no `--fields`. Wiki: repo-field-usage.
- FIELD REPOSITORY (WIKIGEN): new sub-verb `repo gen-wiki (--repo <file> | --project <file>) --output <dir> [--per-field] [--table <T,...>] [--db <project db>] [--dry-run] [--json]`: deterministic wiki pages from the repository and the project index; unchanged pages are not rewritten, stale generated pages are listed and never deleted; no `--out` is exit 2.
- IDE (GCP-P): Field Repository > Copy Grid Columns... copies grid view events and columns between views of the open form (not yet driven in a live IDE).
- IDE (UI-P / UI-M): the Select Fields dialog has a "Used in" column with a 16-icon strip showing where each field is used (DFM control, grid column, lookup, code), fed by `repo field-usage`; blank icons when the verb is absent.
- INDEX (EXT-C2): new derived table `indirect_edges`: calls through method pointers, events, callback arguments and .dfm event bindings now have "can run" edges (kinds `method-pointer` / `event` / `callback-arg` / `dfm-event`), including values copied from one slot into another (flow- and instance-insensitive, up to 8 hops).
- CHECK-INIT (FB-2): `check-init` reads the indirect-call edges: a routine only named as a value (a callback argument, a procedural variable, an event of a class of the project) is no longer an escaped root when every place that names it is the binding of an edge and its slot is called only at indexed call sites; such a SET carries the new reason code `relied-on-indirect-edges` and names the routine, the slot and the call site. A call through a procedural value is a hop of the witness (reason `indirect-call`). An index written before 1.56 gives the 1.55 answers. No CLI surface change.
- INDEX (EXT-A1 / EXT-B1 / EXT-B2 / EXT-B3 / EXT-C1 / EXT-S / EXT-S2, extractor bump): new facts: parameter mode and index, variant part and tag, noreturn from the directive, literal call arguments (`call_literal_args`), value-class rows in `data_flows` (`val_class` int / float / currency / datetime / bool), data flows through `raise` / handle (`dst_kind` `raise`, `src_kind` `except`), field lineage (`ds_field_accesses`, `loop_facts`, `dsfield` flows) and `symbol_facts.must_writes`; index `refs(file_id, start_line)`; a symbol's extras and literal arguments survive an include-variant merge. Measured: Micronite2027 CLIENT (663 files) old-kind `data_flows` rows unchanged, 1,505 `dsfield` flows, 2,577 `ds_field_accesses`, 888 `loop_facts`, DB +0.41 %.
- CHARTS (FB-1): `ask value-origin` / `ask value-use`: value charts over `data_flows` (G-42), numeric value rows included; `ask value-use` tags a row with the class of the value (`[currency value]`), `ask value-origin` keeps `[int]`; an index without value rows says numeric values are NOT tracked. Wiki: value-charts.
- CHARTS (CHA-1 / CHB-1 / CHB-2): six new `ask` questions: `dependency-matrix` (cell `I` = interface use, `i` = implementation-only, one `lib` column of distinct library units, cap 40) and `main-sequence` (Ca / Ce, I, A, D = |A+I-1|, off-sequence D > 0.5; writes `main_sequence_metrics.csv` and a plot); `class-diagram` (ancestors, descendants, field-type edges) and `sequence` (calls of a routine in source order);, `control-flow` (flow graph of a routine, BFS to `--cap`, label "stops at N of M blocks", refuses goto / asm / no body) and `sent-not-handled` (needs `--counterpart-db`, refused naming the flag when missing; its regenerate line carries `--counterpart-db`; never-handled drawn first).
- CHARTS (G41 / G46 / G47 / G51): four new `ask` questions (39 in all). `hotspots` (treemap of units by lines, coloured by the largest routine complexity; `--cap N`; writes `hotspots_metrics.csv`). `change-coupling` (units that change together in the git or hg history; new `ask` flags `--since <rev|YYYY-MM-DD>` and `--min-support N`; a pair is weighted 2 x shared / (changes of A + changes of B); `--min-support` defaults to 2; commits of more than 40 files are skipped; merges are not read). `architecture-delta` (needs `--counterpart-db`: `--db` is the AFTER index, the counterpart the BEFORE index; added edges green, removed red dashed, units of an introduced cycle outlined red). `risk` (routines ranked by cc^2 * (1 - coverage)^3 + cc from a coverage report; see `import-coverage`). Wiki: ask-hotspots, ask-change-coupling, ask-architecture-delta, ask-risk.
- CLI (G51): verb `import-coverage --in <report.xml> --db <db> [--json]` imports a Delphi code-coverage report next to the index (`<db>.coverage.json`; the index is not written) and lists every record that matches no indexed routine. The verb is accepted but registered `internal` and not advertised in `--help`: its EMMA reader was written from a hand-made fixture without a real DelphiCodeCoverage report and is unverified. Wiki: import-coverage.
- LINT (G24R): `member-could-be-private` (OFF) also proposes the tighter visibility: private to strict private, protected to strict protected / strict private, public to protected (used by descendants only). Same rule id; rule count unchanged.
- LINT (FP-INJ): `unused-private-member` no longer flags a private field or method decorated with `[Inject]` / `[InjectAttribute]` (bare or unit-qualified, e.g. `Spring.Container.Common.Inject`): the container sets it by RTTI. Needs the attributes table (1.52+ index).
- LINT (RULES-S, G-61): `unit-used-by-no-unit` no longer flags a DI registrar unit (no class, no initialization, nothing uses it, calls `Container.RegisterType<T>`). Wiki: compiler-messages implicit-package-import row corrected.
- FIELD REPOSITORY (GCR-2): `repo read-dfm` finds a module that is not in the form's folder through the units the form's unit uses (project folder and below), reads the `inherited` datasets of an inherited form or data module from the ancestor DFM, and the index's repository copy (`index --project`) decides persistent field and field kind with the same routines as read-dfm. Micronite2027 CLIENT: unresolved datasets 94 -> 84, failed links 7 -> 6, calc bodies read 105 -> 140. Read time only, no re-parse. Wiki: repo-read-dfm-ancestor.
- FIELD REPOSITORY (GCR-3): `repo read-dfm` also searches the project's `DCC_UnitSearchPath` for module DFMs, finds an ancestor DFM in another folder, and reads links, field writes and calc bodies of an inherited component from the units of the ancestor chain; `repo write-dfm` no longer proposes removing a derived field (`DERIVED_KIND` row) the selection leaves out.
- FIELD REPOSITORY (LIN-2 / LIN-3): `repo read-dfm --db <project index>` proposes a persistent data field without a table column that code fills from other fields as `insert DL_FIELDS_INFO T|F: derived(direct|aggregate)` + `insert DL_FIELD_INPUTS T|F||ALIAS`, all unchecked (write them with `--select`); without `--db` one warning `lineage: skipped (no index)` (LIN-3: printed only when a candidate field exists). LIN-3: a missing FK relation of an input path is proposed unchecked; derived rows are not listed as table data (`TableFieldsOf`, `--json` tableFields) and write-dfm blocks them on purpose; a forward-slash `--dfm` names the file only.
- INDEX (EXT-ATTR, extractor bump needed): attribute references are bound: `[Inject]` and `[InjectAttribute]` resolve to the attribute class (name as written, then name + `Attribute`; ambiguous = declined), and `find-callers` returns `attribute` rows bound to a class of the asked name.
- INDEX (FIXR-A): taint field / global writer lookups skip value-class rows (`ValClass` set) so numeric value rows no longer reach string sinks; the `ValClass` doc-comment is rewritten; the extractor-version guard already hashes the Cfg / DataFlow / Flow.Lattices / SymbolFacts units (comment only).
- INDEX (FIXR-B, extractor bump needed): `data_flows` value rows take the class of the declaring owner (`TDataFlowCallees.DeclaredClass(group, scope, name)`; 60-unit A/B: 25 value rows removed, 1 added, class-less rows identical); the except-context memo is keyed on a per-site `WalkId`; `idx_refs_file_line` is built in `SetIndexerFingerprint` (2.3 s on a 382 MB copy). Rejected for 1.56: deleting the unresolved `Exit` / `Continue` / `Break` / `Halt` call refs (the trace charts read them).
- HAPPENS-BEFORE / LOCKS (FIX2-A): happens-before init-proves answers MAY (`a-site-uncertain`) when any A site is not definite; the lock-order graph takes all held keys, so a try-enter or inexact-key gate silences the pair.
- FIELD REPOSITORY (FIX2-B): 
epo read-dfm --db on a schema-4 repository skips the lineage with one stated line (run 
epo migrate --apply) instead of reading a missing column; 
epo gen-wiki no longer overwrites a page it did not generate (first-line marker; listed as 
efused page: <name>, --json 
efused, exit 0).
- ASK / SBOM (FIX2-B): `ask` risk without imported coverage states 
o coverage imported -- complexity only in the chart and meta and draws n/a instead of 0 percent; sbom catalogue github/bitbucket purls are lowercase (purl spec).
- INTERNAL (FRAME-1/2/3, W2FRAME, W1BASE, TST-V, SPEC-LIN, SPEC-SEARCH, PROBE, THR-S, FIX-FLOW, FIX-TAINT, FP-S, GCP-M, LIN-1): lint frame and per-lane catalogue scaffold; lock-site model `DRagLint.Query.LockSites` (S6, read-time only, no CLI surface, feeds `lock-order-inversion`); read-only lineage model `DRagLint.FieldRepo.Lineage`; grid-copy model `DRagLint.FieldRepo.GridCopy`; four vacuous test sites fixed (TST-V); fixes: flow graph built with the noreturn oracle, RTL value records not leaked objects, foreach iterable by field (FIX-FLOW); taint rows with a value class dropped, an `external` import no longer treated as project code so an untyped sink resolves (FIX-TAINT); `pchar-arithmetic` no longer fires on `PByte` and `concat-in-loop` drops `Variant` / `OleVariant` (FP-S).

## v1.55.0-alpha -- 2026-11-27

- LINT (QIL, owner Q8): `query-in-loop` is now ON by default (was OFF in 1.54): a query run once per loop iteration is very slow, BDE most of all. Rules: 463 total, 375 on by default. Turn it off with `"disabled": ["query-in-loop"]` or a `dl:ok` marker.
- CLI (BKNAME review fixes): a backup made by a server on another machine is recorded and printed as `remote, not verified` (text, `--json` `verified`, `repo backup list`, the `repo alter-table --apply` backup line), no longer as `quick`; `--backup-name` with a remote server is refused (exit 1 before connecting) because gbak would silently overwrite a same-named file there: the automatic time-stamped name is used (default ruling, one check: `RemoteNameProblem`).
- CLI (BKNAME, Q10 = B): `repo backup --connection` and `repo alter-table --apply` ALLOW a Firebird server on another machine. The server writes the backup on its own disk; the host and that path are printed, recorded (list: `host`, state `remote`) and in `--json` (`host`). The restore test is not possible from here, so `--verify quick` must be given explicitly (without it: exit 1 before anything is opened); free space is not checked; `purge` never deletes a remote entry. A server named like this computer, or `localhost`, stays local.
- CLI (BKNAME, Q-ALTER-3 = B): with `--hook micronite`, a successful `repo alter-table --apply` is followed by a DRY RUN of `repo update-orm` for the table (`--code-dir`, `--server-dir`, `--client-dir`) that lists the ORM units that would change and their count; it never writes and a failure only warns.
- CLI (BKNAME): a database backup (`repo backup --connection`, and the one `repo alter-table --apply` makes first) is named `DLFR_BACKUP_<database>_<yyyymmdd>_<hhnnss>.fbk` (a second backup of the same second gets `_2`); new `--backup-name <name>` on both verbs chooses the name (a name, not a path; `.fbk` added; an existing file is refused). `repo backup purge` still deletes backups recorded under the old `<database>-yyyymmdd-hhnnsszzz.fbk` form, the new form and chosen names (the list marks them `named`).
- FIELD REPOSITORY (UPDORM, owner 2026-11-26): `repo update-orm` keeps a region whose id it does not generate (`DB-RAD 99`, `DB-RAD notes`) byte for byte as hand code and still updates the known regions of the unit; 1.53.1-1.54 refused such a unit. A unit whose markers cannot be trusted (regions that do not nest, a known region closed by another id, a known marker sharing its line with code, a known region holding another region or part of a conditional, an open comment / string) is still REFUSED, and an `--apply` run now exits 1 (Q9; a dry run lists them and exits 0, so the IDE command still offers Apply) while the other units are written. No re-parse.
- FIELD REPOSITORY (UPDORM Q2, owner 2026-11-26): every numbered ORM region carries the hash of its generated body in its start marker (`{$REGION 'DB-RAD 4 hash=...'}`); `gen-orm` / `gen-dataservice` write it, `update-orm` writes it on every regenerated region. **Every existing ORM unit changes once**: a legacy marker without a hash is treated as unchanged, regenerated and stamped on the first 1.55 `update-orm --apply`. A region whose body no longer matches its hash is hand-edited: kept byte for byte, listed as `REFUSED region <id>` (exit 1 with `--apply`), the other regions still updated; `--overwrite-edited <id,...|all>` overwrites, and with `--apply` on a console `update-orm` asks YES / NO per region (never on a pipe or from the IDE). `upgrade-orm-headers` reads hashed markers. No re-parse.
- DFMWRITE2 (owner rulings 2026-11-26): `repo write-dfm` creates a missing field-event handler the repository holds code for (`ONGETTEXT_BODY`, `ONSETTEXT_BODY`, `ONVALIDATE_BODY`, `ONCHANGE_BODY`): `OnGetText = <Dataset><Field>GetText` in the DFM, the declaration and the method (a DLFR region with the macros expanded, so `repo gen-handlers` finds it unchanged) in the unit -- an unchecked change; a field the selection adds brings its events, which need its insert. Two fields whose names differ only by non-identifier characters (ORDER-NO, ORDERNO) would get one handler name: the plan BLOCKS the second event row, naming both fields. Removing a field takes the DevExpress grid and layout items bound to it (`DataBinding.FieldName` inside a view or tree list on a data source of the dataset) as linked unchecked deletes the field's delete needs; an item another property or the unit names blocks itself and the field. BDE datasets and aggregates the repository does not hold: unchanged. Graphical grid columns (Q3(1)): designed in `docs\superpowers\specs\2026-11-26-dfmwrite2-design.md`, not built yet. No re-parse.
- FIELD REPOSITORY (XTABLE X1, design `2026-11-26-cross-table-fields-design.md`): repository **schema 4** for fields that need data of other tables. A field belongs to its own table (owner Q5); its code names another table's field `{{ALIAS.FIELD}}`, legal when the field declares ALIAS in the new `DL_FIELD_INPUTS` (path of `DL_RELATIONS` steps from the home table, target table, a default binding plus per-dataset overrides with the same aliases); `DL_RELATIONS` / `DL_RELATION_COLUMNS` hold each N:1 step and the parent key that makes the parent row one row. `repo migrate` 3 -> 4 adds the three tables and nothing else (`v3 -> v4: create DL_RELATIONS, DL_RELATION_COLUMNS, DL_FIELD_INPUTS, ...`); backups write `#DLREPO 4`. `repo check` names an undeclared alias, an input field the target table lacks, a broken or mismatched path, an override binding with other aliases, a relation without columns / with a bad SOURCE / with two defaults per pair, a parent key that is no PK / UNIQUE on the relation's columns, an FK relation whose constraint says otherwise (and warns when the schema facts lack the constraint), and calc cycles across tables. The dependency closure follows aliases transitively (a parent's calc brings its own inputs, paths joined). Generators still refuse `{{ALIAS.FIELD}}` (delivery is a later slice); on schema 3 and older it stays the reserved error. Restore: an older backup is now migrated up to the TARGET file's schema, also when that file is not at the current schema (before, a `#DLREPO 1` backup restored into a schema-2 file kept schema_version 1 and its rows unmigrated).
- FIELD REPOSITORY (XTABLE X2, design 3.2): **`repo paths`** -- the relation graph of the schema facts (FKs onto a PK / UNIQUE, plus confirmed FORM / HAND rows of DL_RELATIONS; a parent with no key is never an edge) and the path finder: every simple path up from `--from` to `--to` within `--depth` (default 3, XQ5), each with its default input alias (TABLE, TABLE_2, XQ2) and the rule that chooses it (stored binding, the form's joins, IS_DEFAULT, exactly one path; several = ambiguous, asked once, never chosen by data). `--stats` counts reachable / ambiguous table pairs: on a production schema copy (297 FKs) 274 / 1,089 / 1,653 pairs and 10 / 332 / 1,165 with more than one path at 1 / 2 / 3 steps (the draft's 11 / 334 / 1,168 counted the two-column key FK_PROBLEMS12 once per column). Read-only; tests `tests\fieldrepo\RelationGraphTests.dpr`, parts C-D of `run_v155_XTABLE.ps1`.
- FIELD REPOSITORY (BDE policy, owner 2026-11-26): new project setting `fieldrepo.bde` = `full` | `readonly` | `none` (`drag-lint settings set fieldrepo.bde readonly --project <x.dproj>`) decides what `repo write-dfm` does to a BDE dataset (TTable, TQuery, TStoredProc, TBDE*). `full`, the default, plans it as any dataset: **1.54 refused every data-field insert into a BDE dataset and proposed no Size change; with no setting both are now planned.** `readonly` blocks field inserts, field deletions, new event handlers and grid / layout item removals (`BDE dataset: read only (project policy)`), `none` the same four (`BDE not allowed in this project`); an unknown value: exit 1. The project is the one of `--project`, else the first folder at or above the `--dfm` holding `_D-RAG`.
- FIELD REPOSITORY (UPDORM, owner Q4): the `repo update-orm` dry run prints `  region <id>: <n> line(s) of the body differ` under each changed unit for every region whose body it would replace (n = lines removed + added); a region that only gets its hash is not listed, so the first 1.55 run shows which hand edits a legacy (hash-less) region would lose.
- FIELD REPOSITORY (UPDORM, R-155-ORMWS, owner 2026-11-26): the hash of an ORM region and `repo update-orm`'s comparison of a body with the generated one ignore ALL whitespace (spaces, tabs, line breaks). A region that differs from the generated body only in whitespace is unchanged: not rewritten, not listed in the dry run, never `REFUSED region` (any YADF formatting keeps the hash valid); a legacy region without a hash gets the whitespace-blind hash on the first run. Handler (`DLFR`) region hashes are unchanged.
- FIELD REPOSITORY (Q17 B, owner 2026-11-26): `repo write-dfm` refuses to remove a field only for a REAL reference. In the unit a string counts when it is an argument of `FieldByName` / `FindField` / `Locate` / `Lookup`, an index of `FieldValues[...]`, a value given to `Filter`, `IndexFieldNames`, `MasterFields`, `KeyFields`, `LookupKeyFields`, `LookupResultField`, `ListField`, `DataField`, `FieldName` or `Sort`, or a `:parameter` of `SQL.Add` / `SQL.Text`; a message, caption or log line that has the word (`ShowMessage('QTY is low')`) no longer blocks (1.54: every string of the unit). The DFM side is unchanged: captions and hints never counted, the binding properties, expressions and SQL parameters do.
- CLI (Q16 A, owner 2026-11-26): a backup connection to this computer's own IPv4 address counts as local, like its own name and `localhost` (no remote-server handling, restore test and free-space check as for a local file). `repo backup --json` without `--connection` now says `--json is not supported by repo backup of a repository` (it used to talk about `--repo`); it stays an error, nothing is written (Q15).
- FIELD REPOSITORY (BDE policy review fixes): `fieldrepo.bde` is read per form, from the first project folder that sets it (`--project`, then the form's own project, then the repository's); the plan names the policy with its source (text and `--json` `bde`). A value that is not a string (`"fieldrepo.bde": true`) is an error (exit 1), no longer read as `full`. A new grid column on a BDE dataset is refused under `readonly` / `none`. A BDE dataset is a class that is a BDE class by name, an InfoPower twin, or a descendant of one in the project's index (`type_ancestors`). `--help repo write-dfm` names `fieldrepo.bde`.
- FIELD REPOSITORY (Q17 B review fix): the delete check of `repo write-dfm` walks the whole expression around a string: `Format(...)` or a concatenation inside a reference property or call, `DataSet['X']`, a unit constant given to `FieldByName`, and a `:parameter` in a later literal block of the SQL all count as references; messages, captions, logs and sets still do not. `AddMethod` puts a new method before the `begin` of a unit that ends with `begin..end.`, and refuses when the blocks do not pair up.
- CLI (BKNAME review fixes, backup): the name of a backup made on another machine carries milliseconds and takes the base name of a Unix path; the project's `backupDir` is never sent to another machine (the server's own default is used); the BKNAME test runner reports SKIP (no Firebird 4 server) as exit 77.
- CLI (review nits): the micronite ORM follow-up of `repo alter-table --apply --hook micronite` counts and names the units `repo update-orm` REFUSED; the overwrite question of `repo update-orm --overwrite-edited` is asked only on a real console (a redirected input or NUL is not one).
- GRIDCOL (owner ruling Q3(1) NO, 2026-11-26): `repo write-dfm` writes the grid columns that are not fields: a graphical row (FIELD_KIND 10) whose column the form lacks becomes a `TcxGridDBColumn` where `DL_GRID_COLUMNS` puts it (else in the only `TcxGridDBTableView` of the dataset), declared in the unit, with `OnGetDisplayText` / `OnCustomDrawCell` handlers from `GRID_DISPLAYTEXT_BODY` / `GRID_DRAWCELL_BODY` -- every one an unchecked change that only its id in a `--select` file writes (the second confirmation); a handler needs its column; the 1.54 warning "graphical columns are grid columns, not written" is gone.
- FIELD REPOSITORY (XTABLE X3, design 3.1 / 3.2): **`repo read-dfm` places calc fields over several tables and reads memory tables**. A join calc field whose code reads several tables goes to the CHILD END (the one table that reaches every other one up the relation graph); the other tables become input aliases named like the table (XQ2), the body is stored with `{{MSCLIST.DECIMALS}}`, and each alias gets a `DL_FIELD_INPUTS` row whose path the form's own `ON` / `WHERE` equalities choose (rule 2; a top-level `OR` gives none), else the stored binding, IS_DEFAULT or the only path. The FK steps get their `DL_RELATIONS` rows when first used (checked); a join on a parent key with no FK is offered as a FORM relation (unchecked, XQ6) and a field that needs it is unchecked too. No child end, a 1:1 pair, a table joined twice or two paths without a form join = unresolved with the reason (never a pick). A dataset with no table and no SQL follows kbmMemTable `AttachedTo` (DFM) and literal `AttachTable` / `CloneCursor` / `CopyDataSet` / `CopyData` / `AppendData` / `Data :=` in its unit, transitively (cycle, two sources = unresolved; arrays and locals not followed); after a copy a data field the unit writes keeps no table. New summary lines `cross-table calc: ...` and `links: ...`, `--json` `via` / `totals.crossTable` / `totals.links`. `read-dfm` and `gen-handlers` now need schema 4; `gen-handlers` and `write-dfm` report a `{{ALIAS.FIELD}}` body as BLOCKED (`the code reads fields of other tables (...)`) instead of the macro error. M2022 (182 DFMs, a production schema copy as facts): unresolved datasets 245 -> 185, 99 calc fields over several tables placed / 11 not, 60 memory tables got a source (CopyDataSet 59, CloneCursor 1); Micronite2027 CLIENT 99 -> 96. DRAGLINT_EXTRACTOR_VERSION unchanged (read time only). Tests: part E of `run_v155_XTABLE.ps1`, ORIGIN O8g.

## v1.54.1-alpha -- 2026-11-26

- AUTODOC (REGTAG, Q21): `Registered as:` on a unit two projects compile is tagged per project -- `[CliApp]IFoo (singleton), [SrvApp]IFoo (transient)` -- and a run adds and removes only its own tag, so `document` and doc-drift reach a fixpoint; before, each project replaced the other's line on every run. Old untagged lines are tagged once; a unit of one project is unchanged. `doc-forget` sees these tags. No re-parse. 1.54.1 review R1: a project tag on ANY entry of a stored line is evidence, also when an untagged leftover sorts first (before, that run wrote its own untagged line and deleted the other project's tagged entries).
- LINT (CONSOLE): `writeln-in-gui-app` asks the program before it says "this program has no console": `{$APPTYPE}` in the `.dpr` (directives only, the last one wins, a conditional `CONSOLE` counts), `AllocConsole` / `AttachConsole`, else `DCC_ConsoleTarget` of the `.dproj` for the indexed platform and config. A unit of a console program is no longer reported. `lint`, `lint-all` and the LSP.
- LINT: `ui-call-in-console-or-service` decides "console program" the same way, in the per-file check and in the `lint-all` cross-unit pass: a `.dproj` with `DCC_ConsoleTarget` is now seen, and `{$APPTYPE CONSOLE}` inside a comment, or followed by `{$APPTYPE GUI}`, no longer counts. Wiki known limit updated.
- IDE (HOVERNOTE): resting the mouse asks about the place under the pointer (the menu command: the caret); with nothing to show, the drag-lint strip names what is there (an unindexed identifier, a keyword, a word in a comment / string, white space); the note and the reindex progress show side by side.
- CLI: `repo backup --repo X` with a flag the text backup does not take (e.g. `--json`) names the flag and says to drop it; before, it said "--repo does not go with a database backup" although none was asked for. `--repo` with `--connection` says which of the two to drop.
- FIELD REPOSITORY (ORIGIN, Q4 step 1): `repo read-dfm` resolves a dataset whose SQL joins tables -- it names the joined tables and gives each field its own table and column from the select list (aliases followed); when the select list and the field's `Origin` disagree it reports the conflict and picks neither; a field it cannot place is listed with the reason. Calculated fields of a join are placed only when every table they read is known. Before, every join dataset was UNRESOLVED. No re-parse.
- Shipped text: the ConvRules editor's built-in project index and the `docs\INSTALL.md` examples are neutral paths (no customer project or database name, no machine-specific folder).
- CHANGELOG: the 1.51.0 and 1.51.1 dates (their merges to main; neither was tagged).
- Versions: 1.54.1-alpha (engine and plugin); extractor unchanged, no re-parse.

## v1.54.0-alpha -- 2026-11-24

Released 2026-11-24. Contains 1.53.1, 1.53.0 and 1.52.3 (sections below; they have no tags of their own).

**Re-parse:** no re-parse when coming from 1.53.0; coming from 1.52.2 or older the index is re-parsed (extractor 1.42.0-alpha -> 1.43.0-alpha, resolver 1.30.0-alpha -> 1.31.0-alpha), hours of heavy CPU on large projects.

The setup and the zips carry the Microsoft C runtime (`vcruntime140.dll`) beside the engine, so a clean machine needs no VC++ redistributable; the setup also installs `casts.castlib`, the starter rule books and the IDE help line's feature list.

Merged lanes:

- ORM-RULES: `param-name-prefix` no longer reports parameters named `Value`, `Source` or `Owner` (whole name, case-insensitive; owner ruling 2026-11-23, ORM3 server lint). The list is the new `naming.param_exempt` stringlist rule parameter (default those three; a list you give replaces the default, `[]` exempts nothing). No extractor change.
- TT-DFMREAD: `repo read-dfm --dfm <file>[;...] [--dataset <Name>] --direction dfm-to-repo` reads the persistent fields of a form (text or binary DFM; data, calc, internal-calc, lookup, aggregate), its lookup wiring and the code of OnCalcFields / OnGetText into the field repository as a change set: dry run by default, `--apply` or `--select <id file>` in one transaction. Code and facts it cannot express are BLOCKED or reported, never guessed. `ExpandSelection` (spec 4.4) is the rule for the later field-selection dialog. No extraction, resolver or lint change.
- TT-GENFIX: the ORM generator (`repo gen-orm` / `update-orm` / `gen-dataservice`). Generated `Assign` and `AssignTo` copied nothing (each copied the other object onto itself); regions 4 / 6 now copy, inside an old `with` header as well as without one, and new units have no `with`. New `repo upgrade-orm-headers` (dry run unless `--apply`) replaces the old headers of existing units, exact generated shape only. Uses lists of new units hold exactly what their text needs; placeholder summaries become summaries built from the row; `is not`, no unused Reader locals, `GetNAME` / `SetNAME`. New units need Delphi 13. Lists and streams the generator creates and frees itself are copied by content (own instance; nil source empties, nil destination and self-assign are skipped), other class columns by reference. `AssignI` too (owner ruling 2026-11-23: it no longer takes over the interface object's list; an aliased list is skipped; a nil `Value` raises as before). A stream source keeps its Position, the copy ends at Position 0. No extraction, resolver or lint change. TT-GENFIX-3: `AssignI` is gone from generated code (owner ruling 2026-11-23): `i<T>` declares `Assign(const IValue: Imc<T>)`, `u<T>` an overloaded `Assign` (class and interface; the class version never goes through `Supports`, which would free an object held only by an object reference on the reference-counted ORM3 base). `repo upgrade-orm-headers` converts the generated shape of an i/u pair (both or neither), lists every remaining `AssignI` call as file(line) and never edits it; a second run changes nothing.
- SEARCHFAST: the `search` index stage no longer slows down with the size of the index. The one ANALYZE runs on an empty database and recorded every FTS5 data table as two rows, so SQLite scanned the whole table for each segment FTS5 dropped; the writer now corrects that statistic (existing indexes heal on their next write), and a run that has to fill a large share of the table rebuilds `symbol_search_fts` in one pass inside the stage's transaction. library-Win64 in place: 7,135 s -> 49 s for 1.45 M rows. No re-parse.

Lane HANDLERS / HANDFIX (in lane/v154-evcols):

- NEW `repo gen-handlers` / `gen-maxlen` / `renumber-regions`: stored event code and MAXLEN constants go into hash-checked DLFR regions of existing units; a region edited by hand is refused and kept, everything outside the regions stays byte for byte, dry run unless `--apply`. Wiki page field-repository-handlers.
- `repo update-orm` pairs region markers by id with a Pascal scan and refuses a unit it cannot trust (shipped defect: hand code could be discarded); `DLFR n` is read as `DB-RAD n`.

Lane EVCOLS (lane/v154-evcols):

- Field repository schema 3: event bodies are columns of DL_FIELDS_INFO, new table DL_GRID_COLUMNS, ALIGNMENT -2 becomes NULL, `{{FIELD}}` is the persistent field component; `repo migrate` takes schema 1 or 2 to 3, `#DLREPO 3` text backup. `read-dfm` reads OnSetText / OnValidate / OnChange and grid column events and the column order.

Lane ALTERBK (lane/v154-alterbk):

- NEW `repo backup --connection` (verified database backup through the Firebird service API), `repo backup list`, `repo backup purge`; `repo alter-table --apply` makes one itself before its first DDL. Project key `backupDir`; `--backup-dir`, `--verify full|quick`. Wiki page repo-db-backup. `repo backup` without `--connection` stays the text backup of the repository; any other flag on it (`--json` included) is now an error.
- Fixed (shipped): `repo backup` over an existing text backup failed with `Path is empty`.

Lane SQL (lane/v154-sql):

- NEW rule `sql-param-mismatch` (ON): ParamByName of a parameter the SQL does not have, or a SQL parameter that is never set. NEW rule `query-in-loop` (OFF): a query run once per loop iteration. `field-by-name-in-loop` gets the option `param_by_name` (OFF). Rule count 437 -> 439, 358 -> 359 on by default. Wiki page v154-sql-rules.

Lane DFMWRITE (lane/v154-dfmwrite):

- NEW `repo write-dfm`: brings the persistent fields of a text DFM (and their declarations in its unit) in line with the field repository, as a change set; `--names` adds / removes the fields of one dataset. Dry run by default, `--apply` or `--select` (with the plan id of its dry run) writes with a backup beside each file; bytes outside a planned change stay the same, the new text is checked by Delphi's own reader first, a binary DFM is refused. Wiki page repo-write-dfm.

Lane TT-DIALOG (lane/v154-tt-dialog):

- IDE: three Field Repository menu rows (Read Fields from Dataset..., Read Fields of All Datasets of Form..., Select Fields of Dataset...) with a field-selection dialog and a change list; only checked changes are written. `repo read-dfm --json --dataset` also lists the persistent fields and the repository fields of the table. Wiki page field-repository-forms.

Lane EXPR (lane/v154-expr):

- NEW rules, all ON: `duplicate-logical-operand`, `contradictory-condition`, `boolean-comparison-precedence`, `function-name-reads-itself`, `warnings-off-not-restored`, `homoglyph-identifier`. 0 findings on five corpora (not measured in the field). Wiki page v154-expr-rules.

Lane DFM (lane/v154-dfm):

- NEW rules ON: `dfm-duplicate-tab-order`, `dfm-conflicting-accelerator`, `dfm-conflicting-shortcut`, `dfm-action-and-onclick`; OFF: `db-component-on-form`, `dfm-default-component-name`, `dfm-hint-inactive`. `disallowed-dfm-property` ships a default policy (`Connected = True` on a connection, `Active = True` on a query or table). Wiki page v154-dfm-form-rules. Rule count 439 -> 452, 359 -> 369 on by default (with lane EXPR).

Lane FLOW (lane/v154-flow):

- NEW rules ON: `managed-result-read-first`, `same-variable-two-var-params`, `address-of-nested-routine`; OFF: `absolute-overlay`, `constant-return`, `redundant-field-init`, `var-param-never-written`, `value-param-assigned`. Wiki page v154-flow-rules.

Lane SCHEMA (lane/v154-schema):

- NEW rules on the field repository's schema facts, ON: `schema-unknown-column`, `schema-type-mismatch`; OFF: `schema-required-not-set`. `schema-maxlen-drift` / `schema-length-bound` get the option `schema_rules.local_naming_match`. Wiki page v154-schema-rules. Rule count 452 -> 463, 369 -> 374 on by default (with lane FLOW).

1.53.1 (lane/v153-1531 beb317768) is merged: see its section below.

Lane OWNFILTER (lane/v154-ownfilter):

- `lint-all` leaves third-party code out of a project report (vendored folder names, library paths; `vendored_folders` / `own_paths` in drag-lint-lint.json), says how many files and findings it skipped (text, report, a `third-party-skipped` note row in `--json`) and never hides undeclared shared folders of your own; `--lint-third-party` shows everything. A malformed drag-lint-project.json is reported (`own-roots-malformed`). Wiki page v154-own-filter.

Lane FPBATCH2 (lane/v154-fpbatch2; ORM3 server lint, batch 2):

- Fewer false positives: `sql-injection-concat` drops a splice of a local that only holds IntToStr / literal text; `dataset-open-without-close` ignores `Active := True` on a class that is no dataset; `read-never-assigned` consults the sibling projects of a shared unit; `used-before-assignment` accepts an array filled in a `for .. to High(x)` / `Length(x)` loop. `duplicate-global-decl` no longer says identical when the signature names other declarations. (Class 8, `try-except-swallowed` with E.Message kept in a field or global, is held back for an owner ruling.)

Lane TT-GOLDEN (lane/v154-tt-golden), test side only:

- The param-array and ORM goldens share one known-drift list format (`tests\autotest\lib\GoldenDrift.ps1`), and the param-array golden is now gated.

Lane TT-ALTER (lane/v154-tt-alter):

- NEW `drag-lint repo alter-table` (Table Tools): plans and, with `--apply`, runs the ALTER TABLE that brings a Firebird table in line with a field-repository column; see wiki page repo-alter-table.
- `repo alter-table` now refuses a --connection string through the shared `DRagLint.Sql.FbConnString` (OpenMode, CreateDatabase, DropDatabase, ConnectionDef, ConnectionDefName, and a line break) instead of a private copy of the key list; test L9 in run_repo_cli_alter.ps1.
- `repo alter-table` review: `--select` with `--apply` needs the `plan <hash>` line of its dry run; drops run last, after the safe changes; leading zeros, TODAY / NOW words and values the scan cannot compare are value losses; OCTETS, WITH TIME ZONE and delimited mixed-case names are refused; a domain change keeps NOT NULL; another DriverID than FB is refused; the swap is READ COMMITTED under its table lock; a lost connection is reported as `unknown`; `not applied` names what an apply left out.

## v1.53.1-alpha -- 2026-11-24

Included in v1.54.0-alpha. Tail release of 1.53. No re-parse: extractor stays 1.43.0-alpha, resolver 1.31.0-alpha. VS Code extension unchanged (1.6.12).

- AUTODOC: a banner line (`//////`) is no longer taken for documentation, rewritten as a summary or deleted; a slashes-only `<summary>` that 1.53.0 wrote is dropped on the next run; the doc-damage guard sees a deleted banner. A multi-line `///` note keeps its lines when it becomes a `<summary>`. `Registered as` / `Dataset` entries are listed once. A declaration under an attribute (`[Inject]`) is not a tampered file.
- AUTODOC: a doc verb's rescan or retry re-parses only the files concerned, with the platform, config and defines the index was built with (1.53.0 force-reparsed the whole project per file and could flip the index to Win32). `document --reindex` keeps the build too.
- `index <file>` into an existing index parses with the build the index records and never stamps the whole index; a project index refuses the file (exit 2) when that build cannot be reproduced. The project file is also found when its MainSource is not named like the .dproj.
- `document --apply` refuses (exit 1, nothing written) an index that is still being written or whose run did not finish, and a file whose stored facts disagree with its source when the rescan of it failed. A dry run WARNs.
- `unused-global`: a mention in a comment no longer hides a dead declaration; multi-line strings are read as one string; the sibling projects' own files are searched too. A lint run says when a missing or stale sibling index withheld the verdicts of a shared unit.
- `repo update-orm` (data loss): region markers are paired by id with a Pascal scan and a unit it cannot trust is refused and left as it is; 1.53.0 read on to the next DB-RAD end whatever its id and emptied a region with an unknown id. The output for the 528 ORM3 units is byte-identical to 1.53.0.
- `repo backup` over an existing file replaces it atomically; a failed backup keeps the old file and leaves no `.tmp`.

## v1.53.0-alpha -- 2026-11-23

Deployed 2026-11-23; included in v1.54.0-alpha. One re-parse for 1.53.0: extractor 1.42.0 -> 1.43.0-alpha (GRAMMAR); resolver stays 1.31.0-alpha. VS Code extension 1.6.12.

Merged lanes (git log 2323d07a9..HEAD):

- DOCS-SCHEMA: the Index-DB-Schema wiki page is brought to schema 27 (history 24-27, the 15 tables it missed, columns); own registry entry index-db-schema.
- FR-MODEL: field repository schema v2 (CALC_BODY, DL_LAYOUT_EVENTS, DL_EXCEPTIONS), field kinds and macros, `repo migrate` / `repo check`, change sets, exceptions; `#DLREPO 2`.
- SETTINGS-CORE: per-project settings store and the `settings list|get|set|unset` verb; `lint.config`, `lint.profile` and `taint.envSource` are read by lint. No settings file = the 1.52.3 result (S 32/32, L 15/15).
- FR-CONSTGEN + FR-PRELOAD: `repo gen-const` generates registry constants; `--datamodule` generates a pre-filled data module (TFDMemTables with FireDAC binary Content) and replaces `--memtable` / Fill, which are gone. Measured on the real registry: data module load 12.7 ms (Win32) / 12.3 ms (Win64) against 31.7 / 35.9 ms for const + Fill (2.5-2.9x). The repository is the master: it carries a changed mark and `repo check-const` reports a generated file that is stale.
- FR-SCHEMA: `repo seed-fb` and `repo refresh-schema` work as a change set (dry run by default, `--apply`, `--select`, `--ddl`); schema facts (domains, constraints, generators, char length) live in the repository; `resolve-dbs` lists the repository; the IDE Refresh Schema is dry run, confirm, apply.
- FR-LINT: two schema rules, schema-maxlen-drift and schema-length-bound, default on. They fire only with a field repository; a project without one is silent, a configured but missing repository gives one stderr line. Rule count 435 -> 437.
- GRAMMAR: tree-sitter-delphi13 grammar v1.4.15; extractor 1.43.0-alpha reads the bound of a subrange-typed global and the const / element / index types of a local array, set, subrange or string[N] type (+94 refs, 0 removed, 0 symbol differences in the lane A/B). One re-parse.
- SETTINGS-VSCODE: VS Code command "drag-lint: Project Settings..." over the settings verb (extension 1.6.12; the value of a key is never logged).
- BUGS: `lint-all` on a copied index finds the lint config and project settings of the indexed project (ConfigAnchor); `link-orm` keys class fields by index + id so several `--db` no longer mix fields of classes sharing a local id (orm_links are written to the last `--db`, which it now prints); featuregen resolves sub-verbs compared through named string constants (`repo migrate`, `repo check`).
- GH18-SYMID: an incremental `index` keeps the id of every symbol whose declaration did not change (GitHub #18); foreign rows (references, call edges, member access, resolved types) stay bound and the call-target pass re-resolves only what the edit touched, by reference instead of by name. Own CLI project: a blank line in a hub unit 13,186 -> 1,009 call sites (44.0 s -> 4.0 s); 3 large units edited 75,296 -> 48,408 sites. Reuse equals a fresh index on all 26 edits of the test fixture; `DRAGLINT_NO_SYMBOL_ID_REUSE=1` writes the 1.52 way. Wiki: symbol-id-reuse.
- LSP1-VERB: `verify-index` (internal): compares the index with DelphiLSP answers; guard 36/0; a live smoke on a plugin DB copy matched 199 of 200 positions.
- SLZ-IDXFP: index-possibly-out-of-range proves one side of the range at a time (a guard, a write, a caller, a result or an equal-length array each prove a side) instead of asking for both sides at once; precision change only, no new rule and no extractor/resolver change. Measured on the DL src\cli index: 382 -> 182 findings (205 removed, 5 gained -- each the same write now reporting its next unproven access); 21 dl:ok index-possibly-out-of-range markers that suppressed nothing any more are removed.
- FBFIX: `repo refresh-schema` / `seed-fb --connection` work on Firebird 4 (reserved-word aliases quoted; inline NOT NULL and DEFAULT kept). `--connection` (import-fb, seed-fb, refresh-schema, FB snapshot) refuses OpenMode, CreateDatabase, DropDatabase, ConnectionDef, ConnectionDefName: DropDatabase=Yes used to delete the database. `refresh-schema --json` keeps stdout to one document; a bad `--select` id exits 2.
- Docs / specs: Field Repository v2 spec and lane plans (owner rulings of 2026-11-22 folded in).

## v1.52.3-alpha -- 2026-11-22

Deployed 2026-11-22; included in v1.54.0-alpha. One re-parse for 1.52.3: resolver 1.30.0 -> 1.31.0-alpha (EXT-RES-TAILS: default indexer on an ancestor). Extractor stays 1.42.0-alpha -- hash-only baseline re-pins, proven by an extraction A/B (symbols / refs / unit_uses / call_edges / files byte-identical on the fixtures and the self project, engines 1096e368f vs the INT build). VS Code extension 1.6.11.

Merged lanes (git log c53540a95..HEAD):

- EXPORT-PERF-FIX: a one-file `lint` no longer loads every reference of the index for unused-public-symbol's own-unit tier (IsOwnUnitOnly asks idx_refs_name_nocase per queried name). Measured on the self index (712k refs): one-file lint of DRagLint.CLI.Export.pas 20.5 s -> 9.1 s (rule-cache hit; miss 48.5 -> 29.7 s), DRagLint.CLI.Format.pas 15.8 -> 5.5 s; the unused-public-symbol stage 8.1 s -> 0.0 s. Findings byte-identical (Export 13, Format 1, TaintRules 20). Guard tests\autotest\run_unused_public_own_unit_perf.ps1 (RED 7.12 s on the pre-fix INT build 9f9b0c268, GREEN 0 s on the merged build).
- Taint stage timing: no regression from SLZ-TAINTFP (idle-box A/B, 3 interleaved runs each: 71.7 s vs 72.9 s, +1.6 %, ranges overlap; findings identical).
- EXT-RES-TAILS: `X[K]` is typed through a default indexer an ANCESTOR declares; an unindexed peer `$(MACRO)` search-path folder is undecidable, not a miss (resolver 1.31.0).
- INCR: an incremental index re-parses a file when an ancestor file, a near-search include or an indirect constant changed (INCR-BASEFIELD + INCRPP-LIMITS).
- LSP-PROXY: the owner's VS Code "LSP exit 4294967295" was an external kill, not an engine crash; the proxy's guard reaps only its own children and stderr names the child's exit; the .delphilsp.json pick skips worktrees (VS Code 1.6.11).
- LSP-MERGE: `lsp --proxy` never drops a diagnostics lint on a full merge queue (VS Code showed 0 drag-lint findings); --full-rules honoured; hover overload over multi-line calls; DelphiLSP hover error replies merged.
- GH20-21: MCP get_impact uses the resolved impact walk and returns isError for an unknown qname (#20); wiring / get_wiring drop foreign-form DFM bindings (#21).
- IDXRANGE-TP: index-possibly-out-of-range sees a constant array declared in another unit.
- RULES-S: hardcoded-string skips Log* calls of known loggers only; Select / Set / With UI sentences are no longer dropped as SQL.
- RENAME-GATE (B24): rename's compile gate builds a sibling project whose index was never built.
- UNWITH: `lint --fix` after proof re-indexes a scratch copy, never writes the user's source while proving.
- CYCLES-FIXHINT: the Fix it commands of `cycles --plan` / `--causes --no-hub-surface` carry --no-hub-surface.
- FIXER-COMPILE: ifthen-to-if-expression and nonminimal-bool decline shapes dcc rejects (generic method-call arms, array concatenation).
- FIXER-2: multiple-statements-per-line lays out a packed line in ONE pass.
- FIXER-2b: local-field-prefix declines reserved words and class-member / ancestor / outer-local collisions.
- SLZ-TAINTFP: taint-path-traversal follows a var/out parameter written field by field as those fields only.
- TAINT-TRIAGE: taint-path-traversal field narrowing ignores comments and string literals; a dl:ok reason saying "error" no longer revives the TGpaUnit.Error false positive (3 self-lint findings). No re-parse needed.
- allow --apply --reason keeps a neighbour rule's reviewed reason; only a marker recording the rule alone is re-stamped (docs\INBOX-allow-apply-overwrites-reason.md).
- Self-LoopZero lanes (SLZ-S02/S04/S05/S07/S10/S11, INT-UPS): lint cleanups on the engine's own source, 33 unused public routines moved to implementation; the comment the collapsible-if autofix dropped in Doc.SymbolFacts is back. 68 taint dl:ok markers that suppress nothing under the repo's real lint config (drag-lint-lint.json disables the GetEnvironmentVariable source) are removed; an earlier "245 taint-path-traversal" count came from a lint-all on a DB copy that did not find that config (docs\INBOX-lint-all-db-copy-misses-project-config.md, 1.53).
- Tests: hermetic engine cache self-heals companions, CLI-RETEST runner, owner fixture builders tests\autotest\setup_owner_converter_sandbox.ps1 and setup_owner_circular_fx.ps1; UTF-16 column fence test (COLS-TAILS).
- Docs / specs: TableTools parent spec + phase-1 plan, symbol-id reuse spec (GH18), verify-index spec (LSP1), per-project settings store spec; Charts registry entries now owned by team ENGINE.

## v1.52.2-alpha -- 2026-11-20

In integration (lane/v1522-int). No re-parse: extractor stays 1.42.0-alpha, resolver 1.30.0-alpha (hash-only baseline re-pins, reasons in tests\*.baseline). VS Code extension 1.6.10.

Merged lanes (git log b8ea28c19..HEAD):

- VSCPROXY (VS Code 1.6.8 / 1.6.9): the dragLint.delphiLsp setting runs `lsp --proxy` (+ delphiLspMerge, delphiLspConfig) and pushes .delphilsp.json to DelphiLSP; the config pick skips worktrees / node_modules and prefers the nearest json of the active unit; the restart guard no longer crashes.
- PROXYMERGE: in `lsp --proxy` drag-lint's part of a merged answer is delivered late, never dropped.
- HOVER: `lsp --proxy` hover -- the null-hover root cause is fixed, an overloaded routine is picked by argument count, and the publish race is closed.
- TAILS: one stderr warning when no drag-lint.json is found, naming every place looked (silent under --quiet, JSON and self-parsing verbs); reparse-libraries' ETA counts the library search stage; pack-lint-release refuses up front when WWW\help\dl\index.json is missing; the encoding guard gives the same verdict under PowerShell 5.1 and 7.
- TAINT: an incremental reindex gives the same data_flows / call_edges / taint findings as a fresh index (guard run_taint_incremental.ps1; the reported staleness was not an index defect).
- INCRPP: an incremental index re-parses a host whose preprocessor inputs (include files, defines) changed.
- Q5: unit-not-in-dpr covers the whole compile closure minus library and third-party roots.
- Q7: param-name-prefix is ON by default, with an accepted-prefix list; its autofix declines where a rename is unsafe.
- Q8: `lint --fix` for with-statement, nested-with and with-hides-outer-symbol runs unwith only after its proof (re-index a DB copy, decline on any rebind).
- Q17: rename -- a write reads a library only when --library-db / library_db is passed explicitly; dry runs unchanged.
- Q19: hardcoded-string skips logger / CodeSite calls, INI key calls, MakeOpt option tables and +-joined SQL statements.
- FIXIDE: the IDE's Fix it on a with finding passes --project, and refuses with a message when no project is known.
## v1.52.1-alpha -- 2026-11-19

In integration (lane/v1521-int). One re-parse for 1.52.1: extractor 1.41.0 -> 1.42.0-alpha, resolver 1.29.0 -> 1.30.0-alpha, grammar tree-sitter-delphi13 v1.4.13 -> v1.4.14.

**Install / update notice.** After the first install, and after any update that bumps the extractor (1.52.1 is one: extractor 1.42.0-alpha), drag-lint re-indexes the platform libraries (Win32 and Win64) in the background. Measured on 1.52 this takes about 2.5 hours per platform and uses a lot of CPU, but the machine stays usable. Later indexing is incremental.

Merged lanes (git log c8118a66d..HEAD):

- INCR18 (#18, resolver 1.30.0): closure_cache -- the compile-closure walk reuses each unit's scan, keyed by the unit and every include file it read; scoped purity -- after a scoped resolve pass the purity stage re-derives only what the pass moved.
- INITDEP: init-dependency facts (init_deps) in the index; unused-unit-in-uses consumes them.
- SMALLS: find-callees --name (bare, headers when ambiguous); query --text one-literal limit documented; noreturn hover/autodoc guard; uses-fix shadow-compile dir is per-process and cleaned up, and its cleanup reports instead of swallowing.
- SHOPDEMO: Shop cycle-fix fixture and run_cyclefix_shop.ps1.
- SCAFFOLD: 29 empty scaffold units dropped from the drag-lint .dpr/.dproj.
- SRC (slz): the deferred extractor surface patch (parser, preprocessor, index plan, data-flow facts, dispatch resolver, flow lattices).
- Grammar v1.4.14: a line comment no longer carries its trailing CR; the FixSharedMarkerLegacy TrimRight workaround is removed.
## v1.52.0-alpha -- 2026-11-19

In integration (lane/v152-int). One re-parse for the whole 1.52 bundle: extractor 1.40.0 -> 1.41.0-alpha,
resolver 1.28.0 -> 1.29.0-alpha.

- GitHub fixes (lane GHTRIAGE): `impact --qname` walks the RESOLVED callers (`find-callers --resolved`) and exits 1 for a qname that names no symbol (#14); `context` no longer lists another form's `OnShow = FormShow` DFM binding as a caller unless its root class descends from the handler's class (#15); source text from a unit saved as UTF-8 with a BOM is no longer double-encoded in `context` / `find-callers --context` and 32 other read-only source readers (#16); `usages --width wide` / `impact` no longer count parameters and locals as callers, which made the walk quadratic (#19).
- Engine verb shutdown renamed **stop-now** (lane Q15REN, owner Q15): the old name tripped the autonomy guard. shutdown stays as a hidden alias (accepted, not in --help). Callers (stage-engine.ps1, pack-lint-release.ps1), docs and the feature entry follow.
- VS Code extension 1.6.7 (VSTOAST, U9): restart race and toasts. didOpen/didClose are dropped while a planned stop or the new server's start is in progress (the new client replays open documents); the post-stop grace now covers the stop timeout and a second restart cancels the first grace timer; "Stopping server timed out" is teardown noise during a planned stop; the engine-copy update is coalesced (one publish = one restart); the old client is disposed before the new one starts (no "command draglint.showCallers already exists"); "Server process exited with code 0" is logged at info; the Output channel no longer pops up on errors.

### Breaking

- Exit codes (GitHub #17, owner ruling): `find-callees` on a routine that calls nothing now exits **1** (empty answer, as `query find-callers`; was 0), and `sql` stopped by its `--timeout-ms` cap exits **2** (no answer produced; was 1, the empty-result code). An empty `sql` SELECT still exits 0.
- `cycles`: the hub-surface recipe (R3) is now the DEFAULT for `--fix`, `--plan --apply` and `--causes --format json`
  wherever R3 breaks the group (B9b); `--no-hub-surface` restores the 1.51 planner default. `--fix` / `--plan --apply`
  without `--cycle` take the first group R3 breaks. R3 refuses a hub field passed to a var / out parameter at plan time.

### Changed

- Taint rules (`taint-sql-injection`, `taint-command-injection`, `taint-path-traversal`) report **ONE finding per sink site** (file + line + col + rule; lane TAINTDEDUP), not one per path: a `CreateProcess` reached by 4 paths was 3-4 Errors on one line. The message names the best path and ends `(N sources, M paths)` when more than one reaches the sink; `--format json` keeps `path` (best) and adds `paths` (every distinct path, best first). The old `(+N more paths)` tail and the `max_paths_per_sink` cap are gone (the key is accepted and ignored). `dl:ok` markers on the sink line keep working unchanged (the hash input has no message; no marker-algorithm bump). Runner `run_v152_TAINTDEDUP.ps1`.
- Hover `Set by` / check-init answers inside the wall-clock cap (lane HOVERCAP, B51): the budget is checked before the
  first expensive phase (program init orders computed once, deadline checks in the field solver, receiver proof and
  use walks): a hover on the drag-lint index took 7-12 s, now 5.3-6.4 s at a 5 s cap, and uses past the deadline say
  'stopped on budget'. `DRAGLINT_PROFILE` prints a `used-in directions` timer line.
- One-file incremental index is faster (GitHub #18, lane INCR18, owner ruling: in 1.52): the scoped resolve pass keeps
  local / parameter names out of the changed-name scope (unless the changed file hosts or is an include, or
  `DRAGLINT_SCOPED_LOCAL_NAMES=1`) and collects the scoped ref ids once. One file on the drag-lint index: call
  resolution 32.6 -> 4.1 s, wall 68.4 -> 34.6 s; scoped incremental = full reindex, 0 diff rows (`run_v1521_INCR18`).
  The compile-closure walk (~7 s) and the purity stage (~19 s) still run whole; they are the rest of #18 (1.52.1).
- GitHub issues (lane GHTRIAGE): #14 `impact` walks RESOLVED callers, so a same-named routine of another class is
  no longer counted, and a qname naming no symbol exits 1; #15 `context` drops DFM bindings of other forms; #16
  source reads honour a UTF-8 BOM (no double-encoded text in declarations and slices); #19 `usages --width wide`
  restricts its transitive-caller CTE to container kinds (was quadratic on large indexes).
- Hover: the 5 s cap covers the whole card, facts + `Set by` (lane HOVERCACHE): check-init init orders and interface
  answers are cached per index version in LSP / `serve`; on the drag-lint index the hover median is ~4.9 s (was 5.7 s).
- `ifthen-to-if-expression` no longer fires on an else-if chain (lane SELFLZ; lint-tests 452/452). SELF-LOOPZERO on
  drag-lint's own projects: main 7465 -> 6409 findings (doc-drift 982 -> 54 after autodoc on 366 units), config
  236 -> 206, open 13 -> 4, switch 14 -> 0, plugin 2210 -> 1978.
- Test runners under Windows PowerShell 5.1 (lane PS5STDERR): native stderr redirected under
  `$ErrorActionPreference='Stop'` is wrapped, piped stdin is forwarded (`$input |`), ConvertFrom-Json arrays are
  enumerated and `Start-Process -PassThru` caches the handle; guard `run_v152_PS5STDERR` (G/G2/G4/G5 + controls).
- `allow --reason "<text>"` (INT14, for SELF-LOOPZERO's re-stamps): the text REPLACES the marker's reason, so a
  reviewer who re-read the code writes `--reason "REVIEWED <yyyy-mm-dd> <why>"` and the stamp survives the re-hash;
  it also re-stamps a marker whose hash is still current. Without `--reason` a re-hash still drops the stamp (L3).
- `lint --fix` for `collapsible-if` wrote `end;;` when the inner body was a `begin..end` block (seen on the plugin
  source by SELF-LOOPZERO): the block capture already ends in `end;`, so an expanded fix ending in `;;` keeps one.
  Autofix fixture `collapsible-if/begin_end_body`.
- `allow --apply` on a wrapped statement whose `dl:ok` marker sat on a continuation line (a superseded marker) moved
  the marker to the anchor line with an EMPTY reason, so the reviewer's text vanished silently (INT14 tail). The
  reason now moves with it; its `REVIEWED <date>` stamp is dropped with the same note a stale re-hash prints (a
  re-hash is not a re-review). Runner `run_v152_INT14_allow_moved_reason.ps1`.
- Test runners run under Windows PowerShell 5 `-File` (lane PS5RUNNERS): 1339 runners resolve `$PSScriptRoot`-derived
  parameter defaults in the body, not in `param()` (PS5 leaves them empty there); BK-TOOLING2B P1 flags any new one.
  `migrate-dbs` keeps `ignoreLocalConfig` when it saves edits.
- Feature registry: 46 ENGINE entries that had drifted from `--help` re-verified (lane DOCSTALE; flags added to
  rename-symbol, unwith, callgraph and the rules entries).
- `by-value-arg-before-assignment` (OFF since 1.46) is FOLDED into the ON rule `used-before-assignment` (lane BK-OWNGATED,
  EX1, owner ruling 2026-11-18): `G.Take(X)` / `G.TakeC(X)` with X unassigned now reports by default under
  `used-before-assignment` (error definite, warning possible). The old id is removed from the catalogue (with B48 debug-display-placeholder added: 435 rules,
  322 built-in); a config or `dl:ok` naming it no longer matches anything. `lint-all` runs the by-value replay pass
  whenever `used-before-assignment` is kept (1.47 PF had skipped it for the OFF id). Wiki `flow-out-arg-rules`.
- `cyclomatic-complexity`, `cognitive-complexity` and the autodoc `Complexity:` fact count an if-EXPRESSION
  (`X := if C then A else B`) as a decision point (lane BK-OWNGATED, GA-1, owner ruling 2026-11-18); cognitive scores
  its `else if` arm as the hybrid +1. Routines using if-expressions score higher and autodoc Complexity lines move;
  both rules' marker measure-algorithm version 1 -> 2, so a v2-stamped marker on an unchanged routine is re-measured, not stale;
  a LEGACY 1.51.0-stamped marker on a routine whose score moved goes review-marker-stale (re-stamp with allow --fix-line).
  Wiki `complexity-if-expression`. Guard `tests\autotest\run_v152_BK-OWNGATED.ps1`.
- Default flips (owner D7 + DEFAULTS + DOCPOL + PROJ2 + UNCONN + PTW + MARK): ON by default: `datamodule-form-global`
  (warning, lint-all), `foreign-form-control-access` (hint), `dataset-edit-without-post` (warning),
  `form-object-without-field` (hint), `doc-placeholder` (hint), `parameter-type-too-wide` (warning, fixable),
  `unconnected-control` (warning), `hanging-handler` (warning), `unit-used-by-no-unit` (warning),
  `reserved-word-identifier` (warning), `review-marker-remeasured` (hint). OFF by default: `doc-malformed-summary`,
  `member-could-be-private` (new; OFF until a shared-unit FP is fixed). `index-possibly-out-of-range` is ON
  (IDXRANGE3 fixed the FPM2 re-measure's FP classes, 0 FP / 12; see below).
  `missing-doc` now also reports DFM-bound handlers that have code (reverses the 1.51.1 skip; CLIENT +934). A shipped
  exempt-class list `rules\form-object-without-field.exempt.txt` plus `form_object_without_field.exempt_classes` /
  `use_default_list` in the lint config.
- Default-rule findings 1.51.2 -> 1.52 (FPM re-measure, default rule set): CLIENT 19180 -> 23752, SERVER 16705 -> 20957,
  LOADER 4437 -> 5135, YADF 477 -> 510.
- `lint-all` speed and budget (BUDGET, BK-PERF, BK-CLISMALL): a per-rule lint time budget (`--no-budget` turns it off)
  and a 10x faster RTL collection scan; the taint pass caches library routine lookups (YADF taint 42.2 -> 13.4 s,
  lint-all 141.8 -> 107.0 s, outputs byte-identical); `lint-all --no-stand-down` skips the engine stand-down.
- `lint-all` report file (SMALLS): written beside `--project`, else beside the DB (was the current directory);
  `--report` is an alias of `--output`.
- `cycles` finalization-order cut (FINCUT, B9a): planned when the consumer already initializes first in every program.
- `ui-call-in-console-or-service` (APP2): follows calls across units from the closure of a `{$APPTYPE CONSOLE}` .dpr.
- 'Used in:' (autodoc + hover) (BK-USEEDGES): Inc / Dec / var / out arguments are shown as [w] / [rw].
- Hover (ASYNC): a fast "computing..." answer first, then the complete one; cancellable (CLIENT p50 376 -> 76 ms).
- IDE Rules page (PLUGUI): search box with 250 ms debounce and wait cursor (423 rules: 25 s -> 2.5 s); the Find
  Usages panel follows the IDE theme.
- IDE Reports (REPPROG): all 27 Reports questions run under a progress window (marquee, elapsed seconds, Cancel);
  Cancel stops only that report's child process tree.
- Hover / autodoc `Init:` (HBHOVER): hover shows the check-init verdict (`Init: <VERDICT>`) and a `Set by:` writer list.
- Engine tooling (BK-TOOLING): manifest setting `ignoreLocalConfig` (opt-in; skips the working-directory
  .drag-lint.json walk); the encoding guard runs in 11-22 s (was 124 s).
- Packaging (PACK, TTD): Wiki-Blocks-Authoring ships in the pack and installer; `dl-field-repo.exe` (field
  repository grid editor) ships beside drag-lint.exe.

### Fixed
- `lint` (FPS): three false positives fixed (`duplicate-code` end anchor, `exception-escapes-thread` with an inline
  var, a reftype case).
- `lint` (NOISE2): `large-magic-number` false positives cut (LOADER 37 -> 25, 0 new); `magic-literal` skips integer
  subscripts, `Reg(id,'NAME')` and data rows of 6+ numeric arguments; `missing-begin-update` is silent when the
  control is created in the same routine.
- `document --project` (FINDOC2): a stale index is a dry-run warning (`staleFactSources` in JSON) and `--apply`
  refuses; `document-all` / `--unit` honour ownRoots; `--apply --reindex --json` prints clean JSON on stdout
  (incl. the retry path).
- Compile gate (GATE2, BK-GATE): the gate fixers stand down correctly (`--no-compile-gate` documented for
  extract-method / create-enum-helper); `extract-method` was missing from the stand-down channel (product bug); a
  unit in no project is REFUSED with exit 2; the `.BCK` message names the cause.
- `extract-constant` (XCONST): fixed, with an IDE command (editor menu).
- `unwith` (UNWITH): `--exclude-under <dir>` (repeatable) skips the given directories.
- VS Code (VSFIX): the marker quick fix is offered as a code action.
- `usages` over LSP (N3WIDE): Wide and Narrow differ again (the impact group was added for very-wide only).
- `query --substring` (BK-CLISMALL): a needle under 3 characters (after unquoting) falls back to whole-word; a
  binary DFM gives one "Binary DFM -- not linted" warning instead of a parser error.
- Index (BK-EXTRA, rides the one 1.52 re-parse): new `attributes` table (additive); `ref_receivers` rows for a
  dereferenced receiver (`F()^.M`, `P^.M`).
- YADF / YADFSetup lookup (YADFLOC): Release > Debug > PATH, with a version warning.
- IDE Field Repository (TTIDE): Refresh Schema password is masked (SMALLS).
- VS Code extension 1.6.5 (VSRESTART): "Restart Language Server" / "Update Engine Copy Now" no longer flood the drag-lint Output with `write EOF` / `Cannot call write after a stream was destroyed` / `Server process exited with code N` errors; a planned stop logs one "Server stopped for restart" line and does not spend the crash-restart budget. A real crash is still logged as before.
- IDE Search page (BK-SCOPEUI B31): the Usages kind has the same four scopes as Find Usages (This symbol / Project / Group / Everywhere, advanced row) and the Location column shows the full path.
- IDE Lint Options (B36): an unsaved rule toggle survives a search refill (it was rebuilt from the saved config and lost); a toggle on a rule the search hides is saved too.
- IDE Lint Options (B44): an Overrides... button lists the rule_overrides entries (Disable Rule...) and reverts one; checking a rule a project override switches off drops that override on Save. A config Load -> Save no longer copies a project override into the top-level "disabled" array.
- IDE call graph (B39): the butterfly Call Graph runs both queries under the Reports progress window (elapsed seconds, Cancel); open report text windows are freed when the package unloads.
- LSP references (B47): a member call (A.Run) is listed once, not twice (call row + member-access row).
- typeat / hover (EXTGAPS): a bare identifier answers from the ref the resolver bound at that position first, so `Application` in a .dpr names Vcl.Forms.Application, not a same-named class property of a used unit; `usages --name <library qname>` counts refs bound to that library symbol.
- Index (EXTGAPS, rides the one 1.52 re-parse): a class var read through its class name (`TCfg.CInstances`) is bound; a .dpr main block gets data_flows rows; symbol_facts.dfm_event lists every control a shared handler is bound to; `H.OnEvt := H.Handler` (a procedure as the whole right-hand side) is an address-taken binding, not a call edge.
- Index (EXTGAPS2, rides the one 1.52 re-parse): an `exports` clause entry is a ref of kind `export` bound to the routine with no call edge (it names the routine, it does not call it: find-callers --resolved, the call graph and call-path no longer list it; the unused rules and find-deadcode still count it; check-init roots read it as the exported escape class); a unit variable passed to a var / out parameter of a project routine gets a data_flows `global` <- `argout` row; every index column is a CHARACTER column -- a non-ASCII character earlier on the line no longer moves refs / symbols / uses / literals / data_flows columns (rename, unwith, the uses fixers, convert-apply and the type oracle read them as such).
- LSP + naming fix (COLS, follows EXTGAPS2): an LSP position is a UTF-16 column end to end -- definition, hover, rename, call / type hierarchy and implementation on a line with a non-ASCII character before the name now find the identifier and the right same-named member (was: the client column read as a tree byte column, or a byte column handed to the index lookup); `lint-all --fix` naming renames read the identifier at the finding's position on Windows-1252 and UTF-8 files alike and match the declaration by its character column (was: nothing renamed on such a line). No extraction change.
- Lint columns (BK-COLS2, B40/B41/B45; rides the one 1.52 re-parse): every lint finding, and every .dfm index column, is a CHARACTER (UTF-16) column -- AST, flow and .scm rules reported tree-sitter UTF-8 BYTE columns, so a finding after a non-ASCII character on its line sat 1-3 columns right per character (LSP squiggle, IDE caret, `--fix` declined: deprecated-rtl-function, multiple-statements-per-line). Fixers that walk the tree from a finding (Fix.Stmt, the V151 legacy fix) map back; Rename / RenameProof / the uses fixers drop their .dfm byte conversions. check-init audit (B45): only the program-block site of Handlers carried a byte column (internal); uses / writers were already characters.
- lint --fix (no --fix-rule) now resolves class with-blocks through the platform library.
- uses-audit now credits a unit only through symbols it exports (like unused-unit-in-uses); a same-named class member no longer hides an unused unit.
- control-char: an invalid byte in a UTF-8-BOM file is reported again (the CP1252 fallback hid it).
- Resolver (EXTR): generic type receivers (`TObjectList<T>.Create`) are typed and bound; a `Name(...)` receiver keeps
  its type text only when it reads as a type; `index --resolve-only` without a library store KEEPS the library
  bindings (calls, member accesses, library reads) of the last library run instead of clearing them, warns
  "library bindings are kept from the last library run, not refreshed" and marks `external_stores` partial.
- Extractor (EXTP): `A.B.C := X` gives the root and every intermediate member a `write-through` ref, bound to the
  symbol of the read on the same token; `usages` counts it under writes (ORM3: `usages --name edtF1` shows the write).
  `on E:` emits a write at E; anonymous-method parameters are `param` symbols. REAL BUG: a `class constructor Create`
  next to `constructor Create(..)` (or class / instance `Destroy`) swapped bodies and put locals on the wrong routine.
- Extractor (RENFACT, E-RENAME-RESIDUE): a default array property reached without its name (`Bag[0]`, `Bag[0]:= X`,
  `Self[0]`, `Shelf.Bag[0]`, `Rack[0][0]`, an interface's `Row[3]`) is now a fact: every subscript records an
  `index-access` ref (name `[]`) and the resolver binds it to the default property with its read / write mode and
  accessor. `usages`, `find-callers` of the getter / setter and unused-public-symbol count the implicit sites;
  rename never edits one. Arrays, strings, library types and an indexed property's own index stay unbound.
  Guard `tests\autotest\run_v152_RENFACT.ps1`.
- Internal (INITAPI): InitSections exports ProgramInitOrders and InitializesBefore (yes / no / config-dependent init
  order per program). A conditional uses entry before the first active one now makes the order config-dependent, so a
  cycles --fix init-order proof refuses it.
- Indexer (EXTINC, owner ruling B9i): an include is parsed once per DISTINCT define context of its inclusions (each
  host's own defines; equal contexts share one parse). Rows every context has are written once; the others carry
  `inc_variant` = their context and resolve under that context's hosts only, so `find-callers` no longer reports a
  call from an {$IFDEF} branch the host never compiles. Index schema 26 -> 27 (additive: `inc_variants`,
  `symbols.inc_variant` / `refs.inc_variant`); filled by the 1.52 re-parse.
- Cross-project peers without a manifest (BK-XPROJ, B16): `lint-all` now finds `--shared-db` peers no manifest
  section names -- other `.sqlite` copies beside a `--db` copy, or the `.groupproj` peers (project folder and up to two
  parents) of a DB in its `_D-RAG` folder. A DB with the same project tag is never a sibling. ORM3 SERVER
  `unused-global` 381 -> 352 (5/5 sampled are used in CLIENT).
- `lint-all --project` keeps project-composition findings on closure units outside the roots, with a note (BK-XPROJ,
  B19); other rules stay scoped to the roots.
- `member-could-be-private` is judged across projects through the shared scope (BK-XPROJ, FPM finding): a member used
  only by a sibling project (ORM3 CLIENT `WriteChunk`) is no longer reported. CLIENT 103 -> 102.
- A `.groupproj` peer that lists a unit but has NO index makes the cross-project verdict undecidable (BK-TAILS-ENG,
  BK-XPROJ follow-up): `unused-global`, `unused-public` and `member-could-be-private` withhold their findings on the
  units the peer's `.dproj` / `.dpr` lists, and `lint-all` writes one stderr line per such peer naming it and the
  `index --project` command that fixes it. Before, the peer was silently skipped and the findings fired.
- Character columns, three BK-COLS2 tails (BK-TAILS-ENG): the `.dfm` parse-error diagnostic of `index` prints the
  character column; `invisible-char` / `bidi-control` / `control-char` count a character outside the BMP as two
  UTF-16 units; `.scm` query rules, `field-by-name-in-loop` and the `raise-bare-exception` site count columns on
  the source BEFORE an inactive `{$IFDEF}` branch was blanked (a blanked non-ASCII character was one column per byte).
- Resolver (BK-TAILS-ENG, rides resolver 1.29.0-alpha, hash-only re-pin): `var B:= Br[K]` on a library
  `TDictionary` / `TObjectDictionary` / `IDictionary` types `B` as the dictionary's VALUE type, so `B.Member`
  binds (HBFIX index gap: `Charts.Trace.Walk` `B.Side`).
- Resolver (TAILS-ENG2, rides resolver 1.29.0-alpha, hash-only re-pin): `var B:= M[K]` through the project's OWN
  class / record / interface that declares an `indexed default` property types `B` as that property's type; for a
  generic class (`TMyMap<K, V>` with `Items[K]: V; default`) the type argument is put in for the parameter, so
  `B.Member` binds. Ancestors' default properties are not walked; a property type that wraps a parameter
  (`TList<V>`) stays unresolved.
- `member-could-be-private` treats a name another indexed unit spells inside an inactive conditional branch (the
  index never parsed it, e.g. `{$IFDEF TRACE_CODESITE}`) as a use and stays silent (TAILS-ENG2, FPM2 `MsgToString`).
- Shared scope (TAILS-ENG2): an unindexed `.groupproj` peer also makes every unit in a folder it SEARCHES (its own
  folder and its `.dproj` `DCC_UnitSearchPath`) undecidable, not only the units it lists. Not covered: units
  reached through the IDE library path or an environment macro the `.dproj` parse does not expand.

### New rules
- `index-possibly-out-of-range` (bug-patterns, default ON -- the FPM2 re-measure after BK-RULEFP found 21 FP / 36 samples, lane IDXRANGE3 fixed those classes (index chains through short-circuit and while-top guards, SetLength / callee / out-param / enclosing-routine sizes, Length equality guards, once-per-trip and constant-capped counters, a rounded float behind an Abs guard) and re-measured 0 FP: YADF 0/12, ORM3 CLIENT 0/12, SERVER 0/5; the six false-positive classes of the first 6/12 FP gate fixed in lane BK-RULEFP: a guard kept across Inc, a parameter bound every local caller proves, `in` set clamps, a Length raise guard with a loop limit from an if-expression or another unit's const array, a dominating SetLength, for-in / non-constant-start count invariants -- lanes IDXRANGE + IDXRANGE2 + BK-RULEFP + IDXRANGE3): an array index that
  no dominating guard (for over the bounds, if / while condition, `InRange`, an earlier
  Exit / raise guard) bounds on BOTH sides before `A[idx]` -- reported on the write of the index
  (warning; an unguarded parameter is a hint on the access). A subrange type is not a guard.
  Bounds are symbolic (`count(Base) + Off`: SetLength sizes, static bounds, `X.Count`, Length aliases).
  C1: an index checked against ANOTHER collection's bound (`count + offset`) is silent only when that bound
  is proven within this array's, else a warning naming it; a `for` over another collection's bound now
  reports. C2: an unchecked index parameter is cleared when every local caller passes an index proven in
  range (plain-call routines only, depth 1). An index read from a lookup (`GetValueOrDefault`, `Items[]`,
  `Map[k]`) is a hint. C3: the autofix (inserts `if not InRange(i, Low(A), High(A)) then raise
  <class>.CreateFmt(...)` and adds System.Math / System.SysUtils; class = param
  `params.index-possibly-out-of-range.exception_class`, default EArgumentOutOfRangeException) is MANUAL ONLY:
  a batch `--fix` withholds it with a stderr note, `--fix-rule index-possibly-out-of-range` (the IDE's Fix it)
  applies it; `rules --json` carries the new field `fix_manual_only: true`.
- `member-could-be-private` (project-wide hint, default OFF, ATLB); two contract-glob rules (ATLA, declClass fix);
  `unconnected-control` and `hanging-handler` (UNCONN, ON, warning, dead-code; CLIENT 100 + 22, 0 FP in samples);
  `unit-used-by-no-unit` (PROJ2, ON, warning; CLIENT ~270) and `unit-not-in-dpr` findings anchored on the .dpr under
  `--project`; `review-marker-remeasured` (MARK, hint); `parameter-type-too-wide` is ON and fixable (PTW);
  `rtti-unavailable` sub-kind `anonymous-field-type` (RTTI5, OFF); `doc-placeholder` ON and `doc-malformed-summary`
  OFF (DOCPOL).
- `debug-display-placeholder` (bug-patterns, default OFF, BK-ATTRRULES, B48): a `[DebuggerDisplay]`-style attribute
  placeholder that names no member of the class, read from the index's attributes table; `member-could-be-private`
  now reads attributes from that table too (a source scan is the fallback) and stays silent on attributed members.
- 435 rules, 355 enabled by default, 131 with an auto-fix.

### Added
- `check-init` (HBSKEL, HBEVENTS, HBINTRA, HBROOTS, HBSOLVER, HBFIELDS, HBTAIL, HBRECV, HBEVORD, HBDOCS, HBMCP, HBIDE,
  HBHOVER): proves whether a field or global is set before it is used. Verdicts SET / NEVER-SET / MAY-BE-UNSET /
  UNKNOWN-CALLEE (exit 1, reason `unknown-callee`); `drag-lint-project.json` `checkInit.callees` (reads | sets; a line
  marker wins); reason `receiver-unproven` and "SET by receiver" when the writer runs on the same object (HBRECV);
  DFM handler ordering, reason `relied-on-handler-order` (HBEVORD); MCP tool `check_init`; IDE command (drag-lint >
  Analyze and the editor menu; async, results in Messages, UNKNOWN-CALLEE hint) and the hover `Init:` line (HBIDE,
  HBHOVER). Wiki page `check-init.md`.
- Find Usages scopes (FUSCOPE): symbol (default) / project / group / everywhere on the CLI (`usages --scope`,
  `--group`, `--in --line --col`), LSP (`dragLint.usagesScope`), MCP `find_usages` and the IDE (submenu + panel combo,
  replaces Narrow / Wide).
- `rules disable` / `rules enable` verbs and IDE "Disable Rule..." (DISRULE); `rules --json` carries `disabled_by`.
- `repo` generators (TTA, TTB, TTC, TTCSV, TTPA, TTS, TTGEN, GENPAIMPL): schema, FB import / seed, text backup,
  CSV -> FDMemTable, `gen-param-array` (print / `--plan` / `--apply`, `--prepare-queries` = the IDE query preparation, U6);
  `gen-orm`, `update-orm`, `gen-dataservice` public (B33: region 9 emits the ORM3 `FIELD_AS_TYPE` form by default,
  `--save-form current` for the TableTools 2026-05-19 form; golden 521/528 same ignoring blanks/case, 7 listed drift).
  IDE Field Repository submenu (Open editor, Refresh Schema, FDMemTable from CSV, ORM source, DataService units,
  Param Array assistant) and the `dl-field-repo` grid editor (TTIDE, TTD).
- IDE (PLUGCTX): editor-menu rows register through Surfaces=editor.
- `repo` verb family (field repository, text backup, Firebird import/seed/refresh): `init`, `info`, `import-fb`, `seed-fb`,
  `refresh-schema`, `backup`, `restore`, `gen-memtable` (the `gen-orm` / `update-orm` / `gen-dataservice` /
  `gen-param-array` generators: see the `repo` generators bullet above).
- VS Code extension 1.6.6 (BK-VSHOVER, B32 + B51): deferred hover -- the fast part answers at once with
  "computing...", the slow part follows and is cancellable (pre-1.52 engines answer whole); the markdown hover
  carries `Init:` and the `Set by:` writer list ("and N more" past the cap).
- "Disable rule" quick fix (BK-VSHOVER, B43): command `drag-lint.disableRule` asks for a reason and runs
  `rules disable`; disable actions sort last in the quick-fix list (a metric rule offers no line action, only the
  unit / project disable).
- `explain <rule-id>`: meaning, why it matters, example, default, fixable, suppress; text or `--json`; an unknown id
  lists the nearest ids and exits 2.
- New tests\autotest\run_dfm_grammar_corpus_ab.ps1: corpus A/B for the tree-sitter-dfm grammar.

## v1.51.2-alpha -- 2026-11-17

Hotfix release. No re-parse: extractor, resolver, grammar and rule counts unchanged.

### IDE plugin
- N5: closing RAD Studio with unsaved changes on the dock's Lint Options tab no longer asks "Save them now?" late
  and no longer flashes 5-6 IDE error boxes. 1.51.1 asked and saved from the frame's destructor, after the IDE had
  started freeing its services. At IDE shutdown the unsaved changes are now discarded without a prompt (one
  OutputDebugString line); Save on the tab (now "Save *" while unsaved) is the way to keep them. Reload still asks
  first. Decision in `DragLint.Plugin.UnsavedPolicy` (tests\UnsavedPolicyTests.dpr, 11 checks).
- RPT: the drag-lint > Reports menu items did nothing in the IDE (the click handler read the question from the sender Tag and returned silently). The question index is now bound at menu-build time; every click logs a Reports: line and every early stop logs or shows why. Tests: TReportClickTests (4), ReportTextTests 45/45.


## v1.51.1-alpha -- 2026-11-17

Bug-fix release (wave v1511, 25 lanes). 423 rules, 341 enabled by default, 125 with an auto-fix (unchanged; no
default flipped). One re-parse: extractor 1.39.0 -> 1.40.0-alpha, resolver 1.27.0 -> 1.28.0-alpha, index schema
25 -> 26 (additive). Grammar unchanged (tree-sitter-delphi13 v1.4.12).

### Upgrade notes
- Re-parse every index once (`index --project <X.dproj> --db <db> --rebuild`, libraries via
  `tools\reparse-libraries.ps1`): B26 / B07 change what is extracted, and only a re-resolve fills the new
  `ref_host_bindings` table (B10). A v25 index still opens (`SCHEMA_READ_MIN` 23).
- Review markers stamped by 1.51.1 (`allow`, the IDE / LSP quick fix) carry a v2 metric hash (Y4): an older engine
  (1.51.0 and before) reads them as `review-marker-stale`. Forward-only; markers stamped by 1.51.0 keep verifying.

### Index, extractor and resolver (one re-parse)
- B26: references for a pointer base type, a generic constraint, a generic method implementation header's class,
  the owner / arguments of `TBox<T>.TInner`, dotted or indexed property specifiers (property-spec root,
  record-field members) and the constant of a `message` / `dispid` directive (EXT).
- B10 / O13: a ref inside an include that several units include keeps one binding per host (`ref_host_bindings`,
  schema 26); `find-callers` reports it exact, `find-callers --resolved` and qualified `usages` list it under each
  declaration; a method body in a shared include binds its members per host. Fixes a 1.51.0 index FATAL (FOREIGN
  KEY constraint failed) when the hosts of a member / unit-var write in a shared include disagree (INC2).
- B02 / B04 / B06: library-first resolve of reads -- `Application` in a `.dpr` main block binds to
  `Vcl.Forms.Application`; a paren-less library call read binds as a call (call edge, purity and LIBFX see it); a
  member on a library function result or an inferred inline var gets its `external_target` (RES).
- B07: a UTF-8-BOM file with an invalid byte is read as CP1252 instead of dying with a FATAL EEncodingError, in
  `lint` and in the indexer (ENC).

### Rules -- false positives and misses fixed
- Y2 / Y3: `deep-nesting` counts CONTROL statements only (if, case, loops, with, try..except); an if-EXPRESSION and
  try..finally are not levels (AST).
- R8: `mutable-global-variable` skips the IDE form variable of a form unit (`frmX: TfrmX`, the `.dfm` root) (AST).
- B15: `hardcoded-absolute-path` ignores 2-char strings such as `'n:'`; the 5 `dl:ok` that hid it are gone (AST).
- B18a / B19 (`default-encoding-io` name match, `referenced-never-set` cast write) and B18b (`read-never-assigned`
  out / var argument): verified already fixed in 1.51.0, fixtures added (AST, PROJ).
- R1: `field-name-prefix` compares the prefix case-insensitively (`fFLDRID` passes; CLIENT 2140 -> 69). R4:
  `method-pascalcase` exempts Get/Set accessors named after a DB column with `_` and `*_TLB.pas` imports
  (742 -> 292) (NAMING).
- R2: `missing-doc` skips the Get<X> / Set<X> accessors of a documented property X in the same class, `override`
  methods and event handlers bound by the unit's own `.dfm` (CLIENT 11957 -> 5813). R7: a grouped
  `<param name="A, B">` is two names and anchors on the routine the comment precedes. B20 (DUnitX attribute
  argument read as a parameter) not reproducible on 1.51.0; regression assertion added (DOCLINT).
- B13: `division-by-zero-literal` is float-only (`div 0` / `mod 0` are dcc E2098). Y1 / R6: `large-magic-number`
  exempts case labels, enum ordinals in a type declaration, `dispid N`, array subscripts (`Params[3]`) and the
  first argument of `Reg(<int>, ..)` (YADF 97 -> 4, CLIENT 1186 -> 322). R3: `inherited-bare` exempts bare
  `inherited;` in Destroy / Assign / AssignTo and the `if not (X is T) then inherited else` fallback
  (CLIENT 486 -> 36). B12: the comment fixer's span clamp is defensive (no observable change) (SCM).
- R5: `uses-movable-to-implementation` no longer fires on a unit name that collides with another symbol
  (CLIENT 289 -> 147). T10: `datamodule-form-global` needs the library for TdxRibbonForm; stays OFF (PROJ).
- B14: `exception-escapes-thread` treats a `TTask.Run` whose ITask is `.Wait`ed / `WaitForAll`ed in the same
  routine as observed (THR).
- B08: `finalization-after-dependency` / `init-order-hazard` follow a call through a unit-level procedural
  variable. B05: `heavy-initialization` counts a paren-less method reference as a call only when it is bound as
  one (INIT).
- Y7: `unrelated-class-cast` is silent when either class chain is unresolved or under an `is` test of the same
  type. T01: one shared `TDfmNode` / `TDfmProp` (`DRagLint.V151.Dfm.Common`). T03: `form-object-without-field`
  skips TdxBar* / TdxLayout* objects with no name-reachable use. T04: `dataset-edit-without-post` skips an Edit
  whose dataset FIELD is posted in another routine of the class (parameters and locals are not matched)
  (V151F, V151F2).
- B24: `redundant-cast` reports `TcxCustomEditProperties(AProperties)` on a var parameter of that exact type (CAST).
- B22 (`component-default-mismatch`) verified already fixed; T05: `component-setter-without-invalidate` and
  `component-fixed-pixels` stay OFF (CMP).

### Performance
- SCM / BATFIX: `exclude_if_preceded_by` reads only the last 512 bytes of the enclosing routine for a pattern ending
  in `$` (the `large-magic-number` `dispid` exclusion made a 10000-line unit take 74 s to open; now 17 s).
- TLSPERF: `tls-verification-disabled` scans the handler structurally instead of a backtracking regex, and accepts
  more disabling forms; new phase-budget runner `run_v1511_lint_phase_budget.ps1` holds every rule phase to a budget.
- PERF2: `field-free-without-nil` builds one identifier index per scan instead of re-walking every routine body per
  candidate (was cubic); `dictionary-get-without-check` searches each dictionary name literally and anchors the
  pattern at each hit (~115 ms per name on a 1.1 MB unit before). Same findings, same order. `lint-all` on a large
  project: 3183 s vs > 5880 s for 1.51.0 at the same machine load.
### CLI
- B16: `lint-all --rule a,b` runs ONLY the named rules and derives no `--shared-db` peers (YADF copy: 1025.8 s ->
  13.6 s; the "silently []" note was not reproducible -- the time was the peer runs) (CLI).
- F1: `lint-all --db <copy>` on a DB the manifest does not register skips the dl:shared marker-peer pass (one
  stderr note) and resolves sibling DBs to same-named copies beside `--db`; a copy no longer opens the REAL sibling
  DBs. `--shared-db` still runs (CLI).
- F3: `index --resolve-only` on a DB resolved against a library, with no library store attached, warns that the
  external targets will be cleared (CLI).
- B03: `find-deadcode` no longer lists every used unit of a library project as dead (CLI).
- D01: `info` (text) prints the extractor, resolver and grammar-DLL lines again (1.51.0 printed only the ABI line).
  D02: the `index --project` / `index <dir>` Done line ends in `, parse-errors=N`. D03: an index that does not
  cover the asked path answers exit 2 "does not cover" (documented) (CLI, INT).
- R9: `rules --rule <id>[,<id>]` lists only those rules (unknown id: exit 2). R10: a single-file `lint --fix` notes
  that lint-all-only rules (review-marker-unused, ...) are not checked by it (CLI).
- T06 / CYC: `cycles --fix --hub-surface` runs recipe R3 through the compile gate (baseline build, write under
  backups, build after the edit, rollback, re-index + verify; cycle-fix/1 part r3, recipe hub-surface, refusal
  hub-surface-group-stays); `cycles --causes --format json --hub-surface` names the gated commands. The hub-surface
  default is not flipped (O11).
- T09: `lint --fix --apply` naming renames build EVERY owner project of the plan through the compile gate
  (`--project`, or the project of a DB at `<dir>\_D-RAG`); a `--db`-only run (the IDE form) is gated by the DB's
  project instead of being written unbuilt (RENAME).
- B01: `rename` decides a member on a hard-cast receiver `TEdit(x).Text` by the cast type (YADFOT
  `YADF.Tokens.TToken.Text`: 9 -> 0 receiver-untyped) (RENAME, EXT).
- B23: `SyncForwardHeaders` qualify-by-class was already fixed in 1.46 (cded68332); guard added (RENAME).
- B25: `narrow-param` and `redundant-cast` listen on the control channel on plan runs too; `shutdown --all` stops
  them (exit 1) (CAST).
- Y4: review markers survive an engine metric-algorithm change -- a routine whose text is unchanged is re-measured
  under the new algorithm instead of reported stale; growth under the same algorithm still re-opens it
  (`DRagLint.Lint.MarkerHash`, v2 hash) (MARK).
- Y9: `document --project` with a relative project path honours `excludeRoots` (vendored code is not written;
  `--document-third-party` stays the opt-in). Y10: a unit shared by several projects converges -- `--apply
  --reindex` no longer reads a stale parse cache, and the harvested summary of a dl:shared unit is kept in every
  project (YADF 3 projects x 2 rounds: 0 pending). B21 (orphan param tag whitespace) verified already fixed
  (DOCAPPLY).
- T07: `DRagLint.CLI.pas` split into 19 `DRagLint.CLI.<Family>.pas` units (41008 -> 29113 lines, back under the
  indexer's 2048 KB limit); `--help` and `rules --json` byte-identical (SPLIT).

### IDE plugin
- B-OWN1: the Options page button reads "Edit lint rules..." (no hard-coded rule count). B-OWN2: the Lint Options
  tab updates the enabled count on every toggle, shows "(unsaved)" and a bold "Save *" until saved, and asks before
  closing with unsaved changes. H06: the plugin log folder follows `DRAGLINT_PLUGIN_LOG_DIR` (PLUG).

### Tests, tools and docs
- H01 / H06: leaking guards remove their work dirs and use a private plugin log dir; battery-level temp growth
  guard. H02: `run_docs_sync_guard.ps1` without `-Exe` fails on a stale tree instead of reading an old exe.
  H03 / H04: cyclefix_b1 / cyclefix_c1 cleanup and output-dir fixes (HYG).
- U1 / T11: `tools\draglint-usage-append.cjs` (one validating writer for the usage log) and the report's
  malformed-row classes; guard `run_usage_log_contract_guard.ps1` (TOOLS).
- featuregen: the subcommand harvest reads every `src\cli\DRagLint.CLI*.pas` unit (after T07 it missed
  `export` / `workspace` subcommands) (INT).
- Q1 (VS Code quick fix returns a WorkspaceEdit) and T09 LSP part verified, no change (LSP). B09 / B11 / T12
  verified closed, B17 not reproduced, T08 explained (VERIFY). T02 noise audit of 11 high-volume rules (NOISE).
- D04: `Core.Model` records grammar v1.4.12 as current (1.39.0 entry). D06: `HelpText.pas` carries the GENERATED
  banner. D07: no featuregen docs-check allow row matches nothing.

### Not in 1.51.1 (moved to 1.51.2)
- B27: the grammar still accepts `Inline` / `Library` as identifiers (tree-sitter session, low).
- `index --resolve-only` on a DB copy without a library store still clears `external_target` (now warned, F3).

## v1.51.0-alpha -- 2026-11-15

Wave v151 (39 lanes). 423 rules (was 317): 341 enabled by default (was 263), 125 with an auto-fix (was 113),
310 built-in and 113 external `.scm`. One re-parse: extractor 1.38.0 -> 1.39.0-alpha, resolver 1.26.0 -> 1.27.0-alpha.

### Breaking
- `lint --fix --apply` is compile-gated by default: the fixed unit is rebuilt and the edit rolled back when dcc
  reports a new error; every compiler message is reported and new warnings / hints are diffed (GATE).
- 106 new rules, 80 of them ON by default: lint-all counts rise on existing projects. `rules\compliance.json`
  labels the new security and bug rules with CWE ids (`weak` where the mapping is approximate).

### Index, extractor and resolver (one re-parse)
- grammar tree-sitter-delphi13 v1.4.12: declStringCodePage and classBodyOrphan shapes are extracted (GR11).
- Interface GUID literals are stored (symbols.signature), the `noreturn` directive is read, a Spring DI
  Register call no longer leaves an unresolved fact (EXT).
- Code includes: method bodies inside an include are symbols; refs inside an include bind in the host scope,
  once per host, and are kept only when every host agrees; forward type refs bind the completing declaration (INC).
- Purity and effect summaries follow calls into library units (LIBFX; `DRAGLINT_LIBRARY_EFFECTS=0` opts out);
  heavy-initialization follows library call bindings and heavy library types (HEAVYLIB).
- A project index keeps every closure unit (`--exclude-under` limits library walks only) and reports unlisted
  units at index time; `unit-not-in-dpr` sees dfm classes, qualified uses and by-name class lookups (EXCL).

### New lint rules (by lane; `rules\README.md` lists all 106)
- Threads: anonymous-thread-not-started, synchronize-in-destructor, thread-loop-without-terminated,
  thread-use-after-free-on-terminate, threadvar-managed, queue-nil-in-package (THR-A); parallel-for-shared-write,
  thread-unsafe-increment, blocking-call-in-main-thread, task-exception-unobserved (THR-B).
- Memory and strings: pchar-of-temporary, createprocess-readonly-commandline, raw-memory-leak, handle-leak,
  managed-type-raw-memory, char-count-as-bytes, char-to-pchar, first-char-address (MEM); seven RTL string / path /
  conversion rules (RTL-STR); six collection / RTL rules incl. dictionary-get-without-check and
  random-without-randomize (RTL-COLL).
- Types and ownership: unrelated-class-cast, self-as-interface-in-constructor, destructor-not-nil-safe,
  field-free-without-nil, field-ownership-unclear (TYP); ten OO rules incl. equals-without-gethashcode and a
  cross-unit duplicate-interface-guid (OO); nine exception / inherited-call rules (EXC).
- Forms and components: nine form-vs-.dfm rules (DFM-A), six .dfm data-binding rules (DFM-B), nine component /
  OTA rules (CMP), three dataset / transaction rules (DS).
- Whole program and text: seven app-level rules incl. tls-verification-disabled and weak-cipher (APP); six raw-text
  rules incl. bidi-control and invisible-char (TXT); eleven style / loop rules (STY).

### Widened rules and fixes
- Flow: used-before-assignment, overwrite-before-read, write-only-local, object-leak and double-free read more
  shapes (WID-FLOW); magic-literal, division-by-zero-literal, repeated-else-if-condition, ui-access-in-thread,
  missing-inherited-ctor/-dtor and interface-object-mixing read more constructs (WID-AST); seven built-in rules
  widened, three with new autofixes (WID-SCM); loop-condition-invariant, begin-end-pair-not-in-finally,
  constant-index-out-of-range (WID-CF); unused-global covers implementation-only routines (WID-PROJ).
- empty-on-handler accepts comments after `do`; review-marker-malformed names an unknown rule id with a
  did-you-mean (RMU). rtti-unavailable gains two generic sub-kinds (RTTI2).
- Nine new fixers (FIX-OLD), incl. repeated-else-if-condition, unused-global and the with-statement family
  routed to the proven unwith.

### Refactoring and CLI
- `extract-interface --retype-consumer` (REPARENT); form and component rename through rename-symbol (DFMREN);
  `cycles --plan` uses the hub surface by default (`--no-hub-surface`), hub apply proven on a Loader copy (I10);
  narrow-param and finalization-order proofs (NARROW, FINPROOF).
- `serve` opens the project DB plus every library section and every explicit `--db` (SERVE).
- Every dcc message is kept and passed through under its own code (`query hints`, LSP `source: "dcc"`);
  wiki page compiler-messages (DOC-DCC).
## v1.50.0-alpha -- 2026-11-13

Everything since v1.46.0-alpha (2026-11-07): waves 147, 148, 149, 151 and 152, released together as 1.50.0-alpha (owner ruling 2026-11-11; the unreleased 1.47.0 / 1.48.0 / 1.49.0 sections are folded in here). Versions: extractor -> 1.34.0 (147) -> 1.35.0 (149) -> 1.36.0-alpha (151); resolver -> 1.22.0 (147) -> 1.23.0 (149) -> 1.24.0-alpha (151); index SCHEMA_VERSION 23 -> 25 at 151 (two additive tables; SCHEMA_READ_MIN stays 23; 147's refs.external_kind and 149's file_includes / dfm_objects / pp_regions are additive without a schema bump). ONE re-parse of every DB after the deploy. Grammar v1.4.4 + v1.4.5 + v1.4.7, tree-sitter-dfm 1.2.0.

### Breaking
- Platform default (owner ruling a3, L-C20): the project file's active platform decides; a project that names none (Delphi 7, 2007..XE .dproj, a folder index) is Win32, no longer Win64. Applies to `index --project`, `index --all` project sections and `cycles --fix` (build platform, child runs, JSON). A marker-less .dproj with a delphilsp.json takes the platform that file names. Upgrade note: Win32 / older-Delphi / folder DBs re-parse once more on the first index after upgrading (fingerprint plat=win64 -> win32). Related: DL issue #13 (older-Delphi library path).
- Lint: `ui-access-in-thread-typed` is ON by default (owner ruling a9): the default-ON count is 262 (was 261) and lint-all counts on projects with TThread descendants rise; an Execute whose TThread class nothing in the project constructs is reported as a hint labelled '(class never constructed)'.
- Autodoc / hover: a property or field with resolved uses is documented with 'Used in: Routine (file.pas) [r|w|rw]' (one entry per routine, read/write folded, default ON by owner ruling) instead of the name-matched 'Used by:'; hover (md, json, IDE, LSP) shows the same line. The next `document --apply` rewrites those blocks.

### Index and extractor
- Added: `dfm_properties` -- every text .dfm stores all its property assignments (names, decoded values, kinds,
  nesting, positions) from the same parse that writes dfm_objects.
- Added: `comment_facts` -- every comment with offsets, kind and anchor; parity with the DocInsight / dl:ok / dl:bk
  scanners proven on 504 engine units (0 differences).
- Added: `info`: an index records the tree-sitter DLLs it was parsed with; `info` reports grammar_dlls_stored / _loaded /
  _differ (text: a `grammar: DIFFERS` block); remedy `index --rebuild`.
- Added: `graph --format json|html` and `query --text --source md`: the Markdown beside a project file is indexed as text nodes (headings, paragraphs, list items) and linked by backticked names to the units that declare them (E-PARITY-GRAPHIFY).
- Index: new additive tables file_includes, dfm_objects, pp_regions (written per file from extractor 1.35; schema version unchanged at 23; docs\wiki\Index-DB-Schema.md).
- Index schema: refs.external_kind (indirect | intrinsic), additive (Migrate ALTER on open, no schema bump; older engines ignore it).
- index: a member read through a dereferenced call result -- `F()^.M`, `G(1, 2)^.N`, `PRec(P)^.K` -- now has its member-access ref (find-callers, ref_types, unused-public-symbol see it).
- index: a generic type on the right of `is` (`X is TList<Integer>`) records its type uses again (grammar 1.4.5 spells it as a type node).
- A uses list written as an include (entries and ';' in the .inc) now yields its uses edges; the host no longer loses the section after it (cycles/deps see the edge).
- dfm extractor: a non-ASCII letter inside object Name: TType no longer truncates the stored symbol to its ASCII prefix (tree-sitter-dfm 1.2.0: Unicode identifiers); convert-apply --only finds such blocks (148 CV NEXT-BUMP). Fixtures tests\fixtures\dfm-nonascii, guard run_dfm_nonascii_identifier.ps1.
- Every reader announces a never-completed index; auto-create's reindex failure names its own verb; library marker refreshed while bound.
- auto-create: a project index whose build did not finish (10-minute limit) is reported as INCOMPLETE with the command that finishes it. index: a heartbeat line that raises no longer ends the heartbeat; while a resolve stream counts its rows the heartbeat names that stream.
- index: a project that names no platform takes the manifest's explicit `defaultPlatform` before the Win32 fallback (preprocessing and the library pick agree).
- Fixed: index: `--library-db` naming a library index at an older schema is skipped with a note instead of crashing the calls stage (access violation in TDataSet.GetActive).
- DRAGLINT_PP_TRACE: 1/true/yes writes %TEMP%\drag-lint-pp-trace.log, any other value is the trace file path.
- Fixed: DRAGLINT_PP_TRACE=1 no longer creates a file named `1` in the current directory.
- Fixed: the index stores and returns string values as written -- FireDAC's StrsTrim default trimmed trailing spaces (a .dfm `Caption = 'OGP  '` was stored as 'OGP'; menu-tree --with-dfm table and text paths now agree). Extraction change: needs the re-parse. (152b ST O5)
- Removed the unused ISymbolStore.GetFileIncludes reader; the file_includes table is still written and queryable with `drag-lint sql`. (152b ST O16c)
- Measured, not landed: a refs position index (file_id, start_line, start_col) grew the CLIENT index by 3.49 % (rule: <= 3 %); schema stays 25. (152b ST O16b)
- index: a uses-fragment include (every `{$I}` site of it stands in a uses list) is no longer counted as a parse error -- no DIAG line, no per-file error count, not in `parse-errors=`; `lint <file>` drops parser-error / syntax-error on it too (152c RINC).
- Extractor 1.38.0-alpha (one re-parse with the release; 1.37 was never deployed): a bare paramless routine header after a type section in an include file is now indexed as a symbol (152c RINC2).
- index: a uses-list fragment include's parse-error verdict no longer depends on the order a folder walk reads files (a fragment read before its host is not reported; one that a later unit includes as code is) (152c RINC2).

### Resolver
- Added: DRAGLINT_PROFILE_CALLS=1 prints a per-sub-pass timing table of the resolve calls stage on stderr (off = no cost).
- Added: DRAGLINT_NO_SCOPED_RECEIVER_CLOSURE=1 switches off the receiver-side closure of the scoped resolve pass.
- Resolver/extractor: unit-uses resolution gains rule C (bind to a header-recovered row by exact name).
- Resolve calls stage ~21 % faster (CLIENT resolve-only 150 s -> 111 s): uses lists cached per declaring file, refs
  read once per file for argument uses; output identical.
- Resolver: a 1-file reindex with a library attached runs the SCOPED calls pass when the library is unchanged and no type name moved (was always whole DB; 305 of 359 s on OM's run).
- Resolver: a bare, Self.-qualified or with-scoped write of a property or field records its use (member_accesses mode write, plus the setter call edge), so `find-callers --name SetX --resolved` lists `X := v` inside the class and in with bodies.
- Resolver: a project class helper on a library type binds its methods (`LIni.ReadBoolean` -> TMemIniFileHelper.ReadBoolean); helper target names compare case-insensitively. Methods of a library helper on a built-in type bind (`S.Split` -> TStringHelper.Split, `B.ToString`, `S.Trim.LastIndexOf`). Dotted calls in a program's main block (`Application.Run` in the .dpr) reach the library. A generic project alias (`TAccountList = TList<TAccountInfo>`) binds library members through its declared type; a same-member answer over several candidates ignores units the file does not use. Micronite2027 receiver residue 884 -> 538, targets moved 0.
- Resolver: calls through an event property or procedural field (`V.OnColumnSizeChanged(V, nil)`) bind to the property, marked indirect (refs.external_kind); find-callers on the property lists the firing sites (mode event).
- Resolver: dynamic-array constructors (`TBytes.Create`, `TArray<Integer>.Create`) bind to the built-in `System.@intrinsic.DynArray.Create` (mode built-in; context labels it built-in).
- Resolver: a class with a forward declaration (`TFoo = class;`) types its receivers -- member access through a global of such a class binds (Loader2025: 1664 refs through the hub global).
- Resolver: `with H do Names().X` types through the with member; a type-named call inside a with scope that may be a member is no longer written as a cast.
- Resolver: selector chains step parameterless methods (`H.Get.Items[0].X`), call heads (`F()[0].X`), class-level var heads; `TFoo.Create.Run` binds; IReadOnlyDictionary subscripts; `var X := Default(T)` is typed; a .dpr main block types used-unit vars; a bare `Free` in a parentless class binds TObject.Free.
- Resolver: a bare library call (IntToStr, FreeAndNil, UpperCase) is decided on the calling unit's own uses, not the program file's -- the EurekaLog units an ORM3 .dpr lists made them ambiguous everywhere (CLIENT: +344 external targets, IntToStr 0 -> 155).
- Resolver: a library type tie is decided on the calling unit's own uses too.
- Resolver: `FW.Lost.Run`, Lost a member of unknown type, no longer binds to an unrelated class named Lost.
- Resolver: a type mention two used units declare follows Delphi's uses order (last listed wins; implementation uses after interface uses).
- Resolver: unit- and class-level vars, consts and enum values get use edges (member_accesses read / write).
- Fixed: Resolver: same-arity overloads that differ only by a class / class-reference parameter (System.TypInfo
  FindPropInfo) are told apart; all 35 library calls now bind certain.
- Fixed: Resolver: a bare call inside a .dpr routine no longer records the program as its receiver type; a generic
  constraint name no longer shadows a real type of the same name.
- Docs: refs.symbol_id is NULL for an ambiguous edge by design; interface dispatch is one edge to the interface method (derive the kind from the target's parent).
- Resolver 1.26.0-alpha: a ref to a type, routine, const or var declared in a code include of a used unit now binds to that declaration (as a member of the host unit; interface includes are visible to users, implementation includes are not). Remedy rides the 1.37.0 re-parse (152c RINC).
- Resolver: a unit's own refs to a type, routine, const or var declared in one of its implementation-section includes now bind to that declaration; units that use it still do not see them (152c RINC2).

### Lint
- Added: New rule `quit-from-thread` (OFF by default): PostQuitMessage / Application.Terminate / Halt / ExitProcess in TThread.Execute or a thread-start lambda, outside Synchronize/Queue; a class never constructed is a hint.
- Added: `lint` / `lint-all` / `lint-project` / `check-ast --fix --apply --compile-gate` (opt-in, + `--project` / `--platform` / `--rsvars` / `--build-timeout`): a build-gated, all-or-nothing write with rollback.
- Added: `lint --rule` takes a comma list.
- `lint --fix --apply`: naming renames are written through the compile gate whenever --project names a .dproj (no --compile-gate needed); stderr says so. `extract-interface` / `lazy-init --apply` listen on the control channel: shutdown --db / Cancel stop the build and roll back (exit 1).
- `lint-all`: without --output or --project the report file is written in the current directory, not beside the database. An unknown `--rule` id is refused (exit 2) instead of a silent empty report.
- lint --fix redundant-cast reads EVERY library section of the platform in the manifest, not only the first; an
  engine with no drag-lint.json beside it says so (NOTE).
- Lint: the taint note on an empty data_flows table names both possible causes instead of one wrong one; LSP completion percent-encodes the file:/// URIs it builds (space, #); LSP.Server still builds two raw URIs (row for 148).
- Fixed: redundant-cast: a cast to a library class (one distinct qualified name) or of a string-returning call to string is identity by name when the type is not in the project index (149 RT item 2).
- Fixed: lint: is-always-true and is-never-true see a qualified type after `is` again (`X is Unit.TFoo`) -- grammar 1.4.5 spells it as a type node and the reader knew only the expression form.
- Fixed: lint: constant-condition reports `if True then .. else ..` / `if False then .. else ..` (the else form was never matched).
- Fixed: `lint-all`: review-marker-unused / -stale on a dl:shared unit resolves the owning project DBs from the manifest when no --shared-db is given (149 RT item 6).
- Fixed: Lint false positives: for-bound-modified-in-body / loop-condition-invariant (a `with` in the loop body is not a modification of the loop variable); concat-in-loop (a variable initialised from a numeric literal is numeric); unused-unit-in-uses (a unit needed only for an inline property accessor, FireDAC.Stan.Param); shared-marker-legacy-shape (prose with several words after the tag); unsafe-typecast-without-is recognises lower-case-prefixed class names (TcxFoo, TfrmFoo); compiler-magic-comments' message names the `raise ENotImplemented` form.
- Fixed: lint: deep-nesting counts grammar v1.4.4's statement `ifElse` node (PR #2 moved a statement if-with-else off `exprIf`); without it a trailing else scored the nest ZERO again (run_deep_nesting_else_forms).
- Fixed: lint: enum-read-inside-with reports a with-target that is a unit-level function result (`with GetObj do`), the residual the resolver still binds to the enum value after the same-named-type tie-break.
- Fixed: lint-all, lint-project and check-ast refuse `--compile-gate` without `--fix` (exit 2) instead of ignoring it; `manifest migrate --dry-run` and `bookmarks-strip / bookmarks-restore --format json` are documented.
- perf: lint-all and lint <file> no longer run the OFF out-arg / by-value data-flow passes (local-only-out-arg, dead-store-before-out-arg, by-value-arg-before-assignment) unless one of them is enabled; about 60 s off a 164 MB lint-all. The larger 1.46 regression (unit-missing-from-uses bound-ref path, +100 s) is named and left for 1.48.
- Added: new rule `rtti-unavailable` (OFF by default; `--rule` / `--enable rtti-unavailable`): declarations that lose classic or extended RTTI -- enums whose explicit ordinals are not contiguous from 0 (no type info, E2134) and published properties of such types, published record properties (info when DefineProperties streams them), `{$RTTI EXPLICIT}` sets without vcPublic / vcPublished, `{$M-}` / `{$TYPEINFO OFF}` over published classes, `{$WEAKLINKRTTI ON}` in component units, published sections without TPersistent ancestry or `{$M+}`. CLIENT sample 24/24 true positives. (152b RTTI)
- Fixed: `default-encoding-io` matches the callee by its dotted name segments, not a substring -- `SetCurrentStreamWriter(nil)` no longer fires. (152b DC)
- Fixed: `read-never-assigned` counts a field passed to an `out` / `var` parameter of a procedural-type callee (a parameter, field or variable typed `reference to function(out ..)` / `procedure(var ..) of object`) as a write. (152b DC)
- Fixed: `referenced-never-set` credits a write through a hard cast to the field's class, `TGreet(LOld).FReplaced := True`, from any routine of the unit. (152b DC)
- Fixed: object-leak and field-created-not-freed no longer report an object handed on through an Automation named argument `Foo(Name := Obj)`, and the fixer no longer proposes FreeAndNil for such a field; a name used only as the argument label is no longer taken as handing the object on. (152b GF1)
- Fixed: magic-literal no longer flags the ordinal in `external Lib index N`; unconditional-recursion, inlay hints and element reads see a call inside an Automation named argument value. (152b GF1)
- Fixed: doc-drift no longer reads a DUnitX / attribute argument (`[Test] [Ignore('text')]` above a parameterless method) as a signature parameter; `document --apply` orphan-param handling is pinned by a guard. (152b DOC)
- Fixed: a `dl:ok empty-on-handler` marker written between `do` and `;` of an empty handler is no longer reported review-marker-unused (the marker comment itself silences the rule). (152b CLI)
- Lint: new rule `cycle-edge-in-include` (project-wide, lint-all, ON by default: 317 rules, 263 ON): a uses entry or declaration a uses cycle runs through that is written in a `{$I}` include, so no cycles editor can cut it there (152c INCR).
- lint-all: a uses-fragment include (every `{$I}` site of it stands in a uses list) no longer reports `parser-error` / `syntax-error`; an include with a real syntax error included as code still does (152c INCR).
- Lint `unused-unit-in-uses`: a symbol declared in an include of the used unit counts as that unit's, so its uses entry is no longer reported unused (152c INCR).
- Lint `init-order-hazard`: also follows a unit-level variable declared in a used unit and assigned in an initialization (the pointer `cycles --fix` writes into a leaf), so a later uses change that reverses a proved order is reported (152c CYC3).

### Cycles
- Added: `cycles --hub` (read-only): names per group the hub units whose removal leaves the rest acyclic, with the uses edges, reference weights and surfaces on each side, whether cutting one side alone breaks the group, and the dead uses inside it; JSON adds hubs[] and zero_ref_edges. Spec 2026-11-08-hub-scc-phased.md (fabcyc case 18, phases P1-P6).
- Added: cycles --plan --hub-surface: the hub's free routines a spoke still calls go through R1 pointers in <Hub>.Hub; ancestor
  members (frmMain.Invalidate) typed from the platform library; Loader's 78-unit hub group: 76/76 edges, group breaks.
- Added: cycles --plan --hub-surface is now the full playbook with R3 (+ the --hub block) in place of Part A for a hub-shaped
  group; --causes --format json --hub-surface returns R3's fix object (part r3) without running the planner.
- Added: cycles --plan --hub-surface (P4): `Assigned(frmMain)` becomes `Assigned(MainHub)`, any other bare use `MainHubAsForm`
  (nil-safe, over a new `AsForm` property typed with the form's library class); `with frmMain do` refuses with-member.
- Added: cycles --plan / --fix: a protected or private `override` no longer blocks the constructor inversion (149-CY-10).
- Added: cycles --plan / --fix: a metaclass `TXClass = class of TX` moves into the leaf together with its class (149-CY-7).
- Added: cycles --plan / --fix: an edge that reaches several classes by hard casts `TX(X).M` (no is/as) is cut with one
  interface per class (149-CY-12).
- Added: cycles --plan / --fix: `X as TX` on a receiver of unknown static type goes through the As<Surface> helper instead of
  refusing receiver-unknown; a hard cast under an EInvalidCast handler is planned with a stated behaviour change.
- Added: cycles --plan / --fix: a uses entry inside an {$IFDEF} region that would MOVE to the other section refuses
  `directive` with the reason (1.48 moved it unguarded).
- Added: `cycles --fix / --plan`: a uses entry inside a single-branch {$IFDEF} region is removed together with its guard when every entry of the region goes (was: refused directive); a consumer that handles EInvalidCast and casts with an unguarded `as` is cut through a helper As<Surface>(X) that raises EInvalidCast as the class cast did (was: refused exception-semantics). DRAGLINT_CYCLE_TIMING=1 prints the planner's stage times on stderr.
- Added (from wave 146 branches): `cycles --plan/--fix --ctor-wide` (wider constructor inversion, off by default, r4).
- `cycles --plan` / `--causes --format json`: without --library-db the platform library is the one of the build platform (--platform, else the project's active platform, else Win32), no longer always win64. A moved line naming another unit of the cycle qualified refuses coupling-remains in the plan instead of failing the compile gate.
- `cycles --fix --unit` accepts a dotted unit name (Wide.Worker); `--part all` no longer fails on a group whose first unit is dotted. A new unit next to a form/data module listed with children in the .dproj is a self-closing DCCReference after the element, so the compile gate no longer rolls it back. Constructor inversion (default path) refuses to pull a published field into the base class; a dotted uses entry or a multi-line comment naming the slot no longer refuses.
- cycles --plan / --fix: a call from the consumer's initialization section is no longer refused `init-order` when the program's uses order proves the declaring unit initializes first (3+-unit cycles; every program of the index, with and without the cut, no conditional or include-borne uses entry on the deciding files); the plan prints the proof line and `--causes --format json` adds `fix.edges[].init_order`. A two-unit cycle stays refused and says why ("whatever the .dpr order"); every other init-order refusal names its reason (152c CYC3).
- cycles --plan / --fix: base-class refusals that no engine will cut say why -- `var` / `out` parameter (E2033), function result (retyping the callers), generic type argument (E2010); a ref-counted ancestor is named on top (152c CYC3).
- cycles --plan / --fix: include-aware -- a symbol declared in an include of a unit, and a reference written in an include of a unit, count for that unit: the plan names them with the include and its `{$I}` site, keeps the uses entry they need (it used to plan "remove" and print "could not resolve the symbol"), and refuses a cut that would edit the include: new refusal kinds `declaration-in-include` and `reference-in-include` (152c CYC3).
- cycles --plan: a metaclass hand-over whose init order is proved no longer claims the consumer's initialization makes none of the calls; it prints the proof line. The edge list and `Fix it` label it `metaclass hand-over` (was `routine-call inversion`); the JSON `recipe` id stays `routine-inversion` (152c CYC3, INT3b).

### Other verbs
- Added: `uses-recover` (new verb): recovers the uses edges of units that ship without source from the vendor's C++Builder .hpp headers, follows sourceless targets, and with --map (dcc -GS/-GD) says which the linker pulled in and which linked units no header explains. Read-only; never reads a .dcu.
- Added: uses-recover --apply: stores the units recovered from vendor .hpp headers in the project index (one files row per
  header, language 'hpp'; its includes as interface unit_uses rows) and binds the project's uses rows to them, so
  cycles, impact and the uses graph see past a compiled-only library. Idempotent; a re-index keeps the binding (an
  indexed .pas of the same name always wins). Off unless --apply.
- Added: uses-recover --project <x.dproj>: resolves unit aliases (DCC_UnitAlias + Delphi defaults such as WinProcs/WinTypes
  = Winapi.Windows) before classifying used units; json aliases[].
- Added: `bookmarks-strip` / `bookmarks-restore` (new verbs): strip `// dl:bk` comment anchors into a sidecar and restore them byte-identical (anchor-text relocation on an edited file; dry run without --apply).
- Added: `lazy-init --defer` (phase 2): the run-once routine is called on first use from every routine that touches what the section writes; the section no longer calls it; finalization runs only if the work ran. Opt-in, one `--unit`; six new named refusals.
- Added (from wave 146 branches): new verbs `extract-interface` and `lazy-init` (first phase; plan by default, --apply through the compile gate, g3); new verb `arch-diagram` (one self-contained HTML layer diagram of the units by folder, x3). Specs: FPC grammar fork (x1), receiver-undecidable calls (x4).
- Added: `convert-apply --only-type Type1,Type2`: converts every instance of those bare #convert From types (nested and inline too); exclusive with `--only` (exit 2); unmatched types in only_unmatched[]; info capability `only_type`.
- Added: `graph --format html` draws the Markdown text layer: a note box per text node, dashed edges to the unit each backticked name resolves to, a legend and a "Show text nodes" checkbox (on; absent when the index has no Markdown).
- `convert-apply`: the trailing units of a '#convert A -> B, U1, U2' line are added to the unit's uses clause (they were parsed and ignored). `convert-validate`: a raw 'A -> B' line draws a warning that convert-apply does not execute it (exit code unchanged).
- `convert-apply` reads the sibling .dfm at its own encoding (UTF-8 / UTF-16 BOM) for the --only name match instead of the ANSI page.
- forms-csv reads .dfm caption, action and shown-on-create from dfm_properties when current (DRAGLINT_NO_FILE_FACTS=1
  forces the text read); output byte-identical.
- `rename --kind param`: a nested routine's own same-named local, const or type is no longer renamed with the outer local. `narrow-param`: a member write p.m:= v counts as a use of m; new refusal generic-ancestor.
- Rename: A[i] through a default or indexed property, and through a TObjectList<T> descendant, binds to the element type's member, so rename moves those reads; an indexed property records 'indexed' / 'indexed default' in symbols.directives; with two same-named types in scope Delphi's tie-break decides (unit qualifier, own unit, last used unit; split uses sections still decline); a member read on a library-typed receiver (e.g. TStringList) no longer refuses the plan.
- Fixed: `rename --kind param` / the proof forms accept a routine-local's tokens in an inactive {$IFDEF} branch (same symbol by scope); `quit-from-thread` follows a quit reached through a called routine; `extract-interface --reparent-interfaced=norefcount` re-parents onto TSingletonImplementation; doc-drift matches a library raise through its ancestor (149 RT items 1, 3, 4, 5).
- sql: `--json` reports `total_rows` and `row_limit` beside `truncated`; a truncated JSON / --output answer prints a NOTE on stderr; `--limit 0` prints every row; `--output` without `--limit` writes every row. (152b CLI O8)
- --help: new "Environment variables" section listing every DRAGLINT_* variable from one table, guarded against drift. (152b CLI O3)
- Fixed: index --project --exclude-under: a forward-slash or relative root now drops the closure units under it (only the backslash absolute form matched before). (152b CLI / W144 R16)
- Fixed: document --apply no longer refuses an attributed routine (`[Test] procedure P;`) in the anchor check, and its stale-anchor retry clears the doc-facts memos after reopening the store. (152b CLI, DF handovers)

### Autodoc, hover and exception facts
- Added: Editor exception facts, ON by default: hovering a routine shows 'Raises: EFoo (bound), EBar (spelled)' (LSP hover + the IDE popup), the LSP code lens adds 'raises N types, handles M types' on routine headers, and MCP gains get_exception_facts (18 tools); `lsp --no-exception-facts` switches the hover line and lens off. exception-facts --target is about 3x faster (indexed routine lookup).
- Added: Autodoc / hover: a property getter or setter keeps 'Called from:' and adds 'Used in (via property X): Routine (file.pas) [r|w|rw]' -- the property accesses that ran it; 'Used in:' on a property or field also lists the resolved uses recorded in extra --db indexes.
- Added: hover (CLI, LSP, hoverBundle): 'Used in:' / 'Used in (via property X):' include uses from the other
  project DBs (non-library) that hold the unit.
- Added: document / doc-drift: 'Used in (via property X):' lines are merged and project-tagged on shared units.
- `doc-drift`: a bare call into the library is answered only by a unit the calling file uses; a virtual library member reached through its base also counts its overrides. `document --apply`: a block whose capped `Calls:` list ends "(+N more)" is no longer REFUSED as naming an unseen unit.
- Fixed: `Owns returned:` no longer depends on index order for a function returning a cross-unit class whose name does not
  start with T/I (now consistently omitted).
- Fixed: `Owns returned:` is shown for a function returning a class declared in another unit even when its name does not start with T/I, and never for HWND / DWORD-like value aliases; the reference-type check runs when the facts are read, so it does not depend on index order. Needs the re-parse (extractor change). (152b DF O7)
- Fixed: doc facts read the declaration line past leading attributes, so an attribute argument is no longer part of the signature. (152b DF)
- Fixed: `document --unit` / `--qname` no longer builds exception and call facts from a callee file rewritten since it was indexed (e.g. by an earlier `document --unit X --apply`, no reindex between): the callee's indexed line range covered other text, so tags cited the wrong routines or dropped the right one. The run is now REFUSED (exit 1, nothing written) naming the changed file(s) and the reindex command; the documented file's own staleness keeps the reindex-and-retry.
- Fixed: `document --unit A --unit B` documented only B and exited 0 (a second `--unit` replaced the first in silence); a second, different `--unit` is now refused, exit 2, naming both -- one unit per run, reindex between runs that `--apply`. (152b DOCU2)
- Fixed: when `document` finds its own file changed under the index (ruling D-2: reindex and retry once) and no `--project` was given, it reindexed the unit's FOLDER -- a folder walk into a project index, which the index verb refuses, so the retry always failed ("the reindex FAILED", exit 1). It now reindexes that one file. (152b DOCU2)
- Fixed: the `doc-drift` lint rule no longer reports `<exception cref>` / facts-block drift (nor `--fix` rewrites the block) from a callee file changed since it was indexed, whose indexed line range covers other text; those findings are skipped and stderr names the changed file(s) and the reindex command. (152b DOCU2)
- Faster: the `Covered by:` walk prepares each store query once and memoizes symbol rows and the TTestCase verdict per run: CLIENT 4.8-4.9 -> 1.3-1.7 ms per hover, hover text identical 199/199. (152b DF O6)

### Language server, IDE plugin and VS Code
- Added: LSP: draglint/callerCounts carries the exception lens titles (`exceptions`), for the RAD Studio lens.
- Added: LSP/VS Code: clicking the exception lens lists the routine's raise/handler sites (executeCommand
  draglint.exceptionFacts) in a quick pick and jumps to the one picked.
- Added: LSP: a .dproj without a platform marker takes the manifest defaultPlatform, else Win32 (as index).
- Added: plugin: the RAD Studio code lens shows the exception summary beside the caller count, e.g.
  `[1 caller] [raises 2 types, handles 1 type]` (needs the 1.49 engine; older engines unchanged).
- Added: IDE plugin: with DRAGLINT_LAYOUT=v2 (or DRAGLINT_MANIFEST) the plugin reads and writes the same drag-lint.json as the engine (installed layout v2, phase 3; off by default). Find Usages shows "Raised at" / "Handled at" groups for exception classes.
- Added: IDE: new drag-lint > Bookmarks submenu -- list, go to, strip (into a per-user sidecar) and restore the `// dl:bk` anchors of the current unit. The form designer's right-click menu has drag-lint: Convert Selected Component(s)... and drag-lint: Convert All of This Type on the Form....
- Added: VS Code: the DL project/platform status item is hidden while a non-Delphi file is active.
- Added: Release script installs the VS Code extension vsix into every profile (`-NoProfileInstall` skips it); new
  installed-extension guard.
- LSP hover about a third faster (CLIENT 70.6 -> 49.0 ms, documented routines 149 -> 96 ms) with byte-identical text.
- LSP: WorkspaceEdit URIs follow the client's drive form (VS Code c%3A); uses-on-save removal edits are percent-encoded; a project file created while the server runs is found without restart. lint / LSP: a .dproj naming no platform is preprocessed as Win32 (ruling a3), as index does. Clearer `index --resolve-only` scope error.
- IDE: while the conversion editor is open, the plugin's own reindex and lint-all jobs on that project's index wait in the queue and run when it closes. Rename Symbol's Preview leaves Apply disabled when occurrences are not proved, and says how many.
- Fixed: The language server drops its per-store doc-facts memos whenever it opens a store.
- Fixed: IDE plugin: Find Usages no longer sticks at "(searching...)" when the language server stops mid-question; with no engine found the language server is not spawned off PATH (one "drag-lint.exe not found" note); Rename Symbol reads the typeat answer even when the engine prints a note after the JSON; a save-reindex refused by the index lock says "the next save retries".
- Fixed: IDE plugin: version literals read v1.47.0-alpha (Editor PLUGIN_VERSION, Usages form).

### Manifest and installed layout
- Added: `manifest migrate [--apply] [--json]`: one-time move of the exe-side drag-lint.json to %APPDATA%\drag-lint (installed layout v2, phase 2; off by default); it renames, never deletes, and DBs stay put. Layout v2 (DRAGLINT_LAYOUT=v2): %VAR% expansion in outDir; a roaming manifest with no outDir puts DBs in %LOCALAPPDATA%\drag-lint\library; register-project creates the roaming manifest when none exists; DRAGLINT_LAYOUT=v1 is the explicit way back. Installer: Build-Installer.ps1 -LayoutV2 builds the v2 setup (not for release before phase 3 and the VM test).
- Added (from wave 146 branches): `manifest where` + `--manifest` / DRAGLINT_MANIFEST and installed layout v2 phase 1 behind DRAGLINT_LAYOUT=v2 (off, x5).
- Fixed: a manifest with more than one library section for a platform -- `query`, `usages`, `resolve-dbs`, hover and the other manifest-driven consumers saw only the FIRST section; they now read every library section of the platform in manifest order (first wins on a duplicate name), and the LSP opens the further sections beside the first. (152b DBS O4)

### Grammar
- Grammar v1.4.4 (PR #2, pmcgee69): an if statement whose branches also read as expressions (calls, bare raise, assignment) is an ifElse statement, not an exprIf; about 13 percent of corpus files change trees, 0 new parse failures.
- Grammar v1.4.5: seven fixes by Paul McGee (pmcgee69): quoted-character subrange bounds; several hint directives on a variable; chained calling conventions on a procedural-type field; a named constant as a code page; an optional program header; the right of `is` is a type (`is` binds tighter than `and`); a generic's `<` in an expression is its own token, so `a < b - 1` groups as `a < (b - 1)`. 0 new parse failures on the 533 / 8286 corpora; root 8286 failures 305 -> 300.
- Grammar v1.4.5: an `asm ... end;` with no header (a routine's second body under another {$IFDEF}, System.Win.OleControls) is a definition-level recovery node (asmOrphan), both grammars; fixes the whole-unit ERROR the generic-`<` token's recovery produced there (46 -> 2 errors).
- Grammar v1.4.7: `external` tails without `;` (`external L`, `index N`, `name Ident`) parse; pure grammar gets the orphan `begin..end;` definition-level block; `declProcFwd` conflict entry dropped; corpus-tail guard. 0 newly failing files on 533/8286, root 8286 +1 file fixed (JvShDlg), pure 8286 +63 fixed.
- Grammar tree-sitter-delphi13 v1.4.10: a record or class field may be named Private, Protected, Public or Published (Delphi 5 SysUtils.TFileRec); library-D5 files with parse errors 25 -> 24 (23 are binary DFMs, 1 is a Delphi 6+ unit under Delphi 5 defines). Needs the re-parse. (152b GR3)

### Build, tests and tools
- Added: tools\reparse-libraries.ps1 `-Platforms d5` indexes the Delphi 5 source root into library-D5; known non-grammar
  parse failures are recorded in tools\corpusscan\known-parse-failures.tsv.
- Added: Build: `build_draglint_win64.bat -NoStage`; `_buildgrammar*.bat` take the grammar checkout / output as parameters.
- build\_builddfm32.bat compiles the Win32 DLL with cl /MACHINE:X86 (tree-sitter build linked x64 under vcvars32).
- tools\grammar: tsdiff / tserr / tsparse + build bat + gate script committed (were lane scratch since 147 GP).
- Fixed: Build: build_draglint.bat / build_phase0.bat write to third_party\dll-win64 (were third_party\dll); tests: run_mcp_protocol_guard / run_lsp_proxy_lifecycle_guard default to the tree's own build (tests\autotest\lib\DefaultEngineExe.ps1) (149 RQ items 5, 7).
- Fixed: Tests / build: guards fall back to the worktree build when no engine is deployed (prepare_battery stages it into the tree's own dll-win64); the battery refuses Windows PowerShell 5 (pwsh 7); run_enum_helper builds into a per-run dir; grammar / dfm / runtime build bats deploy to dll-win64 with the three-directory rule documented; new guard run_cyclefix_r1_dcc_win32.
- Tests (152): the engine-spawning guards that relied on an absent drag-lint.json run on a hermetic engine copy (tests\autotest\lib\HermeticEngine.ps1, Get-HermeticEngine); new meta-guard run_hermetic_engine_guard ratchets the list.
- Tests (152): run_bind_nearest_dcc accepts -Exe; run_write_refs_bind defaults to the tree's Debug build on a hermetic engine and is FATAL without one.
- Tests (152): new guard run_profile_calls_identity -- the DRAGLINT_PROFILE_CALLS table covers all 24 calls sub-pass sections with entries, and resolve rows are identical with profiling on and off.
- Internal: TDocRegions split into four classes behind a facade (no output change, proved byte-equal on 3 projects).
- Internal: LoadDocComplexityMin dead store removed (H2077).
- Docs: editor-integration programme re-scoped after the exception fact (spec 2026-11-07-editor-programme.md).
- tools\reparse-libraries.ps1 -Platforms accepts a comma list through `pwsh -File` (it arrived as one string). (152b OPS2 O10)
- Guard: the VS Code extension's private engine copy must report the deployed engine's --version. (152b OPS2 O15)
- Guards added in 152b run on the tree build through Get-HermeticEngine (no machine drag-lint.json). (152b INT2)

### Measured, no change
- The raise/handle exception type fact (1.46) costs no measurable parse time (-0.1 percent CPU, 570 files x 4 passes) and 0.1 s of resolve on Micronite2027; the 1.46 '+19 percent rebuild' was machine load (B3).
- local-only-out-arg / dead-store-before-out-arg / by-value-arg-before-assignment stay OFF (CLIENT copy: 24 / 0 / 0 findings; T1).
- by-value-arg-before-assignment stays OFF (0 hits on 7 DB copies). Index memory: full index peak working set 632 MB / 763 s, a one-file incremental 428 MB; the slowness seen was machine pressure, not the engine. ORM3 CLIENT lint-all baseline for 1.46.0-alpha (PARAM-TOO-WIDE 7, ROW16 0) and rule precision samples (docs\measurements\rule-precision-2026-11-08.md).
- Resolve calls stage (152 PF2): ABAB x3 on the CLIENT copy, 1.49 build 91.77 s vs 1.50 build 95.63 s (x1.042, inside the x1.05 budget); per-sub-pass profile in docs\measurements\resolve-calls-profile-2026-11-12.md.
- unused-public-symbol count reconcile (152 MS): phase 1 reconciled the lint-all vs lint --rule counts on the CLIENT copy, 0 unexplained (241 / 288 on both commands; docs\measurements\unused-count-reconcile-2026-11-12.md). Website numbers for 1.50: docs\measurements\www-numbers-1.50.md.

## v1.46.0-alpha -- 2026-11-07

Wave 146, integrated on lane/146-int. ONE extractor bump over 1.45 (1.33.0-alpha) and ONE resolver bump (1.21.0-alpha): every index re-parses once. Grammar b12b539 staged.

### Breaking
- LSP rename and `lint --fix` naming renames now run the same occurrence proof as `rename --apply`; what cannot be proved is refused by name. A re-casing needs no proof. A new name with a token in an inactive `{$IFDEF}` branch is refused.
- `rename` in a unit other projects compile proves the rename in every owning project, merges the edits and builds every owner before and after the write. New refusals: owner-library, owner-unknown, owner-unverified.

### Added
- `exception-facts --target R | --name T` (new verb): which routine raises and handles which exception type, one row per site, with how the type is known. Needs the re-parse.
- `bookmarks` (new verb): list and find `dl:bk` comment anchors, read-only.
- Rules, all OFF: `is-never-true` (an `is` test no object can pass), `parameter-type-too-wide` (the narrow-param plan's fixes as a rule), `local-only-out-arg`, `dead-store-before-out-arg`, `by-value-arg-before-assignment` (parameter modes for what write-only-local, overwrite-before-read and used-before-assignment cannot see).
- Rule `shared-marker-legacy-shape` (warning): flags `// note // dl:shared A`, which reads as unshared.
- MCP: `initialize` carries instructions (drag-lint first); new tool `get_neighbors`. `graph --format json|html`.
- `convert-apply` / `convert-validate --glyph-stitch` (OFF by default): realises `G[I/N]` glyph links on the `.dfm` surface; apply/1 `glyphs[]` is always present; item kinds glyph-no-alternative, glyph-format-unsupported, glyph-not-a-strip.
- `extract-method` and `create-enum-helper` gate on an opt-in `--project`; `narrow-param` and `redundant-cast` open the control channel; `lint --fix --fix-rule with-statement` routes to `unwith`. Generic `lint --fix` writers are not gated yet.
- `lint --fix --fix-rule redundant-cast --format json`: `not_identity_by` splits the real conversions by class, with one example each.
- index: table `ref_element_types`. `symbols.directives` holds `sealed`.
- IDE: drag-lint > Convert Components opens ConvRulesEditor on the components selected in the form designer; Code Quality > Allow a Finding on This Line... records a `dl:ok` review from the caret. Find Usages asks the running language server and starts no process when the server covers the query. Live proof owed.
- VS Code: optional `dragLint.engineStaleNoticeMinutes` notice when a newer engine is deployed.
- `lsp --proxy --merge-navigation` (OFF by default): type and call hierarchy, typeDefinition, documentHighlight and foldingRange answered in the proxy for each provider DelphiLSP does not advertise. LSP: `Fix: <rule>` quick fixes for mixed-case-hex, length-zero-compare and deprecated-rtl-function, read from the live buffer. Live proof owed.
- `lint-all`: stderr note when stale files have no call edges.

### Changed
- Index: references now recorded for `inherited X`, property specifiers (new kind property-spec), the iterator of `for X in`, and record-constant field names (new kind record-field); rename no longer refuses the last two. A typed constant types its receiver.
- Resolver: `A[i].X` is decided by the element type (TList, TObjectList, IList, IReadOnlyList, TDictionary, TObjectDictionary, IDictionary subscripts, through aliases). YADF: 56 of 68 sampled renames proved, was 28.
- Resolver: the nearest override on an inheritance chain binds certain instead of ambiguous; an override without `overload` leaves its sibling overloads reachable (asked of dcc). A redeclared property records its inherited accessor; `read FRec.X` records field FRec.
- Resolver: a library global binds even when a type of that name sits in a unit the file does not use (Application, Screen); unit-qualified library routines bind (System.SysUtils.DeleteFile); the implicit TObject root answers for classes with a complete chain; a type name with several class candidates answers when all give the same member; a field in a class-level var section types its receiver.
- Resolver: a parenless function in a dotted chain types the next hop (`H.Get.Next.Run`, `FW.Next.Run`): Micronite2027 +279 edges, +310 ref_types, 0 lost, 0 changed.
- A `raise;` and `raise E;` in a handler record the handler's type; raise and handler rows bind to the type when the DB holds it (usages raises / handles read exact).
- `context`: the Library calls line counts calls the library binds at query time by default, from the manifest's library for the DB's platform; `--library-db none` turns that off.
- `heavy-initialization` follows calls into the platform library. `freeonterminate-then-wait` also fires on WaitFor/Free of a variable whose class sets FreeOnTerminate in its constructor.
- `unit-missing-from-uses` reports a unit taken out of `uses` before the reindex. `index --project` honours `--exclude-under`.
- rename: a local, parameter or other routine-local symbol is proved inside its routine in every form of the verb; a parameter's implementation header renames with it. `rename --kind param` syncs the routine's own declaration, not sibling overloads. Renaming a form component rewrites the owner's and descendants' text `.dfm` and `Owner.Name` references from other forms.
- Library platform choice honours non-Windows dproj and fingerprint platforms. The Convert tab notes `.dfm` components whose class has a rule in a book the run does not apply.

### Fixed
- Grammar: a final `external L name '...'` without `;` parses (Delphi 5 shlobj.pas: 5 parse errors -> 0, two routines recovered).
- Index: the name after `absolute` is a read, no longer a second local of the alias's type.
- Purity: a write to a by-value scalar or string parameter is no longer reported as a parameter write. `side-effect-in-short-circuit` no longer reports such routines or an unproven heap flag.
- `criticalsection-not-released` no longer fires on Enter/Acquire of a receiver typed provably not a lock (TSemaphore).
- `redundant-cast` sees types whose second letter is lower case (TcxEdit, TdlgFoo); an untyped `var X` no longer borrows a namesake's type.
- `document --apply` no longer rewrites `<param name="S, X">` / `"var X"` tags as stale; it leaves a declaration untouched (REFUSED) instead of deleting Calls: entries of units the `--db` cannot see.
- `convert-apply`: a descendant class that redeclares an ancestor's field gets that line retyped and the To unit in that section's uses (was E2003 after `#unuse`). A book with no `#convert` block, or a parse error with no `.dfm`, says what is wrong with the book; exit code unchanged.
- IDE: no engine found now says so: commands that could not resolve drag-lint.exe spawned an empty command and showed nothing.
- `reconcile-project`: a `{$I}` include is reported with suggestedFix none; a listed unit under a library root is no longer an EXTRA.
- LSP: a private engine with its own outDir no longer falls back to a central-defaults library outside it.

## v1.45.0-alpha -- 2026-11-06

Integrated on lane/145-int, never deployed; its extractor bump (1.32.0-alpha, a member read off a call receiver gets a ref) rides 1.46.

### Added
- New rule `ui-access-in-thread-typed` (OFF by default).
- LSP: call and type hierarchy, type definition, document highlight, folding range.

### Changed
- `lint-all` honours `--library-db <lib>|none`; it wins over a second `--db` and the manifest; a missing file refuses (exit 2). Type-aware checkers read the library for ancestry (TLabel, TStringList, TThread) in lint-all.
- `unused-unit-in-uses` reads the initialization section: idle is a warning, active stays info and names what it references.

### Fixed
- `constructor-call-on-instance` stays silent on a metaclass receiver.
- `mutable-global-variable` skips a variable written only inside initialization.
## v1.44.1-alpha -- 2026-11-06

1.44 wave 2, integrated on lane/144-int2. ONE bump: DRAGLINT_RESOLVER_VERSION 1.20.0-alpha (`index --all --resolve-only`, no re-parse). No extractor bump: the extractor baseline is re-pinned because CallResolver.pas lives under src\index; no parser, grammar or preprocessor unit changed. New tables are additive, so no SCHEMA_VERSION move.

### Breaking
- `rename --apply` needs `--project`, or a DB at `<project folder>\_D-RAG\<base>.sqlite`; without one of them it refuses. Partial renames are gone: an unbound candidate, or a binary descendant `.dfm` or an unindexed text `.dfm` that would not be rewritten, now refuses (`dfm-not-rewritten`, exit 2) where it used to be noted and the rest applied.

### Added
- index: `ref_types`, the static type of a reference, written by the resolve pass with via = decl, result, member, cast, ctor or inline. `typeat` shows it as `StaticType:` / `static_type` + `static_type_via`; an older index gets the old answer.
- index: `ref_receivers`, the receiver reference of a reference, written by the resolve pass.
- `unwith` (new verb): removes `with` blocks. `--plan` names a verdict for every `with`; `--apply` goes through the compile gate, then re-indexes a copy of the DB and rolls back if any reference binds elsewhere (a rebind compiles, so the build cannot catch it). Refuses on an untyped target, an unresolved ancestor, an unstable or side-effecting target, conditionals, and more, each by name.
- `narrow-param` (new verb): retypes a class-typed parameter to the deepest ancestor its uses need; proof first, then the compile gate; hidden non-virtuals respected.
- `lint --fix --fix-rule redundant-cast` removes hard casts whose operand already has exactly the target type, proved from `ref_types`; every unproved cast is a named refusal; `--apply --project` builds before and after and rolls back. A plain `lint --fix` no longer rewrites this rule. A cast whose operand has a bare-text type of another name than a distinct target type is counted as a conversion, not refused.
- Rules, all ON, on the static type: `is-always-true`, `upcast-then-downcast`, `with-on-temporary`, `interface-holder-of-non-refcounted`, `argument-narrows`. An older index answers nothing.
- Rules, all ON, on the section facts: `init-order-hazard`, `finalization-after-dependency`, `heavy-initialization`, `global-set-in-initialization-never-freed`. The order is computed from the .dpr and uses clauses and was checked against the Win64 compiler. An index needs the 1.44.1 resolve pass for sections to be attributed.
- `DRagLint.Refactor.CompileGate`: the compile gate of `cycles --fix` lifted out; `ApplyGated` is the one way a new rewrite reaches the disk.
- MCP `rename_symbol` with dry_run=false: the same proof and gate as `rename --apply`; arguments `project`, `library_db`.

### Changed
- `rename`: every occurrence is proved. `--apply` refuses, by name, what it cannot decide, checks the new name for capture and shadowing, renames a method with its overloads, overrides and implementers, and writes only through the compile gate. `--plan [--json]` reports it.
- References inside initialization / finalization now belong to the section symbol, so `call-path --from <Unit>.initialization` works and a dotted receiver in a section types. A generated doc body's `Called from:` names `uBody.initialization` where it said `initialization/finalization`.
- `redundant-cast` also reports `T(a.b)`, `T(F(x))` and `x as T`. `unsafe-typecast-without-is` (OFF) also reports `T(a.b)` and `T(F(x))`, and no longer reports record casts or upcasts when the operand has a `ref_types` row.
- `lint-all` with no platform library says so on one stderr line (not with `--quiet`, `--json` or an explicit `--library-db none`): a run with no `drag-lint.json` beside the engine silently lost findings (Loader2025: 3410 against 4210).

### Fixed
- IDE 'Fix it' on `redundant-cast` passes the active project; it exited 2 under the "no gate, no write" rule.
- `unwith --apply`: a failed apply leaves no log folder under C:\TEMP unless a message names a file in it.
- drag-lint's own checkers take the file id as Int64, as the rest of the engine holds it (26 `argument-narrows`).

## v1.44.0-alpha -- 2026-11-05

1.44 wave 1, integrated on lane/144-int. NO extractor or resolver bump: no re-parse, no re-resolve. Lane facts (ref_types, section attribution) follows as 1.44.1-alpha with the resolver bump.

### Added
- hover: an interface method lists the methods that implement it (`Implemented by: TA.Work, TB.Work`, at most six, then `(+N more)`), in plain, md, json and the LSP hover bundle.
- First use of a project: a verb that needs the project's index, given `--project` and no `--db`, builds a missing index at its proper path and says so on one stderr line; `--no-create` skips that. `usages --in <file>` finds the project itself and follows the same rule. Never with an explicit `--db`, with no project known, from a private engine copy, or under the `lsp` and `serve` servers; two creators cannot race (`<db>.creating`).
- cycles --fix / --plan: constructor inversion: a class the other unit constructs (`S := TX.Create(a)`) and whose bodies keep it in its unit is cut through a base class and a New<TX> pointer in the leaf. A site outside the whitelist refuses `ctor-inversion-surface` and names the line. cycle-lab: LabCtor is fixed mechanically; new case LabCtorStr.
- lint-all: a single-index run says how many closure-dependent `dl:ok` markers on `dl:shared` units it left unjudged, and names `--shared-db`.
- docs: PARSE-THROUGHPUT-2026-11-05 (the 1.43 re-parse, 3 h 13 min against the 5-5.5 h target).

### Fixed
- cycles --fix / --plan: a rewrite no longer touches a string literal or a comment on an edited line: `Writeln('Foo says ', Foo(1))` used to become `Writeln('FooPtr says ', FooPtr(1))`, which compiled and printed something else.
- cycles --fix / --plan: an R1 rewrite no longer turns a same-named local, method or parameter into the pointer: `Foo(1); DUnit.Foo(2);` compiled and called the wrong routine. Refuses `name-shadowed`; on separate lines the plan is sound. A local named like the unit also refuses.
- cycles --fix / --plan: `duplicate-identifier` when the consumer, the declaring unit or a class member already declares `FooPtr`, which would win over the pointer.
- cycles --fix / --plan: `array[0..Unit.cMax]`: the `..` hid the name, the entry was removed and the build failed E2242. Now the entry stays and `coupling-remains` refuses before any build, or the text follows a constant that moves.
- index --project: a .dproj's `<MainSource>` now selects the program whose uses seed the closure (was always the sibling `<name>.dpr`); sibling fallback unchanged.
- doc-drift: an `<exception cref>` raised inside an RTL callee (`TIniFile.WriteString` -> `EIniFileException`) is no longer reported as never raised: the check asks the platform library index. With no library the finding stands.
- implementors: `--output` obeys `--output-encoding` and writes no BOM.
- resolve-dbs: each path not built yet gets a stderr NOTE, `(missing)` and the exact index command; stdout stays the bare path list, exit code unchanged. resolve-dbs never builds.
- lint --fix: a unit added to a comma-first uses clause now follows that layout (`, Unit` line before the `;`).
- lint --fix manual-inrange (and any sidecar call replacement): the parentheses that become redundant around `InRange(..)` are dropped.
- lint --project: `--rule unit-not-in-dpr` no longer closes with "no index covers this file" on a project-level run.
- LSP / VS Code: a unit no index holds (a worktree, a unit not indexed yet, an index mid-rebuild) now finds the .dproj or .dpr that lists it, up to the repository root, and its platform; another checkout's index is never borrowed, and an info message gives the index command.
- LSP: a .dproj with no active platform uses the one it declares (Win64 if targeted, else Win32) without a warning; a bare .dpr takes the .dproj of its name or its .dlcontext.json.
- LSP / VS Code: "no project / no platform is known" is now info level, once per folder, and says what to do (dragLint.selectProject, dragLint.selectPlatform, .dlcontext.json); the status bar no longer paints it as a warning.
- LSP: a file several projects hold names the one used and the others, once per folder.
- plugin: every engine spawn site now fails closed (RequireEngine / EngineExeOrEmpty) instead of spawning the bare name `drag-lint.exe` when no engine is found.
- plugin: About and Help show the real plugin version (was v1.1.0-alpha).
- convrules-editor: an entry that is a plain refusal (exit_code 1) inside an exit-6 batch chunk stays a refusal instead of being relabelled as a cast-library error.
- featuregen: a fractional `helpOrder` (2.5) keeps its place instead of dropping the block.
- tests: run_effect_rules passes under Windows PowerShell 5.1; the nodb guard uses the 1-arg GetFullPath.

### Docs
- `lint --fix --apply --no-backup` listed in --help and README.

## v1.43.0-alpha -- 2026-11-05

1.43, integrated on lane/143-int. ONE bump: DRAGLINT_EXTRACTOR_VERSION 1.30.0 -> 1.31.0-alpha and
DRAGLINT_RESOLVER_VERSION 1.18.0 -> 1.19.0-alpha -- every index re-parses once.

### Added
- usages (lane qcli2, FIND-USERS-READ-WRITE): `--rw` splits the users of a property or member into readers and writers, per declaration, including a property backed by a plain private field; each row names its route (property, field, getter, setter, direct). The find-callers 0-row hint points here.
- usages (lane qcli2, USAGES-PROJECT-CONTEXT): `--in <file>` with no `--db` finds the unit's project and database.
- impact (lane impact, CROSS-PROJECT-IMPACT): `--all-projects`, the blast radius over every manifest DB: callers and implementors from project DBs, declarations from library DBs, and a row per section that could not be answered. New unit DRagLint.Query.CrossImpact. MCP `get_impact` and the IDE stay single-DB.
- convert-apply (lane convd5, ENUMMAP mechanism): `--old-platform-db` reads an enum `#migrate`'s From members from the old platform's index. The D5 data for it is still blocked on the D5 VM Source folder.
- tools (lane parse): `tools\reparse-libraries.ps1`, a bump re-parse as libraries in parallel first and projects after, with one SUMMARY, progress and ETA. It refuses when engines are busy unless `-AllowBusy`. Not yet driven on a real re-parse.
- target-compiler (lane d5b, D5-COMPILERVER): Delphi 5 and older as a target.

### Changed
- lint (lane effect2, owner Q3): `property-getter-with-effect`, `ui-access-in-thread-transitive` and `effect-free-in-loop-invariant` are ON by default; `side-effect-in-short-circuit` stays OFF. Rule counts: 298 rules, 251 enabled by default. They are project-wide: they fire in `lint-all`, not `lint <file>`.
- lint (lane qcli2, LINT-PROJECT-RULE-HELP): `--rule help` lists every rule on `lint`, `lint --project` and `lint-project`; `lint-project` refuses an unknown id.
- index (lane parse, PARSE-THROUGHPUT): a CLI walk raises `wal_autocheckpoint` to 65536 pages, so a re-parse no longer checkpoints at every group commit (one 33-file library sample: 657 s -> 235 s; the gain on a whole library is not yet measured).
- index (lane extb, GH13-CLOSURE-TAIL): the library tail of a project's closure is searched in one walk.
- index (lane idx4, ORM3DB-WRITER): a directory index with no `--db` names the database it is about to create.

### Fixed
- index (lane clos, GH #13, reported by Jonathas Paiva): the compile closure gives the project's own unit bindings precedence. A unit named by a .dpr `uses X in 'path'`, then by a DCCReference, is never path-searched, so a same-named file elsewhere stays out and the unit has one file in the index. A listed file missing from disk binds nothing and the search still answers. DCCReference and `in` disagreeing: the .dpr file wins, as in dcc, the DCCReference file is left out, and a WARN line names both.
- index (lane clos, GH #13, reported by Jonathas Paiva): a rooted `in` path holding `..` joined the closure unnormalised, so the printed count held a second spelling of a listed file. Every closure entry is now one full path.
- index (lane extb, RESOLVE-ONLY-STAMPS): `--resolve-only` no longer stamps the indexer fingerprint over stale parses, so the next plain run re-parses them.
- index (lane idx4, WITHHELD-LOG-TEXT, RESOLVE-REASON-TEXT): after a clear, the resolve log says the withheld files lost their edges, and names the clear as the decline reason.
- index (lane idx4, LIBRARY-GATE-IGNORES-CONFIG): the library gate reads the `--config` manifest of `index --all`.
- reconcile-project (lane idx4, RECONCILE-BACKUP-NAME-FP, built-in half): the built-in BACKUP stale glob needs a separator, so the live unit `DRagLint.Convert.Backup` is no longer stale.
- resolve (lane recv, INLINE-VAR-CTOR-UNTYPED, RECV-UNDECIDABLE slice): `var X := TFoo.Create` types X as TFoo, an inline var initialized by a call is typed by its result, and a nested routine's receiver types through the outer routine's locals (drag-lint's own DB: opaque routines 250 -> 74, edges 30932 -> 31287, none lost).
- resolve (lane withself, WITH-SELF-PROP): a `with` target whose surface leaves the index falls through when the library proves it lacks the name; with no library it stays undecided (Micronite2027: +24 bound refs, +8 edges, 0 lost).
- preprocess (lane d5b, YADF6): `DECLARED` with no library to ask reads True at the newest target, and says so.
- cycles --fix (lane cyc4, fabcyc D1): the F2047 shape (`cycle-lab\illegal`) printed `mechanical`, gave each class its own leaf and kept both old uses, so `--apply` always rolled back. Units whose moved types need each other now share one leaf with forward declarations and lose the old entries; new refusal `coupling-remains` when they cannot share one `type` block or the plan's own prediction keeps the interface coupling. Guard `run_cyclefix_cyc4_dcc`.
- cycles --fix (lane cyc4, fabcyc D2): `init-order` no longer counts the finalization section; such a call is planned unless the declaring unit (finalized first after the cut) has finalization statements or a possibly managed global, new refusal `finalization-order`.
- cycles --fix (lane cyc4, fabcyc D3): `qualified-ref` no longer reads comments and strings; a moved declaration's `Unit.Name` is rewritten to `Unit.Untangle.Name` in Part A and Part B, and a global named that way moves with an R1 edge.
- cycles --fix (lane cyc4, fabcyc case 5): a routine passed as a whole argument goes through its pointer (a procedure, or a function with a required parameter).
- cycles --fix (lane cyc3, CYC-C): R2 carries chain members that a `with` body or a cast names; overlapping `with` bodies of two classes are cut; an operand with no class refuses with `other-ref`, naming its line. A run refused after the writes prints `Verdict: refused`, as its JSON says.
- ConvRulesEditor (lane gui, GUILOCK): the dpr MessageBox in RunNativeDialog is gated; `gui-run.ps1` treats a lock timeout as final and kills by tree after 15 minutes; book-depth waits on the saved file. DRV2B and DRVLIB proof still needs an unlocked desktop.

- usages (lane qfix): `--rw` lists `Inc(X)` and `Dec(X)` as writers, an argument bound to a var parameter of a resolved call as reader and writer, and one bound to an out parameter as writer, each row saying why. This is decided at query level: the index still stores them as reads, and no bump is involved.
- query-name-with-effect (lane qfix; the rule stays OFF): a routine with no return type, a summary whose witness is only a read and a witness naming a binding gap no longer fire (measured on DB copies: CLIENT 4 -> 1, SERVER 7 -> 1, YADF 2 -> 2).
- resolve (lane recv2, RECV-UNDECIDABLE): `A[i]`, for-in over arrays, `TList` / `TObjectList` / `IList` / `IReadOnlyList`, `as`, and collection results of `F(x)`, `A.B(x)` and `A.Field` type a for-var or inline var (this engine's own DB: edges 31287 -> 31872, untyped no-edge receivers 24194 -> 19675, 0 lost or changed).

### Tests and docs
- IDE plugin (lane ide4): the ShowInfoInline default, ON since 2026-08-26, is pinned by a guard, and the manual and DEC-17 now say so. Wiki and README: Circular Uses states it works locally with no AI and no internet, and gains a step-by-step; the Options wiki page has the current menu wording.
- lsp (lane lsp, G0): headless parity guard: the plugin's lint command and `lsp --full-rules` publish the same set. docs\EDITORS.md: the Zed extension exists.

### Known limitation
- `usages --rw`: an argument of an unresolved or ambiguous call, a part of a longer expression (`Foo(F + 1)`, `Foo(F.X)`, `Foo(@F)`, `Foo(F[I])`), a call whose argument list runs past 12 lines and a site in a stale file stay readers only.
- `query-name-with-effect`: `GetCpuPercent`, a real effect behind a binding-gap witness, no longer fires.

## v1.42.0-alpha -- 2026-11-05

1.42 wave 1, integrated on lane/142-int1. ONE bump: DRAGLINT_EXTRACTOR_VERSION 1.29.0 -> 1.30.0-alpha and
DRAGLINT_RESOLVER_VERSION 1.17.0 -> 1.18.0-alpha -- every index re-parses once.

### Added / changed (wave 3, other lanes)
- index (lane bds23): a project targeting another Delphi no longer aborts when its `.dpr` code holds text like `in ' + Path` (`EInOutArgumentException: Invalid characters in path`, seen on DragLint-Switch); `check-unit --project` had the same defect on any target. A library or `.dproj` path entry that cannot be a path is skipped with one `warning: path entry skipped` naming it; a real path in double quotes is unquoted and used.
- lint (lane ruleset): four old ROADMAP candidates as rules, all OFF: `stream-buffer-after-free`, `interfaced-object-nil-leak`, `identifier-case-mismatch`, `datamodule-form-global`.
- lint-all (lane marku, MARKER-SHARED-UNION): `--shared-db <db>` (repeatable) judges a closure-dependent `dl:ok` on a `dl:shared` unit across project indexes; each peer is a full lint-all child.
- find-callers / usages (lane qcli): the zero-result hint names the bare name and `--resolved`; a getter default stays a hint only; `usages` says it never reads the manifest; `usages` no longer double-counts a member access under a call (read-time collapse, stored refs unchanged).
- read-never-assigned (lane ops3, RNA-GSTDBUF-FP): `SetTextBuf(F, Buf)` is an RTL var-intrinsic. featuregen: the help generator breaks long `Writeln` literals after a space, never inside a flag name. New `tools\ts-parse.ps1` forces the grammar scope.
- index (lane idx3): a run killed before its calls pass commits no longer loses edges on the next run. No fingerprint change.
- IDE plugin (lane idemain, IDE-MAINTHREAD-CLI): new CliAsync runner; Search, Find Usages, Reports, Uses and Deps, About / Diagnose, lint options, Structure panel and Editor menu commands no longer spawn the engine on the main thread. Structure verbs that write refuse an unsaved unit.
- convert-apply (lanes conv-apply, conv-mig): a `--unit` batch runs ancestor-first so inherited / inline .dfm objects convert in one run. ConvRulesEditor (lane conv-editor): `#apply` names are case-insensitive (CONV-CASE), one engine pass per distinct From/To pair (CONV-BOOKVALID).

### Added (wave 3, lane opaque)
- New project rule `opaque-to-analysis` (info, OFF): a routine whose calls that do not provably leave the project are predominantly unresolvable (3+ opaque calls, 60%+ of opaque + resolved). Library calls are judged live through the library oracle, so it needs the library index and is silent without one. No extractor or resolver bump.
- `lint-all --library-db none` now means no library: the flag was ignored and the manifest's library opened, so `opaque-to-analysis` fired where it must stay silent. Without the flag nothing changes.
### Added / changed (wave 3, lane effect)
- lint (TRIAGE #35): new rule `effect-free-in-loop-invariant` (info, OFF): a proven effect-free call in a loop whose arguments and read state cannot change in it.
- lint (TRIAGE #46): `side-effect-in-short-circuit` no longer reports a deliberate short-circuit: a Boolean `TryX`, a Boolean callee that only writes its own parameters, a parameterless memo, a stored SQL read, `Assigned(R) and R.F`. An accumulator (`X:= X or F(..)`) still fires. Still OFF.

### Changed (wave 2, lane surface)
- context (CTX-SURFACE-DOCS, D8): on a capped type the class surface drops the member docs of the omitted bodies; a kept (focus / in-type-called) body keeps its docs; `--full-surface` keeps all.
- MCP (MCP-CTX-CAP, D9): `get_context_bundle` takes `max_body_tokens` (default 20000, 0 = uncapped), as the CLI's `--max-body-tokens`.
- query (Q-RESOLVED-PATH, D1): `find-callers --resolved` rows gain `path` (full caller file path, before `resolution`, which stays last); text rows print `(full path:line)`; the IDE plugin prefers `path` (`file` stays the bare name).
- LSP (LSP-UNOWNED, D2): hover / definition keep answering for a file outside the project; the hover footer adds `(from <db>; file not in this project)`.
### Added
- GH #13 (reported by Jonathas Paiva): `index --project` / `index --all` read a project against the Delphi it targets: Search Path, Browsing Path, platform list, IDE Environment Variables, `$(BDS)` and `$(BDSCOMMONDIR)` come from the BDS key its target maps to (`--target-compiler`, then ProjectVersion). Units only that Search Path names join the closure, so their callers bind. Key not installed: 37.0 and one line naming both, also in `--json`. `reconcile-project`, `unit-not-in-dpr`, `unit-not-in-library`, autodoc and rename read the same key and treat those units as library. A Delphi 13 project's closure is byte-identical. Tested on a simulated registry; not yet on a second real Studio.

### Fixed
- index (FINGERPRINT-STAMP-AFTER-WALK): a run killed after it wrote a file and before its calls pass committed no longer loses edges. The edited file's edges were gone, its row was up to date, the stamps matched, so the next plain run printed `calls -- skipped` and they stayed lost until the file next changed (84 call edges and 90 member accesses on YADF, one edited unit). The first file write (or a sweep) now clears `resolver_fingerprint`, the end of the run writes it back, and a run that finds it absent re-derives every edge. The indexer fingerprint stays end-of-run: the proposal to move it buys nothing, because the per-file stamps already make a kill during resolve cost no re-parse (measured, 0 files parsed). Guard `tests\autotest\run_index_kill_resolve_guard.ps1`.
- grammar (GRAMMAR-LASTFIELD): tree-sitter-delphi13 v1.4.1 -- a last record field of an array / `string[N]` type with no trailing `;` no longer parses as ERROR; a first field named `Platform` stays green. Guard `run_grammar_last_field_array.ps1`.
- facts-a (CFG-CONSTLOOP): index-time `data_flows` prune constant `while` / `repeat` loops like the lint-time CFG. DATAFLOW-REPARSE-0 proven closed (D16); EXT-INC-FILES already fixed by INC2.
- calls (GAP-CALLERS, RESOLVER-VERGUARD): `context` Callers drops unbound member-access twins of calls bound elsewhere and value-receiver calls of unit-level routines; a routine named as a procedure VALUE binds its identity with no call edge; `ResolveTypeReadRefs` is classified resolve surface.
- refs (HARDCAST-CALL): a hard cast `TEnum(X)` is a type use in `usages` / find-callers / LSP, not a call. PARENCAST / PROCFIELD / REFFUNC / CONSTINIT pinned by `run_refs_142_shapes.ps1`.
- rna (RNA-BARENAME, D6): `read-never-assigned` -- a resolved call uses only its own overload set's var / out modes; an unresolved call keeps the bare-name merge.
- doc2 (DOCDRIFT-NONCONV): Storage.SQLite doc drift 4 -> 0, glued doc line split; DOCREG-CENSUS / DOCREG-RESPONSE already fixed.
- sweeper-a (YADF false positives): `unused-parameter` skips non-private methods of a class that implements an interface; `dfm-property-not-declared` stays silent when a class ancestor resolves to a record; `used-before-assignment` honours `X <> nil` / `X = nil` guards; ResolveAncestry never binds a heritage name to a routine-local type of another routine.
- cyc (CYC-C, partial; D4): `cycles --fix` reports progress while a build waits and has no time limit (cancel via the heartbeat); a non-ANSI char in an inserted literal is written as `#code`. Type-decl / multiple-classes / inherited+with-member residue not started.
- cyc2 (CYC-C residue, type-decl): `cycles --plan` / `--fix` member hand-over (R2) no longer refuses `type-decl` for a routine local `V: TX;` -- it is retyped to the extracted interface when every use is `V := X as TX`, `V := nil`, `Assigned(V)`, a compare with nil or `V.<carried member>`; a field, parameter, global or any other use still refuses. Guard `run_cyclefix_r2_typedecl_dcc.ps1` (follow + dcc + byte-identical run).
- cyc2 (CYC-C residue, inherited members): R2 carries a member the class inherits from an ancestor declared in the same unit (was `member-unsupported`); `strict private` there still refuses, an ancestor's own `Get<M>` / `Set<M>` refuses `duplicate-identifier`, a library-ancestor member in a `with` body stays `with-member`. Guard `run_cyclefix_r2_inherited_dcc.ps1`.
- cyc2 (CYC-C residue, several classes): `cycles --plan` / `--fix` member hand-over (R2) cuts an edge through more than one class with one interface per class (was `multiple-classes`): all-or-nothing, the refusal names the class; a member two classes reach is on both interfaces; `--fix` repairs a cast per interface. `multiple-classes` remains for overlapping `with` bodies of two classes and for an edge naming no class; a library-ancestor member in a `with` body stays `with-member`. Guard run_cyclefix_r2_multiclass_dcc.ps1.

### Fixed (wave 3, converter lanes)
- `convert-apply`: an identifier `#migrate` (file scope, or naming a uses unit) now renames the code of a unit with NO sibling .dfm or no .dfm instance a `#convert` block matches (MIG-TYPE; it used to fail `sibling .dfm not found` / `no convertible instances found`, or run the unit rules alone). Guards `run_convert_apply_migrate_type.ps1` (N1-N7), new `run_convert_apply_inherited_collection.ps1` (INBOX Q4: inherited `[n]` headers + whole-streamed ParamData + file-scope `#migrate` in a D5-shaped child).
- `convert-apply`: an identifier `#migrate` whose target resolves in no index now also emits ONE rule-level `migrate-check` (line 0) per rule beside the per-site ones, so the converter's editor puts a warning mark on the `#migrate` line (MIGTGT, owner ruling 2026-10-28; guard W3b). The editor also stops marking a file-scope `#migrate` as "not a member migration" when the engine reports `migrate_identifiers`.

## v1.40.0-alpha -- 2026-11-02

Phase A (no extractor change: an index built by 1.39.2 stays current).

### Added
- New project-wide lint rule `unused-global`: an unused global const / var / type (backlog #5a). Rule count 291.
- `run_rename_field_dirword.ps1`, `run_grammar_dirword_remainder.ps1`: guards for directive words used as record fields / names (grammar 1.4.0 already fixes them; tests only).

### Removed
- Rule `inline-comment-in-multiline-args` retired (owner decision, 1.40 IDE test): its premise - that YADF reflows the next element into a trailing `//` comment inside a multi-line argument list - is false (YADF 1.0.20 keeps `'', // c` and `Foo(1, // c` unchanged). The check, its fixer and catalogue/profile/README rows are gone; rule count 292 -> 291 (198 built-in + 93 external, 247 default-on, 110 fixable). Lint rule change only, no extractor bump.

### Fixed
- `unit-missing-from-uses` no longer reports a name whose unit is listed with blanks around a dot (`System      .Generics.Collections`, legal for dcc; YADF YadfMain.pas x4): the uses-text tokenizer (`DRagLint.Core.UsesInsert`, shared with the IDE quick-fix and the LSP code action) joins `A  .  B` into `A.B`. Lint-time only -- the extractor already stored the clean name, no extractor bump.
- `large-magic-number` no longer reports float literals (`0.1`, `1.5e3`): the query now exempts anything with a `.` or exponent, matching the rule name and message (ORM3 BASICS.PAS 389-391 false positives).
- `lint-all --json` keeps stdout a single JSON document (LINTJSON-STDERR); output-file encoding for the remaining verbs under `--output-encoding` (ENC-OUT remainder, `run_output_file_encoding.ps1`).
- `missing-doc` no longer reports an implementation-section method whose declaration is documented (GAP-MISSINGDOC).
- MCP `rename`: the multi-file apply is atomic and the probe step is bounded (MCP-RENAME, MCP-PROBE).
- LSP: the full-rules child has a stall budget and is superseded by a newer save; the child writes UTF-8 (`--output-encoding utf8`).
- IDE plugin never blocks the main thread on a slow engine: Structure outline and the no-LSP code-lens fallback run on workers; JobQueue / LspWriteQueue wait in 1 s idle slices (IDE-HANG residue, PLUG-INFWAIT).
- Hover at cursor: an answer arriving after the deadline is still delivered (late result).
- `usages --name` with no database now exits 2 with a message instead of searching nothing (USAGES-NAME).
- Index timestamps are UTC everywhere: new `DRagLint.Core.FileTime` (NowUtc / NowUnixUtc / FileMTimeUnix) replaces local-time stamps in 12 units (DST).
- Every index writer takes the index lock and refuses a config-redirected database: `purge-locals`, `fb-snapshot`, `refresh-findings`, `reconcile-project --db` (IDX-LOCK, CFG-DBREDIRECT); the plugin shows the refusal text (`ReindexResultText`).
- Plugin RefactorForm rename/extract preview runs the CLI off the main thread.
- Engine heartbeat: a status record (action, step, n/total) answered on a status-only pipe drag-lint-beat-*; the plugin (ProcRun, LspClient.IsStuck) kills only an engine whose status stopped moving, and the status bar shows it.
- Test harness: engine companion DLLs and rules are staged by `tests\autotest\lib\EngineCompanions.ps1`; battery and guard fixes.
- Three YADF lint false positives (fix/yadf-lint-fps): `cognitive-complexity` scores `else if` as +1 with no nesting increment (a flat 69-arm ladder was 2444); `function-result-not-set` no longer fires after `while True` / `repeat..until False` with no Break; `manual-inrange` skips Char operands (char-literal bounds) since Math.InRange has no Char overload. Guards `run_cognitive_else_if_chain.ps1`, `run_function_result_while_true_exit.ps1`, `run_manual_inrange_char.ps1`. No extractor change.

### Checked, already fixed on main
- RESOLVEDBS-DPROJ, LSP-SWITCH-MANIFEST, PROPTYPES-FILL, X26-STDOUT, MISSINGCTOR-FP, CONCAT-LOOP, GAP-RENAME-FIELD, TSITTER-DIRWORD remainder.
## v1.39.2-alpha -- 2026-11-01

Extractor 1.28.0-alpha: every index re-parses once (the grammar changed).

### Changed
- Grammar: tree-sitter-delphi13 v1.4.0 (12088ad). The 69 directive words (`message`, `platform`, `index`, `name`, `default`, `read`, `deprecated` ...) parse as ordinary names wherever a name stands (`Message: string;`, `Platform = Integer;` were parse errors); `var X: T library;` parses (kLibrary hint); Delphi 12+ multi-line strings (`'''`...`'''`) are their own token and an ordinary `'...'` string stops at end of line, so an unterminated string is a local error instead of swallowing the rest of the file. The parser DLLs in `third_party\dll`, `dll-win32`, `dll-win64` are rebuilt from it.

### Not changed (checked)
- A comma list of names (`A, B: Integer;` in a record, class, class var, var, parameter or local list) already emitted a symbol per name under the old and the new grammar (docs\INBOX-extractor-multi-name-field-list.md did not reproduce); guard `run_extractor_multi_name_fields.ps1` pins it.
- The preprocessor's multi-line string neutralisation stays: the directive lexer still needs it (an `{$IFDEF}` written inside a multi-line string must not become a live directive), and the v1.4.0 grammar parses the neutralised literal.
## v1.39.1-alpha -- 2026-10-31

Fix cycle for the 1.39.0 known issues and the battery fails. Extractor (1.27.0-alpha) and resolver unchanged: an index built by 1.39.0 is current.

### Fixed
- A background rule-cache warm (`warm-rule-cache --detached`, what `index --rule-cache-warm background` starts) now opens the maintenance control channel: `shutdown` (with or without `--db`) lists and stops it at once (exit 4), so it no longer keeps the engine image locked until it ends. An `index` of the same database stops a stale warm when it takes the writer lock: asked over its channel when that engine's status names only this database, else stopped when it runs the same engine file (the 1.39.0 rule). Guard `tests\autotest\run_warm_and_watch_release.ps1` (W0-W5).
- `index --watch` holds `<db>.indexing.lock` only DURING a tick; between ticks a second `index` of that database (IDE save-reindex, agent reindex) runs instead of exiting 2. A tick whose lock another run holds is skipped with one line (`tick skipped: another index run is writing ...`) and the next tick catches up. Guard `run_warm_and_watch_release.ps1` (W6-W8).
- `index --all --jobs N`: the section children share the parent's stdout, and the RTL's 128-byte text buffer sent a long line out in pieces, so children tore each other's lines (a stage line spliced into a section summary; battery `run_index_file_failure_exit` A2, intermittent). Standard output and error now use a 16 KB buffer, so a line reaches the handle in one write.
- `pp-profile --dproj <x.dproj>` now describes the compiler `index --project` uses for that same .dproj (its ProjectVersion, through the one ProjectVersion table), not the installed Delphi; before, a ProjectVersion 19.5 (Delphi 11) project showed `compilerversion=37` while the index preprocessed it at 35. `--target-compiler` still wins. Guards `run_index_all_project_version.ps1` (block 7), `run_index_inc_value_defines.ps1`.
- ProjectVersion `20.5` (what RAD Studio 37 writes since its 2026-10 update, e.g. a re-saved Delphi 13 project) maps to Delphi 13 / CompilerVersion 37. It was missing from the table: `--target-compiler auto` refused such a project, and `index --project` fell back to the INSTALLED Delphi (wrong on a box whose installed Delphi is not 13). Delphi 13 = 37 (VER370), Delphi 12 = 36, Delphi 11 = 35 (ProjectVersion 19.3-19.5). Guard `run_index_all_project_version.ps1` (block 6).
- `serve` (MCP): a `tools/call` whose `arguments` is not an object (a string, an array, a number) leaked one JSON object per call. Guard `run_mcp_args_leak.ps1` (150,000 calls: +0 MB, was +18 MB).
- `shutdown` listed every engine as `lsp`; it now names each engine's role (`lsp`, `index`, `lint-all`, `cycles`, `warm-rule-cache`) from a `status role` request on the control channel (a plain `status` reply is unchanged; an engine older than 1.39.1 is listed as `engine`). Guards `run_warm_and_watch_release.ps1` W1b, `run_control_channel_guard.ps1` D2b / W1d.
- CHANGELOG: a guard path in an older library-resolve entry had a BEL and a bare CR where `\a` and `\r` had been (`tests\autotest\run_library_resolve_marker.ps1`).
- Test battery (1.39.0 fails, none of them an engine regression): `run_dataflow_facts` restamps the CURRENT extractor version instead of a pinned `1.26.0-alpha`; `run_project_context_guard` measures this tree's build, not the main tree's deployed exe (the cause of the `run_exe_freshness` fail); `run_explicit_db_strict` T8 runs a private engine copy without the engine-dir `drag-lint.json`, whose built sections made the list "not all stale" (control V8 added); `run_index_inc_value_defines` asserts the PR #8 behaviour (ProjectVersion 19.5 preprocesses at CompilerVersion 35) with a `--target-compiler 37` positive control; `run_flag_verb_map` pins `--target-compiler` as a pre-dispatch flag; `run_resolver_version_guard` classifies `FindPropertyFillCandidates` (prop-types stage, own `PROP_TYPES_FORMAT` stamp) as not resolve surface; the featuregen frozen help reference re-freezes the twelve help lines 1.39 changed on purpose (`index` x3, `shutdown`, `usages`, `outline` x2, `query unit-usage`, `hover`, `find-callees`, `callgraph`, `--fail-on`); `run_watch_scope_reset` lets two ticks run after its edit is picked up (it relied on the old 128-byte output lag for its idle ticks). `run_docs_sync_guard` was already green on main (564ed9b0).

### Known issues
- `--version` still shows `1.39.0-alpha` (the `+x1.27` build-metadata form waits for the owner's consumer audit).
- Withdrawn from 1.39.0: "`serve` (MCP): an exception inside a tools call may send a second reply". Not reproduced: every reply in `DispatchToolsCall` ends its path, a failed write is swallowed, and ten malformed or failing calls each got exactly one reply.

## v1.39.0-alpha -- 2026-10-30

Extractor 1.27.0-alpha: every index re-parses once.

### Known issues (fixes planned for 1.39.1)
- A background rule-cache warm (`--rule-cache-warm`) is not stopped by `shutdown --all`, keeps the exe image locked, and `index` does not stop a stale warm of the same database.
- `index --watch` holds the database writer lock for its whole lifetime, so a second `index` (LSP or agent reindex) on that database exits 2 until the watch ends.
- `serve` (MCP): an exception inside a tools call may send a second reply for the same request id (unconfirmed).
- `--version` shows `1.39.0-alpha`; the planned `1.39.0-alpha+x1.27` form (extractor version as build metadata) is not in this build.
- Some test-battery scripts fail on this build (dataflow facts, docs-sync, exe freshness, explicit `--db` strictness, featuregen, flag/verb map, index exit codes, resolver version guard); each is being triaged and fixed in 1.39.1.

### Added
- IDE plugin About window: a link at the top ("For help and additional information refer to: https://www.delphi-rag-lint.com") and a Website (Help) button open the website.
- Property types filled at index time (prop-types): a re-published property (`property Foo;` in a descendant) gets the full declared type of its CLASS ancestor at index time, never a cached miss; `hover --write-back` is retired (exit 3).
- Preprocessing for the TARGET Delphi, from outside PR #8 (Jonathas Paiva): `VER<N>0` / `CompilerVersion` / `RTLVersion` follow `--target-compiler`, else the `--project` .dproj ProjectVersion, else the installed RAD Studio (`cv=<N>` fingerprint limb when not 37). Overloads pair with their bodies by parameter SHAPE; under `index`, symbol_facts come from the preprocessed parse.
- `index --all` preprocesses each section for ITS OWN Delphi (.dproj ProjectVersion), also in `--jobs` children, which now carry `--target-compiler`; from outside PR #11 (Jonathas Paiva), re-implemented.
- LSP: with an explicit `--db` list that names no `library-<Platform>.sqlite`, the active platform's library falls back to the context defaults (that platform only; notice `library from context defaults`).
- `index --rule-cache-warm background|wait|off` and the `warm-rule-cache --db <project.sqlite> [--library-db <lib.sqlite>] [--detached]` verb (Jonathas Paiva, PR #1). The `lint <file>` rule-cache warm that ends every project index run recomputes the whole-project rules and ran in full on every run (252 s on a 2,218-file closure against a 1-7 s index); `background` hands it to a DETACHED engine and the run returns at once, `off` skips it, `wait` (the default) is the previous behaviour; `DRAGLINT_RULE_CACHE_WARM=<mode>` sets the default (a bad value exits 2 naming its source). One background warm per index: a newer one stops the older, named by `<db>.rule-cache-warm.pid`, only when that pid runs the same engine file. Applies to each project section of `index --all`. Guard `tests\autotest\run_rule_cache_warm_background.ps1` (B0-B14).
- `outline --kind <k[,k...]>`, `--no-locals` and `--limit N`; `usages --limit N` (JSON: the first N rows of each group, `declarations` included, plus `limit` and `totals`); `query unit-usage --limit N` (the first N importers, full counts kept). Without the flags every answer is unchanged. Guard `run_output_caps.ps1`. Thanks to Jonathas Paiva (PR #3).

### Changed
- Index throughput, from outside PR #10 (Jonathas Paiva), re-split onto main without PR #9 (lane p10): string_literals FTS5 triggers deferred during a CLI walk -- one rebuild after a bulk load, a targeted patch after an incremental one (crash debt in schema_meta `fts_rebuild_pending`, settled by the next writer); file transactions batched as savepoints under one outer transaction (256 files or 5 s); six missing FK child indexes and `idx_files_path_lower`; a stamp fast path (`files.size` + mtime, no read; same .inc-context / include-origin guards as the full test); facts-pass memos; FindUnitFile memoised per closure walk. p10 alone needs no extractor or resolver bump (a full `--rebuild` is row-for-row identical to main; the 1.39 bump is prop-types/#8's). Deferred from #10: symbol-id reuse + scoped call widening, scoped purity + canonical witness (resolver bump), closure_cache, calls-pending mark, resolver file-cache bound. Guards: run_index_stamp_fast_path, run_fts_targeted_patch.
- Lint, from outside PRs #5 / #6 (Jonathas Paiva): inline variables in the type map; numeric sums no longer flagged by `concat-in-loop`; inline const literals; the exception-prefix rule works without an index; battery environment gaps end in SKIP and load-sensitive runners run serially.
- `query unit-usage` reads only the refs that can name an export (`ISymbolStore.FindRefsNamingInFiles`, filtered in SQLite) and matches them through a dictionary: 13 s -> under 1 s on a unit with 208 importers, answers byte-identical. Guard `run_unit_usage_reads_only_matches.ps1`. Thanks to Jonathas Paiva (PR #3).
- **Exit codes, a behaviour change scripts may notice** (Jonathas Paiva (PR #4)). The read-only verbs follow grep: `0` answered with results, `1` answered EMPTY / NOT FOUND, `2` usage error or a missing / OLD-SCHEMA `--db`, `3` FATAL. Documented in `--help` ("Exit codes of the read-only query verbs"), README, `docs\AI-USAGE.md` and `docs\wiki\query-find-callers.md`.
  - `1 -> 2`: a single `--db` that fails the read-only open (old schema) on `query find`, `query typecat`, `surface`, `context`, `dump-refs`, `doc-drift`, `dump-call-edges`, `find-callees`, `ambiguous-calls`. `1` stays reserved for an empty answer. Guard `tests\autotest\run_explicit_db_strict.ps1` (T5 stale matrix, T8/P8).
  - `1 -> 2`: every `query` form when the MANIFEST resolved a list whose every database is at an old schema (it printed `0 caller(s)` and exited 1). A database the probe cannot open counts as stale and is skipped, never a FATAL. Guard `run_explicit_db_strict.ps1` (T8).
  - `0 -> 2`: `callgraph --format` other than `text` / `json` (the flag was parsed and ignored; `--format dot` printed the text tree). `--format json` equals `--json`; dot / mermaid: `reverse-calltree`. Guard `tests\autotest\run_callee_graph_outputs.ps1`.
  - NOT changed, by owner ruling (2026-10-30): a stdout pipe the reader closes early (`| head`) stays FATAL `3` -- PR #4 proposed `0`, which would let `lint x.pas | head` with findings read as clean under pipefail / CI. Pinned by `tests\autotest\run_closed_pipe_keeps_exit3.ps1`.
- `index --project` / `index --scan-libraries-*` print their scope CAPPED at 20 entries plus `... and N more`; `--dry-run` still lists every entry (Jonathas Paiva (PR #4)). Guard `tests\autotest\run_index_scope_listing_cap.ps1`.
- Numbers print with `.` decimals and `,` thousands on every machine (stage timings, `Done.`, section summaries, contrast ratios): the engine sets them at startup. This also means a numeric flag value is parsed with `.` whatever the OS locale (Jonathas Paiva (PR #4)).
- `query --name` text rows carry `(path:line)` before the `[impl-only]` / forward suffixes; the MCP `find_symbol` tool returns `path:line:col` (Jonathas Paiva (PR #4)). Guard `tests\autotest\run_output_locations.ps1`. Left out at review: the PR's `path` JSON key and full-path text rows on `query find-callers --resolved` (`resolution` stays the LAST key by owner ruling; `file` stays the file name, and plugin / compare scripts parse the text rows).

### Fixed
- `index --target-compiler <token>` refuses a version token it cannot resolve with exit 2, as lint / lint-all / rules do; it used to index at the installed Delphi and stamp that `cv=` (guard `run_index_target_compiler_bad_token.ps1`). `auto` that maps to nothing stays silent.
- `serve` reads each request as UTF-8 (MCP frames stdio as UTF-8). It read stdin in the ANSI code page, so a non-ASCII character in a request (an e-acute sent as C3 A9) reached the tool as two characters; found reviewing PR #3. Guard: `tests\autotest\run_serve_wire_utf8.ps1` S4.
- **A file is found in the index whatever mix of long and 8.3 short path components names it**
  (no version constant moves). Jonathas Paiva (PR #7). Windows names a file both by its long path
  and by 8.3 short components (`C:\Users\JONATH~1.SIL\...`), and a path can MIX them: an index stores
  paths as its run was given them -- `%TEMP%` hands out a short first component on some machines --
  and a later lookup arrives in another mix (a process CWD is reported long). Both lookups compared
  text, so `convert-apply` said "MyForm.pas is not covered by any supplied --db" about a file the
  `--db` held, converted nothing, wrote no backup and exited 0, and `lint --db` ran store-free. On a
  miss, `TSQLiteSymbolStore.FindFileIdByPath` and `DbContainsFile` now compare the rows with the same
  file name by canonical LONG path. Stored paths are not rewritten. `run_convert_apply` and
  `run_convert_apply_multidb` go green. Guard: `tests\autotest\run_file_lookup_8dot3.ps1`
  (SKIPs where the volume makes no 8.3 names).
- **One `index` run per database, refused at the start**. Two runs on the
  ProjectA database met on 2026-10-09: the second parsed every file and only then died with `database
  is locked` (exit 3), and while they overlapped the index answered with a third of its rows. A run now
  holds `<db>.indexing.lock` (no sharing, delete-on-close, released by the OS however the process
  ends); a second `index` on the same database exits 2 at once (inside `index --all` that section is reported FAILED and the run exits 1). Readers never take it, and a run gives the lock back as soon as its writes end -- before the rule-cache warm, and after each `index --all` section (guard `run_index_lock_released_before_warm.ps1`). Guard:
  `tests\autotest\run_index_concurrent_lock.ps1`. Jonathas Paiva (PR #7).
- **`index <folder> --db <projectDb> --rebuild` no longer empties the project index before refusing**
 . The folder-into-project refusal ran after `Migrate`, the fingerprint stamp and
  `--rebuild`'s `ClearAllFiles`, so it exited 2 with `--rebuild: cleared N indexed file(s)` already
  printed -- measured 2 -> 0 files on a fixture. The refusal is now decided first, from a read-only
  look at `scan_type`, before anything writes. Guard:
  `tests\autotest\run_index_folder_refusal_before_write.ps1`. Jonathas Paiva (PR #7).
- **The one-writer lock (PR #7) leaves `index --dry-run` alone and names a lock that is still being deleted**.
  `--dry-run` writes nothing (an in-memory store), so it no longer takes `<db>.indexing.lock` and no
  longer exits 2 beside a live writer. A lock file whose delete is still pending (its holder closed it while a
  scanner held it open) answered ACCESS_DENIED and was reported as "cannot create the lock file ... Access
  is denied"; the run now retries for ~2 s and then says another run is just finishing. Maintainer follow-up to
  Jonathas Paiva (PR #7). Guard: `tests\autotest\run_index_lock_dryrun_pending.ps1`.
- E2010 on a RAD Studio 13 build: three `if C then X else nil` expressions rewritten as typed statements (reported by Jonathas Paiva). `convert-apply` pas_uses no longer reports a typed const's `typed` modifier as its visibility.
- `compile-check` with a relative target that has a directory (`proj\uGreet.pas`) printed finding paths with the directory repeated (dcc64 prefixes it); the compiler now gets the full path and only bare names join the project dir.
- `index --all --jobs N` passes `--rule-cache-warm` to each section's child, which re-parses its own arguments; before, a `--jobs 2` run warmed in the run (guard B13).
- The detached warm sends its output to NUL BEFORE the output encoding is installed; on 1.38 the encoding install hit the no-console handles first and the warm died before writing anything (guard B2).
- A previous warm is recognised as the same engine by FILE IDENTITY (volume + file index), not by path text: an engine started by its 8.3 short path or through a junction left its own earlier warm running (guard B14).
- `serve` (MCP stdio) writes its replies as UTF-8 bytes whatever `--output-encoding` says; under `--output-encoding utf16` (or `"outputEncoding": "utf16"`) every reply went out as UTF-16LE. Guard `run_serve_wire_utf8.ps1`. Thanks to Jonathas Paiva (PR #3).
- Name-based `query find-callers` answers ONCE across every `--db`: one JSON array (`[]` when empty -- it printed nothing; exit stays `1`), or every store's rows plus ONE `N caller(s)` total (with the resolution tally) instead of one per store (Jonathas Paiva (PR #4)). Guard `tests\autotest\run_find_callers_json_one_document.ps1`.
- A query on a project index says once, on stderr, when the index holds files OUTSIDE the project's compile closure -- the current-index branch of the freshness note never read `out_of_closure_count` (Jonathas Paiva (PR #4)). Guard `tests\autotest\run_query_notes_out_of_closure.ps1`.
- stderr notes (freshness, resolver, `lint`'s closing note) are flushed before stdout, so a merged `2>&1` stream no longer cuts a note at byte 128 (Jonathas Paiva (PR #4)). Guards `run_query_notes_out_of_closure.ps1` (6c), `tests\autotest\run_lint_note_not_interleaved.ps1`.
- `reverse-calltree --direction callees --format dot|mermaid` draws caller -> callee (Jonathas Paiva (PR #4)). Guard `run_callee_graph_outputs.ps1`.
- The resolver freshness note names the engine by its product version and the edges by the resolver's (Jonathas Paiva (PR #4)). Guard `tests\autotest\run_resolver_note_names_versions.ps1`.
- Docs: `lint` without `--fail-on` exits 1 on ANY surviving finding (the docs said 0); `find-callees` prints one line per call SITE -- distinct list: `callgraph --qname X --direction callees --depth 1` (Jonathas Paiva (PR #4)).
- `build\stage-engine.ps1` never launches a fresh file that is not an executable image (no `MZ` header): the battery left a modal "Unsupported 16-Bit Application" box on screen (Jonathas Paiva (PR #4)). Guard: a new check in `tests\autotest\run_engine_hold.ps1`.

### MCP
- **`find_callers` answers from the call graph.** It matched refs by NAME with no
  kind filter, so writes, same-named locals and any other identifier counted as callers.
  It now returns the callers `query find-callers --resolved` returns (the shared
  `DRagLint.Query.Callers`), callbacks marked; only when nothing resolves does it fall
  back to the name match, filtered as the CLI filters it and SAID to be a name match.
  `DropRefsThatCannotBeCallers` and `CollapseRefsAtSameSite` moved from the CLI into
  that unit so both paths filter alike.
- **A read of a same-named local is no longer a callback reach** -- in `find_callers`,
  `query find-callers --resolved` and the hover alike (the shared
  `ResolvedCallersForName`): `if Run > 0` in a routine with a local `Run` was listed as a
  `[callback]` of every routine named Run. The CLI still lists a local's writes when the
  name has one (D31); the MCP tool, which answers "who calls this method", leaves local
  and parameter targets out.
- **`get_context_bundle` returns the content.** It, and `context --format json`,
  returned only counts. The JSON now adds `doc`, `surface`, `slice`, `callers` and
  `impact` after the unchanged summary keys.
- **A tool that raises no longer ends the server.** There was no `except` in the
  unit: an exception reached the CLI's top-level handler and the process exited. The call
  now answers `isError: true` with the reason, and the next call is served.
- **Read-only, no Migrate, old schema refused, freshness said.** `serve --db` and a
  per-call `"db"` opened the shared index for WRITING and migrated it on every open. Both
  now open it read-only like the CLI's read verbs, refuse an old schema naming it, and add
  the freshness note as a second text item when files changed since indexing.
- Guard: `tests\autotest\run_mcp_answers.ps1` (M1-M6; red before).
- Maintainer check (review 2026-10-30): `rename_symbol` with `dry_run=false` still rewrites the declaring and the calling unit with the store opened read-only, and leaves the index DB byte-identical (the 1.38 engine changed it). Guard `run_mcp_answers.ps1` M7, the dry run as its positive control.

### Churn after the re-parse (expected, not a regression)
- `type_use` rows grow: one walk now emits the header type references of every implementation routine header.
- autodoc `Used by:` lists can change on the next autodoc run: overloads now pair with the right bodies, so callers attach to the right overload.

## v1.38.1-alpha -- planned

### Planned
- Downgrade fixes: `compat` rules (`compat_since`) that rewrite syntax the `--target-compiler` cannot take back to classic syntax -- `if` expression, `is not`, `not in`, `Contains`, `InRange`, digit separators, inline `var`. Registry entry `compat-downgrade-fixes`.

## v1.38.0-alpha -- 2026-10-29 (owner IDE test build; not yet released)

### Added
- Interface dispatch (RB-5, resolver 1.17.0-alpha): `find-callers` lists the sites that reach a method only THROUGH the interface method it implements as a separate `via <IFoo.Bar> dispatch` group; `--json` rows gain `via`, `via_kind` (`interface`) and, for an ambiguous `implements` edge, `via_edge` (before `resolution`). `impact` lists an interface method's implementors and an implementor's interface sites (`--format json`: `implementors`, `via_dispatch`); `context` adds `## Callers via interface dispatch` sections; `call-path` follows an interface method to its implementors. The resolver now writes `implements` edges for GENERIC interfaces (`IStore<T>`) and narrows same-arity overload ties by parameter types / argument shapes. Remedy for existing DBs: `index --all --resolve-only` (no re-parse).
- `gain [--since yyyy-mm-dd] [--json]` and a per-user usage log (`%LOCALAPPDATA%\drag-lint\usage.log`, opt out with `DRAGLINT_USAGE_LOG=0`): `context`, `query` (`--name`, `--text`) and `find-callers` append one best-effort line (tokens returned, source units/bytes avoided); `gain` sums them per verb and day (guard `run_gain_verb.ps1`). A log failure never changes a verb's output or exit code.
- Every capped list says so: `context` prints `## Callers (N of M)` plus `-- K omitted by cap C; rerun with --max-callers M` and its `--format json` carries `omitted` / `cap`; `query --text` and `top` print `-- at least N omitted by cap C; rerun with --limit M` (stderr under `--json`, so the array stays parseable). Exit codes are unchanged (guard `run_cap_reporting.ps1`).
- Every `--json` caller/callee row carries a derived `resolution` key, always LAST: `exact` | `ambiguous` | `external` | `name-only` (XERJ item 3). Surfaces: `query find-callers` (with and without `--resolved`), `find-callees`, `usages`; the `context` JSON gains `caller_resolution` counts and its markdown marks non-exact callers. Text totals read `N callers (a exact, b name-only)`. Derived from `call_edges` / `refs.external_target` / `refs.symbol_id`: no resolver write, no extractor change. The pinned key order in `run_query_callers_shared_guard.ps1` gained `resolution` last, by owner ruling (2026-10-28). Guard `tests\autotest\run_resolution_kind.ps1`.
- `query --text ... --near <QName> [--hops 1..3] [--hops-uses] [--near-boost]` keeps only text hits in routines within N call-graph hops (callers and callees, default 2, max 3) of a symbol; `--hops-uses` adds unit-uses edges, `--near-boost` ranks instead of filtering; rows print `hop=N` (`--json`: `"hop"`). New reader `ISymbolStore.FindSymbolsWithinHops`; no extraction change (guard `run_query_text_near.ps1`).
- `query --concept "<words>" [--limit N] [--kind k,...] [--json]`: concept search -- BM25 over identifier words (camelCase split) and doc-comment summary/remarks, porter-stemmed, AND pass then OR fill. New derived tables `symbol_search` / `symbol_search_fts` are filled by a `search` stage after `purity` on every index run, so an existing index gains it with one `index` run and no re-parse (no schema or extractor version bump). Exit 0 hits / 1 none / 3 not yet built. Wiki `concept-search`.
- `overview --db <db> [--max-rows N] [--json]`: one bounded call for an agent's first turn -- freshness, symbols per kind, units by dependency layer (a unit in or above a cycle sits in the final `cyclic` row), top fan-in, entry points (program, initialization/finalization, dfm event handlers) and forms. Every section is capped (default 20 rows) and says `N omitted by cap M; rerun with --max-rows K` (`--json`: `total`/`cap`/`omitted` per section); exit code unchanged. Guard `run_overview.ps1`.
- `mcp-config --cursor` writes the MCP entry into `~\.cursor\mcp.json` (`"mcpServers"`, the VS Code entry shape); `--all` now covers Claude Code, VS Code and Cursor (a client that is not installed is `skipped`). New verb `init --project <file.dproj> [--dry-run]` runs `register-project --apply`, `index --project`, `resolve-dbs --project` and `mcp-config --all --db <that index>` in one command (`--dry-run` prints the four commands and runs none). Guards `tests\autotest\run_mcp_config_verb.ps1` (MC-CURSOR-*) and `tests\autotest\run_init_verb.ps1`; wiki `init-verb`, registry entry `init-wiring` (XERJ item 8).
- `--output-encoding` now covers files a verb writes (`--output` of lint / lint-all report / sql / query and the CSV/text reports; ki-outenc): ascii writes `\uXXXX`, utf8 / utf16 write raw bytes, never a BOM. An ascii run that loses characters prints one stderr warning (count + the switch + the `outputEncoding` key); a JSON `--output` file gains `"lossy_output": N`. Stdout JSON does not carry the count (it streams before the total is known).
- featuregen `check --level full` judges docs prose for drift (lane ki-docscheck): C1 a `--flag` written beside `drag-lint <verb>` must be on that verb's `--help` block; C2 a quoted `%LOCALAPPDATA%\...` / `%APPDATA%` / `%TEMP%` path must occur in the sources; C3 "Planned" / "until then" / "not yet" / "coming" on a shipped entry fails; C4 notes shipped entries verified before their verb's source changed. Waivers, each with a reason: `features\docs-check.json`. See `docs\wiki\featuregen.md`.
- Maintenance control channel widened (DEC-13, owner 2026-10-28): `index` (single root, `--project`, `--all` incl. the `--jobs` pool) and `lint-all` open the control pipe, so the maintenance verbs (`drag-lint` + the word for stopping engines, `--all`) and `ide-release` ask them to stop cleanly instead of killing them. `index` stops between files (database consistent, WAL checkpointed, no sidecar, the same command resumes, exit 4); `lint-all` stops and prints the partial findings (exit 4). `build\stage-engine.ps1` and the installer stop engines channel-first and kill only as the last resort.
- `index --all` section summary line gains `committed=` (after `up-to-date=`): attempted files whose rows actually landed this run (DEC-15, plan task T6). `attempted - committed` = rolled-back files, so a failed parse is visible at a glance; equals `attempted=` on a clean run. Other fields keep their meanings. No JSON summary exists for this line.
- Library-first resolve, lane lf-ready: `index` probes the platform library of a `libraryResolve` section BEFORE the walk (`DRagLint.CLI.LibraryReady`: ready / missing / unreadable / schema-old / rebuilding / stale-extractor / newer-than-engine / never-completed; a library built by an older extractor is NOT ready) and prints `library: <path> (<platform>) READY|NOT READY -- <why>`. Not ready = continue against the project only and say `library: PENDING`; `--wait-library <min>` polls every 30 s, `--require-library` exits 2. The library PLATFORM is project-authoritative (`--platform`, the project DB's `plat=` stamp, the .dproj `<Platform>`, then the manifest default) instead of the CWD guess. `index --all --dry-run` prints `library: <path> (<platform>, <state>)`. Guards `run_library_readiness.ps1`, `run_index_library_platform_from_dproj.ps1`.
- Type-level `dl:ok` review (ENUMRULES, owner rule): one `// dl:ok <rule-id> -- <reason>` on an enum TYPE declaration line reviews every `unused-enum-value` / `enum-ordinal-cast` finding of that type, in any unit (`lint`, `lint-all`, `lint-project`, LSP gutter). Findings carry the type as a scope (`TLintFinding.ScopeFile` / `ScopeLine`, rule cache `scope_file` / `scope_line`); verified against the type line's hash; `lint-all` reports a type marker that suppresses nothing as `review-marker-unused`, `lint <file>` does not judge it. Wiki `Type-Level-Review-Marker`; guards `tests\lint-project\enum-type-marker\run_enum_type_marker.ps1`, `run_unused_enum_value.ps1`.
- `convert-apply`: `#migrate Old -> New[, Unit]` renames a TYPE, enum or other identifier in the `.pas` code (owner ruling D2; INBOX converter-to-engine-migrate-type Q1, which was a silent no-op at file scope): a file-scope rule, or an in-block one naming a uses unit or targeting an enum value, renames every bare `Old` token (var/param/field/result types, casts, `is`/`as`, generic arguments, enum literals; never comments or strings) when `New` resolves in a `--db`, maps an enum pair member by member on the name after the lowercase prefix (explicit member lines override), and adds the declaring unit to uses. Every site not renamed (target unresolved, member unmatched, qualified `Unit.Old`, `Old` declared in the unit) is an `items[]` `migrate-check`. `convert-validate` no longer warns on a plain in-block `#migrate` with uses units. `info --json` capability `migrate_identifiers`. Guard `tests\autotest\run_convert_apply_migrate_type.ps1`.
- LSP answers like the IDE: each file's context (startup `--project`/`--platform` > client `initializationOptions` / `workspace/didChangeConfiguration` section `dragLint` / `workspace/executeCommand draglint.setContext` / the IDE's `.delphilsp.json` in proxy mode > owning `.dproj` > `<Base>.dlcontext.json` (no .dproj) > `%LOCALAPPDATA%\drag-lint\context-defaults.json` > Win64 placeholder) selects THAT project's DB + THAT platform's library DB; another project's index never answers hover, definition, references, completion or caller counts. Unknown project -> library only; no library for the platform -> library answers refused. Each case says so once (`window/showMessage`), in a hover footer `context: <project|none> -- <platform> [default]`, and in the new `draglint/context` notification `{project, platform, config, source, notice}`. A project DB that needs re-resolve is re-indexed by a separate `drag-lint index --project` process in the background (one run per DB, no retry after a failure). Guards `tests\autotest\run_lsp_context_isolation_guard.ps1`, `run_lsp_context_reindex_guard.ps1`.
- `find-callees` lists library-bound callees after the resolved ones, marked `(library` (`--json`: `"external": true`, `"via": "edge"|"oracle"`). `edge` = the stored `refs.external_target`; `oracle` = bound at read time when the library index is named (a second `--db`, or `--library-db`) from `refs.receiver_type_text`. With no library open the text ends `M external (library not open)`. Guard `tests\autotest\run_find_callees_external.ps1`.
- `--target-compiler <ver|auto>` on `lint` / `lint-all` / `rules` and the config key `"target_compiler"` (profile-overridable; the command line wins): the oldest compiler the code must compile on -- a product version (`13`, `12`, `10.4`, `XE7` ...), a CompilerVersion (`37`, `36` ...) or `auto` (the `.dproj` ProjectVersion). A modernize finding whose advice needs a newer compiler is not reported (sidecar / catalog key `needs_compiler`, also per `fix` entry); an inline-`var` fix (33) is skipped and counted. `rules --json` rows gain `needs_compiler`, `compat_since`, `target_active` and the root `target_compiler`. Category `compat` and sidecar key `compat_since` are registered for the downgrade rules (separate registry entry, 1.38.1). Default 37 = unchanged output. Resolver `DRagLint.Lint.TargetCompiler.ResolveTargetCompiler` takes the project-context `targetCompiler` too. Guard `tests\autotest\run_target_compiler_guard.ps1`.
- Manifest section key `"libraryResolve": true` (default false; the 2026-10-25 no-attach ruling stands): `index --all` / `index --project` open the platform library as an extra store for the call-resolve pass. Guard `tests\autotest\run_library_resolve_key.ps1`.
- Library-first resolve, marker (lane lf-marker): a `libraryResolve` section whose platform library is NOT ready (missing, rebuilding, stale extractor, never completed) is resolved without it and the project DB is marked `schema_meta.library_resolve_state` = `pending` (JSON: `state`, `platform`, `library`, `reason`, `library_fingerprint_seen`, `engine`, `since_unix`, `last_check_unix`; no schema bump). The writer says on stderr that the result is INCOMPLETE; the next `index --project` / `index --all` run re-resolves it once the library is ready (the `--resolve-only` pass, even when no file changed) and sets `bound`; still not ready keeps `pending` and refreshes `last_check_unix`. Read-only verbs never write it: they print one stderr NOTE, object `--json` envelopes (`sql`, `schema`, `deps-report`, call-graph verbs) carry `index_notes: [{kind:"library-pending"...}]`, and `info` reports verdict `library-resolve-owed` with `library_resolve` {state, reason, library_state}. Guard `tests\autotest\run_library_resolve_marker.ps1`.
- Library-first resolve, docs (lane lf-docs): new wiki page `library-first-resolve` (probe, `--wait-library` / `--require-library`, the `library_resolve_state` marker, the `info` verdict `library-resolve-owed`, the `context` notice); the `index` feature entry lists `--wait-library` / `--require-library`; AI-USAGE and the DB schema page name the `schema_meta` key.
- Rule `unit-missing-from-uses`: a name the file uses is declared in a unit the file does not list in `uses`. `lint`, `lint-all` and `lint --fix` add the unit to the right section (interface or implementation) and refuse a fix that would create a circular unit reference. The LSP offers it as a quick-fix code action, and the IDE plugin as Ctrl+Alt+U (section-aware). Precision guards: unindexed uses, names declared only in text, built-ins, RTL rank. Guards `run_unit_missing_from_uses.ps1`, `run_lsp_missing_uses_code_action_guard.ps1`.

### Changed
- Fixed: the sql verb now answers an FTS5 `MATCH` query (it was refused with "PRAGMA is not permitted (data_version)"). The authorizer permits the FTS5 module's own `PRAGMA data_version` only while a SELECT is being prepared; a user-written PRAGMA and every write stay refused. Guard `tests\autotest\run_sql_verb_guard.ps1` check 2b.
- Purity: a paren-less read of a procedural-type value (`Result := F;` with `F: TPlainFunc`, `Result := pHolder.FGet;` with a method-pointer field) is an implicit call to an unknown target and scores unknown (`?`, witness `reads procedural variable ...`) instead of effect-free (BACKLOG-TRIAGE-2026-09-28 FIX-3 part 2). `reference to` types, `Assigned(P)`, `@P` and `P = nil` / `P <> nil` stay effect-free. Resolver surface: INT bumps `DRAGLINT_RESOLVER_VERSION` once. Guard `tests\autotest\run_purity_proc_type_call.ps1`.
- Comment anchors survive rewrites (DECISION-2026-10-28, D7): the unused-local autofix keeps a trailing `// dl:` comment (bookmark or review) as an own-line comment instead of deleting it with the declaration; `document --apply` no longer copies an own-line `// dl:` marker above a method into the generated `<summary>` and inserts the doc block above the marker.
- `index --all` always runs library sections before project sections (a stable partition after `--only`; with `--jobs N` the last library child is reaped before the first project child starts), so a project resolve pass finds its platform library READY. Fixes the platform of a `libraryResolve` closure section: it came from the CWD / manifest default (Win32 for a Win64 project); it is now the explicit `--platform`, else the section .dproj active platform, else one visible NOTE (never a silent default). Guard: `tests\autotest\run_index_all_library_first.ps1`.
- `unused-enum-value` is ON by default (owner, 1.38). A filler value named for its own ordinal (`Dummy0` at 0, `None64` at 64 -- padding so a real value lands on a stored DB ordinal) is never reported. ORM3 measurement in the lane report.
- The `Called from:` name bucket drops a candidate whose recorded receiver type (`refs.receiver_type_text`) is a type declared in the same index and unrelated to the target's owner (not the owner, an ancestor, or a descendant); a library type (not declared in the index) is kept, marked `?`. Autodoc text moves only on an index re-resolved by the 1.16 resolver. Guard `tests\autodoc\run_called_from_type_filter.ps1`.
- Autofix (lane A7): every autofix is ON by default, the eight naming renames included. The config key `"autofix": [...]` is read and ignored (one stderr note); the new `"autofix_off": [...]` is the only brake (the IDE Options "auto-fix" boxes now save it). `--fix-naming` is accepted and does nothing. `rules --json` keeps `fix_opt_in`, always false (deprecated). Safety nets replace the gate: a rename a binary form file references is skipped (`skipped (dfm-referenced): N`; a text .dfm row is rewritten with the .pas), a field read bare inside a `with` is skipped (`skipped (with-block): N`), a text form beside the unit that the index does not hold and that names the symbol skips it (`skipped (dfm-unindexed): N`), the stale field-name-prefix "bare read may be left" warning is gone (the read is renamed), and the dry run prints `rename: N symbol(s) across M project(s)`. Guard `run_rules_fix_default_on.ps1` (was `run_rules_fix_opt_in.ps1`).
- `--help` names `--out-root <dir>` on compare (its code reads it); the flag-verb map baseline drops 104 -> 103 cells.
- `--help` names `--output` on lint-project and `--json` on check-ast and serve (every verb whose code reads --out / --json now shows it); the flag-verb map baseline drops 108 -> 104 cells.

### Fixed
- Fixed: two writers on one index DB (plugin job, `index --watch`, a second session) could fail a run with `FOREIGN KEY constraint failed` at the `search` stage: it read its candidate symbols before opening its write transaction, so ids the other writer re-issued in between were inserted dead. The transaction now opens before the reads (the backlog item-12 shape every other resolve pass already has). Guard `run_index_two_writers_fk.ps1` (stress: 6 of 25 victims failed before, 0 of 25 after).
- `concat-in-loop` type-aware drop (`DropNonStringConcat`) resolves a target's type per ROUTINE (own params/locals first, then the file map): a name declared with different types in different routines (`Findings: TArray<TLintFinding>` here, `TArray<TDocDriftFinding>` there) was file-wide ambiguous and the dynamic-array append kept firing. Guard `run_concat_in_loop_type_aware.ps1` gains local / var / out param cases + a string positive control.
- Rules: `is-prefix-not-boolean` reports the declaration only (no second hit on the definition); `pos-for-contains` no longer fires on a 3-argument (offset) `Pos`; `index-loop-to-for-in` no longer fires when the loop body resizes or edits the container (`Add`/`Delete`/`Clear`/`SetLength`); `ifthen-to-if-expression` also covers `X := IfThen(C, <literal>, <literal>)`. Fixtures extended for each; `rules\README.md` documents the regex escaping (`[$]`, `[[]`, `[]]`).
- `redundant-as-tobject` no longer reports an interface-typed or unknown-typed operand (`IFoo as TObject` is the only way from an interface to its instance); it fires only on an identifier whose declared type is known and not `I`+Upper (`#declared-type?`). Fixtures `redundant-as-tobject*.pas`.
- `object-leak` no longer reports a local handed to a documented owning JSON adder (`TJSONArray.AddElement`/`Add`, `TJSONObject.AddPair` on a local receiver) -- the container owns it; the finding was the modelled mid-body exception edge into a typed handler. A receiver-only use still reports. Fixture `object-leak-owning-adder.pas`.
- `used-before-assignment` false-positive shapes (ORM3 sample, 6 of 10): a routine with an untyped/typed `var`/`out` parameter declared in the same file (also without an index), `Stream.Read`/`ReadBuffer` first argument (`pb[0]`), `Arr[j]` inside `for j := 0 to <X>Count - 1`, and a record field read after an earlier `R.F :=` in the same routine (handler edge). The true positives (scalar, untouched array, never-assigned field) keep firing. Fixtures `used-before-assignment-fp-shapes.pas` / `-fp-controls.pas`.
- The LSP lint path (`lsp`, `lsp --proxy`) now evaluates an `{$IF}` that names a constant of a USED unit (project unit via the DBs, library unit via the library DB) exactly as `lint` does (the lane INC3 table was never installed by `ConfigureLspLint`): the inactive branch no longer publishes a false `parser-error`. Guard: `tests\autotest\run_lsp_if_sourceconst_guard.ps1`.
- LSP: diagnostics are now cleared -- `textDocument/didClose` and `workspace/didChangeWatchedFiles` (Deleted) publish an empty array for the file's own uri string, so closed or deleted files (e.g. a removed worktree) no longer linger in VS Code Problems; the VS Code extension watches `**/*.{pas,dpr,dpk,inc}` to send deletions (guard `run_lsp_clear_diags_guard.ps1`).
- Release/deploy: `drag-lint-switch.exe` is now built and staged by `build_draglint_win64.bat` and `pack-lint-release.ps1` (through `stage-engine.ps1`) and ships in the win64 zip; the deployed copy had gone stale (no `--params`, `--vscode --on|--off`). Guard `run_release_ships_switch_guard.ps1`.
- LSP: diagnostics for a file no loaded index owns are tagged `source: "drag-lint (unowned)"` instead of `"drag-lint"` (guard `run_lsp_unowned_label_guard.ps1`).
- `lint --project` / `lint-all --project` / `unit-not-in-dpr`: the scope closure follows the `.dproj`'s ACTIVE build config (the same profile the defines use), so a unit only the inactive config uses is no longer linted (LSP lane, guard `run_lint_project_scope_active_config_guard.ps1`).
- Fixed: the IDE froze on hover when the engine was slow (INBOX-ide-hang-on-slow-engine). The plugin no longer waits on the IDE main thread: engine stdin is written by a writer thread, hover is asynchronous and gated (same token, same buffer cell, pointer still over the editor), a busy engine and a watchdog are reported instead of waited on, and teardown is bounded. Background requests (caller counts, code lens) never make the client busy. Guard `tests\plugin\run_lsp_nonblocking.ps1`.
- Fixed: LSP `draglint/callerCounts` on a large unit took minutes (one query per symbol; dxBar.pas 824 s); it is now batched (0.8 s) and the engine answers a hover between batches. Guard `run_lsp_caller_counts_perf_guard.ps1`.
- Fixed: hover on an inherited, re-published property shows the declared type and its origin (`Text: string (declared in dxBar.TdxBarWindowItem)`), including generic and indexed property types; a miss is never cached and the cache is cleared when the LSP reopens a DB. Guard `run_hover_inherited_prop_type.ps1`.
- Fixed: the IDE plugin's last two unbounded waits are bounded -- the ProcRun stand-down join (5 s, then the thread is detached) and the editor sweep's child process (30 min, then terminated and logged). Guard `tests\plugin\run_plugin_bounded_waits.ps1`.
- Fixed: `concat-in-loop` no longer fires on a dynamic-array append whose target is an ALIAS of a dynamic array (`TRows = TArray<TRow>`; `Rows:= Rows + F(..)`); the type-aware drop follows type aliases to `TArray<>`, `array of`, `set of` and `TBytes`. String concatenation and unknown types still fire. Guard `run_concat_in_loop_type_aware.ps1`.

## v1.37.0-alpha -- unreleased

### Added (lint rules)
- About 50 new lint rules from the gap wave (G1-G9): security `.scm` rules (G1, incl. the XXE sidecar fix), shape rules (G2), memory and overflow checks (G3), ownership and lifetime checks (G4: `field-created-not-freed`, `free-of-owned-item`, `mismatched-alloc-free`, ...), nil and bounds checks (G5), exception and thread checks (G6), declaration parity (G7), project-wide DFM and virtual-method rules (G8) and FixInsight parity (G9). `drag-lint rules --json` is the authoritative list: 284 rules in 18 categories, 242 on by default, 109 with an auto-fix.
- Taint rules `taint-sql-injection`, `taint-command-injection`, `taint-path-traversal` (CWE-89 / 78 / 22): an interprocedural walk over the new `data_flows` index table (extractor 1.26.0-alpha) from a catalogued source to a sink. Catalogues `rules\taint-sources|sinks|propagators.json`, extended by the `taint` object of `drag-lint-lint.json`. They run in `lint-all` and in `lint` with a store; the stage is skipped when every taint rule is disabled. Sources take `categories` and `trusted_args` (the command line, a dropped file, ParamStr(0) and known-folder variables are not path-traversal sources).
- `lint --fix` / `lint-all --fix` now repair 109 rule ids (A0-A6: expression, statement, declaration, hygiene and store-backed fixers). `lint --fix --json` reports per finding whether it was applied (by finding key); overlapping fixes are deferred.
- `lint <folder>` runs the same checks as `lint <file>` on every scanned `.pas` / `.inc` / `.dpr` (their union).
- Compliance labels: `rules\compliance.json`, `rules --standard cwe|cert|misra`, `--labels` on `lint` / `lint-all`, a `compliance` object in `--json`, SARIF taxonomies, and built-in profiles `cwe`, `cert`, `misra`, `cwe-top25`.
- `lint --json` / SARIF findings carry the file `path`.

### Changed (index)
- Include files: a project DB indexes only the ACTIVE includes, parsed in the includer's define context (INC); includes are chosen under the exact preprocessor values, and `lint-all` lints `.inc` in the includer's context (INC2); `{$IF}` evaluates value defines, `CompilerVersion`, IFOPT, true constants of the same file, used project / library units, `Declared()` and fuller arithmetic (INC3). An `{$IF}` that cannot be decided reports the `pp-unresolved-if` hint.
- `uses-movable-to-implementation` stays ON: type references in procedural-type signatures, generic arguments, initializer expressions and default parameter values now emit `type_use` refs (REFTYPE), which removed its false positives (engine 114 / ORM3 243 findings, all hand-checked true); its fix is atomic (IATOM).
- **Full re-parse.** `DRAGLINT_EXTRACTOR_VERSION` 1.25.0-alpha -> 1.26.0-alpha (new `data_flows` table, include files, type_use refs, hard-cast member access `T(X).M`, the `on E: T do` handler variable as a `local_var` symbol) and `DRAGLINT_RESOLVER_VERSION` 1.15.0-alpha -> 1.16.0-alpha (`refs.receiver_type_text`, library oracle): every DB re-parses once on the first index run. No schema bump.
- Index writes: the writer opens `BEGIN IMMEDIATE` and every post-walk resolve pass starts its transaction above its candidate reads, so a second writer beside a reindex no longer produces an intermittent `FOREIGN KEY` failure (lane B-FK; guard `run_index_two_writers_fk.ps1`).

### Added (gap-wave follow-up lanes)
- Item 4, untypable receivers (R0/R4R/R4X/R4C/R4INT): `refs.receiver_type_text` records the receiver type text on every call site; a library oracle (`TLibraryOracle`) binds a receiver the project cannot type against the platform library (external binding v2, `schema_meta.external_stores`); the `on E: T do` handler variable is a `local_var` symbol; a unit-var array selector head binds. `find-callees` lists library-bound callees (`(library, by name)` / `(library, resolved now)`); the Called-from bucket drops a candidate whose receiver is a type declared in this store and unrelated to the owner; the context bundle gains a `Library calls: N (top: ...)` line and a `library_calls` JSON field; manifest section key `libraryResolve` (default off) opens the platform library for `index --project` / `index --all`.
- B-FLOW: `used-before-assignment` fires on a member write of a class this unit declares even when the store has not classified it; a hard cast `T(X).M` emits a member-access ref.
- B-DOC: `doc-drift` drops a transitive `<exception cref>` whose call site sits in the protected part of a swallowing try-except (`TManifestIO.Load`); the `line-too-long` fixer re-wraps an over-long `///` line (fixable rules 109 -> 110).
- B-ENUM: new rule `enum-ordinal-cast` (ON, warning; `TEnum(<literal>)`, `Ord(e) <cmp> literal`, `case Ord(e) of`; 11/11 true on ORM3 + engine; no fix) and `unused-enum-value` (OFF, project-wide, opt-in).
- B-EFFECT: new store rules `side-effect-in-short-circuit`, `property-getter-with-effect`, `ui-access-in-thread-transitive` (all OFF, no fix).
- B-CLI / B-CLI2: `lint` / `lint-all` honour `--build-config` (scope and defines together); the "no index owns this file" NOTE prints once per run; the manifest walk starts at the project folder; an unregistered project's compile-check caches into its own `_D-RAG` DB; `lint --rule a,b,c` is refused (exit 2, one id per `--rule`).
- B-CLOSE: `run_battery_prepare_guard.ps1`; the legacy-CLI fixture runner restores the owner settings key on a difference; the closed backlog notes moved to `docs\INBOX-Done`.

### Changed (fixes and speed)
- Atomic fix groups (IATOM, IMOV): a fix applies ALL-OR-NOTHING -- every edit of one finding (or one file's uses-clause group) is validated against the on-disk file before anything is written, and a broken group is dropped whole, cross-file included. `lint --fix --json` reports `declined` / `decline_reason` for such a finding; uses fixes understand the leading-comma layout and an `implementation` uses clause found after comments.
- `--json` stdout carries no `(loaded defaults ...)` banner under `--json`, `--format json|sarif` or `--quiet` (IJSON; guard `run_json_stdout_pure.ps1`).
- Single-file `lint` is back to its 1.36.0 cost: the `.scm` rule queries compile in parallel (IPERF; setup 3.2 s -> 1.6 s per process; guard `run_rule_load_parallel.ps1`).
- Lint accuracy (ILC, lintcheck 1.36 vs 1.37 on ORM3 / the engine / the RTL): `used-before-assignment` no longer takes an out-arg mode from an unrelated free routine when a same-named METHOD differs; `collapsible-if` no longer fires (and its fix no longer drops later statements) when `end` occurs inside the first statement; `nonminimal-bool` recognises `not (A in S)` as `A not in S` and fixes it; the `public-field` fix no longer crashes on a parameterless routine header; `overwrite-before-read` declines a dead store that is an inline `var` initializer; `doc-param-not-in-signature` declines a rename so hand prose survives.

## v1.36.0-alpha -- 2026-10-27

### Changed (index)
- A PROJECT index (`index --project`, and the project sections of `index --all`) is parsed against the project's ACTIVE build config -- the `.dproj` `<Config Condition="'$(Config)'==''">` marker (else, for a `.dproj` without one, the `.delphilsp.json` `-D` defines) -- instead of a hard-wired Release; `index --build-config <name>` overrides per run. `{$IFDEF DEBUG}` code becomes visible in a Debug-marked project's index. The indexer fingerprint of a PROJECT DB gains `;cfg=<config>;defs=<8hex>` (`cfg=<json>` when the define set came from `delphilsp.json`), so a config switch or a define edit re-parses exactly that DB; library and folder DBs keep a byte-identical fingerprint. This changes which preprocessor branches parse for project DBs: it rides the engine's next extractor bump (one project-DB re-parse). The `index: defines cfg=.. source=.. defs=..` line on stderr names the cause.
### Added
- `lsp` / `lint` / `lint-all` preprocess each file with its own project's active-build defines (the owning `.dproj` Config marker first, then `.delphilsp.json`; a loose file keeps the platform built-ins); `pp-profile --in <file.pas>` prints the profile (LSP C10 / A7-L). **Behaviour change:** `lint` / `lint-all` / `lsp --project X.dproj` now preprocess with X's ACTIVE build (its `.dproj` Config/Platform markers), no longer always Release/Win64; `--platform` still overrides the platform (D4/D5; the index follows with A7-I).
- `cycles --fix`: no build time limit by default; `--build-timeout <s>` sets one (forwarded to every `--part all` iteration). Cancel: the run listens on the control channel; a stand-down rolls back and exits 1 'cancelled -- rolled back'. IDE: the 130-minute job limit is removed; the status-strip Cancel stops a running cycle-fix job and kills it only after 90 s (lane X-BT).
- `cycles --plan` / `--fix` (lane X-CYC): B4-d -- the F5 base class accepts an inheriting class (`TX = class(TAnc[, I1..])`, ancestor outside the cycle); C7 type-cast -- R2 carries a hard cast followed by a member, `TX(Y).M` -> `(Y as ISurface).M`; C6 -- an ANSI target accepts inserted text its code page represents, `non-ascii-text` names the character it cannot carry; C1 -- a receiver-unknown behind an `is` guard; C9 plan-text defects.
- `compare --out-root <dir>` moves the per-run bundle folder off `%TEMP%` (lane X-CLI, E12b).
- featuregen (H-SYS): help-audit prose checks G-1/G-2/G-3 and G-4/G-6; the site leaf derives "Where to click" from the surfaces; backlog / shipped / stale read the `verified` stamp; `update --set` keeps quotes and inner `;;`. `featuregen add` writes `verified` (H-ENG-D); the ENGINE entries pass the full check (101 -> 1 findings, the remainder CHARTS).
- Help audit (lanes F5-1..5, H-ENG-A/B/C/D, W-WIKI): about 120 feature entries and 18 hand-written wiki pages corrected against the code (intros, real `since`, usage / flags, exit codes, rule counts 195/165, `refs.kind` list).

### Fixed
- `rename`: an unresolved by-name ref that another indexed symbol carries is a candidate, not an edit; the candidates are reported (CLI stderr note, MCP `unresolved_candidates`) (lane X-RES / X-FOLLOW, E5).
- `glyph-vacuum` decodes a text `.dfm` with `TTextFileFormat` (BOM / UTF-8 / ANSI), not `TEncoding.Default` (lane X-ENC).
- Four test suites default their engine to the worktree build (`src\cli\Win64\Debug`), not the deployed `dll-win64`; three rename/bind suites likewise (lane X-TEST).
- `doc-drift`: `ddExceptionNotRaised` accepts a re-raise in a catching handler and a bodyless callee's cref contract; a stale engine-written `(auto exc)` tag is FIXABLE (lane X-LINT, E17).
- Lint performance: a platform-library unit gets no project-rules pass and skips the flow checker -- `lint System.IOUtils.pas` against `library-*` 17.5 s -> 7.2 s (lane X-PERF E29; LSP C11), so `lsp --full-rules` didOpen no longer times out.
- LSP: the LSP's lint preprocesses like `lint` does (no false `parser-error` on `{$IFDEF}` alternative bodies); semantic tokens and inlay hints parse the preprocessed text (C9).
- Lint CFG (B-30): a swallowing `try..except` handler sees the pre-try state, so `function-result-not-set` fires (cherry-pick of XT-GRAM).
- Converter: ENC-N1..N4 pre-run encoding places, notes and per-unit batching (lane N13).

## v1.35.1-alpha -- 2026-10-26

### Fixed
- `cycles --plan` Part B (CYCDEMO): a routine edge whose signature names a type Part A already moves (circular-demo `democonfig -> demologger`, `TDemoLogLevel`) was predicted `refused: signature-in-cycle`, labelled with the wrong kind (`TDemoLogLevel` (var)); the re-run after Part A cuts it by routine-call inversion, and Part B now predicts that. Regression from CYC-B B3 (37ec566d): `ProbeInversionMoves` only counted types the probe itself added. Guard `run_cycle_plan_split_identity.ps1` (new Part B check); oracle `demo-plan.txt` and `circular-demo\CYCLE-REPORT.md` regenerated (one line).

### Added
- `cycles --fix` W6 rest (lane CYCC): C6 -- an indented `type` / `var` / `const` header (indented less than its declarations) and the same-line form `var GX: T = v;` / `type TR = record` are recognised (the keyword stays, dropped with an emptied block). C2 -- R2 reuses an identical `I<Class>Surface` already in the leaf, a different one takes the lowest free suffix; an existing `Get<M>` is reused when it is exactly `function Get<M>: <T>;` and the property reads through it (any other still refuses). C7 -- R2 carries a plain indexed property for reading (`property M[<index list>]: T read GetM`, the list verbatim; a `default` one or a write still refuses `member-unsupported`); a NEW unit holding non-ASCII text is written UTF-8 with a BOM instead of refusing `non-ascii-text`; `--rsvars <rsvars.bat>` names the Studio build environment when the registry / BDS names none (`no-compiler`; forwarded to `--part all`; a missing file is exit 2). B4-f -- Part B tries a class need through a base class (cut = the consumer, ranked after R2), with `X is TX` and `(X as TX).M` (M pulled, not assigned) switching to the base. Not done: B4-d (owner ruling), C7 `type-cast` (owner ruling 5), `--build-timeout` (bounded by the plugin job limit it cannot raise: owner question), `type-decl`, `multiple-classes`, inherited members of `member-unsupported`, `type-unresolved` (no repro: a compiling unit names the declaring library unit in its interface uses, which the resolver already matches). Guard `run_cyclefix_w6_more.ps1` (every accepted case followed, re-indexed and dcc-built); `run_cyclefix_r2.ps1` f9 / f11 and `run_cyclefix_shadow.ps1` e1 updated.
- `cycles --plan`: an R1 refusal is labelled with the kind of the symbol it names, not the kind of the edge's first need (a record printed `(var)`). Fixture `sigincyclelabel`, guard `run_cyclefix_w6_more.ps1 -Only lbl`.
- `--output-encoding ascii|utf8|utf16` (OUTENC, owner ruling 2026-10-26; global, stdout + stderr): the default stays **7-bit ASCII**, now strictly -- each non-ASCII UTF-16 code unit is written `\uXXXX` (lower-case hex, surrogate pairs outside the BMP; the JSON escape, so `--json` decodes exactly) where the engine used to write the ANSI code page (cp1252 `E9` for U+00E9, `?` for anything outside it). ASCII output is byte-identical. `utf8` / `utf16` write UTF-8 / UTF-16LE, no BOM; `"outputEncoding"` in `.drag-lint.json` sets it when the command line does not; a bad value exits 3; `index --all --jobs N` forwards it to its children; the LSP control channel's stderr lines follow it. **Input:** every string parameter of the index DB writers and readers is bound as UTF-16 (`AsWideString`) instead of FireDAC's ANSI `AsString`, so a path (or identifier) outside the ANSI code page is stored intact instead of as `?`. No extractor-version bump in this change (see the lane report). Guard `run_output_encoding.ps1`.
- `cycles --fix` C6 (W6, CYC-C): `end.` followed by a block comment is still the final `end.` (R1 assignment edit), and an R2 class heritage spread over lines is read up to its closing `)` (the interface is appended there); an unbalanced heritage still refuses manual-edit. The same-line / indented `type` header forms of C6 are NOT done (the move planner is column-1 structured). Guard `run_cyclefix_w6_rest.ps1` c6a-c6c; `run_cyclefix_r2.ps1` f12 now uses an unclosed heritage.
- `cycles --fix` C2 (W6, CYC-C): an R1 leaf that already declares the pointer's names no longer refuses `duplicate-identifier`: identical `T<Routine>Ptr` / `<Routine>Ptr` text is reused (nothing inserted; the assignment is skipped when the declaring unit already makes it), different text gets the lowest free `<Routine>Ptr2`, `Ptr3` ... The R2 interface name and an existing `Get<M>` still refuse. Guard `run_cyclefix_w6_rest.ps1` c2a-c2c; `run_cyclefix_r1.ps1` e1 flipped.
- `cycles --fix` C4 (W6, CYC-C): an overloaded routine is bound when the overload the index bound admits the argument count of every call, no other overload admits any and none has a default parameter; otherwise `overloaded-routine` stays. Guard `run_cyclefix_w6_rest.ps1` c4a-c4c.
- `cycles --fix` C7 rest (W6, CYC-C): R1 redirects `B.Foo(...)` (the inverted routine qualified by its unit) and `X := Foo` (an assigned value) to the pointer under the same init-order check; any other `B.X` and `@Foo` / `@B.Foo` still refuse. Not done from C7: type-decl, type-cast, multiple-classes, member-unsupported, type-unresolved, non-ascii-text, --rsvars / --build-timeout. Guard `run_cyclefix_w6_rest.ps1` c7a-c7b.
- T-22 (owner ruling 2026-10-25): **used units that are neither in the project nor in the
  library** are listed, judged and fixable two ways. `reconcile-project` no longer lists a unit
  that is in the library -- a registry library path OR (new) a folder the manifest library
  section (`"source": "registry-libraries"`) lists in `"include"`. Each MISSING unit is judged by
  the project's own roots (`drag-lint-project.json` `ownRoots`, else the project folder): inside =
  a missed project unit, outside = third-party. `--json` items gain `owner`, `suggestedFix` and
  `folder`; the text report marks each line and ends with SUGGESTED FIXES, one command per fix
  pre-narrowed with `--only`. New `--to project|library`: `--apply --to library` adds the selected
  units' folders to that library `"include"` (the `--config` manifest, else the exe-dir
  `drag-lint.json`; `<cfg>.bak` first, unmodelled keys kept via SaveEdits, a dll-win32/dll-win64
  twin mirrored) and never touches the project files; `--apply` alone is unchanged. A bad `--to`
  exits 2 before anything is read or written.
- Rule `unit-not-in-library` (project-wide, warning, ON): the third-party half of the same
  analysis, run by `lint --project` and `lint-all` (project inferred from the manifest as for
  `unit-not-in-dpr`, whose third direction keeps the own-roots half). 195 rules (142 built-in +
  53 `.scm`), 165 on by default, 23 fixable.
- `index --all`: a library section's `"include"` folders are library roots on every platform the
  section targets (empty for every existing manifest, so no plan changes until one is written).
  Guard for all three: `tests\autotest\run_reconcile_project_or_library.ps1`.
- `cycles --plan` / `--fix` R1 (routine-call inversion), plan 2026-10-25 B3: an edge may now carry
  SEVERAL routines, and globals on the same edge that can move -- each routine gets its own
  `T<Routine>Ptr` / `<Routine>Ptr` in the leaf, a consumer line calling several is rewritten once,
  and the declaring unit gets ONE `initialization` edit with all assignments; the movable globals
  (and a plain type of the cycle a signature names: enum, record, alias) move into the same
  `<Declaring>.Untangle` leaf first. A class with bodies in a signature still refuses
  `signature-in-cycle`; one routine with `varargs` refuses `unsupported-directive` naming it.
  Guards: `tests\autotest\run_cyclefix_b3.ps1`; `run_cyclefix_r1_dcc.ps1` builds and runs the three
  new fixtures (r1two, r1mixed, sigincycleenum).
- `cycles --plan` F5 base-class gate, plan 2026-10-25 B4 (a, b, c, e): the extracted `TXBase` now also
  stands in for a LOCAL `L: TX` (`var` section, inline `var`, `for var L: TX in F`), a plain FIELD
  `F: TX` (not published, no ref outside its unit), a `TList<TX>` / `TObjectList<TX>` field, and a
  parameter stored into one of them -- each only when every use is a member read, a nil test /
  `Assigned`, `Free` / `FreeAndNil`, an assignment from or to another slot that switches, or (lists)
  Create / Add / Insert / Remove / IndexOf / Contains / Delete / Clear / Count; anything else still
  refuses `base-class`, naming the line. A property read through a METHOD accessor pulls the method
  (`virtual; abstract;` in the base, `override;` in the class) instead of refusing; an accessor that
  already carries directives refuses, naming it. B4-d (inheriting classes; owner ruling 2 pending)
  and B4-f (the base class in Part B) are not done. Guards: `tests\autotest\run_cyclefix_b4.ps1`,
  `run_cyclefix_b4_dcc.ps1` (each accepted tree followed, built and run: stdout byte-identical).

### Fixed
- INBOX-conv-enc-nonansi-identifiers-lossy item 1 (storage; re-parse via the extractor bump at merge): an identifier with non-ANSI letters (e.g. `TDst` + Cyrillic) was stored as `TDst???` -- every text parameter of the index store was bound with FireDAC `AsString` (`ftString`, an ANSI string). `DRagLint.Storage.SQLite`, `DRagLint.Storage.FileMembership` and `DRagLint.FormsMap` now bind text as `AsWideString`, so names, qualified names, signatures, paths and form/component names are stored and looked up as UTF-8; `query --name` finds such a symbol by its real spelling. The same sweep (shared with the `--output-encoding` lane) covers `DRagLint.CLI`, `MenuTree`, `MenuTree.Dfm`, `Sql.OrmLinker` and `Sql.FbSnapshot`. A unit in a non-ANSI FOLDER with a non-ANSI FILE NAME is now indexed (1.35 skipped it), found by `query` and `outline --in`, and keeps one `files` row across a reindex. Guards `run_index_nonansi_identifiers.ps1`, `run_index_nonansi_path.ps1`.
- B-35 D18 residue (extractor; NEEDS the extractor bump at merge): `symbol_facts.sql_reads` now also covers SQL built through `with Q.SQL do Add(..)` (the rightmost with entity, when a SQL-text property, keys the bare `Add`), joined with `#13#10` / `#$0A` / `sLineBreak` (decoded to a space, also inside one `'a'#13#10'b'` literal), and a run that ends in a dynamic operand (`'WHERE ID = ' + IntToStr(N)`): its static prefix is scanned, minus a trailing word the operand may complete; nothing after the operand is. Guard `run_sql_reads_multiline_add.ps1` (+10 cases).
- X-26 remainder (CLI lane): under the verb's own JSON flag, usage / error / "nothing to do" lines of `query unit-usage`, `impact`, `wiring`, `reverse-calltree`, `outline`, `find-unit`, `lint`, `shared-unit` and `query type-usage` go to stderr, so stdout is empty or parseable JSON; without the flag they stay on stdout. `reverse-calltree` on an unresolved qname over a readable index now says `symbol not found` and exits 1 (it printed "no readable drag-lint index" and exited 2). `find-unit --json` when the unit is already used prints `[]` (exit 0). `outline` accepts `--json` as the same request as `--format json`. Restores the `Flag aliases:` --help section and featuregen's `FlagAliasesMarkdown`, lost by the MISC merge 5a9d8291 (keeps its X-13 change). `menu-tree`/`menu-drift --help` are byte-checked against the registry (`run_menu_verb_help.ps1`).
- Lint / LSP open (X-23): `pchar-arithmetic`'s `#declared-type?` predicate re-scanned every enclosing scope's children for every `X + n` it matched, so `lint <file>` and the LSP's didOpen diagnostics were QUADRATIC in a routine's length (2k lines 11.7 s CPU, 4k 40.8 s, 10k 252 s). Each scope's declarations are now tabled once per rule run (one tree-cursor walk; `NamedChild(I)` loops are O(n^2) in tree-sitter): a loose 10k-line open (didOpen + semanticTokens) costs 9 s CPU, 40k 33 s, ratio 3.7 for 4x the lines. Same findings (`tests\lint` 166/166). Lint only -- no extractor bump. Guard `run_lsp_loose_open_scaling_guard.ps1` (2.5k vs 10k lines, CPU ratio under 6, with pchar-arithmetic and semanticTokens positive controls).
- autodoc / doc-drift (X-24, owner ruling 2026-10-25): `Used in units:` holds UNITS only. A
  stored entry the index resolves as a class / interface / record (and not as a unit) is no
  longer carried forever as a "foreign" unit: doc-drift reports the block (fixable) and the
  writer moves the name to a new stored-only `<para>Used in classes: ...</para>` line after
  `Used in units:`. The engine never renders that line; it keeps it on every regeneration and
  doc-drift never calls it stale. Root cause of the residue: the v23 slicing defect
  ('Implemented by:' missing from the fact-label list, fixed 2026-09-17) let IParser's
  implementor names into its unit list, and the reconciler then preserved them as unvouchable.
  IParser's `TDFMParser` / `TFirebirdSqlParser` are restored on that line. Guard:
  `tests\autotest\run_doc_used_in_classes.ps1`. No extractor change, no re-parse.
- cycles (test only): the Task-17 Part B rollback (F2092: a reused `.Untangle` leaf getting itself in its uses) was
  T17b D2, fixed in 2bb75e83; its Part B shape is now pinned too
  (`run_cyclefix_untangle_catalog.ps1` case e, fixture `partbselfuse`; RED on a mutant without the fix).

### Changed
- `--in` is the canonical input-file flag (owner ruling 2026-10-26); `--file` stays a silent alias on every verb. README, AI-USAGE, the wiki pages and four registry entries now write `--in` in examples (CLI lane).
- **Flag aliases are uniform** (owner ruling 2026-10-25; policy `docs\CLI-FLAG-ALIASES.md`). One table,
  `features\flag-aliases.json`, lists every alias group the parser accepts: `--force-reparse` /
  `--no-skip`, `--help` / `-h` / `-?`, `--in` / `--file`, `--output` / `--out`, `--scan-libraries-win` /
  `--scan-libraries`. `--help` names the canonical spelling on every line and lists the aliases once,
  in a new generated `Flag aliases:` section; the CLI reference pages, README and AI-USAGE carry the
  same table (featuregen). Every alias keeps working exactly as before. `--in` is the canonical
  input-file flag (`outline --in`, `sql --in <q.sql>`, ...), since the `ask` parser accepts only it.
- `--help` names `--json` on `schema`, `butterfly`, `compare --show`, `menu-tree` and `menu-drift`, and
  `--output` on `check-ast` (the parts of lane 909fc131 that fit the policy).
- Under `--json` or `--format json`, `surface`, `slice`, `hover`, `context` and `proptree` print their
  "no symbol matched" / "class not found" line on stderr, and `butterfly` / `context` honour
  `--format json` for it too; stdout stays empty or parseable (X-26 audit).
- `run_flag_verb_map.ps1`: the alias table equals the parser's alias groups (two-way); no `--help` line
  outside the alias rows names an alias; aliases fold to their canonical flag before the per-verb gap
  is counted (planted controls: an undocumented non-alias flag is still counted); `--apply` / `--fix`
  are refusal-only pre-dispatch reads, no longer cross-verb. Baseline 110/27 -> 108/24.
- `featuregen check` (A): the alias table is well-formed and no registry cli surface or question
  names an alias. `run_docs_sync_guard.ps1` retires exemption class (b) and fails if an alias is
  exempted. `run_json_error_stdout.ps1` covers the five readers above.

### Fixed
- X-10: resolve-dbs --in <file> prints a stderr NOTE when the config covers the file but none of the resolved index files exists yet (index not built); stdout and exit code unchanged.
- X-13: the generated DRagLint.CLI.HelpText.pas no longer carries length-bound dl:ok method-too-long@hash markers (they went stale on every regeneration); the file is excluded in drag-lint-lint.json.

## v1.35.0-alpha -- 2026-10-25

The X batch on top of v1.34.1-alpha: five lanes (X1, X2, X4, X5, X6) on ONE extractor bump
(1.23.0 -> 1.24.0-alpha) and ONE resolver bump (1.13.0 -> 1.14.0-alpha). **Every DB re-parses** on
the first index after the upgrade (library Win32 + Win64 and every project). Three new built-in
rules: 194 rules (141 built-in + 53 `.scm`), 164 on by default, 23 fixable.

### Added
- Rule `enum-bare-read-scoped` (X4; bug-patterns, warning, ON): a bare name the index bound to a
  value of an enum declared under `$SCOPEDENUMS ON` -- the compiler admits only `TEnum.Value`
  there. The extractor now records `symbols.directives = 'scopedenums'` on such enum types.
  Guard: `tests\autotest\run_enum_bare_read_scoped.ps1`.
- Rule `platform-divergent-define` (X5; project-wide, warning, ON): a conditional symbol tested by
  IFDEF/IFNDEF/defined() is defined for one platform (Win32/Win64) of a config and not the other.
  Allow list: config key `platform_divergent_allow`. Guard:
  `tests\autotest\run_platform_divergent_define.ps1`.
- Rule `enum-ordinal-persisted` (X6; project-wide, warning, ON): an enum whose ordinal crosses a
  stream / pipe / dataset / registry boundary (a cast `TEnum(x)` or `Ord(v)` in a routine that also
  calls a sink from `rules\enum-persist-sinks.txt`) has values with implicit ordinals; pin each
  value (`= N`). The sink list ships beside the exe. Guard:
  `tests\lint-project\enum-ordinal-persisted\run_enum_ordinal_persisted.ps1`.
- `convert-apply` encoding guard (CONV-ENC E1'/E2/E3): a value `--apply` would write into a `.pas` that
  its current encoding cannot hold refuses the unit (exit 1, nothing written, apply/1
  `refusal_kind: "encoding_refused"` + `encoding_refused{}`), `--raise-encoding "<path>=utf8-bom"`
  stores a named unit/`.dfm` as UTF-8 with BOM in the same transaction, a text `.dfm` gets `#codes`
  instead of refusing, a binary `.dfm` is never compared. `info --json`
  `capabilities.convert_encoding_guard`. Guard: `tests\autotest\run_convert_apply_encoding.ps1`.

### Changed (needs the re-parse)
- X1: member chains off an array element or a pointer dereference bind (`A[0].K`, `R.Arr[1].K`,
  `P^.K`, implicit deref); the parser takes a postfix `^` before a member access. On this repo's
  own DB: bound member-access reads +994, call edges +40. Guard:
  `tests\callresolve\run_local_read_chain_bind.ps1`.
- X2 (owner ruling 2026-09-16): an interface-dispatched call binds the INTERFACE method only; a
  class or record receiver's implemented interfaces answer only when the class chain declares
  nothing, so `C.M` binds C's method `certain` instead of `ambiguous`, and a `with` over a typed
  class binds. A function-result receiver (`GetX.M`, `MakeX().M`) is typed from the declared return
  type. Guard: `tests\callresolve\run_interface_dispatch_bind.ps1`.
- X5: the `.dproj` define reader follows MSBuild REPLACE semantics per ordered property group and
  maps a custom config through its own groups (and `CfgParent`); `Project.Facts` uses the same
  reader. The default profile of 4 of 27 corpus projects changes, so which IFDEF branches parse can
  change. Guard: `tests\preprocess\run_profile.ps1`.
- X6 (index gap G1): a hard cast `TEnum(x)`, extracted as a `call` ref, binds `refs.symbol_id` to
  the enum type (no call edge). Guard: `tests\callresolve\run_enum_cast_bind.ps1`.

## v1.34.1-alpha -- 2026-10-25

Patch release on top of v1.34.0-alpha (commit ed87f842). No extractor or resolver bump: nothing here
needs a re-parse.

### Changed
- `index` exits 1 when any file's store step fails (F1; the failure is counted and listed instead of
  being swallowed), and the `--jobs` worker pool handles `WAIT_FAILED` (F9). A library section with a
  real per-file exception can now fail `index --all`; check the next library reindex.
- A `.dpk` is a project target for `index` / `lint` / `resolve-dbs`; a positional project beats the
  config `project` key (X-11). `lint-all` says when it runs against an unscoped project DB (X-10).
- `lint` / `lint-all` `--output <file>` now also applies to `--json` and `--format sarif` (a note goes
  to stderr); the battery's TIMEOUT line prints the effective per-runner budget (H1).
- `convert-apply` puts the stamped `.pas` into its backup set (F7) and its write helpers keep each
  file's encoding, BOM and line breaks (F8).
- `menu-tree` / `menu-drift` help is generated from the feature registry (X-26); `--json` not-found
  errors go to stderr; `cycles --plan` status counts interface `uses` (E14).
- `doc-drift`: an `<exception cref>` raised up to three calls down is no longer drift (H2; was one hop).
- `allow`: a finding on a `///` doc-comment line is reviewed on its declaration (H2).
- `cycles --plan` (C3): `init-order` no longer fires when the initialization section only names the
  routine in a `{ }` / `(* *)` / `//` comment, and `edge-still-used` no longer binds an inherited class
  member (a bare name in a method body) to a same-named routine of the used unit.
- `cycles --plan` / `--fix` (A2): `unit-leaves-program` is no longer a refusal -- when the routine's
  declaring unit would drop out of the program after the R1 cut, the plan adds
  `<Unit> in '<path>'` to the .dpr uses (and a DCCReference to the .dproj when absent).
- `cycles --fix --apply` (A1): indexed files changed on disk no longer end in `stale-file` -- the run
  re-indexes the project once, then plans, gates and applies from the current text (JSON
  `reindex_before {status, files, seconds}`; text `re-indexed before planning`). A file still stale
  afterwards, `--no-reindex` and the dry run keep the refusal. The worst-case `--apply` budget grows by
  one re-index (10 min): raise the plugin's `CCycleFixTimeoutMs` with it.
- `circular-uses` reports one anchor line in both scopes (`lint` and `lint-all`), and one `dl:ok`
  reviews the cycle everywhere (H2).
- **MIGRATION NOTE (H2):** an old `circular-uses` `dl:ok` marker recorded on a header line (the `unit`
  / `uses` line) no longer matches the new single anchor; re-record it with `allow` and re-run
  `review-marker-stale` to find the ones that went stale.
- Battery: the heartbeat guard matches the exact TIMEOUT line (a malformed line is rejected, with a
  positive control), and the charts interface-loop runner (A-CY-ILOOP) is wired as a standalone
  runner with a positive control (W5-G).
- New rule `line-too-long` (structure, warning, ON by default; 191 rules): a line over 1020 characters compiles only at some file offsets in dcc64 37.0 (F2069) (W5-F2, owner ruling D3).
- CLI: an unknown verb (2), unknown flag (3) or stale index on `menu-tree` / `menu-drift` (3) also says why: a stderr line `error[<reason>]:`, or with `--json` a stderr object `{"error":"<reason>"}`; exit codes unchanged (W5-A14). `ask` / `compare` stale are still prose.
- CLI: the missing-db refusal and `index`'s `Database:` line name the `.drag-lint.json` whose `db` key decided them; a defaults file that failed to parse now also stops `document --apply` and `lint --fix --apply` (W5-F1).
- `index --dry-run` touches no disk (no DB file is created), and a positional path beats the config `path` key (W5-C).
- `index`: the doc-comment merge is linear (was quadratic on long runs of trailing comments) and a literal's containing symbol comes from an in-memory line map instead of one SQL call per literal; a 40k-line file indexes in ~14 s instead of ~34 s (loose-file LSP open ~2x faster). Extraction output unchanged; guard `run_index_scaling_guard` (L-perf, X-23).
- `cycles --plan` / `--fix` F5: a `TArray<TX>` field whose only uses are SetLength/Length/High/Low, a store `F[..] := x` or a pulled-member read `F[..].M`, not published and with no ref outside its unit, now switches to `TArray<TXBase>`; circular-uses-demo Part A is now mechanical (W5-D1, owner ruling D1 a+).
- `cycles --plan` / `--fix` R2 (B1): a consumer that WRITES a field or a writable property of the class (`F := v`, also inside `with X as TX do`) is cut with a read/write interface property and a one-line setter `Set<F>` (was refused `member-write`); `Inc` / `Dec(F)`, `F` passed to a var / out parameter and a write into a record-typed member stay `member-write`, each with its reason -- before B1 the index recorded those three as READS and R2 planned code that did not compile. Guards `run_cyclefix_b1_memberwrite` and `run_cyclefix_b1_memberwrite_dcc` (W6-cyc3).
- `cycles --plan` / `--fix` R2 member hand-over now carries INSTANCE methods the consumer calls inside `with ... as TX do` (static, virtual, override; signature copied verbatim, directives dropped; dispatch to an override unchanged, pinned by `run_cyclefix_instmethod_dcc.ps1`); a call through the class name, a class method, a method pointer, an overload and a signature type of the cycle stay refused (W6-cyc4, plan B2, owner ruling 2026-10-25).
- `ask` / `compare`: a stale index now also prints `error[stale-index]:` after the existing message (`compare --format json`: the error object on stderr, the `compare/1` envelope still on stdout); the `ask-report:` prefix is unchanged (W6-misc, A14 follow-up).
- Docs: `excludeRoots` is described in `docs\INDEXING-AND-DB-ARCHITECTURE.md`; guard `run_allow_refuses_codeless_line` follows the H2 `///` -> declaration contract (W6-misc).
- Tests: `run_pas_uses_with_members.ps1` pins `pas_uses` with-members and RTL-ancestor classification (X3, T-16).
- `cycles --plan` / `--fix` A3: an interface `uses` entry between units of a cycle that the interface uses for nothing (index + lexical cross-check) moves to the implementation uses, or is removed when nothing uses it, instead of refusing `unresolved-edge`; a lexical hit keeps the refusal and names the identifier and line. `cycles` and `circular-uses` bind a bare uses name the way dcc does (exact unit, else the first DCC_Namespace scope; otherwise an external unit) -- the plugin's `uses DockForm` no longer binds to `DragLint.Plugin.DockForm` (W6-cyc2; plugin Part A: 4 `unresolved-edge` refusals -> mechanical). Guards: `run_cyclefix_intfmovedown.ps1`, `run_cycles_suffix_mapping.ps1` (extended).
- `cycles --fix` A4 (owner ruling 2026-10-25, "plan anyway"): a baseline that fails ONLY with `F2047 Circular unit reference` on a unit of the Part A group being fixed no longer refuses `dirty-baseline`; the plan is made and the build after the edit is the proof (`baseline.status` = `f2047-in-group`; a failed after-build says the baseline already failed). Any other dirty baseline, or an F2047 in another group, still refuses; guard `run_cyclefix_f2047_baseline.ps1` (W6).
- `cycles --fix` C5: `{$REGION}` / `{$ENDREGION}` / `{$WARN}` / `{$HINTS}` / `{$MESSAGE}` inside a uses clause are trivia for the clause lexer (kept byte for byte), so a clause edit no longer refuses `directive` on them; conditional directives still refuse. Guard: `run_cyclefix_clause_edits.ps1` c5-* cases (W6).
- `cycles --fix` C1: the `cast-unseen` ancestor walk continues past an IInterface ancestor declared in a unit of the cycle to the next one outside it (`TX -> TBaseForm (in the cycle) -> TForm` casts through `TComponent`); guard `run_cyclefix_r2.ps1` f16c1 (the old f16 refusal shape is now mechanical) (W6).
- `cycles --fix` C7 (partial): `export`, `local`, `near`, `far` are neutral routine directives for R1 (`export; stdcall;` is mechanical and stdcall is carried; an unknown directive still refuses); guard `run_cyclefix_r1.ps1` n1-n3 (W6).

### Fixed
- Write helpers and `rename`: a BOM-less UTF-8 file stays UTF-8 on write; `rename` columns are CHARACTER columns as the shared reader decodes the file (UTF-8 with or without BOM, ANSI), Apply writes through the shared encoding-preserving writer, and `rename` reports the binary / unindexed .dfm files it leaves alone (W5-D). Guards: `run_rename_encoding.ps1`, `run_rename_dfm_skipped.ps1`, `run_textedit_encoding.ps1`.
- Storage: `Migrate` re-raises a real DDL failure and tolerates only a duplicate-column error (F2);
  the FTS5 trigram tokenizer is probed separately and `string_fts_tri` is skipped when absent, so
  Migrate no longer raises on SQLite < 3.34 (B2).
- Storage: `SCHEMA_DDL_FTS5_FIRST` was off by 2, so `symbol_facts` was never created on a SQLite
  without FTS5 (B2).
- Guards: the extractor-version guard hashes the storage emit routines (F3) and its fingerprint check
  is no longer a tautology (F4); re-pinned without a version bump.
- Control channel: the stand-down BUSY reply is reachable when the store close hangs (F5).
- Plugin: the SaveNotifier per-file fallback goes through the job queue (no detached spawn, no fixed
  buffer) (F6); one re-lint per save reindex, only a started reindex is announced, and
  `run_indexjob_tests` guards it (F2-plugin).
- Lint: per-file `lint` no longer calls a `dl:ok` marker of an opted-in, `lint-all`-only rule unused (G).
- Battery: the heartbeat guard checks today's driver (per-runner budget) and a reachable timeout (HB);
  `run_uri_handler` / `run_protocol_verb` stage `drag-lint-open.exe` into a fresh worktree (X-06).
- Plugin: unused `TDragLintDiagContext.DbArgs` removed (H1).
- `rename`: a same-named handler on another form is left untouched and a `.dfm` event binding is
  rewritten only for the owner form and forms that inherit from it (X-25); `Apply` keeps each file's
  encoding, BOM and line breaks (F8).
- `doc-drift`: a `dl:ok` marker's colon is no longer read as a return type on a parameterless
  procedure (W4-ret).
- `doc-drift` / `document`: a call to `RaiseLastOSError`, `RaiseLastWin32Error`, `Win32Check` or
  `CheckOSError` (bare or `SysUtils`-qualified, unresolved in a project DB) counts as raising `EOSError`,
  so a documented `<exception cref="EOSError">` is no longer drift and `document` writes it; `Abort` /
  `OleCheck` stay out (owner ruling D2 a-narrow; query-time, no re-parse) (W5-D2).
- Control channel: the stand-down BUSY reply after a hung store close sets `FReplied` (no 5 s teardown wait), and the audit grace is computed in milliseconds, not by integer division (W5-C).
- Plugin: `ProcRun` reads engine output through a 1 MB stdout pipe, so a large report is no longer throttled to one 4 KB buffer per poll slice (8 MB: 15.4 s -> 3.4 s) (W5-E).
- Review markers: a second `// dl:ok` comment on the same line is a marker, not prose (W5-B).
- Battery: `Copy-TreeSitterDlls` skips an identical locked DLL (no collision under `-Jobs 4`); `run_info_verb` and `run_cli_narrowing_is_reported` are self-contained (W5-F1).

## v1.34.0-alpha -- 2026-10-25

**Requires a re-parse.** This section includes the unmerged release branch `e3d/rc2`: extractor
1.23.0-alpha + resolver 1.13.0-alpha. The first run after the upgrade re-parses every DB once
(hours on large projects). Items marked [rc2] need that bump; the rest do not.

### Added
- **`menu-tree` and `menu-drift` verbs.** `menu-tree --project <X.dproj> --db <db> [--root <caption>]
  [--format text|json|paths] [--output <file>]` reads the menus a plugin builds in code (static
  reader over the project DB and the CST) and prints the tree (`menu-tree/1`); exit 0 / 2 / 3.
  `menu-drift --project --db --registry [--format text|json] [--output]` compares that tree with the
  feature registry's `ide-menu` surfaces and reports `missing` (with a `renamed?` hint),
  `unregistered` and `moved` entries; exit 0 clean / 1 drift / 2 / 3. The plugin's own drift is
  zero (5 missing + 26 unregistered fixed).
- **IDE help line.** Options > General gains a *Help root* setting (edit + Test button); the DL page
  has a help line that searches an offline feature list (`help\dl\index.json`, shipped in the
  release pack) and opens the page; Help menu items open the feature list; **F1** on the
  drag-lint dock opens the active tab's feature page; the status strip shows the queued job
  titles (Now / Next / Then). The two Help captions lost their "(wiki)" suffix.
- **`cycles --f2047 [--unit <stem>]`** lists only the interface-only cycles dcc rejects (F2047).
- **`drag-lint-switch --vscode --status|--on|--off`** toggles `servers[delphi-lsp]` in the
  workspace `.vscode/mcp.json` (backup and restore, `--template`; `--on` without `.vscode` exits 3).
- **LSP proxy P0:** `--merge-diagnostics` and `--merge-budget-ms` merge the engine's diagnostics
  into the Delphi LSP's stream; stub push / scripted / log modes and a frame-interceptor seam.
- **`convert-apply` / `convert-scaffold`:** `--progress` (`batch_progress` lines), `exit_code`
  on `apply/1`.
- **`#migrate` output gaps (additive `apply/1`):** `migrate-applied`, `deliberate-break` and
  `migrate-check` carry the block's `from_type` / `to_type`; `migrate-check` carries `old_value`;
  `pas_uses[]` rows gain `migrate_to` and `rules_file` (status stays `mapped`); a member reached
  through `with inst do` is listed on its `pas_uses` row (never rewritten); `convert-validate`
  warns on a `#migrate` form `convert-apply` refuses.

- **LSP proxy (merge mode), all opt-in flags of `lsp --proxy`:** `--merge-completion` (union of
  Delphi LSP and drag-lint items by label+kind), `--merge-hover` (drag-lint facts appended below
  Delphi LSP's hover), `--merge-definition` (definition fallback; references and
  workspace-symbol answered by the proxy), `--delphi-lsp-bits 32|64` (forward to a 32-bit
  DelphiLSP), `--full-rules` (full built-in rule set on didSave, out of process, cost on stderr).
  The proxy warms the linter on the first didOpen and honours `dl:ok` / `drag-lint:ignore` markers
  in published diagnostics.
- **LSP server features:** documentSymbol, codeLens (caller counts), implementation, declaration,
  rename + prepareRename (WorkspaceEdit only; refuses with "index out of date" when an edit is
  not at its exact indexed position), semanticTokens/full, inlayHint (parameter names) and the
  command `draglint.showCallers`. Hover shows Analysis facts for a symbol with no doc row.
- **`menu-tree --with-dfm`**: `.dfm` menu surfaces (dxBar bars / ribbon / backstage / popups,
  VCL menus) are roots with the code-added links grafted in; JSON gains `ident` / `identPath` /
  `form`; a stale `.dfm` exits 3. The walker follows DevExpress item links
  (`ItemLinks.Add/Insert/AddButton`, `BeginGroup`, `Bars[n]`) and VCL external roots through
  `Items.Add` / field `.Add`. `menu-drift` keys app-menu surfaces by (form, path), implies
  `--with-dfm`, and defaults the registry to `<project>\_D-RAG\menu-registry`.
- **`forms-csv` algorithm v9** (v8 before): code-added menu items and DevExpress bar items linked
  in code appear in the bar/popup/sub-item tree of "How to open"; plugin expects algo 9.
- **`excludeRoots`** in `drag-lint-project.json` carves a vendored subfolder out of an owned root;
  the `[Tag]entry` grammar of project tags is documented.
- **`convrules-editor` (converter):** main-window clicks and commands are refused while the
  editor is busy; a converted-ancestor code use whose `pas_uses` entry is mapped is no longer
  reported as "left".
- **Resolver (rc2, requires re-parse):** bare reads of locals, params, consts and vars bind
  (B-28); `type_use` refs bind to the type they name (B-31); the implicit `Result` receiver is
  typed from the function's return type (N-07); a local receiver binds the nearest in-scope
  declaration of its name; chained receivers (`R.Inner.K`) are typed segment by segment.
- **Extractor (rc2, requires re-parse):** routine-local `const` / `type` sections emit symbols
  and refs, local enum values are scoped to their routine (N-04); a type alias's target emits
  `type_use` refs (`TTokList = TList<TTok>`); the member of `Self.X` records receiver `Self`
  (N-05).
- **`uses` clauses inside `{$I}` includes are indexed (N-06, rc2).** Depth-0 include uses become
  `unit_uses` rows on the HOST file (section of the directive, coordinates inside the .inc) with
  new columns `origin_path` and `include_line` (NULL for a unit's own text); `cycles`,
  `circular-uses`, `deps-report` and charts see the edge. `--no-preprocess` extracts none. A host
  is re-parsed when an include it took uses from changes.
- **Refusal kind `uses-in-include` (rc2).** No uses editor edits an include: `cycles --fix` /
  `--plan` refuse such a cycle; `uses-fix` prints `skipped: <Unit> -- used from include ...`
  (JSON `skipped_include[]`, `skipped_include_count`); `find-unit` and `create-enum-helper`
  refuse an include-only section; `rename` of a unit used from an include refuses, even an .inc
  with no `files` row.
- `preprocess-file --include-sites` prints the active include sites (diagnostic); internal verb
  `dump-parse-uses` (rc2).
### Changed
- `convert-apply` refuses a unit that is not in the index, single and batch (was: proceeded).
- A `DL_NONE` marker is skipped by the uses reconciliation (no `uses-unit-unresolved` item, no
  `uses_unresolved[]` row).
- A second, different `--rule` is refused (exit 2) instead of silently replacing the first.
- `lint-all` tracks in-repo `ownRoots` declarations, so a worktree lints the whole project
  (was: only the files under the worktree).
- The `compare` verb writes the new run's chart bundle to a per-run folder, not the shared
  `%TEMP%\drag-lint-reports`.
- `info --db <not a database>` reports verdict `unreadable` instead of ending FATAL.
- `lint <file>` is faster: class metrics load one by-kind class list, members only for measured
  classes.
- The castlib `StripDB` cast accepts the string alias `TFileName`.
- Exit codes for an unknown verb (2) and an unknown flag (3, the stale-index code) are
  documented, not renumbered. The `--help` verb reference is generated from the feature registry.

- MCP `rename_symbol` applies the same conflict and include-uses refusals as the CLI.
- Rename (CLI, MCP, LSP): edits sit on the identifier token, the global implementation header is
  renamed, snapping happens only off a declaration keyword and never retargets a moved ref; a
  stale edit refuses (CLI exit 2); a binary `.dfm` is refused.
- Lint rule loader skips a nested `rules` dir and dedupes stray same-id copies with one stderr
  warning; the plugin's live lint passes `--db` for units shared by several projects (T-05).
- `context` callers are scoped to the target constructor (bound refs to other symbols dropped).
- `menu-tree` / `menu-drift` print their own `--help`; `ghost-check` no longer leaves an empty
  `_D-RAG` beside the project (only `--in-place` creates it).
- LSP `publishDiagnostics` drops exact-duplicate findings (parity with the CLI).
- Lint findings on an include uses row (`used-unit-not-resolvable`, `unused-unit-in-uses`,
  `layering-violation`, per-file `circular-uses`) are reported on the host at the `{$I}` line,
  message ending ` (in include <Name.inc>, line <n>)` (rc2).
- Schema (rc2): `unit_uses.origin_path TEXT`, `unit_uses.include_line INTEGER`,
  `idx_unit_uses_origin` -- additive, ALTERed on the next writable open; no schema-version bump.
### Fixed
- `context`: the Impl slice refuses a stale anchor instead of showing another routine's body.
- `document`: `--qname` documents every overload of the name; two declarations on one line are
  skipped (one line) instead of stacked or refused. Stale `dl:ok` markers: every stale rule of a
  multi-rule line is reported in one pass, with a hint per rule.
- `cycles --fix` names a refused symbol at its declaration line, not at its doc-comment start.
- `cycles` and `circular-uses` agree on a bare uses name (a unique last segment maps to its unit).
- Lint false positives: `dataset-open-without-close` skips a local of a same-file type with a
  plain `Active` field; `off-by-one-count` no longer fires after `SetLength(X, Length(X) + 1)`;
  `loop-var-after-loop` stops at a later `for-in` that re-binds the counter;
  `redundant-parentheses` skips the argument list of a generic call misread as comparisons;
  `confusable-identifier` compares the locals of one routine with each other;
  `magic-literal` exempts a literal that is the whole right side of a named-field assignment;
  `referenced-never-set` credits a write through another instance of the same class; the
  Doc.Regions fence constants are accepted.
- Rule sidecar key `exclude_if_preceded_by` is documented.
- Lint: `used-before-assignment` treats a member write through an unassigned class local as a read
  of the base; `referenced-never-set` credits a write through `property P write FField`.
- Resolver (rc2): anonymous-method `Result` types compare after unit-qualification normalisation;
  `Result` typing is declined only inside an anonymous method of ANOTHER return type; a local
  declared after the site is never bound.

## v1.33.0-alpha -- 2026-10-20

No extractor change (1.22.0-alpha): no re-parse.

### Added
- **`cycles --fix`: the mechanical, compile-gated fix of one circular group (E18).**
  `cycles --fix --project <X.dproj> --db <db>` plans one group (`--cycle <n>`, `--unit <stem>`,
  or the first mechanical one), stages it in a shadow tree and builds the project first (the
  baseline gate; `--no-compile` skips it) -- a dry run that writes no source file, exit 0
  mechanical / 1 refused / 2 error, `cycle-fix/1` JSON. `--apply` writes it under `.BCK<n>`
  backups (`--no-backup`), builds in place with one bounded repair (R4) or rolls every file
  back, re-indexes (`--no-reindex`) and re-runs `cycles` against the prediction: exit 0
  written and verified (or written with `--no-reindex`, unverified) / 1 refused, rolled back after a
  compile error or build timeout, or written but not verified / 2 error -- a write or build failed
  part-way (rolled back, project not changed, or the rollback failure is named), or bad flags;
  `--apply --no-compile` is exit 2.
  `--part all` (needs `--apply`, refuses `--no-reindex`) applies Part A then Part B. Every
  refusal is named (`dirty-baseline`, `compile-error`, `build-timeout`, `anchor-mismatch`,
  `non-ascii-text`, `base-class`, `receiver-unknown`, `unit-leaves-program`, `manual-edit`,
  `blocked-symbol`, `unresolved-edge`, `edge-still-used`, ...; the full list is on the wiki
  page). Every build is `msbuild /p:Config=Debug` for `--platform` (default win64). A rollback
  restores the sources, not the DCUs the failed build wrote: rebuild after a rollback. The
  default scratch (shadow tree, build logs) is deleted at exit unless the run's output cites a
  file in it; then it is kept and named on stderr, so the cited file exists; the dry run's
  `Shadow tree:` line says which. A `--library-db` that does not open answers `--format json`
  with a `cycle-fix/1` error document. Without `--cycle` / `--unit` the text output names the groups the run did
  not plan, with a `--cycle <n>` hint. `info --json` capability `cycle_fix`.
- **Part B recipes R1 and R2.** R1 routine-call inversion: an edge that is exactly one routine
  whose signature types live outside the cycle is called through a procedural variable
  declared in a leaf. R2 member hand-over: an edge that is only `is` / `as` against one class
  plus member reads goes through an `I<Class>Surface` interface declared in the class unit's
  leaf.
- **Fix-it surfaces.** `cycles --plan` prints a "Fix it" block per group (the exact dry-run
  and apply commands); `cycles --format json --causes [--project <X.dproj>]` adds per-group
  `fix{available,part,dry_run,apply,edges[],reason,followup}`; `lint <file> --format json`
  reports `circular-uses` per unit of a cycle with a `fix_hint`. IDE: *drag-lint > Uses &
  Dependencies > Fix Circular Uses Mechanically (dry run)...*, the Uses & Deps tab's
  *Circular uses* section (Dry run / Apply per group), and *Fix this cycle (dry run)...* /
  *Apply cycle fix...* on a `circular-uses` finding in the Structure window's Diagnostics
  tree. Every IDE-started run passes the active platform as `--platform`; the tab's Apply
  asks Yes / No first, like the tree; each job has a 120 minute limit, above the longest run
  the engine's own limits allow one `--apply` (3 builds x 30 min + re-index + `cycles`
  10 min each), so the engine always rolls back before the IDE could kill it (the
  `--part all` iteration limit is the same).

### Fixed
- `cycles --plan`'s predicted re-check output lists the groups in the order `cycles` really
  prints them.
- A plan's uses-clause edits are minimal, lexer-based edits: comments inside the clause
  survive, and a compiler directive inside it refuses the edit (`directive`) instead of
  dropping it.

### Changed
- The `circular-uses` message, in `lint` AND `lint-all`, now ends with
  ` fix: drag-lint cycles --fix --project <X.dproj> --unit <stem>` (the project given to
  `lint`, else that placeholder); a tool that matches the whole message text must allow for it.
- `circular-demo` carries three cycles instead of one (E18 phase 2): the original
  interface-coupled four-unit cycle, unchanged; a three-unit implementation-only cycle whose
  only cheap cut is a single routine call (`DemoBlueprint -> DemoBlueprint.ViewModel`); and a
  two-unit one whose only cheap cut is a member access behind `is` / `as`
  (`DemoUIConnect -> DemoGagePort`). Both new shapes are modelled on real client cycles that
  `cycles --plan` refuses today; `CYCLE-REPORT.md` records the hand-written recipes that cut
  them (0 errors, output identical) and the two compile traps (E2010 const-signature, E2015
  `TObject` receiver). README / wiki excerpts and `run_cycles_plan_followable.ps1` follow.

## v1.32.0-alpha -- 2026-10-19

Extractor 1.22.0-alpha: every index re-parses ONCE on its next run (hours for large trees).

### Added

- **`convert-apply` applies `#migrate` inside a `#convert` block (C18 member replacement, slice 1).** `#migrate Old -> New` renames the member at every bound `.pas` access site of the block's converted instances -- methods and events as well as properties (items[] `migrate-applied`); `#migrate Old -> DL_NONE` wraps each site as `DL_NONE(inst.Old)`, keeping the old text, so the unit fails to compile on exactly those lines until converted by hand (items[] `deliberate-break`, field `todos`). Both make the member `mapped` in `pas_uses[]`. A `with` block, an unverified receiver, a scoped / template / uses-unit form, or a member a `#link` already converts is never rewritten (items[] `migrate-check`). Idempotent; `info --json` capability `migrate_members`. Index columns are now converted from UTF-8 bytes to characters for every `.pas` access-site rewrite (`#link` renames and the StripDB value cast too), so a non-ASCII character earlier on the line no longer hides or shifts a site. Guard: `tests\autotest\run_convert_apply_migrate.ps1`.

- **`round-trip` is answered by the engine itself, in Delphi -- every one of the 26 chart questions is now in-process.** The trace is the same Form A document (`trace.dlgraph`): the anchor from the selection through the datasource chain, the WRITE half (wiring, handler, crossing, server dispatch, apply, column, response) and the READ half (the fill route, the server query, the rows back), every step anchored, every guard quoted verbatim from fresh source, every hop the walk cannot make a numbered STOPS, ALSO derived from the index, a calculated anchor offering its source fields; the chart is drawn from the written text, never from a second walk, and the bundle page links every anchor the indexes hold once. Output matches the PowerShell emitter (`Test-Parity -Mode Question`: text 0 differences, 8 of 9 bundle files equal including `trace.dlgraph` byte for byte). `Emit-RoundTrip.ps1`, `Trace.FormA.ps1`, `Trace.Walk.ps1` and `Trace.Chart.ps1` are no longer shipped (they stay in the repo as the parity reference). PowerShell 7 is no longer needed for any chart question.

- **`who-writes` and `who-reads` are answered by the engine itself, in Delphi.** That makes 25 of the 26 questions in-process -- only `round-trip` still runs through PowerShell. The routines come from the engine's own resolved find-callers computation in-process (uncapped), every row anchors its first access site by line AND column from a bounded site query, the two routes are cross-checked and a disagreement is reported, not averaged, and what the index holds UNBOUND is disclosed by name and never counted -- so a zero in one direction is always printed beside the other direction's count. The bundle header takes the emitter's own wording for a count find-callers does not fully report, exactly as the script did. Output matches the PowerShell emitter (`Test-Parity -Mode Question`: text 0 differences, 7 of 8 bundle files equal, for both questions). `Emit-MemberAccess.ps1` is no longer shipped (it stays in the repo as the parity reference).

- **`cycles` is answered by the engine itself, in Delphi.** That makes 23 of the 26 questions in-process; the strongly-connected groups come from the engine's own uses-graph walk in-process, every arrow is a measured `unit_uses` edge, and the verdict counts the sections exactly as the script does. Output matches the PowerShell emitter (`Test-Parity -Mode Question`: text 0 differences, 7 of 8 bundle files equal; meta.json now carries a string array, `EdgeList`, exactly as ConvertTo-Json writes it). `Emit-Cycles.ps1` is no longer shipped (it stays in the repo as the parity reference).

- **`architecture` is answered by the engine itself, in Delphi.** That makes 22 of the 26 questions in-process; the source-directory zones, the zone-to-zone edge counts and the back-edges come from the index in-process, the third-party groups from the engine's own deps-report rollup. Output matches the PowerShell emitter (`Test-Parity -Mode Question`: text 0 differences, 7 of 8 bundle files equal). `Emit-Architecture.ps1` is no longer shipped (it stays in the repo as the parity reference).

- **`path` is answered by the engine itself, in Delphi.** That makes 21 of the 26 questions in-process; the engine's own call-path walk decides found and length in-process, and one recursive query over the same resolved call_edges enumerates every shortest path, with the script's exact count, cap and disclosure. Output matches the PowerShell emitter (`Test-Parity -Mode Question`: text 0 differences, 7 of 8 bundle files equal; the parity probe now takes `--to`, so the two-routine question is compared like the others). `Emit-Path.ps1` is no longer shipped (it stays in the repo as the parity reference).

- **`wiring` is answered by the engine itself, in Delphi.** That makes 20 of the 26 questions in-process; registrations, resolution sites and event handlers come from the engine's own di_bindings lookups in-process, the index-wide total and the kind check are the script's. Output matches the PowerShell emitter (`Test-Parity -Mode Question`: text 0 differences, 7 of 8 bundle files equal). `Emit-Wiring.ps1` is no longer shipped (it stays in the repo as the parity reference).

- **`hierarchy` is answered by the engine itself, in Delphi.** That makes 19 of the 26 questions in-process; the type's heritage and descendants come from the engine's own ancestors / descendants lookups in-process, the name lookup and the collision, self-reference and closure rules are the script's. Output matches the PowerShell emitter (`Test-Parity -Mode Question`: text 0 differences, 7 of 8 bundle files equal). `Emit-Hierarchy.ps1` is no longer shipped (it stays in the repo as the parity reference).

- **`butterfly` is answered by the engine itself, in Delphi.** That makes 18 of the 26 questions in-process; both wings come from the engine's own reverse and forward call-tree walks in-process, one row per symbol at its shallowest hop and one arrow per distinct parent-child pair. Output matches the PowerShell emitter (`Test-Parity -Mode Question`: text 0 differences, 7 of 8 bundle files equal; the ExportPdf byte size in meta.json is masked in the parity compare because cairo's PDF size varies by a byte between two runs of one question). `Emit-Butterfly.ps1` is no longer shipped (it stays in the repo as the parity reference).

- **`what-it-calls` is answered by the engine itself, in Delphi.** That makes 17 of the 26 questions in-process; the callee direction of the same unit as `who-calls`, over the engine's own forward call-tree walk. Output matches the PowerShell emitter (`Test-Parity -Mode Question`: text 0 differences, 7 of 8 bundle files equal). `Emit-WhoCalls.ps1` is no longer shipped (it stays in the repo as the parity reference).
- **`who-calls` is answered by the engine itself, in Delphi.** That makes 16 of the 26 questions in-process; it calls the engine's own reverse-calltree walk and find-callers name match in-process. Output matches the PowerShell emitter (`Test-Parity -Mode Question`: text 0 differences, 7 of 8 bundle files equal).
- **`drag-lint mcp-config (--claude-code | --vscode | --all)` -- registers `drag-lint serve` with
  MCP clients.** Writes `{"type":"stdio","command":"<engine>","args":["serve"(,"--db","<index>")]}`
  (plus `"env":{}` for Claude Code) into `~\.claude.json` `"mcpServers"` (`CLAUDE_CONFIG_DIR` wins)
  and/or `%APPDATA%\Code\User\mcp.json` `"servers"`: merged (only the named entry changes, numbers
  keep their text), backed up (`<file>.bak-<stamp>`), written through `<file>.tmp-<pid>` after a
  re-check that the file did not change, idempotent (`unchanged` writes nothing), in the file's own
  line-ending style, UTF-8 without BOM. `--remove` takes only our entry out; an entry by that name
  running something other than `drag-lint.exe` is refused, as is a file with comments or trailing
  commas (the entry to paste is printed) or invalid JSON (exit 1). `--all` skips a client that is not
  installed; naming one that is not installed, or a `--db` that does not exist, is exit 2. `env` / `headers` values
  print as `***`. `--dry-run`, `--json`, `--name`, `--engine`, `--config-path`, `--home-dir`,
  `--appdata-dir`. File edit only -- the script's `claude mcp` CLI mode is not ported. Replaces
  `charts\src\Set-DragLintMcpConfig.ps1`. Guard: `tests\autotest\run_mcp_config_verb.ps1` (scratch
  copies only, golden parity with the retired script, asserts the real files unchanged).
- **`drag-lint protocol register|unregister|status` -- the `draglint://` click-to-source registration is
  an engine verb.** It writes one per-user key, `HKCU\Software\Classes\draglint` (never HKLM), pointing
  at `drag-lint-open.exe` in place (default: beside `drag-lint.exe`). `status` classifies the current
  registration as `ours`, `legacy-powershell`, `foreign` or `none` (exit 0 only for `ours`;
  `--json` schema `protocol/1`). `register` refuses a missing handler (exit 2), a `*-wt\` worktree
  path and a foreign registration (exit 1) unless `--force`; it replaces the legacy PowerShell
  registration silently and deletes that script's `%LOCALAPPDATA%\drag-lint\Open-DragLintUri.ps1`
  copy. `--dry-run` writes nothing. Replaces `charts\src\Register-DragLintProtocol.ps1`. Guard:
  `tests\autotest\run_protocol_verb.ps1` (scratch registry root only; asserts the real key unchanged).
- **`drag-lint-open.exe` -- the `draglint://` handler is a GUI helper, not a PowerShell script.** It validates the
  link before anything else (local drive path, source extension, digits-only line/col, case-insensitive
  scheme), writes to the plugin's pipe and falls back to Notepad; rejections go to
  `%LOCALAPPDATA%\drag-lint\logs\uri-handler.log`. The installer's `draglint://` and MCP tasks now run the two
  verbs above. Docs: `docs\wiki\Draglint-Protocol-Handler.md`, `docs\wiki\Register-MCP-Server.md`, feature
  registry entry `protocol-handler`.

### Fixed

- **Extractor (1.22.0-alpha): a member on an indexed receiver is now a reference.** `S[First].IsWhiteSpace`, `A[I].Field:= 1`, `N:= A[0].Fn` and `A[I].Sub.Leaf` emitted no ref, so `unused-unit-in-uses` flagged `System.Character` (TCharHelper) as a dead import whose removal fails E2671, and `find-callers` under-reported such members. They now emit `member-access` refs (B-13; guard `run_indexed_receiver_member_refs.ps1`).

## v1.31.7-alpha -- 2026-10-19

### Fixed
- **`library-drift` no longer reports a library root as missing when the section's own walk filter excludes it** (e.g. a `...\Win64` lib folder under the global `"Win64"` exclude): such roots are listed as `excludedRoots` / "EXCLUDED BY CONFIG" and do not fail the exit code (B-02).
- **`convert-apply` checks the target unit's own `.pas` and `.dfm` against the index**: a stale target is a dry-run WARNING (`freshness.fresh=false` + reason) and is refused under `--apply`, instead of writing output computed from the stale index (B-18).
- **`reconcile-project --db` heal runs the same post-walk link stages as `index`** (uses-targets, ancestry, facts-inherited, helpers -- one shared list): a healed unit no longer loses its inherited-field facts (B-24). Indexes healed by an older engine keep the wrong facts until the file is re-parsed or `--rebuild`.
- **`rename` refuses (exit 2) when the old name occurs as an identifier in an `.inc` file of the project closure**, naming the file(s) -- include text has no refs until the 1.22 extractor release.
- **`index --watch` reports `skipped N up-to-date` per tick**, not cumulatively.
- **`usages` splits field accesses into reads and writes** (from `member_accesses.mode`) instead of counting every `X.Field` as a call, and a qualified `--name TFoo.Field` finds its refs (CLI and LSP share one helper).
- **"no database" refusals go to stderr** (`NoDbResolved`, shared by 15 verbs, and `outline`'s not-found lines); exit codes unchanged (B-21).

### IDE plugin
- **A `format` exit 2 is reported as a usage error** (with the engine output), not as a failure to start the engine.

## v1.31.6-alpha -- 2026-10-19

### Fixed
- **`lint --project-rules` no longer prints the stale "STILL NOT reported: doc-drift/missing-doc" banner** (B-26); `lint --fix --apply` without `--project-rules` says on stderr that doc-drift fixes are not produced.
- **`find-callers` with 0 results hints at `usages`** on stderr (field reads are not calls) (B-38).
- **`compare`: `--db` is on its `--help` line, and a quoted `--command "...\"path\"..."` arrives intact** (B-25).
- **`query --text` finds short string literals** (exact whole-text matches rank first, before `--limit` cuts) **and accepts a Pascal-quoted `--substring`** (B-27).
- **A DB in the middle of `index --rebuild` answers membership "unknown", not "not a member"** (B-23).
- **Doc facts label a call from a `.dpr` main block or an initialization/finalization section as such**, not as "declaration".
- **`index --watch` re-scopes every tick**: the whole-DB resolve latch, the resolver-stale flag and the parsed-file count are per tick, and a WAL checkpoint no longer leaves a statement open (every later tick used to fail with "SQL statements in progress").
- **The whole-DB reason counts pruned files as "removed"**, not "changed".
- **`used-before-assignment`: a shadowing inline `var` re-declaration gets its own slot** -- an outer variable is no longer treated as assigned (or unassigned) by an inner block's same-named inline var (B-14).
- **`format`: a YADF exit 3 ("declined") is not a failure** -- exit 0 with a "Declined:" line; exits 1/2 still fail (B-36).
- **Resolver version 1.12.1-alpha** (the `--watch` per-tick resolve scope): every index re-resolves its call edges once on its next `index` run -- seconds to minutes, no re-parse.
- `lint-all` / `lint-project` / `check-ast --fix --apply` no longer print the per-file `lint` note telling them to pass `--project-rules`, a flag they do not take.

### IDE plugin
- **Streaming jobs have a deadline, a cancelled job kills its whole process tree (job object), and the job queue cancels a running child on shutdown** instead of waiting for it.

### Tooling
- `publish-release.ps1` builds the installer instead of zips (B-01/T-19); `tests\autotest\prepare_battery.ps1` creates the artifacts a fresh worktree lacks; docs-sync / rename-owners / lsp-switch guards default `-Exe` to the worktree's own build; the legacy doctest wrapper puts the engine folder on PATH (a rebuilt `T7_storage.exe` imports tree-sitter).

## v1.31.5-alpha -- 2026-10-18

### Fixed
- **A binary `.dfm` is named, not a parse error.** `index` reports "binary DFM (TPF0) -- save as Text DFM..." instead of "parse error (1,1)". Text files are extracted byte-for-byte as before (no re-parse). Guard: `tests\autotest\run_vm_polish_guard.ps1`.
- **`index` no longer writes "FTS5 probe: AVAILABLE" to stderr** (it showed as a red NativeCommandError in PowerShell 5.1).
- **`used-unit-not-resolvable` knows the unscoped RTL/VCL names** (`ActiveX`, `ComObj`, `CommCtrl` ... 490 names walked from the Studio 37 source), and its advice text is neutral instead of Orpheus/BDE hints. Guard: `run_used_unit_rtl_aliases.ps1`.
- **Config tool Save writes only your edits into the file it opened** -- unmodelled keys are kept and no merged local manifest is written into the global file (B-22). `migrate-dbs` keeps unmodelled keys too. Guards: `run_config_save_guard.ps1`, `run_migrate_dbs_keeps_unmodelled_keys.ps1`.
- **`resolve-dbs --in` prints a stderr NOTE for a file no index covers** instead of silence (B-20). Guard: `run_resolve_dbs_in_uncovered.ps1`.
- **Multi-project rename checks each owner against its compile closure**: a unit reached transitively but missing from the index refuses the rename instead of a partial apply and a broken build (B-03).
- **`object-leak` ignores `TArray<T>.Create`; `used-before-assignment` does not count `with Rec do` on a record local as a use** (a class local still fires) (B-08, B-14).
- **Index into a new database is quiet and accurate**: no no-resolver-stamp / no-scan_type notes and no "limit 0"; the whole-DB reason gives real new/changed counts; the ~37-minute warning prints only from 1M refs (`DRAGLINT_WHOLEDB_SLOW_REFS` overrides).
- **`allow` accepts a whole-routine metric marker wherever `lint` reports it** (large files, nested routines, multi-line headers) -- `lint`, `lint-all` and `allow` share one routine-metric pass (B-10, B-11). An `allow` batch on a wrapped statement no longer deletes the continuation line's marker (B-12). `lint-all` refuses `--file` / `--in` (exit 2) instead of ignoring them.
- **`document --apply` keeps what it cannot see**: a managed facts block is kept when a hand-written summary leaves no fence (B-05); shared units converge -- a certain caller is never downgraded to `?` by a project that cannot resolve it, ending the YADF/YADFOT rewrite loop (B-06); regeneration keeps the legacy Pure paragraph the checker accepts (B-07).

### IDE plugin
- **Job timeouts are enforced while the engine runs.** On expiry the process tree is killed and the job shows "timed out after N s"; a rename with stale owners gets 600 s per owner (B-19).

## v1.31.4-alpha -- 2026-10-17

### Distribution
- **The installer is the release package.** `drag-lint-setup-1.31.4-alpha.exe` installs the engine, the tree-sitter grammars, `sqlite3.dll`, the rules and the converter into `Program Files\drag-lint`; the per-platform zips are no longer published. Verified on a clean VM with only Delphi 5 installed (no RAD Studio): `info` reports FTS5=True; `index`, `query`, `find-callers`, `outline`, `lint` and `lint-all` run over Delphi 5 `Source\Vcl` (127 files, 58,434 symbols).

### Fixed
- **`sqlite3.dll` ships with the engine.** The engine loads it dynamically; nothing shipped it, so on a machine without RAD Studio `info` reported FTS5=False and `index` stopped with FireDAC error -314. The build stages it next to the exe, the installer installs it, and the version resource of the installer says 1.31.4.0 (was 0.0.0.0). Guard: `tests\autotest\run_installed_layout_sqlite.ps1`.
- **`type-name-prefix` traces the ancestor chain into the library index.** A class whose ancestry leaves the project index (`EKeyViolation = class(EDatabaseError)`, ORM3 `BASICS.PAS:446`) is now classified through the `--library-db` / manifest library index (`lint` and `lint-all`), so it asks for "E", not "T". An ancestor found in NEITHER index is reported once as an ERROR-severity index gap (`Ancestor "X" of class "Y" is in neither the project nor the library index ...`) and no prefix is guessed; with no library index, or no `--db` at all, an untraceable class is silent (only a missing ancestor, `TObject` or `Exception` decides the letter there). The 1.31.3 name heuristic no longer picks a letter. A class that is missing from a stale project index (unit edited after indexing) is silent, not guessed as a plain class.
- **The `type-name-prefix` autofix takes its letter from the finding.** `lint --fix --fix-naming` reads the prefix from the finding's own message, so the fixer and the checker cannot disagree: `EKeyViolation` is never renamed `TEKeyViolation`, and an index-gap finding is never auto-fixed. Guard: `tests\autotest\run_type_prefix_exception_ancestor.ps1` (sections A, Y, B, B-all, C; fixture `tests\lint-project\typeprefix-split`).

## v1.31.3-alpha -- 2026-10-16

### Fixed

- **Fix all in unit did nothing when the project had a member under a registry LIBRARY root
  (e.g. `ArrayHelper.pas`).** The multi-project rename's freshness check counted that `.dproj`
  member as missing from the owner's index, so the owner was permanently stale and `--apply`
  dropped every rename (75 in the report), ending with "no fixable findings". The check now
  considers only members the project owns (`ProjectOwnedMembers`). The CLI summary now says
  `autofix: nothing written -- N rename(s) dropped: <reason>` and appends `, N rename(s) not
  written` when some were written and some were not.
- **IDE plugin: Fix all shows the wait cursor while it runs and refuses a second fix.** The job
  queue marks fix jobs Busy; the Structure form hooks the cursor and answers a second Fix all
  with a refusal (`RefusedWhileFixRuns`) instead of queueing a conflicting write.
- **`type-name-prefix`: an exception class whose direct ancestor is exception-named is no longer
  told to use `T`.** `EKeyViolation = class(EDatabaseError)` is accepted, and Fix all no longer
  renames it to `TEKeyViolation` (`AncestorNamedLikeException`). Name heuristic only; the
  library-index hop is planned for 1.31.4-alpha.
- **Naming autofix no longer half-applies a rename against a stale index.** Since const-casing
  renames word by word (`glyActive` -> `GLY_ACTIVE`), a stale use site that the position guard
  skipped left the declaration renamed and the use not, so the unit no longer compiled. A rename
  that changes more than letter case is now all or nothing: one skipped site drops the whole
  rename, and it is counted as skipped (stale index), as the multi-project path already did.

Extractor unchanged (1.21.1): no reindex needed.

## v1.31.2-alpha -- 2026-10-16

### Fixed

- **`index --project <X> --db <Y>` refuses a database stamped as ANOTHER project's index.** When
  Y's `project_tag` is non-empty and is not X's, the run exits 2 before touching the file, names
  both projects and suggests `resolve-dbs --project <X>`. The bare `index <X.dpr|.dproj>` form
  is checked the same way. `--rebuild` proceeds, with a NOTE: it is the remedy the multi-project
  rename's tag-mismatch advice prints, and it clears before it writes. An untagged DB is accepted.
- **IDE plugin: save-reindex and "Rescan this unit" wrote the active project into the LAST-OPENED
  project's DB.** The DB is now the manifest's unique owner of the ACTIVE project
  (`ManifestDbForProject`); no unique owner -> nothing queued, logged. The no-project per-file
  fallback targets the DB covering the saved file, or skips. On 2026-10-16 every save ran
  `index --project MyApp.dproj --db Delphi13MigrationAssistant.sqlite`.
- **IDE plugin: project-open auto-index used the folder form** (`index <dir> --db <projectDb>`,
  which widens a project DB); it is now `index --project <the .dproj>`. The "scan libraries"
  setting no longer affects this spawn (a library scan does not belong in a project DB).
- **IDE plugin: the job queue logs each job's command line at start and its exit code at end.**
Extractor 1.22.0-alpha (one re-parse for all three fixes).

### Fixed

- **Bare calls in a statement-level inline if** (`if C then Foo else Bar;`)
  now emit call refs for both branches. Guard:
  `tests\autotest\run_bare_call_in_exprif_refs.ps1`.
- **`$` in an unquoted SQL identifier** -- `FIB$ENUMVALUES` is no longer cut
  to `FIB` in `sql_writes`, and a SELECT from such a table keeps its
  `sql_reads`. Guard: `tests\autotest\run_sql_dollar_identifier.ps1`.
- **Double-quoted SQL identifiers** (`FROM "Mixed Case"`, `INSERT INTO "T"`,
  `UPDATE OR INSERT INTO "FIB$X"`, multi-`Add` queries) are now recorded in
  `sql_reads` / `sql_writes` verbatim -- quotes stripped, case preserved,
  `""` unescaped -- instead of yielding no fact. Guard:
  `tests\autotest\run_sql_quoted_identifier.ps1`.

## v1.31.1-alpha -- 2026-10-14

### Fixed

- **A multi-project rename no longer trusts an owner whose index cannot vouch for it (high
  severity).** An owner whose index was built from ANOTHER project (stored `project_tag` differs
  from the owner's project file) is now `unverified` -- refused, with a `--rebuild` hint, never
  auto-reindexed. An owner whose index lacks one of its declared project members is `stale` in
  the preview and reindexed once on apply; still missing -> `unverified`. Before, both read
  `index=fresh` with a confident edit count of 0, and "Fix all in unit" on ORM3 `BASICS.PAS`
  would have renamed the shared declaration and broken DMTEST (whose index was Micronite2027's
  closure). No plugin change: the IDE already refuses on `unverified`. Units reached only
  transitively (not project members) are not checked yet -- INBOX
  `INBOX-rename-owner-transitive-members-unchecked.md`.
- **pchar-arithmetic decides on the declared type, not a `P` prefix.** It matched
  `^P[A-Z][a-z]` names, so `PRows := PRows + [Row]` on a `TArray` fired and a typed `PChar`
  named `Walk` did not. A new query predicate `(#declared-type? @ident "regex")` finds the
  operand's declaration in the file (inline vars above the use, routine locals and parameters,
  unit vars; innermost wins) and matches its type. An operand whose declaration is not visible
  there -- a field, another unit's global, an untyped inline var -- is now SILENT (no guess).
- **`lint <file>` no longer calls a live `dl:ok` marker unused when it did not evaluate the
  marker's rule.** Cross-file duplicate-code (always), project rules and class metrics with no
  index covering the file, doc-drift / missing-doc without `--project-rules`, unit-not-in-dpr
  without `--project`. lint-all still judges every marker. Guard
  `run_marker_unused_unjudgeable_rules.ps1`.
- **used-before-assignment:** an out/var argument of a call in an inline-if CONDITION now counts
  as assigned in its branches (`var K := if Find(X, Rt) then Rt.Id else 0`), and an inline
  `var X: T;` declaration is no longer read as a use of an earlier same-named inline var.
  Analysis only -- extractor version unchanged.

## v1.31.0-alpha -- 2026-10-14

### Added

- **Four more chart questions are answered by the engine itself, in Delphi: `feeds-from`,
  `lands-where`, `consumers` and `exception-paths`.** That makes 15 of the 26 questions
  in-process; the rest still run through PowerShell. Output matches the PowerShell emitters
  (`Test-Parity -Mode Question`: text 0 differences, 7 of 8 bundle files equal on each).
  `Emit-FeedsFrom.ps1`, `Emit-LandsWhere.ps1`, `Emit-Consumers.ps1` and
  `Emit-ExceptionPaths.ps1` are no longer shipped.
- **Ported questions carry the SQL and server indexes** (`-SqlDbPath` / `-ServerDbPath`)
  in-process; a question that reads one refuses a missing index with exit 2.

### Changed

- **`compare` pairs a reading question's SERVER / SQL index from `report-pairs.json` in-process.**
  `compare` passes only `--db`, so `feeds-from`, `lands-where` and `consumers` failed with
  "needs -SqlDbPath". The pairing step now lives in one unit, `DRagLint.Charts.Pairs`, shared by
  `ask` and the Delphi producer.
- `exception-paths` walks 3 levels by default when no `-Depth` is given, as the PowerShell path does.
- IDE plugin: the `ask` exit-2 dialog header no longer claims the indexes could not be resolved
  (exit 2 also covers an unknown question, a missing target or a pairs-file problem; the engine's own
  reason is shown below). Needs a plugin BPL rebuild.

### Fixed

- **`exception-paths` call-site and try-block positions past line 21474 no longer overflow**
  (`line * 100000 + col` is now Int64; `DRagLint.CLI.pas:29442` printed as `:-13507`).
- `Test-Parity`'s text positive control removes its planted copy and `.err` even when something throws.
## v1.30.1-alpha -- 2026-10-14

### Changed

- **`lint <file> --db` serves three whole-graph project rules from an on-disk cache.**
  circular-uses, enum-helper-separate-units and duplicate-global-decl read only the indexes, so
  their answer is the same for every file until an index changes; the IDE spawns `lint` on every
  tab switch, edit and save and paid for them each time. They are now cached per project index in
  `%LOCALAPPDATA%\drag-lint\cache`, keyed on the engine build and the size + last-write time of the
  project and library index files (any writer invalidates -- another engine, a one-file reindex, a
  resolver pass). `index --project` and project sections of `index --all` warm it (+4.5 s on ORM3
  Micronite2027); `lint` fills it lazily otherwise, and writes only when no index changed during the
  run. `lint-all` does not use it. `DRAGLINT_RULE_CACHE=0` turns it off. Measured on ORM3
  BASICS.PAS: 1.30.0 11.5 s -> 4.5 s on a hit (9.3 s on a miss), 0 finding differences;
  `lint-all` byte-identical (9,427,865 bytes); cache file 30 KB.
- **repeated-type-switch is no longer computed on a default `lint <file>`** (it ships OFF and was
  computed and then dropped). It still runs when enabled or when a `dl:ok` / `drag-lint:ignore`
  marker names it, and it is never cached: it parses the source files, so no index stat can tell
  when its answer moved.
- New guard `run_lint_rule_cache.ps1` (parity live / filling / cached, hit, invalidation by
  reindex, one-file index and library change, corrupt file, opt-out, marker, `--rule`).

## v1.30.0-alpha -- 2026-10-14

### Added

- **`drag-lint ask <question> --target <T> [--project <P.dproj> | --in <U.pas> | --db <idx>]` -- one
  report question, answered by the engine.** The engine's twin of `charts\src\Ask-Report.ps1`, with
  its whole argument set (`--to`, `--server-db`, `--sql-db`, `--counterpart-db`, `--depth`, `--cap`,
  `--surface-cap`, `--control`, `--mode`, `--max-rows`, `--out-root`, `--pairs-file`, `--allow-stale`,
  `--plain`, `--open`, `--resolve-only`), its index resolution (`resolve-dbs --project` / `--in`,
  `report-pairs.json`), its freshness refusal and its exit codes (0 answered, 1 refused, 2 setup,
  3 stale index with the incremental reindex command on stderr). The default output is the
  DocInsight remarks block (DRagLint.Charts.DocInsight), `--plain` the plain answer; both proved
  identical to Ask-Report's for touches-tables, deps, shown-where and the unported who-reads. Ported
  questions answer in-process on the live index (TDelphiProducer); the rest run Ask-Report.ps1
  -Plain. New unit `DRagLint.Charts.AskVerb`; tests ChartsTests.AskVerb.

### Changed

- **`compare` reruns a ported question in-process.** `ProducerForCompare` now returns the Delphi
  producer with live indexes allowed and the PowerShell producer as its fallback (owner ruling
  2026-10-14: live indexes are protected by the staleness refusal; the frozen-clone guard stays on
  only in the parity harness and the tests).
- **The IDE's drag-lint > Reports menu runs `drag-lint ask ... --plain --open`** instead of
  `pwsh -File Ask-Report.ps1`. The plugin no longer looks for pwsh or Ask-Report.ps1 (removed:
  `BuildAskReportCmdLine`, `AskReportCandidates`, `AskReportNotFoundText`; added `BuildAskCmdLine`).
  The remarks paste, the stale-index reindex offer and `--open` are unchanged.
- **`Ask-Report.ps1` without `-Plain` delegates to `drag-lint ask`.** `charts\src\Report.DocInsight.ps1`,
  the PowerShell port of the DocInsight formatter, is deleted: DRagLint.Charts.DocInsight is the one
  formatter. The installer no longer ships the emitters ported to Delphi (Emit-TouchesTables,
  Emit-ShownWhere, Emit-Deps); they stay in the repository as the parity reference.
- The PowerShell producer passes `-ServerDbPath`, `-SqlDbPath`, `-CounterpartDb`, `-OutRoot` and
  `-PairsFile` when set, and looks for Ask-Report.ps1 in the v2 installed layout (`{app}\charts`) too.

## v1.29.2-alpha -- 2026-10-14

### Changed

- **Class metrics in `lint <file> --db` measure only that file's classes, and neither verb
  computes a metric its own filter would drop.** `TClassMetrics` used to compute RFC, CBO,
  LCOM4 and middle-man for every class in the index, and the fan-in pass for `fan-in` and
  `instability`, which both ship OFF and were filtered out afterwards. Class inventory,
  parents, NOC, DIT and fan-in are still whole-store, so a class's answer is unchanged.
  `lint-all` on ORM3 (Micronite2027) is byte-identical to 1.29.1 (9,427,865 bytes), and
  per-file class-metric findings match `lint-all` (26/26 and 17/17 on the two heaviest
  units). Measured on BASICS.PAS, back to back: 1.29.1 24.6 / 23.5 s -> 13.4 / 15.0 s
  (class metrics ~14 s -> 0.7 s). Turning `fan-in` / `instability` on (`--enable`, config,
  or `--rule`) still computes them, and so does a `dl:ok <metric>` or `drag-lint:ignore`
  marker in the linted files: markers are applied BEFORE the config filter, so a marker
  on an OFF metric must still find its finding, or it would be reported unused.
  New guard `run_lint_file_class_metrics_parity.ps1` (parity, scope, skip and marker checks).


## v1.29.1-alpha -- 2026-10-14

### Changed

- **`lint <file> --db` no longer runs the per-file project rules over every file in the
  index.** unused-unit-in-uses, god-class, unused-public-symbol and unused-private-member
  used to visit all files and keep one file's findings; they now visit that file only.
  Findings are unchanged: `run_lint_file_scoped_loop_parity.ps1` compares full tuples
  against `lint-all` for every fixture file, and on ORM3 (Micronite2027, 625 files)
  BASICS.PAS, ControlPlan2.pas and SPCTplEdit.pas match `lint-all` exactly (1, 58 and 53
  loop findings, 0 diff). Measured on BASICS.PAS: 40.0 s -> 28.7 s. The whole-store rules
  (circular-uses, repeated-type-switch, enum-helper-separate-units, duplicate-global-decl)
  and the class metrics still run in full; narrowing those is the next step.
  `DRAGLINT_PROFILE` now prints how many files the per-file loop visited.

## v1.29.0-alpha -- 2026-10-13

### Added

- **A naming fix on a unit several projects compile renames it in every one of them, or in
  none.** `const-casing`, `method-pascalcase`, `local-var-casing`, `field-name-prefix`,
  `param-name-prefix`, `type-name-prefix` and `local-field-prefix` used to rename against the
  ONE `--db` they were given, so a shared unit (ORM3 `COMMON\BASICS.PAS` is in four project
  indexes) could be renamed in one project and left on the old name in another -- a broken
  build with exit 0. Now the owners are found by the unit's FULL PATH in every DB the manifest
  lists; a stale owner is reindexed with `index --project` -- by `--apply` only: the preview
  writes no index, reports the owner `index=stale (<n> changed file(s))` and plans on it as it
  is; a configured DB whose FILE does not exist is "no index" (`rename-unindexed: <section>
  (<db>)`), never blocking, while one that exists but cannot be opened refuses (fail-closed);
  one file stored in two cases by two owners is ONE file (merged edits carry one spelling, the
  applier groups paths case-insensitively, the `.bak` is the original); the new name must be free in all
  owners; their edits are merged. A single-finding fix is all-or-nothing
  (`autofix: rename refused -- <reason>`); a batch drops only the unsafe renames. Just before
  writing, a rename whose text moved on disk is dropped whole (`rename-dropped-at-write:`) --
  and in a single-finding fix every other rename of the run with it. A
  manifest that did not load completely refuses every naming fix and names the file. Plan
  lines for 2+ owners: `rename-owners:`, `rename-project:`, `rename-target:`,
  `rename-unknown:`; `--json` gains `projects` and `dropped_reason`.
- **`lint --fix --fix-naming`**: explicit consent to the opt-in naming fixes in a batch run
  (prints `rename-local: <N>` on stderr). The IDE's Fix all in unit counts naming findings,
  sends it on the preview and the apply, and always confirms renames first.
- **IDE: Fix it / Fix all in unit preview a naming fix and confirm it** -- every owning
  project with its index state and reference count, capped lists, default No, a warning when
  stale indexes will be reindexed before writing ("this can take several minutes"), and the
  note that only projects with a drag-lint index were checked, naming configured projects with
  no index built. Wiki: Multi-Project-Rename.

### Merged from main (since v1.28.3)

- **Installer R2 (CHARTS part only; installed layout v2 NOT shipped -- `manifest migrate` is a proposal, see `docs/superpowers/specs/2026-10-13-installer-layout-v2-proposal.md`).** The IDE plugin's logs always go to
  `%LOCALAPPDATA%\drag-lint\logs` (folder resolved once at load; no log root means no log write,
  never the drive root); Ask-Report also looks in `{app}\charts`; chart resolvers and
  `report-pairs.json` follow the v2 layout. The installer ships the YADF Demo `Sample.pas` only
  for YADF older than 1.0.19.0 and age-checks the Win64 plugin BPL.
- **Charts, Delphi port.** The Emit-Common shared functions (dot walk, clone guard, SQL catalogue,
  column state, datasource chain, exception paths, consumer keys) and the touches-tables,
  shown-where and deps question emitters run in Delphi (`TDelphiProducer`, question-level parity
  0 differences); other questions still go through PowerShell. Producer failure policy:
  Ask-Report refusals keep their exit codes, any other exception falls back to PowerShell.
  `compare` still uses the PowerShell producer.

### Fixed

- **A naming fix the stale index cannot place no longer says `no fixable findings`.** It
  reports `autofix: 0 fixable finding(s), N skipped (stale index) -- reindex: drag-lint index
  --project "<proj>" --db "<db>"` (never a folder reindex hint).
- **`still stale after reindex` names the remedy** for a DB a folder index once widened:
  `drag-lint index --project <proj> --db <db> --rebuild`.

## v1.28.3-alpha -- 2026-10-11

### Fixed

- **convert-apply / convert-validate / convert-reemit: a `#convert` From/To class is resolved in
  SCOPE, never "first class of that name wins".** After 1.28.2 the `#link` / `#default` /
  `#ignore` path validation (and the `.dfm` re-emit) still resolved a bare `#convert` type
  through `TConvertTreeCache.Lookup` -> `ResolveClassQName`: the first `skClass` of that name
  across the `--db` stores. With `FMX.StdCtrls.TLabel` indexed first, a VCL unit's
  `#link Wrap <- WordWrap` was "FromPath not found" and an FMX-only path was accepted; a bare To
  type landed on a NESTED class of the same name (`LibNest.TNestHost.TSolo`). Lookup now resolves
  a bare name through the same `ResolveClassInScope` as `pas_uses[]` (new
  `TConvertTreeCache.SetScope` / `ScopedClass`): the converted unit's own class, its last uses
  entry declaring it, a lone unit-level declarer; nested classes never count. A bare type the
  scope cannot settle REFUSES the unit naming the candidates (`... is ambiguous in this unit's
  scope -- declared by ... -- qualify the #convert line ...`). A batch validates the book again
  for a unit whose #convert classes resolve differently. The re-emit takes the block's From class
  (the book's spelling), not the `.dfm` header's bare name. `convert-validate` / `convert-reemit`
  resolve a bare `--from` / `--to` by the book's own qualification, else a lone declarer, and
  refuse an ambiguous one (exit 1) -- a bare `--from` used to resolve to nothing, so
  `convert-validate` printed `OK` without checking a single path. `ResolveClassQName` is
  deleted. Guard: run_convert_link_class_scope.ps1.

### Added

- **convert-apply: an ambiguous bare `#convert` class is INFERRED, or refused with a ready-made
  fix** (owner ruling 2026-10-11). After the unit's scope and the book's own units, a bare class
  several units declare is inferred when exactly one candidate survives: (a) the project's
  framework (`.dproj` `FrameworkType`, else `DCC_Namespace`) drops `Vcl.*` / `FMX.*` candidates
  of the other framework; (a2) the form file's kind -- a `.dfm` form is VCL, a `.fmx` form FMX -- excludes a candidate of the other framework; (b) a candidate that does not declare a property the unit's `.dfm`
  streams on objects of that class -- and another candidate does -- is dropped. An inference
  converts with a warning (`items[]` kind `convert-class-inferred`) naming the evidence and the
  line to paste. Otherwise the refusal now names the line and its text, the bare name, every
  candidate and why it was not chosen, and what to do, and prints the qualified lines ready to
  paste. apply/1 `qualify_fixes[]` (always present) carries both outcomes for a one-click editor
  fix: `{rule_line, current, name, side, outcome, chosen, inference, suggestions[{replacement,
  candidate, why, alternative}], alternative}`. Capability `convert_qualify_fix`. Supersedes
  ruling R8a for a `#convert` To type: an unsettled tie is refused, no longer converted against
  the first declarer with the tie only reported (run_convert_apply_uses_reconcile.ps1 A3 / A8-2 /
  F-minor and run_convert_apply_pas_uses.ps1 C7 / C8 updated to the ruling).
- **document / doc-drift: a `TObject` receiver no longer drops an unverified "Called from" edge.**
  The C14 foreign-receiver gate (`ForeignReceiverType`) treated a receiver type this index does
  not declare as a library type, so `AHost.Ping` with `AHost: TObject` was skipped as "a TObject,
  not TZeiss or a descendant" and the reachable unverified bucket came out empty
  (run_calledfrom_uses_scope.ps1, `INCLUDES nearunit.Poke`). `TObject` is the implicit ancestor
  of every class, so it is kept as untypable; TListView-style receivers are still dropped.
  RED 1 failing check, GREEN 7/7; run_doc_callers_foreign_receiver.ps1 stays green (19/19).
- **tests: run_proptree_output_speed.ps1 `e` arms follow 1.26.2 and C9 (test-only).** The convert
  arms expected the "(loaded defaults ...)" banner, which a convert-* verb has deliberately not
  printed since 1.26.2; the fixture's defaults file now carries `"docs"` and the convert arms expect
  the one "note: ignoring ..." line instead -- still a stderr line that must precede the document.
  The dry-run arm passes `--no-reconcile-uses`, since C9 keeps an unindexed `OldUnit`.
  RED 4 failing checks, GREEN 34/34.
- **tests: run_ownroots_default_note.ps1 A2 matches the 1.26.4 wording (test-only).** 47ac0b86
  corrected the lint-all note to "usually untracked, so a fresh clone or a git worktree lacks it"
  (the repo never gitignored drag-lint-project.json); A2 still looked for "gitignored".
  RED 1 failing check, GREEN 10/10.

## v1.28.2-alpha -- unreleased

### Fixed

- **convert-apply `pas_uses[]`: the From class is resolved through the UNIT'S SCOPE, never by bare
  name.** Converter report 2026-10-11: a VCL `Label1: TLabel` listed `WordWrap` as declared in
  `FMX.StdCtrls.TLabel` and `Layout` with an EMPTY kind -- `CollectPasUses` looked the bare
  `TLabel` up across the `--db` stores and the first one won. Now (`ResolveClassInScope`): the
  unit itself, then the LAST uses entry declaring the name (an interface field sees the interface
  uses only), then the book's qualified `#convert` From, then a lone declarer; an ancestor the
  class's own store cannot resolve goes through the declaring unit's scope the same way, and the
  To-type `same-name` check too. New per-row `resolution` (`resolved` / `ambiguous` /
  `class-not-found` / `member-not-found` / `kind-unknown`) and `candidates[]`: several declarers
  left over are reported, never picked, and an empty kind is never presented as a fact. `kind`
  adds `enum-value` (a global-dangling `bkOK` had kind `''`). Capability `pas_uses_resolution`.
  Guard: run_convert_apply_pas_uses.ps1 C0-C10, K2.
- **lint `unused-unit-in-uses`: an ENUM VALUE is a use of the unit declaring its enum.** A unit
  using `Vcl.Controls` only through `alTop` / `bvNone` was called a dead import (removing it
  fails E2003). The extractor already records those refs; the rule's export set held the unit's
  interface-level names only, and an enum value sits one level below, under its enum. Read-time
  fix in `ExportNamesFor`; no extractor or resolver change. Guard: run_unused_unit_enum_values.ps1.
## v1.28.1-alpha -- unreleased

### Fixed

- **convert-apply (C9 A8-1): a To-type tie the book settles with `#use` goes to the INTERFACE uses.**
  `#convert TOld -> TTie` with TTie declared in two units and `#use LibTieA` in the book still
  warned "add #use" and added LibTieA to the IMPLEMENTATION uses, while the retyped field is
  declared in the interface -- the converted unit failed with E2003. The `#use` (or a
  `#useswap` New, a `#convert` block unit, or a uses entry the unit already has) now picks that
  candidate as the To type's unit: no ambiguity warning, the unit is added to the interface
  uses (with the `#use` row), or MOVED there when the unit used it only in its implementation.
  Guard: run_convert_apply_uses_reconcile.ps1 A8-1, X TieUForm, C1 (dcc64).
- **convert-apply (C9 A8-2): `uses_unresolved[].line` of a To-type tie is the retyped field's line**,
  not 0 (the item's `line` too). A8-2.
- **convert-apply (C9 A8-3): `implementation{comment}` is recognised as the implementation keyword.**
  The reconciler matched the keyword by line text, missed a comment glued to it and then counted
  every reference as an interface reference (needed_by sections). It now uses the uses planner's
  own lexer (`ImplementationKeywordLine`). A8-3.
- **convert-apply (C9 A8-4 / A8-5): reachability recorded.** The MOVE of a To type's unit from the
  implementation to the interface uses is reachable since A8-1 and pinned (A8-4, TieMForm: `moved`
  row, dcc64). The reconciler's own reconcile-add path (`PlanNewNames`, its ToInterface placement
  and the PlanMoves reconcile branch) has NO convert-apply route since the 1.27.0 cast-link
  refusal: no `.pas` surface writes a new bare name (retypes write the handled To type, access
  rewrites write a member after a `.`, a value cast writes a literal, a cast link writes no site).
  Documented in the code; no feature invented for it.
- **convert-apply (C9 A7, review minors).**
  A7-6: the `--only` demotion of a `kept` row to `skipped` decides on EVERY keeping component
  (new `TUsesKeep.Keepers`), not the five-entry `needed_by` display list -- a sixth keeper no
  `--only` explains keeps the row `kept`.
  A7-7: a class-level const / var / nested type is no longer counted as a unit-level declarer
  (`DeclaringUnits` requires the unit, or a unit-level enum, as the parent) -- no false To-type
  ambiguity from a nested class of the same name.
  A7-8: a type-helper member another still-used unit's helper provides is not reported dangling.
  A7-9: section-aware reachability -- a name referenced above `implementation` is satisfied only by
  a unit in the post-plan INTERFACE uses; one only the implementation uses no longer hides a
  dangling interface reference.
  A7-10: `unit-rule-unverified` says how to fix it: "pass the platform library --db (resolve-dbs
  --platform Win32|Win64)".
  A7-12: `docs\wiki\convert-apply.md` covers the uses rules, C9 reconciliation and the exit codes.
  Guards: run_convert_apply_uses_reconcile.ps1 A7-6..A7-10, X SoloForm, C1.
- **convert-apply (C9 review fix wave).**
  F1: a To-type tie settled ONLY by a `#convert` block's trailing unit (`#convert TOld -> TTie,
  LibTieA`, no unit rules) was picked but never written -- the field was retyped, no unit added,
  no warning (E2003). The uses planner now writes every picked tie unit.
  F2: a uses entry the same book removes (`#unuse` / `#useswap` Old, after ADD wins) no longer
  settles a tie -- picking it fed ADD wins and cancelled the book's own `#unuse`. A To type a
  `#use` settled also keeps only that unit: the other declarer no longer keeps a watched unit.
  F3: with ONE unit-level declarer of the To type (a nested type of the same name elsewhere),
  that unit is used, not `TFindUnitRefactoring.Build`'s pick, which scored class members and
  broke the tie by hash order.
  A `#useswap Old -> New` settles a tie only when the unit uses Old (the swap's own condition).
  An escaped identifier `&implementation` is not taken for the implementation keyword (the uses
  lexer marks `&ident` tokens; `IsWord` rejects them).
  Guards: run_convert_apply_uses_reconcile.ps1 F1, F2 x2, F3, F-minor x2, X F1/F2/F3, C1.

### Changed (JSON consumers)

- **apply/1 `uses[]` reports EVERY unit the `#convert` surface writes into the uses clause** (a To
  type's unit, a `#convert ... -> T, Unit` header's trailing unit): one `add` row per unit actually
  added -- `rule` `#convert`, `source` rule, the section it is written to -- and `uses_added`
  counts it; a unit already present gives no row (converter report, real 1.27.0 capture
  `apply-cast-site-1270.json`: cxButtons written, `uses_added` 0). With reconciliation on, the uses
  planner now writes these adds. When a book rule (an editor-derived `#use <To unit>`) asks for
  the same unit, that rule owns the row instead. `--no-reconcile-uses` keeps 1.26.6 exactly (no
  row). Text mode prints the row (`add X (interface, line N) -- #convert`). Guards:
  run_convert_apply_uses_reconcile.ps1 F4 (+ control), run_convert_apply_unit_rules.ps1 R2
  (expected text updated: `Uses: 0 removed, 1 added, ...`).

No extractor or resolver change: indexes do not re-parse or re-resolve.

## v1.28.0-alpha -- unreleased

### Changed

- **convert-apply: an unusable castlib exits 6** (owner 2026-10-11). A castlib the engine cannot load or execute (e.g. an unknown `value` keyword) used to exit 2, which on convert-apply also means a write failure or rollback. Exit 6 is a configuration error of its own; a batch still exits with the worst unit's code (6 > 2 > 1 > 0). Guard: run_convert_apply_strip_db.ps1 L1.

No extractor or resolver change: indexes do not re-parse or re-resolve.

### Added

- **`compare` verb (charts step 1)** -- `drag-lint compare` answers "is this report still
  true?": it reruns a report's `COMMAND` line through `charts\src\Ask-Report.ps1 -Plain`
  against the current index and diffs the normalised text (a forms CSV by row, a chart by
  nodes and edges). Four old sides: a saved file or bundle folder (`--old`), the
  `/// <remarks>` block at a caret (`--in U.pas --line L`, with `--update-doc` to rewrite
  only that block), the newest auto snapshot (`--auto`), or the same question answered from
  an old index copy (`--old-db`, asked with `-AllowStale`); `--old` with `--new` compares
  two saved outputs; `--show` renders any report as the page; `--save` keeps a snapshot
  under `drag-lint-reports\` (`auto\` for `--auto`). Exit 0 same, 1 differences, 2 usage or
  setup, 3 stale index (the new run never accepts a stale index). `--format text|json|html`
  (`compare/1` JSON; a light/dark self-contained page, `--open`). The answer header gains a
  `COMMAND` line and a time and engine on the sentence; a legacy header without them still
  parses and compare warns that the command is unknown. New units: `src\charts\DRagLint.Charts.*`.
  Pinned by run_compare_verb.ps1 and run_compare_real.ps1.

## v1.27.1-alpha -- unreleased

No extractor or resolver change: indexes do not re-parse or re-resolve.

### Fixed

- **`function-result-not-set` / `out-param-not-set` no longer count a path that never
  returns** (converter-filed false positive). A leading guard `if A > 99 then raise ...;`
  followed by full assignment reported "Function Result is not assigned on every path".
  The CFG marks a block ending in `raise` (including a bare re-raise), the RTL `Halt` /
  `Halt(n)` or the RTL `Abort` as NoReturn, and the two rules take their meet at Exit over
  the returning predecessors only. `Halt` and `Abort` previously fell through; they now end
  the path like `raise`. Plain `Exit;` still returns and still fires; `Exit(value)` assigns.
  A BARE `Abort` / `Halt` is the RTL one only when the unit cannot have redeclared it: not
  a member of the method's class or of an in-unit ancestor, not a unit-level or local
  routine, no ancestor outside the unit, not inside a `with` -- otherwise it is an
  ordinary call that falls through (a `TJob.Abort` method no longer cuts `L.Free` out of
  the CFG and fakes an `object-leak` / `write-only-local`). `System.SysUtils.Abort`,
  `SysUtils.Abort` and `System.Halt` are always the RTL. A `raise` / `Abort` inside a
  try..except whose handler is EMPTY is swallowed and returns, so it is not NoReturn (the
  missed `try if A > 0 then raise ...; Result := 1; except end;` fires again). A path
  ending in `Halt` is left out of `object-leak`'s meet at Exit: the process ends there.
  Pinned by run_function_result_noreturn_paths.ps1 (8 + 6 must-not-fire, 4 + 7 positive
  controls).
- **`doc-drift` no longer reads a comment inside a parameter list as a parameter**
  (converter-filed false positive). The indexed signature of a declaration split over
  several lines is the lines joined with a space, comments included, so a trailing `//`
  comment ran into the next line and its text became a "signature param ... has no
  <param> tag" (plus "documented param ... not in signature" for the real one). The
  checker and the `document` writer now parse the signature through one helper,
  `SignatureWithoutComments` (DRagLint.Refactor.DocStub): `{ }` / `(* *)` comments are
  stripped in place; for a `//` comment it reads the heading's source lines, where the
  line break is, and cuts each comment's text out of the INDEXED signature -- the
  parameter text always comes from the index, which has already applied the
  preprocessor, so a parameter inside a false `{$IFDEF}` does not come back. The source
  line must name the routine followed by its `(` (so a comment between `(` and the first
  `:` is handled too), and every comment must be found verbatim in the indexed text;
  otherwise the indexed text is kept. Read-time only: the stored signature is unchanged.
  Pinned by run_doc_drift_split_signature_comments.ps1.
- **"Called from:" no longer claims a call on a receiver of an unrelated, known type**
  (converter-filed wrong edge). `FUnitList.ClearSelection` (FUnitList: TListView) is
  correctly left unresolved by the resolver, but the doc-facts builder's unverified
  by-name bucket attributed it to the project's `TWorkingSet.ClearSelection`, and
  `doc-drift --fix` / `document --apply` wrote it into that unit's managed block. The
  builder now looks up the receiver's declaration (local, param, field -- inherited
  included -- or unit var) and drops the edge when its declared type is neither the
  method's class nor a descendant: a project class shown unrelated, or a type this index
  does not declare at all (a library type cannot descend from a project class). Interfaces,
  generic parameters, aliases and undeclared or dotted receivers are kept as before, and
  so is a receiver typed as a descendant of the method's class or as an ancestor the
  class names (an override may dispatch there). The refused edges of a whole run are
  reported in ONE stderr line at exit (`drag-lint: note: skipped N unverified caller
  edge(s) whose receiver has an unrelated type: <first three>; (+M more)`), from
  `document`, `doc-drift --fix` and the doc lint rules alike; `TDocFacts.SkippedCallers`
  carries them. Read-time only: no resolver change, no re-resolve. Pinned by
  run_doc_callers_foreign_receiver.ps1, whose keep-path arms use calls the resolver
  left unbound.

## v1.27.0-alpha -- unreleased

No extractor or resolver change: indexes do not re-parse. (C9, CONV-4: uses
reconciliation inside convert-apply. Spec
`docs\superpowers\specs\2026-10-07-c9-uses-reconciliation-design.md` as superseded
by its OWNER RULINGS 2026-10-06.)

### Changed

- **`convert-apply` RECONCILES the unit's uses clauses (default on).** The converted
  `.pas` and `.dfm` are re-indexed IN MEMORY with the indexer's own extractor (no DB is
  written, so the dry run shows exactly what `--apply` writes), and:
  * `#unuse` / `#useswap Old` are a WATCH LIST. A watched unit is KEPT while a component
    the converted `.dfm` still streams has a class declared in it -- an unconverted
    instance, a second component type of that unit, an inherited instance the ancestor
    has not converted. apply/1 `uses[]` row action `kept`, `needed_by` naming the
    components, and a `line N: warning: <rule> kept <unit> -- still needed by .dfm
    component(s) ...` (items[] `unit-rule-kept`). **R26's refusal is subsumed:** the rest
    of the unit now converts. The `--only` `skipped` row (C13 N4) is unchanged.
  * A need from `.pas` code ONLY (an exception class, a local `TTable`, a type-helper
    member) no longer keeps anything (owner ruling 1): the unit is REMOVED, the remove
    row's `needed_by` names the dangling references and `unit-rule-dangling` warns --
    the compile errors are the intended signal.
  * A watched unit no `--db` indexes is KEPT (`unit-rule-unverified`).
  * Presence is scope-alias aware: `#unuse DBTables` removes `Bde.DBTables`, `#use DB`
    is satisfied by `Data.DB` (no second, E2004 entry).
  * A name the conversion INTRODUCES into the `.pas` gets its declaring unit added
    (since the cast-link fix below no 1.27.0 surface introduces one; the path is kept) (interface uses when referenced above `implementation`;
    `source` `reconcile`). A name, or a #convert To type, that two units declare is
    REPORTED in `uses_unresolved[]` with every candidate (`uses-unit-ambiguous`) and
    never picked; a `#use` of one candidate resolves it on the next run.
  * The C13 interface move is now a `uses[]` row, action `moved`.
  * `uses[]` rows gain `source` (rule | reconcile | convert) and `needed_by[]`; new
    top-level `uses_kept`, `uses_moved`, `uses_unresolved[]`, `uses_reconcile`
    (on | off | degraded), `uses_reindex`. `info --json` capability `uses_reconcile`.
  * `--no-reconcile-uses` restores 1.26.6 exactly (it is also every test's negative
    control).
- **`convert-apply --apply` re-indexes the unit's OWN project DB afterwards** -- the one
  `--db` that indexes the unit, a project index holding one `.dproj`/`.dpr` -- with
  `index --project <it> --db <it>` in a child process (apply/1 `uses_reindex`
  {status, db, project, ms, reason}). Any other shape is `skipped` with a reason; no
  other DB is ever written. `--no-reindex` skips it. A child still running after 10
  minutes is terminated and reported `failed` (reason `index did not finish within
  600 s -- the child was terminated; run: ...`), so a hung re-index cannot hang
  convert-apply or the rest of a batch.
- **The reconciliation never raises.** Any failure inside it -- the uses clauses
  unreadable, a parser or index error -- degrades the unit (`uses_reconcile`
  `degraded`, every watched unit kept with the reason in its warning); it no longer
  ends convert-apply with `FATAL`. Tree-sitter's UTF-8 byte columns are converted to
  character columns, so non-ASCII text before a reference on its line (CP1252 in a
  string) no longer raised `ERangeError`.

### Added

- **`convert-apply` reports what the `.pas` still uses that the map does not cover**
  (owner request: "list methods and properties and public and globals not mentioned and
  not converted ... so we could see what else is there to work on"). New apply/1 array
  `pas_uses[]`, dry run and `--apply`, always present (`[]` when none), one row per
  (instance, member) the unit's code reaches through a CONVERTED instance -- the
  access-site rewrite's own bound sites (`FindMemberAccessSites` + `BoundAccessSites`)
  -- then one per global the unit uses from a unit the reconciliation REMOVES:
  `{instance, from_type, to_type, member, kind, visibility, declaring_unit,
  declared_in, status, lines[], count}`. `kind` method | property | field | event |
  const | var | type | routine ('' when no `--db` holds the member); `declared_in` is
  the class that declares it -- an ancestor of the From type included, followed into
  another `--db` (TComponent in the library index); `status` `mapped` (a `#link`
  covers it and convert-apply handles its sites), `cast-refused` (a cast `#link`
  covers it, its sites refused), `not-rewritten` (a `#link` covers it but
  convert-apply makes NO `.pas` edit for that link shape -- a dotted To or From path
  such as `#link Properties.X <- X`, so the site still names the From member and
  may not compile; precedence cast-refused > not-rewritten > mapped),
  `same-name` (no link; the To type or an ancestor has the name), `unmapped` (the
  work list) or `global-dangling` (the reconciliation's own dangling verdict --
  the remove row's `needed_by`, uncapped and with every line; absent with
  `--no-reconcile-uses` or when degraded). Text: `pas uses: N unmapped, M
  global-dangling, K same-name, J mapped, C cast-refused, R not-rewritten` and one
  line per unmapped and per not-rewritten member. `info --json` capability
  `pas_uses`. Cost: the access-site binding buckets the unit's references by line
  once, and each (type, member) and each instance's `#convert` block is resolved
  once -- on INSPFLDR (DMTEST, 235 sites, 106 rows) pas_uses costs ~0.8 s, down
  from ~3.3 s. Known gaps: a member reached with no
  receiver (`with pic1 do Caption := ...`) and a site the index cannot vouch for
  (`access-site-unverified`) are not listed; an inherited RTL/VCL member is
  classified only when its library `--db` is passed (else kind '' and `unmapped`).

- **The `StripDB` VALUE cast** (C15, owner ruling 2026-10-10). `#link TableName <-
  TableName : StripDB` removes ONE trailing `.db`, any case, from the linked string
  (`'MET1.db'` -> `'MET1'`, `'X.DB'` -> `'X'`; `'A.dbf'`, `'A.db.bak'`, `'MET1'` and `''`
  unchanged). One fixed, named transform -- no regex, no parameters. Declared in the
  shipped `casts.castlib` as `cast StripDB` with the new castlib key `value strip-db`
  (a built-in transform; an unknown `value` keyword is a load error and convert-apply
  fails the unit, exit 2), so the editor lists it like any cast. `.dfm`: the value is
  rewritten on each converted instance when that changes it. `.pas`: only
  `<inst>.<Prop> := '<one literal>';` has its literal rewritten (quote escaping
  kept) -- STRICTLY: the literal must be followed on the SAME line by nothing but
  blanks / closed comments and `;` (blanks, tabs and comments before `:=` are
  fine). A literal ending its line (a continuation may follow, even behind a comment
  line), one followed by `#nn` or `+`, and a statement ended by `else` / `end`
  without `;` are checks. Any other right-hand side and every read get no edit and
  a warning (`value cast StripDB: non-literal assignment, check by hand` / `read of
  <Prop>`). Every OTHER reference to the member -- a `with t1 do TableName := ...`,
  a site the index cannot vouch for, another object's same-named member -- is a
  `value-cast-check` naming its line (`the receiver is not resolved to a converted
  instance ...`), never an edit and never silence. Items `value-cast-applied` (field access_sites,
  `old_value` -> `value`, file, line -- the `.dfm` line is the property's own) and
  `value-cast-check` (warnings); text `value casts: N value(s) changed (.dfm D, .pas P),
  W site(s) to check by hand`; `pas_uses[]` counts a member a StripDB link covers as
  `mapped` (`not-rewritten` when its path is dotted). A renaming value-cast link renames the member as a plain link would and
  reports its literals for checking. `info --json` capability `value_cast_strip_db`.
  The class-cast refusal below applies to CLASS casts only.

### Fixed

- **A `#link` carrying a cast no longer writes a `.pas` access site** (shipped defect,
  came in with 52d9a1b9). A CLASS cast (a castlib block whose `pas` line is a statement template) whose `.castlib` entry has a `pas` template was
  "realized" by splicing the template -- a STATEMENT such as `{dst}.Assign({src});` --
  over the member token alone, so `pic1.Picture.Data := 'seed'` became
  `pic1.pic1.Glyph.Assign(CastPic(pic1.Picture));.Data := 'seed'`, which does not
  parse (a real book hits it: `TabcToggleBtn-to-TcxButton.rules:52  #link
  OptionsImage.Glyph <- Picture : AssignGraphic`). Owner decision, interim until a
  member-replacement feature is designed: **every** `.pas` access site of a
  cast-carrying link is REFUSED -- no `.pas` edit, one warning per site:
  `line N: #link To <- From : Cast -- access site <file>:<line> <inst>.<From> not
  rewritten: the cast's pas template is a statement and has no correct splice inside
  an expression; convert this access site by hand` (items[] kind `cast-not-applied`
  with `instance`, `file`, `line`, `path` and `value` = the cast). The `.dfm` half of
  the cast is unchanged. The kind `cast-applied` is retired (never emitted). A cast
  that is unknown, or found with no `pas` template, keeps its one per-rule
  `cast-not-applied` (the no-template one no longer advises adding a `pas` line).
  `info --json` capability `cast_site_refusal`.
  * Consequence for the uses reconciliation: a cast template's routine or enum value
    never reaches the converted `.pas` any more, so nothing a `#convert` book can
    write today introduces a bare name, and the reconcile ADD / `uses_unresolved`
    path for introduced names (`PlanNewNames`) has no convert-apply route left. It
    is KEPT for the member-replacement feature; its arms now assert the absence of
    those rows, and the To-type ambiguity report (A3) remains its only live
    positive control. Known gap.

## v1.26.7-alpha -- unreleased

No extractor or resolver change on top of 1.26.6: indexes do not re-parse.

### Added

- **Code-only uses of an UNCONVERTED ancestor's field are listed** (converter request). C8
  N2a listed a field the descendant's code uses with no `.dfm` block only when the declaring
  ancestor already had the block's To type. A field the ancestor still declares with the
  block's FROM type is now listed too: `inherited[]` action `skipped`, `ancestor_state`
  `unconverted`, `reason` exactly `ancestor not converted`, `line` its first `.pas`
  reference, `ancestor_unit` the declaring unit -- and the usual `line N: warning: inherited
  instance ...` line (file: the `.pas`). Bound references only, as before (an unbound one is
  `unverified`); nothing is rewritten; a field the `.dfm` re-opens is not listed twice. A
  unit whose only From-type use is such a field now reports `component_part`
  `skipped-no-instances` (exit 0) instead of `no convertible instances` (exit 1). `info
  --json` `capabilities.inherited_code_unconverted`. Pinned by
  run_convert_apply_inherited_retype.ps1 U1-U4.

## v1.26.6-alpha -- unreleased

No extractor or resolver change on top of 1.26.2: indexes do not re-parse. 

1.26.4 are reserved for E17 and P8.)

### Fixed

- **A re-emitted `.dfm` header lost its `[n]` child-position marker -- the form loaded its
  children in a DIFFERENT ORDER.** `inherited tblX: TStringField [5]` was written back as
  `inherited tblX: TStringField` on every header the re-emit wrote: retyped inherited blocks
  (C8 N2), their nested children, `inline`-frame children, and own instances re-emitted in a
  descendant. The marker is the ffChildPos filer flag (TReader.ReadComponent ->
  Parent.SetChildOrder); without it the 1.26.2 acceptance run measured PathToData 77 -> 0
  markers, dmDrawData 45 -> 0, and the real VCL loader brought `tblOperation.Fields` up as
  `Num Name SystemOP ...` instead of `Num Name pcsReady ...` -- code using `Fields[i]` breaks
  silently. The marker is now parsed with the header and written back verbatim. Guard:
  `run_convert_apply_child_pos.ps1`, with a new REAL chain loader
  (`tests\autotest\lib\DfmChainLoad.ps1` + `.dpr`, dcc32 because BDE is Win32-only:
  ancestor + descendant read into one root, Fields order printed) -- the converted chain loads
  in the original order, and the same file with its markers stripped does not (positive
  control).
- **The stale-resolver refusal was skipped -- silently -- on a moved or copied tree, and so
  was every access site.** A DB copied with a source tree stores the ORIGINAL paths. The
  unit's symbols are found tolerantly (a unique basename), so the `.dfm` converted, but three
  lookups asked for the file by exact path and got none: the refusal matched no `--db` and
  never fired (exit 0 on an r=1.11 DB), BuildApplyPlan's reference file id was 0 so every
  access and creator site was skipped (`access_sites` 0, no warning), and the C8 N2a code
  scan listed nothing. All three now resolve the unit's file the way its symbols are found
  (`UnitFileIdIn`), and when no `--db` holds the unit at all the refusal checks every
  non-library `--db` -- the guard is never skipped. Guard: `run_convert_apply_moved_tree.ps1`
  (moved tree + r=1.11 DB refused; the same tree on a current DB rewrites its access site).

### Known limitations

- **On a moved / copied tree the To unit is not added to uses.** The uses planner still looks the
  unit up by exact path, so it reports `could not resolve a unit declaring "<T>" to add to uses`
  (a warning, items[] kind `uses-unit-unresolved` -- not silent) and the unit needs the uses
  entry added by hand, or a reindex of the moved tree first.
- **A header with no class part loses its `[n]` marker.** `ChildPosOf` reads the marker only after
  the `:` class part, so a hand-written `object X [3]` / `inherited X [3]` is re-emitted without it.
  The Delphi form writer always emits a class, so streamed .dfm files are not affected.
- **run_lsp_proxy_lifecycle_guard.ps1 depends on run order** (pre-existing, not this change):
  it needs `LspStubServer.exe`, which run_lsp_proxy_relay_guard.ps1 builds, and fails with
  `FATAL: not found` when run first on a fresh tree -- identically on main c10479a9.
## v1.26.5-alpha -- unreleased

No extractor or resolver change: indexes do not re-parse. (E17: 1.26.3 was
reserved for it and 1.26.4 shipped first, so it ships as 1.26.5. 1.26.2 is the
glyph framing release on another branch.)

### Added

- **`#warn <FromPath> "<text>"` (E17, agreed with the converter).** A
  book-authored warning: once per converted instance whose SOURCE `.dfm` streams
  `<FromPath>` (never when it is absent), placeholders `<value>`, `<name>` and
  `{Prop}` (another source property, empty when absent). Block-scoped (file scope
  = every block), carries nothing, independent of `#link`. `warnings[]`
  `line N: warning: <inst>: <text>`; `items[]` kind `book-warning` with the new
  `value` key. `convert-validate`: a path or `{Prop}` naming no member, and a
  malformed line, are `line N` errors.
- **`#check-ref <ToPath> <Class>.<Prop>[, ...]` (owner rule F7, generic).** The
  converted `<ToPath>` value is checked: containing `\` or `:` -> `ref-path-like`;
  carried by no listed `Class.Prop` in ANY `.dfm` of the project index ->
  `ref-dangling`; an index with no `.dfm` property facts -> one `ref-not-checked`
  per run. For ConnectionName the book line is
  `#check-ref ConnectionName TDatabase.DatabaseName, TFDConnection.ConnectionName`
  (the book is the converter team's; not added here). DMTEST with that line: 1
  path-like (`inspFldr` `tblOsublottmp`, `'c:\micrnite\system'`) and 88 dangling
  (87 `'MicroniteSystem'` -- a BDE alias no `.dfm` defines -- and the path).
- `info --json` `capabilities.book_warn` and `capabilities.check_ref`.
  Guard: `run_convert_apply_book_warn.ps1`.

## v1.26.4-alpha -- unreleased

The charts R-items branch (feat/charts-r-items) plus job P8. No extractor or
resolver change: indexes do not re-parse. (1.26.3 is reserved for E17 on
another branch.)

**Deploy the exe and the IDE plugin TOGETHER.** forms-csv now writes algorithm
v7 and the plugin expects v7; a v6 exe beside a v7 plugin (or the reverse) makes
*Forms for testers (CSV)...* warn `STALE EXE?` (DragLint.Plugin.Editor).

### Changed

- **forms-csv algorithm v6 -> v7.** The columns are unchanged, but what several
  cells MEAN changed, so the footer moves: popup forms come from the project's
  `_D-RAG\drag-lint-project.json` (`popupForms`) instead of a name hard-coded in
  the engine; Modal is read from the created variable, a method of the form or
  the form's `.dfm` (`fsMDIChild` / `Visible = True`), and a `?` always carries
  its reason in Notes (Micronite: 14 `?` rows -> 0); Before you start covers
  every hop of a path, text-scan edges, and the guard messages a handler or
  opener stops with. `FORMS_CSV_ALGORITHM` and the plugin's
  `EXPECTED_FORMS_CSV_ALGO` are both 7; the forms-csv guards read the footer
  version from the source instead of pinning it.

### Added

- **Chart question `path`** -- every shortest call path from routine A to
  routine B (`-Target` A, `-To` B), call sites and grades. In the IDE:
  *drag-lint > Reports > Call path from this routine to another...*; the caret
  gives routine A and the menu asks for routine B.
- Charts R2 path resolver (engine and dot found by `-Engine`/`-Dot`, env,
  settings.json, installed layout), R3 `cycles` verdicts, R4
  `Set-DragLintMcpConfig` (registers `drag-lint serve` with Claude Code and VS
  Code), R5 round-trip chart drawn from its trace and size rules, R24 no silent
  smaller answers (paged population queries, disclosed caps).

### Fixed

- **The Reports menu no longer double-wraps its answer.** The plugin builds its
  own DocInsight block from Ask-Report.ps1's output; since Ask-Report answers
  as DocInsight by default, the menu now passes `-Plain`.
- A comment and a lint-all note in DRagLint.CLI said `drag-lint-project.json` is
  gitignored. It is not covered by a repository's own ignore rules; only a
  `_D-RAG` folder that `migrate-dbs` created carries a `.gitignore` of `*`.
  The note now says "usually untracked".

## v1.26.2-alpha -- unreleased

No extractor or resolver change on top of 1.26.1: indexes do not re-parse.

### Fixed

- **A graphic carried by `dfm keep-bytes-if-compatible` is re-framed for the target, not
  copied (HIGH).** 1.25.2 carried `Picture.Data` to `OptionsImage.Glyph.Data`
  byte-identical, keeping TPicture's own filer framing (`07 'TBitmap'`, TBitmap's Int32
  size, then `BM...`); TdxSmartGlyph does not override `TGraphic.ReadData` and reads the
  bare image file, so all 20 converted buttons of ORM3 VARINSP raised `EdxException:
  Unsupported image format.` when the glyph was read. `convert-apply` / `convert-reemit`
  now unwrap the source (a TPicture stream -- the class name decides the inner framing --,
  `[Int32 size][image]`, or a bare image), check the image format against `compat`, and
  re-frame it for the target: the castlib's new `dfmdata graphic|bitmap|metafile|picture`
  key, else the single `yields` class when it is a VCL graphic. Bytes that come out the
  same keep their value text verbatim. NOT carried, and reported per instance with the
  reason and the cast's `todo` (`mismatched <path>: ... -- bytes NOT carried`): an
  unknown graphic class in the TPicture wrapper, a size field that disagrees with its bytes,
  a format outside `compat`, or a target framing that is neither declared nor known (the
  message names `dfmdata`). The shipped `docs\examples\convrules\casts.castlib` declares
  `dfmdata graphic` on `AssignGraphic`; a private copy without it now refuses to carry
  instead of writing unreadable glyphs. VARINSP re-run on a copy: 20/20 glyphs decode with
  the original size (18 x 128x32 NumGlyphs 4, 2 x 64x16). New guard
  `tests\autotest\run_convert_apply_glyph_framing.ps1` decodes the converted glyphs with
  the real TdxSmartGlyph (`tests\autotest\lib\GlyphDecodeCheck.dpr`, which picks a form
  root by the ROOT's own ClientHeight/ClientWidth), with the 1.25.2 bytes as its positive
  control.
- **convert-* verbs no longer read a `.drag-lint.json` defaults file.** It is found by
  walking up from the CWD, so a pinned engine copy run from a project folder printed
  `(loaded defaults from C:\MyProjects\.drag-lint.json)` on every run, and a `"db"` key
  there would have become an EXPLICIT `--db` of `convert-apply`. A convert verb now takes
  its databases, rules and units from its command line only; when the file holds a key the
  defaults reader applies (`db`, `project`, `path`, `rule`, `watch`, `docs`), one
  stderr note names the file and the ignored keys, and a file contributing nothing is
  silent. A `"db"` or `"project"` key there with NO `--db` on the command line is an
  ERROR (exit 3) naming the file and the key, rather than a silent fall back to an index
  the verb would pick itself. The verb is judged from the parsed arguments after the
  command line is read, so an explicit `--db` is known when the decision is made.
- **`build\build_draglint_win64.bat` stages `casts.castlib` beside both exes**
  (`src\cli\Win64\Debug`, `third_party\dll-win64`), as `pack-lint-release.ps1` already does
  for the archive. The converter's editor reads it beside its exe and its pins copy
  `dll-win64`, so without it the `dfmdata graphic` line never reached them. The battery
  checks the staged copy against `docs\examples\convrules\casts.castlib`. Every other verb is unchanged. Guard: `run_convert_defaults_file_scope.ps1`.
- **The `defaults may diverge` re-emit note names each property once.** A book with
  several `#convert` blocks linking the same property listed it once per link (MEStats
  `tblMet1`: `Name` seven times, every event three times).
- **...and no longer lists `Name` or events at all.** `Name` streams in the object header
  and always reaches the target; an absent event is unassigned, nil on both sides. Events
  are recognised by the VCL type-naming convention (`...Event`), as the index records no
  procedural-type kind.
- **`glyph-vacuum` saves the true image of a TPngImage / TIcon / TGIFImage / TWICImage
  picture.** `ParseStreamedGraphic` assumed an Int32 size after any TPicture class name, so
  for the classes that write none the reported image offset was 4 bytes into the image and
  the saved file was truncated. It now shares `UnwrapGraphicData`'s per-class framing; a
  wrapper whose framing is unknown keeps its declared format and an offset of 0 (the whole
  payload is saved) instead of a guessed one.

## v1.26.1-alpha -- unreleased

No extractor or resolver change: indexes do not re-parse.

### Fixed

Four SILENT behaviour breaks in `convert-apply`, found by a real-data sweep of
DMTEST (5 units, `BDE-to-FireDAC.rules`) with 1.25.2. Every converted `.dfm`
loaded, exit 0, and the converted forms behaved differently.

- **`#ignore` (and every property rule) is scoped to its own `#convert` block.**
  The whole book ran in every block, so the TDatabase block's `#ignore ReadOnly`
  suppressed the TTable block's `#link UpdateOptions.ReadOnly <- ReadOnly` and
  the TAutoIncField block's `#link ReadOnly <- ReadOnly`. **Risk: 33 read-only
  tables and fields converted WRITABLE** (e.g. SystemLookup `tblToolAssg`). The
  same book-wide lookup let the FIRST `#link` of a path win in every block, so a
  field's `ReadOnly` would have been written to `UpdateOptions.ReadOnly`, and a
  `#default` of one block was written into every other block's instances.
  `#link` / `#ignore` / `#default` / `#remove` / `#apply` now apply to their own
  block plus the file-scope rules before the first `#convert`; `#convert`,
  `#mapping` and `#note` lines stay book-wide. On DMTEST the TTable block's own
  `#link Exclusive` and `#link UpdateOptions.ReadOnly` now also fire (67 each).
- **The `.pas` access-site rewrite is scoped the same way.** Every block's
  renaming `#link` rewrote every converted instance's sites: on DMTEST each of 79
  `DatabaseName` sites was planned 4 times (316 rewrites; the 1.25.1 dedup kept
  the output right), and **two blocks linking one path to different targets
  wrote both into the same line**, which does not compile. A site on instance X
  now takes only the `#link`s of X's block plus the file-scope ones: 79
  rewrites, byte-identical `.pas` output on DMTEST.
- **`convert-validate` says when it only parsed.** Without both `--from` and
  `--to` no path is checked, yet it printed a bare `OK`; a `NOTE:` line on stderr
  now says the book was parsed only (stdout unchanged).
- **A target's redeclared default wins over the shared ancestor's.** A resolved
  default is the source's declared default; TFDAutoIncField redeclares
  `AutoGenerateValue default arAutoInc`, `ProviderFlags default [pfInWhere]` and
  `ReadOnly default True` over Data.DB.TField's, which TAutoIncField only
  inherits, and the engine wrote TField's values. **Risk: 49 auto-increment
  fields lost auto-increment (`AutoGenerateValue = arNone`) and took
  `pfInUpdate`.** The most-derived declaration now wins: such a default is not
  written and a reemit note names it (`N resolved default(s) not written -- ...:
  <T> redeclares the default, and the most-derived declaration wins`). A default
  the source class redeclared itself, or one both sides share, is written as
  before.
- **Designer position (`Left` / `Top`) is carried.** On a non-visual component
  they are TComponent.DefineProperties pseudo-properties, not published, so no
  rule could name them. **Risk: 90 components lost their designer position**
  (cosmetic, but every one was reported unlinked). Carried unless a rule of the
  block names them, and only when the From class does NOT publish them: a
  control's published Left/Top stay with the rules (once via `#link`, else
  dropped and reported).
- **`ParamData` is carried.** TQuery / TStoredProc stream their parameters as the
  DefineProperties pseudo-property `ParamData = < item ... end>`, never as the
  published `Params`. **Risk: 15 queries lost every parameter's type, kind and
  value.** ParamData is carried under the same name (TFDQuery / TFDStoredProc
  read it the same way); each item member goes through the block's `#link
  Params.Items.<X>` (a renaming link renames it), else is kept when the target's
  Params item publishes the same member with the same type, else is NOT carried
  and reported per item (`ParamData item <n> (<Name>): <line> not carried --
  <why>`). Verified with a real VCL `ReadRootComponent` load of the five
  converted DMTEST `.dfm`s (0 errors; a bogus item member fails it).

Guard: `run_convert_apply_semantics.ps1` (one fixture per defect, own-block
`#ignore` positive control, a redeclared-default fixture with source-redeclared
and shared-declaration controls, two blocks renaming one path differently, the
written `.dfm` through `DfmLoadCheck`, the written `.pas` through dcc64) and
`run_convert_apply_semantics_controls.ps1`: a converted ParamData loaded into the
REAL FireDAC classes by the new `lib\FireDacLoad.ps1` (Params.Count and each
Name/DataType/ParamType/Value; a malformed item fails it), a `#mapping` scoped to
its block, file-scope rules in every block and on every `.pas` site, a visual
component's published Left/Top, and the redeclared default across three units and
through a generic ancestor.

### Known limitations

- Resolved defaults are still written even when equal to the target's own
  default (D3, deliberate): on DMTEST 987 of 1,260 are such no-ops. Owner
  question, not changed here.
- Paradox table names (`TableName = 'Machines.DB'`) carry verbatim if a book
  links `TableName`; whether FireDAC wants them stripped is a book question.

## v1.26.0-alpha -- unreleased

No extractor or resolver change on top of 1.25.0: indexes do not re-parse.

### Added

- **`convert-apply` retypes inherited instances of a converted ancestor (C8 N2).** An
  `inherited` / `inline` `.dfm` object of a From type whose declaring ancestor ALREADY has
  the block's To type is no longer skipped: its header becomes `inherited X: TTo` (keyword
  kept; nested blocks and `inline`-frame children too), the properties the block overrides
  convert per the book (`#link` / `#ignore` / casts, through the same re-emit as an own
  instance), its code access sites are rewritten as for an own instance, and the To type's
  unit is added (the C13 section rule). A property the block does not stream is INHERITED,
  not defaulted, so for such a block no default is resolved, no `#default` is written and a
  `#mapping` whose source it does not stream is skipped silently. There is no field
  declaration or creator site to retype in the descendant. Unconverted / mismatched /
  outside instances stay skipped exactly as in 1.22.0.
- **Code-only uses follow a converted ancestor (C8 N2a).** Every access in the unit's code
  on a field a converted ancestor declares -- several levels up, bound to that field by the
  resolver (E5, `refs.symbol_id`), the ancestor `.dfm` opening it with the To type -- is
  rewritten, whether or not the descendant `.dfm` re-opens the component. A local or
  parameter of the same name binds to itself and is left alone.
- **`apply/1` `inherited[]` gains `action`** -- `retyped`, `code` (an N2a entry: no `.dfm`
  block; `line` is its first reference in the `.pas`) or `skipped`. The six existing keys
  keep their meaning; `reason` of a retyped entry reads `... -- retyped to <TTo>`. A retyped
  instance is one `converted[]` line, `<Name>: inherited <TFrom> -> <TTo> (declared in
  <Unit>)`, with an `items[]` mirror of the new kind `inherited-instance-retyped` -- not a
  warning; one whose block cannot be located or re-emitted falls back to `skipped` with that
  reason. `--only` filters retyped and code entries by name, and a `--only` name that names
  a code-only field counts as matched. R26 no longer counts a retyped instance as left
  unconverted. `info --json` `capabilities.inherited_retype` (name agreed with the
  converter). The descendant-warning text is unchanged -- it stays true: convert the
  descendant next. Guard: `run_convert_apply_inherited_retype.ps1` (two-level chain, nested
  block, inline frame, code-only use, a shadowing local, `--only`, batch, own-instance
  positive control, and a dcc64 compile of the converted descendants).

### Changed

- **Access-site rewrites are scoped to the instance's FIELD, not its name.** The `.pas`
  property/event rewrite matched a member access by its receiver's NAME only, so once a
  unit converted `rbtn`, every `rbtn.Caption` in it was rewritten -- a local or parameter
  named `rbtn` in another method, another class's same-named field included (a compile
  error, or a silent wrong member). A site is now rewritten only when its receiver is
  BOUND by the resolver to the field the `.dfm`'s root class declares or inherits, or is
  unbound, bare or `Self.`-qualified, in a routine of that class that declares no local /
  parameter of that name. Own instances and C8 N2 / N2a inherited ones alike; DMTEST's
  DMREADINGS keeps all 32 of its sites. Pinned by run_convert_apply_inherited_retype.ps1
  H1-H3 (a bound use, a shadowing local, another class's field; inherited and own).
- **A missed rewrite is never silent.** Scoping makes the rewrite depend on the resolver's
  binds, so: (1) a DB whose edges were derived by a resolver older than 1.12.0 (or that
  carries no resolver stamp) is REFUSED, dry run and `--apply` alike -- `REFUSED: <db>:
  edges were derived by resolver <ver>; convert-apply needs 1.12.0-alpha or newer (bound
  field reads) -- re-derive first: drag-lint index --project <file.dproj> --db "<db>"
  --resolve-only`; (2) a site the index cannot vouch for -- no reference for its receiver
  on its line (a `.pas` edited since it was indexed), a member reached through `with X do`,
  or an UNBOUND reference to a converted ancestor's field -- is not rewritten and is
  REPORTED: `access site <file>:<line> <receiver>.<member> not verified against the index
  -- not rewritten` (`... with X do ... not verified ...`, `... <field> not verified ...`),
  `items[]` kind `access-site-unverified`, json `access_sites_unverified` (always present),
  and `inherited[]` action `unverified` for the ancestor-field case. Pinned by
  run_convert_apply_inherited_retype.ps1 K1-K4, S1-S6 (`Self.X.Prop`, `with X do`, a
  nested routine, an unbound X in an unrelated class) and T1.
- **`.dfm` re-emit keeps the header keyword.** `ReemitComponent` used to write every block,
  nested ones included, as `object`; an `inline` frame or `inherited` child inside a
  converted block now keeps its keyword (written as `object` it would declare a second
  component of that name and fail at load).
## v1.25.2-alpha -- unreleased

No extractor or resolver change on top of 1.25.1: indexes do not re-parse.

### Fixed

- **A converted `.dfm` Delphi could not load** (DMTEST's DMREADINGS, whole-book `--apply`:
  `ObjectTextToBinary`: "Identifier expected", line 28; 1.25.0 and 1.25.1 alike). Three
  causes, each fixed and pinned:
  - **an attribute read as the `default` clause.** Bde.DBTables declares
    `[Default(False)]` on the line above `property CachedUpdates: Boolean ... default False;`
    and the property's indexed span starts at the attribute; the default-clause reader
    took `Default(` for the directive and wrote `CachedUpdates = (False)]` (ObjectView too).
    Clauses are now read from the `property` keyword on.
  - **a resolved default written through a non-published hop.** psDfm resolution passes a
    public class-typed hop -- a collection's indexed `Items`, `TFieldDefs.ParentDef` -- so
    `FieldDefs.Items.Attributes = []` and its kin were written. A .dfm streams published
    properties only; a resolved default is now written only to a path whose every hop is
    published (`PublishedChain`). A default skipped this way is REPORTED, one reemit note per
    instance: `<N> resolved default(s) not written -- <paths>: the path runs through a
    non-published member, which a .dfm cannot stream, so the T default applies (verify)`.
  - **two ADJACENT re-emitted blocks could land inside each other.** The second block's
    `insert after L` and the first block's delete ending at L share the applier's sort key,
    and `TList.Sort` is not stable: applied after the delete, the insert landed as many
    lines too low as were deleted -- a table spliced into its neighbour. The insert now
    always goes first, and the applier's sort is STABLE: edits it still ties (two inserts at
    one position) land in planned order.
- **The standing .dfm LOAD guard.** `tests\autotest\lib\DfmLoadCheck.ps1` (+ `DfmLoadCheck.dpr`,
  built once with dcc64) runs a .dfm through Delphi's own reader -- `ObjectTextToBinary`, then
  binary -> text -> binary byte-identical. Every convert suite that WRITES a .dfm now checks
  it: atomic, collections, inherited, descendants, and the new
  `run_convert_apply_default_values.ps1` (one fixture per value kind: resolved Boolean /
  enum / set / negative Integer defaults; streamed float, quoted string, multi-line string,
  `#39`, binary, collection). A dry run proves the PLAN, never the BYTES. Limit, stated: the
  guard proves the text PARSES and round-trips; a property the target class lacks is
  caught only at form load, which needs the classes.
  DMTEST copy: DMREADINGS whole-book `--apply` now passes the load guard (1415 objects in, 1415 out).

## v1.25.1-alpha -- unreleased

No extractor or resolver change on top of 1.25.0: indexes do not re-parse.

### Fixed

- **DATA-LOSS RISK: `convert-apply --apply` could write a HALF-converted unit and exit 0.**
  A converted component owning converted children in its `.dfm` -- a `TTable` with
  persistent `TField` objects, each a From type of its own `#convert` block (measured on
  DMTEST's DMREADINGS: 37 instances) -- had its block re-emitted AND each child's block,
  inside it, re-emitted again: two overlapping delete ranges. The edit applier refused the
  whole `.dfm` (`refused 74 edit(s) to ...DMREADINGS.dfm -- overlapping delete ranges`, on
  stderr only) after the `.pas` had already been written, so every field was retyped while
  the `.dfm` still streamed the old classes -- a unit that no longer loads -- and the run
  reported success. Two fixes:
  - **a nested converted instance is SPLICED into its parent's re-emit**: one delete + insert
    for the parent, the child's block in it written by the child's OWN re-emit (its own
    trees: defaults resolved, remainder reported under its name, as before), its `.pas`
    surfaces unchanged. A child the parent's text does not carry is skipped and warned.
  - **an apply is all-or-nothing across the unit's files**: the plan is checked before
    anything is written, dry run included; an edit set the applier would refuse fails the
    unit -- `ok:false`, exit 1, `ERROR: refused N edit(s) to <file> -- overlapping delete
    ranges (an engine defect) -- unit not changed, nothing written` -- with no file touched,
    no `.BCK` and no `recovery.txt`. In batch mode only that unit fails.
- **An identical in-line rewrite planned twice was spliced twice.** Two `#convert` blocks
  sharing a renaming `#link` (`Title <- Caption` on a table and on its fields) rewrote the
  same access site twice -- `tbl.Caption := tblID.Caption` became `tbl.Title= tblID.Title`
  -- and two To types declared in one unit added it twice (`uses LibB, LibB`). Exact
  duplicate in-line edits are now planned once, and a unit two To types share is added once.

- **DATA-LOSS RISK: collection-valued properties vanished without a word.** A collection
  (`FieldDefs = < item ... end>`) is one `.dfm` leaf, so `#link FieldDefs.Items.Name <-
  FieldDefs.Items.Name` -- BDE-to-FireDAC.rules links every item member of FieldDefs and
  IndexDefs -- named a path no leaf has, and the `#ignore FieldDefs` / `#ignore IndexDefs`
  beside them in the TTable block dropped the collections with no line in any report
  surface: on DMREADINGS 12 collections, 707 items. Item links now decide, ahead of
  `#ignore`: all identity and the To type publishing the property with the SAME collection
  type -> carried verbatim (reemit note `collection X carried, items unchanged (#link X.* at
  line(s) ...; N item(s))`); otherwise -> NOT carried, a reemit note naming the reason and the
  item count, and COUNTED as dropped (`dropped X`, the `dropped on N of M` warning,
  `unlinked[]`). On DMREADINGS all 12 are now reported -- TFDTable publishes neither
  FieldDefs nor IndexDefs -- as `TTable.FieldDefs ... dropped on 8 of 21` and
  `TTable.IndexDefs ... 4 of 21`; the other 2 of the 709 items are TQuery `ParamData`, which
  was already warned. Guard: `run_convert_apply_collections.ps1`. A bare `#ignore X` --
  with no `#link X.*` item links -- still drops a non-empty collection SILENTLY: that is the
  book author's deliberate acceptance of the drop, exactly as for any other `#ignore`d
  property.
- **A write that failed part-way left the unit half-converted.** After the writability
  pre-check (a lock taken in between, a full disk) the applier could write the `.pas` and
  fail on the `.dfm`; the error only pointed at the `.BCK` files. Now the unit is ROLLED
  BACK: every file already written is restored byte-identical (from its `.BCK`, or under
  `--no-backup` from the bytes read before the write), exit 2, `write failed for <unit>:
  ... -- rolled back, unit not changed`. Only a rollback that itself fails keeps the
  "PARTLY converted" message, now naming the files it could not restore. Test seams, inert
  unless set: `DRAGLINT_TEST_FAIL_WRITE_AT=N` (the N-th file write raises) and
  `DRAGLINT_TEST_FAIL_ROLLBACK=1`.
- **What is atomic, exactly.** Per unit, across `.pas` and `.dfm`: an overlapping edit set
  -- nothing written (dry run too), exit 1; a file not writable up front -- nothing
  written, exit 2; a write failing part-way -- rolled back, exit 2; a failed rollback --
  reported with the files it could not restore, exit 2.
- **A re-emitted block wrote properties AFTER its nested components** (a resolved default
  or a `#default` appended to a block holding persistent fields). The `.dfm` reader accepts
  no property after a nested object, so such a form failed to load and failed the binary
  conversion. Properties are now written first.
- **`--only <parent>` left the form and the code disagreeing.** A kept parent's re-emit
  converts its nested From-type children in the `.dfm`, but the children's `.pas` fields
  stayed the From type. They now convert with the parent, `.pas` included, and are listed in
  the new `apply/1` key `only_included[]` `{name, parent}` (always present, `[]` without
  `--only`) and as a text line `--only: <child> converts too -- nested in <parent>`.

Guard: `run_convert_apply_atomic.ps1` (nested table + fields, dry run and `--apply`, a dcc64
compile; a forced overlapping plan leaves `.pas` and `.dfm` byte-identical with exit 1,
dry run and batch included). DMTEST copy: DMREADINGS whole-book `--apply` now converts all
37 instances (95 edits, was 147 with the duplicates) and writes both files.

## v1.25.0-alpha -- unreleased

No extractor or resolver change on top of 1.24.0: indexes do not re-parse.

### Added

- **`convert-apply` descendant warnings.** Converting an ANCESTOR leaves every descendant
  `.dfm` saying `inherited X: TOld` (load fails: `EClassNotFound` / `EReadError`) and its
  code untouched. For each converted instance the run now lists every descendant unit -- a
  class descending from the unit's root class at any level, or a form hosting it `inline`
  -- whose `.dfm` re-opens it or whose code references it: text
  `line N: warning: descendant <Unit> still streams <Name> as <TOld> -- convert it next
  (needs C8 N2)` (N = the object line in the ancestor `.dfm`); `apply/1` `descendants[]`
  `{unit, name, type, line, reason}` (`reason` `dfm`/`code`/`both`), `items[]` kind
  `descendant-not-converted`; `--only` filters it; per unit in batch mode. A warning, never
  a refusal; only descendants in the `--db` index are seen. `info --json`
  `capabilities.descendant_warnings`. Guard: `run_convert_apply_descendants.ps1`.

## v1.24.0-alpha -- unreleased

No extractor change: indexes do not re-parse. **Resolver 1.11.0 -> 1.12.0-alpha**: the next
`index` of every database re-resolves on its own (resolver fingerprint); to do it at once,
`index --all --resolve-only`.

### Changed

- **A bare read of a field of the enclosing class -- or of an ANCESTOR -- binds (E5 / DEC-19,
  owner ruled YES 2026-10-05).** `if FConnected then`, `with tblFtrs do` and the receiver
  `tblFtrs` of `tblFtrs.Post` inside a method whose class (or a grand-ancestor) declares the
  field now get `refs.symbol_id` on that field and a `member_accesses` row (mode `read`, no
  accessor, no call edge), exactly as `Self.FConnected` already did. Shadowing is Delphi's and
  unchanged: a `with` target's member first, then a local / parameter / nested routine of the
  routine or of its outer routines, then the class chain. Since 1.8.0 these reads declined
  with reason `field` by design; that reason and its slot on the `calls member-reads:` log
  line are gone. Measured on copies: DMTEST 23,338 reads newly bound (member_accesses 7,806 ->
  31,144; `find-callers --name tblFtrs --resolved` 109 -> 160 rows, 18 -> 36 callers); this
  repo's self-index 2,502. `lint-all` findings unchanged on both (byte-identical JSON).
  Consumers counting member reads (charts who-reads) must re-baseline.
  The class chain is walked NEAREST first over every member kind: a nearer method, class
  const/var or nested type of the name HIDES a farther field and the read declines (new
  `hidden` slot on the log line); an own field hides an ancestor's; an unresolved or
  ambiguous parent ends the walk; an implemented interface's property is not in scope (the
  1.8.0 bare-property read used to bind it). The rows written change `refs.symbol_id` and add
  a `member_accesses` row only -- `kind`, `name_text` and `receiver_text` are untouched.
  Guards: `run_in_class_field_bind.ps1` (new); `run_with_scope_bind.ps1` OWN-FIELD,
  `run_parenless_call_bind.ps1` NEG-FIELD and `run_property_refs_resolve.ps1` E2 flipped
  from "stays unbound" to "binds".

## v1.23.0-alpha -- unreleased

No extractor change: indexes do not re-parse.

### Added

- **`convert-apply` batch mode (C13 b2).** `--unit` may repeat; every unit runs in ONE
  process with one rule-book validation and one member cache. Text: one
  `=== unit i of N: <path> ===` section per unit, then
  `batch: N unit(s) -- a ok, b refused, c failed; classes_built K; exit E`. JSON: one
  `apply-batch/1` document `{schema, mode, rules_file, units_count, ok, exit_code, ok_count,
  refused_count, failed_count, classes_built, units[]}`, `units[]` = `apply/1` per unit;
  a single `--unit` is unchanged. Per-unit refusal/failure never stops the others; exit =
  worst unit. Measured on DMTEST (BDE-to-FireDAC.rules, dry run): 3 units 45.7 s batched vs
  114.7 s as separate processes. `info --json` `capabilities.batch_units`.
  Guard: `run_convert_apply_batch.ps1`.
- **`--only` contract (C12 N3).** `apply/1` `only_matched[]` / `only_unmatched[]` (always
  present); an unknown name is ignored, never an error; text
  `--only: no #convert instance named X (ignored)`. Guard: `run_convert_apply_only.ps1`.

### Changed

- **An unresolved `#convert` type REFUSES the unit (C13 d, owner ruling).** Dry run and
  `--apply` alike: `REFUSED: <Type> (line N) resolves in no --db -- index gap in the library
  or project index; reindex, or report it, before converting`, `refused: true`. It was a
  rule-validation error (`#convert From/To type not found in any --db`) before.
  The C13 plan's "R26 silent when DeclaringUnitOf is empty" path is unreachable for such a
  type: book validation (BuildBlockClasses, R7) finds it unresolved before any plan -- and
  R26 -- runs, and now refuses the unit there.
- **`--only` skips, rather than refuses, a unit rule it would strand (C12 N4).** A
  `#unuse` / `#useswap` removal whose stranded instances are ALL ones `--only` left out is
  skipped: unit kept, `uses[]` `{action: "skipped", ..., reason}`, a `line N: warning:` and
  `items[]` kind `unit-rule-skipped`. Other stranded instances (failed re-emit, inherited)
  still refuse (R26). `uses[]` rows gain `reason`. `capabilities.only_skips_unit_rules`.

### Fixed

- **Interface uses for an interface-declared retyped field (C13 a).** The To type's unit
  went to the implementation uses whenever the unit had one, so a retyped form field failed
  E2003. Both planners (no unit rules / unit rules) now put it in the interface uses, and a
  To unit the unit already uses ONLY in its implementation clause is MOVED there (removed
  from the implementation clause, no `uses[]` row: it is the `#convert` surface).
  Plan size: when a unit rule already rewrites the interface clause, the adds now ride that
  rewrite instead of a second implementation-clause rewrite -- dmToolStats
  (BDE-to-FireDAC.rules) plans 38 edits, not 1.21.1's 40; the 2 gone are that clause's
  delete + insert. Pinned by arm P (IntfFormU: 7 -> 5).
  Guard: `run_convert_apply_interface_uses.ps1` (compiles the result).
  A move whose implementation entry sits in a `{$IF...}` region is REFUSED (the existing
  conditional-entry refusal; pinned by M7).
- **`#migrate Foo -> ` (From-only) read Old `Foo ->` (C13 c, R27).**
- **A file `convert-apply --apply` cannot write no longer aborts the run.** Every touched file
  is checked writable before anything is written; a read-only or locked one fails THAT unit
  (exit 2, `ok:false`, `refused:false`, `cannot write <file>: ... -- unit not changed, nothing
  written`; no `.BCK`, no recovery record). A failure after that check can leave the unit
  partly written -- its backups and `recovery.txt` are complete and the error says so. In a
  batch the other units go on and `apply-batch/1` is still emitted. Batch `units[i].classes_built`
  is now the unit's own (equal to its single-unit run), the wrapper's the run total.

### Known limitations

- The interface-uses MOVE decides "used only in the implementation" from the index's uses
  (`UsedOnlyInImplementation`) while the uses planner reads the live file: a stale index can
  miss a move (the convert-apply freshness guard covers most such staleness).

## v1.22.0-alpha -- unreleased

No extractor change: indexes do not re-parse.

### Changed

- **`convert-apply` no longer refuses a unit with inherited / inline instances (C8 N1, N3).**
  An `inherited` / `inline` `.dfm` object of a From type is declared by an ancestor, so it is
  SKIPPED -- its `.dfm` lines untouched -- while the unit's own instances, code and unit rules
  convert. Each is reported as `line N: warning: inherited instance <Name>: <Type> skipped --
  <reason>`, and in apply/1 as `warnings[]` text, an `items[]` entry of the new kind
  `inherited-instance-skipped` and an object in the new, always-present `inherited[]`:
  `{name, type, line, ancestor_unit, ancestor_state, reason}`. The declaring ancestor is the
  nearest class of the owner's ancestor chain (the root class, or an enclosing `inline` frame's
  class) whose `.dfm` opens the component with `object`; `ancestor_state` is `unconverted`,
  `converted` (still skipped: retyping is N2), `mismatched` (a third type, named in `reason`)
  or `outside` (not determinable: in no `--db`, or an ancestor `.dfm` on the way is missing
  or binary, which stops the walk; `ancestor_unit` `""`; never guessed). `--only` filters
  `inherited[]` too.
  R26 counts these instances as left unconverted. A `.dfm` whose only From-type instances are
  inherited reports `component_part: skipped-no-instances` and exits 0. Ruling R6's
  `inherited instances of <T> are not converted yet -- unit not changed` is gone.
  Guard: `run_convert_apply_inherited.ps1`; `run_convert_apply_multiblock.ps1` arm I updated.

### Added

- **`info --json` `capabilities.inherited_instances: true` (C8 N5)**, so the converter editor
  can tell this engine from one that still refuses.
- **Feature registry.** `features\entries\*.json` (one file per feature, canonical form) plus the
  imported `lint-rules` and `chart-questions` families are the master list of everything drag-lint
  ships. `tools\feature-registry.ps1` (add / update / find / blast-radius / move-menu / deprecate /
  normalise / check / generate) is the only way teams write it; `tools\build-feature-pages.ps1`
  generates `Home.md`, `Features.md`, `Feature-Index.md`, the new `Quick-Help.md`, a block in
  README.md and in docs\AI-USAGE.md, and `features\generated\manifest.json`.
  `tests\autotest\run_feature_registry_guard.ps1` fails the battery when a `--help` verb, a
  subcommand, an IDE caption, a rule, a chart question or a release exe has no entry, when an
  entry points at something that no longer exists, or when a generated page was hand-edited.
  `docs\wiki-featuremap.tsv` is retired. `tools\publish-release.ps1` orders the publish steps and
  restores the deployed Debug engine after `pack-lint-release.ps1` overwrites it. Page:
  [Feature-Registry](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Feature-Registry).

## v1.21.1-alpha -- 2026-10-05

EXTRACTOR BUMP 1.20.0 -> 1.21.1 (1.21.0 was never released): every index re-parses once
(done 2026-10-05, 37/37 sections, 5 h 05 m).

### Added

- **`forms-csv` algorithm v6 -- a tester spreadsheet that says what to click.** Edges come from
  the index first (DFM control event -> handler -> resolved call path to the routine that
  creates / shows the form); the old `.pas` text scan is only the fallback, and every row says
  which method found it. Each form's `.dfm` is read at report time for the menu / ribbon /
  action / tab path ("Ribbon: Lists > Lists Bar > Variable Names"). New columns: How to open,
  Click, Control type, Handler, Opened by, Modal, Before you start, Other ways in, Confidence
  (traced / handler-only / unresolved), Tester result. Micronite2027: "no path from MAIN"
  7 -> 5, handler-only rows with no control 1 -> 0. Guard: `run_forms_csv_v6.ps1`.
- **IDE plugin: drag-lint > Reports.** Every chart question of `charts\src\Ask-Report.ps1`
  (25) from the editor caret (`typeat` resolves the full name), run in the background; the
  chart opens in the browser and the text answer is copied as a DocInsight `/// <remarks>`
  block with no autodoc marker, so Auto Document preserves it. "Forms for testers (CSV)..."
  moved here from the root menu. Tests: `tests\plugin\run_reports_text.ps1`.

### Fixed

- **Ref-gap F: signature types of header-only routines are now `type_use` refs.** An
  implementation-only free routine (1.21.0) and a NESTED routine -- local to a free routine, a
  method implementation or an interface-declared routine (1.21.1) -- emitted its symbol and
  params but no ref for its parameter or return types. An imported unit whose type appeared only
  there was reported by `unused-unit-in-uses` as a dead import. Guard:
  `tests\autotest\run_impl_only_signature_type_uses.ps1`.

## v1.20.6-alpha -- 2026-10-05

MINOR-in-PATCH: the converter engine gains what the rule-book editor asked for. Only
`DRAGLINT_VERSION` moves; the extractor version is unchanged -- no index needs a re-parse.

### Added

- **convert-apply applies unit rules** (`#unuse`, `#use`, `#useswap`). `info --json` advertises
  `capabilities.apply_unit_rules`; the apply/1 JSON gains `component_part`, `uses[]`,
  `uses_removed` and `uses_added`.
- **`#depth N` book directive.** The default proptree / convert-scaffold depth is now 5
  (previously effectively 3).
- **`--rules`** on proptree / convert-scaffold.
- **`--progress-interval S`**: one JSON progress line on stderr every S seconds; off by default.
- `info --json` capabilities `book_depth`, `progress_lines`, `lazy_validate`.
- apply/1 `refused` + `reason`; text mode prints `REFUSED: <reason>`.
- apply/1 `unreachable[]` (and the unreachable-path warning text) and `classes_built`.
- **R26 refusal**: a `#unuse` / `#useswap` that would remove the unit declaring the From type of
  an instance left unconverted (skipped, or excluded by `--only`) refuses the unit:
  `<rule> would leave <N> unconverted instance(s) of <Type> -- unit not changed`.

### Changed

- convert-validate / convert-apply resolve paths lazily through a per-class member cache, and
  every `#convert` block is validated; proptree expands through the same cache.
- Private members are never shown or resolved.
- A rule through an inaccessible member is a warning and is skipped (owner ruling 2026-09-30).
- JSON/text output is written in one buffered write, and stderr is flushed first, so a merged
  stdout/stderr stream still parses.
- `REFUSED: <reason>` replaces `ERROR:` for refusals.
- `--only` still filters instances only, never unit rules; a removal it would make unsafe is now
  refused (R26) instead of breaking the compile.
- A `.dfm` cut short after indexing (an object's span runs past the end of the file) refuses the
  unit as stale (`<Name>: index is stale for this .dfm -- reindex`) instead of skipping that one
  instance and converting the rest.

### Removed

- `--validate-all-blocks`, `blocks_not_validated`, `trees_built` (replaced by `classes_built`).

### Fixed

- Per-file lint of a `.dpr` runs the AST checks.
- `try-except-swallowed` accepts a captured exception in the routine's own local that is
  checked after the try.
- An indented doc block directly on its declaration keeps its indent.
- convert-apply refuses to splice a stale `.dfm` span, including a block that lost lines so its
  recorded end line now holds a later sibling's `end` (the splice used to delete the sibling).
- A From-only header (`#convert TFoo -> ` with its trailing space, or `#convert TFoo`) no longer reads
  as a From type `TFoo ->`: it is a `line N:` error `#convert TFoo has no To type` (R27); likewise
  `#useswap X -> ` is `#useswap X has no replacement unit`.

### Performance

- BDE book convert-apply dry run: more than 20 min (cap hit) -> 26.5 s.
- convert-validate BDE (TQuery -> TFDQuery): 408.6 s -> 17.9 s.
- TabcToggleBtn book convert-apply: 129.8 s -> 16.7 s.
- TFDQuery proptree depth-5 JSON: 80 s -> 14 s (byte-identical output).

### Known

- The `unused-unit-in-uses` parser false positive ships in 1.21.0 with a re-parse.
## v1.20.5-alpha -- 2026-09-30

PATCH: the Config tool no longer overwrites a `drag-lint.json` it could not load, and the doc
engine no longer writes a `///` line the compiler can reject. Only `DRAGLINT_VERSION` moves;
extractor 1.20.0-alpha, resolver 1.11.0-alpha and schema v23 are unchanged -- no index needs a
re-parse or a re-resolve. Nothing under `src\parser`, `src\preprocess` or `src\index` was edited.

### Fixed

- **The Config tool could overwrite `drag-lint.json` with an EMPTY manifest** when the file did
  not load (bad JSON, a wrong-typed key). The parse failure replaced the in-memory manifest with an
  empty default, `Validate` accepts zero sections, and two writers then saved it over the user's
  file: the **Save** button, and the SILENT autosave that runs before every **Build** (its errors
  were swallowed, so nothing was said). Now every load and save goes through one session unit
  (`Config.ManifestSession`): a file that did not load is never written -- Save is disabled (the
  caption says `[NOT LOADED -- saving disabled]`), a click or a Build autosave is refused with
  `Not saved: <path> did not load (<error>). Fix the file, then Reload.`, and the load error is
  shown in a dialog when the file is opened. The discovery path (no file resolved beside the exe)
  now also disables Save on a partial load. A `--config` path that does not exist yet in an
  existing folder starts from the defaults and Save creates it; a path whose folder does not exist
  or cannot be reached (a disconnected share, an unmounted drive) is refused as a load error
  (`<file>: folder not found or not reachable -- not creating a new config there`), so a Save
  after the share reconnects cannot put the defaults over the real manifest.
  **Config tool 0.45.1-alpha.** The deployed
  `third_party\dll-win64\drag-lint-config.exe` was a 2026-06-15 build, so this defect was live
  independently of 1.20.4.
- **The doc-drift autofix and `document` wrote `///` lines up to 2,566 characters.** The
  reconciliation facts (`Used by:` / `Called from:` inbound lists) are uncapped on purpose -- a
  capped window onto the list would make every cross-project merge unsound -- and they were
  rendered on ONE physical line. An over-long fact line now breaks at entry boundaries (a blank after
  a `,` or `;`; any blank if there is none; a single token longer than the limit stays whole), and
  ONLY a line that would exceed `DOC_FACT_MAX_COLS = 1000` is broken: every line within 1000
  characters is byte-identical to 1.20.4, so no documented project churns. A legacy fact line with
  no `<para>` is never broken. The readers of a stored block accept the wrapped form:
  `doc-forget` (`--list-tags` and the rewrite; continuation lines were skipped, so tags on them
  were missed and an emptied list left orphan lines inside the fence), the cross-project merge
  (`MergeInboundFacts`, which rewrote the first physical line with the whole merged list and left
  the continuation lines -- duplicate entries), and the merge's re-insert point (`ReinsertAt`,
  which put a re-inserted `<para>` INSIDE a wrapped predecessor). A hand-broken, unterminated
  `<para>` is read as a single line and never swallows the fence END. `doc-forget` keeps CRLF on
  every line it re-wraps.
- **A stored managed line over 1000 characters is now drift.** Drift compares whitespace-collapsed
  content, so a long line written by 1.20.4 or earlier read as current and `--fix` never rewrote
  it. `doc-drift` now reports such a block (`managed facts block is out of date -- a line is over
  1000 characters`) and `--fix` rewrites it wrapped.
- **The compiler limit, corrected.** The 1.20.4 entry below records the long lines as `F2069 Line
  too long`; the message says "more than 1023 characters", but that is not what dcc64 37.0 was
  measured to do. A 1020-character line compiled at every file offset sampled; longer lines
  compiled at SOME offsets and failed at others (a 4056-character `///` line compiled near the
  start of a file, a 1021-character one failed elsewhere). The mechanism is not settled. The
  practical reading: a line over 1020 characters is a build that can break when an edit above it
  moves it. The engine caps at 1000; the new tree guard checks 1020.
- **Two latent over-long source lines in this repo** were broken up: the `Used by:` line in
  `src\doc\DRagLint.Doc.SharedFacts.pas:111` (1139 characters) was regenerated wrapped, and a
  1097-character trailing comment in `src\lint\DRagLint.Lint.RuleCatalog.pas` (near line 547) was
  split over two lines. Both compiled only by position.

### Index

- New manifest section **`DragLint-Config`** (`src\config\drag-lint-config.dproj`, DB
  `src\config\_D-RAG\drag-lint-config.sqlite`) in `third_party\dll-win64\drag-lint.json` and
  `third_party\dll-win32\drag-lint.json`. The Config tool had no index, so the lint-clean rule could
  not be applied to it.

### Tests

- `tests\autotest\run_config_save_guard.ps1` (+ `fixtures\configsave\ConfigSaveHarness.dpr`):
  arms A/B (a file that did not load is refused and left byte-identical), C (a good file saves),
  E (a missing file in an existing folder is created), F (a missing folder is refused and nothing
  is created), D (+ control: `src\config` writes only through `Config.ManifestSession`), and GUI arms G/H that
  drive the real exe (Save disabled, Build autosave refused and SAID, Reload re-enables). G/H need
  an interactive desktop.
- `tests\autotest\run_doc_fact_wrap_readers.ps1`: the merge (short, long, re-insert after a
  wrapped predecessor, a wrapped FRESH render), `doc-forget` over wrapped and legacy lines, CRLF.
- `tests\autotest\run_doc_fact_line_length_guard.ps1`: a rendered 200-entry list stays within
  1000 and COMPILES (real dcc), `document` is a fixed point, a stored over-long line is drift and
  `--fix` wraps it (1000 current / 1001 drift), and no tracked source line exceeds 1020.
- `drag-lint selftest fact-wrap` (internal): wrap and fold cases, including the rightmost-boundary,
  comma-free, exactly-at-limit, over-long-token, legacy and unterminated-`<para>` cases.

### Known issues

- The three stale facts blocks in `src\index\DRagLint.Index.Manifest.pas` (lines 151, 184, 238)
  are left unapplied: `src\index` is on the extractor-hash surface. A preview (`--fix` without
  `--apply`) proves the fix now produces lines within the cap there -- widest 929 / 953 / 951
  characters, none over 1000.
- A hand-written source line of 1021+ characters is not caught by any lint rule; the doc engine
  can only keep its own lines short.

## v1.20.4-alpha -- 2026-09-29

PATCH: a project index can no longer write into another project's database; a malformed manifest
names its bad key and a write verb refuses it; `resolve-dbs` advises a command that works; `info`
answers `--db` in text mode; the compiled legacy fixtures fail when their compile fails and no
longer write the owner's IDE plugin settings. Only `DRAGLINT_VERSION` moves; extractor
1.20.0-alpha, resolver 1.11.0-alpha and schema v23 are unchanged -- no index needs a re-parse or a
re-resolve. (`tests\extractor-version.baseline` was re-pinned WITHOUT a bump for comment-only and
manifest-loader changes under `src\index`; each re-pin carries a dated note.)

### Fixed

- **A `--project` run with no `--db` could write into ANOTHER project's database.** `Run` defaulted
  the database to the first manifest section whose DB existed, and the write paths honoured that
  default as if it had been typed. Measured in a fixture: indexing an unregistered `Hello2` wrote
  into the sibling `Hello.sqlite` and EVICTED `Hello.dpr` from it; on this machine the same path
  wrote into `MyApp.sqlite`. Affected before 1.20.4, when no `--db` was given:
  - `index --project <X>` -- wrote the project into the first existing section's DB. A REGISTERED
    project indexed for the first time went to `<cwd>\_D-RAG\<cwd name>.sqlite` instead of its
    section's DB.
  - `index <X.dpr|.dproj|.dpk>` (positional) -- went through the folder-prefix match, so a project
    under a FOLDER section was written into that section's DB, and a registered one got the retired
    `<outDir>\<Section>.sqlite` name.
  - `refresh-findings --project <X>` -- wrote findings into the defaulted (sibling) DB.
  - `purge-locals --project <X>` -- purged the defaulted DB (for an unregistered project, a
    sibling's).
  - `compile-check` -- cached findings into a folder-matched DB, which could be another project's.
  - `exceptions-sync --project <X> --apply` (a source writer) and `wiring --project <X>` (a reader)
    -- took the first existing DB, another project's, as the project store.

  Now one write rule, in one place: (1) an explicit `--db`, else (2) the project file's exact
  manifest owner, else (3) `<project dir>\_D-RAG\<project base name>.sqlite`. Two sections claiming
  the project refuse, naming both. `index` (`--project` or a positional project file) and
  `refresh-findings` follow it (`--db` is now optional for `refresh-findings`). `compile-check`
  caches only into an explicit `--db` or the project's unique manifest owner, and otherwise compiles
  and reports without caching. `purge-locals` refuses unless a database is given explicitly (a
  `--db` on the command line or a `.drag-lint.json` `"db"`). `exceptions-sync` and
  `wiring` refuse (exit 2, naming `--db`) when the project has no database of its own; a
  Library-section DB is never taken as a project store (recognised by section kind, not by a
  `library-` file-name prefix). Guard: `tests\autotest\run_index_project_nodb_sibling_guard.ps1`
  (isolated engine copy with its own manifest; RED on 1.20.3 and on the first fix).
- **`--project` READERS no longer see sibling project databases** (owner ruling 2026-08-13: the
  authoritative set is the platform library plus the project's own DB). With `--project`, the
  readers resolved through the consumer DB list (`query`, `lint`, `lint-all` and most others) open
  the project's own DB (if it exists) plus the platform library; siblings are no longer kept behind
  the owner. Two readers are exceptions and still open other projects' DBs: `outline --file F
  --project P` also opens the DBs that hold or folder-match `F` (`ResolveReadDbsForFile`), and
  `lint`'s `dl:shared` check opens the sibling projects a shared unit declares, on purpose. With no own
  DB, stderr says `NOTE: no index owns <project> -- other projects' indexes are not consulted` (an
  ambiguous project names its claimants), and `lint-all --project` refuses instead of linting
  against a sibling or the library. **A cross-project answer now needs an explicit `--db`.**
- **A `.drag-lint.json` `"db"` counts as an explicit `--db`.** A reader given a config `db` that
  does not exist exits 2, exactly as for a typed `--db`. A `--db` on the command line REPLACES the
  config's `db` rather than adding to it.
- **A malformed manifest named no key, and a bad local `.drag-lint.json` silently handed the run to
  the global manifest.** Every wrong-typed key raised `EInvalidCast` ("Invalid class typecast"),
  which `TManifestIO.Load` swallowed: a WARNING, then the GLOBAL plan ran with exit 0. Text that
  was not JSON at all gave an empty manifest with no message, and `index --all --config <bad>`
  died with `FATAL` exit 3. Now every manifest key and the `.drag-lint.json` defaults keys
  (`docs.captureLooseComments`, `docs.allowBlankLineGap`, `watch.interval`) are read through typed
  getters that name the key path and both types -- `indexes: expected object, got array`,
  `indexes.sections[1].sqlOnlyMS: expected boolean, got string`, or `(root): not valid JSON --
  <parser detail>`. **Write verbs refuse** with exit 2 and one wording on every path:
  `ERROR: <verb>: refusing to write -- the manifest could not be parsed: <file>: <key path>:
  expected <type>, got <type>`. They are `index` (even with `--db`), `index --all` (`--config`
  included), `refresh-findings` without `--db`, `register-project` (dry run and `--apply`; `--json`
  reports outcome `manifest-unparsed`), and -- when the bad key is in `.drag-lint.json`, which may
  be what named the `db` -- also `purge-locals` and `refresh-findings` with `--db`. `compile-check`
  still compiles and reports, but caches nothing. **Read verbs warn** (`WARNING: could not parse
  config at <file>: <key path>: ...`, once per file per process) and carry on with what parsed.
  Before, `register-project --apply` against a half-parsed manifest could add a second claimant.
  Guard: `tests\autotest\run_manifest.ps1` (+44 checks; new fixtures `bad-indexes-array.json`,
  `bad-bool-type.json`, `bad-syntax.json`).
- **`resolve-dbs` advised a command that failed.** Its never-built `NOTE` guessed the `--only`
  selector from the DB file's base name: `--only library-Win64` for the library, `--only Foo` for a
  section `P-Foo` whose DB is `_D-RAG\Foo.sqlite` -- both exit 2. It now names the section:
  `drag-lint index --all --only <Name>`, plus `--platform <P>` for a per-platform section and
  `--config <path>` when `resolve-dbs` was given one. `index --all`'s "selectable" hint listed the
  library twice ("Library, Library") with no `--platform`; it now lists each name once
  (`Library (Win32, Win64)`) and says "selectable for this platform" only when `--platform` was
  given. Guards: `run_resolve_dbs_library_contract.ps1` (RUNS each advised command with
  `--dry-run` in an isolated engine copy), `run_cli_narrowing_is_reported.ps1`.
- **`info --db <X>` without `--json` ignored the `--db`.** The per-index verdict lived only in the
  JSON branch. Text mode now prints `index: <path>  verdict: <v>` per `--db`, and an indented
  `remedy:` line when one is owed. The JSON `indexes` array is byte-identical to 1.20.3.
  Guard: `run_info_verb.ps1` (text and JSON verdicts and remedies must agree).

### Tests

- **A compiled legacy fixture now fails when its compile fails.** `run_legacy_cli_fixtures.ps1`
  judged a dcc64 fixture by its `.bat` exit code, and every such `.bat` checks only
  `if not exist <exe>` -- so a failed compile kept the previous build's exe, which ran and passed.
  The runner now deletes the fixture exe and build log first and fails on any `Error:`/`Fatal:`
  line, or on a build log with no dcc64 `N lines` summary, whatever the exit code. Positive control
  `T67_compile_fail` (plants a stale exe; its `.bat` alone exits 0). It exposed 8 broken fixtures,
  now repaired: T28 T29 T30 T32 T34 T54 and T27 (missing `src\core` and sibling source dirs on
  `-U`) and T51 (a missing third argument). **T61 had never compiled**: a trailing backslash in
  `-E"%HERE%"` escaped the quote, so dcc64 printed its usage and exited 0. `run_v021_doctests.bat`
  guards T27 the same way. `tests\fixtures\T30_keyboard.exe` is no longer tracked.
- **The fixtures no longer write the owner's IDE plugin settings.** T29, T34 and T54 ended with
  `SaveSettings(DefaultSettings)` on the LIVE key `HKCU\Software\drag-lint\DelphiPlugin`, resetting
  the owner's plugin settings on every run. `DragLint.Plugin.Settings` now uses
  `...\DelphiPlugin.Test` under the compile define `DRAGLINT_TEST_REGROOT`, which the 8 fixtures
  that link the unit pass (with `-B`); the shipped BPL does not define it, so its behaviour is
  unchanged. The runner snapshots the live key before and after and fails "owner plugin settings
  untouched" on any difference, then removes the `.Test` key.
- **Each compiling fixture has a private DCU folder** (`-NU tests\fixtures\_dcu\<name>`, gitignored),
  and so does every other test script that runs dcc64, so no test writes a DCU beside its source.
  The runner fails "no fixture wrote a DCU under src\" on any change there.

### Docs

- **`docs\INSTALL.md` (the IDE-side guide) corrected:** it is 7-bit ASCII (74 bytes replaced);
  section 3c no longer calls a shipped `drag-lint.json` the template (the release ships none; the
  tracked one is this machine's manifest) and points to root `INSTALL.md` section 2a; 3b builds the
  per-platform library pair with `index --all --only Library --platform win32|win64`
  (`index --scan-libraries` builds ONE Win32+Win64 union DB and ignores `--platform`); sections 0-2
  locate the engine at `<BPL folder>\..\dll-win64\` and drop the retired `C:\TEMP1\bpl_staging`
  auto-pull. `run_docs_sync_guard.ps1` now scans it and asserts it is ASCII.
- **Ignore files:** no code reads a `.drag-lint-ignore` file. `--help`, `README.md`,
  `docs\AI-USAGE.md` and `docs\INSTALL.md` now name what the indexer reads: `.gitignore` /
  `.hgignore` pattern files (off with `--no-use-ignore` or manifest `useIgnoreFiles`) and the
  `.scanignore` directory-prune MARKER (contents not read; always honoured).
- `--help`, `README.md`, `INSTALL.md` and `docs\AI-USAGE.md` describe the project write rule, the
  reader set, the manifest refusal and `info`'s text form. Root `INSTALL.md`'s "known issue" about
  `--only library-Win64` is removed (fixed above).

### Known issues

- **A positional `index <X.dpr|.dproj>` is NOT a closure scan.** It writes into the project's own
  database (the rule above), but it walks ONLY that one file, parses it with no project defines
  (the platform built-ins, default Win64) and stamps that default fingerprint -- and it still stamps
  the database as a project scan. Use `index --project <X.dproj>` for the compile closure. The
  1.20.3 docs said a `.dpr`/`.dproj` target was a closure scan; `--help`, `README.md`,
  `INSTALL.md`, `docs\INSTALL.md`, `docs\AI-USAGE.md`, `docs\AI-INDEX-FIRST.md`,
  `docs\SCAN-DATABASES.md` and `docs\INDEXING-AND-DB-ARCHITECTURE.md` now say what it does, and
  their examples use `index --project`.
- `info --db <file that is not SQLite>` dies with `FATAL` exit 3 and loses every other `--db` in the
  call; the `unreadable` verdict is unreachable (pre-existing; filed for a later release).
- `lint --fix --fix-rule doc-drift` renders some managed "Used by" lines uncapped (1005 to 2566
  characters), which does not compile (`F2069 Line too long`); three such stale blocks stay in
  `src\index\DRagLint.Index.Manifest.pas` (151, 184, 238) rather than be hand-wrapped.
- A bad `docs` key in `.drag-lint.json` does not stop the source writers (`document --apply`,
  `lint --fix --apply`); only the index writers above refuse.

## v1.20.3-alpha -- 2026-09-29

PATCH: two doc-drift false reports fixed, a parallel-battery race in the legacy fixtures removed,
and a detailed INSTALL.md. Only `DRAGLINT_VERSION` moves; extractor 1.20.0-alpha, resolver
1.11.0-alpha and schema v23 are unchanged -- no index needs a re-parse or a re-resolve.

### Fixed

- **doc-drift reported a two-way var/out param as "documented as input-only".** The rule
  (`DescReadsInputOnly`) fired whenever a var/out param's description LED with `input`/`in`, so a
  description that documents both directions -- the converter's `TMappingForm` `ANodes`: "IN: the
  current nodes ... OUT (only when the result is True): ... the caller now owns" -- was a finding.
  It now also requires that no later WHOLE word marks an output direction (`out`, `output`,
  `returns`, `returned`, `replaced`, `replaces`, `receives`, `updated`, `owns`, `filled`); a marker
  inside another word (`without`, `layout`) does not count, a by-value param stays silent as before,
  and an `out` param with a genuinely input-only description still fires. Reported by the converter
  session: `docs\INBOX-2026-09-29-converter-to-engine-doc-drift-input-only-fp.md`. First guard for
  this rule: `tests\autodoc\run_doc_drift_input_only.ps1` over
  `tests\autodoc\fixtures\docinonly\uInOnly.pas` (the two defect shapes, three positive controls,
  the by-value and leads-with-Out silences, and a non-vacuity count).
- **doc-drift refused to auto-fix a facts block because of its own "(+N more)" window marker.** The
  finding "names facts in unit(s) this index does not hold; not auto-fixed" was WRONG in every
  observed case: all 12 in the convrules-editor and `DRagLint.Refactor.TextEdit.TTextEdit` in
  drag-lint's own index. `TSharedFacts.RegenerationDropsUnvouchable` split the stored and fresh
  inbound lists without `WithoutMoreSuffix`, so whenever the marker-carrying last visible entry did
  not reappear verbatim in the fresh render, it matched nothing in the fresh set and was read as a
  unit called `+42 more` that no index holds. Of the five blocks inspected, two changed only the
  count (`(+42 more)` -> `(+43 more)`); in three the visible window also shifted (a different last
  entry, or visible entries pushed out). The other eight were inferred from all twelve turning
  `[FIXABLE]`. It now strips the marker like its sibling readers (`BlockHoldsUnvouchable`,
  `ReconcileContent`, `ReconcileDropsUnvouchable`); all 13 are `[FIXABLE]`. **For the converter
  team:** `--fix` on those blocks now also DROPS visible entries that name units the index holds
  and that are genuinely gone (by design -- the index can vouch for that absence), not only bumps
  the count. Guard: `tests\autodoc\run_doc_drift_window_marker.ps1` (RED on 1.20.2), with a
  positive control: the same window shape whose last visible entry names an unheld unit is still
  refused, and `--fix --apply` leaves it as found; plus a window-shift case and a stored window
  whose fresh render is no longer windowed.
- **...and entries hidden inside a stored "(+N more)" window are now checked by count.** The fix
  above made a windowed block fixable when its VISIBLE entries vouch, but the entries hidden inside
  the stored count were never examined -- a caller from another project, sorted after the window in
  a block written from a wider index, could be removed by `--fix`. Before, such a block was refused
  only by the accident above. The fix is now also refused when the stored total (distinct visible + N)
  exceeds the fresh total by more than the proven drops. A stored entry counts as a proven drop only
  when the fresh list is WHOLE (not windowed), the entry is missing from it, and the entry names a held
  unit. Against a windowed fresh list nothing is proven, because the engine caps in store order
  (certain callers first) and sorts after the cap, so any entry may be hidden. Entries are compared
  without their confidence marker (` ?`), and repeats count once. The fix is also refused when a
  `(+N more)` count does not read as a number. Every observed case GREW in count, so they stay
  `[FIXABLE]`. Guards in the same script, each RED before its change: `CASE-HIDDEN-LOSS`,
  `CASE-PUSHED-OUT`, `CASE-STORE-ORDER` (an unverified caller hidden by the store-order cap) and
  `CASE-CONFIDENCE` (a ` ?` that differs only in confidence).
- **A dead store removed in `TFindUnitRefactoring.Build`** (`DRagLint.Refactor.TextEdit.pas`,
  H2077 / lint `overwrite-before-read`). No behaviour change.

### Tests

- **The legacy fixtures T35/T37/T38/T39/T41 build private databases.** They read the shared
  `tests\fixtures\t14.sqlite`, built only "if not exist", while `T14_impact.bat`
  (`run_doctests_v021.ps1`) deletes and rebuilds that same file; the two runners run in parallel in
  a battery, so a fixture could read a half-built or deleted DB (T41 "DUnitX scaffold missing" under
  `-Jobs 4`, green alone). Each now builds its own `t<NN>.sqlite` fresh from the same `Calls.pas`;
  assertions are unchanged, and each run also deletes that DB's `-wal`/`-shm` sidecars.

### Docs

- **INSTALL.md is a full installation guide:** Requirements, unpack and verify, the manifest, your
  first project index, Charts, Troubleshooting and Uninstall, alongside the existing sections 1-6.
  The commands were checked against this engine in a staged release folder, except `shutdown` /
  `shutdown --dry-run`, `Ask-Report.ps1`, `index --all --only Library --platform win64` and the
  registering forms of `Register-DragLintProtocol.ps1` (only `-DryRun` / `-Unregister -DryRun` ran),
  whose text comes from `--help` and the scripts' parameters. The archive listing follows
  `build\pack-lint-release.ps1`, and the Win32 archive is recorded as a known issue.
- **`--help` banner:** the `info` verdict list now includes `index-newer` (the code emits it), and
  `--rebuild` is listed on the `index --project` / `index --all` usage lines.

### Known issues

- ~~**`index --project <X.dpr>` with no `--db` can write into a SIBLING project's database** in the
  same folder and evict its rows (the folder-matched lookup is used for a write).~~ **Fixed in
  1.20.4-alpha** (see above).
  `docs\INBOX-2026-09-29-engine-index-project-without-db-writes-sibling-db.md`.
- Entries hidden inside a stored `(+N more)` window are checked only by COUNT, never by identity.
  If a hidden entry left while at least as many others joined (the total did not shrink beyond the
  proven drops), `--fix` still offers the rewrite and the hidden entry is removed. `dl:shared` (an
  uncapped render, whole lists on both sides) is the cure for a block written by several indexes.

## v1.20.2-alpha -- 2026-09-29

PATCH: a source-destroying autofix defect fixed, the plugin's click path hardened, charts merged.
Only `DRAGLINT_VERSION` moves; extractor 1.20.0-alpha, resolver 1.11.0-alpha and schema v23 are
unchanged -- no index needs a re-parse or a re-resolve.

### Fixed

- **`lint-all --fix --apply` for doc-drift DELETED overload declarations.** The fixer walked symbol
  rows but re-read and re-wrote each one BY NAME (`TDocumenter.ExistingDocFor` / `BuildFor` take a
  qualified name and use the first row). Two overloads share a name, so both rows planned a
  delete+insert over overload 1's doc span; the second delete ran past the block and removed
  overload 1's declaration line. Measured on the convrules-editor: 9 declarations lost
  (`TEngineAdapter` x6, `ConvRules.Usage` x3), sibling doc blocks merged, and the preview gave no
  hint. The checker had the same by-name read, so an overload's block was graded against the first
  overload's doc; the missing-doc fixer inserted docs above the first overload for the same reason.
  All three now work on the row (`ExistingDocForSymbol`, `BuildForSymbol`). **The defect predates
  1.20.1** (public overloads were exposed); 1.20.1's wider doc-drift scope exposed more of them.
  Second layer: `TTextEditApplier.Apply` now refuses a file's edits whole when two deletes overlap
  -- never a valid plan -- and says so on stderr, leaving the file as found. Replayed on the
  convrules-editor at 689f627e: 326 edits across 16 files, zero non-`///` lines changed, and a
  second `--fix` has nothing left. Guards: `tests\autodoc\run_doc_drift_fix_overloads.ps1` (RED on
  1.20.1), `tests\refactor\TextEditTests.dpr` (duplicate pair and overlap refused, adjacent deletes
  still applied).

### Added

- **Charts** (merged from `feat/archify-ir`): 26 of the 27 catalogue questions answer one formal
  question about one selection with a chart drawn by Graphviz (`charts\src\New-DiagramArtifact.ps1`),
  or a text trace for `round-trip`; `charts\src\Ask-Report.ps1` asks any of them with no setup. Every
  row is a click-through link (`draglint://open?file=...&line=...`) into a running RAD Studio. See
  `docs\wiki\Charts-and-the-IDE.md`. Needs Graphviz 16.1.

### Security

- **The IDE plugin's open-in-IDE pipe opened any existing file it was sent.** `DoOpenInIDE` called
  `FileExists` on the path first -- for a UNC path that is itself a network logon from the IDE
  process, leaking the user's NTLM hash to the named server -- and then opened `.dproj`, `.dpk`,
  `.bpl` or anything else that existed. The path is now checked BEFORE any file-system access
  (`DragLint.Plugin.OpenSourcePath.IsOpenableSourcePath`): a local `X:\` path only, extension
  `.pas .dfm .dpr .inc .sql .fmx`, no streams, wildcards, device names, control characters or
  segments ending in a dot or space. The pipe also sets `PIPE_REJECT_REMOTE_CLIENTS`. Found by the
  charts session's review of the click path; the browser-side handler was hardened in the same way.
  Guard: `tests\fixtures\T66_open_source_path.dpr` (33 cases, run by
  `tests\run_legacy_cli_fixtures.ps1`).

### Docs

- The `ask-*.md` wiki pages and `Diagrams-and-Charts.md` led with `drag-lint ask`, a verb that does
  not exist; they now say it is planned and show the chart-pipeline command that runs today.

## v1.20.1-alpha -- 2026-09-28

PATCH: one rule default flipped by owner ruling, three false positives and one false negative fixed.
Only `DRAGLINT_VERSION` moves; extractor 1.20.0-alpha, resolver 1.11.0-alpha and schema v23 are
unchanged -- no index needs a re-parse or a re-resolve. 189 rules, now **159 on by default**.

### Changed

- **`discarded-effect-free-result` is ON by default** (owner ruling DEC-7). Measured 3/3 real on ORM3: the
  three `TAttrPlan.Describe;` statements that do nothing, a latent bug. Known caveat, unchanged: the rule
  does not consider virtual overrides, so a call dispatched to an override that has effects can still be
  reported. `--disable discarded-effect-free-result` or a config `"disabled"` entry still turns it off.
  Guard: `tests\lint-project\purity-rules\run_purity_rules.ps1` (a bare `lint-all` reports it once,
  `--disable` removes it, `query-name-with-effect` stays OFF).

### Fixed

- **doc-drift did not grade private and protected members, although `document` writes their blocks.**
  The batch writer (`document --unit/--project`, `document-all`) documents every interface-section symbol,
  so a form's private method gets a managed facts block. doc-drift also dropped private/protected
  members, so once such a method's callees changed its block went stale and nothing reported it:
  `TConvRulesForm.RefreshUnitList` kept a `Calls:` line naming a deleted routine through a whole review.
  The checker and its `--fix` now use the writer's own scope (interface section, any visibility).
  Implementation-section routines stay out, as before. **Expect new doc-drift findings on any
  autodocumented project**, almost all "managed facts block is out of date" and fixable with
  `lint-all --fix --apply`. Measured, old -> new: drag-lint 153 -> 205, ConvRulesEditor 69 -> 165,
  DataCopy 140 -> 199, YADF 42 -> 42. Guard: `tests\autodoc\run_doc_drift_private_member.ps1`.
- **`unused-parameter` fired on COM/OS interface implementations.** A method with an explicit
  `stdcall`, `safecall`, `cdecl` or `winapi` convention (`IDropTarget.DragEnter`, an `EnumWindows`
  callback) has a signature fixed from outside, but the contract exemption only knew
  `virtual`/`override`/`dynamic`/`message`/`abstract`, and an interface implementation needs neither.
  Guard: `tests\lint\unused-parameter-callconv.pas` (a plain method in the same class still fires).
- **`default-encoding-io` fired on binary `LoadFromFile`/`SaveToFile`** -- `TdxPDFViewer`, `TPicture` --
  which have no `TEncoding` overload to recommend. The rule matched the method NAME only. It now stays
  quiet when the receiver (`X.` or `Self.X.`) is a field, variable or parameter declared in the same file
  with a type whose name does not contain `string`. Unknown receivers (`Memo.Lines`, `TFile`) still fire.
  Known blind spot: a `TStringList` descendant whose type name lacks "string" is taken as binary. The
  rule is still OFF by default. Guard: `tests\lint\default-encoding-io.pas` lines 106-118.
- **`sql-injection-concat` fired on UI prose** --
  `Format('Delete %d unit rule(s) and dismiss %d unit(s)?' + sLineBreak + ...)`. "Delete" satisfied the
  verb anchor and the bare `(` in "rule(s)" satisfied the clause test. The bare `(` arm is replaced by the
  keywords it stood in for, ` into ` and ` values` (so `VALUES(` still counts). Guards:
  `tests\lint\sql-injection-concat-prose.pas`, plus two INSERT positive controls in
  `tests\lint\sql-injection-concat.pas`.

## v1.20.0-alpha -- 2026-09-28

MINOR: resolver batch. `DRAGLINT_RESOLVER_VERSION` 1.10.0-alpha -> **1.11.0-alpha** (every index owes a
re-RESOLVE, not a re-parse: `index --all --resolve-only`, measured ~1 min per ORM3 project DB).
Extractor 1.20.0-alpha and schema v23 unchanged. ONE new rule, OFF by default (189).

### Added

- **`cycle-participant-unit`** (project-wide, info, OFF by default) -- the PER-UNIT view of `circular-uses`
  (NR-C1). `circular-uses` reports one finding per cycle, anchored at its alphabetically-first unit, so a
  per-file `lint` of any other member said nothing about the cycle it is in. This puts one finding on each
  member's `unit` line, names the group, says whether it is coupled through an interface or
  implementation-only, and points at `cycles --plan`. A projection of the same Tarjan pass, so the two rules
  cannot disagree. Opt in with `--rule cycle-participant-unit` or `"enabled"`. Guard:
  `tests\autotest\run_cycle_participant_unit.ps1` (unit-line anchor, a bystander unit, the non-anchor member's
  per-file view, implementation-only, agreement with circular-uses, OFF by default).

- **`project-facts --dproj <X.dproj> [--platform] [--config] [--db] [--json]`** -- what a project's BUILD
  does (owner ruling 2026-09-16, C9 / FIX-6). For one platform + config: every define that is ON and which
  group (`Base`, `Base_<Platform>`, `Cfg_N`, `Cfg_N_<Platform>`), option set or built-in turns it on;
  every `<Import>`; the exe/dcu output paths; the runtime packages; and a notice when a post-processor
  (EurekaLog, madExcept) is compiled in but no import brings in its build step. `--db` adds the units whose
  uses name that tool. Acceptance, on DataCopy Win64 Release: EUREKALOG/EUREKALOG_VER7 ON from `Base`, no
  EurekaLog import (notice), 6 references (`ExceptionLog7` in 4 units, `EBase`, `ECore`). A report verb: no
  index needed, none written; `src\project\DRagLint.Project.Facts.pas` reads the file itself (the
  define-profile unit is on the extractor-hashed surface). Guard: `tests\autotest\run_project_facts.ps1`
  (32 checks; a mutant that ignores an option set's condition is caught).

### Fixed

- **A call on a unit-level var, or on a field the enclosing routine's own rung could not see, now binds**
  (RB-1, charts `receiver-typed-calls`). `GDatasetsDef.GetTable(...)` and
  `GBroadcastServer.PushTableChanged(...)` on ORM3 SERVER were `call` refs with no target and no
  call_edges row: the receiver typer knew locals, parameters, the enclosing class's OWN fields and
  properties, casts and type names, and never a unit-level `var` -- nor a field reached from a nested
  routine, where the "enclosing class" it asked was the outer routine. Its last identifier rung now uses
  the same scope walk the `with` scope types through: the class chain, then exactly one visible
  unit-level var (own unit, or a used unit's interface; two -> nothing), and only then the name as a type.
  Measured A/B on copies re-resolved with this build: ORM3 SERVER **+42 bindings** (all 9 sites charts
  named; call_edges 28,691 -> 28,729), ORM3 CLIENT **+184** (`MyFolder`, `dmStyles`, `MyStation`, form
  globals; 23,788 -> 23,895) -- **0 bindings lost or moved on either**; also DataCopy +56 (interface-typed
  fields reached from nested routines) and YADF 0, again 0 lost or moved. Guard:
  `tests\callresolve\run_unit_var_receiver_bind.ps1` (4 binds, a unit-qualified control, 3 negatives: a
  shadowing local of an unindexed type, a name two used units export, and RB-4 below).
- **A unit-level var spelled like a unit shadows the unit for a qualified call** (RB-4). The unit rungs'
  shadow gate checked locals, the class chain and `with` targets but not unit-level values, so with a
  var `uLib` of a type the index cannot see, `uLib.Go` bound to unit uLib's routine. It now declines.
- **`enum-shadow-set: WARNING` only when something depends on it** (FIX-4). The shadow set is read by the
  same query the resolver's map is built from, so an empty set is a fact about the index. It was a
  WARNING telling the reader to reindex on three sections that bound nothing; it is now an informational
  line there, and still a WARNING (with the count) when enum reads were bound under it.
- **A write to a unit-level var spelled through its unit is a global write in the purity verdict** (FIX-3,
  part 1). `uVars.GFlag := True` binds (D22) as a member write whose receiver is a unit, which the purity
  stage could not classify, so the routine scored `?` (unknown) while `GFlag := True` scored `g`. Both now
  score `g`. Guard: `tests\autotest\run_purity_unit_qualified_write.ps1` (bare spelling, a qualified READ and
  a local object's member write are the controls). Part 2 of FIX-3 -- a call through a procedural-type
  variable read as a bare value -- is not in this release.
- **`lint --stand-in-for` no longer leaks a directory per process** (TH-2). The stand-in copy lives in
  `%TEMP%\drag-lint-standin-<pid>`, per-process by design, and nothing removed it: 303 of them had piled up
  on the owner's box. The engine now deletes its own at exit and, on first use, sweeps directories whose
  owning process no longer exists (a live process of any user keeps its directory). Guard:
  `tests\autotest\run_lint_stand_in_for.ps1` B8/B9, run against a private temp root with a live-owner
  control.
- **Legacy `rename --qname` exits 2 for a missing database** (TH-4), like every other verb and its own
  `--kind symbol` path; it said 1, the "ran and failed" code. Guard: `run_rename_missing_db_exit.ps1`.
- `function-result-not-set`'s own-name result assignment (D21) is now pinned for a generic free function
  `F<T>` (it already worked; the fixture had no case).

### Not changed, measured for a ruling

- **Bare reads of the enclosing class's own FIELDS stay unbound** (RB-2, charts `in-class-field-reads`).
  That decline is by design and pinned by two guards (`run_with_scope_bind.ps1` OWN-FIELD,
  `run_parenless_call_bind.ps1` NEG-FIELD: "binding it is a separate decision"). The cost of lifting it,
  counted by this batch's own decline counters: **31,417** reads on ORM3 SERVER and **21,137** on CLIENT
  would each gain a `member_accesses` row.

## v1.19.2-alpha -- 2026-09-28

PATCH: five backlog defects from `docs\BACKLOG-TRIAGE-2026-09-28.md` (FIX-1, FIX-2, FIX-5, TH-3) and two
test/hygiene items (TH-1, TH-5, FIX-9). Only `DRAGLINT_VERSION` moves; extractor 1.20.0-alpha, resolver
1.10.0-alpha and schema v23 are unchanged -- no index needs a re-parse or a re-resolve. No new rules (188).

### Fixed

- **`context` listed one call site twice and said it was written by `v0.18`.** A class-method call such as
  `TLintConfigWriter.SaveToFile(CP, Cfg)` indexes a bound `call` AND an unbound `member-access` on the same
  span, and the kind-blind caller lookup returned both, so the bundle printed `## Callers (2)` for one site
  (while `find-callers` said one) and spent the caller cap on repeats. Callers are now deduplicated on
  (file, line, col) before the cap. The header names the running engine instead of the release that added
  the bundle. Guard: `tests\autotest\run_context_callers_dedup_and_version.ps1` (one site -> 1, two sites
  -> 2, the cap still applies).
- **A `Used in units:` entry spelled like a file extension -- `DRagLint.Parser.DFM` -- was read as a
  foreign unit.** `EntryUnitKey` stripped `.pas`/`.dpr`/`.dfm` from every entry, keying that one
  `draglint.parser`, which no closure holds. An unshared block then entered the project-tag regime, and a
  STALE entry naming that (indexed) unit was preserved forever instead of reaped. The extension is now
  dropped only from a file form (`(file.pas)` or a path). Guard:
  `tests\autotest\run_doc_unit_name_extension_segment.ps1`, with a control that a `.DFM`-named unit NOT in
  the closure is still preserved.
- **The resolver-staleness advice named `index <dir> --db <db>` for a PROJECT database** -- the form the
  house rules forbid there (a folder walk widens a project DB into a folder DB). The stderr note and
  `info --json`'s `remedy` now say `index --project <file.dproj> --db "<path>" [--resolve-only]` for a
  project DB and keep `index <dir>` for a library one, with the real DB path; `--help` lists the project
  form beside the `<dir>` one. Guard: `tests\autotest\run_resolver_advice_names_project_form.ps1` (the
  advised command also runs and clears the verdict).
- **A section that stopped naming one project kept that project's `project_tag`.** `index --all` stamps
  the tag from a one-root closure section but only SKIPPED the stamp for a multi-root or folder section,
  so a DB stamped when its section had one root carried that name after it grew a second, and every doc
  fact written through it claimed the old project. Both index paths now clear the key when their scope
  names no single project. Guard: `tests\autotest\run_index_all_project_tag_stamp.ps1` -- also the first
  test of the `index --all` stamp itself.

### Tests and hygiene

- **`SharedCache=False` is pinned** (ruling R22; the source said "UNPINNED by any test"):
  `tests\SharedCachePinTests.dpr` via `run_sharedcache_private_pin.ps1` inserts through a second in-process
  writer while a reader cursor on `files` is mid-step. It carries its own control (the same shape with
  `SharedCache=True` must fail) and was proven RED against the production code by flipping the parameter
  ("database table is locked: files").
- **drag-lint's own `.dpr`/`.dproj` list five units the closure already compiled** (`reconcile-project
  --apply`): `Analysis.LintTree`, `Analysis.SurfaceFingerprint`, `Analysis.SurfaceAdapters`,
  `Project.Members`, `Project.Coherence`. `files=` is unchanged (134): the closure reached them through
  `uses`. `DRagLint.Convert.Backup` is reported STALE (listed, used by nothing) and left for its owner.
- Seven legacy findings beside earlier hunks in `DRagLint.CLI.pas` fixed (two constant `IfThen` calls, five
  multi-statement lines).

## v1.19.1-alpha -- 2026-09-28

PATCH: two converter asks, the circular-dependency examples made trustworthy, and two tests that pinned
the old behaviour. Only `DRAGLINT_VERSION` moves; extractor 1.20.0-alpha, resolver 1.10.0-alpha and schema
v23 are unchanged -- no index needs a re-parse or a re-resolve. No new rules (188).

### Added

- **`query --kind <k> --all` lists EVERY symbol of one kind** -- no name, no doc clause, no row cap
  (converter INBOX 2026-09-24 #1). The convrules-editor unit picker needed "every unit in DB X" and used
  `query find --no-docs --kind unit`, which is a FILTER (undocumented symbols only): it listed 2,103 of 5,646
  library units. `--help`, README and AI-USAGE now also say, beside `query find`, that `--no-docs` is a
  filter. `--all` is the existing global flag. Guard: `tests\autotest\run_query_list_kind.ps1` (250 units,
  one documented -- more than `sql`'s 200-row default, and not the `--no-docs` filter).
- **`tests\autotest\run_cycle_examples_fresh.ps1`** -- every circular-dependency example is regenerated from
  and checked against the current engine: `circular-demo\CYCLE-REPORT.md` and
  `docs\examples\circular-uses-demo\REPORT.md` block-for-block (`dl:verbatim-cycles` markers), the README,
  wiki and example-README excerpts line-for-line (`dl:excerpt-cycles`). `-Update` rewrites the verbatim
  blocks. Paths are shown relative to the directory each doc's commands run from.

### Fixed

- **`object-leak` no longer reports `TButton.Create(Self)` on a store-free lint** (converter INBOX
  2026-09-24 #2). Without a store nothing can prove the type is a `TComponent`, so the ownership check
  always said "no transfer"; `ConvRules.RuleChooser.pas` gave 3 findings without `--db` and 0 with it. Now,
  store-free, a first constructor argument of exactly `Self` / `Application` / `Owner` / `AOwner` is the
  owner idiom and transfers ownership. `Create(nil)`, `Create(<other variable>)` and a parameterless
  `Create` stay leak-checked; with a store the precise `TComponent` check is unchanged. Guard:
  `tests\autotest\run_object_leak_owner_arg_no_store.ps1` (4 suppressed, 3 still reported).
- **The circular-dependency examples were stale.** `circular-demo\CYCLE-REPORT.md` -- the "full report" the
  wiki and README link to, and the file to hand to a model -- dated from 2026-08-17, before the playbook
  rewrite (`70e41bed`); it was the report shape Haiku FAILED on. The README even said so. The uses-demo
  `REPORT.md` lacked the CRLF instruction added by `f144a55c`. Both are regenerated; the README and wiki
  excerpts now quote only verbatim engine lines. Haiku re-ran the followability test against engine
  1.19.0-alpha with the regenerated report: PASSED 4/4 again (0 errors, identical program output, the
  predicted `cycles` output byte-for-byte, only the named files touched).
- **Two tests pinned the old behaviour.** `run_self_field_refs.ps1` required `Self.client :=` to be a READ;
  it now requires both use sites with their true kinds (one write, one read). `run_index_never_downgrades_
  resolver.ps1`'s lexical trap could not be built for a two-digit minor (resolver 1.10.0-alpha); it now
  uses the mirror trap (numerically older, lexically newer -- must be re-derived, not refused) when the
  first cannot exist.

## v1.19.0-alpha -- 2026-09-28

MINOR: extractor batch (owner-scheduled). `DRAGLINT_EXTRACTOR_VERSION` 1.19.0-alpha -> **1.20.0-alpha**
(every index re-parses) and `DRAGLINT_RESOLVER_VERSION` 1.9.0-alpha -> **1.10.0-alpha** (rides the same
re-parse). Schema v23 unchanged. No new rules (188).

### Fixed

- **`Self.FField := X` is indexed as a WRITE** (was a READ). The extractor's ref-gap D branch emitted the
  member of every `Self.X` as `read`, whichever side of `:=` it sat on, and the `assignment` case only
  emitted `write` for a bare-identifier left side -- so `find-callers --resolved` listed a writer as a
  reader and charts' who-writes under-reported. The `assignment` case now emits the `Self` read and the
  member WRITE itself and does not walk that left side again. `Result := Self.FFlag` stays a read;
  `Self.FItems[0] := v` keeps whatever the bare `FItems[0] := v` form gets.
- **An explicit `Self.X` write binds the MEMBER, not a same-named local** (resolver). `ResolveWriteRef`
  had no receiver handling, so `Self.FFlag := FFlag` inside a routine with a local `FFlag` bound the
  local. It now binds on the enclosing class chain and skips the with and lexical rungs -- the rule
  `ResolveBareMemberRead` already applied to `Self.X` reads. Guard:
  `tests\callresolve\run_self_qualified_write.ps1` (every "is a write" check has a "still a read" twin).
- **A `sql_column` symbol sits on its own identifier.** `ParseColumnList` positioned a column on the
  character just past the preceding comma -- the newline before a column written on its own line -- so
  every such column was recorded ONE LINE EARLY (MS1.SQL `FOLDERCOUNT."TABLE"` at 3847 for 3848). A
  column on the `CREATE` line was already right and is the guard's control. Guard:
  `tests\autotest\run_sql_column_position.ps1`. Charts' gate pins the old 3847 and will move.

## v1.18.1-alpha -- 2026-09-28

PATCH: `concat-in-loop` precision with a store present. Extractor 1.19.0-alpha, resolver 1.9.0-alpha
and schema v23 are UNCHANGED -- no index needs a re-parse or a re-resolve. No new rules (188).

### Fixed (only DRAGLINT_VERSION moves)

- **`concat-in-loop` stops reporting a target that is PROVEN not to be a string (R11).** The rule is
  a tree-sitter query and cannot see a type, so `Total := Total + Count` (Integer), `Sum := Sum + D`
  (Double), `Arr := Arr + Other` (`TArray<...>`) and `Result := Result + N` in an Integer function
  all fired with advice ("use TStringList or string.Join") that is nonsense for them -- ~13 of 146
  findings on this repo. With a store present, `lint`, `lint-all` and the LSP now pass the .scm
  findings through ONE filter, `TAstChecker.DropNonStringConcat`: a target (var, param, field or
  inline `var X: T`) whose declared type is a
  float / ordinal / boolean / enum / pointer (store category) or a dynamic array / set (type text)
  is dropped. An UNKNOWN or AMBIGUOUS type, and a record / class / interface target (an overloaded
  Add can concatenate), KEEP the finding, so recall on real string accumulation is unchanged.
  Without a store nothing changes. The per-file declaration collector moved out of `CheckTypeAware`
  into the shared `CollectDeclTypes` so both read a type the same way (behaviour unchanged).
  Guard: `tests\autotest\run_concat_in_loop_type_aware.ps1` (33 checks, all three surfaces, a
  "MUST fire" twin for every "must NOT fire" case).

## v1.18.0-alpha -- 2026-09-24

MINOR: follow-up defects D20-D31. `DRAGLINT_RESOLVER_VERSION` moves 1.8.0-alpha -> 1.9.0-alpha
(D22; derived rows only -- remedy `index --all --resolve-only`). Extractor 1.19.0-alpha and schema
v23 are UNCHANGED -- no index needs a re-parse. No new rules (188).

### Fixed (follow-ups D26, D29 -- no version constant moves)

- **D26 -- the `dl:shared` reader no longer mistakes PROSE for the marker.** The header scanner
  accepted the tag anywhere inside a header comment, so a brace header that merely described the
  marker ("the unit is marked `dl:shared`, the entry ...") made `Doc.SharedFacts.pas` and
  `Lint.SharedUnit.pas` itself read as shared -- with sentence fragments as the "projects" -- and
  every consumer (`Doc.Facts.UnitIsShared`, `SharedFacts.Participates`,
  `CollectDependentProjectNotRecompiled`, `RegenerationDropsUnvouchable`) treated them as shared
  (uncapped inbound lists, staleness rule, tag regime). The marker must now be the FIRST TOKEN of
  its comment (`// dl:shared A, B`, `{ dl:shared A, B }`, `(* dl:shared A *)`, blanks and line
  breaks before it allowed); a `//` inside a line comment is comment text, not a new comment, so
  `// see // dl:shared below` is prose. The writer changed to match: when the unit line already ends in
  a `// note`, the marker LEADS that comment (`// dl:shared P // note`) and the project list ends at the
  next `//`. The pre-D26 writer's `// note // dl:shared A` shape now reads as NOT shared (0 of the 8
  real markers across all 35 configured DBs has it).
  Only those two units in this repo change answer; `TSharedUnit`'s own facts block re-capped its
  inbound list accordingly. Guard: `tests\autotest\run_shared_unit_marker.ps1` (36 checks).
- **D29 -- `allow`'s re-hash takes the REVIEWED stamp's separator with it.** Stripping the stale
  stamp consumed `;` `,` `.` after the date only, so `-- REVIEWED 2026-09-23: reason` re-hashed to
  `-- : reason` (seen live on `CLI.pas:612`). It now takes ONE adjacent separator: after the stamp
  (`;` `,` `.` `:` or a ` -` / ` --` token), else before it (`,` `;` `:`), so
  `reason, REVIEWED 2026-09-23` comes back `reason`. A reason without a stamp is untouched.
  Guard: `tests\reviewmarker\run_allow_command.ps1` L3b, which also gained a `-Exe` parameter
  (it hard-coded the deployed engine, so a branch build could not be measured before a deploy).

### Changed (batch C of the D20-D30 follow-ups; no version constant moves)

- **D25 -- the "WAL cannot be opened read-only" claim was measured and is false; readers still
  do NOT open SQLITE_OPEN_READONLY, because a read-only LAST closer cannot checkpoint.** Three
  comments (`TSQLiteSymbolStore.Connect`, `DbContainsFile`, the
  library open in `Lint.ProjectChecks`) said a read-only open of a WAL index fails "disk I/O error"
  for want of write access to the `-shm`. A throwaway FireDAC probe (SQLite `sqlite_version()` =
  **3.45.3**) against a copy of the self index, `SELECT COUNT(*) FROM symbols`, header bytes 18/19
  read before and after:

  | case | A: `OpenMode=ReadOnly` only (FireDAC defaults) | D: + `LockingMode=Normal` | E: + header `JournalMode` | B: ReadOnly + Normal + header mode + busy + `query_only` (NEW) | C: old `ConnectReadOnly` (read-write open + `query_only`) |
  |---|---|---|---|---|---|
  | 1 WAL, cleanly closed, no `-wal`/`-shm` | disk I/O error | disk I/O error | OK | OK, hdr 2 -> 2 | OK, hdr 2 -> 2 |
  | 2 WAL, other connection holds `BEGIN IMMEDIATE` + uncommitted write | disk I/O error | disk I/O error | OK | OK, hdr 2 -> 2 | OK, hdr 2 -> 2 |
  | 3 WAL, `-shm` marked read-only beside a live writer | disk I/O error | disk I/O error | OK | OK, hdr 2 -> 2 | OK, hdr 2 -> 2 |
  | 4 rollback journal (byte 18 = 1) | OK, hdr 1 -> 1 | OK | OK | OK, hdr 1 -> 1 | OK, hdr 1 -> 1 |

  The error is FireDAC's connect-time `PRAGMA journal_mode = DELETE` (its default) on a read-only
  WAL handle -- E (naming WAL) passes where D (Normal locking alone) fails. Every write attempt
  after connect was refused under B and C. Case 3 passes on Windows with a writer holding the
  `-shm`; the no-writer read-only-`-shm` case was not measured and is the documented limit.
  **Decision, as shipped and then corrected before release (controller ruling R21):** B was first
  adopted (`OpenMode=ReadOnly`), and the full battery turned red on what the probe never measured --
  the CLOSE. A read-only connection that closes LAST can neither checkpoint the WAL nor delete the
  `-wal`/`-shm`: every read verb on a cleanly closed index, and every graceful `drag-lint shutdown`
  of an LSP engine, left both files beside it (`run_control_channel_guard.ps1` S5 / F1-4; 1.17.0
  green, the batch C engine red), and -- worse -- committed pages a writer left in the `-wal` (a
  killed indexer, a writer that closed while a reader was open) stayed OUTSIDE the main file until
  the next writer, so copying `X.sqlite` alone, the standard practice here, silently lost them.
  `ConnectReadOnly` is therefore C again -- a read-write open under `query_only` -- with
  `OpenMode=ReadWrite` so a missing file still raises instead of being created, and it KEEPS the
  parts of D24/D25 that fixed real defects: `SharedCache=False`, `LockingMode=Normal`, the
  header-derived journal mode and the pre-connect busy timeout. `query_only` refuses statements,
  not the pager's close-time checkpoint, so the last reader to close folds the WAL into the main
  file and removes both sidecars. Guard: `tests\autotest\run_readonly_verbs.ps1` (no `-wal`/`-shm`
  after any read verb; a writer that died with a row only in its `-wal` -> after one read verb the
  main file ALONE holds the row, with the positive control that it did not before). The two probe
  connections used `SharedCache=False`: FireDAC's default shared cache made same-process
  connections share one pager and gave "database schema is locked" / a header rewrite that no
  cross-process reader would see. That shared cache is also live in drag-lint itself (FireDAC's static
  SQLite enables it process-wide), so `ConnectReadOnly` and `ConnectWriter` both set
  `SharedCache=False`: while readers were `SQLITE_OPEN_READONLY`, a writer opened beside a live
  reader joined its read-only cache, and `document --project --apply --reindex` died "attempt to
  write a readonly database" (exit 3) after writing the source.
  `tests\autotest\run_readonly_then_writer_same_process.ps1` is the regression check for that verb,
  but with readers read-write again it can no longer fail on this param. `SharedCache=False` is
  kept deliberately (ruling R22): a shared cache puts in-process connections on one pager, with
  table-level `SQLITE_LOCKED` that the busy timeout does not retry (the probe's "schema is locked")
  and pragmas leaking between connections. It is currently UNPINNED by any test; a pinning test
  is on the triage list.
- **D24 -- one writer open, and five read verbs stop writing the index.** New
  `DRagLint.Storage.FileMembership.ConnectWriter` (Normal locking, synchronous NORMAL, journal mode
  WAL, a private cache, and the busy timeout armed before the connect) is now the only way an index
  is opened for writing: `TSQLiteSymbolStore.Connect`'s write path, `import-log`, and
  `migrate-dbs`'s checkpoint probe. `import-log` and `migrate-dbs --apply`
  used FireDAC's defaults (`LockingMode=Exclusive`, `journal_mode = DELETE`) and turned a WAL index
  into a rollback journal (header byte 18: 2 -> 1, measured on a copy of the self index and on the
  migrate fixture); both now keep it WAL. `migrate-dbs`'s post-move row count and its
  `DbLooksHealthy` reconcile probe open with `ConnectReadOnly`. `lint-all`, `lint-project`,
  `rename --kind symbol` (and the legacy `--qname` form), `safe-delete` and `exceptions-sync` opened
  the store writable and ran `Migrate`, whose stamp rewrote pages 2-3 of a copy of the self index on
  every `lint-all` (md5 moved; every table hashed identical); they now use `OpenReadOnlyStore`, so a
  stale schema gets the actionable message and exit 2 instead of a silent migration.
  `reconcile-project` and the genuine writers (`index`, `refresh-findings`, `compile-check`,
  `fb-snapshot`, `purge-locals`) stay writable. The writer REQUESTS WAL (ruling R16), so an index an
  older engine flipped to a rollback journal is converted back by its next write (an incremental
  `index` included); readers keep naming the header's own mode, because a reader must never convert.
  Guard: `tests\autotest\run_readonly_verbs.ps1`
  (md5 + trigger count + byte 18 per verb, `import-log` and `migrate-dbs` stay WAL, a real `index`
  run as the positive control); `run_migrate_site_guard.ps1`'s exemption list loses the five verbs.
- **D27 -- the `[Project]` doc tag is a stored fact of the index, not its file name.** `index
  --project` and `index --all` (single-root closure sections) now stamp `schema_meta.project_tag`
  with the project file's sanitized base name, beside `scan_type`. New `ProjectTagFor` resolves the
  tag -- explicit `--project` base name, else the stored `project_tag`, else the DB base name
  (today's behaviour, so an index built before this is unchanged until its next project index run);
  `''` with more than one `--db`. `document` (all forms), `document-all`, `doc-drift`, `lint` (its
  doc rules), `lint-all` and `lint-project` apply it once their primary store is open. Measured: a
  copy of ProjA's index named `not-the-project-name.sqlite` used to report doc-drift on every
  `[ProjA]` entry and rewrite them `[not-the-project-name,ProjA]`; it now sees no drift and writes
  nothing. `--help` and `docs\AI-USAGE.md` say "the project's name, recorded in the index".
- **D28 -- `Covered by:` joins the tagged regime.** It is the fourth `INBOUND_LABELS` entry
  (`Doc.ProjectTags`), so its entries are `[Proj]`-tagged, a project reaps only its own, and an
  untagged legacy entry is kept while this index cannot see its unit. The whole-label special case
  (`UNVOUCHABLE_LABELS`, the writer's carry-over, `LabelContent`, `WithoutParaLabel`) is deleted.
  An entry has no `(file.pas)` part and may end ` (unverified)`: `EntryKey`, `EntryUnitKey` and
  `UnitVouchable` strip that marker (new `WithoutConfidence`) so it is neither identity nor a unit.
  Two consequential fixes: a label re-inserted because the fresh render lacks it goes back after its
  surviving stored predecessor, wrapped in `<para>` (it used to go to the top, unwrapped -- with
  `Covered by:` rendered below the other facts, two projects rewrote the block on alternate runs);
  and a block with a duplicated inbound label that this project renders nothing for and that holds
  foreign entries gets the empty-render forgiveness before the byte-compare fallback. Known limits:
  a `Covered by:` over 5 tests still renders a capped `(+N more)` window (the cap lives in
  `Doc.SymbolFacts`, on the extractor surface), which is not merged; a stored `Covered by:` window
  now reports drift once and is rewritten on its visible entries, like the other labels. Guard:
  `tests\autodoc\run_doc_project_tags.ps1` sections 5 (D28) and 6 (D27).
- **D30 -- a `dl:ok duplicate-code` marker on EITHER end of a clone pair reviews it.** `lint
  <file>` pairs a clone's tokens with a copy inside that file; `lint-all` with the longest copy in
  the corpus, anchored at the greater (file, line) -- so the same tokens could be the anchor in one
  scope and the partner in the other, and a line-bound marker was "unused" in one of them (measured
  on the self index: `AstChecks.pas:6021` reviewed per file, `review-marker-unused` in `lint-all`,
  with the finding back at `Parser.Delphi13.pas:98`). `TLintFinding` gains `RelatedFile` /
  `RelatedLine` (the partner; filled by `EmitPair`, zero elsewhere, not in `--json`/LSP), and
  `ApplyLineMarkers` honours a marker on the partner line too: verified against the partner's own
  hash window, accounted whichever end suppresses, a stale partner hash reported as
  `review-marker-stale` on that line. On the self index the 6021 marker is now used in both scopes
  and the `Parser.Delphi13.pas:98` / `AstChecks.pas:6021` finding is suppressed. Guard:
  `tests\autotest\run_duplicate_code_marker_either_end.ps1`.


### Fixed (read side only -- no resolver or extractor bump, no re-resolve)

- **D31 -- `query find-callers --resolved` reports bound WRITE refs, with mode `write`.** Resolver
  1.8.0 (D13) binds a bare write (`FFlag := True`) identity-only -- no `call_edges` row, no
  `member_accesses` row -- and `FindResolvedCallers`' bound-usage arm admitted only `read` /
  `member-access` refs, so a bound write was reported by no arm (charts `who-writes` stated a false
  "no write sites"). The arm now admits `write` and derives `mode` from the ref kind (owner ruling
  R7 kept: enum reads, incl. kind `member-access`, stay `read`). Measured on a copy of ORM3
  CLIENT: `FConnected` 602 read rows -> 602 read + 4 write. Autodoc: a writer that was listed
  `Used by: X ?` from the name bucket is now resolved and renders plain. Guard:
  `tests\callresolve\run_find_callers_reports_bound_writes.ps1`; `run_property_refs_resolve.ps1`
  now pins FCount's two bare writes as well as its two reads; `run_doc_leafname_localvar_collision.ps1`'s
  sanity check is scoped to the METHOD target (`--name Child` now also lists the five locals' writes).

### Added

- **Resolver 1.9.0-alpha -- UNIT-QUALIFIED vars and consts bind (D22).** `uStyles.SkipRefresh`
  -- a unit-level var or const named through its unit, read OR written (the extractor emits
  `uStyles.SkipRefresh := True` as a `member-access` ref, never a `write` ref) -- now binds to the
  declaration: rung 3d of `TCallResolver.ResolveOne`, the value twin of ENG-16's rung 4b and under
  the same gates (the receiver did not type, names exactly one unit, and no nearer local / parameter
  / class member / `with` target claims its first segment; interface section, or either section in
  the unit's own file; exactly one declaration or nothing). It is recorded the way a dotted
  field/property access is: `refs.symbol_id` AND a `member_accesses` row with its READ or WRITE
  mode (no accessor, no call edge), so `find-callers --resolved` reports `Unit.Var := X` as `write`
  (a const is always `read`); `call_edges` does not move. ORM3 CLIENT (resolve-only on a copy): 4
  unbound sites -> 0 (`uStyles.SkipRefresh`, `uAutoTest.AutoTest_ExtraScenarios`,
  `uPLANLIST.PlanEditFormHook` x2), `member_accesses` 13,630 -> 13,634 (4 `write`), effect-free
  routines unchanged (2,918; the purity stage now reads a bound unit-qualified READ as a plain global
  read, not an unbound member, and still flags a WRITE -- as `receiver not classified`). In
  `Storage.SQLite.pas` `ResolveCallTargets`: a new calls log line
  `unit-values: N unit-qualified var/const ref(s) bound (resolver and store agree)`, and these
  bindings are counted neither into `enum-values:` "qualified bound (Shape B)" (whose reconciliation
  would otherwise print a false WARNING) nor into the `edge(s)` total. The same gate now guards rung
  3c's `Unit.enumValue` branch: a local, or an undecidable `with` target, spelled like the unit no
  longer binds `Local.Value` to the unit's enum value; such declines are counted on the
  `enum-values:` line as `unit receiver declined (nearer value or with target) N` (CLIENT: 0 -- it
  has no qualified enum site, so 0 enum bindings moved). `DRAGLINT_RESOLVER_VERSION` 1.8.0-alpha ->
  1.9.0-alpha (derived rows only: remedy `index --all --resolve-only`); the C2.3 + IsStub
  reservation moves to 1.10.0-alpha. No extractor bump: of the changed files only `CallResolver.pas`
  is on the extractor guard's hashed surface (`Storage.SQLite.pas` is not), so its hash is re-pinned
  within 1.19.0-alpha. Guards: `tests\callresolve\run_unit_qualified_value_bind.ps1` (positive
  control: locals spelled like the unit -- typed, untyped, under an untypable `with` -- must not bind;
  read/write modes in `member_accesses` and `find-callers`), `run_enum_value_refs_bind.ps1` N5/N6.

### Fixed (lint rules -- no version constant moves)

- **D20 -- `concat-in-loop` fires inside `for X in Y do`.** The sidecar's `require_ancestor` listed
  `for`, `while`, `repeat` but not `foreach`, the grammar's for-in node, so a for-in accumulation
  never reported. Rules-only change (`rules\concat-in-loop.json`); the L6 reset predicate already
  knew `foreach`. Guard: `tests\autotest\run_concat_in_loop_for_in.ps1`.
- **D21 -- `function-result-not-set` accepts a METHOD assigning its own name.** The flow var table
  aliased the header's `name` text (`tfoo.bar`) to Result, so `Bar := 1` in `TFoo.Bar` was not a
  Result write and the rule warned on a correct method. It now also aliases the bare last segment
  with generic lists stripped (`TBox<T>.Get` -> `get`). Lint-side only. Guard:
  `tests\autotest\run_function_result_own_name_method.ps1`.

### Tests

- **D23 -- runner scratch folders are per run.** Runners picked their scratch folder by a fixed name
  (`C:\TEMP\draglint_<x>`, `Join-Path C:\TEMP 'draglint_<x>'`, `"$env:TEMP\drag-lint-<x>"`) and most
  wiped it at start, so two copies of one suite (two worktrees, or a battery beside a hand run)
  destroyed each other's fixtures -- measured: two `run_unit_qualified_call_bind.ps1` 1.5 s apart,
  the first died with "sql returned no JSON". 441 runners now suffix every such default with
  `-$PID` / `_$PID` (471 sites: 468 scripted, three by hand) and remove it in a `finally` on every exit
  path. New static guard `tests\autotest\run_scratch_dirs_are_per_run.ps1` fails on any
  draglint/drag-lint path under a temp root with no per-run component (positive control planted in
  its own scratch). The five runners held back because parallel batches owned them were converted
  before release (the last, `run_concat_in_loop_precision.ps1`, in a follow-up commit), so every
  runner is per run and the guard passes on the released tree (no allow-list, by design).

## v1.17.0-alpha -- 2026-09-23

### Fixed (extractor 1.18.0-alpha -> 1.19.0-alpha: every index re-parses once)

- **D18 -- `symbol_facts.sql_reads` now sees SQL built line by line.** Consecutive
  `<ds>.SQL.Add('...')` / `.CommandText.Add` (and `SelectSQL`/`InsertSQL`/`ModifySQL`/`DeleteSQL`/
  `RefreshSQL`) statements of one statement list are assembled per receiver, in order, and run through
  the same classify/extract pipeline as a single literal. Any other statement ends the run; a
  comment or directive between two Adds does not; a non-literal argument drops the run. Measured on
  ORM3 SERVER: routines with `sql_reads` 19 -> 112 (distinct tables 14 -> 104), `sql_writes`
  unchanged at 148, purity unchanged. Guard: `tests\autotest\run_sql_reads_multiline_add.ps1`.
- **D19 -- the SQL-script extractor keeps QUOTED identifiers.** `"ACTION"` / `"TABLE"` columns (and
  `CREATE TABLE "Name"`) are stored the Firebird way: quotes stripped, `""` unescaped, case verbatim
  (`docs\INDEX-SCHEMA.md`). Same routine: the table-constraint skip is now whole-word, so columns
  `UNIQUE_FLAG` / `CONSTRAINT_NAME` are no longer dropped. Measured on the 12 scripts of
  `drag-lint-sql.sqlite`: `sql_column` rows 3820 -> 3826 (MS1.SQL `IPCHART.ACTION`,
  `FOLDERCOUNT.TABLE`, 2x `UNIQUE_FLAG`, 2x `CONSTRAINT_NAME`). Guard:
  `tests\autotest\run_sql_quoted_identifiers.ps1`.
- **P1 -- Delphi 12+ multi-line string literals no longer break the parse.** The grammar's
  triple-quote token loses to its single-quote token when the body holds an odd number of
  apostrophes (and has no 5-quote form), failing the whole unit at 1:1; the directive lexer read a
  body line as code, so an IFDEF written in the text became live. `Preprocess` now runs
  `NeutralizeMultilineStrings` first (unconditionally): in the literal's body apostrophes,
  open-braces and the `(` of `(*` become spaces, a 5+-quote delimiter becomes `'''`. Byte length and
  every LF preserved. Not applied under `--no-preprocess`. The grammar fix proper belongs to
  tree-sitter-delphi13. Guard: `tests\preprocess\run_multiline_string.ps1`.

### Added

- **Resolver 1.8.0-alpha -- bare WRITES bind (D13).** A fifth calls-stage stream
  (`ResolveWriteRefs` -> `TCallResolver.ResolveWriteRef`) sets `refs.symbol_id` for a `write` ref
  (`X:= ...`) to the local, parameter, field, property, class var or unit-level var/const it
  assigns -- Delphi's scope order, certain or nothing, identity only (no call_edges /
  member_accesses row). Declines counted on a new `writes:` log line: `Result`, the function's own
  name, a `with` above the site, two equally near candidates, not found. ORM3 CLIENT: 0 -> 17,720 of
  32,909 write refs bound (10,481 `Result`, 4,417 `with`, 240 not found, 49 own-name, 2 ambiguous);
  the stream costs 30.5 s of a 331 s whole-DB calls stage there. Guard:
  `tests\callresolve\run_write_refs_bind.ps1` (12 positives, 5 negatives, log line, scoped unbind).
  **Merged with the `with`-scope work (D14) into the same 1.8.0-alpha:** the write stream now asks
  `WithScopeAt` at the write's position instead of declining every write below any `with` in the
  routine -- a with target's property/field binds, a name the fully typed target lacks falls through
  to the ordinary scopes, a write after a completed `with` binds normally, and only an untypable
  target (or one whose ancestry leaves the index) declines. Rung 4b likewise declines when the with
  scope may own the receiver's first segment (an untypable target's member spelled like a unit had
  bound to that unit's routine). Same CLIENT copy, merged build: 17,720 -> **21,916** write refs bound
  (with-scope declines 4,417 -> 215; +4,196 = 2,096 fields, 2,060 properties, 40 locals after a
  closed `with`; none of the 17,720 lost or moved); `call_edges` 23,784 (with-scope build) -> 23,790
  (+6, ENG-16); `member_accesses` 13,630 unchanged; effect-free 2,918; `assert-with-side-effect` 0.
  Guards: `run_write_refs_bind.ps1` (15 positives incl. W-WITH-MEMBER / W-WITH-FALLTHROUGH /
  W-AFTER-WITH, NEG-WITH-UNDECIDED), `run_unit_qualified_call_bind.ps1` (NEG-WITH-UNDECIDED).
- **Resolver 1.8.0-alpha -- unit-qualified free-routine calls bind (ENG-16).** Rung 4b of
  `ResolveOne`: `Pipes.Commands.DispatchCommand(...)`, `uHelp.DoIt` -- the receiver resolves to ONE
  unit and the routine is picked by arity among that unit's visible routines; a local/member spelled
  like the unit shadows it. ORM3 CLIENT: 6 unbound sites (5 calls + 1 parenless) -> 0. Guard:
  `tests\callresolve\run_unit_qualified_call_bind.ps1`.

- **Project tags on shared doc facts, and `doc-forget` to reap them (ENG-4).** On a block reconciled
  across projects (a `dl:shared` unit, or one holding facts the current index cannot see) each inbound
  entry carries the projects whose index rendered it: `Called from: [DataCopy,DataCopyTests]uX.Foo
  (uX.pas)`. The tag is the `--db` base name; a run adds/removes only its own tag and an entry goes
  when its set empties, so a caller deleted in project P now disappears on P's next run (the untagged
  union could never reap it). Untagged legacy entries keep the old rules; a wholly untagged line that
  has not changed is left byte-identical; once a line is tagged the other projects adopt their entries
  on their next run. New verb `doc-forget --scope <file|dir> (--project <Tag> [--rename <Tag>=<New>] |
  --untagged | --list-tags) [--apply|--no-backup]`, text-only. Guard:
  `tests\autodoc\run_doc_project_tags.ps1` (two fixture projects sharing one unit, 45 checks).
- **`document --migrate-pure`.** The explicit switch for the deferred purity-v1 migration (see Fixed).
- **`convert-validate` checks `G[I/N]` glyph expressions on `#link` (CV-4, the validate half of
  the glyph grammar).** `#link <ToPath> <- <FromPath> G[..] [: <Cast>]`: the expression is split off
  at the first ` G[` and kept verbatim (`TConversionRule.GlyphExpr`), so FromPath is the bare source
  property again. New pure unit `src\report\DRagLint.Convert.GlyphExpr.pas` (`ParseGlyphExpr`,
  `ValidateGlyphExpr`, `IsGlyphCountExpr`, `IsGlyphCountPropName`). Errors, with the rule line AND the
  column inside the expression, in parse-only mode too: malformed term, I < 1, N < 1, I > N, mixed
  denominators, two alternatives for one N, two denominator-less alternatives, `G[count]` not alone,
  and `G[count]` without exactly one image link from its FromPath in its `#convert` block. New
  `line N: warning:` output (exit code unchanged) for a straight `NumGlyphs` carry beside a G-link.
  `convert-apply`/`convert-reemit` REFUSE a G-linked book (exit 1) until CV-2 realises it, rather
  than carry the image whole. Not yet: the no-N-reader class error (needs CV-2's reader table).
  Guard: `tests\autotest\run_convert_glyph_expr.ps1` (38 checks). No extractor/resolver bump.
- **New rule `enum-read-inside-with` (bug-patterns, warning, ON by default).** A bare name inside a
  `with` body that is BOTH a member of a with-target (class with ancestry, or record) AND a read the
  index binds to an enum value. The compiler binds the member; the resolver records the enum value
  (risk R7, `docs\MEASURED-enum-value-refs-2026-09-23.md`). The message names both. It needs the
  same-named member and the index's own enum_value binding at that exact position, so the bare
  "enum read in a with-bearing routine" population stays silent. `with-hides-outer-symbol` did not
  already cover it (measured: silent on the positive fixture). Emitted from the same walk as
  `with-hides-outer-symbol`, sharing its with-target surfaces. Guard:
  `tests\autotest\run_enum_read_inside_with.ps1` (17 checks). 183 -> 184 rules.
- **`assert-with-side-effect`** (project-wide, warning, OFF by default) -- a resolved call inside
  `Assert(Cond[, Msg])` to a routine with a PROVEN effect (`symbol_facts.effect_free = 0` and a stored
  `effect_summary` carrying `g`, `h`, `s` or `p<k>`). Release builds compile `Assert` out, so the effect
  happens in Debug only. A summary that is only `?`, an unbound or ambiguous callee, and a same-line call
  outside the Assert never fire; the message carries the callee's summary and witness. OFF for the same
  reason as the two purity v2 rules: it needs a resolved index with the `purity` stage. Rule count
  184 -> 185 (132 built-in). Guard: `tests\lint-project\assert-side-effect\run_assert_side_effect.ps1`.
- **New rule `ifdef-undefined-symbol` (project-wide, warning, OFF by default).** Flags `{$IFDEF X}`, `{$IFNDEF X}` and `defined(X)` in `{$IF}`/`{$ELSEIF}` where `X` is defined nowhere: not a compiler-predefined conditional for any platform (`VER<nnn>`, `CPU*`, `MSWINDOWS`, `WIN32`, `CONSOLE`, ...; `DEBUG`/`RELEASE` are NOT predefined), not in any `DCC_Define` of any PropertyGroup of the `.dproj` (the union over every config and platform, including `Base_<P>` and `Cfg_N_<P>`), not `{$DEFINE}`d anywhere in the unit or its `{$I}` includes, and not in the new `drag-lint-lint.json` top-level `"ifdef_allow": [...]` list. A `$DEFINE` in another unit or the `.dpr` does not count -- the compiler scopes it to its own module. Runs only with a project (`--project`, or the project that owns `--db`); a bare `lint <file>` reports nothing, and a file whose `{$I}` cannot be resolved is skipped. The message suggests the nearest defined symbol within edit distance 2. Measured on ORM3 CLIENT (151 of 152 `.dproj` members): 175 findings over 6 symbols (`TRACE_BP`, `TRACE_BP3`, `TRACE_BP6`, `TRACE_CODESITE`, `M2022_REFERENCE`, `NOABLAS`), all deliberate trace switches, none a typo; the `.dpr`'s `{$IFDEF EurekaLog}` (defined only in `Base_Win32`/`Base_Win64`) is silent. Hence OFF by default: opt in with `--rule ifdef-undefined-symbol` or `"enabled"`. New unit `src\lint\DRagLint.Lint.IfdefUndefined.pas`, outside the extractor surface (no extractor bump). Guard: `tests\autotest\run_ifdef_undefined_symbol.ps1`. Rule count 185 -> 186.
- **New rule `review-marker-placeholder-hash` (review-markers, hint, ON by default).** A `dl:ok` whose
  `@hash` was never computed -- `@0000` or non-hex (`@xxxx`) on a `//` marker, or an `@0000` marker
  stranded in a `{ }` / `(* *)` / `///` comment, where no marker is ever read. It suppressed nothing and
  was reported by nothing (a block-comment marker) or misreported as `review-marker-stale` /
  `-unused` (a `//` one). A hash that matches the line is still honoured, so a genuine `@0000` (1 in
  65536) verifies. In block comments only a KNOWN rule id with an ALL-ZERO hash counts, so prose quoting
  the grammar stays silent: 1 finding on this repo (`DRagLint.Analysis.LintTree.pas`, now a live
  marker), 0 across the 282 `dl:ok` lines in DataCopy/YADF/ORM3. INBOX B1.
  Guard: `tests\autotest\run_review_marker_placeholder_hash.ps1`.
- **New rule `review-marker-reason-unreviewed` (review-markers, hint, OFF by default) and the optional
  `REVIEWED <yyyy-mm-dd>` stamp** (owner ruling OWN-7). Write `REVIEWED 2026-09-23` anywhere in a
  marker's reason (uppercase, case-sensitive, whole word) to record when it was last re-read; it is a
  comment, so it never changes the `@hash` or makes the marker stale (pinned). The rule flags a missing
  stamp, an invalid or future date, or one older than `max_age_days` (threshold key
  `review-marker-reason-unreviewed`, default 180, `0` = presence only). OFF because every older
  marker would report (50 on this repo). The "older than the last change to the line" check was NOT
  built -- it needs VCS history the linter does not read; the `@hash` already covers code change.
  INBOX B2. Guard: `tests\autotest\run_review_marker_reason_unreviewed.ps1`. 186 -> 188 rules
  (135 built-in, 158 on by default).

### Fixed

- **`lint-all --rule X` runs only what can emit X (D17).** Every per-file checker, the whole `.scm`
  catalogue and every project-wide phase (project rules, class metrics, doc-drift, missing-doc,
  duplicate-code, interface cycles, layering, unit-not-in-dpr, used-unit-resolvable) ran for any `--rule`
  and only the REPORT was filtered. Each is now gated on the same `LINT_GATE_*` lists `lint` uses, the
  project pass and class metrics are handed the rule, and the `.scm` pass runs only X's query
  (`TLinter.OnlyRuleId`, which also skips parsing a file nothing wants). `lint` gets the `.scm` narrowing
  too. Measured on this repo's self index (129 files): `--rule unused-local` 357.8 s -> 4.9 s,
  `--rule overwrite-before-read` ~420 s -> 99 s (the flow checker is the cost itself), `--rule
  concat-in-loop` 4.0 s, `--rule doc-drift` 188 s, against 447 s for a full run; for all six rules
  measured the findings are IDENTICAL to the full run's with the same engine. Two defects
  fixed on the way: the inline `lint` gates were SHORT of `local-field-prefix` and `doc-orphan-block`
  (`lint --rule` answered 0) and of the doc-drift family's `doc-param-*` ids -- all multi-id gates are now
  shared constants pinned against the checkers' sources; and `lint --rule review-marker-unused`
  narrowed away the checkers the marker rule is computed from, so it reported a LIVE marker as unused
  ("remove it") -- a `review-marker-*` rule now runs everything and is narrowed at report time
  (`LintNarrowRule`). Guard: `tests\autotest\run_lint_rule_narrows_checkers.ps1` (sections L, R, G and
  the two new gate-list drift checks).
- **A `"rule"` key in `.drag-lint.json` no longer narrows a whole-project run (L1).** It was copied into
  `--rule` for EVERY verb, silently, so a stray key above the CWD turned every `lint-all` into a one-rule
  run. It is now a default for `lint` only (the file or folder the user named), announced on stderr;
  every other verb ignores it and says so; an explicit `--rule` wins with no note. Guard:
  `tests\autotest\run_config_rule_key_scope.ps1`.
- **`lint-all` says which ownRoots it defaulted to (L2, and the cause of L8).**
  `_D-RAG\drag-lint-project.json` is gitignored, so a fresh clone or a git worktree lacks it and ownRoots
  defaults (per the house rule) to the project file's folder -- for a `.dproj` in a subfolder that skips
  most of the codebase, and the short run read as a small project. With no declaration the run now
  prints the defaulted root, and when that skipped files a loud NOTE naming the missing file, the
  skipped count and the fix. This is also why per-file `lint` "reported" `unused-unit-in-uses` in
  `DRagLint.Query.Callers.pas` while `lint-all` did not (L8): in a worktree lint-all had skipped the
  file as third-party; with the file in scope both verbs report both imports (measured on this worktree
  and a copy of the main index), and the two imports were genuinely dead -- removed. Guard:
  `tests\autotest\run_ownroots_default_note.ps1`.
- **JSON output on a stale index: the staleness is in the envelope, and stdout always parses (ENG-3).**
  The note was already on stderr (since 2026-09-14); the reported splice was stderr merged into stdout
  by the consumer. The audit found no json verb writing it to stdout. The object envelopes of
  `reverse-calltree`, `butterfly`, `callgraph`, `sql`, `schema` and `deps-report` now carry `"stale"`
  and `"stale_files"` (as `sql/1` carries `truncated`), so staleness can be surfaced without stderr.
  Guard: `tests\autotest\run_json_stdout_parses_on_stale_index.ps1` -- 23 json verbs, stdout parsed alone
  on a fresh and on a deliberately stale index, envelope asserted false then true.
- **`allow` refuses every rule that is not a finding about code (L4).** Only `review-marker-stale` and
  `review-marker-unused` were refused, by id, so the three review-marker rules added since
  (`-malformed`, `-placeholder-hash`, `-reason-unreviewed`) and `parser-error` were written as live
  markers. The refusal is now the whole `review-markers` CATEGORY plus `parser-error` (exit 2, with the
  cure), so a future meta rule is refused without an edit here. Guard:
  `tests\reviewmarker\run_allow_command.ps1`.
- **Re-hashing a stale `dl:ok` marker drops its `REVIEWED` stamp (L3).** `allow` on a stale marker
  re-hashes it to the changed code and used to carry the reason over verbatim, so an old
  `REVIEWED yyyy-mm-dd` vouched for code nobody is recorded as having re-read, and kept
  `review-marker-reason-unreviewed` quiet. A re-hash is not a re-review: `TReviewMarkers.InsertInto`
  now drops the stamp (keeping the rest of the reason) whenever it re-hashes, and `allow` prints a
  `note:` saying so. A marker whose hash still matches is untouched. Guards: `ReviewMarkerTests`
  `TestRehashDropsStamp` (L3a-e), `run_allow_command.ps1` (L3 block).
- **`overwrite-before-read` no longer reports nil-inits separated from their `try` by an unrelated
  statement (D15).** `ProtectedByFollowingTry` walked from the store to the `try` over sibling
  ASSIGNMENTS only, so `A := nil; B := nil; for G := ... do X[G] := nil; try ... finally A.Free; B.Free;
  end;` (`Report.Deps.pas:686-693`) stopped at the `for` and reported three stores the `finally` depends
  on. The walk now also skips any statement that never MENTIONS the name (it can neither read nor
  overwrite it); a statement that does name it still ends the walk, and a handler that ignores the name
  still reports. Measured on this repo (`lint-all --rule overwrite-before-read`, self index): 28 -> 23,
  the three Deps stores, `ProjectRules.pas:4203` (a comment line between `Root := nil` and the try whose
  handler frees Root) and `Storage.SQLite.pas:12546` (handler-assigned, the pre-existing "handler
  mentions it" semantics). Guard: `tests\autotest\run_overwrite_before_read_pretry.ps1`
  (`ProtectedAcrossLoop`, control `LoopThenUnrelatedTry`).
- **`concat-in-loop` no longer fires on a string REBUILT every iteration (L6).** `T := 'row '; T := T +
  IntToStr(J);` in a loop body never accumulates, so there is nothing quadratic to report. New `.scm`
  predicate `#not-reset-in-loop?` (`DRagLint.Lint.QueryRules`, `ResetInSameIteration`) drops the match
  when the same variable is also assigned, from an expression that does not read it, by a sibling
  statement on the path up to the NEAREST loop -- i.e. unconditionally in the same pass, before or after
  the concatenation. `S := S + X` with no reset still fires, and so do a reset inside an `if`, a "reset"
  that reads the variable (`T := Trim(T)`) and an inner loop whose outer loop resets. Guard:
  `tests\autotest\run_concat_in_loop_precision.ps1` (7 new checks).
- **The IDE About window names the `index-newer` freshness verdict.** `info --json` has reported
  `index-newer` (the index was built or resolved by a NEWER engine) since C2, but the plugin's
  `VerdictLine` had no case for it, so it showed as a bare, unexplained warning. It is now its own
  `dsWarn` line: reads are fine, re-indexing with this engine is refused, deploy the newer engine.
  Guard: `tests\plugin\run_about_freshness_states.ps1` (engine half ages the resolver stamp FORWARD and
  requires `index-newer`, outranking `reparse-owed`; plugin half requires the case and its remedy text).
- **`TLintConfigWriter.WriteAnsiCrlf` no longer truncates non-ASCII characters (L5).** It stored
  `Ord(Ch)` into a byte, so a character above #255 silently lost its high byte and #128..#255 went out
  as raw non-ASCII bytes -- a changed value and a breach of the 7-bit ASCII rule, with no error (the
  file then failed to load). Every non-ASCII UTF-16 unit is now written as a JSON `\uXXXX` escape: the
  file stays strict ASCII and the value round-trips exactly (escape chosen over refusing, because
  refusing would lose the user's edit). Guard: `tests\lintconfig\LintConfigTests.dpr`
  `TestNonAsciiEscaped` (L5a-f, Latin-1, CJK and a surrogate pair).
- **`tests\ergonomics\run_threshold_test.ps1` runs from any directory (DOC-9).** It resolved
  `third_party\...` and `tests\ergonomics\...` against the CURRENT directory, so it died in
  `Resolve-Path` unless launched from the repo root. Every path is now anchored on `$PSScriptRoot`,
  and `-Exe` overrides the engine.
- **Purity: a result assigned through the function's OWN NAME is not a global write (D12).**
  `Greater:= X > Y;` (and a nested routine assigning the outer function's name) was scored `g`.
  ORM3 CLIENT: effect-free routines 2,895 -> 2,918; the 34 own-name routines go from 0 to 20
  effect-free (the other 14 have real effects); `assert-with-side-effect` 4 findings -> 0 (all 4 were
  this). Guards: `run_purity_stage.ps1` (D12 block + positive control), `run_assert_side_effect.ps1`
  (CONTROL-9). `DRAGLINT_RESOLVER_VERSION` 1.7.0-alpha -> 1.8.0-alpha for all three (derived rows
  only: remedy `index --all --resolve-only`); the C2.3 + IsStub reservation moves to 1.9.0-alpha. No
  extractor bump (extractor baseline hash re-recorded, CallResolver.pas only).

- **Read verbs no longer fail "database is locked" under concurrent readers, and no longer convert a
  WAL index to a rollback journal.** 12 parallel `sql` processes x 25 calls, no writer: 1 of 300
  exited 3 with `database is locked` and no stdout (INBOX-readonly-sql-verb-hits-database-locked).
  Cause: `PRAGMA busy_timeout = 5000` ran AFTER `Connected := True`, but FireDAC runs its own
  pragmas INSIDE the connect (cache_size reads the schema) with busy timeout 0 unless
  `UpdateOptions.LockWait` is set -- so an opener that landed while the last WAL connection held
  the file EXCLUSIVE to checkpoint on close failed at once. Now every open arms the timeout BEFORE
  the connect (`ArmBusyTimeout`, `ConnectReadOnly` in `DRagLint.Storage.FileMembership`): the
  store's read AND write paths, the lint-all library probe, the membership probe. Separately,
  `top`, `graph`, `diff`, `query hints`, `export obsidian`, `workspace status`, the enum export and
  `--selftest-schema` opened raw connections with FireDAC's DEFAULT params (LockingMode=Exclusive,
  JournalMode=Delete): each run rewrote a WAL index's header 2 -> 1 and held it exclusively. They
  now use the shared reader open (query_only, the file's own journal mode, normal locking).
  Not SQLITE_OPEN_READONLY: that still fails on a WAL index without -shm write access (see
  `DbContainsFile`). `sql` on a pre-migration DB still reads it as-is (it is the raw passthrough);
  it does not migrate. Guard: `tests\autotest\run_readonly_concurrency_guard.ps1` (45 checks; a
  held byte-range lock makes the race deterministic -- RED 23 fails on the old exe, GREEN on the
  new). No extractor/resolver bump.
- **`document --apply` no longer deletes `Called from:` entries the chosen DB cannot see
  (docs\INBOX-document-apply-drops-facts-outside-the-db.md).** A stored line carrying `(+N more)` was
  never merged, so the whole line was replaced by the project's own capped render and every visible
  foreign entry went with it. A reconciled block is now rendered with WHOLE inbound lists (writer and
  checker both ask `TSharedFacts.WantsWholeInboundLists`) and a stored window is merged on its visible
  entries. The `(+N more)` marker is also no longer split in as an entry, which had made every
  truncated block read as "foreign". `doc-drift` offers the repair as fixable on such a block when the
  merge drops nothing it cannot vouch for.
- **A stored legacy `<para>Pure</para>` line is no longer churn.** Purity v2 relabelled or retracted it
  on EVERY `document` run over untouched code (measured: 2 blocks, 4 edits on a two-routine fixture),
  and `doc-drift` called those blocks stale. A block whose only difference is that line is now left
  byte-identical and is not drift; a block that differs in anything else is regenerated as before.
  `document --migrate-pure` restores the rewrite for the owner's one-time migration. Guard:
  `tests\autodoc\run_doc_legacy_pure_untouched.ps1`.
- **Misplaced DocInsight comment on `TReviewMarkers.InsertInto` (L7).** f4132d1b inserted `RemoveFrom`
  between `InsertInto`'s comment and its declaration, stacking two comments into one region
  (`doc-orphan-block`) and leaving `InsertInto` with an auto-generated stub. Hand edit, not autodoc:
  the documenter correctly refused to attach a region separated by another declaration.
- **`query find-callers --resolved`: `line` is the CALL SITE on every row (C1).** The rows built from
  `call_edges` -- routine call, property/field access, enum-value read, parenless call -- put the
  caller ROUTINE's declaration line in JSON `line`, while callback rows put the site there: one key,
  two meanings, chosen by the arm. JSON `line` is now the site on every row; the declaration line
  moved to a new key, `caller_line` (omitted when the enclosing routine is unknown). The text form,
  which printed no line for those rows, now prints `(<file>:<site line>)` on every row, the same
  number as the JSON. **Consumers reading `line` as the caller routine's line must switch to
  `caller_line`.** The LSP hover bundle already used the site and is unchanged. Reader-side only
  (`DRagLint.Query.Callers`, CLI rendering): no extractor or resolver bump. Guard:
  `tests\callresolve\run_find_callers_site_line.ps1` (one fixture, all five arms, text and JSON).
- **`info --json --db`: an index NEWER than the engine is `index-newer`, not owed a re-resolve (C2).**
  The verdict compared fingerprints for inequality, so an index resolved at a newer resolver (or
  parsed by a newer extractor) than the running engine read `resolve-owed` / `reparse-owed` with a
  remedy that is exactly the downgrade `index` refuses (ENG-2). Both axes now use the refusal's own
  `CompareDottedVersions`: newer -> verdict `index-newer`, remedy "use a newer engine", new booleans
  `indexer_newer` / `resolver_newer`, and the matching `*_stale` false. Older and absent stamps are
  unchanged. The IDE About window shows the new verdict through its generic branch (warning, verdict
  text only). Guard: `tests\autotest\run_info_index_newer_than_engine.ps1` (with older-stamp controls).
- **`lint <file> --rule with-hides-outer-symbol` runs the check (D2).** `CheckWithHiding` sat under the
  type-aware rule gate, whose id list names `enum-read-inside-with` but not `with-hides-outer-symbol`,
  so the named rule always answered 0. The with-hiding walk now has its own gate (both of its ids); the
  type-aware checker keeps running as before, and its indentation no longer suggests a gate it never
  had. Guard: `tests\autotest\run_with_hiding_rule.ps1` (four new D2 checks).
- **`lint <file> --rule X` runs only the checkers that can emit X (D3).** The type-aware map, the
  flow analysis, the whole-store project pass, used-unit resolvability, class metrics and the
  platform-library open all ran for ANY `--rule` and were filtered afterwards; the project pass walks
  the whole store, so a one-rule question about a unit indexed in the 2 GB library ran for 20+
  CPU-minutes. Each is now entered only when `--rule` names one of its ids (`LINT_GATE_*` in
  `DRagLint.CLI.pas`), and the project pass and class metrics are handed the rule so they narrow
  inside too -- which also makes an OFF-by-default project rule (`global-only-uses-edge`,
  `assert-with-side-effect`, ...) answer `lint <file> --rule <id>` instead of silently reporting 0,
  the contract `lint-project` already honoured. Measured on this repo's self-index (best of 2, no
  library): `DRagLint.CLI.pas --rule unused-local` 55.3 s -> 12.4 s, `--rule
  float-equality-comparison` 57.6 s -> 14.3 s; `DRagLint.Lint.ProjectRules.pas --rule unused-local`
  18.0 s -> 2.5 s; identical findings. `DRAGLINT_DEBUG` now traces each heavy checker entered
  (`[lint-checker] <name>`, stderr). Guard: `tests\autotest\run_lint_rule_narrows_checkers.ps1`,
  which also pins every gate list against its checker's emit sites both ways.
- **`lint-all --rule <id>` means what `lint --rule <id>` means (D4).** lint-all never read `--rule`
  (bar `ifdef-undefined-symbol`): it printed every OTHER rule, and an OFF-by-default rule appeared
  only with `--enable <id>` as well. Now `--rule` narrows the report to that rule and opts an OFF
  rule in for the run -- the id is dropped from the default-disabled list and added to the project
  pass's opt-in set. The narrowing sits in `FinalizeAndOutput`, after the review markers, so it also
  stops a `--rule` run of any lint verb reporting `review-marker-*` for markers of rules it never
  ran, and `check-ast` gains `--rule` for free (documented). The report's circular-dependency
  section says `NOT REPORTED` on a run narrowed to another rule instead of "none detected".
  Documented on the `lint-all` and `check-ast` banner lines, README and AI-USAGE. Guard:
  `tests\autotest\run_lintall_rule_enables.ps1`. A `review-marker-*` finding ABOUT the requested rule
  (its message names the marker's rule as `"<id>"`) survives the narrowing, so `lint --rule X` still
  reports a stale `dl:ok` for X with its re-record command (`run_marker_metric_scope.ps1` check 6).
- **An older engine refuses to re-resolve a NEWER index (ENG-2, urgent).** `RefuseIfEngineOlderThanDb`
  covered the extractor and schema axes, not the resolver: `resolver_fingerprint` is compared for
  inequality, so an engine on resolver 1.5.1 running `index` (or `index --resolve-only`) against an
  index stamped `r=1.6.0-alpha` cleared every call edge, re-derived them with the older resolver and
  stamped the database DOWN, exit 0. The resolver is now the third axis, with the extractor's
  semantics: older refuses (exit 2, both versions named, file byte-identical), equal or newer
  proceeds, an absent stamp is stale (never newer), compared semantically, and no flag -- not
  `--rebuild`, `--force-reparse` or `--resolve-only` -- overrides it. Covers the single-target and
  `index --all` paths. The read-side freshness note now states the DIRECTION: an index resolved by a
  NEWER resolver is named as such instead of being told to re-derive with `--resolve-only` (the
  downgrade itself). No version constant moves. Guard:
  `tests\autotest\run_index_never_downgrades_resolver.ps1`.
- **`deps-report` credits a unit only to the units that NAME it.** The BFS continuation in `WalkBfs` (`src\report\DRagLint.Report.Deps.pas`) credited every transitively reached external to the BFS ROOT, so on ORM3 CLIENT the program `micronite2027` was listed in `used_by` of `ETypes`/`EEvents`/`ECompatibility`, which only `EExtraExceptionInfo.pas` names (implementation uses). It also appended one edge per sighting, so the edge list held duplicates. Edges from an expanded unit are now credited to that unit, and each (importer, external) pair yields one edge. ORM3 CLIENT: `external_edge_count` 30,716 -> 6,880 (= the 6,880 distinct unresolved (file, unit) `unit_uses` pairs), `used_by_count` sum 20,151 -> 6,880; per-group `project_unit_count` falls with it (FireDAC 516 -> 192, DevExpress 98 -> 65); the external set (293) and every `shortest_path` are identical. The EurekaLog `{$IFDEF}` going live now moves edges, the `used_by` sum and unresolved rows by the same +12 (was +14/+13/+12). A reader: no extractor or resolver bump. Guard: `tests\autotest\run_deps_report.ps1` (program -> two mids -> external fixture).
- **RAD Studio options frame: `ifdef_allow` is now editable (D9).** The frame already rendered a text box for
  `ifdef-undefined-symbol`'s list parameter, but loaded it from the catalogue default and silently skipped it
  on save. It now loads and saves `IfdefAllow` (comma-separated). `TLintConfigWriter` OWNS the top-level
  `ifdef_allow` key: verified first that `SaveToFile` already PRESERVED it through unrelated edits, but a
  preserved key cannot be edited -- the on-disk value won over `ACfg`. It is written from `ACfg` when
  non-empty and removed when cleared. Guard: `tests\lintconfig\LintConfigTests.dpr` TestIfdefAllow.
- **`used-before-assignment` and `out` parameters (ENG-7): re-measured, NOT reproduced, now guarded.** The
  DataCopy report (an `out` argument in `if not F(...)`, callee in another unit with a wrapped signature)
  does not reproduce on this build -- not on a copy of its shape, not on DataCopy's own rev-339 sources.
  `out` has been modelled since 2026-08-28. `tests\autotest\run_uba_out_param_datacopy_shape.ps1` pins the
  exact reported shape, with a by-value positive control that must still fire. No engine change.
- **The define profile reads the PLATFORM PropertyGroups.** `ProfileFromDproj` (and so `pp-profile`,
  every `index` preprocess, and every project closure) used to union only the `.dproj`'s `Base` group
  and the selected config's `Cfg_N` group. MSBuild also applies `Base_<Platform>` and
  `Cfg_N_<Platform>`, so a define set ONLY per-platform was silently inactive. Measured on ORM3 CLIENT:
  `EUREKALOG` lives in `Base_Win32`/`Base_Win64`, so the `.dpr`'s `{$IFDEF EurekaLog}` uses block was
  blanked, and `index --project` evicted the local `EExtraExceptionInfo.pas` from a closure the
  compiler does build (625 -> 624 files). All four groups are now read in MSBuild order.
  `DRAGLINT_EXTRACTOR_VERSION` moves **1.17.0-alpha -> 1.18.0-alpha**, because this changes which
  `{$IFDEF}` branches are parsed. That means one full re-parse of every index. `DRAGLINT_VERSION`
  moves to 1.17.0-alpha. Guard: `tests\preprocess\run_profile.ps1` with the new
  `fixtures\platform_groups.dproj`, which mirrors Micronite2027's layout, including the selector
  groups that name `$(Base)` and `$(Base_Win64)` together. Note:
  `docs\INBOX-pp-profile-ignores-platform-propertygroups.md`.

### Changed
- **`cycles --plan` is now a mechanical playbook (INBOX-test-cycle-playbook-followability-haiku-flash).**
  Haiku followed the old playbook on `circular-demo` and failed: told to "extract the shared contract",
  it moved the CLASS `TDemoSession` without its method bodies (E2065 x5), and was told the cycle
  "should be gone" when a legal implementation-only cycle remained. New unit
  `src\report\DRagLint.Report.CyclePlan.pas` renders, per cycle: each symbol's KIND and a recipe for
  it (enum / record / const / var move unchanged, exact lines incl. doc comment; a class whose method
  bodies use the cycle gets a BASE CLASS extracted with only the members its consumers use, with the
  reason and its body line ranges; a class whose bodies are cycle-free moves whole); every consuming
  unit with section + first-use line; a per-unit keep / move-to-implementation / remove decision on the
  old uses entry; the full text of each new `<Declaring>.Contracts` unit and its uses rule; every edit
  (units, `.dpr` `in` clause, `.dproj` `DCCReference`) as current + new text, bottom-up; a DONE
  definition; a numbered checklist ending in the re-index command and the exact `cycles` output,
  PREDICTED by replaying the uses changes on the graph; and a compile-error table. Part A cuts the
  interface coupling; an optional Part B names the next mechanically cuttable edge, and re-running
  `--plan` on an implementation-only cycle prints it as the same steps (or says no edge can be cut and
  why). Proven end to end on copies: `circular-demo` Part A and Part B applied by a script that knows
  only the playbook's markup compile, match the predicted output at each stage (last: `No circular unit
  dependencies found.`), and the program's output is byte-identical to the original's;
  `docs\examples\circular-uses-demo` compiles and ends acyclic. The old "invert the dependency" recipe
  for a COMMON -> CLIENT/SERVER edge is now a note. `--edges` / `--causes` / `--format json` unchanged;
  their line formats are now shared constants with the playbook. Guard:
  `tests\autotest\run_cycles_plan_followable.ps1` (29 checks). No extractor/resolver bump.- **Parenless calls bind (resolver 1.7.0-alpha, defect D1).** A value-returning routine with no required parameters called WITHOUT parentheses in an EXPRESSION -- `Assert(NextId > 0)`, `N := NextId`, `Consume(NextId)`, a bare `Tick` or `Self.Tick` inside its class -- is recorded by the parser as a `read` ref, and the `calls` stage never streamed `read` refs, so none of those sites owned a `call_edges` row: `assert-with-side-effect`, the purity callee walk, `find-callers --resolved` and the who-calls charts all missed them. A third calls-stage stream now decides, per read, whether it IS a call: the NEAREST declaration of the name wins (lexical scopes, the enclosing class and its ancestors, the own unit, the interfaces of used units); a shadowing value (local, parameter, field, property, const, var, type, enum value) declines, as does a routine set with any member that needs an argument or returns nothing, a procedure-VALUE site (`@F`, or `F` as the whole right side of an assignment / a whole argument whose declared type is procedural), and any `with` earlier in the enclosing routine. Every decline is counted on a new `calls      parenless:` log line. Measured on a copy of ORM3 CLIENT (resolver 1.6.0 -> 1.7.0, `--resolve-only`): **2,205 candidate reads, 1,237 bound** (1,222 certain, 15 ambiguous), declined shadowed 725, not-callable 174, with-scope 57, not-found 12, proc-value 0; `call_edges` 20,409 -> 21,646, exactly +1,237, no other edge moved. Before the fix 1,715 of those reads named a parameterless value-returning routine and all were unbound. `find-callers --resolved` no longer ALSO lists such a site as a `callback` row. Known blind spot: a procedural target whose type the index cannot see (an RTL `TFunc<T>` behind an alias it does not hold, a property of a class outside the index) is not detected, and the read binds. No re-parse: remedy is `index --all --resolve-only`. Guard: `tests\callresolve\run_parenless_call_bind.ps1` (7 checks, 11 negative controls); `assert-with-side-effect` fixture gained a parenless trigger and control.
- **The resolver models `with` scope; bare property/field reads bind (resolver 1.8.0-alpha, defects D14 + D16).** Inside `with A, B do`, a bare name now resolves the way Delphi resolves it: against the members of the innermost target first (last-listed entity first, then enclosing withs), and only then against locals, the class and the unit. It applies to a bare call (it binds the target's method, with the target as the receiver type), to the leading identifier of a receiver (`with AObj do Inner.Ping`), and to the enum-value and parenless passes, which drop 1.7.0's "any `with` in the routine declines" rule for the real scope. The with spans come from parsing the source inside the resolver (same grammar and byte transform as the indexer; nothing stored). **A target the index cannot type, or whose ancestry leaves the index (a class descending from `TForm`, any library type), may declare any name, so every bare name under it binds NOTHING** -- the one exception is the enum pass, which keeps its pre-1.8 binding there (counted as `bound under an undecidable with target`), and `enum-read-inside-with` now reports exactly that residual: the rule is silent where the resolver binds the member, and fires where it could not type the target but the rule can (by name, across the library index too). A FOURTH calls-stage stream binds bare `read` refs to a with target's property or field, to the enclosing class's PROPERTY (`N := Total`, D16a), and `Self.X` to either -- a same-named local no longer hides `Self.X` (controller addition) -- recorded exactly like a member access: `refs.symbol_id`, a `member_accesses` row (mode `read`) and a call edge to a method getter. A bare own-class FIELD read stays unbound by design (it is every field read in a codebase). Parenless procedure-value test: an argument list or assignment split over several lines is read as one site (D16c -- `RegisterGen(` + newline + `NextId)` bound as a call before), and a qualified `System.SysUtils.TFunc<T>` or Spring `Func<T>` is recognised as procedural (D16b); a library ALIAS of a zero-argument function type is still not seen. New log lines `calls      member-reads:` and `calls      with-scope:`; the `enum-values:` line gains the two with counters. **Measured on a copy of ORM3 CLIENT** (`index --resolve-only`, 1.7.0 build of e3f63801 vs this one): 380 with statements in 145 files. Bare READS inside with bodies 0 of 4,452 bound -> 4,137 (2,077 fields, 2,060 properties; 10 read -- all the generated `with Dest as TmcX do X := fX` shape, all correct). MEMBER ACCESSES inside with bodies 0 of 162 -> 0 of 162: every one goes through a library-typed receiver (DevExpress printer/grid, `TDataSet`/`TField`, VCL controls) the project index cannot bind with or without the scope -- the mechanism is proven on the fixture (`W-RCV`), not on this corpus. Bare CALLS inside with bodies 11 bound -> 1: the 11 lost were all read and all CORRECT (`StrToIntA` under `with Z14slctFrm do`, `ExtractAQL` under a DevExpress combo, one under a `TDataSet`), declined because the scope cannot prove a library ancestor lacks the name; +1 newly bound (`ApplySelections`, the form's own method). Enum bindings 6,013 -> 6,013, none moved; 4 enum-named reads (`fM1`..`fM4`, uIPCHART) now bind to their with target's field; 0 enum bindings sit under an undecidable target, so the R7 channel had no live instance inside a with BODY on CLIENT (the 178 were in with-bearing routines, outside the bodies). Parenless 1,237 -> 1,242 (+5 reads after a completed `with` statement, read and correct; with-scope declines 57 -> 13). Own-class property reads: 182 newly bound (6 read, correct). Outside with bodies, member-access and call bindings are byte-identical (10,176 / 14,511); `call_edges` 21,646 -> 23,784 and `member_accesses` 9,311 -> 13,630 (getter edges and accesses of the new reads); purity 2,895 effect-free before and after. The calls stage got FASTER, 276.7 s -> 72.5 s: the resolver now caches symbol rows and ancestor lists per run (uncached, the new stream took it to 473.6 s). `DRAGLINT_RESOLVER_VERSION` 1.7.0-alpha -> 1.8.0-alpha; extractor NOT bumped (hash re-pinned, `CallResolver.pas` is the only surface file that moved). Remedy: `index --all --resolve-only`. Guards: `tests\callresolve\run_with_scope_bind.ps1` (new, 30 checks), `run_parenless_call_bind.ps1` (D16b/c cases; three NEG reads now bind to the member they name), `tests\autotest\run_enum_read_inside_with.ps1` (positive moved to an undecidable target; the old positives are R7-closed controls).
- **`run_shared_unit_staleness.ps1` asserts one ADOPTION round.** With project tags, a line written in
  tagged form by one project is adopted by each other project once (it tags its own entries), so
  convergence is one write per project per line; the suite now asserts that round and the fixed point
  after it.
- `TSharedFacts.HoldsForeignInboundEntries` lost its unused `AUnitPath` parameter;
  `TDocFactsBuilder.Build` gained a trailing `AWholeInboundLists` (default False).
- **Parenless calls bind (resolver 1.7.0-alpha, defect D1).** A value-returning routine with no required parameters called WITHOUT parentheses in an EXPRESSION -- `Assert(NextId > 0)`, `N := NextId`, `Consume(NextId)`, a bare `Tick` or `Self.Tick` inside its class -- is recorded by the parser as a `read` ref, and the `calls` stage never streamed `read` refs, so none of those sites owned a `call_edges` row: `assert-with-side-effect`, the purity callee walk, `find-callers --resolved` and the who-calls charts all missed them. A third calls-stage stream now decides, per read, whether it IS a call: the NEAREST declaration of the name wins (lexical scopes, the enclosing class and its ancestors, the own unit, the interfaces of used units); a shadowing value (local, parameter, field, property, const, var, type, enum value) declines, as does a routine set with any member that needs an argument or returns nothing, a procedure-VALUE site (`@F`, or `F` as the whole right side of an assignment / a whole argument whose declared type is procedural), and any `with` earlier in the enclosing routine. Every decline is counted on a new `calls      parenless:` log line. Measured on a copy of ORM3 CLIENT (resolver 1.6.0 -> 1.7.0, `--resolve-only`): **2,205 candidate reads, 1,237 bound** (1,222 certain, 15 ambiguous), declined shadowed 725, not-callable 174, with-scope 57, not-found 12, proc-value 0; `call_edges` 20,409 -> 21,646, exactly +1,237, no other edge moved. Before the fix 1,715 of those reads named a parameterless value-returning routine and all were unbound. `find-callers --resolved` no longer ALSO lists such a site as a `callback` row. Known blind spot: a procedural target whose type the index cannot see (an RTL `TFunc<T>` behind an alias it does not hold, a property of a class outside the index) is not detected, and the read binds. No re-parse: remedy is `index --all --resolve-only`. Guard: `tests\callresolve\run_parenless_call_bind.ps1` (7 checks, 11 negative controls); `assert-with-side-effect` fixture gained a parenless trigger and control.
- **`--resolve-only` no longer promises cross-store edges (ENG-5, owner ruling 2026-09-22).** `--help`,
  README and AI-USAGE now say what was measured: the pass writes edges INSIDE the one index it is run
  on, and no cross-store edge is written (0 `refs.external_target` in every project DB; re-resolving
  the platform libraries added 13 intra-library edges per platform). Attaching the library as an extra
  store at index time is filed as a separate item.
- **`--output` is the documented spelling everywhere; `--out` is a silent alias (ENG-6, owner ruling
  2026-09-22).** The banner named `--out` on `forms-csv`, `convert-scaffold` and `glyph-vacuum`, and
  `export enums` documented neither; every one now reads `--output`, as do the `convert-scaffold` and
  `glyph-vacuum` usage strings. `--out` is accepted exactly as before and is recorded once in
  AI-USAGE. `run_docs_sync_guard.ps1` exempts it as a class-(b) alias and allows that one prose
  record, two-way asserted; `run_flag_verb_map.ps1` re-baselined (see its header for the count).
  No behaviour change.
- **Enum-value references bind (`refs.symbol_id`).** The `calls` resolve stage now derives `refs.symbol_id` for two ref shapes that were NULL on every index ever built: a bare `read` ref whose name is an enum value (`cmdDelta`), and a `member-access` ref qualified by the enum type or by the declaring unit (`TCommandID.cmdDelta`, `Pipes.Protocol.cmdDelta`). Binding is by name and SCOPE, never by name alone: R1 visibility (own file either section; another unit's INTERFACE section only, through a direct uses edge), R2 uniqueness (two visible candidates decline -- uses-clause order is not modelled), R3 shadowing (a same-named local, param, class member, ancestor member, or unit-level const/var/routine/type declines), R4 unit-level code, plus rule-0 collapse of content-identical duplicate declarations. The result is `certain` or NULL; there is no `ambiguous` value binding. What is NOT written: **no `call_edges` row, no `member_accesses` row, no new table, no new column** -- `CanBeCallTarget` and `CallSiteRefKindSql` are untouched, so the unresolved-call complement universe (register item E1) is unchanged and `ambiguous-calls` lists no enum site. `DRAGLINT_RESOLVER_VERSION` moves **1.5.1-alpha -> 1.6.0-alpha**; `DRAGLINT_EXTRACTOR_VERSION` (1.17.0-alpha) and `SCHEMA_VERSION` (23) do NOT move. This is DERIVED data only, so the remedy is a re-resolve, not a re-parse: `index --all --resolve-only` (~6 min for all project sections, and up to ~73 min per platform library -- measured 2026-09-22 at Win32 3641.4 s calls + 726.8 s purity = 72.8 min and Win64 3500.6 s + 635.3 s = 68.9 min). Until that runs, an index resolved under 1.5.1-alpha has NONE of these bindings. Expectation after the re-resolve (M1): `SELECT name_text, kind, symbol_id IS NOT NULL, COUNT(*) FROM refs WHERE name_text IN ('cmdDelta','cmdTableLoad') GROUP BY 1,2,3` reports every row bound -- ORM3 CLIENT `cmdTableLoad` 42 and `cmdDelta` 38, SERVER 2 and 2, all previously 0. **Known limitation -- scoped enums.** Under `{$SCOPEDENUMS ON}` a value is legally reachable only as `TEnum.Value`, but the extractor does not record scopedness, so a bare `read` that happens to name a scoped enum's value can bind where the compiler would have rejected the source. Exposure is narrow: R3's shadow checks already decline on a same-named local, param, class member or unit-level const/var/routine/type, and a same-named UNSCOPED value declared elsewhere makes R2 decline. It is not fixed here because the fix needs the extractor to record scopedness -- an extractor version bump and the ~3h17m full re-parse of every database that comes with it, for a feature whose own remedy is a ~6 minute re-resolve. If you rely on enum bindings inside scoped-enum units, verify a bare-name binding against the declaration before trusting it; qualified (`TEnum.Value`) reads are unaffected. Scoped enums are risk **R5** and `with`-blocks are risk **R7** -- two distinct risks, and Task 7 MEASURED both on the corpus, together, because their exposed populations substantially overlap. **R5 measured zero.** Across all 33 PROJECT databases, 1758 distinct enum values have a bound bare read and NONE of them is declared under `{$SCOPEDENUMS ON}`, so 0 bare reads bind to a scoped value against 13443 that bind to an unscoped one (positive control: of 1185 indexed `.pas` files exactly one, `DUnitX.TestFramework.pas`, carries `{$SCOPEDENUMS ON}` at all, and the 4 bare reads naming its 14 scoped values are unbound). **That zero is a statement about the PROJECT databases only -- the platform LIBRARY indexes were deliberately NOT measured**, and RTL/VCL scoped enums live exactly there, so the "verify a bare-name binding against the declaration" instruction above stands until the deferred owner-gated library pass measures them. **R7 measured NON-ZERO, and it is this branch's only known wrong-bind channel** (since resolver 1.8.0-alpha the `with` scope is modelled -- see the 1.8.0 bullet above; what remains of R7 is a bare enum read under a `with` target the index cannot type). On ORM3 CLIENT alone, **178 bound bare reads sit inside a routine that contains a `with` block** (9 more declined; 187 candidate reads in that population, against 5771 bound of 5843 outside it). The engine does not model `with`-block scope, so inside such a routine a bare name that matches an enum value may really be naming a member of the `with` receiver, and the binding would then be wrong. **Give a bare-name binding inside a `with`-bearing routine the same treatment as one inside a scoped-enum unit: verify it against the declaration before trusting it.** Qualified reads (`TEnum.Value`, `Unit.Value`) are unaffected by R5 and by R7 alike, because the source qualified the name itself. No rule was added -- R7 is a stated non-goal of this branch; the per-routine breakdown is in `docs\MEASURED-enum-value-refs-2026-09-23.md` and the owner note is `docs\INBOX-enum-binding-inside-with.md`. The `find-callers` and autodoc consequences of this binding do not ship with this bullet; they land with the reader arm and are described in the `find-callers --resolved` bullet below. Spec: `docs\superpowers\specs\2026-09-23-enum-value-ref-binding.md`.
- **`find-callers --resolved` reports bound ENUM-VALUE reads.** An enum value passed to `query find-callers --name <value> --resolved` now lists every read the resolver bound to it -- bare (`cmdDelta`) or qualified (`TCommandID.cmdDelta`) -- as a row tagged `[certain, read]` (JSON `mode`), one row per SITE rather than per caller. A read the resolver declined (two visible candidates, or a same-named local/const/member in scope) is NOT listed, so an absent caller means "not bound with certainty", never "not present". `FindResolvedCallers` grows a third UNION arm for this; the arm excludes any ref that already owns a `call_edges` or a `member_accesses` row, so ROUTINE and PROPERTY/FIELD rows are byte-identical to before -- it adds a bucket, it does not re-shape the existing two. `mode` is the literal `read` for both shapes, including the qualified one whose ref kind is `member-access`: an enum value can only be read. Requires an index resolved at `DRAGLINT_RESOLVER_VERSION` 1.6.0-alpha or later (`index --all --resolve-only`); an older index answers 0. No schema, extractor or resolver-surface change -- `SCHEMA_VERSION` stays 23 and the resolve hash does not move (`FindResolvedCallers` is a query-side reader, `EXCLUDE`d in `tests\resolver-surface.txt`). `--help`, `README.md` and `docs\AI-USAGE.md` updated in the same change. Guard: `tests\callresolve\run_enum_value_refs_bind.ps1` checks 9 (the arm) and 10 (the anti-double-listing regression guard).
- **Autodoc: what this does and does NOT do to an enum value's `Used by:` block.** MEASURED on a real corpus (drag-lint's own 270-`enum_value` self-index), not predicted. The spec's premise that bound entries "lose their ` ?` suffix" is FALSE -- an enum value's list was uniformly `unverified` before and so rendered plain already (`JoinRefs` renders ` ?` only on a MIXED list), and the ungated name bucket that supplies those entries is never gated off for a non-callable kind. **There are two independent churn channels, and they have different bounds.** (1) RE-WINDOWING: the caller cap keeps the first `AMaxCallers` (default 5) in first-seen INSERTION order, and bound sites now enter from the resolved bucket first, so a different 5 of the same N survive -- same caller set, same `(+N more)` total, no marker change. Only values with more than 5 distinct callers can move: **44 of 270 on this repo's index, an upper bound** (a 16-caller value was verified to render byte-identically). (2) MARKER APPEARANCE: for a **partially bound** value the ` ?` count goes **0 -> N, it does not go to zero**. `FindUnresolvedNameCallers` matches on bare `name_text`, excludes only refs owning a `call_edges` row -- not refs this binder just bound -- and hard-codes `unverified`; `AddDistinct` folds only on `(Display, Location)`. So any name-bucket entry the resolved bucket does not also produce survives as unverified, `Mixed` flips False -> True, and every such entry gains ` ?`. Two ordinary shapes cause it: a read of a DIFFERENT same-named value in another enum type, and a read of this value the resolver DECLINED (R1/R2/R3). **A ` ?` is a re-qualification**, so channel 2 is not cosmetic, and it can fire at ANY caller count -- including at or below the cap, so it is outside the 44 and outside the "208 render identically" set. Channel 2 measured **0 occurrences on this index** (every enum value here is fully bound with no surviving same-named reader), but that is a property of this corpus, **not a bound** -- a corpus with declined or same-named reads will show more. The one owed `document --apply` per corpus should be folded into the deferred `Pure` -> `Effect-free (proven)` regeneration, after the library re-resolve. Detail: `docs\MEASURED-enum-value-refs-2026-09-23.md`, section "Task 6 -- R-B churn shape".
- **`lint-tree` sees a removed or renumbered ENUM MEMBER.** `enum_value` joins the kinds `LintTree.IsRoutineKind` admits -- the routine kinds plus `property` and `field`, i.e. every kind whose references the resolver binds by id -- so a member dropped from an enum in the edited unit now reports `stale-interface-reference` at every BOUND read of it across the dependent closure, and `enum_value` no longer appears in the report's `not_reportable` list. The gate was widened LAST, after the resolver binding was proven -- the same discipline the 2026-09-16 property change established, because widening the gate alone makes a kind count as "handled" and hands the caller silence. It therefore requires an index resolved at `DRAGLINT_RESOLVER_VERSION` 1.6.0-alpha or later; on an older index the reads are unbound and `lint-tree` reports nothing, exactly as before. **The two verbs now say different things, because they have different consequences.** A REMOVED member keeps the long-standing wording ("this reference will not compile until it is updated"). A CHANGED declaration on an enum value does NOT: dropping an earlier member shifts every later member's ordinal, so each of them reports a changed declaration while `if C = cmdDelta then DoWork;` goes on compiling. That finding now reads "this reference still compiles, but the member ordinal has moved -- any ordinal already persisted or transmitted now means a different member", which is the hazard that actually follows. Every other kind keeps the original wording on both verbs -- for a routine, property or field a changed declaration IS a signature change. Guard: `tests\callresolve\run_enum_value_refs_bind.ps1` check 11 pins both classes of finding, that nothing else leaks in, and that `enum_value` has left `not_reportable`.
- **A forward declaration is not a class (C2.5).** `TFoo = class;` completed later in the same unit is folded into the real declaration by every by-name reader: `query --name/--qname` returns ONE row (the real one) with `forward at line N` / `forward_line`; `hover --qname` renders the real declaration; the LSP hover on the stub's line renders the real one led by `forward declaration -> line N`; ClassMetrics measures the real class once (it used to parent every descendant to the stub and anchor `too-many-children` on the stub's line); `outline` keeps both rows and tags the stub `[forward -> line N]` / `forward_target_line`; LSP completion (`FindSymbolsByPrefix`) offers the type once instead of twice. Interface stubs follow the same rule. A lone stub (`TOnlyStub = class;` with no completion in the unit) and an empty class (`TEmpty = class end;`) still count as classes. Resolution-side join -- no schema or extractor change; no re-index needed. The call resolver's cross-store receiver lookup (`CallResolver` declines when a name matches more than one row) now resolves receivers whose RTL type is forward-declared (`TComponent`, `TReader`, `TWriter`, ...) -- an index resolved before this change lacks those edges until `index --all --resolve-only` is run (or the next resolver bump re-resolves everything). `DRAGLINT_RESOLVER_VERSION` was deliberately NOT bumped (spec S8; owner decision pending). New `DRagLint.Core.ForwardStub`; guards `run_forward_stub_pairing.ps1`, `run_forward_stub_is_not_a_class.ps1` (CASE E drives `textDocument/completion`). Spec: `docs\superpowers\specs\2026-09-17-forward-stub-is-not-a-class-design.md`.

### Known
- `ResolveTypeNameToClass.IsStub` (resolver-side) keeps its own narrower stub filter (heritage empty AND end_line <= start_line, no children/same-file test); unifying it with `DRagLint.Core.ForwardStub` is a resolver-surface change deferred to `DRAGLINT_RESOLVER_VERSION` 1.9.0 (it was 1.6.0 until 2026-09-23, when 1.6.0-alpha was taken by the enum-value ref binding, then 1.7.0 until 1.7.0-alpha was taken the same day by the parenless-call binding, then 1.8.0 until 1.8.0-alpha went to the resolver batch -- the `with` scope above, D12 own-name result writes, D13 bare write binding and ENG-16 unit-qualified calls).

## v1.16.0-alpha -- 2026-09-22

MINOR: two new lint rules, both OFF by default. Extractor 1.17.0 and schema v23
are UNCHANGED -- no index needs a re-parse. `DRAGLINT_RESOLVER_VERSION` moves
1.5.0-alpha -> 1.5.1-alpha for the witness-text fix below, so an index resolved
under 1.5.0-alpha owes one `index --all --resolve-only` (minutes, not hours).

### Added
- **`discarded-effect-free-result`** (project-wide, info, OFF by default) --
  a PROVEN effect-free value-returning routine is called in statement position
  and its result thrown away, so the call cannot do anything. Driven by the
  stored `symbol_facts.effect_free` verdict, never by "is a function": a
  routine that returns a value AND fills an out parameter has summary `p<k>`,
  is not effect-free, and never fires. Statement position is decided by a
  balanced, string-aware scan of the call line PLUS the preceding code line, so
  a wrapped expression (`X := A +` / newline / `Twice(3);`) is not mistaken
  for a discarded call.
- **`query-name-with-effect`** (project-wide, info, OFF by default) -- a
  `Get*`/`Is*`/`Has*`/`Find*`/`Can*`/`Should*` routine whose stored
  effect summary carries `g`, `h` or `s`: it answers a question and also
  changes something. A summary that is only `?` (a binding gap) or only
  `p<k>` never fires, which is the axis on which it differs from the AST-only
  `separate-query-from-modifier` -- that rule ships beside it, unchanged.
- Opt in with `--enable <id>` or `"enabled":["<id>"]`. Catalogue totals move
  to **183 rules, 130 built-in**; fixable stays 23 and default-on stays 156.
- Guard `tests\lint-project\purity-rules\run_purity_rules.ps1`: a bare
  `lint-all` must report zero for both ids, and the same run with `--enable`
  must report the exact expected counts.

### Fixed
- The `purity` stage no longer concatenates `symbol_facts.touches` into the
  effect witness raw. That column is the two-field wire string
  `resources|transactions` whose separator is always present, so the witness
  read `touches file system|` -- visible to users through the new
  `query-name-with-effect` message and in the stored column. It is now split
  the way `DRagLint.Doc.Regions` already renders the fact, with the
  transaction half labelled: `touches file system; transactions: starts,
  commits`. Verdicts are unchanged -- `effect_free` and `effect_summary`
  are identical; only the witness text moves.

## v1.15.1-alpha -- 2026-09-17
PATCH: fixes a regression shipped in 1.15.0 (dotted unit names invisible to
`unit-usage` / `unused-unit-in-uses`). Extractor 1.17.0 / schema v23 /
resolver 1.4.0 are UNCHANGED; an index built by 1.15.0 needs no re-parse.

### Fixed
- `FindSymbolsByExactName` tries the VERBATIM dotted name first: unit names are stored with their dots (`A.Lib`, `Vcl.Controls`), and the per-segment split from fdb05c9d (`TList<T>.Add` -> `Add` + qualified-name suffix) ran first and found nothing, so `query unit-usage --unit A.Lib` degraded to `exports_known:false` and `unused-unit-in-uses` reported zero for every dotted unit. The split now runs only when the verbatim lookup misses; pinned by `run_generic_symbol_names.ps1` (D1, through `unit-usage`, which has no qualified-name fallback of its own).
- glyph-vacuum (converter): `FindCountProp` matches dotted count props by
  their last segment (2df9601f); length-prefixed bare bitmaps
  (`TBitBtn.Glyph.Data`) and raw SVG (`TdxSmartGlyph`) decode, and EMF
  requires the ` EMF` signature -- 852+3 of 1016 ORM3 rows were undecoded
  (2343c0bc); `runtime_refs` derived from the merged write set, the
  class-tree count fallback matches dotted names, the collection scan fires
  only at an end-of-line `= {`, gallery cards sorted by sha (6a2803f4).

### Changed
- `docs\GLYPH-CLASSES.md` seeded from the first glyph-vacuum run on ORM3,
  re-measured after the SVG / length-prefix decoders, and the M2022 corpus
  added (d298ae1d, 64a5d5db, 7df84bc1).
- glyph-vacuum fixtures for bare-BMP-at-offset-0 geometry and the
  Int32-equals-length collision fall-through (fd810e91).
- autodoc: the CLI project's doc-comments regenerated after extractor 1.17.0
  (inherited fields, nested locals in facts) -- comment-only (1307e778).

## v1.15.0-alpha -- 2026-09-17

### Added
- `glyph-vacuum --root <dir> --out <dir> [--db <db>] [--append]` (converter):
  walks every `.dfm` / `.fmx` under the root, decodes every streamed graphic
  (a binary `.dfm` is converted in memory), and writes `instances.tsv`, the
  decoded images, a per-class `classes.tsv` (count property, inferred strip N,
  agreement, kind, format and distinct-payload distributions, `runtime_refs`
  counted through resolved property refs when `--db` is given) and a
  `gallery.html` with one card per distinct payload per class, slot separators
  overlaid at width div N. Unparseable files are listed in `skipped.tsv`, never
  dropped; `--append` merges a rescan by (dfm_path, object_path, property), so
  a second run is idempotent. The input to `docs\GLYPH-CLASSES.md` and the
  `G[I/N]` grammar.
- ConvRulesEditor: the Unit Rules tab lists each used unit with the section it
  is declared in (interface / implementation) and fills the moment a unit is
  picked -- Browse, combo select or Fill, form or not. The declared-class list
  on the same tab was empty for every input (`ScanClassesDeclared` started its
  backtrack past the keyword and never met the `=`).

### Changed -- extractor 1.17.0-alpha / schema v23 (re-parses every index)
- Generic types and methods are indexed under their BARE name; the parameter
  list is in `symbols.generic_params`. Ancestor edges carry
  `ancestor_type_args` and resolve by arity before the scope rules:
  `TObjectList<T: class>` now climbs to `System.Generics.Collections.TList<T>`
  (was `System.Classes.TList`); ORM3's 134 `TMicObjectBase<I>` descendants
  resolve their base. `query --name` accepts `TList<T>`, and a dotted name is
  stripped per segment, so `Unit.TList<T>.Add` finds the METHOD (was the class).
  Arity counts PARAMETERS, not commas: `<T: class, constructor>` is 1 and
  `<S: IUnknown; I: IUnknown>` is 2, so edges onto constrained generics resolve.
- Nested-routine locals and inline `var` / `for var` declarations are
  `local_var` symbols parented to the innermost routine. Two sibling
  `for var Item: T in` loops of DIFFERENT element types leave `Item.M` calls
  unresolved (decline) rather than typing both from the first loop.
- `symbol_facts.reads_fields` / `writes_fields` include INHERITED fields
  (own first, nearest ancestor next) via the new `facts-inherited` index stage.
- `query ancestors --json` rows carry `type_args` ('' on a plain edge). The
  LSP's ephemeral store for a file no index owns now runs the `facts-inherited`
  stage too, so hover on such a file shows a same-unit inherited field in
  `Writes:`.

### Fixed
- `context --task "modify Class.Member"` resolves when exactly one symbol's
  qualified name ends with that dotted suffix (segment-aligned; an ambiguous
  `Class.Member` still declines). A RECORD's class surface lists every field:
  the lean DFM-component filter now runs only when the owner is a class, so
  `modify TTypeAncestor` no longer prints one field of eight.
- A property whose accessor is OVERLOADED (`read GetItem` beside two `GetItem`
  declarations) binds the overload whose parameter count is the property's index
  count (+1 for a setter); when the count leaves several, the access records no
  accessor and no call edge instead of the first-declared one (resolver 1.4.0, re-pinned).
- `FindSymbolsByExactName` (`query --name`) splits a dotted input per segment:
  `TList<T>.Add` finds the METHOD `gnB.TList.Add`, not the class, and a dotted
  path keeps only rows whose qualified name ends with it.
- `dataset-open-without-close` ignores a member named `Open` that is indexed, passed as
  an argument or assigned -- only a bare `X.Open;` / `X.Open();` statement is a
  dataset open. A record field `Open: TArray<...>` read as `AState.Open[i]` fired
  eight times on drag-lint's own source (INBOX 2026-09-17, section 2).
- `GetSymbolFacts` / `GetSymbolDoc` initialise a managed `Result` with
  `Default()`, not `FillChar` (leak when a caller reused the variable).
- `uses-report --name <pattern>` matching NO source unit now exits 2 with
  `ERROR: uses-report: no index passed contains a source unit named <pattern>`
  on stderr and writes no output file (an existing `--output` is left
  untouched). It used to print `0 source units, 0 rows written` and exit 0 --
  a complete-looking report against a corpus that did not contain the subject,
  while `outline` on the same file and DB refused. Converter gap 2026-09-16
  (`stats\draglint-gaps.log`, class `wrong`). Guard:
  `tests\autotest\run_uses_report_name_no_match.ps1`.

## v1.14.0-alpha -- 2026-09-17

### `Catches:` -- the exceptions a routine HANDLES (INBOX-report-exceptions-raised-and-handled, gap 3)

The managed facts block gains one line per routine with a `try..except`:
`Catches: EConvertError (dialog: ShowMessage); Exception (re-raise)` -- one
entry per (class, disposition), sorted by class name, deduped, capped at
`docs.max_handles` (default 8) with a visible `(+N more)`. An `else` arm
and a bare `except .. end` both count as `Exception`. Dispositions, first
match wins: `re-raise` (a bare `raise;` or `raise` of the handler's own
variable), `raises X` (the handler raises a DIFFERENT class -- the plan's four
did not cover the translation shape, and `swallowed` would misdescribe it),
`dialog: <name>` (a call on `docs.dialog_routines`, the witness spelled as
the source spells it), `empty`, else `swallowed`. Mined from SOURCE at doc
time on the raise miners' own comment/literal scan state (`TDocFactsBuilder.
MineHandlers` / `RenderCatches`), NOT an index-time `symbol_facts` column
-- no extractor bump, no reindex, and a handler in a comment or string literal
is never reported. The label is `Catches:`, not a second `Handles:`:
`Doc.SharedFacts` bounds a fact's slice in the flattened stored block by
label, so two lines under one label would collide there. New manifest keys
`docs.dialog_routines` (default the VCL four; `[]` is the off switch) and
`docs.max_handles`, read by `document`, `doc-drift`, `hover` and the
LSP through one `TDocHandlesOptions` threaded like the caps, so the writer
and the checker cannot disagree. `document --project` was run to a fixed
point on this repo in the same change (76 `Catches:` lines). Guard:
`tests\autodoc\run_doc_exception_handles.ps1` (27 assertions, RED-first).
### Property and field references RESOLVE (resolver 1.3.0-alpha; re-resolve every index)

A `member-access` ref naming a PROPERTY or FIELD (`FConnection.Connected`)
reached the resolve pass since v20b and was discarded there, because only a
routine could own a `call_edges` row -- so `find-callers --resolved` answered 0
for a property that a method on the same receiver answered 4 for, and
`lint-tree` reported "0 place(s)" when a public property with 207 dependents
was removed. Per the owner's ruling: the ref now binds to the member
(`refs.symbol_id`); a READ is also a resolved call to the read accessor and a
WRITE to the write accessor (a `call_edges` row when the accessor is a method
-- `call_edges` stays routine-only); a FIELD-backed accessor lists the access
as a use of that field. New `member_accesses` table (additive, no schema bump;
readers probe for it). `find-callers --resolved` on a property or field prints
`[certain, read]` / `[certain, write]` (JSON `mode`); `lint-tree` reports a
removed property's stale references and `property`/`field` leave
`not_reportable`. **Every index resolved before 1.3.0-alpha answers 0 for
properties until `index --all --resolve-only` (or its next `index`).** A bare
property access inside its own class (`if Flag then`) is a `read` ref, not
`member-access`, and is not bound by this change.
### convert-apply: unlinked source properties are warned by default, as "N of M instances", keyed by (source type, property)

A source property some converted instance carries that no `#link` carries and
no `#ignore` acknowledges is now warned ONCE per (source type, property):

```
TabcToggleBtn.Style: no #link carries it -- dropped on 20 of 20 converted instance(s); add a #link, or #ignore Style to accept the drop
```

Read the fraction, not the count: `2 of 20` is the two controls somebody
deliberately styled (`ParentFont = False`) and is the STRONGER signal; `20 of
20` is a structural non-mapping. Keyed by source type so two `#convert` blocks
both dropping `Style` are two rows, not one. `--format json` carries
`unlinked_source_properties` (rows), `unlinked_source_property_sites` (sum of
sites -- both keep their step-1 meaning) and an additive `unlinked[]`
(`from_type`, `path`, `sites`, `instances`); the warnings are `items[]` of kind
`unlinked-source-property`. `--no-warn-unlinked` drops the warnings and keeps
the count. Default-on because the number earned it: 2 distinct / 22 sites on a
real 36-link book.

### convert: `#link` between class-typed properties carries sub-leaves on TYPE IDENTITY

`#link Font <- Font` with `TFont` on both sides now carries every sub-leaf the
`.dfm` streams (`Font.Charset`, `Font.Name`, ...) automatically -- the five
hand-written `Font.*` lines become one. When the types DIFFER
(`OptionsImage.Glyph <- Picture`, `TdxSmartGlyph <- TPicture`) nothing is
carried implicitly and every dotted leaf must still be named, because an
invented target path is how a form stops loading. An explicit per-leaf `#link`
/ `#ignore` / `#remove` always wins over the carry; a carried leaf is reported
(`sub-leaf-carried` with `path` and `rule_line` in apply/1; `report.carried[]`
in `convert-reemit`) so the leaves nobody typed are visible. Not implemented:
the "target type is an ancestor of the source type" case. Two step-4b defects
fixed alongside: VCL-shaped dotted leaves (`Font.Size = 9` as one child) were
reported "absent from the F DFM", and class-typed containers were listed under
"defaults may diverge".

### duplicate-global-decl: LIBRARY tier

A project global whose NAME is also an interface-level global of a library
unit that the declaring file USES (interface or implementation `uses`;
`SysUtils` matches `System.SysUtils`) is reported -- masking an RTL name is
almost always a naming error. 2+ project units AND the library is the stronger
three-declaration message. Severity `warning`, NO autofix (only you know which
declaration is meant). Measured before the severity was final: 44 findings on
ORM3 CLIENT (every one a genuine RTL/WinAPI re-declaration), rule cost 1.6 s
against the 3.7 GB Win32 library.

### lint: two false positives fixed

* `hardcoded-ip-address` no longer reads a dotted-quad VERSION const
  (`YADF_MIN_VERSION = '1.0.6.6'`) as an IPv4 address. New rule predicate
  `(#in? @cap "nodeType" ["nameRegex"])` / `#not-in?` -- "some ancestor of the
  captured node has that type and its `name:` matches" -- documented in
  `rules\README.md`.
* `review-marker-unused` no longer fires on a `dl:ok` that IS suppressing a
  store-backed (project-scope) finding: the marker join keyed the finding's
  ABSOLUTE path against the scanned file's path as typed, so a relative `lint
  src\X.pas` never matched. Both sides are now normalised.
## v1.13.0-alpha -- 2026-09-16

### Fixed: `outline --file X` said no database resolved for a file `resolve-dbs --in X` found three for

Reported independently **twice** by the converter team (their own
`ConvRules.Usage.pas`, and ORM3's `COMMON\OBJECTS\iFOLDERS.PAS`):

```
resolve-dbs --in ...\iFOLDERS.PAS  -> Micronite2027, MicroniteMW1Service, TestMicroniteObjects
outline --file ...\iFOLDERS.PAS    -> "no project database resolves here"
```

Two statements about the same file at the same moment, and the second is the
false one -- the worse kind of false, because it names a **remedy** ("pass
`--db`") for a condition that does not hold, sending the reader after a missing
index instead of a resolution bug.

`DoOutline` resolved only through `AArgs.DbPath`, which is driven by
`--platform` / the cwd / the manifest default and knows nothing about the file
being read. `resolve-dbs --in` additionally runs a **membership probe**, asking
each candidate index whether it actually contains the file -- and that is what
finds a unit living outside its own `.dproj`'s folder, which is most of ORM3's
`COMMON\` and most of this repo (whose `.dproj` sits in `src\cli` and pulls in a
dozen sibling folders).

**Fixed as shared code, not a second copy.** Both verbs now call
`ResolveReadDbsForFileWith`; the manifest *load* stays with each caller (because
`resolve-dbs` honours `--config` and must exit 2 on a bad one) and only the
ordering is shared. `outline` then walks the resolved list and uses the first
index that actually holds the file -- the same walk `hover` uses -- because
"ordered first" is not "contains it", and answering from an index that does not
hold the file prints an empty outline indistinguishable from a file with no
symbols.

A file in **no** index is still refused (exit 2), never answered with an empty
outline.

Guarded by `tests\autotest\run_outline_resolves_from_file.ps1`, which asserts
the **agreement** between the two verbs rather than the implementation, so it
still fails if the logic is ever re-forked. Every invocation runs from a
**neutral working directory** -- run from inside the repo, cwd resolution alone
can find the index and the guard would pass against the unfixed build.

### Fixed: fourteen more read verbs silently MIGRATED the `--db` they were told to read

**This completes the breaking change v1.12.0-alpha announced for four verbs.**
Those four (`usages`, `typeat`, `deps-report`, `uses-report`) stopped migrating a
caller-supplied index; fourteen more were doing exactly the same thing and were
listed as `unaudited` in the guard that found them:

`hover`, `wiring`, `impact`, `slice`, `bench-context`, `generate-docs`,
`find-deadcode`, `check-unit --resolve-uses`, `cycles`, `uses-audit`,
`uses-fix`, `uses-fix` (sweep form), `generate-test`, `check-ast`.

Each opened the path read-write and called `.Migrate` before reading, so pointing
a *read* verb at an old index silently upgraded it on disk -- a write nobody
asked for, from a command that only claims to answer questions. All fourteen now
use `OpenReadOnlyStore` + `StaleDbRefusesRun`: a stale explicit `--db` exits 2,
says so on stderr, answers nothing, and **leaves the database at its original
schema**.

`run_migrate_site_guard.ps1` goes from `sites: 33  listed: 30  writes: 16
unaudited: 14` to `sites: 19  listed: 16  writes: 16  **unaudited: 0**`.

**The `uses-fix` pair is the one worth noting.** Both routines edit *source
files*, which reads like a write -- but the exemption list is only ever about
writes to the **index**, so both are read verbs and both were fixed. And
`uses-fix` reaches two different routines: with a `<unit>` target it is
`DoUsesFix`, with none it is `DoUsesFixSweep`, so it appears **twice** in the
test matrix or the sweep form would have gone untested.

Fifteen rows added to `run_explicit_db_strict.ps1`'s stale matrix (T5/T5b/T5c/
T5d). Every row is **argument-complete and was verified against a current
database first**: a verb that exits 2 *before* opening any database passes all
four checks without testing anything, which is the trap the existing
`uses-report` row already documents. `uses-fix <unit>` needs `--project` for
exactly that reason, so the fixture now writes a stub `.dproj` -- it only has to
exist, since the store is opened before the project is used. A named coverage
assertion fails with *which* row was dropped rather than an off-by-one.

### Fixed: `format` -- the verb that rewrites your source had no safety net, and `--dry-run` was a lie

`drag-lint format` overwrites a `.pas` in place. It was also the only verb with
**zero test coverage anywhere under `tests\`** -- a `Select-String` for
`TYadfFormatter|drag-lint format|yadf-path` over every runner returned nothing.
Four things were true at once:

* **`--dry-run` rewrote the file.** The flag parsed (it is global) and `DoFormat`
  ignored it, so a user who typed it *specifically* to avoid touching the file
  had the file rewritten anyway. `--diff` did not exist at all.
* **No verification.** A formatter that corrupted the file printed `Formatted:`,
  exited 0, and left the corruption on disk.
* **No version gate.** A YADF old enough to split inline `var` declarations ran
  happily.
* **Two hardcoded Win32 fallbacks** (`...\YADF\Win32\{Release,Debug}\...`) that
  could never resolve, since every YADF build on this box is **Win64** -- each
  carrying a `dl:ok hardcoded-absolute-path` review reading *"an
  existence-checked dev-box fallback, never the only source"*, which justified
  exactly the mechanism that made the original defect silent.

Now:

| | |
|---|---|
| `--dry-run` | resolves, version-checks, prints the binary it **would** run, writes nothing |
| `--diff` | formats a **copy** in a scratch dir and prints a diff; the original is never opened for writing |
| version gate | refuses YADF older than **1.0.6.6**, naming the found version, the floor and the path (**exit 4**, nothing written) |
| verification | re-parses after formatting and compares the **declared symbol set**; on divergence the file is **restored** (**exit 5**) |
| resolution | `--yadf-path` or `HKCU\Software\YADF\ExePath`. **No hardcoded fallback** -- both constants and their `dl:ok` markers are deleted |

Exit codes are now distinct (3 = no YADF, 4 = too old, 5 = corrupted and
restored) because "it did not format" is not actionable on a verb that rewrites
source.

**The gate reads the exe's VERSION RESOURCE, not `--version`.** Measured:
`YADF.exe --version` exits 2 with `unknown option --version`. The probe the plan
called for is not buildable; the resource needs no cooperation from YADF and
costs no subprocess. An **absent** version resource (a wrapper script) proceeds
with a warning rather than being refused -- refusing the unverifiable would
break `--yadf-path` for no gain, since the post-format verification protects the
file regardless.

Guarded by `tests\autotest\run_format_verb_guard.ps1` (21 assertions). The
version-floor pair uses the two **real** YADF builds on the box -- Release
1.0.17.0 (accepted) and Debug 1.0.3.0 (refused) -- rather than a stub, because a
`.bat` has no version resource and could never exercise a resource-based gate;
using both proves the refusal keys on the **version**, not on the binary's
identity. Those two assertions SKIP loudly where YADF is not installed. Note the
Debug build is *older in version* but *newer on disk*: mtime does not order
versions.

### Fixed: `convert-apply` blamed the `.dfm` when the real cause was "not indexed"

On a unit covered by no supplied `--db`, `convert-apply` printed, once per
instance:

```
btnTop: could not locate .dfm object block for "btnTop: TabcToggleBtn"
        in ...\VARINSP.dfm -- instance skipped        ... x20
```

That sentence is **false about the file**. The converter team verified the
`.dfm` was text (not binary) and that all twenty blocks were present at lines
4880, 14705, 17564, ... before concluding anything -- then spent a day
disproving three plausible readings the message invited (binary `.dfm`, nesting
depth, qualified-vs-bare `#convert` type) before finding the real condition:
`convert-apply` resolves `.dfm` blocks **through the index**, and the unit was in
no supplied index. Indexing it converted all twenty.

The lookup fails for two different reasons and the old text asserted the second
unconditionally. `Length(DfmFileSyms) = 0` discriminates them exactly -- which
works because `FindConvertInstances` reads the `.dfm` TEXT, so an unindexed unit
still produces instances to warn about at all.

**No behaviour change.** Requiring an index may be load-bearing and nobody asked
for it to be relaxed; instance counts and the skip/convert accounting are
identical. Only the sentence differs:

```
btnTop: MyForm.pas is not covered by any supplied --db; convert-apply resolves
        .dfm blocks through the index. Index it, or pass a --db that covers it
        -- instance skipped
```

The genuine case **keeps the original wording**, plus a clause naming the two
causes that remain once the index is ruled out (the object is absent, or the
index is stale). Replacing both branches would have traded one false claim for
another and made the real not-in-the-`.dfm` case undiagnosable.

Guarded by `tests\autotest\run_convert_apply_index_precondition.ps1`: the
converter team's own repro shape (a depth-1 and a depth-2 instance, since depth
was one of the disproved hypotheses), two positive controls, and a
**discrimination control** proving an indexed unit with an unknown object still
gets the original message.

### Added: hovering an INTERFACE now names what implements it

Hovering `var ABC: ImcSTATIONS;` answers `TmcSTATIONS`. Before this, hover on an
interface carried Used-by and Used-in-units and nothing about its implementors,
while `query descendants --of ImcSTATIONS` answered instantly -- the data was
indexed, and no surface carried it. Hover on the CLASS did not carry the forward
edge either: `Implements:` is a Phase-1.x doc-only fact.

Two lines, never merged, because a class that implements a contract and an
interface that extends it are different claims:

```
# pFIBInterfaces.IFIBObject
- Implemented by: TFIBCustomDataSet, TFIBDatabase, TFIBDataSet, TFIBQuery, TFIBTransaction, TFriendDatabase (+14 more)
- Extended by: IFIBConnect, IFIBDataSet, IFIBQuery, IFIBSQLObject, IFIBTransaction
```

**The autodoc carries the identical fact, by construction rather than by a second
implementation.** `document`'s managed block and `hover` both format through
`TDocRegions.FormatPhase2FactLines` -- the v(ADP2 T9) consistency lock -- so the
fact was added to `TDocFacts`, not to a renderer. Both lines are appended after
the last existing emitter, so already-documented blocks stay byte-identical but
for the new trailing lines.

**A shipping primitive could not answer half of it, and that is now on record.**
`FindDescendantNames` filters `s.kind IN ('class','type')` at BOTH hops of its
CTE, so an interface can be neither emitted nor **crossed** -- and crossing is the
half that is easy to miss. Measured on library-Win64: `query descendants --of
IFIBObject` printed `(none)` while `type_ancestors` held IFIBConnect,
IFIBSQLObject and IFIBTransaction. That filter is correct for its caller (it
backs the conversion editor's class pickers, which must never be offered an
interface), so its behaviour is untouched; the new fact uses a kind-aware
`FindDescendantNamesOfKind` whose walk admits interfaces and which filters only
what it emits. Logged as `wrong` in `stats\draglint-gaps.log`.

`query descendants`' `--help`, README and AI-USAGE entries now say **class**
rather than "type", and state the interface exclusion, instead of promising
something the verb does not do.

Guarded by `tests\autotest\run_hover_interface_implementors.ps1`, which ships an
**absence control** (an interface with no implementor must not have one
fabricated), a **cap control** (more implementors than `OVERRIDDENBY_CAP` must
report the truncation, not silently shorten), a **kind-separation control**
(a derived interface must not appear on the Implemented-by line), and a
**fixture control** (`query descendants` must see the fixture at all, so a red
run cannot be blamed on the feature when the fixture is what broke).

### Fixed: `query descendants` shipped without ever appearing in `--help`

`query descendants --of <ancestor>` -- the reverse of `query ancestors`, and the
query behind the conversion editor's control-class pickers -- appeared **zero
times** in the 341-line help banner. Its own sibling `ancestors` was documented.
It is now in `--help`, `README.md` and `docs\AI-USAGE.md`.

**The banner line is the smaller half of this change.** `run_docs_sync_guard.ps1`
existed precisely to stop this, and could not see it: check 1 enumerates
TOP-LEVEL verbs only (`Args.Command = 'x'` against `^  drag-lint <verb>`), and
`query` is in both, so the guard PASSED while a shipping subcommand stayed
invisible. That is this repo's founding DOCS-IN-SYNC failure -- "four shipping
verbs missing from `--help`" -- repeating one level down, inside the guard
written to prevent it.

New **check 10** closes the axis. The verb -> subcommand map is derived FROM
SOURCE by `Get-CliVerbSubcommandMap` in `tests\autotest\lib\CliFlagVerbMap.ps1`,
reusing the lexer and dispatch-closure machinery check 9 already uses for flags:
a subcommand binds to the verb whose dispatch closure reaches the routine that
compares it. A flat literal harvest would have been wrong -- it cannot tell
`query`'s eight from `selftest`'s fifteen. Measured: 28 literals, all bound,
across `query` (8), `selftest` (15), `workspace` (3), `export` (2). Subcommands
of a verb that is itself `$UndocumentedOnPurpose` inherit that exemption, so
`selftest`'s internals are reported as skipped rather than demanded.

Three positive controls ship with it, because every assertion is of the form
"this set difference is empty" and a broken derivation produces that for free:
a synthetic subcommand must classify as UNDOCUMENTED, a documented one must
classify as DOCUMENTED (otherwise the check is a guard that always fails), and
the derivation must bind known subcommands to `query`.

### Fixed: a `context` bundle from a BARE name silently omitted the target's body

`context --task "modify DoHover"` returned 870 bytes with **no `## Impl slice`**,
while `context --task "modify DRagLint.CLI.DoHover"` returned 5,035 bytes with
one. The bare form was not a miss -- it RESOLVED, and its own header said so
(`# Context bundle: modify DRagLint.CLI.DoHover`). It then dropped the one thing
a `modify X` task asks for: X's own body.

The bare-name fallback added earlier set `Result.QName` to the resolved
qualified name, so the HEADER became honest. Three consumers kept reading the
raw, still-bare `AQName` -- the class-surface parent, the impl slice and the
caller lookup -- and asked the store about a name it cannot match. The header
was fixed; the body was not. All three now use the resolved name.

This is the verb the token-saving path runs on, so the failure mattered more
than its size: an agent handed the short bundle edits a routine it never saw,
and nothing about the result looks wrong. Bare and qualified forms are now
byte-identical (5,035 bytes both).

An AMBIGUOUS bare name still resolves to nothing, deliberately -- picking one of
several same-named symbols would be a confidently wrong bundle, which is worse
than an empty one. Guarded, with that case pinned, by
`tests\autotest\run_context_bare_name_body.ps1`.

### Changed: the usage log records WHICH tool was replaced, and what the index cost

`stats\draglint-usage.log` gains two optional fields --
`ISO8601 what units_avoided tokens_avoided **tool tokens_used**` -- where `tool`
is `grep` or `read`. `stats\daily-report.ps1` now prints a per-tool breakdown
with a **net** figure (avoided minus spent).

The split exists because the two are not the same claim: for a GREP avoided the
saving is a genuine estimate, while for a READ avoided it is **measured** -- the
file's own size is a fact. The report labels each row's basis so a reader can
weigh it. Reporting `tokens_used` keeps the section honest; a saving that never
subtracts its own cost is marketing.

Pre-existing 4-field rows still count exactly as before -- the parser treats the
new fields as optional. Nothing was migrated.

### Docs: `AI-INDEX-FIRST.md` no longer tells agents to widen `--db` across projects

The published AI rule block still carried *"a cross-project question needs
several `--db` flags"* -- advice the owner **superseded on 2026-08-13**, and the
exact mechanism that wrote `dxXMLWriter`, `FireDAC.Comp.QBE`,
`Spring.Data.ExpressionParser` and `System.JSON` into YADF's shared source. It
now states the authoritative set (project DB + platform library, nothing else),
that authority is per QUESTION rather than per database, and that a genuinely
cross-project question is answered by SEPARATE runs correlated on an explicit
key -- never by widening one query's `--db` list.

The same file, `docs\AI-USAGE.md` and the global AI instructions also gain the
unbounded-`Read` rule: orient with `outline`/`context`, act with a targeted
`Read`, and never read a `.pas` over ~2,000 lines without first knowing which
lines you want.

### BREAKING (behaviour): a late-resolved type-alias ancestor now answers to BOTH names

**What changes for a caller.** `query ancestors --name T --of A` returns **True**
for strictly more `A` than before: when a heritage entry is a TYPE ALIAS that
resolves to a class, the ancestry closure now answers to the alias AND to the
class it resolves to. The alias name as written keeps answering exactly as it
did -- nothing that was True becomes False.

```
  before:  query ancestors --name TcxButton --of TCustomButton   ->  False
  after :  query ancestors --name TcxButton --of TCustomButton   ->  True
  before and after:
           query ancestors --name TcxButton --of TcxBaseButton   ->  True
           query ancestors --name TcxButton --of TControl        ->  True
           query ancestors --name TcxButton --of TCustomEdit     ->  False
```

`GetTransitiveAncestors` already late-resolved the alias and stamped the row
with the TARGET's symbol id, file id and kind -- so the walk DID traverse it,
which is why `--of TControl` was already True -- but it left `Name` as the alias
and the target's own NAME never entered the closure. Marked breaking because
every ancestry consumer reads this contract, not because a caller must change:
the change is purely additive, and a caller only sees answers it should always
have had.

* **`TTypeAncestor` gains `ResolvedName`** -- '' on every ordinary edge, the
  target class on a late-resolved alias. `Name` is untouched. The row COUNT and
  ordinals are untouched.
* **By-name ancestry matching moves to `TTypeAncestor.MatchesName`**, which
  consults both names. Callers that read `SymbolId` are unaffected -- they never
  read the new field.
* **`query ancestors --json` gains `resolved_name`** on every ancestor element;
  the text form renders `TcxBaseButton [class] -> TCustomButton`.
* Consumers widened to both names: `IsDescendantOf`, `ImplementsInterface`,
  LSP completion's type test, `IsTestRoutine`'s `TTestCase` climb, PropTree's
  `TComponent` test and its `--to-persistent` stop-class test, ProjectRules'
  `TDataModule` and behavioural-root climbs, and ClassMetrics' CBO/Ca ancestor
  exclusion (an ancestor reached only through an alias is no longer also counted
  as efferent coupling). `UnresolvedAncestorNames` is unchanged by construction
  (it reads only UNRESOLVED rows).

**Neither of the two obvious fixes was taken, and that is the load-bearing part.**
Overwriting `Name` with the target would have broken every consumer that
legitimately asks about the alias as written (PropTree's `ScopeSymbolFor`
resolves `A.Name` in the declaring class's unit scope). Appending a SECOND row
for the target would have put two rows on one symbol id, and
`CallResolver.LookupMethodOnType` counts matches ACROSS ancestor rows and reads
two candidates as AMBIGUOUS -- every inherited method would double and resolved
call edges would be REMOVED, which that code's own comment calls the one outcome
a resolution change must never produce. One row, two names.

Query-side only: **no extractor change, no reindex, and existing indexes get the
new answers as they are.** `DRAGLINT_VERSION` and `DRAGLINT_EXTRACTOR_VERSION`
are both unchanged.

Measured on `library-Win64`: the entire affected population is **6** heritage
edges naming an alias whose target is a class (`TcxBaseButton -> TCustomButton`,
`TMessage -> TMessageBase`, `TSkCustomPrinter -> TPrinterWin`,
`TEurekaStackList -> TEurekaStackListV7`, `TBaseTransportFilter ->
TFactoryObject`, `TFrame -> TFIBEditorCustomFrame`), every one a genuine
`X = Y;` declaration. The ambiguous `TFrame` still DECLINES to resolve, so no
wrong ancestor is grafted. **`query descendants --of TControl` is 2923 before
and after** -- unchanged by design: `FindDescendantNames` is a recursive SQL CTE
that never calls `GetTransitiveAncestors`, so the two verbs reach an alias by
different paths.

Guards: `tests\autotest\run_ancestors_alias_target_name.ps1` (asserts BOTH
directions -- the target became reachable AND the written alias name did not
vanish -- plus row-shape cases that fail the duplicate-row fix), and a new `A3`
line in `tests\autotest\run_descendants_alias_hop.ps1`, which had asked for it
by name. Closes `docs\INBOX-late-resolved-alias-keeps-the-alias-name.md` and the
converter team's ask 2 in `INBOX-forward-decl-shadows-real-class-declaration.md`.

### Fixed: the documentation generator's two owner-reported defects (PLAN-autofix-campaign 4.2, session 93 W4-M0)

Both fixes are RENDER-TIME. Raises are mined by a source-line scan at
`document` time (`TDocFactsBuilder.MineRaises` / `MineRaisesDetailed`), not
by the extractor, so neither bills `DRAGLINT_EXTRACTOR_VERSION`; both version
constants are unchanged.

* **`<exception cref="E">` is no longer fabricated from a re-raise.**
  `on E: Exception do ... raise E;` (ORM3 `BASICSF.CopyRecords`) documented the
  handler VARIABLE as a class. The scanners now record `on <Var>: <Type> do`
  bindings and resolve a bare `raise <Var>` to the declared type (most recent
  binding); a bare variable with no binding emits NO tag (absence over wrong),
  and `raise Unit.Class.Create(...)` names the CLASS instead of the unit
  (was `cref="System"`). `raise Class.Create('msg')` is unchanged, message
  included. `DRagLint.Doc.Facts`: `ResolveRaiseClass`, `RecordHandlerBinding`,
  `TBodyScanState.HandlerVars/HandlerTypes`. Guard:
  `tests\autodoc\run_doc_exception_reraise_var.ps1`.
* **An unmarked (hand-written) tag now survives `document --apply`
  byte-identical**, as `docs\AI-USAGE.md`'s provenance contract promises
  ("not its text, not its whitespace"). The repair path rebuilt every
  preserved tag from the parsed model -- blank runs collapsed, continuation
  lines trimmed, `<param name="Count">` re-spelled to the signature's `COunt`.
  Every preserve arm (summary, deprecated, param, returns, exception, example,
  see/seealso, since, remarks prose) now emits the author's own raw lines when
  they exist and say what the model says, with a whitespace-collapse compare
  as the safety net so every nested/duplicate/exotic shape falls back to the
  previous behaviour. `DRagLint.Doc.Regions`: `VerbatimTagLines`,
  `VerbatimRemarksProseLines`, `CollapseForCompare`, `EmitPreserved`. Guard:
  `tests\autodoc\run_doc_unmarked_block_byte_identical.ps1` (whole-line
  equality, ordered for the canonical shape, plus `strip(apply(x)) == x`).
  RESIDUAL, filed as `docs\INBOX-doc-preserved-tags-reordered.md`: the
  engine's fixed emission order still MOVES a `<returns>` written before the
  `<param>`s -- bytes preserved, position not; owner's call.
* **`document --strip` now removes the engine's own `<exception>` tags.**
  `ManagedTagCloser` never learned the `<exception` opener and the stripper
  did not know `AUTO_EXC`, so every generated exception tag survived `--strip`
  -- found by the new guard's inverse check. Both fixed in
  `DRagLint.Doc.Strip` (`MarkedTagMayHoldHumanText` keeps the D-4 exception
  for a human's text inside a bare-marker tag).

Sweep of sibling defects: `<returns>`'s `Observed: nil; Typed.` is the mined
`Result :=` list (`Typed` is a local in `uPLANLIST.LoadByID`) -- by design,
unlabeled. The `doc-drift` on `Core.Interfaces.pas:410` is "names facts in
unit(s) this index does not hold; not auto-fixed" -- the cross-project caller
union that `dl:shared` exists for, not a generator bug. Remaining raise
shapes filed as `docs\INBOX-doc-raise-shapes-still-unresolved.md`.

### Tests: the per-verb flag axis is now derivable, and the gap is measured (plan section 10)

`CLAUDE.md`'s DOCS-IN-SYNC table promises that **every flag a verb accepts is
listed on that verb's line**. Only the first half of that rule -- every verb is
listed -- was checkable: `ParseArgs` is verb-agnostic, so nothing in the parser
says which verb takes which flag, and `run_docs_sync_guard.ps1` check 9
therefore polices flags as SETS and records the per-verb axis as a follow-on.

**`tests\autotest\lib\CliFlagVerbMap.ps1` is that missing truth source**, from
source alone: flag -> `TArgs` field (the `ParseArgs` chain) -> reading routine
(`AArgs.<Field>`) -> verb entry routine (transitively, through the routines a
verb hands `AArgs` to) -> verb (the `Args.Command` dispatch arms). It does
**not** use the index, deliberately: the resolver walks `kind = 'call'` only
(`docs\INBOX-property-refs-never-resolve.md`), so a field reference never gets a
`refs.symbol_id` and a map built on those refs would be a ghost measurement.

It lexes before it scans, because a text scan of Pascal is wrong three ways and
all three are live in `DRagLint.CLI.pas`: comments there discuss `Result.Edges`
in prose, `PrintHelp` PRINTS the text `{$IFDEF}` from inside a `Writeln`, and
`:23773` is a real `{$IFNDEF WIN64}` whose dead arm must not contribute a
cell. A conditional symbol with no ruling keeps BOTH arms and is named, never
silently dropped.

**`tests\autotest\run_flag_verb_map.ps1` proves the derivation and reports the
gap.** MEASURED against the deployed banner: the code consumes **439** (verb,
flag) cells and **124 of them, across 33 verbs, are absent from that verb's own
`--help` block** -- 51 of the 124 being the same seventeen lint/autofix/doc
flags repeated on `lint-project`, `check-ast` and `lint-all`, which the banner
today factors onto the `lint` line. Closing that is a banner-design decision
with an owner's name on it, so **the guard does not land red over it**: the gap
is printed in full every run and RATCHETED against the recorded baseline, so it
can grow no further silently. What the guard does hard-fail on is the
derivation -- four planted cases (a read in a comment, in a string literal, in
an inactive `{$IFDEF}` branch, and a positive control that the same read IS
found when it is none of those) and four structural assertions, each encoding a
defect measured while building the map: a qualified `TFbSnapshot.Run(AArgs.X)`
read as a call to the DISPATCHER (which silently gave two verbs all 161 flags),
`Run`'s interface forward declaration matched instead of its implementation
(zero verbs, every downstream set legitimately empty), the four multi-line
dispatch arms scoring as unresolved, and a branch's GUARD read of
`Result.Command` counted as a binding (which handed `--dir`/`--root`/`--unit`
to nearly every verb).

The map independently reproduces the prediction the plan recorded for it:
`--size-guard-mb` and `--force32` are consumed by exactly `index`, `query`,
`lsp` and `serve`, and appear on none of those four verbs' lines.

### Docs: README and AI-USAGE now name every `--help` flag (plan 7d, unguarded by design)

The flag long tail is closed: re-derived against the deployed banner (162
flags), `README.md` lacked 27 and `docs\AI-USAGE.md` 45 -- more than the 16/34
the plan recorded, because the banner has grown since (walk scoping, size
guard, `lsp` client tokens, `--no-seealso`, `shutdown`). Both now lack only
`--n`, which the guard's prose regex cannot see by construction (it requires
two characters after `--`). Each new cell says what the flag is FOR, in the
row of the verb that takes it: walk scoping and `--force-reparse`/`--no-skip`
on `index`, `--size-guard-mb`/`--force32` wherever a DB is opened,
`--parent-pid`/`--stdio`/`--clientProcessId` on `lsp`, `--no-seealso` and
`--since [--base-dir]` on `document` (AI-USAGE previously listed `--seealso`
as if it were still the opt-in), `--with-rules`/`--compile` on `lint-tree`,
`--layers` on `lint-project`, and the `preprocess-file`/`ghost-check`/
`pp-profile`/`fb-snapshot` flags in AI-USAGE's diagnostic section. **Check 9's
F4 scope is unchanged**: the guard still demands only the promoted set, and
this pass is not a guard obligation.

### `drag-lint shutdown` -- a maintenance control channel for lingering `lsp` engines (owner request 2026-09-14)

**An engine started in `lsp` mode now listens on a per-user, per-session
named pipe** (`\\.\pipe\drag-lint-ctl-<sid>-s<session>-p<pid>`, explicit DACL
for the creating user only, remote clients rejected, never a TCP port) that
answers exactly two messages: `status` (pid, versions, the databases it holds)
and `shutdown`. Until now nothing could ask an engine another process spawned
to let go of an index or of `drag-lint.exe`: LSP `shutdown`/`exit` rides the
editor's own stdio, `--parent-pid` and the Job Object fire only when the
spawner dies, and `ide-release` reaches the Delphi plugin but not a VS Code
server. The alternative was `TerminateProcess`, which leaves `-wal`/`-shm`
sidecars and in-flight work behind.

**New verb `drag-lint shutdown [--db <f>]... [--wait <sec>] [--dry-run]
[--all] [--force]`.** Discovery is the pipe namespace itself (no instance file
to go stale); `--db` keeps only engines holding that index; `--dry-run` lists
and changes nothing. An asked engine stops reading, closes every store, replies
`exiting` and exits 0 -- measured: no sidecar left, database byte-identical.
An engine inside a request answers `busy <method>` and keeps running (verb
exit 1); `--force` escalates to `TerminateProcess` ONLY after that refusal and
says `ESCALATING`. Every honoured or refused request is audited (asking pid +
exe, time) on the engine's stderr and in
`%LOCALAPPDATA%\drag-lint\control-channel-audit.log`. Only `lsp`-mode engines
listen -- ONE gate, `ControlChannelEnabledFor`, provisional pending the
owner's answer; widening is additive. New unit `DRagLint.Core.ControlChannel`;
`run_control_channel_guard.ps1` (RED against 1.12.0-alpha) with positive
controls: a killed reader DOES leave `-shm`, the DACL reader DOES see an
Everyone ACE, `serve` does NOT listen, a stray message stops nothing.

### The extractor never downgrades an index; the LSP server is a reader (owner rulings 2026-09-14)

**`index` and `index --all` REFUSE a database built by a NEWER extractor.**
The fingerprint gate compared for inequality only, so an engine whose
`DRAGLINT_EXTRACTOR_VERSION` was OLDER than the stamp (the VS Code extension's
private copy sat at 1.15.0 while the canonical engine had just written 1.16.0
in a 7-hour re-parse; a stale CLI on PATH is the same shape) re-parsed every
file with the older extractor and stamped the database DOWN -- exit 0, evidence
gone. Now: engine older than the stamp -> exit 2 (`index --all`: the section
fails), both versions named on stderr, file byte-identical, no flag overrides
it (`--rebuild` and `--force-reparse` would still produce a downgraded index).
Compared SEMANTICALLY (`CompareDottedVersions`, new unit
`DRagLint.Core.Versions`): `1.100.0` is above `1.16.0`, which a string
comparison gets wrong. A NEWER `schema_version` refuses the same way, and
`TSQLiteSymbolStore.Migrate` raises `EIndexNewerThanEngine` before its first
DDL as the net under every other writer. `run_index_never_downgrades.ps1`
(RED against 1.12.0-alpha; positive control: an OLDER stamp still re-parses).

**`lsp` opens every `--db` READ-ONLY and never migrates it.** Until now the
server opened each database writable and ran `Migrate` (DDL), so every editor
held a writable, migrated connection to the project index and the 2.98 GB
library index, and an editor on an older engine migrated the database it was
only meant to read. A `--db` whose schema predates the engine is refused on
stderr with the read verbs' actionable line and skipped; the stores behind it
still serve. Each opened store is announced on stderr with the engine's
version, its extractor version and the index's stamp, so an engine/index skew
is visible in the editor's engine log. `run_lsp_reader_guard.ps1`: a full
session leaves a project DB byte-identical, a v12 DB named first is refused
and untouched (positive control: `index` on the same file moves its md5).

**The read-only connection names the journal mode the file already has.**
`TSQLiteSymbolStore.Connect`'s read-only path asked for WAL unconditionally
(and its comment claimed the mode was untouched); FireDAC runs
`PRAGMA journal_mode = <param>` on every connect, so every read verb and the
LSP rewrote a rollback-journal database's header (byte 18: 1 -> 2). Now the
header is read first (`HeaderSaysWal`, exported from
`DRagLint.Storage.FileMembership`, the same reading W1 used for the
membership probe). Pinned by `run_lsp_reader_guard.ps1` C2.

**`circular-uses` no longer infers an edge from a DOTTED, un-indexed unit's
last segment.** `FireDAC.Phys.SQLite` fell through to stem `sqlite` and became
an edge to `DRagLint.Storage.SQLite`, so every unit opening a FireDAC
connection reported a phantom 2-unit cycle. The stem fallback now applies only
to an unqualified name (`uses SQLite`), which is what the unit-scope-name map
is for. `run_circular_uses_message.ps1` pins both halves.

### A forward-declaration stub no longer shadows the real class in a BY-NAME pick

DevExpress forward-declares its classes (`TcxCustomButton = class;`) and
declares them for real further down. Both are `kind='class'` rows; the stub has
no heritage, no members, no `type_ancestors` rows -- and the lower id.
`FindSymbolsByQualifiedName` already ordered a body before a stub, but the
BY-NAME lookup (`FindSymbolsByExactName`) ordered by `qualified_name` alone,
which the two rows share, so every consumer that takes the first class-kind
row by name started at the stub. Measured on library-Win64:
`query ancestors --name TcxCustomButton` -> `(none)` while
`--of TControl` on the same class said True.

The by-name pair now carries the same body-before-stub leading term (then
`qualified_name`, so two REAL declarations in two units keep their order).
One change, every first-pick consumer: `query ancestors --name`, the
abstract-instantiation class pick, `typeat`'s any-store lookup,
virtual-method hiding (`ResolveTypeSymbolId`) and `wiring`'s form lookup.
A class whose ONLY row is a stub still resolves as a class with no ancestors.
`run_forward_decl_shadow.ps1`, RED against 1.12.0-alpha.

### `query descendants` crosses a type alias standing in heritage position

`TcxBaseButton = TCustomButton; TcxCustomButton = class(TcxBaseButton, ...)`.
The alias row owns its `type_ancestors` edge since member C, but the
descendants CTE joined `kind='class'` at every hop, so the alias never entered
the name set and everything below it was silently absent: 2918 `TControl`
descendants on library-Win64 without `TcxButton`, so the conversion editor
could not offer it. Now 2923, `TcxButton` present, and an alias NAME is never
emitted (an alias is not a class). Strong aliases (`= type X`) carry no
heritage row and are neither crossed nor emitted.
`run_descendants_alias_hop.ps1`, RED against 1.12.0-alpha.

The converter note that reported both blamed the stub for both symptoms; the
stub is invisible to `descendants` (no ancestor rows, name-walked), and its
symptom B (`OptionsImage` a bare leaf in `proptree`) did not reproduce on
either library index with either engine -- proptree routes every pick through
`BodyOf`. Found while guarding: the late alias resolution in
`GetTransitiveAncestors` keeps the ALIAS name on the resolved row, so
`TcxButton --of TCustomButton` is False while `--of TControl` is True. Filed,
not fixed here (`INBOX-late-resolved-alias-keeps-the-alias-name.md`).

### `usages`, `typeat`, `deps-report` and `uses-report` no longer MIGRATE a stale `--db` in place

Handed an explicit `--db` at an old schema, the four verbs opened it
read-write, ran the full schema migration on it (measured: schema_version
12 -> 22, 4 tables -> 31, 28 KB -> 320 KB, journal delete -> wal) and then
answered from it -- exit 0, nothing on either stream. Against the 1.4 GB
library index that is minutes under a write lock while the operator believes
they ran a read, and afterwards the evidence that the index was ever stale is
gone, so the refusal C3 introduced could never fire for them.

They now open every `--db` read-only through the same path as the other read
verbs, and a stale EXPLICIT `--db` is **refused (exit 2)** with the schema gap
and both migrate commands on stderr -- the contract every other multi-db verb
already had. A stale manifest-resolved db is still skipped, not refused.
`run_explicit_db_strict.ps1` T5d now covers all seventeen verbs.
(`uses-report` is `deps-report`'s twin -- the same `OpenStores` shape -- and
the original measurement missed it.)

A new guard, `run_migrate_site_guard.ps1`, pins the shape rather than the
four instances: every `.Migrate` call in `src\cli` must sit in a routine on a
named exemption list, with a reason. The list may only shrink. It records
sixteen verbs that migrate BY CONTRACT (`index`, `rename`, the lint family,
the self-tests) and fourteen read-shaped verbs that still carry the same defect
(`hover`, `slice`, `cycles`, `generate-docs`, `check-ast`, ...) -- listed so
the guard is green for the work that is done and red for the work being undone
again, not as an endorsement.

### The membership probe no longer rewrites a database's journal header

`DbContainsFile` (what `resolve-dbs --in`, `lint`, `query unit-usage` and
`query type-usage` use to ask "does this index hold this file?") asked FireDAC
for `JournalMode=WAL` unconditionally, so probing a rollback-journal database
flipped its header to WAL -- a write, from a function documented read-only.

The obvious fix -- drop the parameter -- would have been worse: FireDAC runs
`PRAGMA journal_mode = <param, else Delete>` on EVERY connect, so an absent
parameter converts every real (WAL) index back to a rollback journal on each
probe, or fails BUSY under a live LSP reader and reads as "not mine". The
probe now reads the mode from the SQLite file header and asks for that, so
the pragma is a no-op in both directions. `run_project_db_resolve.ps1` (6d)
pins both: a rollback-journal fixture stays `delete`, a real index stays `wal`.

Not changed: `TSQLiteSymbolStore.Connect`'s read-only path still passes WAL
unconditionally, so a read verb that OPENS a stale non-WAL database (rather
than merely probing it) still flips its header. Its own comment says the
journal mode is untouched; it is not. Recorded, not fixed here.

## v1.12.0-alpha -- 2026-09-14

**Two breaking changes.** Both are about a command that used to succeed while
doing less than the caller asked for: a `--db` that did not exist was dropped
and the run reported success anyway, and `default-resolved` -- a receipt for
work that already worked -- buried the four kinds a human must act on inside
`items[]`.

Note on numbering: **v1.11.0-alpha was prepared but never published** (version
bump and CHANGELOG only -- no tag, no release), so this release carries
everything since the last published one, **v1.10.1-alpha**.

### `--help` lists every flag the CLI accepts, and the guard now enforces that

19 flags were accepted by `ParseArgs` and printed by `--help` nowhere, so a user
reading the banner could not discover them. 12 are now documented; 7 are
recorded as deliberate exemptions with a reason each (verb-is-itself-exempt,
back-compat alias, or test-harness entry point).

Newly listed: `--exclude-under`, `--include-only`, `--max-file-kb`,
`--no-use-ignore`, `--no-sql-ms`, `--deep`/`--shallow` (all `index` walk
scoping), `--scan-libraries` (named as the alias it is), `--size-guard-mb` and
`--force32` (they apply wherever a db is opened, so they went in the `Databases`
block), `--clientProcessId` (`lsp`), and `--no-seealso`.

**One banner line was WRONG, not merely incomplete.** It read "add `--seealso`
to any document mode to emit `<seealso cref>` links". `DocSeeAlso` has defaulted
to True since the flag became the default; `--seealso` is a kept no-op and
`--no-seealso` is the real switch. A reader following that line would have
concluded the links were off.

`tests\autotest\run_docs_sync_guard.ps1` gains **check 9**, which polices flags
the way it already polices verbs: every accepted flag must be in `--help` or
exempt (both directions asserted, so the exemption table cannot outlive what it
exempts); no `--help` flag may be a phantom; no prose doc may name a flag
`--help` does not carry; and every flag the banner PROMOTES -- its COMMON
QUESTIONS block, its Output/CI block, and anything on five or more verb lines --
must be named in README and `docs\AI-USAGE.md`.

That last rule is narrow on purpose. Demanding all ~147 flags in all three
documents is ~50 doc cells now and two more per flag forever, in documents whose
job is orientation; README says in its own voice that the authoritative flag
list is `--help`. A guard that fails because `--parent-pid` is missing from
README is a guard someone weakens, and this repo holds that a rule which is on
but ignored is worse than one that is off.

It found a real gap on its first run: `--enable`, `--profile` and `--fail-on` --
the lint CI contract -- were absent from the document written for agents. Now
documented there.

Also new: **F0**, which compares the deployed exe's `--help` against `PrintHelp`
in source and says "rebuild first" instead of reporting doc drift. The exe is
not tracked, so the guard had been comparing two points in time.

### BREAKING: `default-resolved` leaves `items[]` for its own `resolved_defaults[]`

`convert-apply --format json` gains a top-level `resolved_defaults[]` array, and
`default-resolved` no longer appears in `items[]` or in `reemit_notes[]`.

It is the one kind that is a RECEIPT rather than a remainder -- it records work
that already succeeded -- and the only one whose volume scales with the SIZE of
the form rather than with what is wrong with it. The converter team measured
**~2,156 of these against at most 1,229 real properties** on a single form. In
`items[]`, which is the array their contract tells them to dispatch on, that
buried the four kinds a human must act on under work that had already worked.

Six typed keys per entry -- `instance`, `from_path`, `to_path`, `value`,
`rule_line`, `line`. **`to_path` and `value` are newly recoverable**: they
existed only inside the prose before, so reading them meant parsing English.
`kind`/`field` would be constant on every entry, `file` is the document's own
`dfm`, and `text` carried nothing that is not now a typed key.

The array is always present (`[]` when empty) and is **disjoint from `items[]`
and from the six arrays** -- a consumer summing those six to predict
`items.length` must not add it in. Text mode prints a one-line count instead of
the entries.

**Why it stays `apply/1`.** Adding a key is additive by the stated rule; a kind
LEAVING `items[]` is not covered by it. The repo's closest precedent (the
`default-superseded` rename, where "a consumer pinned to it sees the kind
disappear") shipped as a `!` commit with no bump because nothing consumed it.
Re-measured the same day rather than inherited: zero code hits in `src\tools\`,
and the converter side's own note states the editor calls no `convert-apply`
yet. With a real consumer this would have been `apply/2`.

Measured on the way, and it corrects a documented limitation: **an owned part's
absent-because-default property IS resolved and reported**, exactly once, under
the part's own instance name. `AI-CONVERT-RUNBOOK` said otherwise; that sentence
was about `HandleNested`, which re-runs a part with the PARENT's trees, and not
about the instance loop, which is how a part actually reaches `apply/1`.

`convert-reemit`'s own JSON (`report.defaultsResolved`, camelCase, no `schema`
key) is a different surface and is unchanged.

### BREAKING: an explicit `--db` that does not exist now refuses the run

Most verbs did `if not TFile.Exists(Db) then Continue` -- they dropped a `--db`
the caller had named, answered from whatever remained, and exited 0 with nothing
on either stream. `convert-scaffold --db app --db lib-typo` drafted rules from a
corpus smaller than the operator asked for, `convert-validate` then passed them,
and `convert-apply` rewrote a form on that basis, each step reporting success.

Reported by the converter team against `proptree`; an audit found **40 sites, 31
needing the change**, including three `query` subcommands -- so `query` was not
self-consistent -- and:

* **`lint <file> --db <missing>` silently dropped every store-backed rule and
  reported FEWER findings.** Measured on `DRagLint.CLI.pas`: 429 findings with a
  real index, 422 with a missing one, identical exit code, silence on both
  streams. "I ran the linter and it was clean" could be false for an invisible
  reason.
* **`lint-all` and `serve` CREATED the database they were told did not exist** --
  SQLite makes an empty file for a path opened for write, so a typo manufactured
  a brand-new, authoritative-looking, entirely empty index that then answered
  "nothing found" convincingly.

Now: every missing path is named on **stderr** with its position (`--db #2 of 3`)
and the repair command, stdout stays empty, and the verb exits 2. All 28 verbs
route through one helper, `ExplicitDbsExist`, so strictness cannot drift per-verb.

**Manifest-resolved runs (no `--db`) are unaffected by construction** -- the
helper reads only the explicit list, and `TDbSelect.Resolve(ARequireExists=True)`
already dropped absent files there.

Errors move from stdout to stderr for `query` and `query --text`, which were the
two strict verbs writing to stdout. stdout is the document under
`--format json|sarif`; **exit 2 is the machine-readable signal, not the prose.**

### BREAKING: an explicit `--db` at an OLD SCHEMA now refuses the run too

The other half of the same hazard, with a different cause: the file is there, but
it was written by an older build. 19 multi-db loops did `if not RoOk then
Continue` -- they skipped the stale store and answered from the rest, exit 0.
And the CLI contradicted itself, because single-db verbs already refused: `outline
--db <v12>` exited non-zero while `query --db <v12> --db <good>` quietly dropped
it. The same database, two contracts, decided by which verb you happened to run.

Now a stale database the operator named with `--db` refuses the run: the reason
and BOTH migrate commands go to stderr, stdout stays empty, exit 2. This is the
2026-08-13 ruling applied where it had never reached -- *a stale DB is not
authoritative, and the answer is to rescan, not to report*. Manifest-resolved
runs still skip a stale sibling, which is what the caller asked for.

**The cost, stated plainly:** an operator whose standing `--db P --db L` list has
a stale L is blocked on every verb until they reindex.

Also fixed, and the reason `--format json` could break on a stale index: the
`index schema vN < vM` line went to **stdout**. Measured across 13 verbs, 11
printed it there -- into the middle of the JSON or SARIF document they were
writing. Both emitters (`OpenReadOnlyStore` and `OpenWritableStore` -- the latter
is the one `proptree` actually hits, since it opens writable by default) now write
to stderr.

Two things the measurement corrected on the way:

* **`usages`, `typeat` and `deps-report` MIGRATE a stale `--db` in place** --
  schema 12 to 22, 4 tables to 31, 28 KB to 320 KB, exit 0, silence. They call
  `Store.Migrate` on whatever they are handed, against the documented policy of
  never migrating someone else's gigabytes as a side effect of a read. There are
  37 such call sites; these three were measured. Out of scope for this change and
  NOT fixed here -- the guard's T5d pins the no-migration property for the 13
  verbs it covers, so a regression into them is caught.
* A stale index still answers `DbContainsFile`, so `query unit-usage` and `query
  type-usage` probe membership BEFORE checking the schema. They refuse correctly
  once the stale index actually holds the file, which is the realistic case.

## v1.11.0-alpha -- 2026-09-11

### Tier-3 compile: 382 s -> 30.1 s on a 207-dependent unit

* `lint-tree --compile` ran ONE dcc invocation per dependent. It now compiles
  once, via a generated probe unit in the shadow directory whose `uses` clause
  names every dependent, with a capped re-run per independent breakage root.
* The tier-3 compiler never dropped `<BDS>\source` from `-U` although its
  sibling always had -- the two builders had drifted. dcc was recompiling the
  RTL from source on every invocation and dying before it reached the unit under
  test, which is why 216 of 219 findings were `F1026` on `.inc` files and none
  were about the user's code.
* `-I` is now set at all. It never was, so every include (`Spring.inc`,
  `cxVer.inc`) failed to resolve. Built from the same filtered list as `-U`.
* Cloud-backed roots (OneDrive and friends) are excluded from both flags by
  string. Enumerating them stalls dcc; `DRAGLINT_EXCLUDE_ROOTS` is the hatch for
  other providers.
* The project's own `<DCC_DcuOutput>` is on `-U`, so prebuilt DCUs are reachable.
* `check-unit` and tier 3 now share ONE builder instead of two drifted copies.

### Plugin fixes found by in-IDE testing

* **The interface fan-out had never once run.** `CheapHash`/`CheapBufferHash`
  are wraparound hashes and the design-time package compiles with `-$Q+`, so
  both raised `EIntOverflow` on every call. Hidden by a bare `except` with an
  empty body AND by a test harness that compiled with overflow checks OFF; all
  three plugin harnesses now build with `-$Q+ -$R+`.
* **The IDE could not exit.** `AggregateDiagnostics` held the provider lock
  across a minutes-long run while `UnregisterDiagnosticProvider` needed it on
  the main thread. The lock now covers only the list copy.
* A fan-out launch the worker could not start was silently lost; it is taken
  back and retried.
* The live runner analysed RAD Studio's own sources if you opened one -- a
  217 KB RTL file started a run that held the lock for 625 CPU-seconds.

### lint-all

* Progress no longer sits at 100% while thirteen further phases run; the scan
  scales to 90% and each phase reports itself by name.
* Findings go to a `drag-lint lint-all` tab, nested under one row per run
  (`<Project>-lint-all-<date>-<time>`), instead of flat in the Build tab.

### About

* Reports YADF / YADFOT / YADFSetup versions, resolved through the IDE's own
  Known Packages.
* "Check for Updates" compares against GitHub releases numerically, field by
  field -- a string compare puts 1.10.1 below 1.4.0. Offline reads as
  "unknown", never "up to date".

### Rules

* `criticalsection-not-released` understands `TMonitor.Enter/Exit` (was 12 of
  the 13 errors in the plugin project, all false).
* `referenced-never-set` counts a member call on a field as a write.
* `dfm-property-not-declared` reads `DefineProperties` pseudo-properties:
  321 findings on ORM3 CLIENT became 2.

### Extractor

* `DRAGLINT_EXTRACTOR_VERSION` 1.15.0-alpha -> 1.16.0-alpha, discharging the
  deferred re-parse for unit-qualified routine references.
## v1.10.1-alpha -- 2026-09-07


**Upgrade if you use `document --apply`.** v1.10.0-alpha and every release
before it could DELETE documentation you wrote. Two independent defects did it,
both fixed here, both reproduced on real source before a line was changed.

### `document --apply` no longer deletes prose a human wrote

Two shapes destroyed authored text. Neither announced itself: the run reported
success, and the words were simply gone from the next diff.

**1. A stacked doc region swallowed its neighbour's prose.** Two `///` blocks
with no blank line between them were read as one, and the second declaration's
authored text was absorbed and lost.

**2. A `<summary>` carrying the engine's marker but holding YOUR words was
deleted outright.** If you typed into a generated stub without removing its
`<!-- drag-lint:auto -->` comment -- the ordinary thing to do -- the engine read
the marker as proof the tag was its own, found it had nothing to refill the tag
with, and removed the whole thing. Measured on this repo's own source: 53 words
of a developer's explanation, gone in one sweep.

The fix is a new ownership marker, `<!-- drag-lint:auto sum -->` (`AUTO_SUM`),
which says "this summary's body is the engine's HARVESTED prose". That
distinction was not expressible before, and without it two situations are the
same string:

| you see | what it means | correct behaviour |
|---|---|---|
| marker + your words | you typed into a stub | **KEEP the words, drop the marker** |
| marker + harvested prose whose source comment was deleted | the engine's own text, now orphaned | **REMOVE it** |

Reading the old marker either way broke one of them, which is why this needed a
marker and not a smarter guess. It is the third time the same answer has been
reached here, after `AUTO_TYPE` and `AUTO_EXC`.

**Nothing is asked of you.** Existing marked summaries migrate on the next run
with no content comparison and no edits to your source: a summary whose comment
still yields a harvest simply takes the ordinary refill path and comes back
re-marked. Measured on this repo: 103 of 103 migrated. Only the genuinely
ambiguous case (marker present, nothing left to harvest) falls through, and it
fails SAFE -- your words are kept.

`--strip` follows the same rule, so it cannot become a second route to the same
loss.

### `query find --decl-contains` -- search the declaring source line

Finds clauses the extractor does not model, by searching the DECLARING SOURCE
LINE rather than the symbol table. 97 matches in 298,982 candidates on the
Win32 library index in 18.9 s.

### IDE plugin: save-triggered refreshes are queued, not spawned

`refresh-findings` was launched detached from both the save hook and the idle
tick, with nothing to coalesce or serialise it. A measured live session showed
**32 spawns, ~20 of them inside 9 seconds**; since each one recompiles units,
the LSP started into that load and its `initialize` took 101 s against a 45 s
timeout -- surfacing as *"LSP initialize handshake failed"*, about a handshake
that had actually succeeded.

It now goes through the job queue with a per-database coalesce key, so a burst
of saves collapses to one pending sweep and cannot collide with a reindex
holding the WAL lock.

Also in the plugin: the caret line selects its corresponding finding in the
drag-lint panel.


### doc-drift compares an inbound list as a SET, so reordering is not drift

Owner ruling, 2026-09-06: *"Order is not important. We should compare parts.
I.e. all parts (lines) are there and not missing, then the Documentation is OK.
If unit is used by several projects then the order might change and this is
OK."*

What prompted it: `document --apply` rewrote a facts block by SWAPPING TWO
`Used by:` entries and changing nothing else, after which `doc-drift` called the
block stale and FIXABLE while `document --qname` said "up to date (no change)" --
the checker and the writer disagreeing about a block whose CONTENT was never
wrong. Restoring the original order by hand cleared the finding, which is what
proved the order was the whole of it.

`TSharedFacts.BlockDrifted` already knew how to do this: it has compared inbound
lists as SETS since 2026-08-13, for units marked `dl:shared`. The only thing
keeping every other unit on a whole-block byte compare was an early `Exit`. That
`Exit` is gone, so the set comparison is now what every unit gets.

Three things deliberately did NOT change, and the new guard pins each:

* an entry the FRESH render found and the source does not record is drift, for
  every unit -- that asymmetry is how a genuinely new caller gets written down;
* the reverse (an entry only the SOURCE records) is still forgiven ONLY on a
  `dl:shared` unit, where another project may legitimately have written it. On
  an unmarked unit it is a stale entry, and is still drift;
* the RESIDUAL -- `Calls:`, `Complexity:`, everything that is not an inbound
  label -- keeps byte-compare semantics. Order-insensitivity was ruled for
  used-by; nothing about it makes a wrong `Calls:` line right.

A DUPLICATED inbound label falls back to the byte compare. `ParseBlock` keys its
map by LABEL, so a block carrying two `Called from:` elements collapses to ONE
entry set and the other silently leaves the comparison -- harmless under a
whole-block byte compare, a hole under a set compare. NOT hypothetical:
`run_doc_drift_unseen_units`' CONTROL-1 plants exactly that shape and went RED
on the first battery after the set compare landed, which is what that control
exists for. Falling back is this unit's documented direction ("if a block cannot
be parsed confidently ... the answer is the byte compare").

New guard `tests\autotest\run_doc_drift_order_insensitive.ps1`, RED-checked: on
the pre-change engine exactly ONE assertion fails (the reordering one) and all
FOUR controls still pass -- dropped entry, invented entry, duplicated label, and
a tampered non-inbound line -- so the widening is not the drift rule being
switched off.

**A PREDICTION THIS REFUTES.** The note carrying the 1229-edit autodoc backlog
recorded a guess that an unknown but possibly large share of those edits were
pure reorderings, so this fix might shrink the sweep substantially. Measured:

```
  pre-A1 engine          1229 edits / 91 files
  with A1                1243 edits / 92 files
  with A1 + this fix     1228 edits / 91 files
```

**One edit.** The fix is in the CHECKER; the 1229 comes from the WRITER, which
decides to propose an edit by byte-comparing its merged output. Making the
checker order-insensitive does not stop the writer re-emitting a list in a
different order, so the sweep is the same size it was and the writer's churn is
still unsolved. Recorded in the backlog note rather than left as a hope.

On this repo the change removes exactly one finding: 3874 -> 3873
(doc-drift 617 -> 616).

### A raised exception now documents its MESSAGE, not just its class

`TCompileChecker.SpawnAndCapture` documented itself as "Raises Exception" and
threw away the only useful half. The raise miner now keeps the message literal,
so the generated tag reads:

```
<exception cref="Exception">CreatePipe failed; CreateProcessW failed: %d</exception>
```

ALL the messages for a class, not the first. One `<exception cref>` is emitted
per class, but a routine routinely raises one class from several places --
SpawnAndCapture raises `Exception` twice. Taking the first would pick by source
order, and a reader seeing one message would reasonably conclude it was the only
one.

`TDocFactsBuilder.MineRaisesDetailed` is a SECOND miner, parallel to
`MineRaises` rather than a widening of it: `MineRaises` feeds Doc.Drift's
`ddExceptionNotRaised` as a deduped, case-insensitive SET of class names, and
changing that shape would change which findings that rule produces.

**The message needed its own ownership marker, and that is the whole story of
this change.** Ruling D-4 decides who owns an `<exception>` body by EMPTINESS:
marked-and-blank is the engine's (regenerate it, and delete it when the `raise`
goes away), marked-with-text is a human's (keep the words, drop the marker). The
moment the engine wrote a message into that body, its own output became
indistinguishable from a human's -- pass 2 took the preserve path, re-emitted the
tag without its marker, the file changed on every run, and a deleted `raise` no
longer deleted its tag. `run_doc_exception_cref` caught all three.

That is the same breakage `DESIGN-2026-08-10` records for typed `<param>`
bodies, with the same cause -- ownership INFERRED from content rather than
stated -- and it takes the same fix: a second explicit marker,
`AUTO_EXC = '<!-- drag-lint:auto exc -->'`, meaning engine-owned regardless of
what follows. **D-4 is untouched** and still governs a plain `AUTO_MARK` tag, so
a human's text inside one is as safe as it was. Like `AUTO_TYPE`, `AUTO_EXC` is
deliberately not a superstring of `AUTO_MARK`, which means every consumer must
search for it explicitly -- `RegionFullyEngineOwned` did not, and a comment whose
only content was a mined exception survived after its `raise` was deleted.

New guard `tests\autodoc\run_doc_exception_message.ps1`, RED-checked against the
pre-change engine. It pins the limits as well as the wins: a message on a later
line than the `raise` (the case the cross-line scan state exists for) IS
captured; a `raise` inside `{ }` or after `//` is NOT (this repo has fabricated
an `<exception cref>` from commented-out code before); and a concatenated or
`Format(...)` message captures the first literal verbatim, recorded as observed
behaviour so the day it changes the test says what changed.
`run_doc_exception_cref` gained an assertion that the message is carried, so it
now fails against an engine that silently stopped mining.

This repo's own report is unchanged at 3874 findings (22/1413/2431/8).

### C1b: the flow oracles now live on the store, and the flow checker is 36% faster

C1a (v1.10.0-alpha) memoised the three flow oracles that had no cache at all,
but every memo was a LOCAL of `TFlowChecker.Check` -- which runs once per FILE,
so each file re-paid every cold miss. C1b moves them onto the symbol store
(`ISymbolStore.FlowOracles`, a `TFlowOracleCache` created and freed with the
store and cleared where `FAnchorCache` is cleared), so a callee resolved once is
resolved for every file that calls it.

Measured on ORM3 (566 files, the attribution corpus -- a small corpus cannot
size a large one, and this repo understated the win by 3x):

```
FlowChecker.Check     35.89 s -> 22.99 s   (-35.9%,  63.4 -> 40.6 ms/file)
  oracle owns         17.58 s ->  8.27 s   misses 3968 -> 1327  (26.9% -> 9.0%)
  oracle param-mode    4.41 s ->  0.96 s   misses 7045 -> 2133  (10.3% -> 3.1%)
lint-all TOTAL       251.67 s -> 236.70 s  (-5.9%)
```

The three TYPE oracles (record-def, record-type, managed-type) did not move at
all, and that is by construction rather than a disappointment: their keys carry
a FILE ID, so there is nothing for a store-lifetime memo to share. They were
lifted anyway, because a file id means nothing except relative to the store that
issued it -- keeping them in a process-wide global would have let two stores
collide on the same integer.

`oracle owns` is the honest asterisk. Its misses fell 67% while its SECONDS fell
53%, and on this repo's smaller corpus they fell 41% for a 5% time saving: the
misses that C1b removes are the CHEAP repeats, and what remains are the ones
that force a fresh parse of the callee's declaring unit. The plan's headline
("46.88 s of a 71.54 s checker") was the size of the SLOT, not the size of the
prize.

### A self-check for the memo, and the defect it caught

`DRAGLINT_VERIFY_ORACLE=1` recomputes every cache HIT through the uncached path
and raises `EFlowOracleMismatch` on disagreement; `=break` corrupts the cached
answer first so the check is SEEN to fail. Both are documented in
`docs\AI-USAGE.md`, which now has an environment-variable section -- it had
none, so the sibling `DRAGLINT_VERIFY_GEN` had gone undocumented too.

**It earned itself on the first real run.** On DataCopy it raised three times on
key `copy#0`, cached `pmConst` against a fresh `pmUnknown`. The cause was in
this change: the param-mode key lower-cased the callee name, but the answer is
computed from `FindSymbolsByExactName`, which matches BYTE-EXACTLY first and
only falls back to a case-insensitive lookup when that finds nothing. So
`Copy(...)` and `copy(...)` resolve to different symbol sets -- and DataCopy
writes both spellings, 93 and 44 call sites. The key was LESS SPECIFIC than the
thing it cached. It is now case-sensitive, matching `owns`.

That defect was already latent at C1a's per-file scope; it needed both spellings
in ONE file to bite. What matters is how it was found: **the byte-identical A/B
passed on all three corpora WITH the bug present.** An A/B can only see entries
the linted files happened to exercise consistently, which is exactly why a
persisting memo needed a verifier and a per-file one did not.

The other four keys were audited against the same question and are sound: `owns`
was already case-sensitive over the same lookup, and the three type keys carry
raw type text where their computations trim or fold it, so those keys are MORE
specific than their answers.

### Gates

* Full battery **479 pass / 0 fail / 0 timeout of 479**, 30.7 min.
* The autodoc fix was RED-CHECKED against the unfixed build, and its guard
  carries a positive control asserting the engine still writes its facts in the
  same run -- without which an engine that documented NOTHING would have passed.
* Two guards that pinned the OLD `<summary>` behaviour as deliberate were
  reversed on an explicit owner ruling and re-pinned to the new rule, with the
  reasoning recorded in each. Neither was weakened.
* The 91-file documentation sweep over this repo's own `src\` was re-run and
  measured at **0 authored words lost**, down from 154 and then 54 in the two
  preceding attempts. The metric carries its own positive control.
* No extractor or resolver change: neither `DRAGLINT_EXTRACTOR_VERSION` nor
  `DRAGLINT_RESOLVER_VERSION` moves, and **no index re-parses are owed**. Both
  surface digests were re-baselined without a version bump, having been proven
  comment-only (253 and 633 doc lines changed, zero code lines).

* **Byte-identical** `lint-all` output, OLD vs NEW, on all three corpora
  (this repo, DataCopy, ORM3 -- 56,486 findings on ORM3).
* **Zero** `EFlowOracleMismatch` under `DRAGLINT_VERIFY_ORACLE=1` on all three,
  with the verified report byte-identical to the plain one (a raise makes
  `lint-all` SKIP the file, so a mismatch would show up as a shorter report even
  if nobody read stderr).
* `tests\autotest\run_flow_oracle_memo.ps1` -- new, and RED-CHECKED against the
  unfixed engine before being trusted: it fails there with misses scaling
  exactly 3x (2 -> 6 for both oracles, one caller unit to three) and with the
  `=break` fault going uncaught. Its fixture calls shared callees from three
  byte-identical caller units, so V2 measures cache LIFETIME rather than fixture
  size.
* This repo's own report is unchanged at **3874 findings (22/1413/2431/8)** --
  the new code adds none.
* No extractor change: `DRAGLINT_EXTRACTOR_VERSION` does not move and **no index
  re-parses**.

### Known issues

* A managed facts block can name users of a type that no longer exist;
  `doc-drift` reports it as `fixable` and the fix does not clear it. Affects
  classes/records/interfaces, not enums.
* A managed `<para>` can swallow the `<seealso>` tags below it and grow on each
  run. Seen once across this repo's `src\`; repaired here, engine fix pending.
* Repeated `document --apply --reindex` runs reorder inbound lists once before
  settling. Cosmetic -- membership and truncation are unaffected.

## v1.10.0-alpha -- 2026-09-06

**The release where a `.dfm` stopped being read as a complete document.** Delphi
does not stream a published property whose value equals its declared `default`,
so an ABSENT property is not an unknown -- most of the time it is a value that
can be read straight off the declaration. The converter had been treating absent
as unknown, which made it pessimistic about exactly the properties that are most
often at their default.

**No schema change, no extractor change.** Schema 21,
`DRAGLINT_EXTRACTOR_VERSION` `1.10.0-alpha` and `DRAGLINT_RESOLVER_VERSION`
`1.1.0-alpha` are all untouched: everything below is resolved at QUERY time, so
**no index re-parses** because of this release.

> Note for anyone reading the two version strings side by side: as of this
> release `DRAGLINT_VERSION` and `DRAGLINT_EXTRACTOR_VERSION` are BOTH the
> string `1.10.0-alpha`, and that is a coincidence, not a coupling. They are
> independent constants -- the extractor one moved on its own schedule and last
> changed in the 2026-08-30 extractor batch. Do not infer from the match that
> bumping one bumps the other.

### lint-all is 17% faster, and the flow checker 42%

`FlowChecker.Check` was 38.3% of a `lint-all` run. It is now **26.6%**.

Profiling the five flow ORACLES -- the store-backed predicates the dataflow
lattices ask about ownership, parameter modes and type categories -- found
**three of them with no cache at all**, at a 100% miss rate. `IsRecordType`
recomputed `ResolveTypeCategory` **46,236 times** in a single run of this repo's
own corpus. Memoising them within a file:

```
FlowChecker.Check   123.79 s -> 71.54 s   (-42.2%)
lint-all TOTAL      322.88 s -> 268.68 s  (-16.8%)
```

The largest single component was one nobody had predicted: the
`definite-assignment replay` phase fell **32.56 s -> 1.46 s**, having been
almost entirely oracle traffic rather than replay work.

**Findings are byte-identical.** The change was gated on a full `lint-all`
output comparison across the corpus -- same findings, same order, same summary
line. The memos are scoped to one file and cleared on entry to each file's
check, so no answer can cross a file or a database.

The profiling counters ship enabled and print under `DRAGLINT_PROFILE`; only the
printing is gated, so the measured code is the shipped code.

### A project index now tells you when it holds rows it cannot refresh

A project database can contain files that are not members of that project --
historically from pointing a folder scan at a project DB, which widened its
scope permanently. Two individually correct behaviours combined badly:
`index --project` walks the compile closure, so it never visits a non-member;
and eviction is deliberately bounded to the project's own roots, so a shared
database never has another project's rows silently deleted.

The result was a freshness warning that could never be cleared, on every run,
advising a command that could not possibly work. On this repo's own self-index
that was **81 of 199 rows**.

`index --project` now reports them, without deleting anything:

```
scope: 81 indexed file(s) are outside this project's compile closure
(NOT evicted -- they lie outside every eviction root; pass --rebuild to drop them):
```

and the freshness note is honest about its own limits, naming `--rebuild` as the
only remedy that applies to those rows. Nothing is deleted: dropping them
changes what `lint-all` reports on, which is the operator's decision, and
`--rebuild` remains the way to make it.

### Guard and tooling fixes

* **`--help` verbs are now held against `README.md` and `docs\AI-USAGE.md`.**
  The docs-in-sync rule always named all three surfaces, but nothing checked the
  two prose ones against the verb list -- which is how `--castlib` came to be
  documented in `--help` and neither doc. Two verbs (`migrate-dbs`,
  `shared-unit`) were missing from AI-USAGE and are now documented.
* A test that asserts the ORDER of two output streams was reading them through
  two OS pipes merged in drain order, which reordered about 10% of the time.
  It now captures through a single handle.

### A .dfm is SPARSE

`#default` is a real fallback again. A source property that is absent because it
sits at its declared default now RESOLVES, and the resolved value is emitted
explicitly rather than silently dropped. Two new report kinds carry it:
`default-superseded` and `default-resolved`.

> **Renamed after this release.** `default-superseded` became
> **`default-rule-superseded`** on 2026-09-08, at the converter team's request:
> "default" meant our `#default` RULE DIRECTIVE in this one kind and the Delphi
> `default` CLAUSE in the three beside it. A consumer pinned to the old spelling
> sees the kind vanish rather than change. Nothing had built against it yet,
> which is why it was taken immediately.

`#when` now matches a resolved default exactly as it matches a streamed value,
so a mapping over an enum finally fires on that enum's own default.
**`mapping-source-absent` is correspondingly NARROWED** to the only case where
nothing can honestly be said: absent, and no clause to resolve it to.

**`#else` fires when the source value RESOLVED -- present, or absent and carried
from its declared `default` -- and no `#when` arm matched.** It stays gated OFF
in the one case where nothing can be resolved (absent AND no usable default),
because firing it there would invent a target value out of nothing.

D2 therefore makes `#else` fire in strictly MORE cases than before, not fewer:
an absent leaf with a `default` clause now resolves and can reach it, where
previously it went straight to `mapping-source-absent`.

> **CORRECTED 2026-09-08. The two paragraphs above previously said the exact
> reverse** -- that `#else` "now fires only when the source is absent AND has no
> usable default", and that a `#when` catching an enum's default by way of
> `#else` "will stop firing". Both were wrong, and the second described a
> behaviour that never existed: before D2 an absent leaf did not reach `#else`
> either. The CODE and the tests were right throughout
> (`DfmReemit.pas` `EvaluateMapping` exits before the `#else` check when
> `ResolveLeafValue` fails; `run_dfm_reemit.ps1:392` pins it). The converter
> team caught it while relabelling their `#else` UI to match this text, which
> would have put the false statement in front of users.

`stored` is honoured. `Vcl.Controls.pas` declares
`Color ... stored IsColorStored default clWindow`; with `ParentColor` set,
`Color` is omitted regardless of value, so resolving it to the declared default
would write a wrong value AND clear the inheritance.

### Enum casts EXECUTE, and `.castlib` has a grammar

A `#link` carrying a `: Cast` suffix now translates its value through the
`.castlib`'s `enum` blocks instead of copying it verbatim. The `.castlib` parser
moved into the engine so it can read one, and a new `--castlib <file>` flag on
`convert-apply` and `convert-reemit` names it. **Without `--castlib`, a
cast-bearing `#link` passes the value through UNCHANGED.** A value with no `map`
and no `else` reports the new `enum-cast-unmapped` kind.

### `--castlib` is now in README and AI-USAGE, where it was missing

The flag shipped in `--help` but appeared in neither `README.md` nor
`docs/AI-USAGE.md`, so a reader of either could not discover that a cast-bearing
`#link` silently passes its value through without it. Both now document it.

> `convert-reemit` remains deliberately undocumented, and this release does NOT
> change that. It is classified as an internal stage of the conversion pipeline
> in `run_docs_sync_guard.ps1`'s `$UndocumentedOnPurpose` list. That guard is
> two-directional and refused an attempt to document it during this release --
> correctly. **Open question for the owner**, not decided here: session 69 gave
> `convert-reemit` a user-facing `--castlib` flag and the converter team may now
> want to run it directly to debug a rule. If so, it should be promoted to the
> public surface and the exemption dropped; until someone decides that, it stays
> internal.

### Fixes

* Four ways default-resolution wrote WRONG values into a form, two of them
  reproduced by running the engine at exit 0: owned-part recursion resolved a
  child `#link` against the PARENT's defaults, set defaults were truncated into
  malformed DFM, and `#remove` was not honoured.
* `overwrite-before-read` now counts a read inside a NESTED routine.
* `run_index_all_jobs_spawns_workers` asserted a coin flip: it sampled the
  process table on a run lasting 235-780 ms, while one sample costs about as
  much, so it got exactly one poll. It now asserts the parallel path's own
  summary line, which is deterministic.
## v1.9.0-alpha -- 2026-08-31

**The release where three checks stopped asking for things the caller could not
do.** Every change below came from a downstream project that MEASURED rather
than asserted, and the version number moved specifically so those reports stay
unambiguous: v1.8.0-alpha was never tagged, but it had already been quoted in
bug reports, and reusing the string for a materially different binary would make
"which build were you on?" unanswerable.

**No schema change, no extractor change.** `SCHEMA_VERSION` 21 and
`DRAGLINT_EXTRACTOR_VERSION` 1.9.0-alpha are both untouched, so **no index
re-parses** because of this release.

### An absent resolver stamp is stale

A grandfather clause treated a database with no `resolver_fingerprint` as
current, on the reasoning that "protection begins at the next resolve". There is
no next resolve -- the run writes the stamp on its way out, so every later run
matches. It did not defer protection, it cancelled it for every index predating
the stamp.

Measured: `index --all` across 31 project sections printed
`resolve: calls skipped` **25 times**, ran the calls pass **0 times**, and
stamped all 31 as current. Forcing the pass afterwards on one of them took
`refs.symbol_id` from **4,522 to 28,011**.

**The miss was self-concealing, so upgrading is not enough.** Once the stamp is
written no build can tell the pass never ran. Any index touched by v1.8.0-alpha
must be repaired with **`index --all --resolve-only`** -- which is also fixed
here, because `--all` accepted the flag and silently dropped it.

### Rules that could not be satisfied

* **`unsafe-shellexecute` on `CreateProcess` was unsatisfiable.** It tested only
  whether `lpCommandLine` was a literal and never looked at
  `lpApplicationName`, while advising "use a fixed literal" at severity ERROR --
  advice unavailable to any caller passing a path. The rule now turns on whether
  a **shell** interprets the line: a non-nil `lpApplicationName` is ordinary
  argument passing and is silent; a nil one still reports, and names the
  interpreter when there is one. Real injection still fires, with an achievable
  remedy in the message.
* **`method-pascalcase` flooded xUnit suites** -- 330 findings on one test
  project, 71% of its report. `Subject_does_the_thing` is not a style lapse when
  the runner prints the method name. Now exempt on DUnitX-attributed methods
  (`Test`, `TestCase`, `Setup`, `TearDown`, ...), scoped by the **attribute**
  rather than by the project so casing lapses in test *helpers* are still
  reported.
* **`unused-unit-in-uses` is `info`, not `warning`** -- interim. The reporting
  project commented out 23 candidates and compiled: 20 safe, **1 broke the
  compile** (`TStringHelper` methods are declared in `System.SysUtils` and the
  unit named no other symbol from it), **2 built clean and were unsafe at
  runtime** (EurekaLog units working through `initialization`; removing the
  call-stack provider yields crash reports with empty stacks). Wrong ~13% of the
  time toward breaking the product is not a warning. Downgraded rather than
  suppressed -- the 20 true positives are real -- and the message now names all
  three blind spots. It returns to `warning` once type-helper calls resolve to
  their declaring unit and a DFM-instantiated class counts as a use of the unit
  that registers it.

Together these took that project's test-suite report from **463 findings to
133**.

### Known, and deliberately not changed here

* `hardcoded-absolute-path` still fires on fixture literals that nothing opens
  (73 findings). The fix is dataflow to a filesystem operand, not a test-project
  exemption.
* A `dl:ok` marker on a **wrapped** statement lands one line below the finding,
  so the site reports twice and the marker is called dead. Accepted; it belongs
  in the marker matcher, where it fixes every rule at once.
* **Flow analysis has no CFG edge from a statement to its enclosing `except`**,
  so an initialiser read only by the handler looks like a dead store. Acting on
  that advice introduces a crash, because Delphi does not zero locals. A
  severity downgrade was proposed and declined: the rule is correct in shape, so
  demoting it would hide true positives in exactly the code where a dead store
  is most likely to be real. The missing edge is the fix.

## v1.8.0-alpha -- 2026-08-31

**The release where the linter learned to ask what a dependency actually is.**
142 commits since v1.7.0-alpha. Five new rules, and not one of them is about
style: they ask which unit really depends on which, and why. Underneath them the
extractor stopped losing whole classes of reference that the compiler resolves
without difficulty -- a gap that had let a "safe to delete" check clear a const
the build needed.

**No schema change.** `SCHEMA_VERSION` is 21 before and after.
**178 rules across 16 categories**, 23 auto-fixable.

> ### ONE FULL RE-PARSE IS OWED.
> `DRAGLINT_EXTRACTOR_VERSION` moved **1.6.0-alpha -> 1.9.0-alpha** over three
> bumps in this window, so every index re-parses once on its first run under this
> build. The charge is for real extraction changes -- references that were being
> dropped -- and not for the version number; the split introduced in v1.7.0 is
> what keeps that difference legible. `tools\reindex-all.ps1` runs the libraries
> and the project sections in parallel, and per-file resume means an interrupted
> walk continues rather than restarting.

> ### AND ONE RE-RESOLVE, WHICH IS NOT THE SAME CHARGE.
> `DRAGLINT_RESOLVER_VERSION` is new in this release and stands at
> **1.1.0-alpha**, so an index stamped `r=1.0.0-alpha` re-derives its edges once.
> That costs **minutes**, not hours, and it happens automatically on the next
> `index` run -- or on demand with `index <dir> --db <db> --resolve-only`. The
> whole point of the second stamp is that this is no longer priced as a re-parse.

### Extraction: references the index was silently dropping

Each of these is a reference the compiler resolves and the index did not hold,
which means `find-callers` and every delete-safety query answered "nobody uses
this" about a name that was load-bearing. They were found by four different
routes, and one of them was a broken build.

* **A const in a TYPE position emitted no ref.** `TArr = array [1..CBound] of
  Integer`, `F: array [0..CBound] of Byte`, `TStr = string[CLen]`,
  `TSub = 0..CHigh` -- all silent. The filed note called it "array bounds"; the
  measurement widened it before any code was written, because case labels and
  const initialisers look like the same family and are fine. It surfaced when an
  owner-ruled const deletion was pre-checked against `refs`, came back SAFE, and
  broke the ORM3 build with E2003 plus two cascades.
* **`with A, B do` emitted `A` only.** Slots 2..n of a multi-entity `with` were
  dropped entirely.
* **The library expression of an `external` directive** emitted nothing.
* **Array ELEMENT types** in a type declaration or a global var
  (`TArrT = array [0..3] of TPayload`) emitted no type use, though the same
  declaration as a record or class field did.

Measured across three corpora, the batch adds 0.05-0.07% more refs and removes
none -- 361 new rows on ORM3 CLIENT, 116 on SERVER, 107 on the self-index.

### Resolution: edges that existed but bound to nothing

* **Helper-method calls now resolve.** 887 of 1,118 helper-member call refs bind
  to a real target, up from **zero**. A record or class helper's methods were
  invisible to the call graph.
* **An ENUM-typed receiver can now be typed**, which is what makes enum helpers
  resolve at all.
* **A call through a plain type alias** (`TFoo = TBar`) now resolves to a real
  edge instead of stopping at the alias.
* **The lint walk resolves conditionals** the way the index side always did, so
  the two no longer disagree about which branches exist.

### New rules: coupling, not style

| rule | question it asks |
|---|---|
| `global-only-uses-edge` | is an interface-section global the ONLY reason A depends on B? Then relocating it deletes the uses edge. |
| `uses-global-census` | how HEAVY is a uses edge -- how many of B's globals does A actually touch, out of how many B declares? Deliberately not the same question as the one above. |
| `duplicate-global-decl` | the same name declared at interface level in two units -- const, var, type, record, class, interface, enum or routine -- so which one compiles depends on uses order. |
| `with-hides-outer-symbol` | a `with` block silently shadowing an outer name. Found ORM3 `Assign` methods that copy nothing. |
| `stat-gated-destructive` | requested by DataCopy: a destructive act gated on a stat that can go stale between the check and the act. |

`global-only-uses-edge` names the cure precisely rather than always saying
"inject": only an INTERFACE-typed global earns that word, because a Boolean
cannot be registered in a container. Its design-time DFM demotion is a blessing,
so it now requires positive evidence -- a form binding to a datamodule's style or
image list is legitimate; binding to its query or event handler is the finding.

**`duplicate-global-decl` now covers every kind `uses` can put into scope**, not
just `const` and `var`. Its own message -- *which one compiles depends on uses
order* -- is exactly as true of a type, and the report that prompted this was
about importing a global TYPE that already existed elsewhere. Measured on ORM3
before widening: the rule saw 10 of 28 duplicated interface names on CLIENT and
10 of 26 on SERVER. It immediately found `TARecTDistr` declared as
`array [1..500]` in one unit and `array [1..100]` in another, and `Bool` as
`Bytebool` against `Longbool` in a vendored library.

Two guards came with it. `Register` is excluded by name -- it is Delphi's
design-time registration protocol, declared in 134 ORM3 units, and the finding
listed all 134 paths in one message. And the site enumeration is now capped at
six with an "and N more" tail: a report line nobody can read is the same defect
as a rule that floods, it just arrives as one row instead of many.

**`uses-global-census` now states the RATIO, and skips forms.** It said how many
globals a reader draws; it now also says how many the used unit declares, plus
its DFM object count. Neither number alone answers "consolidate, inject, or
leave it": 7 of 9 is a unit that travels with you, 7 of 206 is one you are
dragging in for almost nothing.

A used unit that has a `.dfm` is now skipped **unless its root object descends
from `TDataModule`**. A form opened from a button cannot be injected without
fighting RAD -- the designer and the DFM both assume the concrete class -- so
reporting it is advice nobody can act on; a datamodule usually can be resolved
through a container. That needed an ancestry climb rather than a name test: the
DFM root's stored signature is its own class, and 0 of 61 roots on ORM3 CLIENT
contain "datamodule". Measured before shipping -- 61 roots, exactly 2
datamodules, and `uStyles` is one, so the canonical 26-edge case survives while
~43 plain-form edges go quiet (161 -> 118 on CLIENT).

The acknowledgement is now `// dl:unit <unit> accepted`, which reads better in a
uses clause; `// dl:census-ok <unit>` keeps working, because an acknowledgement
someone has already written must not stop working when the wording improves.

### `exceptions-sync`: bare raises become named classes

`raise Exception.Create('...')` gives every failure in a codebase the same type,
so no caller can catch one without catching all of them. This release turns that
into a two-part workflow, and the split is the design rather than an accident of
where the code sat.

```
exceptions-sync --db <db> [--config <cfg>] [--apply] [--json]   -- dry run by default
lint <f> --db <db> --fix --fix-rule raise-bare-exception [--apply]
```

* **The unit WRITER is a verb**, because its input is the project-wide harvested
  message set and its output is one file -- neither of which is a per-finding
  fix-it.
* **The call-site rewrite is a fix-it** and stays on `lint --fix`, so it remains
  reachable as an IDE code action. `raise-bare-exception` joins the auto-fixable
  set, 22 -> 23.

**The persisted map is the unit itself.** Each generated declaration carries its
raw message in a same-line `//` comment, and the normalised form of that comment
is the key -- so a human can rename a mediocre generated class and keep its
binding. A `//` comment and never a brace one: a message containing `}` would
end a brace comment, and writing this unit's own header tripped exactly that
trap.

Two defects were found by running `--apply` twice against ORM3, and neither was
reachable from a fixture:

* **A message ending in a space could not survive its own read-back.** The
  comment is written verbatim and read back with `Trim()`, and 11 of ORM3's 78
  real messages end in a space -- so the second run rewrote the unit while
  correctly reporting `0 class(es) added`. Every message in the fixture was tidy.
  Now canonicalised at write time.
* **A configured ancestor declared in ANOTHER unit never reached the `uses`
  clause**, so the generated unit did not compile.

`--json` emits one document on stdout with the prose on stderr, so the verb is
scriptable without parsing English.

### Staleness that could not be detected

`DRAGLINT_EXTRACTOR_VERSION` answers *"would this build PARSE bytes
differently?"* and a bump costs a ~5 hour re-parse. The resolve pass asks
*"would this build DERIVE different edges from parses it already holds?"* and its
remedy is minutes. One stamp cannot answer both, and measured against real
history it got both wrong **in opposite directions**: 19 resolve-only commits
each demanded a full re-parse, while 42 resolve-write commits -- one every 2.2
days -- moved nothing and left every index silently stale.

* **`DRAGLINT_RESOLVER_VERSION`**, scoped by FUNCTION rather than by directory,
  because no line through the tree separates the two questions. The manifest is
  derived from what each routine WRITES, then closed over the callees the autodoc
  facts already record -- not from a name regex. Eleven exclusions each carry a
  reason.
* **`schema_meta.resolver_fingerprint`**, written beside `indexer_fingerprint`
  so it rides the same guarantee: only a run whose resolve completed stamps it.
  A mismatch JOINS the terms that force a re-resolve rather than replacing any of
  them -- it is the one that fires when nothing on disk changed but the code
  deriving edges did.
* **`index --resolve-only`** -- re-derive every edge without walking a single
  file. Both halves matter and either alone would pass for the wrong reason: it
  must not walk (or it is `index` wearing a flag), and it must still resolve
  (with the walk skipped, every other term in the resolve gate is false).
  **`index --all` honours it too** -- it accepted the flag and silently dropped
  it, which mattered because `--all` is the only command that reaches every
  section.

**An ABSENT stamp is stale, and getting that wrong cancelled the whole
feature.** Both staleness checks were written as `(PrevRfp <> '') and (PrevRfp
<> CurRfp)`, grandfathering a database with no stored value on the reasoning
that *"protection begins at the next resolve"*. There is no next resolve: the
run adopts the current stamp on its way out, so every later run matches. The
clause did not defer protection, it **cancelled** it for every index that
existed before the stamp shipped -- which, in this release, is all of them.

Measured before the fix: `index --all` over 31 project sections printed
`resolve: calls skipped` **25 times**, ran the calls pass **0 times**, printed
`Resolver changed` **0 times**, and stamped all 31 as current. Forcing the pass
afterwards on one of them took `refs.symbol_id` from **4,522 to 28,011** -- 84%
of the resolved rows had been missing from a database reporting itself freshly
resolved.

The miss was also **self-concealing**, which is what made it expensive rather
than merely wrong: once the stamp is written, no later build -- including a
fixed one -- can tell the pass never ran, because the only signal it has now
agrees. Recovering an index stamped by an affected build therefore needs
`index --all --resolve-only`, not an upgrade.

The old comment justified the grandfather clause as being "like the indexer
fingerprint". That analogy does not carry: the indexer has per-file mtime/sha as
an INDEPENDENT staleness signal, so grandfathering its fingerprint blinds
nothing, while the resolver stamp is the only signal there is.
`run_resolver_stamp_absent_is_stale.ps1` pins four cases, and the third is not
optional -- a matching stamp on an unchanged corpus must still SKIP, or the fix
degenerates into "always re-resolve" and the 2,252s-to-17s saving is gone.

This is not theoretical. On 2026-08-30 a sequence re-ran all 31 project sections
specifically to pick up a resolve fix, and the calls pass executed in **three of
them** -- incremental scope is decided by changed FILES, and a changed resolver
is not a changed file.

### `refs.symbol_id` is populated

`refs.symbol_id` was NULL on **every row of every index** -- 0 of 543,482 on ORM3
CLIENT, across all eight ref kinds -- while `INDEX-SCHEMA.md` documented
`refs.symbol_id -> symbols.id` as a working join. Every consumer was name-joining
whether it meant to or not, and a name join cannot separate two same-named
symbols. It is also why `GetReferencedSymbolIds` returned nothing, leaving the ID
half of `unused-public-symbol` and `unused-private-member` as dead code nobody
had noticed. The documented join now matches 7,593 rows on this repo's index,
against 0 before.

Two limits, both deliberate and both stated in the schema doc so the column is
not over-trusted: **only `certain` edges** (writing one of several plausible
targets would launder a guess into a fact), and **only `call` and
`member-access` refs** -- `read`/`write`/`type_use` remain 0, because the
resolver knows a call's target only because it is already computing it. A NULL
still means "not resolved", never "no such symbol".

### Performance

* **Definite-assignment gen-set memoised** -- `lint-all` 223.5 s -> 182.2 s.
* **A `.scm` query is skipped when the file cannot contain what it matches** --
  33% off the query-rule pass.
* **A run that only ADDS type names scopes the call-resolve** instead of
  rewalking the whole database -- 4.2x on the measured corpus -- and a prune or
  eviction no longer throws that scoping away.
* **Code-lens caller counts run over the warm LSP**: 137 process spawns become
  none.

Two of these exist because per-solve counters replaced an aggregate ratio that
was hiding the decision. The remaining target is now a single function.

### CLI

* `--library-db`, so the cross-store ancestry bridge is testable at all.
* `--stand-in-for`, and the IDE finally passes a `--db`.
* `query --name-like`, substring search over symbol names.
* `query type-usage` -- which of these type names does this file reference?
* `schema --format json` now carries what a column MEANS, not just its type.
* `index --all` rolls up its failed sections by name instead of burying them.
* `lint-all` gained a cycles SECTION that states the outcome, including the
  negative one.
* The deprecated `scan-all` verb is retired.
* `<verb> --help` FATALed on every verb, and `-h` was worse. Both fixed.
* `serve` warns when more than one `--db` is given, and names the ones ignored.
* `-Jobs N` on the battery driver, default 1, with a serial quarantine.

### The IDE plugin and LSP

* **Per-severity icons in the editor gutter**, drawn rather than rasterised, and
  on the Diagnostics rows in place of the `[E] ` text tag.
* **The engine is released so it can be rebuilt with the IDE open** -- previously
  a running IDE blocked every build.
* **`draglint/usages` answers Find Usages without a process spawn.**
* **`lsp --proxy --trace <file>`** records a live LSP session without altering
  it. Phase 1a of the merge-proxy plan, and a prerequisite rather than a nicety:
  Phase 1b registers the relay as the IDE's Pascal language server, the step
  where a drag-lint bug stops costing drag-lint features and starts costing all
  of Code Insight. The assertion that matters is not that the trace captures
  things -- it is that it changes nothing, so the guard feeds identical input
  through the proxy with and without `--trace` and requires the relayed bytes to
  be byte-identical.
* The VS Code client runs a private engine copy, so it too stops blocking builds.
* A hover in an unindexed file no longer answers from the LIBRARY index.
* The Options page rewrote `drag-lint.json` minified and with a BOM. Fixed.

### Fixes worth naming

* **`unused-unit-in-uses` reported ZERO everywhere** -- both layers were wrong.
* **A generic export needs stripping on BOTH sides** -- 19 false positives.
* **`unsafe-shellexecute` cried CWE-78 at Explorer and missed real injection.**
  A plain `ShellExecute` open is now silent, by owner ruling.
* **Config discovery is anchored to the FILE and to the `--db` path**, not to
  whatever the current directory happened to be.
* **`absolute` aliasing is modelled** as one storage cell and one slot.
* **`too-many-exit-points` counted `Exit(Value)` twice.**
* **A `.dpr` walk needs the `.dproj` search paths**, or reconcile reports false
  EXTRA units.
* **A build can no longer kill a running reindex** -- it once cost a five-hour
  job.
* **A directory walk no longer writes to -- or reports on -- files no project
  compiles.** Pointing `lint` at a folder linted everything in it, including
  units belonging to other projects; with `--fix --apply` it EDITED them. Owner
  ruling, verbatim: *"they are completely unrelated and might belong to some
  other project and reading or modifying those might break something else."*
  The first attempt at this filter was a no-op that looked installed -- it read
  the argument that `check-unit` and `ghost-check` use, while `lint` takes its
  path from a different one -- and was caught by checking which files actually
  received edits, not by the absence of a skip message.
* **`lint --fix` cached source lines per FINDING rather than per FILE**, so a
  file with many findings was re-read once per finding.

### Documentation and guards

* The backlog was consolidated from four disagreeing places into one enumerated
  index with machine-readable statuses, guarded against drift.
* `index` warns when the index no longer describes the source on disk.
* The intermittent FK violation on incremental reindex now names the failing
  edge when it fires.
* **The docs-sync guard could not see a claim that WRAPS.** `README.md` carried
  "152 enabled by default" against a live 154, with the number and the phrase on
  different lines, so the per-line scan never saw it -- a probe breaking the
  figure to 999 stayed GREEN. Each doc is now scanned whole (newlines folded to
  spaces, offsets preserved so line numbers survive), every pattern self-tests
  that it matches at least one live claim, and coverage widened from 17 claims to
  32 -- every count `rules --json` can answer, including per-category totals and
  the built-in/external split.

## v1.7.0-alpha -- 2026-08-23

**The release where the IDE became the product surface.** v1.5.0-alpha and
v1.6.0-alpha were bumped in code but never described here, so this entry covers
everything since v1.4.0-alpha -- 32 commits. The centre of gravity moved from the
CLI to the live IDE: a warm LSP behind the plugin, a hover popup and a completion
popup that theme themselves, and a relay that lets Code Insight and drag-lint
coexist.

**No schema change.** `SCHEMA_VERSION` is 21 before and after.
**173 rules across 16 categories**, 22 auto-fixable, 149 on by default.

> ### THE v1.4.0 RE-PARSE WARNING NO LONGER APPLIES -- read this instead.
> v1.4.0-alpha warned that "a release bump invalidates every stored parse whether
> or not extraction changed". That was true then and is **not** true now:
> `DRAGLINT_EXTRACTOR_VERSION` was split out of the indexer fingerprint, and this
> release is the proof -- the product version moved 1.6.0 -> 1.7.0 and the
> extraction surface hash did not change, so **v1.7.0 by itself costs nothing**.
>
> **One re-parse IS owed, for a different reason.**
> `DRAGLINT_EXTRACTOR_VERSION` moved 1.4.0-alpha -> 1.6.0-alpha because consts
> now carry a type and a value, which is a genuine change to what is extracted.
> Every index re-parses once on its first run under this build. That is the cost
> the split exists to make *legible*: it is charged for the const work, not for
> the version number. `tools\reindex-all.ps1` runs the libraries and the project
> sections in parallel, and per-file resume means an interrupted walk continues
> rather than restarting.

### Indexing and extraction

* **A const now carries its type AND its value.** `signature` was empty for every
  const in every index, so the completion popup and the hover described
  `const MaxItems` with no hint of what it is or holds. The format was chosen by
  measuring 801 consts across three real corpora: 24% declare a type, 66% are a
  bare literal whose type follows from the literal, and 10% are an expression
  that cannot be typed without evaluating it. Type alone would have left that
  last 10% blank -- the defect being fixed -- so both are carried, and an
  expression is never folded to a value (`VERSION = DRAGLINT_VERSION` stays
  untyped rather than asserting something the source does not say).
* **A class, record, interface or enum describes itself in the popup** -- its
  ancestors, or its first members for an enum. Done in the LSP rather than the
  extractor, because `heritage` has been indexed since v11 and enum members are
  already child symbols: writing them into `signature` would have charged a
  second full re-parse to restate what the index already knew. Nothing is
  invented -- a bare `TBase = class` declares no ancestor and stays blank.
* **The extraction identity is separate from the product version.** Previously
  the indexer fingerprint embedded `DRAGLINT_VERSION`, so every release re-parsed
  every database whether or not the parser had changed -- hours of machine time
  bought for nothing, recurring on every bump. `DRAGLINT_EXTRACTOR_VERSION` now
  carries that identity alone, guarded by
  `tests\autotest\run_extractor_version_guard.ps1`, which fails when extractor
  sources move without it.
* **A constructor inside a class is a constructor, not a method.** Every class
  member was extracted as `skMethod`, so a constructor hovered and completed as
  `method`.
* **Member lookups stopped being answered from the wrong GUI framework.**
  `TPath.GetDirectoryName` resolved into FMX in a VCL project. Resolution now
  ranks the file's own unit first, its used units second, and a flat lookup last.
* **`resolve-dbs --in` resolves by index membership**, not by the project file's
  folder -- a project whose `.dproj` sits in a subdirectory of the code it owns
  was resolved to the wrong database.

### The IDE plugin

* **An About/status window, a diagnose report, and a restructured menu.**
* **Continuous LSP status** in place of a modal that asserted a failure.
* **The hover and completion popups follow the IDE theme.** The IDE themes itself
  through `IOTAIDEThemingServices`, not the process-global VCL `TStyleManager`,
  so a bare `clWindow` stayed white while the IDE was visibly dark.
* **Completion rows read as Delphi.** The kind is spelled out, parameters stay
  attached to the name, and the declared type follows a colon -- `function
  Split(const S: string; ASep: Char): TArray<string>`, not `f Split - ...`. A
  symbol with no signature contributes nothing rather than its own qualified
  name.
* **Gutter marks appear on file open**, including the first run before the LSP is
  up, and the refresh-findings spawn storm on every idle tick is gone.
* **The library index is resolved from the manifest**, and a failed resolve says
  why instead of failing silently.

### LSP

* **`drag-lint lsp --proxy` -- a relay in front of DelphiLSP**, so Code Insight
  and drag-lint can both answer. `drag-lint-switch` is the rollback lever.
* **Cursor positions read the client's live buffer, not the disk.** An index
  being fresh is not the same as the CURSOR being fresh: a position names a spot
  in the editor's buffer, so a `didChange` the server ignored made every request
  during typing silently answer about stale text.
* **The whole hover popup is served over the warm LSP**, instead of spawning the
  engine twice per hover against a multi-gigabyte library index.
* **The completion endpoint is served**, rather than accepted and dropped.

### Documentation and guards

* **A per-feature wiki (125 pages)**, a rewritten README CLI/MCP reference, and
  the whole manual generated as a single Word + PDF with a freshness guard.
* **A docs-sync guard that fails the battery on drift.** It was written after one
  afternoon found four shipping verbs missing from `--help`, the entire autofix
  flag set undocumented, and README claiming "130+ rules" against a real 173.
* **The CLI surface that was hidden is now documented**, along with four defects
  found while documenting it.
* The battery is **347 runners**.

### Fixes

* `pchar-arithmetic` no longer fires on ALL-CAPS constants.
* `generate-test` no longer treats a unit-name segment as the enclosing class.
* The MCP server answers each list method with its own key, and no longer reports
  itself as v0.31.

### Housekeeping

* The kill-on-close job object moved out of the plugin into core.
* 2.2 GB of dead build artifacts and the tracked manual were dropped from the
  repository.

## v1.4.0-alpha -- 2026-08-17

A performance and correctness release. **`lint-all` on a 566-file project goes
572 s -> 277 s across v1.3.0 and this release, with the report byte-identical at
every step.**

**No schema change.** `SCHEMA_VERSION` is 21 before and after.

> ### ONE-TIME COST: every index re-parses once on its first run under v1.4.0.
> The indexer fingerprint embeds the product version, so a release bump
> invalidates every stored parse whether or not extraction changed -- and this
> release did **not** change what the parser extracts. For the ~7,000-file
> library index that is a long walk. Two things make it survivable: **per-file
> resume** (an interrupted walk continues instead of restarting) and the new
> **whole-database announce** (a long pass now says so, instead of looking
> hung). The underlying design issue is filed as
> `docs/INBOX-extraction-fingerprint-uses-the-product-version.md`.

### Performance

* **`seealso` doc-source: 18.57 s -> 2.29 s.** Memoised on the PARENT symbol id,
  caching the filtered routine list rather than every child row. 913,357 sibling
  rows materialised -> 17,559.
* **`class-metrics`: 58.04 s -> 19.24 s.** `ResolveTypeCategory` was 40.99 s over
  266,715 calls with only 7,568 distinct `(name, file)` keys; memoised per call,
  local to the run because file ids are per-database.

### Correctness

* **`lint-all` output is now stable across a reindex.** `class-metrics` emitted
  in `TDictionary` order keyed by symbol id, so reindexing the same sources moved
  61 findings -- same count, same byte total, different file. Now sorted on
  source coordinates. This mattered because byte-identity of `lint-all` is the
  project's own verification gate, and it was silently valid only within one
  index state.
* **The two index entry points now agree about a database's fingerprint.**
  `index --all --only <Section>` recorded `plat=` while `index <dir> --db`
  recorded `plat=win64`, so alternating them re-parsed every file for no engine
  change -- and silently disabled per-file resume on the manifest path, which is
  the path the long library walk uses. Both now record the effective preprocess
  platform.

### Diagnostics

* **The call-target resolve announces WHOLE-DB and its REASON before it runs**,
  not after. A documented ~37-minute pass previously printed nothing until it
  finished, which is how a healthy run was once killed at 8 minutes and filed as
  a hang. The reason is recorded at the latch, so it names the actual condition.
* **`lint-all --profile` attribution** for the per-file scan (per check, with file
  counts), `class-metrics`, and the `seealso` block.

### Tooling

* `tools/perf/scoped-resolve-ab.ps1` -- A/B equivalence harness for the scoped
  call-target resolve. Baseline: scoped 46.7 s vs whole-database 195.5 s with
  identical `call_edges` digests.
* `tools/lsp-diag/bpl-inventory.ps1` -- design-time package inventory (registry +
  on-disk sizes), the headless half of the IDE RAM audit.

### Notes for maintainers

Two long-standing performance suspects were **measured and refuted**: the
quadratic `Findings := Findings + X` accumulation costs **0.00 s**, and the
`.scm` double parse is real but worth **1.38 s of 271 s**. Neither should be
revived. What remains is `.scm` rule execution at 54 s -- time individual rules
before changing anything.

## v1.3.0-alpha -- 2026-08-12

A feature release, not a patch: it changes **where every index lives** and **what
`lint-all` reports**, and it makes `lint-all` finish on a project where it
previously could not.

**No schema change.** `SCHEMA_VERSION` is 21 before and after. Existing databases
were relocated by `migrate-dbs`, verified row-for-row, and needed no reindex --
what moved is where a database lives, not what is inside it.

### `lint-all` completes on a large project (2026-08-12)

- **ORM3-Micronite2027 went from 8,705 CPU-seconds unfinished to 732 s**, with
  byte-identical findings (the same 19,024). Three project rules each asked the
  store per *occurrence* what could be asked once per run:
  `unused-private-member` (447.8 s -> 0.01 s) and `unused-public-symbol`
  (59.0 s -> 0.36 s) ran two row-materialising queries per symbol just to compare
  a length with zero -- the second a full scan of `refs`, which has no
  `name_text` index -- and `unused-unit-in-uses` ran one query per *reference*.
  The first two now read two DISTINCT scans into sets once per run (new store
  methods `GetReferencedSymbolIds` / `GetReferencedNamesLower`); the third
  memoises name -> unit stems.
- **`DRAGLINT_PROFILE=1` now profiles `lint-all`**, per phase and per project
  rule, on stderr. Phases are announced when they open and costed when they
  close, so a run that never terminates still names the phase it died in.
- Known remainder, measured and filed: `doc-drift` is now the dominant phase
  (454.9 s of ORM3's 732.3 s). It was invisible behind the above.

### Project DB home (`_D-RAG`), and `lint-all` scoped to the project's own code (2026-08-11)

- **Every project's index moved out of the shared `.drag-lint` folder into a
  hidden `_D-RAG` folder beside its own project file.** Two days after the
  2026-08-09 move to `C:\drag-lint-index\<Repo>-<Project>.sqlite`, each
  project DB moved again, this time to `<project folder>\_D-RAG\<project file
  base name>.sqlite` (e.g. `C:\Projects\YADF\_D-RAG\YADF.sqlite`,
  `C:\Projects\MyApp\CLIENT\_D-RAG\MyApp.sqlite`). All 27 project DBs
  were migrated and verified row-identical at the new path. `_D-RAG` also holds
  that project's `drag-lint-project.json` (ownership roots, next bullet) and
  its ghost-compile recovery journal. Only DBs with **no owning project
  folder** stay in `C:\drag-lint-index\`: `library-{platform}.sqlite` and
  the SQL index (`C:\Projects\MyApp\SQL\drag-lint-sql.sqlite`). Both manifest
  copies (`third_party\dll-win32\drag-lint.json` and `dll-win64\
  drag-lint.json`) resolve an omitted section `db` to this path automatically
  (`ExpandSectionDb` in `DRagLint.Index.Manifest.pas`); `resolve-dbs` is still
  the right way to find a DB without hardcoding the path.
- **The IDE plugin's DB path template follows the move.** The default is now
  `<projdir>\_D-RAG\<projname>.sqlite`; the pre-relocation flat
  `<projdir>\drag-lint.sqlite` is still probed as a fallback, so an IDE whose
  registry still holds the old template keeps finding an index.
- **`lint-all` now reports only the project's own code.** Ownership is
  declared in `<project folder>\_D-RAG\drag-lint-project.json` (key
  `ownRoots`, entries absolute or relative to that folder), defaulting to the
  project's own folder when the file is absent. A vendored/third-party root
  the project compiles against is reported as **skipped** (named, with its
  file count), not silently dropped; `--lint-third-party` restores the old
  unscoped behavior. Measured: YADF went from 1,072 findings to 305
  (`C:\Projects\DelphiAST`, 8 files, skipped); ORM3-Micronite2027 scans 565
  files instead of 641, keeping all 295 `COMMON\OBJECTS` units while dropping
  the 76 `PDFlibPas` ones.
- Docs updated: `README.md`, `docs/INDEXING-AND-DB-ARCHITECTURE.md`,
  `docs/SCAN-DATABASES.md`, `docs/INSTALL.md`,
  `docs/editors/vscode-and-zed-mcp.md`, `skills/relint/SKILL.md`.

### Project-scoped indexing: scan type vs mode, and one DB per project (2026-08-09)

- **Scan TYPE and MODE are two independent axes.** TYPE is **declared by the
  target**: an `include` entry (or `index` argument) ending `.dpr`/`.dproj`
  makes a **project** section, a folder makes a **library** section. MODE is
  **chosen per run**: `--rebuild` (from scratch) or `--recompile` (incremental,
  the default). Neither implies the other.
- **A project index is exactly the compile closure**: the `.dproj` members, the
  project-local units they use transitively, each unit's sibling `.dfm`, the
  `{$I}` include files, and the project file. Units resolved through a Delphi
  **Library/Browsing** path are excluded (they belong to the library index);
  loose unreferenced files in the project folder are excluded.
- **Per-repo union DBs retired; one DB per project.** DBs now live under
  `C:\drag-lint-index\` as `<Repo>-<Project>.sqlite`. ORM3's union DB
  (`<project root>\drag-lint.sqlite`) is replaced by eight project DBs
  (one per project); this repo's own
  self-index is now `DragLint-Cli.sqlite` (plus `DragLint-Wizard`,
  `DragLint-Tests`, `DragLint-CorpusScan`).
- **Deleted DB files:** every per-repo union DB in the shared index folder (any
  doc or script naming one is stale), and the ORM3 union DB above.
- **`resolve-dbs` is how you find a DB.** `--platform <p>` lists every
  configured DB; `--project <file.dproj>` and `--in <file.pas>` resolve the one
  covering a given target. **Cross-project questions need several `--db`
  flags** -- with per-project DBs, a single-DB `find-callers` answer can be
  wrong across projects.
- Docs updated: `README.md`, `docs/INDEXING-AND-DB-ARCHITECTURE.md`,
  `docs/SCAN-DATABASES.md`, `docs/AI-INDEX-FIRST.md`, `docs/AI-USAGE.md`,
  `docs/INSTALL.md`, `docs/AI-CONVERT-RUNBOOK.md`,
  `docs/editors/vscode-and-zed-mcp.md`, `docs/INDEX-SCHEMA.md`;
  `docs/FIX-2026-08-03-index-project-scope.md` marked superseded.

## v1.2.2-alpha -- 2026-08-03

### Auto-Document Phase 3 -- provenance, comment harvesting, four new facts (schema v19)

- **Uniform provenance marker, and the content sniff is gone.** Every
  engine-owned tag now carries `<!-- drag-lint:auto -->`. Ownership is
  MARKER-KEYED, never content-keyed: the old `StartsText('Observed:')` sniff --
  which silently adopted any human sentence that happened to begin that way --
  is deleted. **The contract in one line: text inside a marked tag is
  engine-owned and will be regenerated; remove the marker to take ownership; a
  tag without the marker is never touched.**
- **`document --strip`.** Removes the engine's own managed blocks and marked
  tags and leaves everything else byte-identical, so a documented tree can be
  returned to its pre-`document` state exactly. The marker is what makes this
  exact rather than heuristic.
- **Comment harvesting.** A plain `//` comment above a declaration is promoted
  into a managed `<summary>` (first paragraph) and `<remarks>` prose (the rest),
  XML-escaped. Interface-side is preferred; implementation-side is where the
  volume actually is (on the YADF corpus, 120 of 121 harvestable comments sit
  above the body). **COPY, NEVER MOVE:** the original comment stays exactly
  where it was. A hand-written `<summary>` always wins over a harvest.
- **Harvest drift is reported, not applied silently.** A new `ddHarvestDrift`
  doc-drift finding fires when a marked `<summary>` no longer matches the
  comment it was harvested from -- refreshed when the source comment changed,
  removed when the source comment is gone -- naming the symbol and both texts.
  Fixable: the next `document --apply` (or `lint-all --fix`) satisfies it.
- **Repair is non-destructive.** The repair path may no longer delete a tag it
  does not model; every unmodeled tag is preserved byte-for-byte. Accepted
  consequence: a stale unmodeled tag lingers until a human removes it.
- **Render fixes:** an empty tag is never written (a blank `<summary>` renders
  as a blank tooltip, which is worse than no tooltip); the ` ?` uncertainty
  marker appears only on genuinely mixed lists; a non-callable renders
  `Used by:` rather than `Called from:`.
- **Four new facts + `Pure`** (schema v19 adds `mutates_params`, `ui_affinity`,
  `touches`, `wiring` to `symbol_facts`):
  - `Mutates: AList (var), AReason (out)` -- the `var`/`out` parameters a
    routine writes through. Closes the Phase-2 gap that covered fields only.
  - `UI thread only -- touches FPanel, Application` -- **positive findings
    only.** Its absence means "no UI touch was detected", never "thread-safe".
  - `Touches: file system, registry` and `Transaction: starts, commits` --
    categories, not call sites.
  - `Registered as: IFolderService (singleton)` and
    `Dataset: qryFolders -> FOLDERS (ID, NAME)` -- a pure join over
    `di_bindings` / `orm_links` / `fb_relations` / `fb_columns`, no new AST
    analysis. Computed at render time, like `Covered by:`, because `orm_links`
    is written by a separate post-index pass.
  - `Pure` -- DERIVED at render time from the other facts, with no column of its
    own so it cannot disagree with them. It means "none of the effects this
    engine can detect were detected", and it never creates a doc block on its
    own: a block is only written when there was something else to say.
- **Schema 18 -> 19 is purely additive.** Four columns on the existing
  `symbol_facts` table; nothing removed or renamed, the version gate stays a
  `>=` check. A consumer issuing `SELECT *` on `symbol_facts` now gets four more
  columns -- select by name if position matters. **`symbols.id` is reassigned by
  the full reindex: re-resolve by `qualified_name`, never by a cached id.**


- **Fixed: a used unit's name was stored with the source's alignment padding,
  and the `uses` edge was silently lost.** `unit_uses.unit_name` came from
  `Trim(NodeText(moduleName))`, but a `moduleName` node spans the WHOLE dotted
  name, so a house-style-aligned clause (`Alpha  .Config,`) was stored verbatim.
  `ResolveUnitUseTargets`' pass 1 keys on `LOWER(unit_name) = :un`, which a
  padded value can never satisfy; pass 2 keys on the dotted tail and quietly
  rescued the row whenever that tail was unique, so the defect was invisible
  until two units shared a tail -- then the edge was simply dropped. Now
  stripped at the store, at BOTH sites that read the node (the `uses` clause and
  a unit's own `unit Foo.Bar;` declaration, which is the qualified-name prefix
  of every symbol the unit declares). **This is an INDEX-TIME fix: existing
  indexes keep their bad rows until they are reindexed.** Measured before the
  fix: 147 of 1836 `unit_uses` rows in this repo's own index (137 unresolved)
  and 286 of 14223 in ORM3 (285 unresolved); 0 in `library-Win64` and 0 in
  M2022, because the alignment is our house style and not third-party code. If
  you rely on `find-callers`, `query descendants`, the unit graph or `--json`
  uses output over an index built before this, **reindex** -- until then those
  rows still read as unresolved. Not handled: a comment written inside the
  dotted name (`Alpha.{x}Config`).
- **Fixed: `index` lost up to 127 bytes of its own progress log whenever the
  process was killed.** `Output` is buffered through Delphi's 128-byte
  `TTextBuf` and reaches disk only when that buffer fills or when the RTL closes
  it during a normal `_Halt0`, so an `index` run terminated externally
  (`Stop-Process`, `taskkill`, a fault) ended its log mid-token at the last
  128-byte boundary -- which cost five runs of a library rebuild investigation,
  because the last visible token looked like the crash site and was not.
  `TIndexer.IndexFile`'s per-file `finally` now flushes, covering the progress
  line, its `DIAG:` lines and the `ERROR indexing` path alike, at one <=128-byte
  write per file. Scope, stated plainly: this guarantees no COMPLETED line is
  left in the buffer; a single emitted line longer than 128 bytes (a `DIAG:`
  line on a deep path) still reaches disk in pieces and can still be read
  cut mid-line. Other long-running verbs (`lint --project`,
  `document --project`, `convert`, `workspace index`) are unchanged and still
  truncate. See `docs/INBOX-REPLY-index-win32-abort-2026-07-29.md`.
- **Auto-Document Phase 2: six analysis facts in `document` and `hover`.**
  Beyond Phase 1's cheap index lookups, the managed `<!-- drag-lint:auto -->`
  block -- and the `hover --format md` popup, rendered from the same shared
  formatter so the two surfaces can never disagree -- now also carries up
  to six *analysis* facts per routine: a bounded dataflow/CFG/escape-
  analysis pass over the body, computed once at index time and persisted in
  a new `symbol_facts` table (schema **v18**). `Complexity: N (cyclomatic),
  M lines` (cyclomatic complexity + body LOC, shown only when `N >=` the
  new `docs.complexity_min` config key, default `10`; applied at RENDER
  time, so changing it needs no reindex). `Reads: a, b   Writes: c`
  (own-class instance fields read vs. written; a field passed to an
  ordinary call's `var`/`out` parameter is conservatively counted as a
  read, not a write -- absence over a wrong write). `Owns returned: new
  (caller owns)` / `borrowed` / `self` (conservative escape analysis on
  `Result`, emitted only when every return site in the routine unanimously
  agrees -- absence over a wrong verdict, since a wrong `new` invites a
  double-free). `Handles: Button1.OnClick` (the paired `.dfm`'s event
  wiring for a published method). `SQL: reads A, B; writes C` (table names
  mined from SQL-shaped string literals in the body; best-effort --
  dynamically-concatenated SQL, subqueries, and CTE bodies are skipped, not
  guessed at). `Covered by: A, B (+N more)` (test callers -- a `*Test`/
  `Test*`-named unit or a `TTestCase`-descended class -- reachable within 3
  reverse call-graph hops). Five of the six facts are index-time snapshots
  and go stale, like the rest of the index, after a `document --apply`
  (which shifts line numbers) or any source edit -- reindex to refresh
  them. `Covered by` is the one exception: computed LAZILY at
  `document`/`hover` render time straight from the live call graph, so it
  is always current and adds zero index-time cost. See `docs/AI-USAGE.md`
  (Docs section) for the full per-fact reference, limitations, and the
  `docs.complexity_min` config note.
- **Benchmark: the always-on facts add ~1.5x to index time.** Indexing this
  repo's own `src/` tree (154 files, 14,324 symbols, 103,752 refs -- a
  bounded, routine-dense corpus, not the giant Library corpora) with the
  Phase 2 facts analyzer always on took **43.2s** (avg of 2 runs, fresh DB
  each time), vs. **29.4s** for the pre-Phase-2 build (`main` at
  `2556cc3`, same corpus, same machine) -- a **1.47x** ratio. Well under
  the 2x threshold the design flagged as worth an opt-in gate, so no
  follow-up was filed; the always-on decision (every `index` run computes
  all six facts, no flag) stands as designed.

## v1.2.1-alpha -- 2026-07-22

- **Fix a source-corrupting bug in `document --apply`.** When a hand-written
  `<summary>` / `<param>` / `<returns>` description spanned several source lines,
  the merge step emitted it on a single line with the interior newlines intact --
  leaving the continuation lines with NO `///` prefix. That corrupted the source
  AND broke the `///`-comment block, so a second run mis-parsed the fragment and
  injected/duplicated managed blocks (comments split into parts, un-prefixed
  lines, duplicated `<summary>`/`<remarks>`). Multi-line descriptions are now
  re-prefixed line-by-line (as the remarks-prose path already was). Regression
  lock `tests/autodoc/run_doc_multiline.ps1`.
- **`Overload k of n` now covers free (unit-level) function/procedure overloads,**
  not just methods (the cheap-fact guard excluded `skFunction`/`skProcedure`).
  Also drops the spurious self-`Calls:` a free routine picked up from its own
  `Name(` header line.
- **Mined `Result:=` return cases are shown even alongside a hand-written
  `<returns>`** -- as a managed `Returns: ...` fact line (the author's tag is
  preserved). A managed/empty `<returns>` still carries them in the tag itself,
  so they live in exactly one place and stay idempotent.
- **Hover popup: show observed return cases + resolve the overload under the
  cursor.** The markdown hover now renders a `Returns (observed): ...` line from
  the live-mined cases (previously only the JSON format had them), and
  `textDocument/hover` disambiguates an overloaded name by cursor position
  instead of always showing the first overload.
- Design doc for the deferred Phase 2 analysis facts (index-time facts layer):
  `docs/superpowers/specs/2026-07-22-autodocument-phase2-analysis-facts-design.md`.

## v1.2.0-alpha -- 2026-07-21

- **DocInsight XML-escaping: generated doc comments are always well-formed.**
  `document` / `document --project` now XML-escape *every* mined value written
  into the managed `<!-- drag-lint:auto -->` block -- deprecated messages,
  caller/callee names, `Overrides` / `Overridden by` / `Implements` / `Raises`
  types, and `<seealso cref>` -- not just the `<returns>` "Observed:" cases that
  were already escaped. Previously a generic type (`TList<T>`), an operator
  method, or a `deprecated '...'` message containing `<`, `>` or `&` produced
  ill-formed XML ("Bad XML documentation comment") during DocInsight
  generation; and a fact containing a literal `</remarks>` additionally broke
  idempotent regeneration (the non-greedy re-parse stopped at the injected close
  tag, so the managed fence failed to strip on a second run and hand-written
  prose after it was dropped). Hand-written summary / param / remarks prose is
  still preserved verbatim -- only generated/mined content is escaped. Covered
  by `tests/autodoc/run_doc_xml_escape.ps1`.
- **Whole-Project Auto-Document Phase 1: config-driven returns/callers, a
  trivial-accessor skip, five cheap fact lines, and an IDE menu item.** A new
  manifest `docs` section gains two more optional keys alongside the existing
  `max_return_cases`: `max_callers` (production ships `5`) caps the generated
  "Called from:" list at N entries, appending `(+N more)`; and
  `accessor_trivial_max_lines` (default `2`, code-level -- stays ON even with
  no `docs` section at all) sets the trivial-accessor threshold below.
  Production also now sets `max_return_cases: 6`, so `<returns>` gets a real
  "Observed: Result := ...; ..." suffix mined from the method body instead of
  a bare `TODO: describe.`. Batch document modes (`document --unit`,
  `document --project`, `document-all`) now skip a public `Get*`/`Set*`-named
  method whose impl body is `<= accessor_trivial_max_lines` lines, cutting
  noise from one-line property accessors; the run summary reports "N trivial
  accessor(s) skipped" and a new `--include-accessors` flag opts back in.
  `document --qname` (one explicit symbol) is never filtered, even when it
  names a trivial accessor. The managed `<!-- drag-lint:auto -->` block also
  gains five new omit-when-empty fact lines for method-like symbols:
  `Overrides: TAncestor.M`, `Overridden by: A, B (+N more)`, `Implements:
  IFoo.Bar` (a name-based heuristic against interface ancestors, not a
  compiler-verified check), `Overload k of n`, and bare `virtual`/`abstract`
  markers. (A per-symbol Platform/`{$IFDEF}` fact was designed but deferred
  to Phase 2 -- the index has no per-symbol conditional-compilation guard
  yet.) Finally, the IDE plugin's drag-lint menu gains **Generate && Export
  -> "Auto-Document Whole Project..."**, which runs `document --project
  <active.dproj> --apply` on the active project directly -- no preview
  dialog; a `.bak` per modified file plus git are the safety net. See
  `docs/AI-USAGE.md` (Docs section) for the full config/flag reference.
- **Proptree assignability engine: `prop_access` (schema v17), `proptree/2`,
  `--min-visibility`, and `convert-scaffold --surface`.** The index now
  captures each property's real accessor shape: a new additive
  `symbols.prop_access` column (`'ro'` read-only / `'rw'` read+write / `'wo'`
  write-only), stamped from the property's own `read`/`write` accessor
  clause at parse time. NULL for non-properties and for a bare property
  redeclaration with no own accessor (resolved from the nearest class
  ancestor at query time); migration-safe like every prior bump (`ALTER
  TABLE` on next open, `NULL` until re-indexed). `proptree`'s JSON output
  moves to schema **`proptree/2`** (additive over `proptree/1` -- every
  existing field kept): each leaf now also carries `is_writable` (true
  unless the resolved `prop_access = 'ro'`, or a typed class constant for a
  field leaf; **defaults to `true`** when absent, so an un-re-indexed DB
  behaves exactly like `proptree/1`), `visibility` (`published`/`public`/
  `protected`/`private`/`''`, with `strict private`/`strict protected`
  collapsed to their base; defaults to `''`), and `member_kind`
  (`property`/`field`; defaults to `property`). `type` is now the
  class-accurate CONCRETE per-class type (e.g. on `TcxCheckBox`,
  `Properties` resolves to `TcxCheckBoxProperties`, never a same-named
  sibling class's type). A new `proptree --min-visibility published|public`
  flag filters emitted leaves by effective visibility (unset = all leaves,
  back-compat; `published` = the DFM-streamable surface, fields never
  included; `public` = published+public, including public fields).
  `convert-scaffold` consumes the same fields to restrict auto-`#link`
  TARGETS to genuinely valid assignment targets: a new `--surface dfm|pas`
  flag (default `dfm`) picks the bar -- `dfm` requires
  `member_kind='property'` and `visibility='published'` (the DFM-streamable
  surface); `pas` relaxes to `visibility` in (`published`,`public`) and any
  `member_kind` (so a public field can be a target too). On either surface
  `is_writable=false` is never a valid target, and on a `proptree/1`-shaped
  (pre-v17 / un-re-indexed) DB the filter degrades to prior (unfiltered)
  behavior via the documented defaults. See `docs/CONVERSION-RULES.md` and
  `docs/INDEX-SCHEMA.md` (symbols table, section 2.2).
- **Fresh compiler findings: `refresh-findings` keeps DCC hints/warnings/errors
  current.** drag-lint replicates the Delphi compiler's diagnostics alongside
  its own lint rules, but the incremental compile it ran skipped clean units --
  so a hint like `H2219 Private symbol ... declared but never used` on an
  unchanged unit never surfaced (its `.dcu` was up to date, so DCC did not
  re-emit it). A new per-file compile timestamp `files.last_compiled_unix`
  (schema **v16**) tracks the last successful compile of each unit; a new verb
  `refresh-findings --project X --db D [--full] [--json]`
  recompiles only the STALE units (`last_compiled_unix IS NULL OR <
  mtime_unix`) and refreshes `compiler_findings` per file: `>= 2` stale runs a
  full build (`/t:Build`, `dcc -B`, catches every unit's hints), exactly 1
  stale runs an incremental compile, 0 stale is a fast no-op, and `--full`
  forces a full build. A failed compile stores its errors but leaves the file
  stale (so it retries) rather than stamping a bad timestamp. The IDE plugin
  spawns the verb fire-and-forget (Win64 child, so the compile never taxes the
  32-bit IDE) on save and on idle, and adds a **"Full Compile Sweep"** menu item
  (`--full`). (Also fixes a latent bug: the stale query filtered
  `language = 'pascal'`, but the indexer records Pascal source as `'delphi13'`,
  so the intended filter matched zero rows.)
- **`convert-apply`: the component-conversion applier is shipped.** The new
  `convert-apply --unit F.pas --rules <file> --db PATH [--only Name1,...]
  [--apply] [--no-backup]` verb rewrites all 5 conversion surfaces for every
  `.dfm` component instance matching a `#convert` rule: (1) `.pas` declaration
  retype, (2) `.pas` uses-add, (3) `.dfm` object-block re-emit (via the Batch
  2a-i `ReemitComponent` engine, including moved-depth properties and event
  renames), (4) `.pas` property/event access-site rewrite at every use of a
  converted instance (via ref-gap G's `member-access` refs -- the piece that
  makes the result actually compile), and (5) runtime-creator retype plus an
  unconditional `{ TODO: verify creator }` marker. Dry-run (preview, no writes)
  by default; `--apply` writes for real, guarded by a freshness check
  (refuses to build a plan from a stale/unindexed F or T type) and, unless
  `--no-backup`, protected by a `.BCK<n>` backup of every touched file, a
  `recovery.txt` written BEFORE the writes land, and a `// drag-lint
  convert-apply` comment prepended to the converted `.pas`. Still deferred:
  split/merge, the expression interpreter, and full property-default fidelity
  (see `docs/CONVERSION-RULES.md`).
- **Ref-gap G: member-access indexing.** The reference index now captures
  property/field MEMBER access on typed receivers (`Edit1.Caption`) under a new
  `kind='member-access'` ref, emitted (under `--deep`) when the receiver is a
  plain identifier that is NOT `Self` (the complement of ref-gap D's `Self.`
  gate) and the member is a plain identifier. Chained (`a.b.Caption`), call
  (`f().Caption`), and indexed (`arr[i].Caption`) receivers are excluded, so the
  index is not flooded -- verified on a real unit: `member-access` was ~12% of
  refs, and existing `read`/`write`/`type_use`/`call` counts were untouched (the
  distinct kind never pollutes them). This is a SUPERVISED core-parser change
  (the exact diff was reviewed and approved before it was applied), mirroring the
  discipline of ref-gaps D and E. **Effect:** powers the `convert-apply` verb's
  instance-scoped property/event access-site rewrite (`Edit1.Caption` ->
  `Edit1.Text`) -- surface #4 of the applier (see above).

## v1.1.0-alpha

- **Ref-gap E: type-reference indexing (H4).** The reference index now captures
  four type-USE shapes it previously missed, under `--deep`: (1) the class
  qualifier on a method-IMPLEMENTATION header (`Widget.Use` -> the `Widget`);
  (2) the PARAM and RETURN types on that impl header (`procedure Widget.Use(p:
  Widget): Widget`); (3) local-var type annotations inside a method body
  (`Local: Widget`); and (4) `is`/`as` type-test operands (`X is Widget`). All
  emit the existing `kind='type_use'` ref, so the naming autofix (which finds
  sites by name via a kind-agnostic query) rewrites them with no consumer
  change. Each emit is tightly AST-gated (mirrors ref-gap D) -- verified no
  over-capture (a `type_use` never lands on a variable/param name, and the
  `is`/`as` gate never fires on arithmetic/comparison operators). **Effect:** a
  `type-name-prefix` `--fix` rename (e.g. `Widget` -> `TWidget`) now rewrites
  EVERY use site, so it no longer silently strands old-name references.
- **Naming `--fix` warning narrowed.** Because ref-gaps D+E now cover every
  type-reference site, the `--fix` stderr warning is **retired for
  `type-name-prefix`**. It is **retained for `field-name-prefix`**, narrowed to
  name the one remaining uncovered shape -- a bare field read used as an
  expression operand (`Result := client + 1`), which is not yet indexed
  (tracked as ref-gap F). `param-name-prefix` remains warning-free.
- **`butterfly` chart verb (Track 5.3 slice, Batch H2).** A new CLI verb:
  `drag-lint butterfly --qname X [--depth N] [--format dot|mermaid|text|json]
  [--output F] --db PATH [--db ...]` composes a symbol's **callers (upward
  wing)** and **callees (downward wing)** into one chart -- the static-export
  counterpart to the in-IDE butterfly renderer (Batch F). No new engine:
  reuses the shipped `BuildReverseCallTree`/`BuildForwardCallTree`
  (`DRagLint.Report.RCallTree`); the two trees share the same root qname, so
  the composed chart attaches both wings to one center node. `--depth` applies
  to both wings (default 3). Default format is `dot` (a chart verb, unlike
  `reverse-calltree`'s `text` default). `dot`/`mermaid`: callers render
  `caller -> X`, callees render the REVERSED `X -> callee`; the root node is
  styled distinctly (`#ffd` fill, bold) so the chart's center is obvious.
  `json`: schema `butterfly/1` wraps the two full `reverse-calltree/1` tree
  objects under `callers`/`callees`. `text`: two headed sections (`CALLERS
  (upward):` / `CALLEES (downward):`). Read-only, CLI-only (no BPL/IDE
  change). Multi-db root resolution mirrors `reverse-calltree`: first db that
  resolves the qname wins.

- **Component-conversion FOUNDATION -- 3 read-only verbs + a reFind-superset
  DSL (Track 3, Batch 1).** Index-driven planning for a component/type
  migration (`TDBEdit` -> `TcxDBEdit`, or any `TPersistent`-rooted pair) from
  the REAL, AST-exact property trees of both types. `drag-lint proptree --qname
  X [--depth N] [--no-to-persistent] [--format text|json] --db PATH` is a
  recursive deep-property enumerator: it walks a class's own + inherited
  `property` symbols and recurses into class-typed property types (depth cap 6,
  visited-type cycle guard), emitting flattened dotted paths (`Font.Color`,
  `Sub.Color`) with type/declared_in/kind; JSON schema `proptree/1`. `drag-lint
  convert-scaffold --from F --to T [--out FILE] --db PATH` auto-generates a
  VALID rules file from BOTH trees -- a concrete `#link ToPath <- FromPath`
  where exactly one source matches by leaf-name+type, `??? ` + a `candidates:`
  note where ambiguous, `#default ToPath = ???` for target-only props, and
  `DROPPED` notes for orphaned source props. `drag-lint convert-validate
  --rules FILE [--from F] [--to T] [--print-parsed] --db PATH` parses the DSL
  and validates its `#link`/`#default` paths against the real trees (exit 0
  valid / 1 errors / 2 bad args). The DSL is a strict SUPERSET of Embarcadero
  reFind (adopts `#unuse`/`#remove`/`#migrate` + the raw PCRE escape hatch; adds
  `#convert`/`#link`/`#default`/`#note`). The thesis: reFind is blind PCRE and
  GExperts converts only 1 level, so both miss the deep matches; drag-lint knows
  the real trees down to `TPersistent` and generates correct, validated links.
  Full reference: `docs/CONVERSION-RULES.md`. Read-only, CLI-only, headless. NOTE:
  **apply** (rewriting `.pas` + `.dfm` from a validated rule set) is Batch 2 and
  is NOT yet shipped -- Batch 1 is the read-only foundation.

## v1.0.0-alpha -- 2026-07-09

IDE startup splash, Help>About live self-info, and the new `info` verb (Batch G).

- **IDE startup splash.** The drag-lint logo (reused from TableTools) plus
  `drag-lint (MIT) v1.0.0-alpha` now appears on the RAD Studio splash screen
  while the IDE loads, registered via `SplashScreenServices.AddPluginBitmap`.
  Startup-only and static -- no exe call, so it never delays IDE load.
- **Help -> About -> drag-lint entry.** A new About box entry (icon + MIT +
  version + description). When viewed, it shows **live engine self-info**
  fetched from `drag-lint.exe` on a background thread (never blocks IDE
  startup): engine version + build date, tree-sitter versions, capabilities
  (FTS5, CLI verb count), exe path, platform, and the plugin log path. If the
  exe call fails, it shows a structured diagnostic error block (resolved exe
  path + failure reason) instead, so problems self-diagnose.
- **New CLI verb `info [--json]`.** Read-only engine self-info -- no DB, no
  side effects. `--json` emits schema `info/1` (name, version, build_date,
  license=MIT, description, `tree_sitter` versions, `capabilities` (fts5,
  cli_verbs), exe_path, platform); without `--json`, a human-readable block.
  This is what the About box calls.
- **Removed the `Test Connection...` debug menu item.** Its diagnostics
  (exe-path resolution, spawn/handshake, build tag) are now covered by the
  About box's live-info + error block. The `Tools > drag-lint` menu keeps
  `Open Plugin Log` and everything else.

## v0.99.0-alpha -- 2026-07-09

Butterfly Call Graph dock tab and saved naming presets (Batch F).

- **Butterfly Call Graph dock tab.** A new **"Call Graph"** tab in the drag-lint
  dock renders callers (who calls the symbol) above and callees (what the
  symbol calls) below it, as a navigable `TTreeView` -- double-click a node to
  jump to its file:line. Invoked via **Ctrl+Alt+B**, the **Uses & Dependencies
  -> "Call Graph (Butterfly)..."** menu item, and right-clicking a symbol in
  the Structure tab -> **"Show in Call Graph"**. IDE-only: it reuses the
  `reverse-calltree` verb under the hood and adds no new CLI verb.
- **`reverse-calltree --direction callers|callees`.** The reverse call tree
  verb gained a `--direction` flag: `callers` (default, unchanged) walks
  upward via the existing engine; `callees` walks downward via a new
  `BuildForwardCallTree` engine (what X calls, and what those call). Both
  directions emit the same `reverse-calltree/1` JSON schema.
- **Save-your-own naming presets.** The dock's Lint Options page "Naming
  preset" combo now lists built-ins (Embarcadero/House) plus user-saved
  presets plus Custom, with **Save as...** and **Delete** buttons. Saved
  presets persist to the project's `drag-lint-lint.json` under a top-level
  `naming.presets` array (name + the 8 naming-convention values). IDE-only for
  now -- the CLI does not yet read `naming.presets`.

## v0.98.0-alpha -- 2026-07-08

Library-folders fix, clickable reverse call tree in the IDE, and ref-gap D (Batch E).

- **Library/Browsing folders list no longer collapses to empty.** The Indexer
  Options page's Library/Browsing folder list box had no minimum height, so it
  could render as an empty-looking 0-visible-row control depending on the
  frame's layout pass. `Constraints.MinHeight` now floors it to show at least
  ~20 rows; the list remains user-resizable.
- **Reverse call tree, clickable, in the IDE Messages window.** A new action
  **"Reverse Call Tree (clickable, Messages window)"** runs `reverse-calltree`
  for the symbol under the cursor and posts each node as a clickable
  `AddToolMessage` row in the IDE's Messages window -- double-click a row to
  jump straight to that call site, instead of reading a flat text report.
  Bound to **Ctrl+Alt+K** for fast access alongside the top menu entry. (An
  editor right-click submenu entry was investigated and skipped: RAD Studio 37
  exposes no supported OTA API for adding to the editor's local-menu/right-click
  context menu, so the keybinding and top menu remain the entry points.)
- **`reverse-calltree --format json` now emits `file` + `line` per node.** Each
  node in the JSON tree carries the caller's absolute source file path and the
  call-site line number (previously only the `site` string `unit:line`), which
  is what the new Messages-window action uses to build clickable navigation
  rows.
- **Ref-gap D fixed: `Self.`-qualified field references are now indexed.**
  Under `--deep`, `Self.client` (an `exprDot` node whose LHS base is the `Self`
  identifier) now also emits a `read` reference for the RHS member (`client`),
  gated strictly to an LHS base of `Self` so no other dotted member access
  (`other.Method`, `obj.Prop`) gains a spurious ref. This means
  `field-name-prefix` rename-at-use now catches `Self.`-qualified use sites of a
  field that were previously missed. **Ref-gap E (type-annotation references)
  remains deferred** -- the `field-name-prefix`/`type-name-prefix` `--fix`
  stderr warning (see v0.97 notes) stays in place until that gap closes too.
- Removed the orphaned `T52_options` test fixture (dead since Batch D
  verification; no longer referenced by any script).

## v0.97.0-alpha -- 2026-07-08

Engine fixes, naming autofix phase 2, and IDE ergonomics (Batch D).

- **Naming autofix phase 2 -- prefix-adding.** The naming rules `field-name-prefix`,
  `param-name-prefix`, and `type-name-prefix` are now *fixable*: `lint --fix` (and the
  IDE "Fix it") add the missing convention prefix to the identifier and every reference
  via the rename engine (`client -> FClient`, param `x -> pX`, `myclass -> TMyClass`).
  Opt-in via the `autofix` id list in `drag-lint-lint.json` (off by default), dry-run
  unless `--apply`. `param-name-prefix` renames the routine-local scope safely with a
  new collision guard (skips if the prefixed name already exists in scope).
  **Caveat:** `field-name-prefix`/`type-name-prefix` currently rely on the reference
  index, which does not yet capture `Self.`-qualified field uses or type-annotation
  references, so `--fix` on those two emits a stderr warning to review the diff. (The
  case-only phase 1 rules -- `method-pascalcase`/`local-var-casing`/`const-casing` --
  are unchanged and fully safe.)
- **`rename` verb now renames a method's implementation header.** A bare global rename
  of `TFoo.Bar` previously updated the interface declaration and call sites but left the
  `procedure TFoo.Bar;` implementation header stale. `TRenameRefactoring.Build` now
  renames it too.
- **Bare-identifier assignment reads are indexed.** Under `--deep`, a right-hand-side
  bare identifier (`Result := maxItems;`) now produces a `read` reference, so
  Find-Usages / impact / rename-at-use see const/var reads that were previously missed.
- **Naming-convention presets in the IDE.** The drag-lint dock's Lint Options tab has a
  preset selector -- *Embarcadero* (`AValue` params), *House* (`pMyParam` / `FMyField` /
  `TMyClass`), or *Custom* -- that bulk-sets the naming rules for the project.
- **Reverse call tree from the editor.** A new **Uses & Dependencies > "Reverse Call
  Tree..."** right-click runs `reverse-calltree` for the symbol under the cursor and
  opens the text report in the editor.
- **Dock no longer steals focus.** The drag-lint dockable panel no longer re-selects
  itself to the front when you switch to another IDE tab (Project Manager, etc.); it
  surfaces once and then stays put, updating its content in the background.
- Fixes: `TTextEditApplier` now orders same-line edits by column (correct back-to-front
  application of differing-length edits); the IDE writes the `max_return_cases` manifest
  as UTF-8 to match the CLI; removed a dead internal Options frame unit.

## v0.96.0-alpha -- 2026-07-08

- **Reverse call-tree report (`reverse-calltree`)** -- a new CLI verb: the N-deep
  *upward* "who calls X, and who calls them" tree, per symbol, with call sites
  (`unit:line`) and cycle markers. `--depth N` (default 3); `--format
  text|json|dot|mermaid` (`json` schema `reverse-calltree/1`; `dot`/`mermaid`
  render in the graph viewer); multi `--db` (the first index that resolves the
  symbol wins). Exit 0 on success, 1 when the symbol resolves in no index, 2 on
  usage/db error. Reuses the resolved caller traversal; the pure engine
  `src/report/DRagLint.Report.RCallTree.pas` is designed so AutoDoc can later reuse
  it at depth 1. CLI-only this release. Headless test `run_reverse_calltree.ps1`.
- **Naming-convention autofix, phase 1 (re-casing)** -- the naming rules
  `method-pascalcase`, `local-var-casing`, and `const-casing` are now *fixable*:
  `lint --fix` (and the IDE "Fix it") re-cases the offending identifier and every
  reference via the existing global-rename engine (routine-local vars use the
  routine-scoped rename). Opt-in via the existing `autofix` id list in
  `drag-lint-lint.json` -- **off by default**, dry-run unless `--apply`, and every
  synthesized rename is collision-checked and skipped if unsafe. Prefix-adding
  (e.g. `client -> FClient`) is deferred to phase 2. Synthesizer
  `src/refactor/DRagLint.Refactor.NamingFix.pas`; tests `run_naming_synth.ps1` +
  `run_naming_autofix.ps1`.
- **IDE fix: Structure tree "Code Elements (0)"** -- the plugin's DB resolver now
  also probes `<projdir>\<projname>.sqlite` (the project-name-indexed DB that
  `index --project` and older workflows produce), preferring whichever of the
  template-named or project-name file exists and is non-empty. Previously only
  `<projdir>\drag-lint.sqlite` was tried, so a project-name-indexed workspace fell
  back to an unrelated DB and the outline showed zero elements (diagnostics were
  unaffected -- they come from the LSP, not `outline`).

## v0.95.0-alpha -- 2026-07-08

- **Third-party dependency report (`deps-report`)** -- a new CLI verb that reports
  the external/library units a project depends on, over the index uses-graph.
  Per external unit: which project units import it, the count, the shortest
  uses-path, and a library grouping (RTL / DevExpress / Spring4D / FireDAC /
  other / unknown). Rollup by default; `--edges` for the flat
  project-unit -> external-unit list; `--format text|json|csv`; multi `--db`.
  A unit is "external" when it is not indexed (`unit_uses.target_file_id`
  unresolved) OR resolves to a library path. Pure engine in
  `src/report/DRagLint.Report.Deps.pas`; headless test `run_deps_report.ps1`.
- **Index schema introspection + documentation** -- a new read-only `schema`
  verb dumps the live index schema (schema_version + every table with its
  columns + row counts; `--format json`), and `docs/INDEX-SCHEMA.md` documents
  the SQLite index for external consumers, including the project-vs-external
  boundary rule. So other tools can consume the drag-lint index directly.
  `run_schema.ps1`.
- **IDE configuration consolidated into four Tools -> Options sub-pages**
  (`Third Party > drag-lint > General | Indexer | Linter | Editor`) sharing the
  registry round-trip, replacing the single page + the hand-coded settings modal
  (now retired; "drag-lint Options..." opens Tools -> Options). Adds
  `max_return_cases` on the Linter page (manifest-backed, per-project dotted
  `.drag-lint.json` / global `drag-lint.json`), a read-only Library/Browsing
  folder list + scope + time warning on the Indexer page, and an
  "Edit lint rules (165+)..." button routing to the dock Lint Options tab.
- **Project Manager "drag-lint: Project Rules..." right-click** -- activates the
  clicked project and opens its Lint Options dock tab.
- **Clean plugin teardown** -- the Options pages + the project-menu notifier now
  unregister in `Wizard.Destroyed` + unit finalizations (fixes a pre-existing
  leak where `UnregisterDragLintOptions` was never called; no orphan Options
  node / AV on package unload).
- **Two lint false-positive fixes** -- `doc-drift` no longer mis-parses a class's
  ancestor/interface list as `<param>` tags (param/return drift is now gated to
  routine symbols); `object-leak` no longer flags `X := TSomething.Create(Self)`
  where a non-nil `AOwner` on a `TComponent` transfers ownership (`Create(nil)`
  and non-owned constructions are still checked).
- **Hover Help-Insight restyle** -- the IDE hover popup renders as a
  Delphi-Help-Insight-style tooltip instead of a plain-text dump: a one-line
  clickable signature header (`unit.pas Line N` right-aligned, click -> jump to
  definition), a colored + selectable `TRichEdit` body using the IDE's own editor
  font and syntax colors (WCAG-contrast-guarded against unreadable dark-theme
  pairings, `src/cli/DRagLint.Hover.Contrast.pas`), column-aligned parameters with
  `const`/`var` modifiers, a mined **Returns** section (distinct `Result :=`/
  `Exit(...)` RHS expressions from the routine body span, capped at 10,
  `src/cli/DRagLint.Hover.Returns.pas`), and a **Called from** section matching
  AutoDoc's caller-facts display (<=15 shown in full, >15 shown as 10 +
  "...and NN more"). Includes a hardening guard in `DoHover`
  (`src/cli/DRagLint.CLI.pas`) against an inverted body-line span on a stale
  index (`ImplStartLine` past EOF), which now yields an empty Returns mine
  instead of crashing. IDE live smoke is open (user-driven, per convention).

## v0.94.0-alpha -- 2026-07-07

Enum-Helper Generator: automates the standard enum `record helper`
(`ToByte`/`FromByte`/`ToInteger`/`FromInteger`/`ToString`/`FromString`
[+`ToDescription`]) that ORM3's `MSCTYPES.PAS` hand-writes ~45x. Right-click an
enum (or enum member) in the IDE -- or run one CLI verb -- and drag-lint resolves
the enum, generates a deterministic Byte-family helper referencing only the real
named members, and places the declaration + method bodies into the unit (populating
an empty implementation section if needed). Create-only-if-missing and idempotent (a
second run is a byte-identical no-op). Backed by **first-class helper indexing**
(new `type_helpers` edge table, **schema v14 -> v15**) so the guard and a new lint
rule never string-parse heritage. The acceptance gate is a real build + round-trip
test (the generated Pascal compiles and its converters round-trip), not text-matching.

### Added

- **`create-enum-helper` CLI verb** -- `create-enum-helper --qname <TEnum>
  [--apply] [--no-backup] [--json] [--methods <csv>] [--tostring rtti|case]
  [--db <db>]`. Mirrors `document --qname`: previews a `TTextEdit` set by default,
  `--apply` writes it. `--methods` subsets the six converters (default all six);
  `ToDescription` is added automatically when a same-unit `<Enum>Descriptions`
  array exists. `--json` emits `{qname,file,action,edits,applied}`; refuse cases
  (`exists`/`no_impl_section`/`not_found`) exit non-zero with a message.
- **`helpers-of <T>` CLI verb** -- lists every record/class helper edge targeting
  type `T` anywhere in the index (`--json`); exits 0 with an empty result when none
  (drives the IDE menu's enablement).
- **IDE "Create helper class" context menu** (Structure tab) -- enabled on an enum
  (or an enum member) that has no helper yet; spawns `create-enum-helper --apply`
  via the shared exe resolver and reloads the buffer. (Live smoke is user-driven,
  as with every IDE feature.)
- **First-class helper indexing (schema v15)** -- a new `type_helpers` table stores
  each `record/class helper for T` as a resolved edge (helper symbol, target name,
  resolved target symbol id/file), mirroring `type_ancestors`. New store methods
  `FindHelpersOfType(name)` (name-scoped, for the diagnostic verb) and
  `FindHelpersOfTypeSymbol(id)` (symbol-identity-scoped, for the guard + lint rule).
  A pre-v15 DB self-heals via the migration path (new table + `is_helper` column);
  regression-tested against a hand-built v14 DB.
- **`enum-helper-separate-units` lint rule (ON by default)** -- flags a helper
  declared in a different unit than its target enum, using the symbol-identity
  helper edge (never a heritage string). Honored in **both** `lint-all` and
  `lint-project`. Validated at **0 false positives** on the self-index (the
  symbol-identity match avoids cross-linking same-named enums in different units).

### Details

- **One Byte-family template** for every enum: `To*` = `Ord(Self)`; `From*` = a
  `case Ord(member)` mapping each real named member, `else` the first declared
  member (no clamp, no ShortInt variant, no dummy filler members). Negative or
  gapped ordinals are just their byte value -- padding is the enum author's job.
- **`ToString`/`FromString`** default to RTTI (`GetEnumName`/`GetEnumValue`, adds
  `System.TypInfo` to the implementation `uses` when needed); `--tostring=case`
  emits editable per-member string literals instead. Enums with **explicit
  non-sequential ordinals** lose Delphi's automatic RTTI, so the generator
  **auto-falls-back to case-mode** for them even under the default -- the output
  always compiles.
- Generated Object Pascal is strict 7-bit ASCII / CRLF, like all project source.

## v0.93.0-alpha -- 2026-07-06

AutoDocument Finish: completes the AutoDocument track. drag-lint now generates
and repairs DocInsight `///` doc-comments across a whole unit or project (not just
one declaration), enriches them with three new ground-truth doc-sources, detects
structurally-stale docs, and ships two documentation lint rules. Everything obeys
the two AutoDocument invariants: **never fabricate prose** (a missing `<summary>`
is a `TODO: describe.` marker, never a guess; every emitted fact is ground-truth
from the index/signature/directive/git) and **idempotency** (a second run is
byte-identical). No index-schema change (still v14).

### Added

- **Whole-unit / whole-project batch** -- `document --unit <file>`,
  `document --project <dproj>`, `document-all` drive the single-declaration
  documenter across every public (interface-section) declaration in one edit set.
  **Facts-only by default** (only writes/refreshes the managed facts block +
  preserves hand prose; skips a pure all-`TODO` create); `--stubs` opts in to a
  `TODO: describe.` summary for a decl with no derivable facts.
- **Three doc-sources** (into the managed `<!-- drag-lint:auto -->` block, all
  ground-truth):
  - **`@deprecated`** -- a deprecation note when the declaration carries Delphi's
    `deprecated` directive (with its message).
  - **`<seealso>`** -- `<seealso cref>` links to the most-related symbols
    (resolved callees + type siblings), capped and deduped; opt-in via `--seealso`.
  - **`<since>`** -- a `<since>YYYY-MM-DD</since>` from `git blame` of the
    declaration line; opt-in via `--since`, and **degrades silently** (emits
    nothing rather than a wrong date when git is absent or the line can't be
    attributed).
- **`doc-drift` lint rule** (ON by default) -- flags a doc-comment that is
  structurally stale vs the code, via a deterministic doc-vs-code diff (no LLM):
  renamed/removed/missing `<param>`, `<returns>` present-but-void or
  value-but-undocumented, return-type change, `<exception cref>` no longer raised,
  a summary/remarks identifier that was removed, and an out-of-date facts block.
  `--fix` applies ONLY the mechanically-safe subset (refresh the facts block, add
  a missing `<param>`/`<returns>` stub) and **never rewrites hand-written prose**.
- **`missing-doc` lint rule** (OFF by default / opt-in) -- flags a public
  declaration with no DocInsight doc-comment (public surface only). Its "Fix it"
  inserts a full documenter-generated doc-comment for a **single** finding (IDE +
  `lint --fix-line`); it is deliberately **excluded from the blanket
  `lint-all --fix` batch** (project-wide documentation is `document --project`'s
  job). Ships off-by-default after a measured first-run wave.
- **IDE menus** -- "Document unit" / "Document project" context-menu items; the
  existing "Fix it" menu now offers `doc-drift`'s safe fixes automatically.
- **Diagnostic verbs** -- `preprocess`-style `doc-drift --qname X` (dump drift
  findings for one symbol); `document --unit`/`--project`/`document-all` help.

## v0.92.0-alpha -- 2026-07-06

In-process Delphi preprocessor: drag-lint now resolves `{$IFDEF}` compiler
directives *before* parsing, so indexing is per-config-accurate -- only the
active branch's symbols and `uses` are indexed for a given platform/config, and
the `{$IFDEF}`-cross-branch parse-failure class is eliminated. This is a native
Object Pascal port of the tree-sitter-delphi13 JavaScript preprocessor -- **no
Node.js runtime dependency**; the JS remains a byte-for-byte test oracle only.
The stage blanks inactive branches and all directives to spaces (newlines
preserved) so output byte-length equals input byte-length -- offsets stay 1:1
with the original file, so tree-sitter spans need no source map. Preprocessing is
**ON by default**; `--no-preprocess` reverts to the prior all-branch behavior,
and a per-file exception falls back to raw indexing for that file (never a
hard-fail). The grammar team reviewed this port against their JS oracle and
declared the Delphi port **canonical** for drag-lint. Built against the current
full grammar DLL; a pure-grammar swap is a separate follow-up. No schema change
(still v14).

### Added

- **`DRagLint.Preprocess.*` units** (`src/preprocess/`) -- a native directive
  **Lexer** (byte-offset chunk stream), an **`{$IF expr}` Evaluator**
  (recursive descent: `or`/`and`/`not`/comparison/`defined()`/`declared()`/
  numeric `CompilerVersion` checks, conservative-false on any parse error), and a
  chunk **Processor** that maintains an `{$IFDEF}`/`{$ELSE}`/`{$ELSEIF}`/
  `{$ENDIF}` state stack + a live defines table and blanks inactive branches.
- **Include handling** -- `defines-only` mode: a `{$I X.inc}`'s `{$DEFINE}`/
  `{$UNDEF}` propagate to the *parent's* defines set (fixes the wrong-branch bug
  when a config `.inc` defines a switch a parent `{$IFDEF}` tests), the `{$I}`
  directive is blanked, the body is **not** spliced (offsets stay 1:1); plus
  `off` mode. `expand` (body-splice) is deliberately not ported.
- **Define-profile resolver** (`DRagLint.Preprocess.Profile.pas`) --
  `ProfileFromDproj` derives the active defines from a `.dproj` (Base + selected
  config `DCC_Define` union platform built-ins), `PlatformBuiltins` for library
  scans. Win64/Win32 built-in define sets for RAD Studio 37 (CompilerVersion 37).
- **Diagnostic verbs:** `preprocess-file --file F [--define X]... [--numeric K=V]...
  [--include-mode off|defines-only]` (writes resolved source to stdout);
  `pp-profile --dproj F [--platform P] [--config C]` (dumps the resolved define
  set); plus `dump-pp-lex` / `dump-pp-eval` (lexer/evaluator diagnostics).

### Changed

- **The indexer runs `Preprocess` between UTF-8 transcoding and parsing** when
  enabled, so only the active branch's symbols are extracted. The incremental
  up-to-date sha is still computed over the raw on-disk bytes (no forced mass
  reindex); doc-comment scanning follows the preprocessed bytes the parser saw.
- **The closure/uses file-discovery scanner honors the active profile** -- a unit
  `uses`d only under an inactive branch is no longer discovered/pulled into the
  index (per-config file discovery). `--no-preprocess` keeps the prior
  all-branch brace-strip scan byte-for-byte unchanged.

## v0.91.0-alpha -- 2026-07-06

D5 call resolution: resolve each Delphi call site to its specific target symbol
by typing the receiver, and switch AutoDocument + the call-graph verbs to precise
resolved callers instead of name matches. This fixes the AutoDocument "Called-from"
name-collision bug -- `document --qname X.Run` no longer lists callers of every
other `Run` in the codebase; it lists only the true callers of *that* `Run`,
excludes callers confirmed to target a different method, and marks receivers it
could not type with a trailing `?`. The whole feature is FP-conservative: when the
receiver type or the target method is ambiguous, no edge is claimed (an honest `?`
beats a wrong exclusion). Schema bumps **v13 -> v14** (forces a full reparse; a
`call_edges` table is created automatically on the next index of an existing DB).

### Added

- **`call_edges` table (schema v14)** -- one row per resolved call site: `ref_id`
  (the call), `target_symbol_id` (the resolved callee), `confidence`
  (`certain`|`ambiguous`), `receiver_type_symbol_id` (the statically-known receiver
  type). Rebuilt from scratch on every index by the new resolution pass.
- **Typed local vars + params in the index** -- the parser now emits each routine's
  formal parameters (`skParam`) and local `var`s (`skLocalVar`) as symbols carrying
  their declared type, so a call-site receiver that is a param/local can be typed.
  (Numerous; shed on demand with `purge-locals`.)
- **`TCallResolver` receiver-typing engine** (`src/index/DRagLint.Index.CallResolver.pas`)
  -- types the receiver at each `X.M` site across kinds: bare/`Self`/`inherited`,
  field, property, typed local, param, and hard cast; resolves the type to a
  class/interface/record symbol (single in-scope or single global, else unresolved);
  walks the type + ancestor chain for `M`. Exactly one match -> `certain`; more than
  one -> `ambiguous`; unresolved/unknown -> no edge.
- **`ResolveCallTargets`** -- a whole-DB post-index pass (runs after `ResolveAncestry`)
  that populates `call_edges`.
- **Precise call-graph verbs:**
  - `query find-callers --name X --resolved` -- callers grouped by resolved target,
    each tagged `certain`/`ambiguous` (without `--resolved`, the old name-based list
    is unchanged).
  - `find-callees --qname X` -- the resolved outgoing calls of a routine.
  - `ambiguous-calls [--qname X | --file F]` -- resolver-coverage diagnostic: call
    sites that stayed `ambiguous` or untypable.
  - `call-path --from A --to B [--max-depth N]` -- shortest resolved call path (BFS).
  - `callgraph --qname X [--direction callers|callees] [--depth N]` -- an N-deep
    resolved call tree (cycle-safe).
  - `dump-call-edges --db X` -- diagnostic dump of the resolved edges.
- **`purge-locals --db X [--json]`** -- size escape hatch: deletes the local/param
  symbols and `VACUUM`s, while keeping `call_edges` (and every resolved query)
  byte-identical. Re-inflated on the next full index.

### Changed

- **AutoDocument "Called-from" is now resolved** (the bug fix): built from the
  resolved `call_edges` for the target symbol, not a name match. Certain callers of
  the target render plain; callers confirmed to target a different method are
  excluded; name-matching callers whose receiver could not be typed render with a
  trailing `?`. Idempotency preserved (file-name-only locations, no line numbers).
- **AutoDocument "Calls" facts prefer resolved qualified callees** -- a resolved
  outgoing call shows its qualified name (`Unit.TType.M`); the bare-identifier
  body-scan remains only for sites that did not resolve (nothing lost). Sorted for
  idempotent output.
- **`used-in` note:** `used-in` intentionally stays name-based (it counts type-name
  references, which are not call sites and not in `call_edges`).

### Migration

- Opening a v13 index with this build creates the `call_edges` table and stamps
  `schema_version = 14`; the next index populates the edges. No manual step needed.

## v0.90.0-alpha -- 2026-07-06

AutoDocument Chunk 1: generate and repair DocInsight doc-comments from what the
index already knows. This is the first slice of the AutoDocument track and the most
differentiated capability drag-lint has -- nobody else can auto-write DocInsight
from a symbol index. The core design is **managed regions**: drag-lint owns
sentinel-fenced parts of a `///` comment and regenerates them idempotently, while
everything outside those fences is hand-written and never touched. It never
fabricates prose -- a missing `<summary>` or `<param>` gets a `TODO: describe.`
marker, and every emitted fact is ground-truth from the index or the signature.
No index-schema change (still v13); the DB is opened read-only.

### Added
- **`document --qname <Foo.TBar.Baz> [--apply] [--json] [--no-backup] [--db PATH]`**
  CLI verb. Dry-run by default (prints the merged comment preview); `--apply` writes
  the comment above the declaration (+ a `.bak` unless `--no-backup`); `--json`
  emits `{qname, file, line, action, edits, applied}` with `action` in
  `created | extended | unchanged | not_found`. Exit 0 on ok/unchanged, 1 on
  not-found, 2 on usage. The legacy print-only `generate-docs` is unchanged.
- **Managed-region model.** A fenced facts block inside `<remarks>`
  (`<!-- drag-lint:auto BEGIN -->` .. `<!-- drag-lint:auto END -->`) carrying
  index-grounded facts: **Called from**, **Calls**, **Used in units**, **Raises**,
  and **Returns**. A list longer than 15 shows its top 10 + `(+N more)`. Auto-added
  `<param>` tags carry a `<!-- drag-lint:auto param -->` marker. Regeneration is
  idempotent -- a second `document` run on an up-to-date comment reports `unchanged`
  and makes zero edits (verified byte-identical).
- **Repair mode.** An existing comment's hand-written `<summary>`/`<param>`/`<remarks>`
  prose is preserved verbatim (multi-line remarks kept per-line); missing `<param>`
  tags are added, managed tags for deleted params are dropped, and a hand-typed
  `<param>` for a deleted param is flagged (never deleted).
- **IDE "Document it"** context-menu item on a symbol node in the Structure tab --
  spawns `document --qname --apply` against the project index and reloads the buffer.
- Three new focused units under `src/doc/`: `DRagLint.Doc.Facts` (index -> facts,
  no text), `DRagLint.Doc.Regions` (sentinel-fenced text manipulation, no index),
  `DRagLint.Doc.Document` (orchestrator -> `TArray<TTextEdit>`).

### Notes
- The outgoing **Calls** section is a bounded, best-effort body text-scan (an
  identifier immediately followed by `(`, lexer-skipping strings/comments) -- it may
  over-capture a few non-calls (e.g. `Create`, typecasts); the section is omittable
  and **Called from** is the solid headline.
- The `DocStub` signature helpers (`ExtractParamList`, `ParseParamNames`,
  `SignatureHasReturn`) are now exported (visibility move only; `generate-docs`
  unchanged).

## v0.89.0-alpha -- 2026-07-05

AutoFix Chunk 2: widen the fixable-rule set and close the deferred items. Chunk 1
proved the "Fix it" vertical slice on three rules; this release makes **six more
rules fixable** (three total -> nine), adds a **risky-fix tag** to contain the one
behaviour-changing fix, locks the already-correct batch-gating behaviour with a
test + docs, and closes two Minors. An exhaustive 163-rule sweep confirmed nine is
the full mechanically-safe set -- the other 154 rules are report-only detectors that
need type/flow/rename/restructure, so no rule-widening remains. No index-schema
change (still v13); no IDE code change (the catalog `fixable` flag, "Fix it" menu,
and auto-fix checkbox all light up automatically from the registry).

### Added
- **Six more fixable rules** (each = a `FIXABLE_RULE_IDS` entry + a
  `BuildAutofixEdits` branch + a fixture): `redundant-not-not` (`not not X` -> `X`),
  `redundant-as-tobject` (`X as TObject` -> `X`), `boolean-comparison-true`
  (`X = True`/`X <> False` -> `X`; `X = False`/`X <> True` -> `not X`, with a
  compound-operand paren guard so `(A and B) = False` -> `not (A and B)`),
  `reserved-word-casing` (lowercase the keyword), `redundant-assigned-free`
  (`if Assigned(X) then X.Free;` -> `X.Free;`, whole-word `then` match + single-line
  guard), and `off-by-one-count` (append ` - 1` to the loop bound -- see Risky).
- **Risky-fix tag.** `off-by-one-count` is behaviour-CHANGING (it assumes a
  `to List.Count do` loop is a bug). Its fix is still applied by `--fix`, but the
  `--fix --json` output flags it `"risky": true` and the text preview prints a
  `[risky]` note so a human/AI reviews before a batch apply. Backed by a new
  `RISKY_FIX_RULE_IDS` registry + `IsRiskyFixRule`.
- **`IsSingleTokenAtom` helper** -- decides whether `not X` needs parentheses;
  treats an already fully-parenthesized operand as atomic (no double-wrapping).

### Changed
- **Batch fix respects the active rule set (documented + tested).** `lint --fix`
  and `lint-all --fix` apply quick-fixes only for *enabled* rules: a rule disabled
  in `drag-lint-lint.json` (or via `--disable`) is filtered out before the fix stage,
  so its findings are neither reported nor fixed. This already held (findings pass
  the `ShouldKeep` config filter before the `--fix` block); it is now locked by a
  regression test and documented in `docs/AI-USAGE.md`.

### Fixed
- **`--fix --json` `applied` is now per-finding.** It reflects whether an edit was
  actually produced for that finding (keyed by file|line|rule), not merely that
  `--apply` was passed -- a fixable-rule finding whose guard yields no edit, or a
  non-fixable finding targeted with `--apply`, now correctly reports `applied: false`.
- **`--fix --format sarif`** no longer silently falls back to text: it prints a
  clear stderr note (`--fix does not support SARIF output; using text output.`) and
  proceeds. Non-breaking.
- **Registry desync** -- `redundant-as-tobject` and `boolean-comparison-true` had
  fix branches but were missing from `FIXABLE_RULE_IDS`, so `rules --json` reported
  them `fixable: false` and the IDE "Fix it" menu would not offer them. Both are now
  registered (caught by the fixable-catalog test before release).

## v0.88.0-alpha -- 2026-07-05

AutoFix Chunk 1: the full "Fix it" vertical slice. drag-lint could already detect
lint problems and apply a whole-file `--fix` for three rules; now a single finding,
a unit, or a whole project can be fixed from the CLI (with `--json` for AI
orchestration) or from the IDE via a context menu, and the rule catalog advertises
which rules are fixable. Proven end-to-end on the three existing fixable rules
(`self-assignment`, `redundant-parentheses`, `redundant-cast`); widening the set is
a later chunk. No index-schema change (still v13).

### Added
- **Queryable fix registry.** The fixable-rule set (`self-assignment`,
  `redundant-parentheses`, `redundant-cast`) is now a single source of truth
  (`FIXABLE_RULE_IDS` + `IsFixableRule`) that both the catalog and the fixer read
  from; `BuildAutofixEdits` behaviour is byte-identical.
- **`fixable` flag in the rule catalog.** `rules --json` now emits
  `"fixable": true|false` per rule -- the one field that drives every downstream UI
  decision (which rules show a "Fix it" item and an auto-fix checkbox).
- **Single-finding fix.** `lint --file F --fix --fix-line L --fix-rule R [--apply|--json|--no-backup]`
  fixes exactly the finding at `(L, R)`. `--json` emits one object per targeted
  finding (`file, line, rule, fixable, applied, preview`) so an AI orchestrator can
  drive fixes token-free, bounded by the safe-fix registry. With no targeting flags,
  `--fix` behaves exactly as before (whole file).
- **Whole-unit and whole-project fix.** `lint <F> --fix --apply` fixes every fixable
  finding in a unit; `lint-all --fix --apply` fixes across every indexed unit and
  reports `applied N fix(es) across M file(s)`, `--json` aggregating per file.
- **IDE: "Fix it" / "Fix all" on the Diagnostics tree.** A context-sensitive popup:
  right-click a fixable finding -> **Fix it** (strips the issue, reloads the buffer,
  writes a `.bak`); right-click the **Diagnostics** root -> **Fix all in unit** /
  **Fix all in project**. Non-fixable findings grey the item. The buffer reload uses
  the deferred `ForceQueue` + `IOTAModule.Refresh` pattern.
- **IDE: per-rule "auto-fix" checkbox in Lint Options.** Every fixable rule gains a
  second **auto-fix** checkbox that round-trips an `"autofix"` array in the project's
  `drag-lint-lint.json` (new `FAutoFix` id-array in `TLintConfig`). (Gating "Fix all"
  by the active rule set lands in the next chunk.)

### Fixed
- **`lint` honours `--file` as a path alias.** `lint` previously read its target only
  positionally; it now accepts `--file <F>` (positional still wins if both are given),
  so the IDE's `lint --file ... --fix` command and the documented contract work.
- **`BuildAutofixEdits` doc-comment** now lists all three fixable rules (was missing
  `redundant-cast`).

## v0.87.0-alpha -- 2026-07-05

forms-csv navigation v4: the plan-editor form family that a tester reaches through the
`frmControlPlan2` **Plan** button -- but that static call-graph fan-in could not follow --
now renders a real click-path instead of "(no path from MAIN)". Bundles two earlier
same-day forms-csv / live-lint fixes into a release. No index-schema change (still v13).

### Added
- **forms-csv v4 -- interface-dispatch + hook-registration navigation.** The plan-editor
  family (`Z14slctFrm`, `Z19slctFrm`, and ~18 `TxxxPlan.EditForm` editors) now resolves to
  `frmMAIN -> ... -> frmControlPlan2 -> 'Plan' -> <form>` on a COMMON-inclusive (full-tree)
  index. Three layers: **L1** -- polymorphic interface dispatch (`APlan.EditForm`) is bridged
  by the existing name-based caller walk (the `refs` row records the bare method name +
  enclosing form method, so no interface/heritage lookup is needed); **L2** -- the
  proc-variable hook (`PlanEditFormHook := ShowPlanEditor`), invisible to any `refs` query,
  is recovered by a bounded source text-scan of hook registrations plus a dead-end
  continuation that rejoins the interface walk (one hook hop; multi-hop chains stay
  "(no path)"); **L0** -- a stderr guardrail: when forms have callers but cannot trace to
  MAIN (the launch bodies live in COMMON, absent from a CLIENT-only db), forms-csv now emits
  a one-line note "run against the full-tree index" instead of silently printing "(no path)".
  `FORMS_CSV_ALGORITHM` bumped to `4`. All changes are in `DRagLint.FormsMap.pas`;
  navigation for forms already resolved by plain edges is unchanged.

### Fixed
- **forms-csv provenance footer schema version.** The footer read `PRAGMA user_version`
  (which the engine never writes), so a current v13 index always printed `schema v0`,
  misleading a user into thinking the index was stale. It now reads `schema_meta.value`
  (the value migrate actually writes); a v13 index prints `schema v13`.
- **forms-csv header/provenance layout** (bundled from earlier this day): the
  `# forms-csv algorithm v...` provenance line moved from the top to a padded footer so the
  column header is row 1 (spreadsheet-friendly); total line count unchanged.
- **live-lint `unit-name-matches-file` false positive** (bundled): the rule now skips
  `drag-lint-live-*` buffer-snapshot files, so it no longer fires on every unsaved edit in
  the IDE (it was flagging in-flight buffers whose synthetic name never matches the real unit).

## v0.86.0-alpha -- 2026-07-05

IDE robustness pass: the plugin now defaults to the Win64 CLI everywhere, the Structure tab survives CLI
preamble/stderr noise, ANSI/UTF-16 sources index instead of being skipped, and read-only verbs can no longer
mutate the shared index. No index-schema change (still v13).

### Fixed
- **IDE Win64-by-default:** every drag-lint process the IDE plugin spawns now defaults to the Win64 CLI (the
  32-bit BPL is the only 32-bit artifact); one shared resolver replaced ~11 ad-hoc ones that were silently
  running a stale Win32 exe.
- **Structure tab robustness:** the outline JSON is sliced out of any CLI preamble noise and stderr is captured
  on its own pipe, so the Structure tab no longer shows "Code Elements 0"; Diagnostics are now sorted by line.
- **ANSI/UTF-16 source ingest:** valid CP1252 / UTF-16 source files (e.g. a `resourcestring` with (R)/(C) high
  bytes, SOFTWID.PAS class) now transcode to UTF-8 at ingest and INDEX instead of being skipped with an
  encoding error; their string literals become text-searchable.
- **Read-only query verbs:** outline/query/find-unit/surface/context/dump-refs now open the index read-only
  (`PRAGMA query_only`), so a read-looking command can never mutate the shared DB -- this kills the Win32
  trigger-drop side effect (a read verb was dropping the text-search sync triggers) and any DDL-on-read.
  Stale-schema DBs now get an actionable "run drag-lint index ... to migrate" message instead of a field error.

## v0.85.0-alpha -- 2026-07-03

Extract Method: the first refactoring-APPLY transformation with data-flow analysis behind it (the CFG
**liveness** pass this milestone built is reusable for future refactorings). No index-schema change (still v13).

### Added
- `extract-method` CLI verb (`--file --from-line --to-line --name`, `[--dry-run|--apply|--json|--no-backup]`,
  dry-run default) -- extracts a contiguous statement range in a single file into a new routine. v1 scope: value
  in-params + a single `Result` output. Refuses (exit 2, reason on stderr) on: 2+ escaping outputs, a
  conditionally-assigned escaping variable, escaping control flow (`Exit`/`goto`/a `Break`/`Continue` that would
  escape the extracted block), a selection that cuts a statement / crosses nesting / contains same-line
  multi-statements, an unknown parameter type, a name collision, a missing class `private` section, multi-var
  declaration lines for internal locals, and `with`/`asm`/`goto` routines.
- IDE **Ctrl+Alt+M** -- selection -> preview dialog -> apply -> reload, wired the same way as the other refactor
  keybindings. Manual IDE smoke verified 2026-07-05 (after a reload-mechanism fix: deferred `IOTAModule.Refresh`
  replaced `CloseModule`/`OpenModule`, which crashed the IDE when invoked from the active editor's key binding).
- `DRagLint.Analysis.Liveness.pas` -- new reusable analysis unit (`LiveAfterItem`/`LiveBeforeItem` boundary
  queries) built for Extract Method's variable classification (in/out/internal); the general-CFG liveness pass is
  intended to be reused by future refactorings (e.g. Split Variable apply, Inline Variable).

### Fixed
- A latent `VarUsedOutsideRun` no-op found en route while building the liveness pass.
- `drag-lint.dproj` was missing a `DCC_UnitSearchPath` entry, a gap surfaced while wiring the new analysis unit.

### Also since v0.83.0-alpha
- **v0.83.1-alpha** (hotfix, not separately released on GitHub) -- fixed the v13 migration being unreachable on
  any pre-v13 database (see below).
- **v0.84.0-alpha** (not separately released on GitHub) -- forms-csv Navigation column algorithm v3, interleaving
  the landing form's name into the click path (see below).

## v0.84.0-alpha -- 2026-07-03

### Changed
- **forms-csv Navigation column (algorithm v3)** -- the click path now interleaves the landing form's
  name after every button caption and ends with the target form, e.g.
  `frmMAIN -> 'Job List' -> frmJobList -> 'Open Folder' -> frmBlueprint4 -> 'Exit to Control Plan 2'
  -> frmControlPlan2 -> 'Plan' -> Z14slctFrm` -- a tester can now tell WHICH form each button is
  pressed on. Rendering is isolated in one `RenderPath` function for future format changes
  (e.g. tester sentences). Called From column unchanged. CSV provenance header reports `algorithm v3`.

## v0.83.1-alpha -- 2026-07-03

Hotfix: the v13 migration was unreachable on any pre-v13 database.

### Fixed
- **Migration abort on every pre-v13 DB** -- `CREATE INDEX idx_refs_enclosing ON refs(enclosing_symbol_id)` sat in the
  core `SCHEMA_DDL` array, which runs BEFORE the `Migrate()` ALTER that retrofits the column onto old refs tables
  (`CREATE TABLE IF NOT EXISTS` never reshapes an existing table). Result: EVERY command that opens a v12-or-older index
  (`index`, `forms-csv`, `lint-all`, ...) died with `no such column: enclosing_symbol_id` instead of migrating -- old DBs
  could not self-heal. Seen in the wild via the IDE plugin's "Forms CSV" menu on a v12 per-project DB. The index is now
  created only in `Migrate()` after its ALTER (its sole creation site, matching the v9/v11/v12 retrofit pattern), and
  `SCHEMA_DDL` carries an INVARIANT comment forbidding statements that reference retrofitted columns. No schema bump
  (still v13); fresh DBs are byte-identical.
- **Stale forms-csv smoke checks** -- `tests/autotest/run_formsmap.ps1` still encoded pre-v2 output (no provenance
  header line; `frmList` required first in Called From, predating standalone-function call-site detection). Updated to
  the intended v2 behavior; the suite is green again.

### Added
- `tests/autotest/run_migrate_v12.ps1` -- regression harness: builds a v12-shaped index (refs without
  `enclosing_symbol_id`), then asserts `index` and `forms-csv` migrate it transparently (column added, `schema_version`
  stamped 13, `idx_refs_enclosing` created) and exit 0.

## v0.83.0-alpha -- 2026-07-03

Two new OFF-by-default refactoring rules deepening flow + CQS coverage. No index-schema change (still v13); ships as a
full release. Both rules were built and verified on an autonomous fork, then reviewed before merge.

### Added -- rules (all OFF-by-default; opt in via `drag-lint-lint.json` `"enabled"` or `--rule`)
- `split-variable` (category `refactoring`, `info`, **OFF**) -- a local reused for two unrelated purposes: it has >=2
  DISJOINT def-use lifetimes where the earlier range is def+read AND a later whole-var def starts a second range that is
  also read (distinct from `overwrite-before-read`, whose first store is never read). Flow-based (backward liveness +
  forward read-since-def sweep). Restricted to LINEAR routines (bails on any branch/merge) to stay sound without a
  per-path lattice -- conservative, never a false positive. src/ FP=0 (10 genuine findings across 3 files).
- `separate-query-from-modifier` (category `refactoring`, `info`, **OFF**) -- a value-returning function that also mutates
  observable state (Command-Query Separation violation, Fowler). Conservative mutation predicate: a write to a class
  field (`Self.X := ...` or a bare `F`-prefixed identifier that is not a local/param). Only value-returning functions are
  considered (naturally excludes constructors, destructors, setter procedures). Pure-AST, fires once per function at its
  header. Inherently noisy in general (lazy-caching getters, fluent mutators) -> ships OFF. src/ FP=0 (3 genuine findings).

### Notes
- `object-leak` OwnsOracle enhancement (a candidate v0.83 item) was investigated and DEFERRED as an empirical no-op:
  `object-leak`'s "created" flag is purely syntactic (`ExprIsConstructor`), not gated on a type-ownership oracle, so it
  ALREADY catches `TFileStream`/`TMemoryStream`/`TBitmap` leaks. The ON rule was left untouched. Probe table in
  `docs/lint/DEFER-v083-object-leak-ownsoracle.md`.

## v0.82.0-alpha -- 2026-07-02

Reference-index `enclosing_symbol_id` attribution (schema v13) + three new OFF-by-default rules + a coupling-metric
retrofit. Resumes the `-alpha` suffix (the index schema is still evolving); shipped as a full release.

### Index / schema (v13)
- `refs.enclosing_symbol_id` -- every indexed reference is now attributed to the innermost enclosing routine (by
  `impl_start_line..impl_end_line` containment), computed per-file in the indexer. Additive migration
  (`ALTER TABLE refs ADD COLUMN enclosing_symbol_id`), NULL-safe (reads as 0) on un-reindexed DBs.
  **Reindex all DBs once** after upgrading to populate it. New `drag-lint dump-refs <file> --db` diagnostic surfaces
  the attribution (`name_text|start_line|enclosing_symbol_id|enclosing_symbol_name`).

### Added -- rules (all OFF-by-default; opt in via `drag-lint-lint.json` `"enabled"` or `--rule`)
- `feature-envy` (#14, category `refactoring`, `info`, **OFF**) -- a method that references another class's members more
  than its own class's (`maxForeign > own` and `maxForeign >= minAccess`, default 3). Groups the class's `call` refs by
  the new enclosing attribution, then splits own/foreign via a name-based member->declaring-class map (names declared by
  >1 class are skipped). Target-class resolution is name-based (no expression type inference) -> precision is bounded ->
  ships OFF. src/ FP=36 (dominated by RTL name collisions, e.g. a project `Format` method vs `SysUtils.Format`).
- `instability` (#11, category `metrics`, `info`, **OFF**) -- CK instability `I = Ce/(Ca+Ce)`; flags a class when its
  instability percent `>= instability` (default 80) AND `Ca+Ce >= instability-floor` (default 5). Pure integer arithmetic
  on CBO (Ce, efferent) + fan-in (Ca, afferent).
- `interface-object-mixing` (#4 first cut, category `resource-lifetime`, `info`, **OFF**) -- a same-routine dual handle:
  an object local aliased into an interface-typed variable AND manually `Free`d/`FreeAndNil`'d in the same routine -- the
  ARC/manual double-free hazard. Pure-AST, narrow same-routine slice (reuses the `freeandnil-on-interface` type map).
  src/ FP=0.

### Changed -- coupling metrics
- CBO / RFC / fan-in / fan-out now read `enclosing_symbol_id` for exact reference attribution instead of a per-ref
  line-range scan (more precise for nested procedures / overlapping spans, and cheaper). Guardrail: findings are
  byte-identical on a full src/ sanity run. `LCOM4` is unchanged (it is an AST identifier re-walk, not ref-attribution).

### Fixed (v0.81 review carry-overs)
- `default-encoding-io`: a filename string literal that merely contains the text "TEncoding" no longer falsely suppresses
  the finding (string-literal argument nodes are skipped in the encoding scan).
- Exit code is derived from the post-suppression survivor set, so a bare command whose only matches were OFF-by-default
  rules now prints "0 finding(s)" AND exits 0 -- consistently across `lint` / `lint-all` / `lint-project`.

## v0.81.0 -- 2026-07-02

Portability + architecture "tail" rules. All three new rules ship **OFF-by-default** (opt in via
`drag-lint-lint.json` `"enabled"` or `--rule`).

### Added -- portability (category `platform`)
- `default-encoding-io` (#9, `warning`, **OFF**) -- file I/O that uses the default (ANSI/locale) encoding where an
  explicit `TEncoding` should be passed (a Win64/Unicode data-corruption hazard): `TStrings/TStringList.LoadFromFile`/
  `SaveToFile`, `TFile.ReadAllText`/`WriteAllText`/`ReadAllLines`/`AppendAllText`, and `TStreamReader`/`TStreamWriter.Create`
  called with no `TEncoding` argument. Pure-AST (a twin of `insecure-temp-file`). OFF-by-default: src/ FP=65 across 16
  files (dominated by intentional `ReadAllText` on config/project files).

### Added -- architecture coupling metrics (category `metrics`)
- `fan-out` (efferent coupling Ce, `info`, **OFF**) -- a class that depends on more than the threshold of other classes.
  Reuses the CBO computation, so it intentionally mirrors `high-coupling`; it ships OFF-by-default (opt-in) to avoid
  double-firing with the ON `high-coupling` in default output, for users who prefer the fan-in/fan-out framing.
- `fan-in` (afferent coupling Ca, `info`, **OFF**) -- a class referenced by more than the threshold of OTHER classes (a
  widely-depended-on hub whose changes ripple widely). A new whole-project reverse-aggregation over `type_use` references
  (inverts CBO's efferent set, deduped per source, excluding self + transitive ancestors). Default threshold 20 (needs
  field tuning; ships OFF). Name-based like CBO -- a class name shared across units can over-count (documented).

### Deferred (planned for v0.82, needs the indexer/flow work)
- `#4 interface/object mixing`, CK `instability` (`Ce/(Ca+Ce)` -- needs a range-based flag shape), and `feature-envy`
  are deferred to v0.82. feature-envy specifically needs a new `enclosing_symbol_id` on the reference index (references
  currently have no enclosing-method attribution), which will also sharpen CBO/RFC/LCOM and enable method-level
  find-callers.

## v0.80.0 -- 2026-07-02

**First full (non-pre-release) build.** v0.71-v0.79 were `-alpha` pre-releases; v0.80.0 graduates off the
alpha suffix. The project is still pre-1.0 (expect breaking changes until v1.0), but published releases are
now marked as full releases rather than pre-releases.

### Added -- store-backed refactoring signals (category `refactoring`, all OFF-by-default)
- `mutable-global-variable` (Global Data, `info`, **OFF by default**) -- a writable unit-level global `var`
  (generalizes `global-form-variable` to any type, not just form classes). Pure-AST: unit-scope `declVars`
  only, procedure-locals and `const`/typed-const excluded. src/ FP=68 across 27 files (mostly legitimate
  `G`-prefixed singletons) -> OFF; opt in via `"enabled": ["mutable-global-variable"]` or `--rule`.
- `repeated-type-switch` (Replace Conditional with Polymorphism, `info`, **OFF by default**) -- the same
  `case` selector text appearing across **3+ distinct methods** (a polymorphism candidate). Project-wide
  (`lint-all`/`lint-project`); groups normalized selector text across enclosing methods, one finding per
  occurrence, deterministic ordering. Name-based, so unrelated classes sharing a selector name can group
  (a documented false-positive) -> OFF; opt in. src/ FP=4 (all shared param-name collisions).
- `middle-man` (Remove Middle Man, `info`, **OFF by default**) -- a class with 3+ body methods where **more
  than half** are pure one-line delegations to the **same** declared field (`Result := FImpl.X(...)` /
  `FImpl.Y;`). Store-backed per class, reuses the LCOM4 method-body walk; target is restricted to declared
  fields (`Self`/locals/params/globals excluded) to cut noise. Documented false-negatives: only
  single-statement `Result:=`/bare-void bodies, only declared-field targets. src/ FP=0, but facades/wrappers
  are legitimate middle-men -> OFF; opt in.

### Fixed
- `lint-project` now filters its output through the shared config/`ShouldKeep` path (`FinalizeAndOutput`), so
  an OFF-by-default project rule (e.g. `repeated-type-switch`) no longer leaks into a bare `lint-project`
  run. ON-by-default project rules are unaffected. (Side effect: `lint-project --json` is now pretty-printed
  to match `lint-all`; field names/order are unchanged.)

### Changed -- v0.79 review cleanups
- `double-free`: the `warning` (definite) branch now reads "Object X **is** freed twice" while the `info`
  (possible) branch keeps "may be freed twice" -- the two severities no longer share one message string.
- `magic-literal`: numeric literals inside a **compound const initializer** (e.g. `const K = 60*1000;`) are
  now exempt via a bounded, null-safe parent walk (previously only a direct `defaultValue` parent was exempt).
- `not-assigned-interface`: added fixtures exercising the `X as T` deref and multi-hop `X.A.B` chain paths.
- Flow-engine tests: renamed the misleading `TestFreedStateReassignClears` to
  `TestFreedStateReassignThenFreeEndsDangling` and added a genuine reassign-clears test.

### Deferred
- `feature-envy` (Move Function, #14) is **deferred to v0.81**. A scout confirmed the symbol store cannot
  attribute a reference to its enclosing **method** (references have no enclosing-method column, and
  `FindContainingSymbol` keys on the declaration span, not the implementation-body span), so per-method
  cross-class member-access attribution can't be done at an acceptable false-positive rate without
  expression-level type inference. See `docs/lint/MISSING-FEATURES.md` section 14.

## v0.79.0-alpha -- 2026-07-02

### Added -- data-flow (M2) rules
- `not-assigned-interface` (#4 nullability, `warning`, ON) -- an interface-typed local
  **dereferenced** (`X.Method` / `X as T`) on a path where it was never assigned -> a nil-interface
  call (EAccessViolation/EInvalidCast). Reuses the M2 definite-assignment lattice for the interface
  subset that `used-before-assignment` skips; `warning` when unassigned on all paths, `info` on some.
  **Known limitation:** the short-circuit heuristic that keeps `if Supports(X, IFoo) and X.M then`
  quiet also suppresses a deref of any var passed as an argument to an earlier `and`/`or` operand's
  call (not just `out`/`var` params), so a genuine nil-deref guarded that way is a (safe-direction)
  false-negative -- tightening it needs callee parameter-mode resolution (a store).
- `double-free` (#5, `warning`, ON) -- `X.Free` reachable twice on a path with no reassignment and no
  nil-ing between (frees a dangling pointer). New forward `TFreedState` data-flow lattice; a raw
  `X.Free` leaves the var dangling while `FreeAndNil(X)`/`X.DisposeOf` clears it, so `FreeAndNil` then
  `Free` is correctly silent. `warning` when double-freed on all paths, `info` on some. Name-based
  (aliased frees `Y := X; X.Free; Y.Free` are a documented false-negative).

### Added -- Fowler refactoring-catalog signals (new category `refactoring`)
- `message-chain` (Hide Delegate, `hint`, ON, `threshold` default 4) -- a member-access chain
  `a.b.c.d...` longer than the threshold. Qualified type/unit names are excluded structurally.
- `magic-literal` (Replace Magic Literal, `hint`, **OFF by default**) -- an unexplained numeric literal
  (not `0`/`1`/`-1`/`2`, not in a const/enum/case/range/initializer context). Opt in via `"enabled"`.
- `boolean-flag-parameter` (Remove Flag Argument, `hint`, **OFF by default**) -- a `Boolean` parameter
  that drives an `if`/`case`/`while` condition in the body (selects behavior). Skips overrides + Sender handlers.
- `public-writable-field` (Encapsulate Variable, `info`, **OFF by default**) -- a `public` instance field
  of a class (expose via a property). Excludes `published` (DFM components) and records.
- `loop-control-flag` (Replace Control Flag with Break, `hint`, **OFF by default**) -- a `while`/`repeat`
  whose exit is driven by a Boolean flag assigned `True`/`False` in the loop body.

### Changed
- Cleanup: removed an unused dictionary in the LCOM4 metric; grouped the `metrics` catalog block after
  the `project-wide` rules. Added a DIT cycle-guard store fixture.

## v0.78.0-alpha -- 2026-07-02

### Added
- CK class metrics (#6): `deep-inheritance` (DIT), `too-many-children` (NOC),
  `high-coupling` (CBO), `high-response` (RFC), `low-cohesion` (LCOM4). Store-backed,
  project-wide (lint-all / lint-project), ON by default, category `metrics`,
  configurable `threshold` per rule. LCOM shipped as LCOM4 (connected components).
  Known limits: DIT undercounts without the RTL/library index (external parents
  count as one hop); resolution is name-based; CBO is efferent (type-use) only.
  `low-cohesion` defaults high (`threshold` 26, vs 6-50 for its siblings) on
  purpose: OTA/NTA interface-implementer classes and stateless `class function`
  utility/facade classes structurally maximize LCOM4 without being genuine
  god-classes, so a low default is pure noise on idiomatic Delphi -- lower it if
  your codebase does not lean on those idioms.

## v0.77.0-alpha -- 2026-07-02

- feat(lint): `duplicate-code` (#6) -- Type-2 (renamed-identifier tolerant) clone detection, within-file and cross-file (lint-all), via Rabin-Karp maximal-match with coverage-based overlap suppression. `info`, ON by default, `threshold` (min normalized tokens) default 90 (catches a copy-pasted ~12-line routine, ~96 tokens).
- feat(lsp): the IDE (LSP) diagnostic path now surfaces `duplicate-code` and honors an up-tree lint config (`drag-lint-lint.json` / `drag-lint.json`) for rule enable/disable + severity overrides -- previously the LSP ignored all config, so noisy rules could not be silenced in the editor. Syntax errors + compiler findings are always shown.

## v0.76.0-alpha -- 2026-07-01

Closes the last pure-AST loose ends and adds the first cheap store/graph-backed
rules on a new store-fixture test harness.

### Test infrastructure

- **`tests/lint-store/` store-fixture harness** (`run_store_tests.ps1`) -- indexes
  each case directory into a throwaway SQLite store, then runs the store-bearing
  check path (`check-ast --db` per file, or `lint-all --db` for the whole project)
  and compares against an `expected.txt` directive file. This unblocks testing
  store / uses-graph rules that the file-only `lint <file>` harness cannot exercise.

### Added -- security (MISSING-FEATURES #10)

- **`dfm-hardcoded-credential`** (`warning`) -- a credential-named DFM property
  (`Password`, `Pwd`, `Secret`, `ApiKey`, `PrivateKey`, `Passphrase`) assigned a
  non-empty string literal in a form resource. Secrets in a `.dfm` ship in the exe
  and land in source control.
- **`insecure-temp-file`** (`warning`) -- a file read/write API (`SaveToFile`,
  `LoadFromFile`, `WriteAllText`, `TFileStream.Create`, ...) called with a
  hardcoded temp path (`C:\Temp\`, `\Temp\`, `/tmp/`, `\Windows\Temp`). Predictable,
  world-readable location prone to races/symlink attacks.

### Added -- resource / memory (MISSING-FEATURES #5)

- **`abstract-method-instantiation`** (`warning`, store-backed) -- `TFoo.Create`
  where `TFoo` or a class ancestor declares an abstract method (a virtual method
  with no body) that no class in the hierarchy overrides -- instantiating it and
  calling that method raises `EAbstractError` (compiler W1020). Resolves methods +
  ancestors across units via the symbol store.

### Added -- platform / portability (MISSING-FEATURES #9)

- **`nativeint-truncation`** (`warning`) -- a 32-bit cast (`Integer`, `Cardinal`,
  `LongInt`, `LongWord`) of a `NativeInt`/`NativeUInt`/`IntPtr`/`UIntPtr`/`PtrInt`/
  `PtrUInt` value truncates the high 32 bits on Win64. Sibling of
  `win64-pointer-cast` (which fires on true pointer types).

### Added -- architecture (MISSING-FEATURES #11)

- **`circular-uses`** (`warning`, store-backed) -- a strongly-connected component
  of the unit uses-graph (a set of units that transitively use each other). Tarjan
  SCC over the store's uses edges; one finding per cycle, anchored at the
  alphabetically-first unit with the full member list. Distinct from
  `interface-reference-cycle` (interface-section symbol references).

### Added -- style (MISSING-FEATURES #2)

- **`multiple-statements-per-line`** (`hint`, **off by default**) -- two or more
  statements sharing one source line (`a := 1; b := 2;`). One finding per line.
  Opt in via `"enabled"` / `--rule` (pure style; noisy on terse codebases).

### Deferred

- **DIT/CBO** and the rest of the CK metric suite (NOC/RFC/LCOM) are deferred to
  v0.77 so the class-metric rules ship together; a project-only store lacks RTL
  ancestors, which limits DIT signal in isolation.
- **`variant-record-type-punning`**, **`double-free`**, **nullability**, and
  **clone/duplicate-code detection** remain for later (need M2 flow / a dedicated
  clone engine).

## v0.75.0-alpha -- 2026-07-01

### Added -- type-system / casts (MISSING-FEATURES #4)

- **`lossy-cast`** (`info`) -- an Ansi-narrowing cast (`AnsiString`, `AnsiChar`,
  `ShortString`, `RawByteString`) of a Unicode-string operand drops characters
  outside the active code page (compiler W1057).

### Added -- resource / memory (MISSING-FEATURES #5)

- **`create-inside-try`** (`warning`) -- a `try..finally` whose first protected
  statement is `X := TFoo.Create` -- if the constructor raises, the `finally`
  frees an undefined reference. Construct the object before the `try`. Handles
  both paren-less `TFoo.Create` and `TFoo.Create(...)`.

### Added -- complexity / metrics (MISSING-FEATURES #6)

- **`cognitive-complexity`** (`info`, threshold `25`) -- a SonarSource-style
  cognitive-complexity metric: each control-flow structure adds 1 + its nesting
  depth, and each `and`/`or`/`xor` adds 1. It rewards flat code and penalises deep
  nesting (unlike the flat cyclomatic count). Default 25 (cognitive scores higher
  than cyclomatic); configurable via `"thresholds"`.

### Added -- security (MISSING-FEATURES #10)

- **`weak-random-for-security`** (`warning`) -- a security-named variable
  (token/password/secret/salt/nonce/apikey/...) assigned from `System.Random` /
  `RandomRange`, which is not cryptographically secure. Use a CSPRNG for tokens,
  keys, and salts.

## v0.74.0-alpha -- 2026-07-01

### Added -- type-system / casts (MISSING-FEATURES #4)

- **`exhaustive-enum-case`** (`warning`, **OFF by default**) -- a `case` on an
  enum-typed selector that omits some members and has no `else` silently ignores
  them (and any member added to the enum later). Enum members are resolved from a
  same-file map (built from `declEnum`/`declEnumValue`, so it works with no `--db`)
  or, cross-unit, from the symbol store (`skEnum` -> its `skEnumValue` children).
  Bails on a range label (can't expand without ordinals). Ships OFF because a case
  that intentionally handles a subset with no `else` is common; opt in via
  `drag-lint-lint.json` `"enabled": ["exhaustive-enum-case"]` or `--rule` -- built
  for enum-heavy codebases.

### Added -- complexity / metrics (MISSING-FEATURES #6)

- **`unit-too-large`** (`info`, threshold `2000`) -- flags a unit exceeding N
  source lines. Configurable via `"thresholds": { "unit-too-large": N }`.

### Notes

- `exhaustive-enum-case` is the first store-aware lint rule that also works purely
  from a single file's AST (same-file enums) -- so it is exercised by the file-only
  test harness while still resolving cross-unit enums when a store is present.
- Still deferred in #4: lossy Ansi<->Unicode casts and nullability (flow/type
  analysis); in #6: cognitive complexity, the CK suite, and clone detection.

## v0.73.0-alpha -- 2026-07-01

### Added -- control-flow / expression (MISSING-FEATURES #8)

- **`repeated-else-if-condition`** (`warning`) -- the same condition text repeats
  in one `if` / `else if` chain, so the later branch is unreachable. The chain is
  walked from its top via the `else` field, comparing normalised condition text
  case-insensitively.
- **`property-references-itself`** (`warning`) -- a property whose `read`/`write`
  accessor is the property itself, which recurses forever. Detected by counting
  identifiers in the `declProp` that match the property name (excluding the name
  node and the type), so it needs no accessor-field knowledge.

Both pure-AST, on by default, 0 findings over the `src/` sanity sweep. Closes #8's
pure-AST items.

## v0.72.0-alpha -- 2026-07-01

### Added -- resource / memory (MISSING-FEATURES #5)

- **`destructor-without-override`** (`warning`) -- a class-declaration destructor
  that carries no `virtual`/`dynamic`/`override`/`abstract` directive hides the
  inherited virtual `Destroy` (objects leak). Flags the declaration only (a
  `class destructor` and the implementation signature are excluded).

### Added -- complexity / metrics (MISSING-FEATURES #6)

- **`case-with-too-few-branches`** (`hint`, threshold `2`) -- a `case` with fewer
  than N branches reads better as an `if`. Counts `caseCase` arms (an `else` is
  not one). Configurable via `"thresholds": { "case-with-too-few-branches": N }`.
- **`boolean-expression-complexity`** (`info`, threshold `4`) -- a boolean
  expression with more than N `and`/`or`/`xor` operators is hard to read; flagged
  once at the top of the operator chain. Configurable threshold.

### Added -- exceptions (MISSING-FEATURES #7)

- **`exception-constructed-but-not-raised`** (`warning`) -- a bare-statement
  `E...Create(...)` (an exception-looking class constructed as a statement) with
  no `raise` -- a common forgotten-`raise` bug. A raised call is the `raise`
  node's operand, so it is not flagged; an assigned one is not a bare statement.
- **`duplicate-exception-handler`** (`warning`) -- two `on <Class>` handlers for
  the same class in one `try`'s `except` -- the second is unreachable. Scoped to a
  single `try` (nested `try` handlers are its own).

### Notes

- All five are pure-AST, on by default. FP-sanity over `src/` (101 files): four
  produce 0 findings; `boolean-expression-complexity` produces 26, all legitimate
  complex expressions (5-64 operators) at `info` severity with a configurable limit.

## v0.71.0-alpha -- 2026-07-01

### Added -- autofix subsystem (MISSING-FEATURES #12)

- **`drag-lint lint <file> --fix [--apply]`** (and `lint-all`) -- a quick-fix
  engine. Dry-run by default: it prints the edits it *would* make; `--apply`
  writes them, backing each file up to `<file>.bak` first (`--no-backup` to
  skip). Built on a new `tekReplaceInLine` char-range text-edit primitive.
  Seed fixes: **`self-assignment`** (delete the line), **`redundant-parentheses`**
  (strip the outer parens), and **`redundant-cast`** (`TFoo(x)` -> `x`).

### Added -- cast rules (MISSING-FEATURES #4)

- **`redundant-cast`** (`hint`, on by default) -- flags a no-op hard cast
  `TFoo(x)` where `x` is already declared exactly `TFoo` (pure-AST, via a
  per-file type map). T-prefixed class-like target + single-identifier argument
  only, to avoid scalar-cast noise; near-zero false positives. Autofixable.
- **`unsafe-typecast-without-is`** (`warning`, **OFF by default**) -- flags a
  hard cast `TFoo(x)` of an object reference to a *different* class with no
  guarding `x is TFoo`. If `x` is not really a `TFoo` at run time the cast
  crashes or corrupts. Fires only when both target and operand are plausible
  class types (`x` declared `TObject` or a different `T`-class -- a genuine
  down/cross-cast); value/record casts (`TDateTime`/`TColor`/`TRect`...), the
  redundant same-type cast, `TObject` upcasts, and guarded casts are all
  skipped. Ships off because many unguarded casts are provably safe to the
  author (a src sweep found only event-handler `T...(Sender)` casts). Opt in via
  `drag-lint-lint.json` `"enabled": ["unsafe-typecast-without-is"]` or
  `--rule unsafe-typecast-without-is`.

### Added -- dead-code #2 tail (cont.)

- **`function-result-ignored`** (`hint`, **OFF by default**) -- flags a
  bare-statement call (a call used as a statement, result discarded) to a
  same-unit function (a routine declared with a return type). Opt in via
  `drag-lint-lint.json` `"enabled": ["function-result-ignored"]` or
  `--rule function-result-ignored`. It ships off because discarding a function
  result is common and usually intentional in Delphi (builder/adder/runner
  functions), so on real code it is dominated by false positives; a future
  store-backed, effect-aware pass could make it default-on.

### Deferred

- The remaining #4 cast rules (lossy Ansi<->Unicode, exhaustive enum-case,
  nullability) need the symbol store (member sets, exact cross-unit types) and
  cannot be exercised by the file-only lint harness -- deferred to a later
  store-backed pass. More `--fix` quick-fixes for `.scm`-defined rules
  (`redundant-not-not`, `boolean-comparison-true`) await an explicit fix-spec
  payload on the finding (span-surgery from message text is fragile).

## v0.70.0-alpha -- 2026-07-01

### Added (dead-code tail -- MISSING-FEATURES #2)

- **`redundant-parentheses`** (`hint`) -- flags an expression wrapped in
  redundant parentheses: nested `((X))` or a lone term `(X)` / `(1)`. Parens
  around a composite expression (binary, call, dotted access, ...) are kept.
  Const/var initializer and array/record constructor contexts are skipped --
  there a single-element `(x)` is a required constructor, not a redundant paren.
- **`commented-out-code`** (`hint`) -- flags a comment whose entire stripped
  text is a single Delphi statement: an anchored `lhs := rhs;` (bare lvalue
  path) or `idpath(...);`. Compiler directives (`{$...}`) and `///` doc comments
  are skipped; prose that merely quotes `:=` or a call inside a sentence is not
  flagged (that was the dominant false positive, tuned out against a src sanity).

### Changed (plugin -- Lint Options tab)

- Rule search moved onto its own row with a magnifier glyph + `Search` label.
- Profile switching no longer re-spawns `drag-lint rules --json`; it re-renders
  from the cached catalog (the rule set is static across profiles) -- noticeably
  faster.

### Deferred

- `function-result-ignored` (needs symbol-store type resolution; FP-prone as
  pure AST) and `multiple-statements-per-line` remain deferred -- see
  MISSING-FEATURES #2.

## v0.69.0-alpha -- 2026-07-01

### Added (naming -- D3, closes MISSING-FEATURES #1)

- **`reserved-word-casing`** (`info`, **on by default**) -- flags Pascal keyword
  tokens not written in lowercase (`Begin`/`VAR`/`And`). `True`/`False`/`nil` are
  convention-exempt; disable via `"keyword_case": ""`.
- **`hungarian-or-short-identifier`** (`info`, **off by default**) -- flags
  parameter/local names that are overly short (< `min_identifier_len`) or carry a
  Hungarian type prefix. Enable via `"short_identifier_check": true`. Loop counters
  `i`/`j`/`k`/`n`/`x`/`y` exempt.
- New `naming` config keys: `keyword_case`, `min_identifier_len`,
  `hungarian_prefixes`, `short_identifier_check`.

### Added (rule catalog -- D1a)

- **`drag-lint rules [--json] [--category <name>] [--rules-dir <dir>]`** -- a single
  machine-readable catalog of every rule (built-in + external `.scm`) with id,
  category, title, default severity, default-enabled, source, and parameters, plus
  per-category and total counts. New unit `DRagLint.Lint.RuleCatalog` holds the
  built-in registry; `.scm` rules are merged from their sidecar `.json`.

### Added (refactor CLI -- D2a)

- **`drag-lint rename --kind symbol --name <QName> --to <New>`** -- index-driven
  cross-unit rename. Dry-run preview by default; `--json` emits the edit set;
  `--apply` writes (backups on, `--no-backup` to suppress; ANSI/CRLF preserved).
  Refuses to rename to a reserved word or to a name already declared in the same scope.
- **`drag-lint rename --kind param --file <F> --line <L> --col <C> --to <New>`** --
  routine-local rename of a parameter or local variable (the `param-name-prefix`
  autofix). Single-file, AST-driven; syncs the matching forward/interface header;
  conservatively skips shadowing nested routines, qualified members (`exprDot`/`genericDot`),
  and `with` blocks.

### Added (refactor CLI -- D2b)

- **`drag-lint find-unit --name <Symbol> --in <file>`** -- add the unit that
  declares `<Symbol>` to `<file>`'s uses clause (implementation uses preferred).
  Dry-run default; `--json`; `--apply` (backups on, ANSI/CRLF preserved). No-op
  when the unit is already imported.
- **`drag-lint safe-delete --name <QName>`** -- delete a symbol's declaration
  (and implementation body, for a routine) ONLY when it has zero references
  (name-text check); refuses otherwise. Dry-run default; `--json`; `--apply`.
- New unit `DRagLint.Refactor.TextEdit` (range insert/delete applier) backs both.

### Added (IDE -- D1b)

- **"Lint Options" dock tab** (4th tab, next to Structure / Search / Find Usages)
  -- a VCL `TFrame` (`TLintOptionsFrame`) that shells out to `drag-lint rules
  --json` to load the rule catalog, then renders rules grouped by category. Each
  category has a tri-state header checkbox that toggles the whole group; each rule
  gets an individual checkbox plus inline param editors (`TSpinEdit` for int
  params, `TEdit` for string/naming params). A counts header shows `N rules across
  M categories, K enabled`. Reads and writes the active project's
  `drag-lint-lint.json` via the new pure serializer `TLintConfigWriter`
  (`DRagLint.Lint.ConfigWriter`). Every catalog param round-trips to the exact
  config location the linter reads (naming params -> the `naming` block,
  complexity thresholds -> the `thresholds` block, `min_identifier_len` ->
  `naming.min_identifier_len`). The CLI remains the consumer of record; the tab
  only edits the JSON. Completes v0.69 deliverable D1 (D1a shipped the `drag-lint
  rules --json` catalog; D1b is the IDE tab that consumes it).
- **Named profiles** -- the Lint Options tab manages a named-profile combo: profiles
  are stored in `drag-lint-lint.json` under a `profiles` key, each capturing the full
  settings snapshot (enabled/disabled rules, thresholds, naming params). The combo is
  editable (rename, add, delete); switching profiles instantly reloads the panel.
- **`drag-lint lint --profile <name>`** -- CLI flag that loads and applies a named
  profile's complete settings (enable/disable + thresholds + naming) before running,
  previously enable/disable only.
- **Live rule-search box** -- a filter input above the rule list; typing narrows the
  visible rules by id or title substring (case-insensitive, instant).
- New units: `TLintOptionsFrame` (`src\delphi-plugin\DragLint.Plugin.LintOptionsFrame.pas`),
  `TLintConfigWriter` (`src\lint\DRagLint.Lint.ConfigWriter.pas`).
- Note: IDE tab UI is compile-verified; final in-IDE click-test pending.

### Fixed

- The FireDAC `FTS5 probe` diagnostic now writes to stderr instead of stdout, so it
  no longer corrupts `--json` output from store-backed commands.

## v0.68.0-alpha -- 2026-06-30

Naming-convention wave (#1), dead/redundant-code tail (#2), and the final data-flow
item (#3). 12 new rules, all enabled by default. Naming rules are `info`; dead-code
and data-flow rules are `warning`.

### Added (naming conventions -- 7 rules, `info`, `lint <file>`)

All naming rules are config-driven via a new `naming` block in `drag-lint-lint.json`.
Built-in defaults follow common Delphi conventions; the rules are hardened against
frequent real-world patterns (see below). Tune the `naming` block per project.
Disable any individual check by setting its value to `""` (string) or `[]` (array)
in the config, or by listing the rule id under `disabled`.

**New `naming` config block** (shown with defaults):

```json
"naming": {
  "type_prefix":  { "class": "T", "exception": "E", "interface": "I", "pointer": "P" },
  "field_prefix": "F",
  "param_prefix": "",
  "method_case":  "PascalCase",
  "const_case":   ["PascalCase", "UPPER_CASE"],
  "local_case":   "PascalCase"
}
```

- **`type-name-prefix`** -- class type must start with `T`; interface with `I`; pointer
  type with `P`; exception class (ancestry reaches `Exception`) with `E`. The
  exception-class sub-check uses the M1 resolver when a symbol store is present; falls
  back to the `T` rule on the no-store `lint <file>` path (no guessing).
- **`field-name-prefix`** -- class instance field name must start with `F`. Published
  auto-generated DFM component fields on form/frame classes are skipped.
- **`param-name-prefix`** -- routine parameter name must start with the configured
  prefix. `Self` is always skipped. **Disabled by default** (`param_prefix: ""`);
  param-prefix conventions are project-specific (e.g. `"p"` for pFoo-style, `"A"` for
  Embarcadero-style). Set a non-empty prefix to enable.
- **`method-pascalcase`** -- method/routine name must be PascalCase.
- **`const-casing`** -- declared constant or enum member name must match one of
  `const_case` (default: `PascalCase` or `UPPER_CASE`).
- **`local-var-casing`** -- local variable name must be PascalCase and must not carry
  the field or param prefix (`FFoo`/`pFoo` in a local is a naming smell).
- **`unit-name-matches-file`** -- the `unit X;` identifier must equal the file's base
  name (case-insensitive on Windows). One finding per unit.

### Added (dead/redundant-code -- 3 AST rules + 1 data-flow rule, `warning`)

**Per-file (`lint <file>`) path:**

- **`unused-parameter`** -- a parameter never read in the routine body. Guards: skips
  parameters of `override` methods, interface-method implementations, event-handler
  signatures (e.g. `Sender: TObject`), message-method directives, and
  `assembler`/`external` bodies -- all of which must keep the parameter for signature
  compatibility. Also skips `out`/`var` parameters (caller-visible).
- **`identical-then-else`** -- an `if C then S1 else S2` where `S1` and `S2` are
  syntactically identical (normalized subtree text comparison). Flags real copy-paste
  bugs; the two branches always produce the same result regardless of `C`.
- **`referenced-never-set`** -- a `private`/`strict private` class field that has at
  least one read but zero writes anywhere in the declaring unit. The field always holds
  its zero value, making every read return a misleading default. Guards: skips
  `published` fields, form/frame/`TComponent`-streamed classes (DFM/RTTI streaming
  writes them invisibly), and fields initialized in their declaration.

**Store-backed (`lint-all --db` / `lint-project --db`) path:**

- **`unused-private-member`** -- a `private`/`strict private` method, field, const, or
  nested type with zero references in the symbol index. Mirrors `unused-public-symbol`
  but scoped to private visibility (lower false-positive rate -- privates cannot be
  used cross-unit). Guards: skips published fields and RTTI/`{$M+}`-streamed members.
- **`unused-unit-in-uses`** -- a unit in a `uses` clause none of whose exported symbols
  are referenced by the using unit. Conservative guard: skips units plausibly used only
  for operator overloads, class/record helpers, or `initialization`/`finalization`
  side effects; also skips a small allow-list of known side-effect units. Flags only
  when zero referenced symbols are affirmatively found.

### False-positive hardening

The rules include several guards that make them near-zero-FP on real Delphi, VCL, and
DevExpress code:

- **`type-name-prefix` / `field-name-prefix`**: accept the prefix followed by any
  letter, so `TfrmMain` (T + lowercase form convention), `FfID`, and DevExpress component
  types such as `TdxBarManager` / `TcxGrid` (T + lowercase) are recognized -- not flagged.
- **`field-name-prefix`**: auto-generated published DFM component fields on form/frame
  classes (the implicit-first section, any component type including DevExpress controls)
  are skipped entirely; only fields in explicit `private`/`protected`/`public` sections
  are checked.
- **`method-pascalcase` / `local-var-casing`**: short all-caps abbreviations (`OK`,
  `ID`, `GLE`, `FF`, length <= 4) are exempt from the PascalCase requirement.
- **`method-pascalcase`**: methods in a `published` or implicit-first section (form event
  handlers such as `btnOkClick`) are skipped.
- **`unused-parameter`**: VCL/FMX event handlers -- a routine whose first parameter is
  `Sender` -- are skipped entirely (all params are signature-bound); plus the existing
  override / interface / message / asm / external / var / out guards.
- **`unit-name-matches-file`**: basename comparison is path-separator-robust (handles
  both `/` and `\`).
- **`unused-private-member`**: property getter/setter accessors and read/write-clause
  backing fields are excluded -- a property's `read GetX write SetX` accessors are not
  flagged as unused even though the index does not link them via the property clause.

### Known limitations

- **`unused-private-member`**: the index does not track all intra-class private
  method-to-method calls, so a private method called only by another method of the same
  class may still be reported (a residual false positive, shared with
  `unused-public-symbol`).
- **`unused-unit-in-uses`**: near-zero-FP by construction (it only over-credits
  references, so it never flags a genuinely-used unit), but a unit used ONLY for
  operator overloads, class/record helpers, or `initialization`/`finalization` side
  effects without a referenced symbol may be flagged unless it is in the built-in
  side-effect allow-list (which is intentionally small). Expand the allow-list or
  disable per-project if needed.

### Notes

- All 12 rules flow through the v0.66 `FinalizeAndOutput` tail: severity remap,
  `disabled`/`enabled`, `--disable`, `--fail-on`, SARIF output, and baseline all apply
  without per-rule plumbing.
- Naming rules run on the `lint <file>` path. `unused-private-member` and
  `unused-unit-in-uses` run on the `lint-all --db` / `lint-project --db` path.
- Deferred (NON-GOALS for v0.68): `function-result-ignored`, `commented-out-code`,
  `redundant-parentheses`, `multiple-statements-per-line`.
- Harness: 112/112 fixtures green.

## v0.67.0-alpha -- 2026-06-29

Rule-accuracy fixes (false positives reported on real ORM3 code).

### Fixed
- **length-zero-compare** no longer fires on dynamic arrays. The `X = '' / X <> ''`
  suggestion is valid only for strings, so the rule is now type-aware: it fires
  only when the `Length()` argument resolves to a string type (exact via the symbol
  store on `check-ast --db` / `lint-all --db`; the intrinsic-string-type name
  heuristic via the per-file declaration map on the no-store `lint <file>` path).
  `Length(B)` where `B: TBytes` (or any array) is no longer flagged. Reimplemented
  as a built-in (`CheckTypeAware`); the broad `.scm` rule is removed. This also means
  `check-ast` now reports `length-zero-compare` (it previously skipped `.scm` rules).
- **string-equality-comparison** no longer fires on non-string operands on the
  no-store path: `.AsInteger` / `.AsLargeInt` / `.AsFloat` / `.AsBoolean` / `.AsBytes`
  and other non-string `TField` accessors, and enum-valued `.State`, are skipped
  (these are integer/enum comparisons, not case-sensitivity concerns). The precise
  store path was already type-exact; this guards the heuristic `.scm` path.
- Added TDD harness fixtures for both rules (string positive + array/accessor
  negatives) -- both rules were previously untested.

## v0.66.0-alpha -- 2026-06-29

The **M1 type/hierarchy resolver** and the **M2 data-flow / CFG engine** -- two
milestones bundled. M1 makes the existing heuristic rules exact when a symbol index
is present; M2 adds a per-routine control-flow + data-flow engine and seven new
flow-sensitive checks.

### Ergonomics / output (#12)
- `--format sarif`: SARIF 2.1.0 output for `lint`/`lint-all`/`check-ast` (GitHub code-scanning / CI ingestion).
- `--fail-on error|warning|info|none`: severity-gated process exit code.
- `drag-lint-lint.json` config (auto-discovered or `--config`): per-rule `severity` overrides, `disabled`/`enabled` lists, metric `thresholds`, and named `profiles`; `--enable`/`--disable`/`--profile` compose with it. `.scm` rules may ship off-by-default via sidecar `"enabled": false`.
- `--baseline`/`--write-baseline`: line-shift-stable baseline so legacy codebases report only NEW findings.
- All four flow through one shared `FinalizeAndOutput` tail; default (no-flag) behavior is unchanged. `check-ast` additionally gains `// drag-lint:ignore` suppression support.
- `lint-all --json` no longer writes the dated `lint-report-*.txt` file; JSON now goes to stdout only (the dated report file is still written in text mode) and is now pretty-printed (2-space indent), matching `lint --json`. Machine consumers should read stdout.
- Autofix / quick-fixes remain deferred (a milestone of their own).

### Added (M2 -- flow-sensitive analysis engine)
- **Per-routine CFG + monotone data-flow framework** -- new units
  `DRagLint.Analysis.Cfg` (control-flow graph builder), `DRagLint.Analysis.DataFlow`
  (generic `IDataFlowAnalysis<TValue>` + worklist solver), `DRagLint.Analysis.Flow.Lattices`
  (variable table + definite-assignment / liveness / escape analyses), and
  `DRagLint.Diagnostics.FlowChecks` (`TFlowChecker`). Verified by a console engine
  test suite (`tests/flowengine`).
- **7 new flow checks** (definite violation = `warning`, possible = `info`):
  - `used-before-assignment` -- an unmanaged local read before assignment.
  - `function-result-not-set` -- `Result` not assigned on every path.
  - `out-param-not-set` -- an `out` parameter not assigned on every path.
  - `overwrite-before-read` -- a dead store (assignment overwritten before any read).
  - `write-only-local` -- a local assigned but never read.
  - `loop-var-after-loop` -- a `for` control variable read after the loop (undefined).
  - `object-leak` -- a local object created but neither freed nor transferred on some
    path; store-free is conservative, and with an index it refines interprocedurally
    (a leak through a clearly non-owning unit proc surfaces).
- Managed types (`string`, interfaces, `Variant`, dynamic arrays) are skipped for
  definite-assignment (matching the compiler's W1036): a name heuristic without an
  index, **exact** via the M1 resolver when one is present.

### Added (M1 -- type / hierarchy resolver)
- Cross-unit heritage capture + ancestry resolution (`query ancestors`), broad type
  categorisation (`query typecat` -> `ResolveTypeCategory`, chasing `type X = Y`
  aliases), and method virtuality indexing. These make `float-equality-comparison`,
  `freeandnil-on-interface`, `win64-pointer-cast`, `string-equality-comparison`, and
  cross-unit `virtual-method-in-constructor` exact on the store-bearing paths
  (`lint-all`, `check-ast`); the bare `lint <file>` path keeps the heuristics.

### Notes
- Flow checks run on `lint <file>` (heuristic), and on `lint-all` / `check-ast --db`
  with index-backed precision. Existing per-file lint harness stays green.

## v0.65.1-alpha -- 2026-06-29

IDE plugin release: the **R2 background job queue + dock status bar**, plus **clickable
lint findings** in the Messages view -- and one CLI false-positive fix.

### Added (IDE plugin)
- **R2 background job queue** -- reindex / lint-all / forms-csv now run through one
  serialized worker thread, so they no longer collide on the project SQLite DB
  ("database is locked"). `forms-csv` no longer freezes the IDE (it was a synchronous
  UI-thread call). Duplicate enqueues coalesce by key; clean join-on-shutdown.
- **Dock status bar** -- a strip along the bottom of the drag-lint dock window shows the
  running job + live %, queue depth ("N queued"), the last result, and a **Cancel**
  button (clears pending jobs). New units `DragLint.Plugin.JobQueue` +
  `DragLint.Plugin.StatusBar`.
- **Clickable lint findings** -- Run Lint All posts each finding to the IDE **Messages**
  view as a tool message; double-click jumps to `file:line`. Capped at 2000/run so a
  huge project cannot flood the pane (the full list still opens as the report).

### Fixed
- **`float-equality-comparison` no longer fires on a quoted string/char literal operand**
  (e.g. `SS = '+'`, `SS = '-.'`). A quoted literal is never a float, so it now forces
  string context -- this guards against the flat (no-scope) type map mis-resolving a
  same-named variable to a float when another routine declares it `Double`. Regression
  fixture `float-equality-string-fp` (FP silent + a real `i = 0.0` still fires). Harness 79/79.
- Status bar no longer crashes dock creation ("control has no parent window"): layout
  moved out of the constructor into a `Resize` override, so no window handle is forced
  before the panel has a parent.

### Notes
The IDE plugin ships as the Win32 BPL in the repo (`third_party/dll-win32`). The release
zips are the CLI (one FP fix over v0.65.0).

---

## v0.65.0-alpha -- 2026-06-29

CLI-side false-positive fixes and internal tidies. The R2 IDE job queue + dock status
bar (Stream B) are being developed on a separate branch and will land in a later
prerelease after manual IDE testing.

### Fixed

**Project-membership false positives** (from the ORM3 field report,
`LINT-FALSE-POSITIVES-20260628.md` FP-8 / FP-9)
- **FP-8 `unit-not-in-dpr` mis-parsed the `.dpr`/`.dpk` uses clause.** Form-name hints
  (`uMain in 'uMain.pas' {frmMain}`) and compiler directives (`{$IFDEF}` / `{$ENDIF}`)
  were extracted as if they were unit names. The clause is now comment-scrubbed first
  (`{...}`, `(* *)`, `//`, string literals preserved) so only real `Ident` /
  `Ident in 'file.pas'` entries are treated as units. A stray `;` inside a hint can no
  longer truncate the clause.
- **FP-9 `unit-not-in-project` broke on dotted unit names.** `ChangeFileExt` stripped
  `.ViewModel` from `Foo.ViewModel` as if it were a file extension, so a unit registered
  as `Foo.ViewModel.pas` never matched the used `Foo.ViewModel`. Normalization now strips
  only known source extensions (`.pas`/`.dpk`/`.dpr`) and both sides of every comparison
  use the same `NormUnit`.
- **FP-9: `*_SERVER` units are no longer flagged** against a CLIENT/COMMON project --
  they belong to the sibling SERVER project (scope error).

> The bulk of the `unit-not-in-project` volume (third-party `dx*`/`cx*`/EurekaLog units,
> generated `COMMON\OBJECTS\` units) is an index-coverage / search-path-resolution problem,
> deferred to v0.66 as a dedicated project-membership accuracy feature.

**Internal (`CheckSyntaxErrors`)**
- `BuildConditionalRanges` now reuses the once-decoded upper-cased source instead of
  decoding the file again and upper-casing every line.
- The conditional-region spanning check is now per-range, so a file with several separate
  `{$IF}..{$IFEND}` blocks correctly suppresses an error node straddling a middle block
  (previously only the outer first..last hull was tested).

### Internal / tests
- Pure parsing/normalization helpers split into the dependency-free unit
  `DRagLint.Lint.ProjectChecks.Parse` (no SQLite/FireDAC/Core), unit-tested by a new
  `tests\projectchecks\` console harness (21/21).

### Notes
All 78/78 lint fixtures + 21/21 project-checks tests pass.

---

## v0.64.1-alpha -- 2026-06-29

Fix-forward release completing and correcting v0.64.0-alpha (which shipped with several
items unreviewed/incomplete).

### Added / Completed

**IDE plugin**
- **All plugin commands now use the Win64 `drag-lint.exe`** (via a shared `DLExe64`
  resolver preferring `..\dll-win64\`), not just LSP + lint-all. Heavy commands
  (Analyse/References/compile-check/ghost-recover/check-ast/find-usages/symbol-search/
  forms-csv/rename/format/index/etc.) no longer run the 32-bit exe, which OOMed on large
  indexes. Falls back gracefully when the Win64 exe is absent.
- **Run Lint All streams live progress** to the IDE Messages view (completes the
  v0.64.0 "IDE plugin TBD"): `RunCaptureStreaming` reads the child pipe line-by-line and
  posts throttled `lint-all: [i/N] NN% file` updates on the main thread (`TThread.Queue`).

### Fixed

**False positives / rules**
- **Fortification (real guards, replacing v0.64.0's documentation-only stub):**
  - `large-magic-number` now exempts 0/1/-1/2, powers of two (4,8,...,65536), and hex
    literals from firing.
  - `string-equality-comparison` now skips comparisons where an operand is a numeric,
    `nil`, or boolean literal (conservative heuristic pending the v0.65 type resolver).
  - Each backed by a RED->GREEN negative fixture that also asserts the rule still fires.
- **FP-1 `{$IF}/{$IFEND}` cleanup:** hoisted the directive scan (removed a per-error-node
  O(N) source re-decode), removed dead code, fixed an `{$IFEND}` open/close double-match,
  and narrowed the line-1 root-error suppression so a genuine line-1 error still fires.
  The `syntax-error-ifend` fixture now also asserts a genuine error fires (line 17).

### Changed
- `lint-all --quiet` is now documented in `--help`.

### Notes
All 78/78 test fixtures pass. (FP-2..FP-9 from the field false-positive report are
scheduled for v0.65, along with the grep-elimination indexer wishlist.)

---

## v0.64.0-alpha -- 2026-06-28

### Added

**Performance & Visibility**
- **Parse-once optimization** -- Per-file parse cache in `TAstParseCache` so all ~36
  `TAstChecker` methods reuse one `TTSTree` instead of each re-reading and re-parsing
  the file. Expected: materially faster `lint-all` on large projects.
- **Lint-all progress streaming** -- CLI streams per-file progress to stderr; IDE
  plugin reads incrementally and posts throttled progress updates (v0.64 IDE plugin TBD).

**False-positive fixes**
- **FP-1: `{$IF}/{$IFEND}` syntax-error suppression** -- `CheckSyntaxErrors` now
  detects unbalanced conditional-compilation directives and suppresses ERROR/MISSING
  nodes within those regions. This eliminates ~12 false positives in codebases using
  `{$IF}/{$IFEND}` blocks that the tree-sitter grammar cannot fully parse.
- **Fortification audit** -- Documented known false positives in `string-equality-comparison`
  and `nil-comparison` rules pending type-aware guards (v0.19+ milestone). Fixtures added
  to guide future type-resolution integration.

### Notes

All 76/76 test fixtures pass. Harness includes syntax-error-ifend fixture (FP-1 guard test).

---

## v0.63.0-alpha -- 2026-06-28

### Added

Eleven new built-in (`TAstChecker`) lint rules and an IDE menu command. Each rule
ships with a TDD fixture under `tests/lint/` verified by
`tests/lint/run_lint_tests.ps1` (75/75 green). Built-ins are compiled into the
exe (no `.scm`/`.json`); a Win64 rebuild is required to add one.

**Security**
- **`unsafe-shellexecute`** (error) -- `WinExec`/`ShellExecute`/`CreateProcess`
  called with a non-literal command/executable argument (command injection, CWE-78).
- **`path-traversal`** (warning) -- `AssignFile`/`FileOpen`/`CreateFile`/`TFile.Open`
  whose path argument is a string concatenation (CWE-22).

**Bugs / control flow**
- **`loop-executes-at-most-once`** (warning) -- a `for`/`while`/`repeat` whose first
  body statement is `Exit`/`Break`/`raise`.
- **`format-argument-count`** (error) -- `Format('...', [...])` specifier count does
  not match the argument count.
- **`format-specifier-type-mismatch`** (error) -- a literal `Format` argument whose
  type is incompatible with its specifier family.
- **`try-except-swallowed`** (warning) -- a `try..except` whose handler neither
  re-raises nor logs nor calls `Application.HandleException`.
- **`virtual-method-in-constructor`** (warning) -- a constructor that calls a
  `virtual`/`dynamic`/`override` method declared in its own class; the call
  dispatches to a descendant override before that descendant is initialised.

**Resource / lock safety**
- **`dataset-open-without-close`** (warning) -- a dataset opened (`X.Open` /
  `X.Active := True`) without a matching `Close` in a `finally` block.
- **`criticalsection-not-released`** (error) -- `X.Enter`/`X.Acquire` without a
  matching `Leave`/`Release` in a `finally` block.

**Metrics**
- **`too-many-exit-points`** (info) -- a routine with more than 5 `Exit` statements.
- **`cyclomatic-complexity`** (info) -- a routine whose decision-point count exceeds 15.

**IDE**
- **Drag-Lint > Run Lint All (Full Report)** menu command in the wizard BPL --
  spawns `drag-lint lint-all` on the active project in the background, opens the
  report, and posts a summary to the Messages view.

### Notes

- **`virtual-method-in-constructor`** shipped as a pure-AST, same-file check
  (no DB). The original DB-backed design was dropped: the index's `modifiers`
  column records only visibility (`public`/`protected`/...), not
  `virtual`/`dynamic`/`override`, so the attribute is read straight from each
  class's declaration in the file being linted. This covers the common
  same-class case; cross-unit ancestry (calling an inherited virtual declared in
  a base unit) still needs the planned type resolver.

## v0.62.0-alpha -- 2026-06-28

### Added

Nine new pure `.scm` lint rules (no exe rebuild required to add a query rule;
each ships with a TDD fixture under `tests/lint/` verified by
`tests/lint/run_lint_tests.ps1`):

- **`unsafe-string-api`** (warning) -- calls to `StrCopy`/`StrCat`/`StrPCopy`/
  `StrMove`/`StrPos`/`StrLen`, unbounded C-style PChar routines with no length
  guard. Prefer `System.AnsiStrings` equivalents or the string/`TStringHelper` APIs.
- **`deprecated-rtl-function`** (info) -- `OemToAnsi`/`AnsiToOem`/`StrPas`,
  obsolete RTL routines; prefer `TEncoding` / modern string APIs.
- **`sleep-in-vcl`** (warning) -- `Sleep()` on the main thread freezes the VCL
  UI; use `TTimer` for delays or `TThread.Sleep` in a background thread.
- **`constant-condition`** (warning) -- `if True`/`if False`/`while False`, an
  always-constant condition (dead code or logic error). `while True` (event
  loop) is intentionally left alone.
- **`ifthen-both-branches`** (warning) -- `SysUtils.IfThen` evaluates both
  arguments before calling; side effects in either branch always execute. Use a
  real `if`/`then`/`else` when branches have side effects.
- **`sizeof-pointer-assumption`** (warning) -- `SizeOf(Pointer) = 4`/`8` bakes
  in a platform assumption (breaks across Win32/Win64). Guard with
  `{$IFDEF WIN64}` or compare to `SizeOf` of a platform-aware type.
- **`pchar-arithmetic`** (warning) -- `+`/`-` on a PChar-named variable;
  pointer arithmetic is unsafe and platform-specific. Use `PChar[N]` or string APIs.
- **`boolean-result-returned-directly`** (info) -- redundant
  `if Cond then Result := True else Result := False`; write `Result := Cond`
  (or `Result := not Cond`) directly.
- **`concat-in-loop`** (info) -- `S := S + X` self-concatenation is O(n^2);
  accumulate with `TStringList` or use `string.Join`, especially inside loops.

## v0.61.0-alpha -- 2026-06-26

### Added

- **`global-form-variable` lint rule** -- warns on unit-level variables whose
  declared type is a form class (potential memory leak if the form is created
  more than once without cleanup). Fires only when a sibling `.dfm` confirms
  this is a form unit. Detected via built-in AST check; works in live edit mode.
- **`unit-not-in-project` lint rule** -- `lint-project` cross-checks every unit
  used by the indexed project against the platform library DB and the project's
  `.dpr`/`.dproj`. Reports units that are neither a known library unit nor
  formally registered as a project member.
- **`frmGridLayout` popup note** -- `forms-csv` no longer labels `frmGridLayout`
  as "DEAD FORM"; it now shows "popup via TGridMenuPopup (Save/Load Layout)" in
  the Notes column. A `KnownPopupForms` table in `FormsMap.pas` generalises the
  pattern for future popup-only forms.
- **`lint-all` batch command** -- `drag-lint lint-all [--db <idx>] [--project
  <.dproj>] [--disable id,...] [--output <file>]` runs every per-file AST rule
  over all `.pas` files in the project index, then all project-wide rules
  (god-class, unused-public-symbol, interface-reference-cycle, layering, unit
  membership), applies `drag-lint:ignore` suppressions, and writes a consolidated
  report. Files that trigger encoding errors are skipped with a stderr notice.
  Exit 1 if any findings, 0 if none.

## v0.60.0-alpha -- 2026-06-26

### Added

- **Two-DB model** -- CLI consumers (`query`, `lint`, `forms-csv`, `resolve-dbs`)
  now auto-select the correct platform library DB with no `--db` flags needed.
  Platform is detected from the first `.dproj` found in the manifest section that
  covers the current working directory (`<Platform Condition=...>` element); falls
  back to `--platform` flag, then manifest `defaultPlatform`.
- **`index` manifest auto-DB** -- `drag-lint index <path>` without `--db` now
  looks up the manifest section covering `<path>` and uses that section's DB
  (e.g. `index C:\Projects\MyApp\CLIENT` auto-selects
  `<project root>\drag-lint.sqlite` even when run from a different directory).
- **Plugin platform-aware library DB** -- the IDE plugin's `ResolveActiveIndexDbs`
  now reads `indexes.outDir` from the manifest beside the engine exe and calls
  `IOTAProject.CurrentPlatform` to pick `library-Win64.sqlite` for Win64 projects
  instead of always using `library-Win32.sqlite`.

## v0.59.4-alpha -- 2026-06-24

### Added

- **"Copy All Diagnostics" context menu** -- right-clicking in the Structure
  panel's diagnostic tree now includes a "Copy All Diagnostics" item (below a
  separator). Clicking it copies all diagnostics for the current file to the
  clipboard as plain text, one per line:
  `[sev] (line:col) message  [rule-code]`
  prefixed with the file path. Handy for pasting into bug reports or search.

## v0.59.3-alpha -- 2026-06-24

### Fixed (critical -- reindex FTS5 crash, third pass)

- **Root cause identified**: the Embarcadero SQLite 3.45.3 (64-bit) lacks
  `SQLITE_ENABLE_FTS5`. The v0.59.2 probe correctly detected this and set
  `FFts5Available=False`, but the `DROP TRIGGER` calls that follow need an
  **exclusive WAL lock** -- and the LSP server's concurrently-open connection
  blocks that lock, causing `DROP TRIGGER` to fail silently (swallowed by
  `TryExec`). The FTS5 sync triggers from a prior index run remained alive,
  so every `INSERT INTO string_literals` still fired them and crashed.

  Three-layer fix:

  1. **`PRAGMA busy_timeout = 5000`** (Connect): gives `DROP TRIGGER` up to
     5 seconds to acquire the exclusive lock once the LSP releases its reader,
     instead of failing instantly with `SQLITE_BUSY`.

  2. **`UpsertStringLiteral` / `DeleteStringLiteralsForFile` guard**: when
     `FFts5Available=False`, both methods are silent no-ops. Even if `DROP
     TRIGGER` still fails despite the timeout, the triggers can never fire
     because we never touch `string_literals`. This is the definitive backstop.

  3. **Plugin: stop LSP before indexing** (requires IDE restart to load new
     BPL): `InvokeReindexProject` now stops `GLspClient` on the UI thread
     before spawning the background indexer, eliminating the WAL lock race
     entirely. The LSP is restarted lazily on the next hover/query.

  Side effect: when FTS5 is unavailable the `string_literals` table is not
  updated during reindex (text search returns an informative error). This is
  correct -- without FTS5 the text-search index is unusable regardless.

## v0.59.2-alpha -- 2026-06-24

### Fixed (critical -- reindex FTS5 crash, second pass)

- **FTS5 probe via temp table** -- the v0.59.1 fix used `CREATE VIRTUAL TABLE
  IF NOT EXISTS string_fts USING fts5(...)` to detect fts5 availability, but
  `IF NOT EXISTS` short-circuits silently when `string_fts` already exists in
  the DB from a prior fts5-capable index run. This left `FFts5Available=True`
  while the module was absent, so the sync triggers still fired on every
  `INSERT INTO string_literals` and crashed with the same FATAL error.
  Fix: probe by creating `temp.fts5_probe USING fts5(x)` -- a throw-away temp
  virtual table that is always independent of what tables exist in the main DB.
  If the probe fails, any leftover sync triggers are dropped so INSERTs into
  `string_literals` cannot reach the fts5 module at all.

## v0.59.1-alpha -- 2026-06-24

### Fixed (critical -- reindex FATAL crash)

- **FTS5 graceful degradation** -- reindexing any project crashed with
  `ESQLiteNativeException: no such module: fts5` on the default Embarcadero
  SQLite DLL (which is built without `SQLITE_ENABLE_FTS5`). The v0.58
  text-constant index added FTS5 virtual tables; `Migrate()` ran them inside the
  main transaction, so the first `CREATE VIRTUAL TABLE ... USING fts5` aborted
  the entire migration. Fix: FTS5 DDL is now applied outside the core
  transaction and silently skipped if the fts5 module is absent. All other
  drag-lint features continue to work normally; only `query --text` will report
  "FTS5 not available" on affected SQLite builds.

## v0.59.0-alpha -- 2026-06-24

### Fixed (IDE plugin)

- **Find Usages tab name restored** -- the tab was briefly renamed "Blast Radius"
  in v0.58.0-alpha, which was semantically incorrect. Blast Radius (transitive
  impact analysis, callers of callers, N levels deep) is a separate future feature
  that needs engine work. The current tab shows direct usages and is named
  "Find Usages" again.

### Improved (index diagnostics)

- **Binary DFM detection** -- before parsing, the DFM indexer now detects binary
  (TPF0) DFMs (`$FF` magic byte) and emits a clear advisory message instead of
  a generic "parse contains syntax errors". Fix: save the form as Text DFM in the
  IDE (`File > Save As Text`).
- **Located parse errors** -- when tree-sitter reports syntax errors, both the DFM
  and Delphi 13 parsers now walk the ERROR/MISSING nodes and report each as
  `file(line,col): parse error [TYPE]` (up to 10 per file) instead of a single
  generic string. The reindex report in the IDE now shows exact source locations.
- **Win64 build output excluded** -- `"Win64"` added to the global `exclude` list
  in `drag-lint.json`. Build output dirs (`Win64\Debug\`, `Win64\Release\`, etc.)
  are pruned from all index walks, eliminating stale DCU/EXE content from results.

### Fixed (IDE plugin -- LSP freshness after reindex)

- **LSP restart after reindex** -- after "Reindex This Project" completes, the
  plugin now stops and frees `GLspClient` on the main thread so the next query
  (hover, Find Usages, Search) uses the freshly built index. Previously the LSP
  server kept the old index loaded in memory and queries returned stale data until
  the IDE was restarted.

## v0.58.0-alpha -- 2026-06-23

### Added (text-constant index / query --text)

- `query --text "<phrase>"`: full-text search over indexed string content --
  error messages, DFM captions, SQL exception text, resourcestrings. Searches
  string literals only, never identifiers. Default mode is exact phrase match.
  - `--any-order`: all terms must match in any order (FTS5 implicit AND across tokens).
  - `--substring`: trigram index match; finds the phrase as a substring of a
    literal (e.g. `query --text "password" --substring` catches
    `'Invalid password'` and `'Password mismatch'`).
  - `--source pas|dfm|sql`: restrict to one source kind.
  - `--limit N`: cap results (default 200).
  - `--json`: machine-readable output with `file_path`, `start_line`,
    `start_col`, `source`, `kind`, `owner_name`, `text`, `enclosing` fields.
- **Sources indexed:**
  - Delphi `.pas`: string literals, `const` string constants,
    `resourcestring` declarations, and `Format`-call format strings.
  - DFM `.dfm`: string properties (captions, hints, messages).
  - SQL: `CREATE EXCEPTION` messages -- indexed only from `MS*.sql` files by
    default (migration-script convention). Pass `--no-sql-ms` to index every
    `.sql` file.
- **Engine:** FTS5 with `unicode61` tokenizer (phrase + any-order) and a
  parallel `trigram` FTS5 table (substring). Storage schema v10 adds
  `string_literals` (base table), `string_fts` (phrase/any-order external-
  content FTS5 vtab), and `string_fts_tri` (trigram substring vtab), kept in
  sync via `AFTER INSERT/DELETE` triggers on `string_literals`.
- **Self-diagnostics:** `--selftest-fts5` checks FTS5 availability;
  `--selftest-schema` verifies schema v10 tables and triggers are present.

### Added (IDE plugin)

- IDE plugin: new unified **Search (no grep)** dock tab - one Kind dropdown (Symbol/Text/Usages) + query field + a clickable results grid that jumps to source; Advanced toggle exposes per-kind refinements (kind filter / text mode+source / usages width). Find Usages no longer shows a debug dump on no-results.
- **Blast Radius tab** (renamed from Find Usages) - shows direct usages of a symbol by category (declarations, reads, writes, calls, type-uses, events) and a unit-impact count roll-up; clicking any result jumps to source.
- **Navigation for form units** - clicking a result in any dock tab that refers to a form unit (e.g., `TfrmFoo` in `uMyForm.pas`) now opens the `.pas` code editor directly, not the form designer.
- **Symbol Search tab removal** - folded into the unified Search and Blast Radius tabs; no longer a separate dock tab.

## v0.57.0-alpha -- 2026-06-23

### Fixed (DFM)

- `lint` no longer mis-parses `.dfm` files with the Pascal grammar. The linter
  now selects the tree-sitter grammar by file extension: a `.dfm` is parsed with
  the dedicated DFM grammar (`tree_sitter_dfm`, already used by indexing), so a
  valid form is clean instead of emitting one spurious `parser-error` per Pascal
  set-literal (`[akLeft, akTop, akRight]`, `[]`) and per root `object .. end`.
  A genuinely malformed DFM still surfaces a real `parser-error` from the DFM
  grammar (ERROR/MISSING walk, mirroring `CheckSyntaxErrors`). Only single-file
  `lint <x.dfm>` was affected (folder lint already globbed only `*.pas/*.dpr/*.dpk`)
  -- which is exactly what the on-save hook runs. Reported: every `.dfm` produced
  4-45 false errors; e.g. the 11.5k-line `Blueprint4.dfm` ribbon form went 45 -> 0.

### Tests

- `tests/lint/dfm-valid.dfm` (must be clean) + `tests/lint/dfm-broken.dfm` (must
  flag a real error); `run_lint_tests.ps1` now also globs `*.dfm`. 53/53 pass.

## v0.56.0-alpha -- 2026-06-21

### Added (thread-safety)

- `ui-access-in-thread` (warning): VCL/FMX UI access from a background thread.
  Inside a method named `Execute` whose class (declared in the same file) has a
  base whose name contains `Thread`, it flags strong UI members -- assignment to
  `.Caption`, or calls to `.SetFocus`/`.Repaint`/`.BringToFront` -- that are NOT
  inside a nested anonymous method (a likely `Synchronize`/`Queue` body). Tuned
  for low false positives.

## v0.55.0-alpha -- 2026-06-21

### Added (batch)

- `hardcoded-connection-string` (warning): a string literal with connection-string
  keywords (`Password=`, `User ID=`, `Data Source=`, ...) -- a hardcoded secret (CWE-798).
- `gettickcount-wraparound` (warning): `GetTickCount` wraps after ~49.7 days; use
  `GetTickCount64` for elapsed-time math.
- `hardcoded-ip-address` (info): a string literal that is an IPv4 address.

## v0.54.0-alpha -- 2026-06-21

### Added (architecture)

- `layering-violation` (warning, `lint-project --db --layers <file.json>`):
  config-driven architecture enforcement. Assign units to layers by name globs,
  declare allowed dependencies, and flag forbidden cross-layer `uses` edges.
  Config: `{ "layers":[{"name":"UI","match":["*.UI.*"]},...], "allow":[{"from":"UI","to":["Business"]},...] }`.
  Default-deny among defined layers; units matching no layer are ignored (RTL/3rd-party).
  Pass the config with `--layers`, or place `drag-lint-layers.json` in the working dir.

## v0.53.0-alpha -- 2026-06-21

### Added (batch)

- `uppercase-compare` (warning): `UpperCase(X)`/`LowerCase(X)` compared to a string
  literal -- fragile (silently always-false if the literal's case differs) and slow;
  use `SameText`.
- `outputdebugstring` (info): `OutputDebugString` debug tracing left in code.
- `length-zero-compare` (info): `Length(X) = 0` / `> 0` -- for strings prefer `X = ''`.

### Changed

- `float-equality-comparison` now also flags `TDateTime` / `TDate` / `TTime` operands
  (they are `Double`-backed, so `=` / `<>` is unreliable).

## v0.52.0-alpha -- 2026-06-21

### Added (batch)

- `use-after-free` (warning): use of an object after a raw `X.Free` (dangling
  reference) within the same block, until `X` is reassigned. `FreeAndNil(X)` clears
  tracking. Catches the classic `X.Free; ...; X.Something` crash.
- `win64-pointer-cast` (warning): a 32-bit cast (`Integer`/`Cardinal`/`LongInt`/
  `LongWord`) of a pointer-typed value (`Pointer` / `P...`) -- truncates on Win64;
  use `NativeInt`/`NativeUInt`.
- `hardcoded-absolute-path` (info): a string literal that is an absolute drive path
  (`'C:\...'`) -- breaks on other machines; read from config or compute at runtime.

## v0.51.0-alpha -- 2026-06-21

### Added (project-wide)

- `interface-reference-cycle` (warning, `lint-project --db`): class A holds an
  interface implemented by class B, and B holds an interface implemented by A --
  a mutual strong interface reference that leaks under ARC. Parses every indexed
  source file, maps interface implementors and interface-typed fields, and reports
  each mutual pair. Fix by marking one side's field `[weak]` or `[unsafe]`.

## v0.50.0-alpha -- 2026-06-21

### Added (resource lifetime)

- `unprotected-object-free` (warning): a locally-created object freed without
  try-finally protection -- it leaks if code between creation and `Free` raises.
  Per routine, correlates `X := ...Create...` with a later `X.Free` / `FreeAndNil(X)`
  on the same variable that is NOT inside a `finally` (so destructor field-frees and
  correctly-protected frees are not flagged).

## v0.49.0-alpha -- 2026-06-21

### Added (FireDAC)

- `firedac-open-execsql-mismatch` (warning): `Open` on a data-modifying statement
  (INSERT/UPDATE/DELETE) or `ExecSQL` on a SELECT. Correlates a literal
  `X.SQL.Text := '...'` with a later `X.Open` / `X.ExecSQL` on the same variable,
  in program order -- only fires when the SQL is a recognizable literal.

## v0.48.0-alpha -- 2026-06-21

### Added (more lint rules)

- `not-comparison-precedence` (warning): `not A = B` parses as `(not A) = B`.
- `redundant-not-not` (info): `not not X` double negation.
- `public-field` (info): public data field on a class breaks encapsulation.
- `empty-on-handler` (warning): `on E: ... do ;` empty handler swallows the exception.
- Routine metrics (info, built-in, conservative defaults): `too-many-parameters` (>7),
  `too-many-locals` (>25), `method-too-long` (>120 lines), `deep-nesting` (>5).
- Type-aware (lightweight per-file type map): `float-equality-comparison` (warning):
  `=` / `<>` on `Single`/`Double`/`Extended`/`Real` operands; `freeandnil-on-interface`
  (warning): `FreeAndNil` on an interface-typed variable.
- `locale-sensitive-conversion` (warning): `StrToFloat`/`FloatToStr`/`StrToDate`/... without
  an explicit `TFormatSettings` (locale-dependent cross-machine bug).

### Added (CLI)

- **`--disable id1,id2,...`** on `lint` -- drop those rule ids from the output
  (per-rule control without editing files).

- **Per-line suppression** -- `// drag-lint:ignore` (silence all rules on that
  line) or `// drag-lint:ignore <rule-id> [<rule-id> ...]` (silence specific
  rules). Applies to both `.scm` and built-in rules.
- **`drag-lint lint-project --db <index.sqlite> [--rule <id>] [--json]`** --
  index-wide ("project") lint rules that need the whole symbol/refs graph:
  - `god-class` (info): a class with many methods *and* many fields.
  - `unused-public-symbol` (info): an exported (interface-section) free routine
    with no references/callers anywhere in the index -- possible dead public API.
    (Best for applications; libraries expose API for external callers.)

## v0.47.0-alpha -- 2026-06-21

### Added (lint rule expansion -- 25 new rules)

A research-backed first stage of a real Delphi linter (see
`docs/lint/REPORT-1-delphi-lint-landscape.md` and `REPORT-2-...-implementation-plan.md`).
**20 new external `.scm` rules** (data-driven, hot-loaded from `rules\`) and
**5 new built-in rules** (compiled in; need flow/scope analysis), all TDD-tested
via `tests\lint\run_lint_tests.ps1` (28/28).

- **Exceptions:** `empty-except`, `empty-finally`, `bare-except`,
  `raise-bare-exception`, `reraise-loses-stack`, `raise-in-finally` (built-in),
  `control-flow-in-finally` (built-in).
- **Control flow / dead code:** `empty-conditional`, `empty-loop-body`,
  `empty-case-branch`, `not-in-precedence`, `off-by-one-count`,
  `code-after-exit` (built-in).
- **Expression bugs:** `comparison-same-operands`, `division-by-zero-literal`,
  `nil-comparison`, `self-assignment`, `classname-string-compare`,
  `boolean-comparison-true` (now also `<>`).
- **Resources / clarity:** `redundant-assigned-free`, `with-multiple-items`,
  `inline-assembly`, `assert-call` (now single-arg only),
  `missing-inherited-ctor` / `missing-inherited-dtor` (built-ins).
- **Security:** `sql-injection-concat` (CWE-89), `hardcoded-credential`
  (CWE-798; `var` and `const`).
- Refined `compiler-magic-comments` to also flag `BUG`.

### Added (CLI)

- **`drag-lint lint <file> --rules-dir <path>`** -- point the linter at an
  explicit external-rules folder (CI / IDE / testing).
- `lint` now prints a one-line note to stderr when **0** external `.scm` rules
  are loaded, so a missing `rules\` folder is no longer silent (built-in checks
  still run).

### Packaging

- The release archive now bundles the `rules\` folder next to `drag-lint.exe`
  (required for the `.scm` rules to load). See `INSTALL.md`.

## v0.44.0-alpha -- 2026-06-14

### Added (forms-csv test-helper navigation map)
- **`forms-csv --project <dproj> --db <sqlite> [--out <f.csv>] [--root <TfrmMAIN>]`**
  -- emits a tester-oriented CSV, one row per navigable form (forms/dialogs only;
  data modules and frames excluded via class-ancestry). Columns: `#`, `Unit`,
  `FormName`, `PAS lines`, `Navigation`, `Called From`, `Notes`.
  - **Navigation**: the button/menu captions a tester clicks from the application's
    main form to reach each form, e.g. `frmMAIN -> 'Job List' -> 'Open Folder'`.
    Built by resolving form-construction sites (`TfrmX.Create` incl. named ctors,
    `Application.CreateForm`) to their enclosing routine, mapping that to the owning
    form, and reading the bound control's caption from the `.dfm`. Resolves direct
    handlers, handlers reached indirectly within a form, and `TAction` captions;
    falls back to `(via Routine)` when no captioned control binds the launch
    (keep-the-gap), and `(no path from MAIN)` when unreachable. BFS = shortest path;
    cycle-safe.
  - **Called From**: the distinct forms that directly open this one (with captions).
  - Root form auto-detected from the `.dpr` (last `Application.CreateForm` of a form
    at/before `Application.Run`); override with `--root`. Inventory is restricted to
    the project's own units (skips `*- Copy`/`.bak` backups).
  - Requires a **current** index -- re-index the project if rows show mostly
    `(no path from MAIN)` (stale construction-site line numbers break edge detection).
- **IDE plugin: "Generate Test Helper CSV..."** Tools-menu item -- saves all, runs
  `forms-csv` on the active project, opens the CSV.

## v0.43.0-alpha -- 2026-06-12

### Added (semantic diagnostics + uses cleanup)
- **`check-unit <unit.pas> [--project <dproj>] [--platform win32|win64]
  [--shadow <dir>] [--resolve-uses]`** -- compile ONE unit in full project
  context (deps from DCUs) for real semantic errors (`E2003` etc.) without a
  full build. `--shadow` overlays an unsaved-buffer copy so errors reflect edits
  before save, never touching the file. `--platform` matches the project's
  active config (picks dcc32/dcc64 + that platform's RTL lib; avoids `F2048`).
  `--resolve-uses` annotates undeclared identifiers with the unit to add.
- **`cycles --db <sqlite> [--edges] [--causes]`** -- circular unit dependencies
  (Tarjan SCC over the unit-uses graph). `--edges` lists each cycle's actual
  `A uses B [section]` edges, flags interface edges as move-to-implementation
  candidates and layering inversions (COMMON -> CLIENT/SERVER). `--causes`
  pinpoints the specific symbols in A's interface that reference B (the
  types/vars/methods to move/extract), with line numbers and an honest note
  where the index couldn't resolve a ref. `--plan` emits a followable markdown
  refactoring playbook per cycle (files, symbols with use + declaration line,
  an auto-classified fix -- extract-contract or invert-dependency -- numbered
  steps, and a verify command) that a junior dev or small model can execute.
- **`uses-audit <unit.pas>`** -- index proposal of interface->implementation
  moves + unused units (conservative; project units only).
- **`uses-fix <unit.pas> --project <dproj> [--apply] [--remove-unused]`** --
  compiler-VERIFIED uses-clause cleanup: move interface-only imports down,
  optionally comment out unused units (skips those with init/final sections).
  Each edit is shadow-compiled and kept only if it adds no new error vs the
  baseline; dry-run by default, `--apply` writes after a `.bak`. With no
  `<unit>` target it runs a project-wide dry-run sweep report.

### Known limitation (uses-fix)
- `uses-fix`'s per-unit verify is **best-effort, not a faithful full-build
  check**: a single-unit `dcc` compile can reuse a stale `.dcu` (masking a real
  error) or abort on an RTL dependency (`F1026`), so a move that breaks the full
  build can pass per-unit. A safety guard now rejects edits whose verify compile
  *fatally aborted*, but the `.dcu`-reuse case can still false-pass. **Always do
  a full project build after `--apply`**; treat `cycles`/`uses-audit` as
  advisory. Reliable bulk cleanup needs full-project-build verification.

### Fixed
- **Duplicate file rows on re-index.** Mixed-separator stored paths
  (`C:/root\sub\file.pas`) defeated the `files.path` UNIQUE upsert, so each
  re-index inserted a duplicate row and left stale `unit_uses`/refs. Paths are
  now canonicalised at the store boundary; an incremental re-index is a true
  no-op (`skipped N up-to-date`).

### Added
- **Dedicated dockable Graph window.** The graph is now its own
  `INTACustomDockableForm` ("drag-lint Graph", under View > Tool Windows) rather
  than a tab -- so it can sit open beside the Structure window, both visible at
  once. It hosts the standalone viewer **in-place**: the plugin launches
  `drag_lint_graph.exe --parent-hwnd <thisWindow>`, the viewer renders as a
  child filling the window, and the plugin terminates it on close. Jump-to-source
  still flows through the named-pipe contract. (Viewer side: new `--parent-hwnd`
  embed mode.)
- **Hover: IDE-style Parameters block.** Proc-like hovers now break the
  signature into a `**Parameters:**` list (one `name : type` per line, with
  `const`/`var`/`out` preserved) plus a `**Returns:**` line -- mirroring the
  IDE's parameter insight -- even when the symbol has no doc-comment. Works in
  the LSP popup and `drag-lint hover` (which no longer errors on no-doc
  symbols). Generic types stay intact (top-level split respects `<> () []`).
- **Structure window: right-click navigation menu.** Single/double-click still
  goes to the declaration; the new context menu adds **Go to Implementation
  (body)** -- scans the file for the `TClass.Method` body line -- and **Find
  Usages** (opens the usages view for the symbol). Right-click selects the node
  under the cursor first.

## v0.42.0-alpha -- 2026-06-12

### Added
- **`index --scan-libraries-win`** and **`index --scan-libraries-all`**: build a
  single library index from the IDE's registry Library + Browsing paths.
  `-win` covers Win32 + Win64 (the IDE's native targets, and what `--scan-libraries`
  still aliases to); `-all` enumerates **every** platform subkey under
  `...\BDS\37.0\Library` (Android/iOS/Linux64/OSX/Win64x/...), adding the
  platform-specific `source\rtl\posix`, `source\rtl\ios` and `posix\osx` trees so
  `Posix.*` / `iOSapi.*` / `Macapi.*` / `Androidapi.*` symbols resolve. Both
  deduplicate across HKCU+HKLM and 32/64-bit registry views; `$(Platform)` now
  expands per-platform instead of a hardcoded `Win64`.

### Fixed (compiler hygiene)
- Cleared inline-expansion hints (H2443) by adding `FireDAC.Stan.Param` and
  `System.Generics.Collections` to the units that needed them; removed dead
  locals and the superseded `ParseJsonOutput` method (H2164/H2219/W1050).

## v0.41.0-alpha -- 2026-06-05

### Added
- **AI-usage guide** (`docs/AI-USAGE.md`): copy-paste instructions so an AI
  agent drives drag-lint over CLI or MCP, with the token-saving context-bundle
  workflow.
- **Unit initialization/finalization** are now indexed (kinds `initialization`/
  `finalization`), so structure/section views can show them.
- **Symbol `section`** (interface vs implementation) + member **types**
  captured into signatures; `query` shows `section` + `usable_from_other_units`;
  `resolve-uses` is section-aware (won't suggest implementation-only symbols).

### Changed (token economy)
- **Lean context bundle:** `drag-lint context` now slices only the target
  symbol's body (not the whole parent class). `bench-context` on a real project:
  **~556 vs ~33,762 tokens (~60x)**.
- **`--full-surface` switch** (CLI) / `full_surface` (MCP `get_context_bundle`):
  by default the auto-generated published DFM component fields are stripped from
  a form's class surface; pass the switch to keep them when working on the form.

### Fixed
- Plugin open-in-IDE: only `GotoLine` after `OpenFile` succeeds (was scrolling
  the wrong file).
- Indexer skips `__history` / `.git` / backup dirs in folder scans.

## v0.40.5-alpha -- 2026-05-31

### Added (major)

**SQL-aware drag-lint.** Three new capabilities indexed alongside Delphi
and DFM:

- **Tier 1: Firebird DDL extractor** (`src/parser/DRagLint.Parser.Sql.pas`).
  New `IParser` implementation; the indexer dispatches `.sql` extensions
  to it automatically. New `TSymbolKind` values: `skSqlTable`,
  `skSqlColumn`, `skSqlIndex`, `skSqlTrigger`, `skSqlGenerator`,
  `skSqlProcedure`, `skSqlView`, `skSqlException`, `skSqlDomain`,
  `skSqlConstraint`. SQL columns are stored as children of their table
  (same shape as Delphi fields-of-class). Trigger references emit
  `sql_table_ref` rows. Real-world numbers from Micronite
  `C:\Projects\MyApp\SQL\` (39 files, 14s):

  ```
  489 sql_table   8012 sql_column   619 sql_trigger
  282 sql_generator   193 sql_domain    90 sql_index
    4 sql_view       395 sql_procedure   8 sql_exception
  ```

- **Tier 2: live Firebird snapshot** (`drag-lint fb-snapshot
  --connection "..." --db <sql.sqlite>`). Connects via FireDAC
  `DriverID=FB`, pulls `RDB$RELATIONS`, `RDB$RELATION_FIELDS`,
  `FIB$FIELDS_INFO`, `FIB$DATASETS_INFO`, `FIB$ENUMVALUES` into
  `fb_relations` / `fb_columns` / `fb_field_info` / `fb_datasets` /
  `fb_enum_values`. Each row stamps `snapshot_at` for drift detection.
  Post-pass cross-links `fb_relations.sql_table_symbol_id` and
  `fb_columns.sql_column_symbol_id` to the Tier 1 DDL symbols by name.
  Each `FIB$*` block is wrapped in try/except, so a permission denial
  or schema mismatch on one optional table doesn't abort the snapshot.
  Verified against a production Firebird database: 134 relations / 2273 columns /
  2049 field_info / 129 datasets in 0.5s, 99% cross-link rate for
  relations and 93% for columns.

  Required runtime DLLs (Win32, beside `drag-lint.exe`): `fbclient.dll`
  + `icudt63.dll` + `icuin63.dll` + `icuuc63.dll` + `msvcp140.dll` +
  `vcruntime140.dll` + `zlib1.dll`. Source: `%FIREBIRD%\WOW64\`.

- **Tier 3: Delphi ? SQL ORM linker** (`drag-lint link-orm --db
  <proj.sqlite> --db <sql.sqlite>`). Cross-references Delphi
  classes/interfaces/fields against SQL tables/columns by Delphi/Micronite
  naming convention (T/I/F-prefix strip). New `orm_links` table records
  `(delphi_symbol_id + delphi_db_index, sql_symbol_id + sql_db_index,
  confidence, link_kind, evidence)`. Cross-DB indices track origin DBs.
  Verified against MICRONITE_V4DataModel.Classes.pas + MS*.SQL:
  158 `class_to_table` + 1367 `field_to_column` bindings at
  confidence 1.0.

### Added (storage)

Schema bumped **v5 ? v6** (additive; existing DBs migrate cleanly):

- `fb_relations`, `fb_columns`, `fb_field_info`, `fb_datasets`,
  `fb_enum_values` ? Tier 2 snapshot tables
- `orm_links` ? Tier 3 cross-DB bindings

`TSQLiteSymbolStore.GetConnection: TFDConnection` exposed as a leaf
accessor for utilities (uses-report, fb-snapshot, link-orm) that need
raw table scans. Intentionally **not** on `ISymbolStore` ? calling
code knows it's reaching into the SQLite impl.

### Added (autotest)

Three new SQL-aware checks: `sql_table SAMPLE indexed`,
`sql_generator indexed`, `link-orm command exits 0`. Fixture:
`tests/autotest/fixtures/sample_schema.sql` exercises every Tier 1
DDL kind. Total now **17 PASS** in ~1.5s.

### Notes for the graphing tool

- **Cross-DB symbols**: see `Delphi-RAG-Lint-Graph/docs/cross-db-symbols.md`.
- **SQL symbol contract**: see `Delphi-RAG-Lint-Graph/docs/sql-symbols.md`.

---

## v0.40.2-alpha -- 2026-05-31

### Fixed (critical ? IDE freeze)

User pressed `Tools > drag-lint > Test Connection...` on v0.40.1, the
LSP handshake succeeded (confirmed in the debug log), then the IDE
froze for over 2 minutes and had to be killed.

Root cause: `TDragLintLspClient.Stop` did `CloseHandle(FStdOutRead)`
and then `FReaderThread.WaitFor`. On Windows, closing a pipe handle
does NOT reliably unblock a `ReadFile` running on another thread when
the child process still holds the write end open. The reader thread
sat in `ReadFile` forever, `WaitFor` never returned, and the IDE
froze.

Fix in `Stop`:

1. **`TerminateProcess(FProcessHandle, 0)` first** ? kills the child
   immediately. Its write end of stdout closes, causing our reader's
   `ReadFile` to return `ERROR_BROKEN_PIPE`. Reader exits naturally.
2. Close the pipe handles next.
3. `WaitForSingleObject(ReaderHandle, 2000ms)` with a hard upper
   bound ? `TThread.WaitFor` has no timeout overload, so the raw
   Windows API is the correct primitive here. If the reader still
   hasn't exited in 2s, log it and leak the thread instance (the OS
   will reclaim once the child is fully gone) rather than freezing
   the IDE.
4. Reap the child handle.

Additional belt: **`InvokeTestConnection` now runs Start + Initialize
+ Stop on a `TThread.CreateAnonymousThread`** and posts the report
back via `TThread.Queue`. Even if a future regression makes Stop
slow, the IDE thread is no longer involved.

### Note

The plugin log path now actually matches what the dialogs claim
(v0.40.1 fix). If you saw `C:\TEMP\drag-lint-plugin.log` doesn't
exist after Test Connection on v0.39, that was the bug ? the real
log was at `%LOCALAPPDATA%\Temp\drag-lint-plugin.log`.

---

## v0.40.1-alpha -- 2026-05-31

### Added (diagnostics)

- **Plugin version + BPL build timestamp** on every user-visible
  dialog. The new `PluginBuildTag` function reads
  `GetModuleName(HInstance)` + `FileAge` at runtime and reports
  `drag-lint plugin v0.40.1-alpha (BPL built YYYY-MM-DD HH:MM:SS)`.
  Appears at the top of:
  - Tools > drag-lint root entry (`Execute`)
  - `Test Connection...` report
  - `LSP server failed to start` dialog (with BPL dir + resolved exe)
  - `LSP initialize handshake failed` dialog
  - `Open Plugin Log` when no log exists yet
  Lets you verify at a glance that the IDE is loading the BPL you
  just installed, without having to inspect the file modtime by hand.

### Fixed (logging)

- **Plugin log path mismatch** ? `DebugLog` wrote to
  `TPath.GetTempPath` while the diagnostic dialogs printed
  `GetEnvironmentVariable('TEMP')`. Under Windows TMP/TEMP precedence
  the two can diverge, so users opened the displayed path and found
  no file. Both now resolve via a single `GetPluginLogPath` function
  with a fallback to "alongside the BPL" if the temp dir isn't
  writable.

### Changed (build output)

- `dclDragLintWizard.dproj` now writes `BplOutput` / `DcpOutput` to
  `..\..\third_party\dll-win32\` instead of `..\..\build\v021\`. The
  staged `drag-lint.exe` + tree-sitter DLLs already live there, and
  it's on the standard PATH the project README recommends, so
  installing the package from RAD Studio puts the BPL right next to
  the exe the plugin resolves. The "next to BPL" lookup succeeds the
  moment install finishes.

---

## v0.40.0-alpha -- 2026-05-31

### Fixed (critical -- IDE plugin AVs)

Two access violations made the v0.16-v0.39 plugin essentially unusable on
real projects:

- **AV during editor paint** -- `TOTAEditView.BeginPaint -> System.TObject.GetInterface`
  recursing into `ElisionParser.ApplyElisions`. Root cause:
  `TDragLintEditServicesNotifier.EditorViewActivated` called
  `EditView.AddNotifier(TDragLintEditViewNotifier.Create)` on every focus
  change without tracking the returned index, so each editor view
  accumulated a growing list of duplicate notifier interface refs.
  Re-installing the BPL (or any path that freed an older instance) left
  the IDE iterating a dangling vtable.
- **AV on IDE exit** -- `TCodeIDocModule.AllowSave -> TInterfaceList.Get ->
  System.@IntfCopy`, forcing users to kill RAD Studio instead of closing
  it cleanly. Root cause:
  `TDragLintSaveNotifier` was added to every opened module's notifier
  list (`AModule.AddNotifier(Self)`) without explicit removal before the
  BPL unloaded.

Fix:
- Both notifier classes now track every `AddNotifier` registration in a
  thread-safe `TList<TRegistration>` with a `TMonitor` lock.
- `RegisterSaveNotifierForModule` and `EditorViewActivated` now dedupe
  -- repeated calls for the same module/view are a no-op.
- `UnregisterAllSaveNotifiers` and `UnregisterAllViewNotifiers`
  iterate the tracker, call `RemoveNotifier(Index)` on each, swallow any
  exception from a partially-destroyed module, and clear the list.
- Three teardown paths trigger these:
  1. `ofnFileClosing` in `TDragLintProjectNotifier.FileNotification`
     drops a save-notifier the moment its module closes.
  2. `TDragLintWizard.Destroyed` calls all three unregisters
     (`UnregisterAllSaveNotifiers`, `UnregisterDragLintEditViewNotifier`,
     `UnregisterProjectNotifier`) before the BPL code segment is dropped.
  3. The unit `finalization` blocks call them again as a safety net.

### Fixed (UI freeze)

- **`Tools > drag-lint > Show Inline Info`** previously called
  `Sleep(4000)` on the IDE UI thread to keep its hint window visible,
  freezing the editor. v0.40 keeps a singleton `THintWindow` + `TTimer`
  with `Interval := 4000` so the auto-close runs without blocking.
  Re-invoking before the timer fires tears down the prior hint and
  restarts the timer.

### Note on the LSP handshake failure

Still pending root-cause -- use v0.39's `Test Connection...` menu to
collect the report. v0.40's fixes are orthogonal (notifier lifecycle vs.
subprocess + pipe setup).

---

## v0.39.0-alpha -- 2026-05-29

### Added (plugin diagnostics)

- **`Tools > drag-lint > Test Connection...`** ? runs through the exact
  LSP startup sequence the plugin uses internally and shows a
  human-readable report:
  - BPL path + directory
  - Resolved `drag-lint.exe` candidate (next-to-BPL or PATH fallback)
  - `Start` result (subprocess spawn)
  - `Initialize` result (handshake)
  - Path to the detailed log file
  All without the user having to install/uninstall the package or
  trigger a real hover.

- **`Tools > drag-lint > Open Plugin Log`** ? opens
  `%TEMP%\drag-lint-plugin.log` in the user's default text editor.
  When the log doesn't exist yet (first run before any plugin LSP
  invocation), shows an informational dialog.

### Notes

- The Test Connection report is the fastest path to diagnose the
  "LSP initialize handshake failed" error from v0.21-v0.37. Run it,
  share the report.
- The plugin log is timestamped; previous runs append, so check
  the tail of the file for the most recent attempt.

---

## v0.38.0-alpha -- 2026-05-29

### Added (diagnostics)

- **`%TEMP%\drag-lint-plugin.log`** ? the IDE plugin's LSP client now
  writes a detailed timestamped log of every subprocess event, send,
  receive, and error to a file in the user's temp dir. Created
  automatically on first plugin invocation; appended thereafter.

  When the plugin shows "LSP server failed to start" or "LSP initialize
  handshake failed", the dialog now includes the log file path.

### Fixed

- **`CreateProcessW` cmd-line did not quote the exe path** ? if the BPL
  was installed at a path containing spaces (e.g.
  `C:\Program Files\drag-lint\dclDragLintWizard.bpl`), the cmd line
  `<unquoted exe> lsp` was tokenized by Windows and the process spawn
  succeeded but the args got mangled. Now quotes the exe path
  explicitly.

- **`CREATE_NO_WINDOW` flag added** to `CreateProcessW` so the
  spawned drag-lint subprocess does not pop a console window.

- **`Initialize` request timeout bumped from 5s to 10s** ? the 5s
  timeout was occasionally too short on slow disks / first-run cold
  starts.

### Notes

- The BPL is loaded into RAD Studio's process at IDE startup. To pick
  up the v0.38 BPL changes you must either:
  1. Close RAD Studio entirely, replace
     `dclDragLintWizard.bpl`, and restart, OR
  2. Component ? Install Packages ? uncheck drag-lint ? OK,
     replace the BPL file, then re-check it.
- The `drag-lint.exe` standalone is unchanged behavior from v0.37 ?
  only the BPL plugin gained logging.

---

## v0.37.0-alpha -- 2026-05-29

### Fixed (critical)

- **`drag-lint index` failing on Win32** with `[FireDAC][Phys][SQLite] ERROR: near "ON": syntax error`. The `FQUpsertFile` prepared query used SQLite's UPSERT syntax (`INSERT ... ON CONFLICT(path) DO UPDATE SET ...`) which requires SQLite 3.24+. RAD Studio 13's bundled Win32 FireDAC SQLite library is older than that and rejects the keyword. Win64 was unaffected. Rewrote the query to use `INSERT OR REPLACE INTO files(...)` which is supported in every SQLite version. Behavior unchanged for the indexer (files.id may differ on re-index, but symbols/refs cascade and incremental skip path was already bypassing this query for already-indexed files).

### Notes

- v0.36's dual-arch fix made the Win32 IDE plugin path actually usable; this v0.37 fix makes auto-indexing work in that path. Both fixes are required for a functioning IDE plugin install.
- Win64 standalone CLI users were unaffected by this bug (the Win64 FireDAC SQLite is current enough).

---

## v0.36.0-alpha -- 2026-05-29

### Fixed (critical)

- **Binary architecture mismatch.** Releases through v0.35 shipped
  `drag-lint.exe` (Win32) bundled with `tree-sitter*.dll` (Win64). The
  exe would silently fail to load the DLLs with
  `STATUS_INVALID_IMAGE_FORMAT` (0xC000007B). Any prior install was
  non-functional regardless of CLI vs IDE-plugin use.

### Added (distribution)

- **Dual-architecture release artifacts.** Every binary now ships in
  two matched variants:
  - `drag-lint-v0.36.0-alpha-win32.zip` ? `drag-lint.exe` + 3 DLLs as
    PE32 (Intel i386). **Required for the IDE plugin** since RAD Studio
    13 itself is a 32-bit process; the `dclDragLintWizard.bpl` is also
    Win32 and goes in this bundle.
  - `drag-lint-v0.36.0-alpha-win64.zip` ? same contents as PE32+
    (x86-64). For standalone CLI / LSP / MCP usage where the process
    runs outside any IDE.

- **New build scripts** at `build/`:
  - `build_draglint_win32.bat` / `build_draglint_win64.bat` ?
    msbuild-driven Delphi 13 builds for either platform; output staged
    to `third_party/dll-win32/` or `dll-win64/`.
  - `_buildruntime32.bat` / `_buildruntime64.bat` ? `cl.exe` build of
    `tree-sitter.dll` runtime library with explicit `/MACHINE:X86` or
    `/MACHINE:X64`.
  - `_buildgrammar32_manual.bat` / `_buildgrammar64_manual.bat` ?
    direct `cl.exe` build of `tree-sitter-delphi13.dll` from
    `parser.c + scanner.c`. Replaces the `tree-sitter build` invocation
    because the bundled tree-sitter CLI defaults to x64 and ignores
    `vcvars32.bat` for cross-arch.
  - `_builddfm32_manual.bat` / `_builddfm64_manual.bat` ? same for
    `tree-sitter-dfm.dll`.

### Notes

- The IDE plugin BPL was already Win32 (correct for the IDE). The bug
  was only on the matching tree-sitter DLLs.
- Standalone CLI users who put the Win64 DLLs on PATH and ran the
  Win64 `drag-lint.exe` directly from `src/cli/Win64/Debug/` would
  have a working install; only the `third_party/dll/` bundled folder
  was broken.
- For the IDE plugin, copy the Win32 bundle next to the BPL or onto
  PATH. The Win64 bundle is irrelevant in that context ? the IDE is
  Win32.

---

## v0.35.0-alpha -- 2026-05-29

Final polish version closing the v0.16-v0.35 marathon (20 versions total).

### Added

- **Hover tooltip** (`DragLint.Plugin.HoverTracker`): a `TTimer` polls every
  200ms; when the mouse cursor is stable for >= 600ms, the caret row of the
  active editor view is looked up in the diagnostic cache. If a diagnostic is
  found, `Application.HintWindow.ActivateHint` shows the message near the
  cursor. Caret-based (not pixel-precise); limitation documented.

- **New setting `EnableHoverTooltip`** (default True): persisted in the
  registry; exposed in both Tools > drag-lint > Settings and
  Tools > Options > drag-lint (Hover Tooltip group).

- **3 new lint rules** (total built-in count now 13+):
  - `boolean-comparison-true` (info) -- `X = True` or `X = False`: redundant
    boolean comparison; use the expression directly.
  - `redundant-as-tobject` (info) -- `(X as TObject)`: every Delphi object is
    already a TObject; cast is a no-op.
  - `inherited-bare` (info) -- bare `inherited;` call: verify it invokes the
    intended ancestor method.
  Rules in both `rules/` and `third_party/dll/rules/`.

- **README rewritten** as a comprehensive getting-started guide covering CLI,
  LSP server (Zed / VS Code), MCP server (Claude / Cursor), and RAD Studio
  plugin install paths; full command/tool/rule reference.

- **T61** -- HoverTracker compile smoke (`dcc64 -B T61_hovertracker.dpr`).
- **T62** -- Verify 3 new lint rules fire on `RuleTest.pas` (extended with
  boolean compare, `as TObject`, and bare `inherited` examples).

### Changed

- VERSION bumped to `0.35.0-alpha` in `DRagLint.CLI` and `DRagLint.LSP.Server`.

### Notes

Skipped rules that require data-flow analysis (single-line-if-then,
string-concat-loop, pos-with-substring, freeandnil-missing,
repeat-without-until): tree-sitter query syntax alone is insufficient for
these; deferred to a future session with a flow analysis pass.

---

## v0.34.0-alpha -- 2026-05-29

### Added

- **Workspace mode** (`drag-lint workspace index|status|add`): a
  `.drag-lint-workspace.json` file at a repo root lists multiple projects
  (`path` + optional `scan_dir: true`) and a `shared_db` path. All projects
  index into one shared SQLite, so symbols from PACKAGE, SERVER, CLIENT, and
  COMMON are all queryable together.

  - `workspace index [--config PATH]` -- indexes every listed project into
    the shared DB. Discovers config by walking up from the current directory.
  - `workspace status [--config PATH]` -- lists projects with per-project
    file counts from the shared DB.
  - `workspace add <projfile> [--config PATH]` -- appends a new project entry
    and saves.

- **Plugin workspace detection**: `TDragLintProjectNotifier.SpawnIndexer`
  now walks up from the active `.dproj` directory looking for
  `.drag-lint-workspace.json`. When found and `EnableWorkspaceMode` is True
  (default), it spawns `workspace index --config` instead of a single-project
  index, and uses the shared DB path for the session.

- **New setting `EnableWorkspaceMode`** (default True): available in both
  Tools > drag-lint > Settings and Tools > Options > drag-lint.

- **New module** `DRagLint.Workspace.Config` (`src/workspace/`):
  `TWorkspaceConfig` record, `TWorkspaceConfigIO.LoadFromFile`,
  `SaveToFile`, `FindWorkspaceRoot`.

- **T59** -- workspace config load/save round-trip.
- **T60** -- `drag-lint workspace index` on a 1-project fixture creates
  the shared DB.

---

## v0.33.0-alpha -- 2026-05-29

### Added

- **Find Usages form** (`Ctrl+Alt+F` or `Tools > drag-lint > Find Usages...`):
  InputBox prompts for a symbol name; shells `drag-lint query find-callers
  --name <name> --context 3 --db <db> --format json`; results are grouped by
  file in a `fsStayOnTop` TTreeView form. Double-click on a caller node opens
  the file and navigates the IDE editor to that line.
  New unit: `DragLint.Plugin.UsagesForm`.

- **Symbol Search form** (`Ctrl+Alt+T` or `Tools > drag-lint > Symbol Search...`):
  Modal TForm with a debounced TEdit (300ms); calls `drag-lint query --name
  <text>` as the user types; top-30 results shown in a TListView (qualified
  name | kind | location). Enter on the selected row or double-click navigates
  the IDE editor to that location. ESC closes with no action.
  New unit: `DragLint.Plugin.SymbolSearchForm`.

- **T57** -- UsagesForm compile + public-API smoke test.
- **T58** -- SymbolSearchForm compile + public-API smoke test.

---

## v0.32.0-alpha -- 2026-05-29

### Added

- **Inline code lens** -- `TDragLintCodeLensCache` populates per-file
  symbol caller counts on `EditorViewActivated`. `PaintLine` renders
  dim grey `[N callers]` text next to method declarations. New setting
  `EnableCodeLens` (default True) gates the feature; available in both
  Tools > drag-lint > Settings and Tools > Options > drag-lint.

- **4 new tree-sitter-query lint rules** (shippable subset of planned 6):
  - `compiler-magic-comments` (info) -- flags comments containing
    TODO/FIXME/HACK/XXX.
  - `nested-with` (warning) -- flags nested `with` statements where
    scope ambiguity becomes exponential.
  - `assert-call` (info) -- flags every `Assert()` call; reminder to
    include the descriptive second argument.
  - `case-magic-numbers` (info) -- flags integer literals as case
    branch labels; consider naming the constant.

  Rules not shipped (grammar limitations): `try-without-finally` (no
  `kTry` node target), `result-assignment-after-exit` (requires flow
  analysis). With v0.28 (5 rules), v0.31 (`parser-error`), and v0.32
  (4 rules), drag-lint ships **10 built-in lint rules** plus 3
  programmatic AST checks.

- **New unit** `DragLint.Plugin.CodeLensCache` -- singleton
  `TDragLintCodeLensCache` (get/set/invalidate/populate); registered in
  both `.dpk` and `.dproj`.

- **T55** -- CodeLensCache smoke test (get, invalidate, clear, singleton
  identity).

- **T56** -- v0.32 lint rule pack smoke test (all 4 rules fire on
  `RuleTest.pas`).

---

## v0.31.0-alpha -- 2026-05-29

### Added

- **Compiler-less AST diagnostics** -- `drag-lint check-ast <file>`
  runs without `dcc.exe`. Two programmatic checks via new
  `DRagLint.Diagnostics.AstChecks.TAstChecker`:
  - `unbalanced-begin-end` -- depth-aware lexer counting begin/end
    keywords outside strings/comments; flags mismatches at file end.
  - `undeclared-identifier` -- regex-extracts identifiers (uppercase
    first letter, length > 2) and queries the symbol index; identifiers
    not found AND not in the built-in allowlist are flagged.
    Requires `--db` to be useful. Allowlist shipped in
    `rules/builtin-symbols.txt`.
  Findings flow through the same `publishDiagnostics` path; compatible
  with Zed, VS Code, or any LSP client.

- **`parser-error` rule** (`rules/parser-error.scm` +
  `rules/parser-error.json`) -- catches `ERROR` nodes emitted by the
  tree-sitter grammar for malformed syntax. Works via the existing
  `.scm` rule loader (`TLinter`).

- **MCP `run_ast_checks` tool** (14th in catalog) -- mirrors
  `run_compile_check` shape: `{"target":"path.pas","db":"..."}`.

- **Settings: `ScanLibraries` toggle** -- new checkbox in
  Tools > Options > drag-lint and Tools > drag-lint > Settings.
  When True, the plugin auto-index appends `--scan-libraries` to
  the spawned `drag-lint index` command, pulling in RTL + DevExpress
  + Spring4D + browsing-path libraries. Off by default (heavy;
  ~480k symbols on a typical install).

- **Tools > drag-lint > Run AST Checks** menu entry -- spawns
  `drag-lint check-ast <active-file>` and broadcasts `textDocument/
  didSave` for LSP refresh. Produces findings without a compiler.

---

## v0.30.0-alpha -- 2026-05-29

### Added (IDE integration)

- **Custom Structure form** (`DragLint.Plugin.StructureForm`) -- Tools >
  drag-lint > Show Structure opens a non-modal, stay-on-top TForm with
  a TTreeView populated with two roots:
  - "Diagnostics (N)" -- pulled from the v0.29 diagnostic cache;
    severity prefix + message; double-click jumps editor to line.
  - "Code Elements (M)" -- pulled from a new `TDragLintStructureCache`
    that shells out to `drag-lint surface` per file. Cached per file
    path.
  Refresh button re-pulls both. Form is a separate window rather than
  injecting into the IDE's native Structure pane (sibling-tab
  registration requires custom-window hosting that is too fragile
  across BDS versions; v0.31+ may revisit).

- **Native Tools > Options page** (`DragLint.Plugin.Options` +
  `DragLint.Plugin.OptionsFrame`) -- implements `INTAAddInOptions` so
  drag-lint appears under Tools > Options as a proper IDE-native panel.
  Frame hosts all v0.22-v0.29 settings (drag-lint.exe path, project DB
  template, AutoIndex, AutoReindexOnSave, EnableHover/Completion/
  SignatureHelp/Diagnostics, EnableInlineMarkers + 4 per-severity
  toggles). Save happens on OK click; Cancel discards changes.
  The Tools > drag-lint > Settings... menu shortcut remains and now
  shows the same form in a modal wrapper for users who prefer the menu
  flow.

### Notes

- Structure form is a standalone TForm rather than docked into the
  IDE's Structure pane. Provides the same data with less integration
  risk.
- Options frame and modal SettingsForm now share the same field set;
  v0.31 may unify them into a single TFrame consumed by both contexts.

---

## v0.29.0-alpha -- 2026-05-29

### Added

- **In-editor visual diagnostics** -- LSP `publishDiagnostics` notifications now
  paint directly into the RAD Studio editor via `IOTAEditViewNotifier`:
  - **Gutter dot** (6x6 filled circle) on every diagnostic line, colored by
    max severity on that line.
  - **Wavy underline** (2-pixel sawtooth) over the diagnostic column range,
    one per diagnostic item.
  - **Ctrl+Alt+I** -- displays a `THintWindow` popup with all diagnostic
    messages for the current cursor line.
- **Registry-aware colors** (`DragLint.Plugin.RegistryColors`) -- reads
  `HKCU\Software\Embarcadero\BDS\37.0\Editor\Highlight\` keys (`Syntax Error`,
  `Warning`, `Hint`, `Information`) so markers honor the user's custom IDE color
  theme.
- **Per-severity toggles** -- 5 new settings (`EnableInlineMarkers`,
  `ShowErrorsInline`, `ShowWarningsInline`, `ShowHintsInline`, `ShowInfoInline`)
  exposed in the Settings dialog. Defaults: markers on, Info off.
- **T47** -- smoke test: registry color reader returns non-zero defaults.
- **T48** -- smoke test: diagnostic cache stores and retrieves by file + line
  with case-insensitive path matching.

### Notes

- Mouse-hover tooltip deferred to v0.30; Ctrl+Alt+I is the v0.29 substitute.
- Theme-switch detection is not live; colors are read once at plugin load.
  Restart the IDE after changing editor colors.

---

## v0.28.0-alpha -- 2026-05-28

### Added

- **5 new built-in tree-sitter-query lint rules** under `rules/`. Each rule is
  a `.scm` tree-sitter query + `.json` metadata pair. Loaded automatically at
  startup from `<exedir>/rules/` by the existing v0.3 `TQueryRules` engine.

  | Rule id | Severity | Description |
  |---------|----------|-------------|
  | `goto-statement` | warning | `goto` is a Delphi anti-pattern |
  | `with-statement` | info | `with` makes symbol scope ambiguous |
  | `empty-procedure-body` | info | `begin end` body with no statements |
  | `large-magic-number` | info | Numeric literal not in the common-constants allow-list |
  | `string-equality-comparison` | info | `=` binary expression (fires on all `=`, not just strings -- type-aware precision deferred to v0.19+) |

- **`tests/fixtures/T44_lint_pack.bat`** -- regression test that runs
  `drag-lint lint RuleTest.pas` and asserts all 5 new rules fire.

### Notes

- Rules use predicates shipped in v0.3 (`#eq?`, `#not-eq?`, `#match?`,
  `#not-match?`). The `empty-procedure-body` rule uses `#match?` on the body
  text -- it does not fire when `begin` and `end` are separated by comments.
- The `string-equality-comparison` rule is intentionally over-eager: it fires
  on every `=` binary expression regardless of type. Precise string-only
  detection waits on v0.19+ type-resolution data being plumbed into the lint
  engine.
- The original `writeln-in-source` rule remains as the reference example for
  the `.scm` + `.json` authoring pattern.

---

## v0.27.0-alpha -- 2026-05-29

### Added

- **`drag-lint generate-test --qname X [--framework dunitx|dunit]`** --
  emits a DUnitX (or DUnit) test scaffold for the given symbol.
  Builds `T<Class><Method>Tests` with `[TestFixture]` + `[Test]`
  attributes, HappyPath body instantiates the subject + asserts via
  `Assert.AreEqual`, EdgeCases body has a TODO.

- **`drag-lint format <file> [--yadf-path PATH]`** -- shells to YADF
  (https://github.com/Alexl-git/YADF) for in-place .pas/.dpr/.dpk
  formatting. Auto-detects YADF.exe via `HKCU\Software\YADF\ExePath`
  registry, then `C:\Projects\YADF\Win32\Release\EXE\YADF.exe`
  fallback. 30s timeout.

- **Plugin: Refactor preview form** (`DragLint.Plugin.RefactorForm`)
  replaces the v0.24 two-`InputBox` flow with a proper VCL modal
  dialog. Symbol qname + new name fields, Write .bak checkbox,
  Preview button (runs `drag-lint rename --dry-run` and shows the
  edit list in a memo), Apply button (enabled only after a successful
  preview; confirms via MessageDlg before applying).

- **Plugin Tools menu `Format with YADF`** -- shells `drag-lint format
  "<active-file>"` and shows YADF stdout summary. User saves manually
  before running.

### Notes

- Test stub generation is name-based -- the suggested class instantiation
  doesn't import the unit; you'll need to add the `uses` clause yourself.
- YADF format runs in-place. If the file has unsaved IDE buffer changes,
  YADF formats the on-disk version while the IDE buffer remains stale.
  Future v0.28+ may integrate Save-before-Format.
- Refactor preview dialog still calls drag-lint.exe as a subprocess
  rather than direct interop. Keeps the design-time package small.

---

## v0.26.0-alpha -- 2026-05-29

### Added ? compiler diagnostic integration (replaces Error Insight)

The pipeline that lets the plugin replace RAD Studio's Error Insight with
the real dcc32/dcc64 H/W/E/F output. Four components ship in v0.26:

- **`drag-lint compile-check <target>`** -- runs the appropriate
  compiler against a `.dproj` (msbuild) or `.pas` (dcc64 -Q -B),
  parses every H/W/E/F line, and INSERTS into the v0.8 `compiler_findings`
  table. Output: text summary or `--format json`. Exit codes:
  0 success, 1 errors found, 2 spawn failed.

- **LSP `publishDiagnostics` now merges compiler findings.** When the
  IDE plugin (or any LSP client) saves a file, the editor's diagnostics
  panel includes BOTH our lint findings AND any compiler findings in the
  database for that file. Source tags: `'drag-lint'` for lint,
  `'dcc'` for compiler.

- **MCP `run_compile_check` tool** -- Claude/Cursor/etc. can request
  a compile, get back the structured finding array. Tool 13 in our
  catalog. Args: `{target, msbuild_path?, db?}`.

- **Plugin Tools menu adds two entries**:
  - `Tools > drag-lint > Compile && Diagnose` -- spawns msbuild against
    the active project's .dproj, captures output, persists findings,
    broadcasts `textDocument/didSave` to refresh the LSP diagnostics
    view for every affected file. Shows a summary dialog.
  - `Tools > drag-lint > Import Build Log...` -- TOpenDialog to browse
    for a saved msbuild/dcc output file; parses, persists, broadcasts
    didSave.

### Notes

- Single-file `.pas` compile-checks can fail when cross-unit dependencies
  aren't available. That's expected -- the parser still ingests the
  resulting errors so you see what would need to be fixed.
- `Clear Compiler Findings` Tools menu entry is deferred to v0.27
  to avoid pulling FireDAC into the design-time plugin.
- Refactor preview form (originally v0.25 F1, then v0.26 carry-over)
  is deferred again to v0.27. The InputBox + ShowMessage flow from
  v0.24 still works; v0.27 will give it a proper VCL form.

---

## v0.25.0-alpha -- 2026-05-29

### Added

- **`drag-lint generate-docs --qname X [--format xmldoc|pasdoc]`** --
  generates a doc-comment stub for a symbol. Parses the signature
  (or falls back to reading the declaration line from source when
  the signature field is empty), extracts parameters and return type,
  and emits an XMLDoc `/// <summary>...` block or a PasDoc `{** ... *}`
  block. Pipe stdout into your editor or clipboard.

- **MCP tool `generate_doc_stub`** -- same as the CLI.

- **`drag-lint find-deadcode [--kind K] [--include-private]`** --
  inverse of v0.17 `impact`. Lists symbols with zero callers in the
  index (excluding constructors/destructors and known entry points
  like `Main`, `Register`, `initialization`, `finalization`).
  Output: `<qname>  [<kind>]  <file>:<line>`.

- **MCP tool `find_deadcode`** -- same as the CLI.

### Notes

- Refactor preview form (the originally-planned v0.25 F1) moves to
  v0.26 along with the bigger compiler-diagnostic integration scope.
- Dead-code analysis is name-based (same caveat as v0.24 rename):
  symbols in unrelated classes with the same short name are treated
  as cross-referenced. Precision-perfect mode awaits `refs.symbol_id`
  population (still parked).
- Doc stubs are pure scaffolding -- they emit TODO placeholders for
  the user to fill in. v0.26 may add LLM-assisted prose suggestions
  via the existing context-bundle infrastructure.

---

## v0.24.0-alpha -- 2026-05-29

### Added (Refactoring)

- **`drag-lint rename --qname Foo.TBar.Baz --to NewName`** -- rewrites
  every occurrence of a symbol. Uses the existing index's
  declaration site + `FindCallersByName` results. Edits are sorted
  back-to-front so applying them doesn't shift columns mid-pass.
  Source files are written back as ANSI + CRLF to preserve the
  project's strict-ASCII conventions. A `.bak` backup is written before
  each file mutation unless `--no-backup` is passed. `--dry-run` shows
  the diff without writing. Exit codes: 0 success, 1 not-found,
  2 collision, 3 I/O error.

- **MCP tool `rename_symbol`** -- same as the CLI, callable from
  Claude/Cursor/etc. Args: `{qname, to, dry_run?, db?}`. Returns
  `{edits: [...], files_touched: N, applied: bool}`. Total MCP tool
  count is now 12.

- **Plugin Tools menu `Rename Symbol...`** -- two InputBox prompts
  (qname + new name) and shows the equivalent CLI command. v0.24
  plugin is dry-run only -- full integration (synchronous spawn +
  apply on confirm) moves to v0.25 polish. Keystroke `Ctrl+Alt+R`.

### Notes

- Rename is name-based, not inheritance-aware. Overrides that share
  the same name will be renamed; symbols in unrelated classes with the
  same short name will ALSO be renamed (since `FindCallersByName` is
  name-based, not symbol-id-based). v0.22+ remains parked on
  populating `refs.symbol_id` for precision; once that lands the
  rename can become id-based.
- DFM event-handler bindings (`OnClick = btnOKClick` etc.) are indexed
  as `event-binding` refs in v0.16; the rename catches those too
  because `FindCallersByName` returns them. Saving forms after a
  rename will then sync the .dfm with the .pas.

---

## v0.23.0-alpha -- 2026-05-29

### Added (editor reactivity)

- **Custom completion popup form** (`DragLint.Plugin.CompletionForm`).
  Borderless `fsStayOnTop` TListBox popup replaces `ShowMessage` for
  Show Completion. Parses LSP completion items into glyph-prefixed rows
  (M/f/C/F/v/T/I/U/p/e/R for LSP CompletionItemKind values), Enter or
  double-click inserts via `IOTAEditWriter.Insert`, ESC and deactivate
  close, 30s timer fallback.

- **Custom signatureHelp popup form** (`DragLint.Plugin.SignatureForm`).
  Borderless single-line TLabel popup. Shows full signature with the
  active param index appended as `[arg N]`. ESC/deactivate/30s-timer close.

- **Background reindex on file save** (`DragLint.Plugin.SaveNotifier`).
  `TDragLintSaveNotifier` implements `IOTAModuleNotifier` (NOT
  `IOTAIDENotifier.ofnFileSaved` ? that enum value doesn't exist in
  Delphi 13's ToolsAPI). `AfterSave` per-module; checks the
  `AutoReindexOnSave` setting + extension whitelist (.pas/.dpr/.dpk/.inc/
  .dfm) + cached project DB path, then spawns `drag-lint.exe index <file>
  --db <projdb>` detached. Cache `GLastProjectDb` is set by the existing
  project-open hook.

- **New setting `AutoReindexOnSave`** (REG_DWORD, default 1). Toggle in
  Tools ? drag-lint ? Settings dialog.

### Notes

- True incremental `textDocument/didChange` remains deferred ? we still
  treat on-disk file as source of truth.
- IOTAOptionsForm (proper Tools ? Options integration) still deferred.

---

## v0.22.0-alpha -- 2026-05-29

### Added (IDE polish)

- **Auto-index on project open** (`DragLint.Plugin.ProjectNotifier`). The
  plugin hooks `IOTAIDENotifier.FileNotification`; when a `.dproj` opens,
  it spawns `drag-lint.exe index <projdir> --db <projdir>\.drag-lint.sqlite`
  asynchronously (CreateProcessW with DETACHED_PROCESS) and posts an
  "indexing project..." title message to the IDE Messages pane. Honors the
  AutoIndex toggle (default ON) from settings.

- **Settings persistence + Tools menu dialog** (`DragLint.Plugin.Settings`
  + `DragLint.Plugin.SettingsForm`). Registry-backed config at
  `HKCU\Software\drag-lint\DelphiPlugin` with seven fields: ExePath,
  DbPathTemplate (use `<projdir>` for project dir), AutoIndex, EnableHover,
  EnableCompletion, EnableSignature, EnableDiagnostics. Modal VCL settings
  dialog built programmatically (no .dfm). New menu entry "Settings..."
  under Tools > drag-lint.

- **Keystroke bindings** (`DragLint.Plugin.Keyboard`) via
  `IOTAKeyboardServices.AddKeyboardBinding`:
  - `Ctrl+Alt+H` ? Hover at Cursor
  - `Ctrl+Alt+C` ? Show Completion
  - `Ctrl+Alt+S` ? Show Signature Help
  - `Ctrl+Alt+D` ? Run Diagnostics
  Each handler checks the corresponding Enable* setting before invoking.

- **Custom hover popup form** (`DragLint.Plugin.HoverForm`). Borderless
  `fsStayOnTop` VCL form replaces `ShowMessage` for hover only.
  TMemo content (Consolas 9pt), auto-sized up to 600x400, positioned just
  below the cursor. Auto-closes on ESC, click-outside (deactivation), or
  after 30s.

### Notes

- Completion + signatureHelp still use `ShowMessage` in v0.22; their custom
  popups move to v0.23.
- Incremental `didChange` editor updates and pre-D13 IDE versions remain
  deferred.

---

## v0.21.0-alpha -- 2026-05-28

### Added

- **Delphi IDE plugin (OTAPI design-time package)** ? `src/delphi-plugin/` with
  `dclDragLintWizard.bpl` design-time package for RAD Studio 13 Florence (37.0).
  Registers as a wizard in the IDE's Tools menu with four entries: Hover at Cursor,
  Show Completion, Show Signature Help, Run Diagnostics. Menu invocations are
  modal for v0.21 (no custom popup forms or keystroke bindings ? deferred to v0.22).

- **LSP client (`TDragLintLspClient`)** ? spawns `drag-lint.exe lsp` as a persistent
  subprocess with `Winapi.Windows.CreateProcess` and round-trips JSON-RPC 2.0
  requests over anonymous pipes (`CreatePipe`). Handles `initialize` ? `hover` /
  `completion` / `signatureHelp` ? `shutdown` lifecycle. Implemented in
  `DragLint.Plugin.LspClient` (unit).

- **publishDiagnostics notification routing** ? LSP `textDocument/publishDiagnostics`
  notifications are collected and posted to RAD Studio's Messages pane via
  `IOTAMessageServices.AddToolMessage`. Thread-safe via `TThread.Queue` to marshal
  IDE callbacks from the LSP client's read pump.

### Notes

- **v0.21 is scope-reduced** ? Tools menu invocation only (no keystroke bindings,
  no custom popup forms). Full editor integration with hot-keys and rich popups
  moves to v0.22 pending polish of OTAPI event wiring.
- **LSP client tested standalone** ? `tests/fixtures/T27_lsp_client.dpr` exercises
  the client with real `drag-lint.exe` binary; round-trips initialize + shutdown
  + basic requests verify the pipe protocol and JSON-RPC framing.
- **Requires PATH setup** ? the v0.21 wizard expects `drag-lint.exe` on the system
  PATH; plugin will not launch without it.
- **No schema changes.** All features are read-only over v0.20 symbol tables.

---

## v0.20.0-alpha -- 2026-05-28

### Added

- **LSP `textDocument/completion`** ? member completion after `.` (resolves LHS
  via TTypeAtResolver, enumerates child symbols), identifier completion via
  prefix LIKE match. Trigger characters `[".", "(", ","]`. Returns `CompletionList`
  with `isIncomplete: false`.

- **LSP `textDocument/signatureHelp`** ? parses function/procedure signature,
  computes `activeParameter` from comma count in the call context. Trigger
  characters `["(", ","]`.

- **LSP `textDocument/didOpen` + `textDocument/didSave`** ? triggers lint run;
  results pushed as `textDocument/publishDiagnostics` notifications. Mapped
  severities (Error/Warning/Information/Hint) + source="drag-lint" + rule code.

- **Module: `DRagLint.LSP.Completion`** ? TLspCompletion class for building
  completion and signature items.

- **Storage helpers: `FindSymbolsByPrefix` + `FindAllChildSymbols`** ? query the
  symbol_table for prefix-matched identifiers and child symbols of a given
  parent.

### Notes

- **`didChange` deliberately not wired in v0.20** ? server re-runs lint only on
  `didSave` (file-based, matching the indexer model). v0.21 OTAPI will be the
  path to incremental updates.
- **Completion uses prefix-LIKE** ? no fuzzy matching yet. Defer to v0.21+.
- **Integration verified** ? LoopFBN.pas test confirms 5 lint findings round-trip
  into LSP diagnostics correctly.

---

## v0.19.0-alpha -- 2026-05-28

### Added

- **`drag-lint typeat file:line:col`** ? resolves the identifier at the given
  source position and returns containing symbol (unit, class, method),
  token text, resolved symbol (with qualified name), signature, and documentation.
  Supports dotted access (e.g., `Foo.Bar`) via parent_id lookup against class
  / record / interface parent symbols. Example: `drag-lint typeat Docs.pas:42:15
  --db myproj.sqlite` resolves the symbol at line 42, column 15.

- **MCP: `get_type_at_position` tool** ? same as CLI `typeat` but callable from
  Claude Code, Cursor, or Zed. Arguments: `file` (relative path from repo root),
  `line` (1-based), `col` (1-based), `db` (optional path to SQLite).

- **LSP: textDocument/hover enriched** ? when hovering over an identifier
  reference (not just declaration), hover now includes resolved symbol info
  (qualified name, signature, doc) via the type-at-position resolver.

### Notes

- **Pragmatic scope:** Top-level symbols (units, classes, methods) and dotted
  access against known class/record/interface parent symbols. Unresolved
  positions (e.g., inside `with` statements, generic substitutions, local
  variables) return a clear note rather than an error.
- **Deferred to v0.21 (OTAPI):** Local variable inference, generic type
  substitution, scope-based symbol lookup (e.g., `with TMyClass do Foo` ?
  resolve Foo as a method of TMyClass).

---

## v0.18.0-alpha -- 2026-05-28

### Added

- **`drag-lint context --task "verb qname"`** ? composes v0.16 docs + v0.17
  surface/slice/callers/impact into one AI-ready Markdown/JSON/raw payload.
  Verbs: `modify` (default), `inspect`, `refactor`, `delete`, `extend`.
  Automatically includes class surface, implementation slice, caller context
  (configurable depth), and impact summary (for refactor/delete). Output
  formats: `--format md|json|raw`. Example: `drag-lint context --task "modify
  Foo.TBar.Baz" --caller-context 3 --max-callers 10 --db myproj.sqlite`.

- **`drag-lint bench-context [--n N] [--md]`** ? measures AI token-reduction
  ratio by sampling N random documented symbols from the database. For each
  symbol, computes the bundle token estimate (using chars / 3.7 heuristic) and
  compares against the baseline (full source file char count / 3.7). Reports
  average reduction ratio: "Bundle avg 234 tokens vs Baseline avg 1847 tokens
  = 7.9x reduction". Useful for understanding bundle efficiency on real
  codebases. Token estimate is a heuristic (not BPE); v0.19+ may add real
  tokenization.

- **MCP: `get_context_bundle` tool** ? same as CLI `context` but callable from
  Claude Code, Cursor, or Zed. Arguments: `task` (string), `db` (optional path
  to SQLite), `caller_context` (optional integer, default 3), `max_callers`
  (optional integer, default 5), `format` (optional "md"|"json"|"raw").

### Notes

- **No schema changes.** All features are read-only over v0.16/v0.17 tables.
- **Token heuristic:** Reduction ratio uses simple chars / 3.7 estimate.
  Small single-file fixtures (Docs.pas, ~500 lines) may show ratio < 1 due to
  overhead. Real-project benchmarks (Micronite ORM3 with 795 files) should show
  5-10x reduction. Scaling improves as corpus size increases.
- **TBundleCaller record:** Internal structure introduced. `TContextBundle.Callers`
  array now resolves FilePath at bundle-build time (no lazy lookup).

---

## v0.17.0-alpha -- 2026-05-28

### Added

- **`drag-lint impact --qname X [--depth N]`** ? transitive callers via
  `WITH RECURSIVE` SQLite CTE. Walks the reference graph to depth N (default 3)
  and reports per-depth caller count + distinct unit count. Useful for
  blast-radius analysis: "how many units would a change to this symbol
  impact?" Output format: `Depth 1: 42 callers in 8 units (+42)`.

- **`drag-lint surface --qname TFoo [--include-impl] [--all-visibility]`** ?
  returns the class/interface/record declaration block sliced from the source
  file (interface section only, unless `--include-impl` is set). No method
  bodies, just the interface. `--all-visibility` includes private/protected
  sections; default heuristic skips lines containing the word `private` (naive
  but covers 95% of real codebases). Use case: feed the surface to an AI to
  understand a type's contract without drowning in implementation detail.

- **`drag-lint slice --qname Foo.TBar`** ? returns a minimal multi-chunk
  source extraction: unit header + class declaration + per-method impl bodies
  (~70% smaller than the full unit, optimised for AI context windows). Chunks
  are tagged (`unit-header`, `class-decl`, `impl-method`, `unit-trailer`) so
  callers can reassemble or filter as needed. Impl-end detection is heuristic
  (searches for next `procedure`/`function`/`end.` line); works on standard
  formatting but may over/under-include on unusual layouts.

- **`drag-lint query find-callers --context N`** ? extends the v0.16
  `find-callers` command to include N lines of surrounding source per match.
  Each result row includes the `context_text` field (N lines before + the call
  + N lines after, from the source file). Formats: text (one per line) and
  JSON (nested array). Zero context (default) suppresses the field for
  backward compatibility.

- **MCP: 3 new tools** ?
  - `get_impact` ? same as CLI `impact`, returns transitive callers by depth.
  - `get_surface` ? same as CLI `surface`, returns class interface slice.
  - `get_slice` ? same as CLI `slice`, returns symbol-relevant unit chunks.
  - `find_callers` extended ? new optional `context` arg (integer, default 0);
    when set, each result includes `context_text`.

### Notes

- **No schema changes.** All features are read-only over v0.16's
  `symbols`, `refs`, `files` tables. Existing v4 indexes work as-is.
- **Private-section heuristic:** `surface` uses line-grep for `private` /
  `protected` to filter output. Proper visibility analysis (walking child
  symbols and their `modifiers` column) is deferred to v0.18.
- **Impl-end heuristic:** `slice` detects procedure/function end by finding
  the next `procedure`, `function`, `constructor`, `destructor`, or `end.`
  keyword at the source level. Non-standard indentation or unusual nesting
  may cause over/under-inclusion; use `--verbose` to inspect chunks.

---

## v0.16.0-alpha -- 2026-05-28

### Added

- **`symbol_docs` table (schema v4).** One row per documented symbol:
  `format`, `raw_block`, `summary`, `remarks`, `returns_text`, `params_json`,
  `exceptions_json`, `example_text`, `seealso_json`, `since_text`, `deprecated`
  (INTEGER flag), plus `start_line` / `end_line` for the source range.
  v3 databases are migrated transparently on first open -- no manual steps.

- **`DRagLint.Parser.DocComments` module.** A single-pass comment-region
  scanner (`TDocCommentScanner`) walks every `.pas` file and collects comment
  blocks keyed by line range. A format dispatcher (`TDocCommentParser`)
  selects the right sub-parser and populates a `TParsedDoc` record.
  `DRagLint.Parser.Delphi13` matches regions to symbols by line proximity at
  emit time.

- **XMLDoc support.** Recognises `/// <tag>...</tag>` and `{/** ... */}` blocks.
  10 tag types handled: `summary`, `remarks`, `returns`, `example`, `param`,
  `exception`, `see`, `seealso`, `since`, `deprecated`.

- **PasDoc support.** Recognises `{** ... }` and `(** ... *)` blocks with
  `@tag` prefix notation. Same 10 tags as XMLDoc.

- **Oneline support.** Single `///`, `//1`, or `///1` comment lines above a
  declaration are captured as `oneline` format with the line text as `summary`.

- **Loose comment capture** (opt-in). `{ ... }` and `(* ... *)` blocks
  immediately above a symbol are stored as `loose` format when
  `captureLooseComments: true` is set in `.drag-lint.json`. A noise filter
  (no letters = skip) suppresses divider lines. Off by default.

- **`drag-lint hover --qname X [--format md|plain|json]`.** CLI command
  returning the structured doc for any indexed symbol. Default format is
  `plain` (human-readable); `md` emits Markdown; `json` emits the raw row.

- **`drag-lint query find` extended.** Three new filters:
  - `--doc-tag deprecated` -- symbols marked `@deprecated` / `<deprecated>`.
  - `--doc-tag since` -- symbols with a `@since` / `<since>` annotation.
  - `--doc-contains TEXT` -- full-text search across `summary`, `remarks`,
    `returns_text`, `params_json`, `example_text`.
  - `--no-docs [--kind K] [--public]` -- symbols with no doc comment at all.

- **MCP: 3 new tools.**
  - `get_symbol_doc` -- returns the full structured doc row for a qualified name.
  - `find_by_doc_tag` -- returns all symbols bearing a given tag (`deprecated`
    or `since`).
  - `find_undocumented` -- returns symbols with no doc comment, with optional
    `kind` and `public_only` filters.

- **LSP `textDocument/hover` enriched.** When a symbol has a `symbol_docs`
  row the hover payload now includes summary, parameter table, returns, and
  exceptions in Markdown. Shared with the CLI `hover --format md` renderer.

- **`.drag-lint.json` `docs` section.**
  ```json
  {
    "docs": {
      "captureLooseComments": false,
      "allowBlankLineGap": 1,
      "implPrecedence": "interface"
    }
  }
  ```
  `captureLooseComments` enables the loose-comment path. `allowBlankLineGap`
  (default 1) permits up to N blank lines between a comment block and its
  symbol. `implPrecedence` (default `"interface"`, reserved for future use):
  when both interface and implementation declarations have doc comments,
  selects which side wins. v0.16 always uses interface; set up for v0.17+.

### Notes

- The comment-region scanner respects string literals (odd-quote check) and
  merges adjacent same-kind line comments (`///`) into a single block.
- Schema v3 databases auto-migrate to v4 transparently; no re-index needed
  for schema changes (existing symbols gain docs on next incremental run).

---

## v0.15.0-alpha -- 2026-05-27

### Added
- **`drag-lint export obsidian --open`** -- after writing the notes,
  creates `.obsidian/` in the output dir, registers the folder in
  `%APPDATA%\obsidian\obsidian.json`, and launches
  `obsidian://open?vault=<basename>`. Turns the previous three-step
  flow (export -> drag folder onto Obsidian -> trust vault) into a
  single CLI invocation.

### Fixed
- **Mojibake in Obsidian-export notes.** Source files contained
  literal Unicode em-dashes (`U+2014`), pipe arrows (`U+2192`), and
  ellipses (`U+2026`) interpreted by Delphi 13 as Windows-1252 bytes,
  producing `??"` etc. when written out as UTF-8. All non-ASCII
  characters scrubbed from `.pas` sources per the project's strict-
  ASCII rule. Re-export to refresh existing vaults.

---

## v0.14.0-alpha -- 2026-05-27

### Added
- **`.drag-lint.json`** ? per-project config. Located in cwd or any
  ancestor directory. Loaded before CLI flags; CLI overrides config.
  Recognised keys:
  ```json
  {
    "db": "drag-lint.sqlite",
    "project": "MyApp.dproj",
    "path": "C:/src",
    "rule": "field-by-name-in-loop",
    "watch": { "interval": 5 }
  }
  ```
- Save typing on repeat invocations:
  ```
  cd C:\proj                       # has .drag-lint.json
  drag-lint index                  # uses configured --db and --path
  drag-lint query --name TFoo      # uses configured --db
  ```

### Notes
- Missing or invalid `.drag-lint.json` is silently ignored.
- A small status line "(loaded defaults from <path>)" prints when the
  file was honoured, so you know it took effect.

---

## v0.13.0-alpha ? 2026-05-27

### Added
- **`drag-lint diff --db <old.sqlite> --db <new.sqlite>`** ? compare two
  indexes by `qualified_name`. Reports added, removed, and signature-
  changed symbols. Use case: "what did this PR change in the public
  API?" Build an index before the change, build one after, run diff.
  `--json` for tool integration.

### Example output
```
+ DRagLint.Lint.ProjectChecks.TProjectChecks  [class]
+ DRagLint.Lint.ProjectChecks.TProjectChecks.CheckUnitsInDpr  [method]
+ DRagLint.CLI.TArgs.Watch  [field]
+ DRagLint.CLI.TArgs.Interval  [field]
+ DRagLint.Lint.ProjectChecks  [unit]
Summary: 5 added, 0 removed, 0 changed
```
That diff was the captured drag-lint API delta from v0.7 to v0.13.

---

## v0.12.0-alpha ? 2026-05-27

### Added
- **`drag-lint todos [<path>]`** ? scan `.pas`/`.dpr`/`.dpk`/`.inc` for
  `// TODO`, `// FIXME`, `// HACK`, `// XXX`, `// REVIEW`, `// NOTE`
  comments. Word-boundaried so noise like "fixmessage" doesn't false-
  trip. Skips `//` inside string literals (odd-quote check on the line
  prefix). Optional author tag captured from `// TODO @alex ...` or
  `// TODO Alex: ...` forms ? must start with a letter, so Delphi's
  built-in `// TODO 1 -oAuthor -cCategory : ...` priority digits don't
  consume the slot. `--json` for tool integration.

### Examples

```
drag-lint todos C:\path\to\src
drag-lint todos C:\path\to\src --json | jq '[.[] | select(.keyword=="FIXME")]'
```

Real-world: 68 todos found in the Micronite COMMON folder; 1 in the
drag-lint self-corpus.

---

## v0.11.0-alpha ? 2026-05-27

### Added
- **`drag-lint index --watch [--interval N]`** ? keep the index hot by
  polling the target folder(s) every `N` seconds (default 5). Each tick
  re-walks every resolved file; the existing mtime+sha256 incremental
  skip means unchanged files cost roughly nothing. Self-test on the
  drag-lint corpus: first tick = 0.14s for 16 files / 315 symbols,
  subsequent ticks = 0.02s (all skipped). Combine with `--project` to
  watch every folder pulled in by a .dproj's DCC paths.

### Notes
- Polling, not OS-level filesystem events. Trade-off: simpler, portable,
  no signal-handling subtleties; latency capped at `--interval` seconds.
  A v0.12 candidate is `ReadDirectoryChangesW`-backed watcher for
  sub-second response.
- No schema bump.

---

## v0.10.0-alpha ? 2026-05-27

### Added
- **`drag-lint graph`** ? emit a unit-level dependency graph from the
  index. One node per indexed source file, one edge per (file A
  references symbol defined in file B) pair, edge weight = count of
  references. Two output formats:
  - `--format dot` ? Graphviz, renders via `dot -Tsvg drag-graph.dot -o
    drag-graph.svg` (or pasted into any online Graphviz viewer)
  - `--format mermaid` ? Mermaid syntax, renders inline in
    GitHub/Obsidian/most Markdown viewers without external tools
- `--name <substr>` filter restricts the graph to edges whose source OR
  target path contains the substring. Useful for "show me everything
  depending on or used by the parser layer" ? `--name Parser`.
- `--output <file>` writes the graph to a file instead of stdout.

### Notes
- Edge resolution is name-only: refs are joined to symbols by
  `LOWER(name)` because the indexer leaves `refs.symbol_id` NULL today.
  That means a ref to a generic name like `Create` will fan out to every
  unit defining a `Create`. Still useful as a structural snapshot ? the
  real architectural arrows dominate the small noise. A future iteration
  will resolve `symbol_id` at index time.
- Self-test on drag-lint corpus: `CLI -> Storage.SQLite (48), CLI ->
  Core.Indexer (46), CLI -> Lint.Linter (44), ...` ? matches the real
  hierarchy.

---

## v0.9.0-alpha ? 2026-05-27

### Added ? two project-shaped lint rules

- **`unit-not-in-dpr`** (project-level). Cross-checks the .dproj's
  `<DCCReference Include="..."/>` list against the matching .dpr/.dpk's
  `uses` clause. Emits a warning for every unit listed in the .dproj but
  missing from the program/package source (the dangerous case ? drops out
  of the build on next IDE re-open), and an info-level finding for the
  reverse (compiles via search path today, but IDE doesn't track it).
  Invoked via `drag-lint lint --project <file.dproj>`. Self-test on
  drag-lint itself: 0 findings (clean). Real-world test on a 700-file
  Micronite client: 22 mismatches caught, every one a real "I forgot to
  add this to the dpr" bug.

- **`inline-comment-in-multiline-args`** (file-level, layout heuristic).
  Detects trailing `// ...` comments placed inside multi-line argument
  lists, array/set literals, and record initialisers ? the exact pattern
  that YADF and other Pascal reformatters reflow incorrectly, silently
  destroying the next array element. Tracks paren/bracket depth,
  `{...}` and `(* ... *)` block comments, and `'string'` literals so URL
  fragments inside license headers don't false-trip. Skips closing-paren
  lines (no reflow target). Real-world test on Micronite client: 70 hits
  across array-of-record initialisers in `Blueprint4.ViewModel.pas`.

### Notes
- Project-level lint introduces `--project <file.dproj>` to the lint
  subcommand. File/folder lint and project lint are independent and can
  be combined in one invocation (run together, findings merge).
- No schema bump in v0.9.

---

## v0.8.0-alpha ? 2026-05-27

### Added
- **Type-use references.** The indexer now emits `kind='type_use'` references
  for every `typeref` AST node ? field types, parameter types, function
  return types, class/interface inheritance lists, generic type arguments,
  and qualified type names (`Unit.TFoo`). `find-callers --name ISymbolStore`
  on the drag-lint self-corpus now returns 5 sites (was 1): the interface
  decl, the field decl in the Indexer, the ctor parameter, the LSP field,
  and the concrete `TSQLiteSymbolStore` inheritance line. Total refs across
  the same corpus went 1251 ? 1528 (+277).
- **`drag-lint import-log <logfile>`** ? parse a msbuild/dcc compiler log
  and store findings in a new `compiler_findings` table (schema v3). Cross-
  references each finding to the indexed `files` row when the path matches,
  preserves the raw path otherwise. Accepts three formats:
  - `Foo.pas(45,10): Error E2010: ...`
  - `Foo.pas(45): Hint warning H2077: Value assigned to 'X' never used`
  - `[dcc64 Error] Foo.pas(45,10): E2010 ...`
- **`drag-lint query hints --name <code>`** ? query the compiler-finding
  store. `--name H2077` returns every dead-write the compiler flagged across
  the project, with file/line. `--rule <severity>` filters by severity
  (Fatal/Error/Warning/Hint). Useful answer to "where's the dead code?" ?
  the Delphi compiler already knows; this just stores its answer for
  cross-session querying.

### Notes
- Schema bumped to v3 (`compiler_findings` table + index). v2 indexes are
  upgraded transparently ? existing fuzzy/symbol tables are untouched.

---

## v0.7.0-alpha ? 2026-05-27

### Added
- **LSP position resolution.** `textDocument/definition`,
  `textDocument/references`, and (new) `textDocument/hover` now work on
  the cursor position. Implementation reparses the file under the URI
  with tree-sitter, walks to the smallest named node containing the
  cursor, drills into `genericDot`/`exprDot` to pick the rhs identifier
  if the cursor is on a qualified name, then queries the symbol table by
  that identifier text.
- **Hover** returns a Markdown block with the symbol kind + every
  qualified name matching that bare name + first declaration line.

### Fixed
- `file:///` URI encoding emitted an extra leading slash for absolute
  Windows paths (`file:////C:/...`). Strip the leading slash from the
  encoded path before prepending.

### Verified
- Cursor on `FStore.UpsertSymbol` in `DRagLint.Core.Indexer.pas`:
  - definition ? 2 results: `ISymbolStore.UpsertSymbol` (interface) and
    `TSQLiteSymbolStore.UpsertSymbol` (concrete impl), each with proper
    file URI + range
  - references ? 3 results: the call site + both declarations
- Cursor on `ISymbolStore` in the interface declaration: definition
  returns the interface decl range; references currently returns just
  the declaration because v0.7 refs are call-site-only (not type-use).
  Type-use refs are a v0.8 enhancement.

### Known limitations to flag publicly
- LSP `textDocument/references` only finds call sites today. Type uses
  (`X: ISymbolStore`, class inheritance, parameter types) are NOT
  emitted as refs by the indexer ? they'd need a parser-side
  enhancement. Tracked as v0.8.
- No incremental parse on `textDocument/didChange`. The LSP server uses
  the on-disk index + reparses the cursor's file on each request.
  Re-running `drag-lint index` is sub-second per file thanks to v0.4
  incremental, so editor save + index-on-save covers most cases.

---

## v0.6.0-alpha ? 2026-05-27

### Added
- **`drag-lint lsp`** ? Language Server Protocol stdio server, framed with
  Content-Length headers per spec. `initialize`, `shutdown`, `exit`, and
  `workspace/symbol` work today. `textDocument/definition` and
  `textDocument/references` return empty arrays (placeholders) ? they
  need position-to-token resolution which is a v0.7 item (tree-sitter
  reparse on cursor position).
- **`drag-lint top --by fanin`** ? ranks names by reference count across
  the index. Aggregates refs by name first (fast path), then attaches a
  sample symbol for context. 1.5 s on 473 k-symbol corpora.
- **`drag-lint export enums`** ? emit every `(enum, value)` pair from the
  index. Four formats: `firebird-sql` (CREATE TABLE + INSERTs), `csv`,
  `json` (nested-values), `delphi-const` (paste-ready arrays).
- **`drag-lint export obsidian`** ? write one `.md` per unit with YAML
  frontmatter, full symbol list, and a "Referenced by" section using
  `[[wikilinks]]` so Obsidian's graph view becomes a navigable
  cross-reference map of the codebase.

### Fixed
- **Parser**: multi-segment unit names like `DRagLint.Core.Interfaces`
  were getting truncated to just the first identifier (`DRagLint`).
  `WalkUnit` now takes the full text of the `moduleName` node so the
  qualified path is preserved. **Indexes built before this commit need a
  full re-index** (delete the .sqlite and re-run `drag-lint index`) to
  pick up the correct unit names.

---

## v0.4.0-alpha ? 2026-05-27

### Added
- **MCP stdio server** ? `drag-lint serve --db <file>` speaks JSON-RPC 2.0
  / MCP `2024-11-05` and exposes `find_symbol`, `find_callers`, and `lint`
  as typed tools. Claude Code / Cursor / Zed can wire it via the standard
  `mcpServers` config block. The CLI is still available for token-tight
  use; same engine underneath.
- **Incremental reindex** ? `IndexFile` skips files whose `mtime_unix` AND
  `sha256` are already in the `files` table. Reformatting an entire
  project (e.g. with YADF) and re-running `index` only re-parses the
  files that actually changed. The CLI summary line reports the skip
  count when nonzero.

### Notes
- Documentation external-vendor scrub: README, CHANGELOG, design doc,
  and `rules/README.md` no longer name specific commercial vendors or
  upstream open-source library authors except Delphi/Embarcadero
  themselves. Required attribution (MIT) is preserved in
  `third_party/<repo>/LICENSE`.

---

## v0.3.0-alpha ? 2026-05-27

### Added
- **Persistent trigram index for fuzzy lookup.** Schema bumped to v2 with a
  new `symbol_trigrams` table populated alongside every symbol insert.
  Fuzzy queries on 473k-symbol indexes drop from ~5,500 ms to ~520 ms
  (>10? improvement). Legacy v1 databases are upgraded lazily on first
  fuzzy query.
- **`drag-lint index --scan-libraries`** ? index Delphi Library + Browsing
  paths from the registry (HKCU + HKLM, Win32 + Win64) without needing a
  `.dproj`. Useful as a one-time "library knowledge base" build.
- **Multi-database queries** ? repeat `--db <file.sqlite>` to query across
  several indexes at once. Results are concatenated. Useful for separating
  per-project indexes from a shared `delphi-libs.sqlite`.
- **Tree-sitter query predicates** (`#eq?`, `#not-eq?`, `#match?`,
  `#not-match?`, `#any-of?`, `#not-any-of?`) evaluated by the external
  rule loader. Sample `writeln-in-source.scm` now uses `(#eq? @callee
  "WriteLn")` so it fires only on real `WriteLn` calls.

### Changed
- README + design docs reworded to avoid naming any prior commercial tool.

### Known limitations
- Fuzzy lookup latency target was <500 ms ? we hit ~520 ms on 473k symbols.
  Further wins likely need a daemon (MCP server in v0.4).
- `--scan-libraries` pulls in a wide path set ? a large 3rd-party VCL
  component library alone can take 3 minutes to index. Use `--dry-run`
  first to inspect what will be scanned.

---

## v0.2.0-alpha ? 2026-05-27

### Added
- **Full symbol coverage**: `interface`, `record`, `enum`, `enum_value`,
  `property`, `field` symbols emitted in addition to the v0.1 set
  (`unit`, `class`, `method`, `procedure`, `function`, `constructor`,
  `destructor`).
- **DFM form indexing** (via `tree-sitter-dfm.dll`). `object Name: TClass`
  emits `form` (root) or `component` (nested); event-handler bindings
  (`OnClick = btnOKClick`) emit references that show up in `find-callers`.
- **External lint rule plugins**. `<exedir>\rules\*.scm` query files +
  matching `*.json` metadata loaded at startup and run alongside built-in
  rules.
- **`drag-lint index --project <file.dproj>`** mode. Resolves the .dproj's
  `DCC_UnitSearchPath`, the .dpr's `uses X in 'path'` clauses, and Library
  + Browsing paths from registry (HKCU + HKLM, Win32 + Win64). Expands
  `$(BDS)` macros and deduplicates the result.
- `--dry-run` flag to inspect the resolved folder list without indexing.

### Changed
- `FindCallersByName` no longer hardcodes `kind='call'` ? matches all
  reference kinds including DFM event-bindings.

---

## v0.1.0-alpha ? 2026-05-27

Initial public surface:
- Indexer for `.pas`, `.dpr`, `.dpk` via `tree-sitter-delphi13`
- SQLite store (FireDAC), per-file transactions
- `query --name`, `query --qname` with **fuzzy fallback** (Levenshtein)
- `query find-callers --name <X>` returns deterministic call sites
- Built-in lint rule `field-by-name-in-loop`
- CLI: index / query / lint / --json / --version / --help

Scaled tested on:
- Micronite ORM3 (708 .pas + 86 .dfm + .dpr + .dpk = 795 files) ? 44 169
  symbols, 42 341 references, 8 s
- Delphi RTL+VCL+FMX+Data (1295 files) ? 212 083 symbols, 250 663 references,
  60 s
- Large 3rd-party VCL component library full install (4460 files) ?
  473 756 symbols, 387 668 references, 179 s
