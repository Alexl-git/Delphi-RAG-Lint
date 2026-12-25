# DLTester known issues at the 2.5 freeze (INT25)

Freeze battery on 26e86da0a, 2026-12-24, with the Release engine that is published (SHA256 699ACCBBE52058D8C775D9A5A4C98284041B3FE108E7E05097725D2A18CD86BE):

- DLTester part, 717 shards in exe mode, in a private window station: 47184 tests, 47002 pass, 45 fail, 137 skip. v220d01 ran apart with the data modules staged: 13 of 13.
- PowerShell runners: 40 run, 35 pass, 1 skip, 4 fail; one of the 4 is green alone, the other 3 are listed below.
- Both platform libraries built with this engine and compared with 2.4.0: call edges -84 / +773 on each platform; every loss is inside files that hold no unit and are skipped on purpose.

Classes as in KNOWN-ISSUES-2.4: ENV, LOAD, XTEAM, PIN, DESIGN, BYDESIGN, OWNER.

## Fixed at the 2.5 union

| Area | Was | Fix |
|---|---|---|
| t3s8 LintSchemaRules + MarkerSharedUnion (84) | The FATALGUARD25 crash guard judged the empty stdout of `--json --output FILE` runs, and exempted a usage-error text the engine never prints. | The guard judges the FILE (missing, empty or non-JSON is still a crash) and matches `FATAL: <class>: Unknown argument`; selftest pins both. |
| t3s8 T2 scoped == whole | Intermittent since 2.1: files.size carries a clock-dependent sign (racy stamp). | The dump compares the size without the sign; SizeSignIgnoredRealSizeReported keeps a real size difference red. |
| t4e6 ConfigBuild / ConfigSaveGuard (22), t4e3 V156Gcpp (10) | Themed units (src\common, ThemeHook) missing from the scratch copy / the test program. | Both lists completed. |
| t2e2 NoFormatSpecifierDigits | Could match a piece of the random scratch folder name. | The scratch folder is removed before the match. |
| v250fpfix254 movable attribute | ATTRALIAS25 binds an attribute through a type alias, so the unit with the alias lost its credit. | uses-audit credits Name + 'Attribute' for bound refs too. |
| t4fs13 RfLintFalsePositives 6a / 6b | A lower-case type prefix (`TfrmMain(Sender).Caption`) no longer counted as a class cast: a real 2.5 regression. | The cast counts when its result is a receiver. |
| v240fpfix245b (38), v200rulesec2 (26), t4fs8 LintWalkScopeGuard (15) | The crash guard judged a refusal that the test asks for. | These calls allow the refusal; a real crash stays red. |
| ps2508 HygTempGrowth (2) | A nested tester's exit cleaner was ended together with the tester's job object. | The cleaner may leave the job. |
| d2b3 R2StderrNamesCore | In exe mode lint refreshed the stale index first (since 2.4), so the check never saw a stale one; red on 2.4.0 too. | The test lints with `--no-reindex`. |
| ps2509 excel-exe | The conformance suite wrote a BLOB column to a workbook, which the module refuses on purpose. | The suite writes the types the kind supports and checks the refusal. |
| run_flowengine_tests, T63, T64, T65 | Did not compile, also in 2.4.0: stale unit path. | Paths completed; 61 of 61 flow engine tests pass. |
| run_publish_release_guard | Its scratch copy lacked the inputs that the pack script now checks by name. | Stub inputs from the script's own list; the order check reads code, not comments. |

## Not run on the final commit

These are NOT counted as passed. The proof is an earlier run and a comparison of the sources.

