# drag-lint (Delphi) for VS Code

Code intelligence for Delphi: explains, checks, documents and refactors your projects.

Delphi / Object Pascal language features in VS Code, backed by the
[drag-lint](https://github.com/) AST index rather than by text search: hover,
go-to-definition, find-references, workspace symbols, completion and signature
help.

The extension is a thin client. All of the intelligence lives in the drag-lint
engine (`drag-lint.exe`), which speaks LSP and answers from the same SQLite
indexes the CLI and the Delphi IDE plugin use.

## Requirements

The drag-lint engine on the machine. By default the extension uses the one that
`drag-lint-setup` installed. For an engine from a zip or from a source checkout, set
`dragLint.engineSource` to the full path of its `drag-lint.exe`.

Databases are auto-selected from the `drag-lint.json` manifest beside that exe,
so the extension follows whatever the manifest currently says -- including
per-project `_D-RAG` indexes -- with no configuration.

## Why the extension runs a private COPY of the engine

A running language server holds an execute lock on its own image. When VS Code
ran the deployed engine directly, a live VS Code session made
`build_draglint_win64.bat` fail to stage a fresh build -- the engine could not
be overwritten while the editor was open.

So the extension copies the engine to its own storage and runs the copy. The
Delphi IDE keeps the deployed binary; VS Code deliberately sits a few builds
behind, and rebuilds are never blocked.

The copy is refreshed only when the extension activates (VS Code start, window
reload, or the first Pascal file opened) -- never mid-session. **After an engine
rebuild, the copy is stale until you reload the window** or run
**drag-lint: Update Engine Copy Now**.

## Commands

| Command | What it does |
|---|---|
| `drag-lint: Restart Language Server` | Restarts the LSP client and its engine process |
| `drag-lint: Refresh Problems` | Re-lints from disk every file that currently shows a drag-lint problem (no restart) |
| `drag-lint: Update Engine Copy Now` | Refreshes the private engine copy immediately |
| `drag-lint: Apply RAD Studio Colours (Pascal only)` | Reads your RAD Studio editor scheme and applies it to Pascal files via `editor.tokenColorCustomizations`. Instant, no reload, leaves other languages alone |
| `drag-lint: Generate Theme From RAD Studio Colours` | Rebuilds the **Delphi IDE (drag-lint)** theme from your current IDE scheme (offers a window reload) |

## Settings

| Setting | Default | Meaning |
|---|---|---|
| `dragLint.engineSource` | empty: the engine of the setup | The binary the private copy MIRRORS FROM |
| `dragLint.engineUpdate` | `onActivate` | When the copy is refreshed: `onActivate`, `manual`, or `off` |
| `dragLint.engineStaleAction` | `notify` | What to do when a newer deployed engine exists: `notify` (notice + button, never swaps) or `auto` (opt-in, see below) |
| `dragLint.engineUpdateIdleMinutes` | `5` | Idle minutes before `auto` may swap |
| `dragLint.delphiLsp` | `false` | Run `lsp --proxy` in front of RAD Studio DelphiLSP (compiler diagnostics + hover next to drag-lint). Needs a `*.delphilsp.json` in the workspace; see docs/wiki/lsp-proxy-merge.md |
| `dragLint.delphiLspMerge` | all five `--merge-*` | Which merge flags the proxy gets; `[]` = plain relay |
| `dragLint.delphiLspConfig` | *(empty)* | Path of the `.delphilsp.json` to use (empty = first one in the workspace) |
| `dragLint.serverPath` | *(empty)* | Absolute path to an exe to run AS-IS; disables the copy |
| `dragLint.databases` | *(empty)* | Explicit `--db` paths; empty means auto-select from the manifest |
| `dragLint.colors.bdsVersion` | `auto` | Which RAD Studio install the colour commands read, e.g. `37.0`; `auto` picks the newest |
| `dragLint.trace.server` | `off` | Log the LSP conversation to the `drag-lint` output channel |

`dragLint.engineStaleAction` = `auto` (v1.6.14, opt-in) runs **Update Engine Copy Now** by itself when a newer deployed build is seen, but only when no Pascal editor has unsaved changes, the window has been idle for `dragLint.engineUpdateIdleMinutes`, and no engine hold is active; otherwise it waits for the next check. It needs `dragLint.engineStaleNoticeMinutes` above 0. This relaxes DEC-14 (a live server is never swapped underneath you) on opt-in only; the default `notify` keeps it. The language server restarts once on a swap.

Setting `dragLint.engineUpdate` to `off`, or pointing `dragLint.serverPath` at
the deployed path, restores the pre-1.4 behaviour -- VS Code and the Delphi IDE
then always run the identical file, and a live VS Code session blocks engine
rebuilds again.

## Syntax colouring

Since **v1.5** the extension ships a Pascal TextMate grammar. Before it, nothing
coloured Pascal in VS Code: this extension contributed no grammar, VS Code has no
built-in Pascal grammar, and the `begin`/`end` colours you may have seen were
bracket-pair colourization, not highlighting.

It also ships the theme **Delphi IDE (drag-lint)** (`Ctrl+K Ctrl+T`), which is
GENERATED from `HKCU\Software\Embarcadero\BDS\<ver>\Editor\Highlight` -- your
own IDE scheme, so the match is literal rather than approximate. Prefer to keep
your VS Code theme? Run **drag-lint: Apply RAD Studio Colours (Pascal only)**
instead: it recolours Pascal files only and applies with no reload.

For pure IDE fidelity also set `"editor.bracketPairColorization.enabled": false`
-- it overrides theme colours on `begin`/`end` and brackets.

A TextMate grammar is a regex cascade, so it disagrees with drag-lint's own
tree-sitter parse in the corners (generics vs comparison, nested `{$IFDEF}`,
`asm` bodies). `textDocument/semanticTokens` fed by the real parse is the fix,
and VS Code layers it OVER a grammar -- a complement, not a replacement.

Do not also install a third-party Pascal extension: a second one declaring
`source.pascal` conflicts with this grammar.
## Project and platform context

Settings `dragLint.project`, `dragLint.platform`, `dragLint.config` choose which project index and platform library the server answers from (empty = auto-detect). Commands **drag-lint: Select Platform** and **drag-lint: Select Project** change them and tell the server at once (`workspace/executeCommand draglint.setContext`). The status bar shows the resolved context (`DL: App | Win64 | Debug`; warning colour when the server reports a notice); click it to pick a platform. Needs a server that sends the `draglint/context` notification; otherwise it reads `DL: context unknown`.

**drag-lint: Open Project Explorer** writes one HTML page with the areas, units and classes of the current project and opens it in your browser. It offers to build or update the index when that is missing or old. Needs drag-lint 2.0.

**drag-lint: Open Interactive Graph** writes the clickable graph page of the current project (units coloured by community, search, a panel per unit, drill-down into its classes and routines) and opens it in your browser. Same questions as Open Project Explorer about a missing or old index. Needs drag-lint 2.2.

Code lenses: above each routine the server shows `N callers` and, when the routine raises or handles exceptions, `raises N types, handles M types`. Clicking the exception lens lists its raise and handler sites in a quick pick (`workspace/executeCommand draglint.exceptionFacts`, engine 1.49 or later); picking one jumps to it. `lsp --no-exception-facts` turns the exception lens and the hover `Raises:` line off.

Hover, fast then complete (engine 1.52 or later): the declaration, doc and signature show at once; the slow lines (analysis facts, `Raises:`, a variable's `Init:` / `Set by:` writers) appear below them a moment later. Moving the pointer away cancels the slow part in the engine. An older engine answers in one piece, as before.

Disable a rule for this unit or this project: on a drag-lint finding, the quick fix (light bulb) lists `drag-lint: disable <rule> in this unit...` and `... in this project...` after the fixes. Type a reason; the extension runs `drag-lint rules disable` (the override goes into the project's `drag-lint-lint.json` with the reason and today's date) and re-lints the files with findings. `drag-lint rules enable` undoes it.

## Packaging

From this directory:

```
npm install
npm run package
```

The `.vsix` is written to `dist\` at the repository root. Install it with:

```
code --install-extension <path to the .vsix>
```

## License

MIT -- see `LICENSE`.
