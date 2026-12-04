# HANDOFF 2026-12-04 02:15 -- ENGINE: 1.65 READY, push + gh release are OWNER steps; 1.66 DTEST2m running

Supersedes HANDOFF-2026-12-04-engine-165-nogo-subfix-reparse.md. Session delphi-rag-lint-c4.
**ListAgents FIRST** (lanes survive /clear). Ledger: C:\TEMP\claude\lanes\v165\LEDGER.md (bottom = newest).
Status cron 60f141d9 (13,38 * * * *) is session-only -- re-create after /clear (same prompt as the ledger's 00:51 line describes).

## 1.65 state
- SUBFIX-165 merged (726206823): a '(' inside a subscript is not a cast head; resolver 1.65.1-alpha, resolve-only.
- 40 DBs re-resolved incrementally (C:\TEMP\draglint-reparse-165b, 40/40, pe=0). VS Code engine exe restored.
- ACCEPT2-165 = GO (C:\TEMP\claude\lanes\v165\ACCEPT2\VERDICT.md): subscript rows back, all 8 pairs PASS.
- WEBSITE review fixed: dev path + lane ids out of help text / entries / wiki (520b56035), cli-reference regen (6c55edcee).
- Packed: C:\TEMP\rel-1.65.0-alpha\ (win32/win64 zips, drag-lint-1.6.16.vsix); installer
  installer\Output\drag-lint-setup-1.65.0-alpha.exe; notes C:\TEMP\rel-1.65.0-alpha-notes\release-notes-1.65.0-alpha.md.
- docs-sync + feature-registry guards PASS. Tag v1.65.0-alpha on 6c55edcee LOCAL only.
- **BLOCKED**: git push / gh release refused in autonomous mode (never push). Owner commands:
  C:\TEMP\rel-1.65.0-alpha-notes\OWNER-RELEASE-STEPS.txt.

## NEXT (in order)
1. ListAgents; re-create status cron. If owner ran the release steps (`git rev-list --count origin/main..main` = 0,
   `gh release view v1.65.0-alpha`): notify www-1a (release link; publish needs owner's direct go there; 9+3 WWW leaves
   regenerated after its review), orm3-a0 (no update-orm --apply on live ORM3 before 1.66), convrules-editor-be (re-pin).
2. DTEST2m DONE (10256d74d, 17 twins). DTEST2n RUNNING (sonnet, lane/v166-dtest2n, area t2n1, brief C:\TEMP\claude\lanes\v166\DTEST2n\BRIEF.md, runners 101-120) -> on hand-back log
   it; next slice = chunk f runners 121+ after run_v160_FRREAD_cli in C:\TEMP\claude\lanes\v166\DTEST2\SLICES.md (copy BRIEF.md pattern).
3. INT-166 RUNNING since 02:55 (lane/v166-int, wt C:\TEMP\claude\lanes\v166\INT\wt, dtest2c..2m; 2n merges after). Owner said 02:55 "Publish it" -- push still blocked while autonomous is armed. notes in HANDOFF-2026-12-04-engine-165-nogo-subfix-reparse.md "1.66 lanes"; plus
   DTEST2l: 'run end swept N leftover temp' grows with twins (TC4Fx.Free leaves work folder?).
4. 1.66 follow-ups: self lint-all 3 errors (FieldRepo.OrmGen.pas:601 doc-param x2, ChartsTests.CoreTraceShim.pas:459).

## Gotchas
- pack-lint-release.ps1: run under **pwsh** (PS5.1 from pwsh fails Get-AuthenticodeSignature); it DELETES
  C:\TEMP\rel-<ver>\ first -- keep notes/logs outside; it refuses when featuregen pages are stale, and cli-reference
  comes from the DEPLOYED exe's --help (rebuild + deploy before `featuregen build --all`).
- `Start-Process -PassThru` ExitCode is empty unless the handle is held -- verify from logs.
- PowerShell `@(@(a,b))` unrolls to `@(a,b)`: use `,@(a,b)` for single-pair lists (corrupted 3 files once; restored from HEAD).
- Main-tree dirty files (drag-lint.delphilsp.json, drag-lint.dsv, dll-win*\drag-lint.json) belong to other teams.
