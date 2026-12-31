# lsp

Starts the LSP (Language Server Protocol) stdio server. This is what the IDE
plugin itself launches to get hover, completion, go-to-definition and
diagnostics inside the editor.

`lsp` is DIFFERENT from `serve`: `serve` is the MCP stdio server for AI
clients such as Claude or Cursor, and nothing in the IDE uses `serve`. The
IDE plugin uses `lsp`.

## Running it from the CLI

```
drag-lint lsp --db <file.sqlite>
```

### Proxy mode: merging drag-lint into DelphiLSP

```
drag-lint lsp --proxy [--delphi-lsp <path>] [--delphi-lsp-bits <32|64>] [--trace <file>] [--no-project-settings] [--merge-diagnostics] [--merge-completion] [--merge-hover] [--merge-definition] [--merge-navigation] [--merge-budget-ms <n>]
```

`--delphi-lsp-bits 32` forwards to `bin\DelphiLSP.exe` (the 32-bit server the IDE launches
itself) instead of the default `bin64` one; capabilities are identical, only the process
width differs. Any value other than 32 or 64 exits 3.

`--proxy` relays every LSP message between the IDE and RAD Studio's own
DelphiLSP, so the compiler front end keeps answering. It also gives DelphiLSP the
settings of the open file's project (`<Project>.delphilsp.json`; made from the `.dproj` when that is
missing or old, 2.16) when the client sends none; `--no-project-settings` switches that off. Details:
[lsp-proxy-merge](lsp-proxy-merge.md#project-settings-for-delphilsp-170). The merge flags let
drag-lint add to those answers:

- `--merge-diagnostics` -- append drag-lint's lint findings to DelphiLSP's
  `textDocument/publishDiagnostics` (one notification, source-tagged). OFF by
  default; with every merge flag off the proxy relays DelphiLSP's bytes
  unchanged.
- `--merge-completion` -- union drag-lint's completion items into DelphiLSP's
  reply, keyed on (label, kind); DelphiLSP's items stay first. OFF by default.
- `--merge-hover` -- append drag-lint's hover facts to DelphiLSP's hover,
  after a `---` rule (DelphiLSP's MarkedString shapes are normalised to
  markdown first), or answer with drag-lint's hover alone when DelphiLSP has
  none; neither forwards `null` unchanged. OFF by default.
- `--merge-definition` -- when DelphiLSP answers `textDocument/definition`
  with `null` or `[]`, answer with drag-lint's locations instead (a non-empty
  answer wins). DelphiLSP advertises no references or workspace-symbol
  provider, so the proxy adds both to its `initialize` reply and answers
  `textDocument/references` and `workspace/symbol` itself from the index;
  those requests are never forwarded (one reply each, `[]` when no index
  opens). OFF by default.
- `--merge-navigation` -- answer the type and call hierarchy,
  `textDocument/typeDefinition`, `textDocument/documentHighlight` and
  `textDocument/foldingRange` in the proxy, with exactly what plain `lsp` answers.
  Decided per provider from DelphiLSP's `initialize` reply: one it lacks (absent,
  `false` or `null`) is added and answered here, never forwarded (one reply, `[]`
  when no index opens); one it advertises stays DelphiLSP's. OFF by default.
- `--merge-budget-ms <n>` -- the per-frame time budget of a merge handler
  (default 300). A handler that overruns it, raises, or cannot open the index
  makes the proxy forward DelphiLSP's original bytes untouched; merging fails
  open and never drops a message.

### Full rule set on save: `--full-rules` (opt-in; ON in VS Code)

```
drag-lint lsp --db <db> --full-rules
```

