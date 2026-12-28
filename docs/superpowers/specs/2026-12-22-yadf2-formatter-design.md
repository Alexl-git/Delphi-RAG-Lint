# YADF2 + the drag-lint formatter front -- design spec

Date: 2026-12-22. Lane YADF2SPEC24 (PLAN-240 row YADF2SPEC24, section 7). Status: DRAFT for owner review.
Implementation is PARKED (owner 2026-12-22): after 2.6, target release 2.7. This document and the PLAN-240
section 7.2 lane plan are the only artefacts made now. No code.

Sources: `C:\TEMP\YADF2-FEASIBILITY.html` (the study, 2026-12-21; its VERIFIED / INFERRED labels are kept here),
PLAN-240 section 7.0 (lexer answer) and 7.2 (lanes A0..A24). Facts re-checked by this lane are marked
"(checked 2026-12-22)".

Owner rulings already taken (not open):

* R1 -- keep YADF's lexer: it is the token source and the token-equality oracle.
* R2 -- tree-sitter sits beside it to locate and to validate (and, optionally, to feed per-token roles).
* R3 -- implementation after 2.6, target 2.7.

---

## 1. Goals / non-goals

### Goals

1. **Format one method** (or a line range) of a Delphi unit from any IDE D5..D13, from the CLI, from VS Code and
   through drag-lint, with the same output a whole-unit YADF format would give that method.