| Test | Why | Proof |
|---|---|---|
| v210r21 Gui_QueryJsonIsOneRow, Gui_QueryTextKeepsMemo, Gui_ViewButtonShowsText; v210r22 Menu_EnterRunsTheHighlightedItem light and dark; v220g14 Gui_CommunitiesJsonIsRows | They need a visible or focused window. The atom table of the build machine's session is full, so a VCL program cannot start there; in a private window station IsWindowVisible is false, for the 2.4.0 console too. They are red in the freeze battery for that reason. | v210r21 9 of 9 and v210r22 13 of 13 on 2abe56a19, v220g14 9 of 9 on dfeef6e86, in the normal session. Since then the console sources changed only in review comments and the version number; the linked shared units and the test areas did not change. |
| t4e10 V158ViewerDriver checks 15, 22, 27 (up to 9 in other runs); t4e6 ConfigSaveGuard G (4); v169ttreconview (13) | The same: the driver looks for a visible window. | All three areas were green on dfeef6e86 in the normal session (716, 642 and 15 pass). The viewer, the settings program, the rules editor, their linked units and the areas have not changed since, except three methods added to a shared interface unit, for the indexer only. |
| ps2509 paradox-exe | A program on the build machine uses the BDE; its state is machine-wide. | Passed once (72 pass, 1 skip) on module and suite sources equal to this commit. Two other runs of that night did not pass: PdxTests --make-blob ended with an access violation, and a later run hung. Both fell in the time when other BDE processes hung; the cause is not proven. 2.5 runs the same Paradox code as 2.4.0: the module, the five shared units it links and the host side differ only in removed review comments and the version text it reports. Module start, handshake and capabilities were run on this source (v220d01). Repeat it when the BDE is free, also after the release. |
| tests/pipemod/fixtures/paradox/run_pipemod_paradox.ps1 | Same. | On 2abe56a19: 47 pass, 2 fail, both because the runner did not expect the `field-meta` capability; 49 of 49 with the corrected expectation, which this commit has. Module sources since then: one review comment. One check of the later DLTester twin (module memory) was red once and has no explanation; the next run was 56 of 56. |

## Still red

| Area / runner | Class | Reason |
|---|---|---|
| Every test that starts a VCL program, in the normal session | ENV | Session atom table full (15,7xx of 16,384). In a private window station v170console, v210n49b, v210r19 and v220r20gui are green. |
| v210r21 (3 more), v210r22 (1 more) in the battery | LOAD | Parallel shards build the same dl-console.exe (F2039). Alone they build. |
| t4ds2 Phase2 R1, v220lsps01 T1 | LOAD | Pass alone in exe mode (410 and 26). R1 compares a log beside the engine that parallel shards append to; T1 waited too long for DelphiLSP. In the first battery t4e5 (2), t4ds1b (1) and t220psf22f (1) were red the same way; they were green in the freeze battery. |
| areareg | BYDESIGN | v220d01 is taken out of the parallel run and runs apart. |
| t170at (3) | PIN | As in 2.4. |
| t170a LintDisablePrunes, v171factspeed H1 | DESIGN | Timing ratios, as in 2.4. |
| T4fs19 and v169 YadfMirror | XTEAM | As in 2.4. |
| T4fs19 VscodeInstalled, run_vscode_extension_installed_guard | OWNER | The VS Code copy on the build machine is older than the deployed engine. |
| t220psfhelp ExeFreshness | BYDESIGN | dll-win64 holds the previous release until the deploy. |
| v169int T2PlainWriteIsReported | DESIGN | Red on 2.4.0 too. |
| parity P4 | DESIGN | 916 rows say `exe` for white-box tests that start no child (908 in 2.4). |
| run_reparse_libraries_guard (10 checks) | DESIGN | Guard and script are the same files as in 2.4.0. The guard expects the step order and the search estimate from before 2.1; area v171reparsea covers the new behaviour. 2.6: retire or correct it. |
| run_v152_PS5STDERR | DESIGN | Four calls in build_dltester.ps1 and fix-parity-rows.ps1, unchanged since 2.4.0; they matter under Windows PowerShell 5 only. |
| DLBatteryTests RealTreeList | DESIGN | The floor counts PowerShell runners that DLTester areas have replaced. |

## Known limits of the 2.5 facts

