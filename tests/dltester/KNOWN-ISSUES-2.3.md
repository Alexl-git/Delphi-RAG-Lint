# DLTester known issues at the 2.3 freeze

Full battery 2026-12-21 at b617f3caa (INT23D, -ShardJobs 8, exe mode): 44,021 tests, 43,659 pass, 180 fail, 182 skip.
INT23F full battery 2026-12-22 at 8de2f5c80 (PLAN-232 union + TAINTREG23): 44,191 tests, 44,031 pass, 27 fail, 133 skip; LSPEDGE23 merged after it (87d8a2ee2): lsp / typefacts areas + t4cs5 455/455.
INT23E (2026-12-22) re-ran every red area of that run sharded by category (`run_dltester.ps1 -Categories`, exe mode)
at 53b0da4c2..HEAD, after the v231 merges (PLUGINSHELL23, LSPS8T, DOCP3A, CYCRUN23, RENAMELIB23), and fixed what was
a 2.3 defect or a stale pin. What is still red is listed here with its date and reason.

## Fixed by INT23E (no longer red)

| Area | Was | Fix |
|---|---|---|
| t170ai (x9), t4e7 (x4) | `cycles --fix --apply` refused; "no cycle after a re-index" failed | 2.3 indexes one more conditional library copy (System.Internal.ExcUtils), which forms a copy-only cycle with System.SysUtils. `cycles --fix` now gets the project's groups only; `cycles` prints "No circular unit dependencies found." when no project group is left (copy groups still follow under their heading). t170ai PartAll count regex takes the 2.2 CYCTAG copy suffix. |
| v230sha2x23 S1 | positive control 0 in exe mode | The test reads in-process counters; it now runs the engine in process (RunInProc). |
| v210r22 HelpGuard | 3 new params without help text | `document --library-db`, `lsp-stats --library-db`, `typefacts --sites-file` added to help-gaps.txt (same 2.3-tail practice as INT22B's +54). |
| t4e2 FeaturegenTests | Help.FrozenBannerPreserved | The 2.3 `document` help line (`--library-db` accepted and ignored) re-frozen in help-verb-reference-1.33.0.txt. |
| t4cs5 resolver guard (after RTLFACTS23) | PurityStage is resolve surface; hash 80d12234 -> 951e1a7c | Hash-only re-pin in the same unreleased 2.3.0 resolver (resolver-version.baseline history line). t4cs5 275/275, callresolve 1170, t4cs2, t4cs4, v231rtlfacts23, v230puritywit, v230tsfacts23 green. |
| T4fs18 ExtrResolve r2 (INT23F) | resolve-only without a library lost the with-bound `ExtrLibClasses.TStringList.Add` (13 -> 12) | `BareCallInNearScopes` undecided arm (XRES23G) now calls `KeepStoredExternal`; resolver + extractor baselines hash-only re-pinned in unreleased 2.3.0. |
| t2g1, t4as5, t4gs3, t220psfhelp, t170l, t4fs4, v1691mergeproxy, v170proxytwins2, v210r21, v220d01, v220lsps01, v220lsps1t, v220lsps8, v230repoanchor23, v230tfsites23, t4e6 | red in the full run | Green on re-run (INT23D tail fixes ea1bf871f, stub + switch prepared, load). |

## Still red

| Date | Test | Reason | Owner / next step |
|---|---|---|---|
| 2026-12-22 | t170at FieldrepoOrmgenRun upgrade (03), new / old program passes (08, 14) | Not a 2.3 regression: the same checks fail with the deployed 2.2.0 engine (plus S6 there). ORM generator output drifted from the legacy upgrade fixture (iEMPTYFIX / iORMFIX / iPLAINFIX byte diff, one program check). | ORM generator owner: re-pin the fixture or fix the generator. |
| 2026-12-21 | t4ds2 InstalledLayoutV2Phase2 R1, t170a LintDisablePrunes, v171factspeed H1 | Load / timing under 8 shards (as KNOWN-ISSUES-2.1/2.2). | Re-run alone at publish. |
| 2026-12-21 | t4fs7 DfmProperties151 C1 / C3 | As in 2.1 / 2.2: the corrupted dfm_properties row no longer reaches forms-csv. | A fixture row that still reaches it. |
| 2026-12-21 | t4fs19 ReviewmarkerYadfMirror, v169allowfix YadfMirror | YADF's vendor copy of DRagLint.Lint.ReviewMarker.pas lives in YADF's repo. | YADF re-copies it (docs\CROSS-TEAM-BUGS.md). |
| 2026-12-21 | t4fs19 VscodeInstalled, LintConcurrent | Machine environment (old VS Code private engine copy; load). | Environment. |
| 2026-12-21 | parity P1 (RCG1 labels), P4 / P5 (t220psf22a2 V158RcFreshHold names pwsh.exe) | P1 label drift; P5 queued as P5PWSH23. | P5PWSH23 / PLAN-232. |
| 2026-12-21 | v169int ShutdownSeen | As in 2.2: source shape, the 2.1.0 engine is silent too. | none |
| 2026-12-21 | ExeFreshness dll-win64 | Battery prepared with -KeepDeployedExe / -NoStage: the worktree's deployed exe is not the fresh build by design. | none |
| 2026-12-21 | t4e2 Fbconn / RgB, t4fs9, t4e10, t4e1, t3s3, parity Repo | Embedded Firebird environment class (KNOWN-ISSUES-2.2). | Environment. |

Not re-run by INT23E: the rest of the 180 full-run reds outside the areas above. The next full battery at the freeze
tip replaces this list.
| 2026-12-22 | v210r19 SettingsGui (4), v170 ConsoleGui Gui_WriteConfirmedRuns, t4ds1b EngineHeartbeat E2/E4, t4ds2 R1 | GUI / load class under 8 shards (file in use, Code 32; cancelled in 0.1 s); green in earlier runs. | Re-run alone at publish. |
| 2026-12-22 | v220lsps8 OnSave T9 / T10, t3s8 T2 scoped == whole | Intermittent: red in one full run, green in the next (INT23F); lsps8 also red with the INT23D engine. | LSP owner: order / timing of the didSave probe. |
| 2026-12-22 | Preprocessor oracle absent | DRAGLINT_PP_ORACLE points at the sibling grammar repo (tree-sitter-delphi13\preprocessor); it is not vendored (owner ruling 2026-12-22). Without it the oracle checks report 'oracle absent'. | Contributors: see INSTALL.md 'the preprocessor oracle is absent'. |
| 2026-12-22 | CASTCRACK23 own-cracker skip has no fixture | The skip needs a store; the tests\lint suite runs without one (fires 12/13/14), and with --db the TPlain control is silent too. Fixture dropped, code kept. | CASTFN23 (unsafe-typecast-without-is with a store). |
| 2026-12-22 | Publish ACCEPT, ORM3 CLIENT pair, section 2: 'project DragLint-DLTester is in only one log' | The re-parse groups a project by the platform stamped in its DB; DLTester1.sqlite was re-indexed as Win64 by another run between the 2.2 re-parse and the 2.3 one, so it moved from projects-win32 (17 -> 16) to projects-win64 (24 -> 25) and was indexed there (4318 files, exit 0). Table section of the pair: PASS, 0 unexplained rows. Not DECLARED-related, not a CLIENT change. | Environment (log control only). |