2. **Two deliverables:**
   * `YADF2.exe` -- Delphi 13, the whole formatter engine (YADF's, reused), the tree-sitter locator, splice and
     guards, every front-end protocol.
   * a **thin IDE BPL** per IDE version D5..D13 -- about 5 units, no engine linked, reads the buffer, calls the
     exe, applies ONE undoable edit or shows the decline reason.
3. **Never corrupt code.** Every edit passes the token-equality guard, the region guard, the ERROR-count guard and
   the idempotence check; anything doubtful is DECLINE(reason) and the buffer stays as it was.
4. **Parity with YADF 1.x by construction** for whole-unit output (same engine, same ~170 golden fixtures).
5. Work on **unsaved buffers** (today's `drag-lint format` refuses them).

### Non-goals

* **No parser rewrite.** YADF has no parser to replace: lexer + ParseGroups + ~30 line passes. Re-deriving
  Layout B-E on tree-sitter nodes (450-700 agent-h, parity-limited) is rejected (PLAN-240 7.0).
* **drag-lint is a client, not the host.** The engine is not linked into drag-lint.exe (64.5 MB, own cadence);
  drag-lint's `format` verb, its MCP tools and its VS Code extension call `YADF2.exe`.
* No formatter rule changes in M1 / M2 (output changes only through M2b, per open question 2).
* No LSP `textDocument/formatting` in drag-lint's own LSP server in the first release (VS Code gets it through
  the extension calling the exe; see section 7).
* No auto-update of the exe from inside an IDE process.

---

## 2. Architecture

```
 thin BPL (D5..D13)           VS Code ext        drag-lint CLI / MCP        CI
   | bytes + line range         |                  |  (format verb delegates)
   +-------------+--------------+------------------+--------------------------+
                 | stdin/stdout, spawn per call (resident JSON-lines later)
                 v
 YADF2.exe (D13, Win64 + Win32)
   front:   CLI verbs, protocol (section 6)
   NEW      Yadf2.Ts.Host    -- loads tree-sitter.dll + tree-sitter-delphi13.dll, parse, ERROR/MISSING scan
   NEW      Yadf2.Locate     -- qname / line / selection -> byte + line range
   NEW      Yadf2.Locate.Fallback -- same, on the YADF token stream (IFDEF else-tails, ERROR regions)
   NEW      Yadf2.Offsets    -- UTF-8 byte <-> UTF-16 line/col <-> ANSI byte mapping
   NEW      Yadf2.Splice     -- strategy A / B, base indent, re-locate, region guard, idempotence
   REUSED   YADF engine      -- DelphiAST lexer -> TTokenList -> ParseGroups -> Stage 1-4b passes
                                -> FormatSourceSettled -> YADF.Guard; Options; FormatBridge
   LATER    Yadf2.Roles      -- per-token role sidecar from tree-sitter (M2b)
 Yadf2Setup.exe (= YADFSetup rebranded) -- settings GUI; the BPL "Settings..." launches it
```

### 2.1 Engine reuse map (study section 2; VERIFIED counts)

| Part | Lines | Class | Note |
|---|---|---|---|
| DelphiAST lexer (vendored, SimpleParser.Lexer + .Types + .inc) | 4597+376+308 | REUSE AS-IS | token source + guard oracle (R1) |
| YADF.Tokens (TToken: Kind, ExID, Text, Pre, Line, Col) | 497 | REUSE AS-IS | optional `Role` field in M2b |
| YADF.Groups (ParseGroups) | 332 | REUSE AS-IS | token-index grouping, not a parse |
| YADF.LineScan | 381 | REUSE AS-IS | every line pass depends on it |
| Layout A token passes | ~450 | REUSE AS-IS | |
| Layout B structural emission | ~1700 | REUSE AS-IS | |
| Layout C line passes (reindent, reflow, joins, blank lines) | ~5500 | REUSE AS-IS | |
| Layout D alignment (8 options) | ~1100 | REUSE AS-IS | text/line based, cannot be broken by tree-sitter |
| Layout E heuristics (case arms, name lists, inline vars, block labels) | ~2450 | ADAPT (optional, M2b) | the only place roles add correctness |
| Layout F shields, FormatSourceSettled | ~600 | REUSE AS-IS | idempotence machinery |
| YADF.Guard | 1597 | REUSE AS-IS | + new region guard beside it |
| YADF.Options (50 fields, OptionTable) | 1758 | REUSE AS-IS | exe + Setup only; BPL never links it |
| OptionsFrame / YADFSetup | ~2000 | REUSE AS-IS | becomes Yadf2Setup.exe |
| YadfMain + YADF.dpr | 1423 | ADAPT | new verbs (section 7) |
| FormatBridge + YADFOT.CodeFormatter | 511 | ADAPT | in-process call -> exe call |
| YADFOT.Wizard / Options / dpk | 957 | REWRITE (thin) | links the whole engine and unit scopes today |

The engine units are **copied** into the new repo (A0) and stay byte-identical to YADF 1.x until M2b; a diff of
the copied units against the YADF tag is part of A8.

### 2.2 Tree-sitter host

* Binding: `third_party\delphi-tree-sitter\{TreeSitterLib,TreeSitter,TreeSitter.Query}.pas` (MIT, modersohn),
  copied, not referenced across repos.
* DLLs shipped beside the exe: `tree-sitter.dll`, `tree-sitter-delphi13.dll`. Win64 and Win32 builds both exist
  in drag-lint's tree: `third_party\dll-win32\tree-sitter-delphi13.dll` is a PE32 i386 image (machine 0x14C)
  (checked 2026-12-22), so a Win32 YADF2.exe is possible without new grammar work.
* Grammar pinned per YADF2 release (grammar-version export, as drag-lint's loader reads it); a contract fixture
  asserts the node names the locator uses (A1).
* Node-name / qname conventions cribbed from `src\parser\DRagLint.Parser.Delphi13.pas`; that unit is NOT linked.

### 2.3 Locator, splice, guards

Section 3 (locator + IFDEF), section 4 (splice), section 5 (guards).

### 2.4 Why a separate exe

* drag-lint.exe is 64.5 MB and releases on its own cadence; the formatter must reach D5 users who will never
  install drag-lint.
* The engine keeps unit-level state and is not thread-safe (FormatBridge header): a process per request (or one
  resident process serving one request at a time) is the natural isolation.
* An IDE crash in the formatter is a child-process exit code, never an AV in the IDE.
* drag-lint already spawns YADF for `format` (`src\cli\DRagLint.CLI.Format.pas` `DoFormat`,
  `src\refactor\DRagLint.Format.Yadf.pas`; `--yadf-path`, exit 4 = YADF older than 1.0.6.6, exit 5 = declarations
  changed and the file was restored) (checked 2026-12-22 via `query --text`). This settles PLAN-240 7.2's
  "where drag-lint's current format verb lives": it is a process client already, so delegating to YADF2.exe is a
  change of the resolved exe and its arguments, not an architecture change.

---

## 3. Token source decision + decline policy + IFDEF policy

### 3.1 Token source (R1, PLAN-240 7.0)

The **vendored DelphiAST lexer is the token source** for every pass and the **oracle** for the token-equality
guard. Reasons (VERIFIED in the study): it tokenises both `{$IFDEF}` branches, whereas the grammar parses the
THEN branch and swallows the ELSE branch as one opaque `pp_else_tail`; every existing pass and the 1597-line Guard
run on TToken / LineScan text; it gives an instrument independent of the one that located the range; it never
fails on broken code.

Tree-sitter is used for: (a) locating a method / range, (b) validating (ERROR / MISSING count), (c) optional
per-token roles (M2b). Revisit only if the grammar learns to parse both IFDEF branches (grammar-fork work shared
with PK-FPC); then the lexer may shrink to guard-only.

### 3.2 When the lexer and the tree disagree -- decline policy

Agreement is checked on the located range only:

| Check | Disagreement | Action |
|---|---|---|
| Range boundaries: the tree's routine start / end byte must fall on a lexer token boundary | boundary inside a lexer token (string, comment, directive) | DECLINE `range-not-on-token-boundary` |
| Code-token count inside the range: tree leaves (excluding extras) vs lexer code tokens | differ outside known else-tail regions | DECLINE `lexer-tree-disagree` |
| ERROR / MISSING nodes intersecting the range | any | try the fallback locator (3.3); if it cannot range the method, DECLINE `parse-error-in-range` |
| ERROR / MISSING nodes elsewhere in the unit | any | allowed (mid-edit code); recorded in `--json` as `errorsOutside` |
| Roles (M2b) | a role the lexer cannot map to one token | that rule uses the old heuristic path for the whole method; counted, not declined |

Every DECLINE carries a reason id from a fixed enum (section 6.3) and a human text; A7 has one fixture per id.

### 3.3 IFDEF policy

* Formatting covers **every branch**: the lexer sees all of them, the passes run on all of them (YADF 1.x
  behaviour, unchanged).
* **Locating** with tree-sitter covers routines in the THEN branch (and outside any conditional). A routine whose
  header lies inside a `pp_else_tail`, or whose header / `begin` / `end` straddle a conditional boundary, goes to
  the **fallback locator** (A3): on the YADF token stream, match a routine header (`procedure|function|
  constructor|destructor|operator` + qualified name + optional overload index) and its block by begin/end /
  asm/end / case/end depth counting through ParseGroups, treating `{$IF..}`/`{$ELSE}`/`{$ENDIF}` as transparent.
* The fallback locator answers only when it finds **exactly one** range; two candidate ranges (a routine defined
  in both branches) is DECLINE `ambiguous-ifdef-range` unless `--line` is inside one of them, in which case that
  one is taken.
* A range whose start and end are at different conditional nesting depths is DECLINE `range-crosses-conditional`.
* Control fixture (A3 acceptance): a method in an else-tail is either ranged exactly or declined with its reason --
  never mis-ranged.

---

## 4. Single-method semantics

### 4.1 What "the method" is

Range = **leading attributes + the doc comment directly above (`///` block or `{ }` / `(* *)` block with no blank
line between it and the header) + the header + local declarations + body + the closing `end;`**. For nested
routines `--line` picks the **innermost** routine containing the line; `--qname` names the outer one
(`TFoo.Bar`), with `TFoo.Bar/Inner` for a nested routine and `TFoo.Bar#2` for the second overload (declaration
order in the implementation section). Anonymous methods are not separately addressable by qname; `--line` inside
one formats the enclosing named routine.

A selection (`--range L1-L2`) is widened to the whole statements it touches, inside one routine; a selection that
spans two routines is DECLINE `range-spans-routines` (whole-unit format is the answer for that).

### 4.2 Blank lines before / after

The blank-line rules (EnforceBlankLines etc.) are applied **inside** the range only. Lines outside the range are
never touched, so blank lines between this method and its neighbours stay as they are. Exception: none. (A
"normalise the gap" option can come later; it would widen the region guard and is not in M1.)

### 4.3 Alignment scope

Alignment rules (8 options) run with the **method range as their universe**: an anchor group never extends across
the range boundary. Alignment groups are line-contiguous runs inside one block, so whole-unit and method-scope give
the same result for every block fully inside the method (INFERRED from the study's Layout D description; A7 adds a
fixture where a const block directly precedes the method to prove the boundary). Strategy A guarantees this by construction (it formats the whole unit);
strategy B must match it on every fixture or fall back.

### 4.4 Base indent

The range is formatted at its original base indent (the column of the header's first token in the input). Nested
routines keep the parent's indent level.

### 4.5 Strategy A (M1, safest)

1. Format the whole unit with the engine (FormatSourceSettled, Guard on the whole result).
2. Re-locate the same routine in the output (tree-sitter, same qname / overload index; fallback locator when the
   input needed it).
3. Splice: original bytes before the input range + output bytes of the output range + original bytes after.
4. Run the guards of section 5 on the spliced result.

Cost = one whole-unit format per request (the plugin comment says "took seconds" on a large unit; A9 measures).

### 4.6 Strategy B (M2, fast) and the equality gate

Wrap the range in a synthetic shell (`unit _Yadf2Shell; interface implementation` + the range at its base indent
+ `end.`), format, unwrap, splice. B is used only after A9 shows **B = A byte-for-byte on every golden and
single-method fixture**; at runtime, B's result is accepted only if it passes every guard, else the request reruns
as A. A `--strategy a|b|auto` flag (default `auto` = B with A fallback once A9 passes; `a` before that).

---

## 5. Guards

All four run on every edit; any failure = DECLINE with the guard's reason; the input is returned unchanged.

1. **Token-sequence equality (YADF.Guard, reused).** Strings byte-exact, comments exact, directives in order,
   lowercased code-token stream identical (with the existing bounded gcSplit / gcD10 exceptions). Run on the
   method text AND on the whole spliced unit.
2. **Region guard (new).** Every byte outside the output range equals the input byte at the same position shifted
   by the range length delta; line endings of untouched lines kept as they were (the engine writes CRLF; a file
   with LF lines keeps LF outside the range, and the range takes the line ending the file uses most -- see open
   question list item 12).
3. **ERROR-count guard (new).** Tree-sitter ERROR + MISSING node count of the whole unit after <= before.
4. **Idempotence.** format(format(x)) = format(x) on the range (one extra engine run; FormatSourceSettled already
   iterates to a fixed point, this checks the splice too).

A guard is a test surface: each guard has a positive control fixture (a deliberately corrupted output that the
guard must reject), so no guard is incapable of failing.

---

## 6. Protocol

### 6.1 Request (spawn per call)

```
YADF2.exe format --stdin --encoding utf8|ansi[:<codepage>] (--qname Q | --line L | --range L1-L2 | --whole)
            [--file-name <name for messages and per-project settings>] [--profile F|R|<name>] [--json]
```

stdin = the raw buffer bytes. Lines are 1-based. The BPL sends **lines only** (cursor line, selection first/last
line); no column and no byte offset crosses the IDE boundary, so the BPL needs no UTF-8 mapping.

### 6.2 Response

* Default (text): exit 0 + stdout = `EDIT <startByte> <endByte> <lineStart> <lineEnd>` line, then the replacement
  bytes in the request encoding. Byte offsets are in the request encoding (so the BPL's CopyTo/DeleteTo work on the
  text it already holds).
* `--json`: one object `{"result":"edit"|"decline"|"nochange", "start":..,"end":..,"lineStart":..,"lineEnd":..,
  "text":"..", "reason":"<id>", "message":"..", "strategy":"a|b", "ms":.., "errorsOutside":..}`.
* `nochange` when the method is already formatted (no edit, no undo step in the IDE).

### 6.3 Exit codes and DECLINE reasons

| Exit | Meaning |
|---|---|
| 0 | edit or nochange |
| 1 | DECLINE (reason on stdout / in JSON) -- not a failure for callers |
| 2 | usage error |
| 3 | internal error (exception text on stderr) |
| 4 | grammar DLL missing / version mismatch |
| 5 | settings file unreadable |

DECLINE reason ids (fixed enum, each with an A7 fixture): `not-found`, `ambiguous-qname`, `ambiguous-ifdef-range`,
`range-crosses-conditional`, `range-spans-routines`, `range-not-on-token-boundary`, `lexer-tree-disagree`,
`parse-error-in-range`, `guard-tokens`, `guard-region`, `guard-errors`, `guard-idempotence`, `encoding`.

### 6.4 Resident mode (later, A9)

`YADF2.exe serve --stdio`: one JSON object per line in, one per line out, same fields as `--json` plus `id` and a
base64 `buffer`. One request at a time (engine state). Only built if A9's spawn-per-call latency misses the target
(section 11).

A6a (protocol spec, 2 h) turns this section into the frozen contract the BPL and exe lanes code against.

---

## 7. Fronts

| Front | Shape | Release |
|---|---|---|
| CLI | `YADF2.exe format --qname TFoo.Bar <file>`, `--in <file> --line L`, `--range L1-L2`, `--stdin`, `--whole`, `--check` (exit 0 = already formatted, 1 = would change, no write), `--json`; 1.x file/folder/dproj batch verbs kept | M1 |
| drag-lint `format` verb | `drag-lint format --qname Q --in <file>` / `--in <file> --line L` / whole file as today; resolves YADF2.exe (setting `formatter.exe`, then beside drag-lint, then `--yadf-path`), falls back to YADF 1.x for whole-file only; missing exe = documented error, exit 4 kept for "too old" | A24 (M5) |
| MCP `format_method` / `format_file` | plan-only: return the edit (start, end, text) or the decline; **never write** (control test) | A21 (M5) |
| VS Code | `DocumentFormattingEditProvider` + `DocumentRangeFormattingEditProvider` + command "Format method" (cursor line); spawns YADF2.exe with `--stdin --json` | A20 (M5) |
| IDE BPL | menu Tools > YADF2 > Format method / Format unit / Settings..., key binding | A15 (M3), A17-A19 (M4) |
| D13.2 IOTACodeFormatter | IDE Format Source / format-on-save calls the exe; compiled behind the existing YADFOT.CodeFormatter.inc define | A16 (M3) |

drag-lint's LSP server gets no formatting handler in 2.7 (VS Code goes direct); adding one later is a thin
delegate.

Every drag-lint surface change (A24) follows the repo rules: `--help`, README, AI-USAGE in the same change,
featuregen entry with the full surface list, docs-sync and registry guards green.

---

## 8. Thin BPL

* **Units (5, no engine):** `Yadf2Ota.Wizard` (menu + IOTAKeyboardBinding), `Yadf2Ota.Editor` (read whole
  buffer, close reader, one undoable writer: CopyTo(start); DeleteTo(end); Insert(PAnsiChar)),
  `Yadf2Ota.Proc` (CreateProcess + pipes, timeout, kill on timeout; synchronous / TThread, no anonymous methods),
  `Yadf2Ota.Settings` (exe path, launch Yadf2Setup.exe), `Yadf2Ota.CodeFormatter` (D13.2 only, behind a define).
* **D5-safe subset:** no generics, no anonymous methods, no for..in, no inline var, no unit scope names, no
  TStringBuilder / TEncoding, no class helpers, no strict private; one `Yadf2Ota.inc` with VERxxx conditionals.
  A drag-lint "D5-subset" lint profile enforces it before a real compiler is available (A17).
* **Per-IDE packages:** one `.dpk` per IDE (about 12-15 project files; `requires` differs: vcl50 / designide50 ...
  rtl / vcl / designide), suffix per IDE (A18).
* **Encoding:** before D2009 the buffer is ANSI (system code page) -> `--encoding ansi:<ACP>`; D2009+ the
  buffer is UTF-8 -> `--encoding utf8`; chosen by compile-time define. The exe re-encodes only the range it
  replaces.
* **One undoable edit** per request; `nochange` and DECLINE make no edit. Decline text goes to the IDE message
  view (or a status line on IDEs without one), never a modal dialog.
* **Cursor / selection:** IOTAEditorServices.TopView on D2005+; on older IDEs IOTAModuleServices.CurrentModule ->
  source editor -> EditViews[0]. Lines only.
* **No options page** in the thin BPL ("Settings..." launches Yadf2Setup.exe); a native page on D13 only is
  optional (reuse YADFOT.Options) and follows `C:\Projects\Delphi_IDE_OptionsPage_HOWTO.md`.
* Acceptance: the BPL map file links no engine unit (A15).

---

## 9. Settings

* Exe and Setup read the 1.x format unchanged: `%APPDATA%\YADF\yadf.ini` with the F / R profiles; YADF2 writes a
  `[YADF2]` section for its own keys only (exe path is a BPL setting, not an engine one).
* Per-project override: a `yadf.ini` beside the `.dproj` / unit (searched upward from `--file-name`), whole-file
  replace semantics (no key merge) -- simple and predictable.
* `Yadf2Setup.exe` = YADFSetup rebranded, live preview kept, loads a 1.x yadf.ini unchanged (A10 acceptance).
* The BPL treats settings as opaque: it stores only the exe path, timeout and key binding (registry under the
  IDE's own key).

---

## 10. Tests

* **Parity oracle:** the YADF batteries (136 cases + 32 snippets, 145 golden, idempotence dir, option batteries,
  3 Delphi test projects FormatBridgeTest / GuardTest / OptionsTest) run through YADF2.exe; 0 diffs or each diff
  triaged (A8).
* **No new PowerShell tests** (owner rules 2026-12-08): the 62 YADF `.ps1` drivers stay in YADF 1.x; YADF2 runs the
  same fixtures from a Delphi twin (DLTester-style, one result file, temp hygiene).
* **Single-method golden set (A7, ~40 cases):** IFDEF around header / params / var block / method in an
  else-tail, doc comments and attributes, nested and anonymous, generics, overloads, non-ASCII (umlauts.pas),
  LF-only file, ANSI file, mid-edit file with ERROR nodes outside the range. RED on the A4 stub first.
* **One fixture per DECLINE reason** (section 6.3) and **one positive control per guard** (section 5).
* **Contract fixture** for grammar node names (A1) and the offset map (UTF-8 / UTF-16 / ANSI, A1 or A2).
* **Locate table (A2):** 40 cases; overload by index; nested picks innermost.
* Strategy B gate: B = A on every fixture (A9).

---

## 11. Performance, licensing, release and versioning

### 11.1 Performance targets (measured in A9)

| Case | Target (p95, Win64, the big test machine-class box) |
|---|---|
| format method, unit <= 2k lines, spawn per call | <= 500 ms |
| format method, unit <= 10k lines | <= 1.5 s |
| whole unit 10k lines | as YADF 1.x +10 % |
| exe start + grammar load | measured and reported; no target |

Measured with a Delphi twin over the golden set: wall-clock per request, 20 runs, p50 / p95 reported (conservative
numbers only). Missing the first two targets triggers strategy B, then resident mode.

### 11.2 Licensing

* YADF and YADF2: MPL-2.0 (file-level copyleft: modified engine files stay MPL with source available).
* DelphiAST (vendored lexer): its LICENSE travels with the vendored folder unchanged.
* delphi-tree-sitter binding: MIT (verified in the study).
* tree-sitter runtime: MIT.
* tree-sitter-delphi13 grammar: **MIT, Copyright (c) 2026 Alexander Liberov, portions derived from
  tree-sitter-pascal** (LICENSE line 1-5 and package.json `"license": "MIT"`, checked 2026-12-22). MIT permits
  shipping the DLL with YADF2; the LICENSE text (including the tree-sitter-pascal notice) ships in the zip. This
  settles PLAN-240 7.2's "grammar licence terms" and study open question 11.

### 11.3 Release and versioning

* Own repo `YADF2` (open question 5), own version line starting 2.0.0, own CHANGELOG and help site section.
* Each YADF2 release pins one grammar build (version recorded in `YADF2.exe --version`) and ships both DLLs
  beside the exe; Win64 + Win32 zips.
* drag-lint 2.7 ships the delegating `format` verb; it records the minimum YADF2 version it needs and reports exit
  4 below it (same pattern as today's 1.0.6.6 floor).

---

## 12. Open questions, defaults, milestones, cuts

### 12.1 Open questions (the study's 11, plus one this spec found)

Each has the default this spec uses and what changes if the owner says otherwise.

| # | Question | Default | If the owner says otherwise |
|---|---|---|---|
| 1 | Oldest IDE really needed? | "Compiles on D12 (Studio 23.0) + D5-subset lint profile 0 findings + real runs on the 2-3 old IDEs the owner can supply"; D5 is the language floor of the source, not a tested target, until an IDE is supplied | Literal D5..D11 testing: A19 waits for VMs / archived compilers; M4 wall-clock grows by the setup time; if D5 is dropped, the floor moves to D2009 and A17 shrinks (Unicode only, no ANSI path, ~4 h saved) |
| 2 | Byte-identical with YADF, or may YADF2 diverge? | Byte-identical through M2; in M2b each changed fixture output is **approved one by one** and lands behind an option (`UseTreeRoles`, default off in 2.7, on in the next release once approved) | "Diverge freely": A12-A14 drop the per-output approval and the option, faster M2b, but YADF 1.x and 2 users see different output; "never diverge": M2b is cut entirely (A11-A14, 44 h) |
| 3 | Token source: lexer or pure tree-sitter? | Lexer (owner ruling R1, taken) | Pure tree-sitter: ELSE branches unformatted or a new second tokenizer; the 450-700 h rewrite path; this spec's sections 3-5 are void |
| 4 | Single-method semantics (header, attributes, doc comment; alignment scope; blank lines) | Section 4: range includes attributes + doc comment + header + body; alignment inside the range; blank lines inside only, neighbours untouched | Header excluded: locate trims the range and JoinRoutineHeaders / BreakRoutineParams are skipped; blank-line normalisation around the method: the region guard widens by the gap lines and A7 adds gap cases |
| 5 | Repo / name / hosting; separate exe or drag-lint verb? | New repo `YADF2`, separate `YADF2.exe`; drag-lint is a client | Branch of YADF: no repo setup, but 1.x and 2 share history and release tags (YADF 1.x fixes need back-merges); drag-lint verb: the engine links into drag-lint.exe, D5 users must install 64 MB, the BPL calls drag-lint.exe -- sections 2.4 and 7 change, A0 targets src\ in this repo |
| 6 | Settings: share yadf.ini, or yadf2.ini? Per-project? | Share `%APPDATA%\YADF\yadf.ini` + profiles; own `[YADF2]` section; per-project yadf.ini beside the project | Separate yadf2.ini: A10 adds a one-time import from yadf.ini; no per-project: drop the upward search in section 9 |
| 7 | Latency target | Section 11.1 (<= 500 ms p95 for a method in a <= 2k-line unit), spawn per call first | Tighter (e.g. 150 ms): resident mode becomes M1 work, A6b and A9 move into M1 (+10 h on the critical path); looser: A9 shrinks to measurement only |
| 8 | Unsaved buffers | The BPL sends the live buffer (no save needed); drag-lint's `format` keeps its file-on-disk path for whole files | "Save first": BPL saves the module before the call; simpler but changes the user's file timestamp and undo history; protocol unchanged |
| 9 | Format-on-save via IOTACodeFormatter (D13.2) in the first release? | Yes, in the first release (A16, M3), off by default (the IDE's own setting turns it on) | Later: A16 moves to a 2.7.x follow-up; M3 = A15 only |
| 10 | Exe bitness | Win64 and Win32 both (Win32 grammar DLLs exist: checked 2026-12-22) | Win64 only: one build config less, old 32-bit boxes cannot run it; the BPL (always 32-bit on D5..D12 IDEs) still spawns a 64-bit exe fine on 64-bit Windows |
| 11 | Grammar licence | Settled: MIT (checked 2026-12-22, section 11.2); ship LICENSE beside the DLL | Not applicable unless the grammar's licence changes; then pin the last MIT build |
| 12 | (new) Line endings of the replaced range in an LF or mixed file | The range takes the file's majority line ending; bytes outside never change | "Always CRLF" (YADF 1.x behaviour): a mixed-ending file results; region guard unchanged |

### 12.2 Milestones (lane ids from PLAN-240 7.2)

| M | Content | Lanes | Agent-h (study) |
|---|---|---|---|
| M1 | single-method CLI format (strategy A, guards, IFDEF fallback, protocol spec) | A0-A7, A6a | ~60 |
| M2 | whole unit + rule parity, Setup, strategy B | A8, A9, A10 | ~14 |
| M2b | tree-sitter roles (optional) | A11-A14 | 44 (30 without A14) |
| M3 | thin BPL D13 + IOTACodeFormatter | A15, A16 | ~14 |
| M4 | D5-D12 builds | A17-A19 | ~28 |
| M5 | VS Code, MCP, drag-lint delegate, release | A20, A21, A22, A24 | ~22 |
| all | review / integration | A23 | 10 |

Total about 195 agent-h; about 5-6 days wall-clock at 20-30 lanes. M1 (about 1.5 days) is the first slice to ride
a release (owner rule: slice long jobs across releases).

### 12.3 What is cut if a milestone slips

| Slip | Cut first | Still ships |
|---|---|---|
| M1 | strategy B ideas, `--range` (keep `--qname`, `--line`) | single-method CLI with all four guards |
| M2 | strategy B (A9 becomes measure-only); Setup rebrand keeps the old YADFSetup name | parity battery |
| M2b | A14 (inline vars), then A13, then A12; whole M2b may move a release | M1-M3 output = YADF 1.x |
| M3 | A16 (IOTACodeFormatter) -> follow-up | thin BPL D13 |
| M4 | real D5-D11 runs (A19 part 2): ship "compiles on D12 + subset lint", label old IDEs "untested" | D13 + D12 packages |
| M5 | MCP tools (A21), then VS Code (A20); drag-lint delegate (A24) stays | CLI + BPL |

Never cut: any guard, the decline policy, the parity battery, docs-sync for drag-lint surfaces.
