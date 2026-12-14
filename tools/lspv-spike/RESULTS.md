# LSPV-SPIKE results (1.69, lane LSPV-GDK, 2026-12-14) -- ENGINE verdict (OQ13)

For docs\INBOX-delphilsp-verification-and-refactoring.md (untracked in main; INT / ENGINE appends this section there).

Spike: `tools\lspv-spike\` (NOT shipped; `build-lspv-spike.bat` -> `Win64\LspvSpike.exe`). One DelphiLSP session per
run (bin64\DelphiLSP.exe, Delphi 13): didOpen the unit, wait for `textDocument/publishDiagnostics`, didChange the
edited text (the file on disk is never written), report the errors the edit INTRODUCED (multiset by code + message,
position ignored). `--also <dependant.pas;...>` opens dependants and re-sends them after the edit. The pure half
`LspvSpike.Diag.pas` is tested in DLTester area v169lspvgdk (7 tests). `TLspVerifyClient.OnNotification` (new, in the
shipped unit) delivers the notifications. Idea 1 (verify-index) shipped in 1.53 (2cb85b681).

Data (16 runs, one cold DelphiLSP each; "open" = didOpen to last publish, "edit" = didChange to publish):

| case | edit | expected | verdict | new errors | open ms | edit ms |
|---|---|---|---|---|---|---|
| demo-open | none (2-unit console project) | 0 errors | opened, 0 errors | - | 1796 | - |
| ai-undeclared | typo in a variable | breaks | breaks | E2003 | 1641 | 547 |
| ai-types | string assigned to an Integer result | breaks | breaks | E2010 | 1688 | 563 |
| ai-signature | implementation header gains a parameter | breaks | breaks | E2267 + 1 | 1671 | 547 |
| ai-benign-rename | local renamed consistently | clean | clean | 0 | 1938 | 547 |
| fixer-10-edits | `lint --fix --apply --no-compile-gate`: 10 edits, 6 rules (static methods, raise, inherited, ...) | clean | clean | 0 | 1640 | 625 |
| real-open | DRagLint.Query.TextNodes.pas in drag-lint.dproj (1,100+ units) | 0 errors | opened, 0 errors | - | 5984 | - |
| real-undeclared | typo in a parameter use | breaks | breaks | E2003 x2 | 5610 | 657 |
| real-types | string assigned to an Integer field | breaks | breaks | E2010 | 6562 | 625 |
| real-benign | comment-only edit | clean | clean | 0 | 5235 | 657 |
| cross-sig-demo | Twice gains a parameter (both headers); caller in the .dpr, opened with --also | breaks | **clean (WRONG)** | 0 | 1828 | 563 |
| cross-sig-real | LoadGraphTextNodes gains a parameter; caller DRagLint.CLI.Graph.pas via --also | breaks | **clean (WRONG)** | 0 | 5234 | 609 |
| cross-control-real | comment-only edit, --also CLI.Graph | clean | clean | 0 | 5375 | 641 |
| cross-sig-demo + re-send | same, dependants re-sent (didChange, same text, version 2) | breaks | breaks | E2035 in the .dpr | 1671 | 547 |
| cross-sig-real + re-send | same | breaks | breaks | E2010 in CLI.Graph.pas:125 | 5781 | 656 |
| cross-control-real + re-send | same | clean | clean | 0 | 6000 | 656 |

## Findings

* In-file verdicts: 10 of 10 right. An edit is judged in 0.55-0.66 s once the session is warm; a cold session needs
  1.6-1.9 s (2 units) to 5.2-6.6 s (drag-lint, 1,100+ units) before the first answer. Comparison: the
  `lint --fix --apply` compile gate runs msbuild; DelphiLSP is the faster gate for one unit.
* DelphiLSP re-checks ONLY the document that changed. A caller in another open unit is NOT re-published after the
  edit (also_republished=0): without help the verifier calls a signature break "clean" (2 wrong of 2). Re-sending each
  dependant (didChange, unchanged text) makes DelphiLSP check it against the EDITED in-memory unit: 3 of 3 right.
  Which dependants to re-send is exactly what drag-lint answers (find-callers / impact) and DelphiLSP cannot: the
  combination is the unique part (idea 2).

## ENGINE verdict

* Idea 4 (compile check after an AI edit): GO for 1.70 -- a `verify-edit` verb or an LSP-proxy step: a warm DelphiLSP
  session, didChange the edited unit, re-send its drag-lint dependants (find-callers on every changed routine name,
  capped), report new errors beside the post-edit lint findings. Machines without DelphiLSP keep today's behaviour.
* Idea 2 (type-checked rename / fixer verifier): GO, same mechanism -- verify a rename_symbol / `lint --fix` change set
  in memory before it is written (every touched unit changed + its dependants re-sent); the msbuild gate stays the
  fallback. Shared with the converter (owner's refactoring track).
* Ideas 3 (type + schema rules) and 5 (richer hover): NOT measured here (they need per-expression type queries, not
  diagnostics) -- DEFER to a later spike; no data either way.
* Limits seen: a cold start of 5-7 s on a large project; one DelphiLSP per project configuration; dependants must be
  named by drag-lint (an unindexed caller is not re-checked).

Reproduce: the lane's scratch\lspv (demo project, edit variants, LspvDemo.delphilsp.json made from
src\cli\drag-lint.delphilsp.json with the project swapped) and `LspvSpike.exe --config <json> --file <unit>
--after <edited> [--also <dependants>]`.
