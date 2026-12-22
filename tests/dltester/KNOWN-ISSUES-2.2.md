# DLTester known issues at the 2.2 freeze

Full battery 2026-12-21 at 9e40036ac (INT22, -ShardJobs 8, CPU at 98 %): 42,743 pass, 557 fail, 185 skip, 41 red shards.
INT22B fixed the 2.2 regressions on lane/v220-int2 (a41c499b1, 831b81b4b and after) and re-ran every red and every
touched area alone. What is still red is listed here with its date and reason.

| Date | Test | Reason | Owner / next step |
|---|---|---|---|
| 2026-12-21 | t4ds2 InstalledLayoutV2Phase2 R1, t170a LintDisablePrunes (10), v171factspeed H1 | Load or timing under 8+ parallel shards; green alone in 2.1 (KNOWN-ISSUES-2.1). | Re-run alone at publish. |
| 2026-12-21 | t4fs7 DfmProperties151 C1 / C3 | As in 2.1: P151's triggers take the DFM-nav path; a corrupted dfm_properties row no longer reaches forms-csv. | The controls need a fixture row that still reaches it. |
| 2026-12-21 | t4fs19 ReviewmarkerYadfMirror, v169allowfix YadfMirror | The YADF vendor copy of src\lint\DRagLint.Lint.ReviewMarker.pas lives in YADF's repo. | YADF re-copies it (docs\CROSS-TEAM-BUGS.md). |
| 2026-12-21 | t4fs19 VscodeInstalled | This machine's installed VS Code private engine copy is old. | Environment: reinstall the extension. |
| 2026-12-21 | t4fs19 LintConcurrent (Ignored), parity RepoP2Existence | Its PS runner was retired by PSF14; the PARITY rows map to the ignored test. | Retire the area or re-point it at the twin (2.3). |
| 2026-12-21 | parity P4 RepoExeRowsHaveEvidence | Needs a full exe-mode battery (EngineMode exe); red since 1.70. | Run the exe-mode battery at publish. |
| 2026-12-21 | parity P5 RepoTwinsAreFree | areas\t220psf22a2\DLT.T220psf22a2.V158RcFreshHold.pas (and 2 more lines) still spawn pwsh.exe: the PSF22A2 twin runs the engine-hold helper script. | 2.3 tail: native hold helper in the twin. |
| 2026-12-21 | v169int ShutdownSeen T2PlainWriteIsReported | thread-writes-global-unlocked is silent on the planted plain `GShutdownSeen:= 1` in the 2.2 src\lsp\DRagLint.LSP.Proxy.pas. NOT an engine regression (INT22C): the 2.1.0 engine (6ef63187f) is silent on the same 2.2 source too, and the 2.2 engine fires on the 2.1 copy of the unit; LSPS8 reshaped TPumpThread.Execute -> PumpFramed -> DrainFramed (GChildLock section, facts worker) into a shape neither engine follows (dropping the GChildLock section alone does not bring it back). | ENGINE, 2.3: find which shape of the 2.2 pump the thread-reach walk loses (a false negative on real code); INBOX lead filed by the controller. |
| 2026-12-21 | t4e2 FieldrepoFbconn (04), t4e2 V165RgB (04-06) | Environment, not LSPLINT (INT22C): with the twin's scratch embedded Firebird, Firebird's own isql.exe fails `CREATE DATABASE` ("Timeout when waiting callback from other process"; with a private FIREBIRD_LOCK: "Wrong file for memory mapping ... already mapped C:\ProgramData\firebird\fb13_user_mapping") and leaves a 0-byte scratch.fdb, so the exes hit "I/O error during ReadFile". No drag-lint code runs before the failure. C:\ProgramData\firebird\fb13_user_mapping was last written 2026-12-20 08:47:31 = start time of the long-running MCPFirebird.exe (pid 53972), the likely holder of the user-mapping IPC that no longer answers. | Owner/environment: restart MCPFirebird (or reboot), then re-run t4e2 alone. 2.3: FbScratch should refuse a 0-byte scratch.fdb and print isql's message. |
| 2026-12-21 | PUBLISH220 full run (e0780b5f0, 8 shards): t4fs9 RepoCliBackup (51, "Path is empty"), t4as5 V155Bkname (22), t4e10 PipemodFb / RgFibConsumer / Orm167T11 (22), t4e1 Fieldrepo* + V163RgModelFacts8 (5), t3s3 Enumcand E1-D* (7), parity Repo (1) | Same environment as the t4e2 row: every one creates or opens a scratch embedded Firebird database (isql CREATE DATABASE / FireDAC "I/O error during ReadFile" on a 0-byte .fdb). Green in the 2.1.0 run; no drag-lint code runs before the failing step. Owner step: restart MCPFirebird (or reboot), re-run these shards. |
| 2026-12-21 | PUBLISH220 full run: t4ds1b EngineHeartbeatGuard E2 (3), t2e2 ExceptionClassNaming (1), v210r21 / v210r22 (6 + 6) | Load under 8 shards: all four shards GREEN re-run alone (943 tests, only the known t4fs7 C1/C3 red). |

Ratchets re-pinned in 2.2 (debt recorded, not hidden): t4gs3 run-flag gap 99 -> 102 cells / 23 -> 26 verbs, and
v210r22 help-gaps.txt +54 lines (2.2 parameters without help text: typefacts, lsp-stats, datamodule split, repo
read-origins, document --describe-in-remarks, --dl-only). 2.3 tail: write the help texts and ratchet both back.