By default the publish on `didOpen`/`didSave` runs a subset of the built-in
checks. With `--full-rules` the server runs `drag-lint lint "<file>" --json`
**out-of-process** (the same path the IDE live runner uses; 8000 ms budget),
and keeps the store's compiler findings. When a unit is opened, the subset is published
at once, while the full check runs (2.10); the complete finding set then replaces it. After a
save the findings of the last full check stay until the new ones are there (2.15), see
[From a save to the new findings](lsp-proxy-merge.md#from-a-save-to-the-new-findings). **OFF by default for the bare server** (it costs one `lint` run per save, measured 2.2-3.0 s on a 36-finding plugin unit on a busy machine). The VS Code extension runs the server with it ON; switch it off with the setting `dragLint.fullRules` = `false`.
The measured cost is written to stderr on every save:
`drag-lint lsp: full-rules <file> <ms> ms <n> findings`. On a timeout, a failed
run or invalid JSON the server falls back to the subset, says so on stderr and puts the notice
`full-check-missing` at the top of the file (2.10), so the shorter list does not look complete.
A **platform-library unit** (one whose covering index is a `library-*.sqlite`,
e.g. an RTL file opened from the IDE) gets neither the project rules nor the
flow rules (`used-before-assignment`, `write-only-local`, ...) nor the type-aware
rules (`float-equality-comparison`, `lossy-cast`, ...): you cannot edit it, and the
flow pass alone took `System.IOUtils.pas` past the 8 s budget (17.5 s -> 7.2 s;
5.9 s -> 5.2 s with type-aware off). Its child also gets a 16 s budget instead of 8 s,
chosen when the first index that owns the file is a `library-*.sqlite`. The IDE
plugin's live runner uses the SAME budget (16 s for a library-owned file, 8 s for a
project file): both ask `DRagLint.Core.LintBudget.LintChildTimeoutMs` with the owning
index. Guards: `DLTester DLT.T4fs3.LspLibraryFlowTimeoutGuard`,
DLTester twin `DLT.T4fs4.LspLibraryMarginGuard` (`tests\dltester\areas\t4fs4`; it replaced `run_lsp_library_margin_guard.ps1` in 1.70.1), `run_plugin_library_timeout_guard.ps1`.
Guard: `DLTester DLT.T4fs3.LspFullRulesGuard`. An in-process variant (no
second process start) is deliberately NOT built; it can follow if the measured
cost justifies it.


How the completion merge behaves:

- Each `textDocument/completion` request is recorded by id, and drag-lint's
  items for that caret are computed at once on a merge thread, so they are
  usually ready before DelphiLSP answers. The index is the `--db` list, or
  -- with no `--db` -- the indexes plain `drag-lint lsp` resolves (manifest,
  project, library), opened lazily on the first `didOpen` or request.
- The client's `didOpen` / `didChange` / `didSave` / `didClose` texts are
  tapped into drag-lint's live-buffer overlay, so member completion sees what
  is typed, not what was last saved.
- On DelphiLSP's reply: its items first, unchanged and in order; each
  drag-lint item follows only when its (label, kind) is not already present
  (the same label under another kind legitimately appears twice). A
  `CompletionList` object, a bare array and `null` are all handled; an
  empty or null list becomes drag-lint's items alone.
- Fail-open: no drag-lint items, an error reply, or drag-lint not finished
  within `--merge-budget-ms` of the request (reported once on stderr)
  forwards the reply byte-identical. No index at all (a `--db` that does
  not exist, nothing resolved, no store opened) writes ONE stderr line and
  turns completion merging off for the session.
- Guard: DLTester twin `DLT.V170proxytwins.MergeCompletion` (`tests\dltester\areas\v170proxytwins`; it replaced `DLTester DLT.V170proxytwins.MergeCompletion` in 1.70).

How the diagnostics merge behaves:

- drag-lint's findings for the file (lint rules honouring the up-tree
  `drag-lint-lint.json`, syntax errors, clones -- the same set plain
  `drag-lint lsp` publishes) are appended to the `diagnostics` array of
  DelphiLSP's own notification, tagged `source: "drag-lint"`. One
  notification, because `publishDiagnostics` replaces the IDE's set for that
  file: a separate one would erase the compiler errors.
