# DLTester known issues at the 2.1 freeze

Full battery 2026-12-21 at 9f368dd9c (INT21h): 42,856 tests, 27 FAIL in one 12-shard run. 173 FAIL on the first run at
0cb3822f1 were fixed in 9f368dd9c. Each remaining red is listed with its date and reason. Areas re-run alone
(`-ShardJobs 1 -Include t170a,t4ds1b,t4ds2,v210r21,v210r22,v220d03,v171factspeed`): 796 tests, 1 FAIL (t170a).

| Date | Test | Reason | Owner / next step |
|---|---|---|---|
| 2026-12-21 | v210r21 Gui_* (6), v210r22 Confirm_* (6) | Each test builds dl-console itself; with 12 shards two builds of dl-console.dproj race and BRCC32's temporary .vrc vanishes. Green alone (20/20). | Battery: run these areas in one serial shard. |
| 2026-12-21 | t4ds1b EngineHeartbeatGuard E1/E2/E4, v171factspeed H1, v220d03 ConformanceHasNoFailure (C-CANCEL), t4ds2 InstalledLayoutV2Phase2 R1 | Load or timing under 12 shards (heartbeat samples, cancel arriving after 3000 rows, another process touching the real manifest). Green alone. | None while green alone. |
| 2026-12-21 | t170a LintDisablePrunes (ratio 0.255 / 0.43 against 0.25) | A timing ratio. It fails alone too, at high CPU. It is not proven a regression. | Re-run on an idle machine before 2.1 ships. |
| 2026-12-21 | t4fs7 DfmProperties151 C1 / C3 | After the 2.1 hook resolution, P151's triggers take the DFM-nav path. A corrupted dfm_properties row can no longer reach forms-csv. | The controls need a fixture row that still goes through ReadCaption / ReadActionRef. |
| 2026-12-21 | t4fs19 ReviewmarkerYadfMirror, v169 YadfMirror | The YADF vendor copy of src\lint\DRagLint.Lint.ReviewMarker.pas lives in YADF's own repo. | YADF to re-copy it (docs\CROSS-TEAM-BUGS.md). |
| 2026-12-21 | t4fs19 VscodeInstalled | This machine's installed VS Code private engine copy is 1.70.0-alpha. | Environment: reinstall the extension. |
| 2026-12-21 | t4fs19 LintConcurrent (Ignored) | Its PS runner tests\lint\run_lint_tests.ps1 was retired by PSF14 (ec220353e). As a result parity RepoP2Existence is red: its PARITY rows map to the ignored test. Dropping the rows trips P1, and dropping the labels trips P6, so they stay. | Re-point the area at the lint-tests DLTester twin, then P2 goes green. |
| 2026-12-21 | parity P4 RepoExeRowsHaveEvidence | Needs a full exe-mode battery (EngineMode exe). It has been red since 1.70. | Run the exe-mode battery at publish. |
| 2026-12-21 | t5as5 EnumValueRefsBindTest check 8 (run_callsite_kind_universe.ps1 PASS from the guard) | The guard starts the runner through pwsh and gets exit=64 with the pwsh usage text, so the runner never starts. Red alone as well (431 tests, 1 FAIL at lane v220-fixergate2). | Fix the guard's pwsh call (argument quoting); not a regression of 2.1. |
| 2026-12-21 | v210fixgate2 LocaleSinkTest.FormatInSinkIsFixed, RetryTest.OneBadFileIsLeftOut, RetryTest.OneBadFileJsonFlags (3) | Red in the FIXERGATE lane's full runs (hermetic engine, no drag-lint.json: "Running on defaults"; exit 1 where 0 was expected). Green when the area runs alone at lane v220-fixergate2 (v210fixgate2 + v220d07 + t5as5: 430 of 431 pass). Cause not isolated; load or engine-config dependent. | Re-run alone on an idle machine before 2.1 ships; if red again, root-cause the exit code. |
| 2026-12-21 | v220d07 GateTest.OwnUnitPreviewListsTheCreatedFile | Red in the FIXERGATE lane's full run ("Expected [0] but got [3]"); green alone at lane v220-fixergate2. Same class as the v210fixgate2 rows above. | Re-run alone on an idle machine before 2.1 ships. |
