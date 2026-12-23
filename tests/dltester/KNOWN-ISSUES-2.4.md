# DLTester known issues at the 2.4 freeze (DRAFT -- KNOWN24, wave 0-D)

Input: KNOWN-ISSUES-2.3.md at v2.3.0 (full battery 2026-12-21 / INT23F 2026-12-22: 44,191 tests, 27 fail, 133 skip).
This file was drafted without a compiler and checked on 2026-12-22 (t4fs7 only; the other areas were not re-run by KNOWN24): every row below carries a class and a next step; the dates and counts
are replaced by the 2.4 freeze battery (INT-final) -- a row still red there keeps its line, a row green there moves to
"Fixed in 2.4". Nothing is skipped silently: a skipped check stays listed with the reason the skip is by design.

Classes: ENV = machine / environment; LOAD = load or timing under -ShardJobs 8 (green alone); XTEAM = another team's file;
PIN = a pinned fixture that drifted; DESIGN = a code or fixture decision is needed; BYDESIGN = red / skipped on purpose;
OWNER = a step only the owner can do.

## Fixed in 2.4 (KNOWN24, 2026-12-22: DLTester1 built on RAD Studio 13.2, t4fs7 run with the 2.3 engine)

| Area | Was | Fix |
|---|---|---|
| t4fs7 DfmProperties151 C1 / C3 | Red since 2.1: after the 2.1 hook resolution (STORE-REQ, indirect_edges) the index explains every Main -> Help pair, so AddTextEdges skips the text edge (From -> To already covered) and the caption read by CaptionForHandler never reaches the csv; "How to open" / "Click" come from the .dfm nav tree (dfm_nav). | Fixture rows that still reach the readers: the new Host form (uP151Host, uP151Late, uP151Late2, uP151LateA / B / LateHooks) launches Late / Late2 through hooks whose target name is declared in two units, so (observed on the 2.3 engine; the duplicate name is the probable cause, not proven) the index leaves the pair unresolved and forms-csv emits a text-scan edge ("found by: text scan") whose caption is ReadCaption's (C1: Caption 'Late &route') and whose action caption is ReadActionRef + ReadCaption (C3: Action actLate2 -> actLate3). Verified with the 2.3 engine on a scratch copy: corrupted Caption / Action row -> ON csv differs from OFF csv (the control fires); uncorrupted ON == OFF. DLTester run (t4fs7, 2.3 engine copy): RED with the v2.3.0 test + fixture = 382 pass / 2 fail (C1 and C3, changed=1); GREEN with this change = 384 / 384, skip 0. |

## Still red / skipped at 2.3, classified

| Test | Class | Next step (owner) |
|---|---|---|
| t170at FieldrepoOrmgenRun upgrade (03), new / old program (08, 14) | PIN | Same red with the 2.2.0 engine: the ORM generator output drifted from the legacy upgrade fixture (iEMPTYFIX / iORMFIX / iPLAINFIX). ORM generator owner: re-pin the fixture or fix the generator; ORMGEN24 owns it in 2.4. |
| t4ds2 InstalledLayoutV2Phase2 R1, t170a LintDisablePrunes, v171factspeed H1 | LOAD | Re-run alone (`run_dltester.ps1 -Categories <cat>` without -ShardJobs) at the freeze; if still red alone, reclassify DESIGN and open a row. |
| t4fs19 ReviewmarkerYadfMirror, v169allowfix YadfMirror | XTEAM | YADF re-copies DRagLint.Lint.ReviewMarker.pas into its vendor folder (docs\CROSS-TEAM-BUGS.md); YADF2SPEC24 carries the message. Keep red until YADF confirms. |
| t4fs19 VscodeInstalled, LintConcurrent | ENV | VscodeInstalled: the old VS Code private engine copy on the test box; OWNER step: delete the stale copy under the VS Code extension folder, re-run. LintConcurrent: LOAD, re-run alone. |
| parity P1 (RCG1 labels) | PIN | Label drift between the PS runner and the Delphi twin; PS-parity rows (INTPS24) re-pin the label list. |
| parity P4 / P5 (t220psf22a2 V158RcFreshHold names pwsh.exe) | DESIGN | P5PWSH24 (queued as P5PWSH23): the check names the shell by image; make it shell-agnostic. |
| v169int ShutdownSeen | BYDESIGN | Source shape; the 2.1.0 engine is silent too. Keep listed; no fix planned. |
| ExeFreshness dll-win64 | BYDESIGN | The battery runs with -KeepDeployedExe / -NoStage: the worktree's deployed exe is not the fresh build. At the freeze battery run WITHOUT those switches once (OWNER-free, controller step) so the check passes for the right reason. |
| t4e2 Fbconn / RgB, t4fs9, t4e10, t4e1, t3s3, parity Repo | ENV | Embedded Firebird environment class (KNOWN-ISSUES-2.2). Next step: confirm the embedded client DLL + security db on the test box; OWNER step if missing. |
| v210r19 SettingsGui (4), v170 ConsoleGui Gui_WriteConfirmedRuns, t4ds1b EngineHeartbeat E2/E4, t4ds2 R1 | LOAD | File in use (Code 32) / cancelled in 0.1 s under 8 shards; green alone. Re-run alone at publish. |
| v220lsps8 OnSave T9 / T10, t3s8 T2 scoped == whole | DESIGN | Intermittent didSave probe order / timing (also red with the INT23D engine). LSP owner: wait on the didSave notification instead of a fixed sleep; until then re-run twice. |
| Preprocessor oracle absent | BYDESIGN | DRAGLINT_PP_ORACLE points at the sibling grammar repo, not vendored (owner ruling 2026-12-22); the oracle checks report 'oracle absent' and do NOT count as passes. Contributors: INSTALL.md section. |
| CASTCRACK23 own-cracker skip has no fixture | DESIGN | Needs a store; tests\lint runs without one. Fixture dropped, code kept. CASTFN24 adds the with-store fixture. |
| Publish ACCEPT ORM3 CLIENT log control ('project DragLint-DLTester is in only one log') | ENV | DLTester1.sqlite re-indexed as Win64 by another run between re-parses, so it moved platform group; tables PASS. Next step: index DLTester1 once per platform in a fixed order before the re-parse (controller step in the publish recipe). |

## Not re-run, carried

The rest of the 180 full-run reds of 2026-12-21 that INT23E did not re-run were closed by the INT23F full run (27 fail);
the 2.4 freeze battery replaces this list. Rows above marked LOAD are expected green alone; if any is red alone it is
promoted to DESIGN here, never dropped.