- A file with a `didChange` since its last `didSave` / `didOpen` / `didClose` is relayed
  unmerged: drag-lint lints the file on disk, and its ranges would not match
  the edited buffer. Saving brings the findings back.
- The first didOpen of a session warms drag-lint's lint engine on the merge
  worker, off the relay path (loading the rules takes seconds cold); a publish
  that arrives while it still warms is relayed unmerged and does not use up the
  once-only over-budget stderr line.
- A clean file is relayed byte-for-byte.
- Fail-open: a frame that cannot be parsed or lacks `uri` / `diagnostics`, or
  a lint exception, forwards DelphiLSP's bytes and writes one stderr line
  naming the merge. A lint that overruns the budget forwards the original too;
  the first overrun is reported once on stderr. `--merge-budget-ms 0` never
  waits, so nothing is merged.
- With `--trace`, the trace records the frame actually forwarded (the merged
  one).

### Exception facts on hover and code lens: `--no-exception-facts` (ON by default)

Since 1.47 hovering a routine adds `Raises: EFoo (bound), EBar (spelled)` and the code lens
adds `raises N types, handles M types` on its declaration line (see [[editor-exception-facts]]).
Both read the reader `exception-facts` uses. `drag-lint lsp --db <db> --no-exception-facts`
switches both off; hover is then byte-identical to 1.46.

## Which defines the LSP preprocesses with

Every file the LSP lints is preprocessed with the define profile of ITS OWN project's active
build, so `{$IFDEF DEBUG}` and project-define branches match what the developer sees in the IDE.
`lint <file>` and `lint-all` use the same lookup (LSP and CLI findings stay in parity).

