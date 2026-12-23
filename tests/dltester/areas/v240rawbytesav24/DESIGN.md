# RAWBYTESAV24 -- DESIGN (2026-12-22, diagnosis on engine 2.3.0, no compiler)

Two separate defects. They were reported as one because both show in the same stderr.

## Workaround (works now on the 2.3.0 engine)

    --disable side-effect-in-short-circuit

Proven: SERVER (MicroniteMW1Service + Win64 library, --enable <194 OFF ids> --disable side-effect-in-short-circuit)
finished with 24448 findings over 227 rules. CLIENT: see NOTES.md / ledger. The 4 "CheckRawBytes skipped" lines stay.
They do not stop the run. They do lose all TXT-lane findings (control-char, bidi, invisible-char, todo-comment,
file-header, hardcoded-string) for those files. FPMEAS should count those 4-6 files as "TXT not measured".

## Defect A (FATAL): side-effect-in-short-circuit, null node into tree-sitter. Cause CERTAIN, reproduced

* Symptom: `FATAL: EAccessViolation ... 'tree-sitter.DLL' (offset 7AED). Read of address 0000000000000008`, exit 3, empty stdout.
* Mechanism: `ts_node_child_by_field_name(self, ...)` first reads `self.tree->language`. TSTree is `{Subtree root; const TSLanguage *language}`,
  so language sits at +8. On a null TSNode (tree = nil) that is a read of 0x8. `TTSNodeHelper.ChildByField`
  (third_party\delphi-tree-sitter\TreeSitter.pas:1514-1540) passes a null node straight to the DLL.
* Site: `TMemoChainJudge.BodyIsMemo` (src\lint\DRagLint.Lint.EffectRules.pas:1092, 2.3 MEMOEX23, which is why 2.3 regressed):
  `FindDefProcAt(PF.Tree.RootNode, ASym.ImplStartLine - 1).ChildByField('body')`. FindDefProcAt answers Default(TTSNode)
  when no defProc starts on the stored row. Every other FindDefProcAt caller checks IsNull first, for example IsLazyInitGetter:934.
  The judge runs for EVERY state-only routine in the store (CalleeIsDeliberate, line 795, before the
  AcceptCallSite file filter). So `lint <any file>` crashes too, whatever file it is given.
* Trigger, reproduced with the fixture: the source changed after indexing, so ImplStartLine no longer starts a routine. FPMEAS lints
  frozen DB copies against the LIVE C:\Projects\DB\ORM3 tree, so every changed ORM3 unit is a trigger. A parse that
  differs between index and lint (preprocessor branch, ERROR recovery) is a second possible trigger (not shown).
* Minimal repro (scratch\fx_A1 / tests\fixtures\v240\rawbytesav24\uSCStale.pas): `index <dir>`, insert 2 blank lines after
  `implementation`, then `lint uSCStale.pas --db <db> --rule side-effect-in-short-circuit` -> the same FATAL (offset 7AED, 0x8).
  The fresh index gives exit 1 with 1 finding (positive control).
* Why it is not caught: project rules (TProjectLintRules.Run, ProjectRules.pas:5692-5713) have no per-rule try/except.
  The v151 lanes have one (Dispatch.pas LaneFailed). So one AV in one project rule ends the whole lint-all at the CLI's top-level FATAL handler.

## Defect B (non-fatal): TXT lane, empty uses piece. Cause CERTAIN by code reading plus a repro

* Symptom: `v151 lane TXT: CheckRawBytes skipped for X (EAccessViolation ... drag-lint.exe offset 54E74. Read of address 0)`.
* Site: `UsedUnitNames` (src\lint\v151\DRagLint.V151.TXT.Support.pas:682-683, 2.3 HARDSTR23):
  `Names.Add(Trim(Part).Split([' '])[0].Trim)`. An empty piece gives Split = [], and `[0]` of a nil dynamic array reads address 0
  (range checks are off).
* Trigger: a commented-out unit in a leading-comma uses list (STATS.PAS line 6: `MSCTYPES // Basics,` then `, WinAPI.Windows`).
  The piece between the two commas is empty. All 4 files have one (scan in NOTES). Reached only when hardcoded-string is
  wanted. ORM3 CLIENT's drag-lint-lint.json enables it, which is why the skip shows even without --enable.
* Repro: tests\fixtures\v240\rawbytesav24\uTxtUses.pas, `lint uTxtUses.pas --rule hardcoded-string` -> skip line, `[]`.

## Fix plan (after "Delphi back")

1. TreeSitter.pas `TTSNodeHelper.ChildByField` (both overloads): `if IsNull then Exit(Default(TTSNode))`. This is the
   defensive floor for all ~180 rule callers. Also check NodeType / Parent / NamedChild on a null node (ts_node_type reads id^ = read of 0).
   Guard whichever of them do not already guard.
2. EffectRules.pas BodyIsMemo: `var Proc:= FindDefProcAt(..); if Proc.IsNull then Exit;` (answer False, which is sound: it is not proven a memo).
   Same pattern at IsMemoRoutine:972 for symmetry (IsLazyInitGetter already guards it today).
3. TXT.Support UsedUnitNames: `var W:= Trim(Part).Split([' ']); if Length(W) > 0 then Names.Add(W[0].Trim);`.
4. ProjectRules.Run: wrap each Collect* call of the purity block, and the other project-rule calls, in try/except. On an
   exception write `project rule <id> skipped (<E.ClassName>: <msg>)` to stderr (the LaneFailed wording) and continue.
   One rule's crash must never cost the whole run. Exit code: keep the findings exit. The skip line is the signal.
   (Optional, owner call: add the stale-index note to lint-all --json stderr.)

## RED tests (written, not built: tests\dltester\areas\v240rawbytesav24\DLT.V240rawbytesav24.Guards.pas)

* g1 `Default(TTSNode).ChildByField('body').IsNull`. RED = AV in tree-sitter.dll.
* g2 `TxtScanText(uTxtUses.pas, AWantHard=True)` gives 1 hardcoded-string finding at line 20. RED = AV in UsedUnitNames.
* g3 index, shift the lines, `lint --rule side-effect-in-short-circuit`: no FATAL, exit <> 3, a JSON array. RED = exit 3 + FATAL.
* g3c positive control: fresh index, the rule reports uSCStale.TFoo.Bump (green on 2.3.0 already, must stay green).
* Item 4 (isolation) has no direct RED without a fault-injection seam. Optional seam: env DRAGLINT_TEST_FAULT_RULE=<id>
  raises inside that rule's wrapper. Only if INT accepts a test seam. Otherwise g3 covers the real path.
* The DLTester area line (`v240rawbytesav24`) must be added to a DLTesterN.dpr by INT.

## Extraction

No. Lint-side only (rule code, TXT scan, tree-sitter wrapper). Nothing emitted by the indexer changes:
no DRAGLINT_EXTRACTOR_VERSION bump, no re-parse. Note: TreeSitter.pas is also used by the indexer. The null guard
only changes behaviour where the old code would have crashed, so the extraction output is identical.