| What | Class | Next step |
|---|---|---|
| A routine whose only file work is ForceDirectories / CreateDir / DeleteFile / RenameFile next to a TPath path-text call lost its `touches file system` fact and the `g` flag (FPFIX25-6). It is NOT stored effect-free: 7 probe routines keep `?`, with and without the library. A rule that needs a proven write is silent there. | FIXED in 2.6 | KNOWN26: the SysUtils / Windows file writers are in the touch list, bare or qualified by their unit (extraction change). |
| A routine that lazily creates a unit-level object and then adds to it (RegisterChartQuestion) lost its `g` witness (PURITYMEMO25). Never stored effect-free: the write or call through the global receiver keeps `?`, also when every callee is proven. | DESIGN | 2.6: do not treat the creation as a memo when the same routine writes through the object. |
| The 8004 routines that lost `g` in library mode were sampled by class, not read one by one. | DESIGN | FPREMEAS25 output, INTFP26. |
| Object repository: PDF_SCAN-like BLOB columns typed TPicture while the units use TBytes: update-orm without --overwrite-edited refuses the hand regions and writes the others, so the unit is left half changed. | DESIGN | Set the column type first; 2.6: refuse the whole unit when a refused region belongs to a changed column. |
| Generated Save of a DATE or TIME column failed with FireDAC -338 (also in 2.4.0). FIXED in 2.5: the value is bound as text-free `.Value`. A column with a server default (`DEFAULT 'NOW'`) that the program never sets still sends the empty timestamp and is refused by Firebird, unless the unit is generated with `--timestamp-bind <Unit>.<Routine>`. | DESIGN | Use the switch; `--save` stores it in the repository. |
| `update-orm` on a hand-edited region 9 that binds timestamps through a routine refuses the region and leaves the unit unchanged. | BYDESIGN | The message names the switch to use. |
| `parse-errors=` on the index summary line can say 0 although the file has a syntax error nested deeper than 30 tree nodes (CollectParseErrors stops there). | FIXED in 2.6 | KNOWN26: the walk has no depth limit. |
| `@G := @X` on a unit-level variable or a field is recorded as a read, so a routine that only does this is stored as free of side effects. 2.4.0 does the same (checked with one probe unit on both engines; the plain write `GX := 1` beside it is right in both). | DESIGN | 2.6: record the address assignment as a write. |
| Generated Save (both save forms) of a NUMERIC / DECIMAL column of precision up to 9 fails with FireDAC -338: `.AsFMTBCD` on an ftCurrency parameter. NUMERIC(18,x), NUMERIC(38,x) and DECFLOAT work. | DESIGN | 2.6 ORMRESID26 / INTORM26: `.Value`; one test over all 31 column types. |
| Generated Save (both save forms) of a TIMESTAMP WITH TIME ZONE column and Load by such a key fail (-338, ftTimeStampOffset to ftTimeStamp). | DESIGN | Same 2.6 item. |
| Generated Save of a CHAR / VARCHAR CHARACTER SET OCTETS column fails in the legacy form, and Load by such a key in both forms (-338, `.AsString`); in the `current` form it saves without an error but the text read back is wrong. | DESIGN | Same 2.6 item. |
| Generated Save (both save forms) of a VARBINARY(n) column fails (-338, ftVarBytes to ftBytes in SetBytes). BINARY(n) works. | DESIGN | Same 2.6 item; SetBytes is the project's own routine. |
| A server unit whose KEY is NUMERIC, DECIMAL, DECFLOAT, INT128 (`.AsBCD`) or BINARY(n > 1) / VARBINARY (`.AsByte`) does not compile; Load by a BINARY(1) key typed Byte fails (-338, `.AsByte`). | DESIGN | Same 2.6 item. |
| `index --all` with two manifest sections that share one database is not reliable: with --rebuild the second section clears the rows of the first (--jobs 1), or is refused by the index lock (parallel, exit 1); with `dedupAgainst` inside the same database, files are evicted without a message. | DESIGN | Use one database per section, or index the sections one by one without --rebuild. Fixed in 2.6. |
| LspClient.pas is at the unit-too-large limit (2000 lines). | DESIGN | Split in 2.6. |
| The re-index hint after an ambiguity fix (AMBIGHINT25) has no registry entry and no --help line. | FIXED in 2.6 | KNOWN26: a help line on change-signature, a question on change-signature / create-overload / move-member. |
| `lint` and `lint-all` end with FATAL (exit 3) when another program holds an indexed member file open without read sharing. 2.4.0 does the same. | DESIGN | 2.6: skip the file with a warning. |
| `lint-all --fix --json --output FILE` ignores `--output` without a message. | DESIGN | 2.6. |