| Step | Rule |
|---|---|
| Which project owns the file | an explicit `--project X.dproj` wins; else the project of the `--db` whose index contains the file (manifest section, or `<dir>\_D-RAG\<base>.sqlite` next to `<base>.dproj`); else the ONE `.dproj` in the file's own folder (two or none: no project). A library index owns nothing. |
| Which defines | the `.dproj` FIRST: its `<Config Condition="'$(Config)'==''">` marker picks the config and `ProfileFromDproj` the defines; `<base>.delphilsp.json` (the IDE's `-D` set) only when the `.dproj` is unreadable or carries no Config marker; platform built-ins always. |
| Which platform | explicit `--platform`, else the `.dproj` Platform marker, else the JSON `dllname`, else Win32 (the platform `index` takes for the same project; Win64 before 1.48). |
| An explicit `--project X.dproj` | X's ACTIVE build (Config/Platform markers), for every file of the run -- a member or a file no `--db` contains alike. **Changed in C10:** before, `--project` always meant Release (and Win64 unless `--platform`). |
| A file no project owns | the platform built-ins, exactly as before. |

Changes to the `.dproj` / `.delphilsp.json` are seen on the next didOpen/didSave (the files are
re-stamped on every lookup). `drag-lint pp-profile --in <file.pas> [--db DB]` prints the answer
(`dproj=`, `platform=`, `config=`, `source=builtins|dproj|delphilsp`, `digest=`, then the symbols).
Guards: DLTester twin `DLT.Ps2607b.PpProfileIn` (`tests\dltester\areas\ps2607b`; it replaced `run_pp_profile_in_guard.ps1` in 2.6), `DLTester DLT.T170d.ParseCacheProfileResolver`,
DLTester twin `DLT.V170bb.LspPerFileDefines` (`tests\dltester\areas\v170bb`; it replaced `run_lsp_per_file_defines_guard.ps1` in 1.70.1).

## Document outline (textDocument/documentSymbol)

`lsp` answers `textDocument/documentSymbol` from the index as a hierarchical `DocumentSymbol[]` (the editor's outline, breadcrumbs and *Go to Symbol in File*): the unit's members at the top level, members nested under their type, locals and parameters left out, 0-based ranges, `selectionRange` on the name token. A file no index knows answers `[]`. Registered through the LSP feature registry (`DRagLint.LSP.Feature.DocumentSymbol`); guard: `DLTester DLT.T4fs3.LspDocumentSymbolGuard`.

`lsp` answers `textDocument/codeLens` with one lens per routine declaration, titled from the index caller counts (`3 callers`, `1 caller`, `0 callers`), range zero-width at (line, 0), command `draglint.showCallers` with arguments `[uri, line]` (implemented by the editor extension). Capability `codeLensProvider: {resolveProvider: false}`; a file no index knows answers `[]`. Registered through the LSP feature registry (`DRagLint.LSP.Feature.CodeLens`); guard: `DLTester DLT.T4fs3.LspCodeLensGuard`.

`lsp` answers `textDocument/implementation` and `textDocument/declaration` from the symbol under the cursor (the hover resolution). `declaration`: one Location at the interface-section declaration (the forward-declaration line for a forward-declared type). `implementation`: a routine's body line (character 0) and, for a method, the same-named method of every descendant of its owner type (body line, or the declaration when bodiless), ordered by file:line; nothing resolving answers `[]`. Capabilities `implementationProvider` and `declarationProvider` are `true`. Registered through the LSP feature registry (`DRagLint.LSP.Feature.ImplDecl`); guard: `DLTester DLT.T4fs3.LspImplDeclGuard`.

`lsp` answers `textDocument/prepareRename` and `textDocument/rename` from the symbol under the cursor (the hover resolution), built against the store that owns the document. `prepareRename`: `{range, placeholder}` -- the identifier token and the symbol's name -- or `null` when nothing this project's index declares resolves there. `rename`: a `WorkspaceEdit` `{changes: {uri: TextEdit[]}}` from the same edit set as `rename --kind symbol --json` (declaration name token, every reference, the implementation header), each range exactly the old name; the editor applies it and **the server writes no file**. Refused with error `-32803`: a reserved word, an existing sibling of that name (not for a case-only rename), a use inside an indexed `.inc`, a new name that is not an identifier, a position with no symbol, and an edit whose token the index (or the unsaved buffer) no longer has where expected -- save and reindex, then retry. Capability `renameProvider: {prepareProvider: true}`. Registered through the LSP feature registry (`DRagLint.LSP.Feature.Rename`); guard: `DLTester DLT.T4fs4.LspRenameGuard`.

`lsp` answers `textDocument/semanticTokens/full` with the LSP relative 5-tuple `data` array (slice 1, no resolver): keywords, comments, string and number literals from a tree-sitter parse of the live buffer (else the file on disk), plus the index's declaration names (class, interface, enum, function, method, property, variable, parameter, type, namespace) with the `declaration` modifier; sorted, non-overlapping, a multi-line token split per line, columns in UTF-16 units. Capability `semanticTokensProvider: {legend: {tokenTypes: [namespace, type, class, interface, enum, function, method, property, variable, parameter, keyword, comment, string, number, operator], tokenModifiers: [declaration]}, full: true}` (indices fixed in that order; `operator` is reserved, not emitted yet); an unknown or unreadable file answers `{data: []}`. Registered through the LSP feature registry (`DRagLint.LSP.Feature.SemanticTokens`); guard: `DLTester DLT.T4fs4.LspSemanticTokensGuard`.

`lsp` answers `textDocument/inlayHint` with parameter-name hints: for every call in the requested range of a tree-sitter parse of the live buffer (else the file on disk), the callee is looked up by exact name across the file's stores, and only when that name means exactly ONE routine (one qualified name, one parameter list -- an overload set is silent) whose parameter count, read from the indexed signature, equals the argument count does each argument get a `<paramName>:` hint (kind 2 Parameter, `paddingRight: true`) at its start. Capability `inlayHintProvider: true`; an unknown file answers `[]`. Registered through the LSP feature registry (`DRagLint.LSP.Feature.InlayHint`); guard: `DLTester DLT.T4fs3.LspInlayHintGuard`.

## Hierarchies, type definition, highlights and folding

Five more methods, each answered from the index and each a miss (null or `[]`, never an error or a wrong place) when the index cannot prove an answer:

- **Call hierarchy** (`textDocument/prepareCallHierarchy`, `callHierarchy/incomingCalls`, `callHierarchy/outgoingCalls`; capability `callHierarchyProvider`): prepare answers the routine under the cursor, incoming the RESOLVED callers (one item per calling routine, every call site a `fromRange`), outgoing the resolved callees. An unresolved call (RTL, other index) is left out; property and field accesses are not calls. Guard: `DLTester DLT.T4fs2.LspCallHierarchyGuard`.
- **Type hierarchy** (`textDocument/prepareTypeHierarchy`, `typeHierarchy/supertypes`, `typeHierarchy/subtypes`; capability `typeHierarchyProvider`): supertypes are the direct ancestors the index resolved to a type; subtypes are the direct descendants whose resolved ancestor edge lands on this very symbol, in the same index. Guard: `DLTester DLT.T4fs4.LspTypeHierarchyGuard`.
- **Type definition** (`textDocument/typeDefinition`; capability `typeDefinitionProvider`): the type itself when the cursor is on one, else the static type the index recorded for that reference (`ref_types`, indexes from 1.44), else the type the symbol was declared with. A name that is not exactly one indexed type answers `[]`. Guard: `DLTester DLT.T4fs4.LspTypeDefinitionGuard`.
- **Document highlight** (`textDocument/documentHighlight`; capability `documentHighlightProvider`): the references of the symbol under the cursor, cut to the requested file, all kind Text (the index does not tell reads from writes at a bare reference). Guard: `DLTester DLT.T4fs3.LspDocumentHighlightGuard`.
- **Folding** (`textDocument/foldingRange`; capability `foldingRangeProvider`): routines, class / record / interface types, begin..end blocks, try, case and asm statements, multi-line `uses` (kind `imports`) and multi-line comments (kind `comment`), from the tree-sitter parse of the live buffer, so it works on a file no index holds. Guard: `DLTester DLT.T4fs3.LspFoldingRangeGuard`.

Registered through the LSP feature registry (`DRagLint.LSP.Feature.CallHierarchy`, `.TypeHierarchy`, `.TypeDefinition`, `.DocumentHighlight`, `.FoldingRange`; shared item code in `DRagLint.LSP.HierarchyUtil`).

`lsp` answers `workspace/executeCommand` for `draglint.showCallers` -- the command the codeLens `<n> callers` runs -- with arguments `[uri, line]` (0-based): `[{uri, line, character}]`, every distinct (file, line) call site of the routine(s) declared on that line, across every `--db` store, ordered by file then line, so the row count equals the lens count. An unknown command answers `-32601`, bad arguments `-32602`. Capability `executeCommandProvider: {commands: ["draglint.showCallers"]}`. Registered through the LSP feature registry (`DRagLint.LSP.Feature.ExecuteCommand`); guard: `DLTester DLT.T4fs3.LspExecuteCommandGuard`.

## Quick fixes on a finding (textDocument/codeAction)

Besides `Mark as reviewed: <rule>`, the light bulb offers `Fix: <rule>` on a drag-lint
finding of `mixed-case-hex`, `length-zero-compare` or `deprecated-rtl-function`. The edit
comes from the same fixer as `lint --fix` and reads the live buffer, unsaved text included.
A diagnostic older than the buffer gets no `Fix:` action: every edit must replace text the
buffer really holds. A risky fix, a fix that needs a newer compiler than the target and
every other rule stay with `lint --fix`.

The order is fixed (2.13): repairs first, then `Mark as reviewed: <rule>`, then `drag-lint: disable <rule> ...`. The last two hide a
finding and repair nothing, so an editor that takes the first action never writes a marker when there is a repair. They are never marked
as preferred, and a request that asks for other kinds (`context.only`, for example `source.fixAll` at a save) does not get these two.

## Saves in every editor (textDocumentSync)

`initialize` answers `textDocumentSync` in the long form: `{openClose: true, change: 1, save: {includeText: false}}` (2.13). An editor
that keeps to the protocol, such as Zed, sends `didSave` only when it is asked to; with the short form (a bare number) the findings there
stayed as they were at the opening of the file. The text of the save is not asked for: the server reads the saved file.

## Definition of a local name

On a parameter, a local variable, an inline `var` / `const`, a loop variable or an exception variable (`on E: ...`),
`textDocument/definition` answers one place: its own declaration, in the nearest block that has one (2.13). It is read from the text in the
editor, so it is right before a save and without an index. A member after a dot, a name inside a `with` that may mean a member, and every
other name are looked up in the index as before.

## Definition of a member

`List.Add` leads to the `Add` of the class of `List` (2.16), with its overloads, in the project or in the platform library. Before, every
routine of that name was listed, the whole library included. When the type of the value is not known, all of that name are still
listed. The caret may also stand directly behind the last letter of a name; there the answer was empty before. The same holds for
`textDocument/references`.

## Findings of a form

The full check (`--full-rules`) of a unit also reads its form. Those findings are published for the `.dfm` / `.fmx` file, with the lines of
that file, and are taken away when the unit is closed (2.16). Before, they stood at the same line numbers of the unit.

## Completion: what comes first

For a word without a dot the names come in this order (2.13), by `sortText`: names of the routine, members of the own class and
its ancestors, names of the unit, names of the project's other units, public members of the project's other classes, then the same two
groups of the platform library. Locals of other routines, and private or protected members that this place cannot reach, are not
offered. One answer holds at most 200 names; when there are more, `isIncomplete` is true and the editor asks again after the next letter.

## Symbol search (workspace/symbol)

The search finds a part of a name (2.13): `rule` finds `TDiscountRule`. Order: the name itself, names that begin with the text,
names with a word that begins with it, names that contain it; in each group the project before the library, then the shorter name.
A text of one or two letters finds only names that begin with it. One answer holds at most 100 symbols of the project and 50 of the library;
parameters and locals are left out. When nothing contains the text, similar names are shown.

## Reaching it in the IDE

CLI+internal: the plugin starts this process itself, from
`TDragLintLspClient.StateText (DragLint.Plugin.LspClient.pas)`. There is no menu item -- the IDE
launches the `lsp` server automatically as a background stdio process, not
via a user-facing command.

## Messages the server sends, and where RAD Studio shows them

The server reports a configuration problem as `window/showMessage` (`window/logMessage` for a plain note).
Since 2.5 the RAD Studio plugin writes each text to its log (About > Open Plugin Log) and puts the ones you can act on in the
IDE's Messages pane too. Never a dialog box, and the same text only once per IDE session per project.

| Message | Level | In RAD Studio |
|---|---|---|
| `no library index for platform ...` | warning | Messages pane + log |
| `re-index of ... failed`, `... answers may be incomplete` (index not resolved) | warning | Messages pane + log |
| invalid target compiler, linted at the default target | warning | Messages pane + log, once per project whatever the file |
| `settings ignored: ...` ([[project-settings]]) | warning | Messages pane + log, every time the server sends it |
| `no project is known for ...` | info | Messages pane + log; the pane says to open the project instead of naming the VS Code command |
| `... has no index here ...` (with the `index` command to run) | info | Messages pane + log |
| `re-index in progress for ...` (ends by itself) | warning | log |
| a stale `.dlcontext.json` (the `.dproj` is read instead) | warning | log |
| `using the ... library from context defaults` | warning | log |
| `no platform is known for ...`, `... belongs to several projects` | info | log |
| `libraryDb ... not found; using ...` (`window/logMessage`) | info | log |

A warning not in this table goes to the Messages pane, another info text to the log.
## What it needs

An index IS required. The project's DB lives at
`<project folder>\_D-RAG\<project file>.sqlite`; run
`drag-lint resolve-dbs --project <X.dproj>` if unsure.

## Example

Illustrative only:

```
drag-lint lsp --db C:\Projects\MyApp\_D-RAG\MyApp.sqlite
```

This is the same command the plugin runs in the background to serve the
editor's language features for `MyApp`.

## Switching RAD Studio to the proxy and back

`drag-lint-switch --delphi --status|--on|--off [--profile <name>]` registers drag-lint as a language server of
RAD Studio 37.0 and selects it for Pascal, or restores the previous server. Off by default. The steps, the two
registry places and a known completion limit: [lsp-proxy-merge](lsp-proxy-merge.md).
## Switching VS Code's Delphi MCP entry off and on

`drag-lint-switch --vscode --status|--on|--off [--workspace <dir>]` toggles
`servers["delphi-lsp"]` in `<dir>\.vscode\mcp.json` (default `<dir>` = current
directory). `--off` writes a whole-file backup `mcp.json.draglint-<yyyymmdd-hhmmss>.bak`
next to it and removes only that entry; `--on` restores the entry from the newest
backup, or from `--template <file>` (a JSON file holding the entry) when there is
none. Exit 0 = done, 1 = already in that state, 2 = VS Code (`Code.exe`) is running
(file untouched), 3 = failure (e.g. no backup and no template). Workspace file only:
the user-level registration in `state.vscdb` is not read or written. Guard:
`tests\autotest\run_lsp_switch_vscode_guard.ps1`.

Limits: a mcp.json containing comments (JSONC) cannot be parsed, so the tool exits 3 and leaves the file untouched. The rewritten file is JSON-equal to the original, not byte-equal (indentation is normalised to 2 spaces); the untouched original is kept in the .bak.

## Project context

Each opened file gets a context -- project, platform, config -- and the LSP answers it from that project's index plus that platform's library index only, as the Delphi IDE does. Another project's index never answers hover, definition, references, completion or caller counts, even when several indexes are open.

First hit wins, per field:

1. explicit startup `--project` / `--platform`;
2. the client: `initializationOptions` `{project, platform, config}`, `workspace/didChangeConfiguration` section `dragLint` (same keys), `workspace/executeCommand` `draglint.setContext` with `arguments: [{project, platform, config}]`, or -- in `--proxy` mode -- the `<Project>.delphilsp.json` the IDE names (`settingsFile`). `project` may also name a `*.dlcontext.json`;
3. the owning `.dproj`: the index that holds the file's path (manifest order; several: the first, and an info message says which), else the sole `.dproj` in its folder. Platform: its active selection, else `<Project>.delphilsp.json`, else the manifest's `defaultPlatform`, else `Win32` -- the order `index` takes (since 1.49 the platforms the project merely declares no longer decide: before, `Win64` if targeted). A section's bare `.dpr` takes the `.dproj` of its name, then its own `.dlcontext.json`;
4. the nearest `<Base>.dlcontext.json`, only when no `.dproj` exists (a stale one, whose `.dproj` changed, is bypassed);
   then, for a unit no index holds (a worktree, a unit not indexed yet, an index mid-rebuild), the project file that LISTS that exact path (`DCCReference`, `.dpr` `in '...'`), searched from the unit's folder up to the repository root, in each folder and its immediate sub-folders. The project is named; another checkout's index is not borrowed, and an info message gives the `index --project` command. Read once per folder and project file, not per request; a folder is listed again when its write time (or a listed sub-folder's) changes, and a file with no project re-checks those folders at most every 2 s, so a project file created while the server runs is found without a restart (1.48);
5. `%LOCALAPPDATA%\drag-lint\context-defaults.json` (read only; `DRAGLINT_CONTEXT_DEFAULTS` overrides the path);
6. the placeholder `Win64`.

The library DB for the platform: an explicit `--db library-<Platform>.sqlite`, else the context file's `libraryDb`, else `libraries.<Platform>.libraryDb` in the defaults file, else what `resolve-dbs` resolves. A private engine copy (not at a deployed location) whose own `drag-lint.json` declares an `outDir` ignores a defaults library outside that `outDir` and says so on stderr. An explicit `--db` list that names no `library-<Platform>.sqlite` does not shut the library out: the active platform's library still comes from the context defaults (that platform only; the notice says `library from context defaults`). No library DB for the platform -> library answers are refused, never taken from another platform. Opened sets (project DB + library DB) are kept in an LRU of 3.

What you see:

- `window/showMessage` at info level, once per FOLDER and reason, saying what to do: no project known (`dragLint.selectProject`, `draglint.setContext` outside VS Code, or a `.dlcontext.json`), platform defaulted (`dragLint.selectPlatform`, same), a file several projects hold, a project with no index here;
- `window/showMessage` as a warning, once per file and reason: no library index for the platform, a stale `.dlcontext.json`, a re-index in progress or failed;
- `window/showMessage` as a warning, once per file and request (2.7): `drag-lint: SKIP <path>: ...`, a file another program holds. The server waited up to half a second for it and answered without it, or answered an edit request with an error. It is never a diagnostic, and the next request reads the file again;
- a hover footer `context: <project|none> -- <platform> [default]`, followed by the same notice text;
- a `draglint/context` notification `{uri, project, platform, config, source, notice}` on open and after every context change, for a status bar; `level: "info"` when the notice holds only advice, which VS Code does not paint as a warning. `source` is the step that won: `startup`, `client`, `dproj`, `dlcontext`, `defaults` or `placeholder`.

A project index that needs re-resolve (library-first resolve) is re-indexed by a separate `drag-lint index --project <dproj> --db <db>` process in the background -- one run per DB, never retried after a failure. Answers continue meanwhile; when it exits the index is reopened, the notice clears and diagnostics are republished. Not in `--proxy` mode.

Guards: `DLTester DLT.T170ba.LspContextIsolationGuard`, `DLTester DLT.T170ba.LspContextReindexGuard`.

## Diagnostics for a file no index owns

Plain `drag-lint lsp` publishes lint findings for every opened file. When no loaded index owns the file (for example another worktree's copy of a unit), the findings are computed from the buffer alone and are tagged `source: "drag-lint (unowned)"` instead of `"drag-lint"`, so you can tell they are not backed by a project index. Owned files keep `"drag-lint"`. Guard: `DLTester DLT.T4fs4.LspUnownedLabelGuard`. Hover and definition for such a file still answer (from its own parse plus the context stores); the hover footer says `(from <db>; file not in this project)` (LSP-UNOWNED, 1.42; guard `DLTester DLT.T4fs3.LspHoverUnindexedFile`).

## Clearing diagnostics
 server clears what it published: on `textDocument/didClose` and on `workspace/didChangeWatchedFiles` entries of type 3 (Deleted) it publishes an empty `diagnostics` array for the same uri string the client used, so a closed file, or one deleted without ever being closed (a removed git worktree), disappears from the Problems panel instead of keeping its last warnings. The VS Code extension registers a `**/*.{pas,dpr,dpk,inc,dfm}` watcher so deletions reach the server; Created/Changed events on a `.pas`/`.dpr`/`.dpk` the client has not open re-lint it from disk (see [[vscode-extension]]; guard `DLTester DLT.T4fs6.LspWatchPascalGuard`). Guard: `DLTester DLT.T4fs2.LspClearDiagsGuard`.
