# lsp-proxy-merge

The LSP stream's feature page: the DelphiLSP proxy merge and the three other
LSP-owned features (protocol extensions, full rule set on save, the VS Code
switch). The full flag reference is [lsp](lsp.md); this page says what each
feature is for and how it was verified.

## Proxy merge

`drag-lint lsp --proxy` relays every message between the editor and RAD Studio's
DelphiLSP. Five opt-in merge flags add drag-lint answers to DelphiLSP's, so one
session shows the compiler's errors and drag-lint's findings together; two more
flags tune the proxy itself:

| flag | effect |
|---|---|
| `--merge-diagnostics` | drag-lint findings appended to `publishDiagnostics`, tagged `source: "drag-lint"` |
| `--merge-completion` | drag-lint items unioned into the completion reply, keyed on label and kind |
| `--merge-hover` | drag-lint hover facts of the same symbol appended after a `---` rule |
| `--merge-definition` | drag-lint locations when DelphiLSP answers null or empty; also references and workspace symbols |
| `--merge-navigation` | type and call hierarchy, type definition, document highlight and folding answered from the index, for each provider DelphiLSP does not advertise |
| `--merge-budget-ms` | per-frame time budget, default 300 |
| `--typefacts-on-save` | on every save, ask the DelphiLSP this proxy already relays for the saved unit's doubtful sites and store the answers in the [type-facts sidecar](typefacts) (see below) |
| `--typefacts-budget-ms` | budget of one save for `--typefacts-on-save`, default 2000 |
| `--no-project-settings` | do not give DelphiLSP the project settings (see [Project settings for DelphiLSP](#project-settings-for-delphilsp-170)) |
| `--delphi-lsp-bits` | `32` forwards to the 32-bit DelphiLSP, `64` (default) to bin64 |

**Type facts on save (2.2).** With `--typefacts-on-save --db <project index>` the proxy asks its own DelphiLSP (no second one is started) a hover for each doubtful site of the unit just saved, one request at a time, and writes the answers to the same sidecar and keys as the `typefacts` verb (the first `--db`, or `--facts <file>`). The hover replies never reach the client. A unit with no doubtful site costs no request; a site whose stored fact is still valid is not asked again; a unit the index has not re-read since the save (its file is newer than its index row) is skipped, because its positions would not match. After the budget of one save (default 2000 ms, `--typefacts-budget-ms`) the proxy stops without a message to the client and counts the save incomplete. At the end of the session one stderr line reports `saves`, `nosites`, `cached`, `asked`, `answered`, `null`, `error` and `incomplete`. Off by default; with the flag off nothing is constructed and every frame takes the plain relay path. Unlike the verb it sends no definition request, so a hover without a declaration link keeps an empty declaration path.

With every merge flag off the proxy relays DelphiLSP's bytes unchanged. Merging
fails open: a handler that overruns the budget, raises or finds no index makes
the proxy forward DelphiLSP's original bytes.

The merged findings are linted from the preprocessed text, exactly as plain
`drag-lint lsp` and `drag-lint lint` lint it: `{$IFDEF}` branches are resolved
with the platform built-ins, or with the defines of the `.dproj` that owns the
file (`--project` wins), so an inactive branch never adds a parser error. Both
modes run one shared setup; the proxy runs it on a merge thread before the index
is opened, so its startup still opens no index.
Guard: `DLTester DLT.T4fs4.LspProxyPreprocessGuard`.

`--proxy --merge-diagnostics --full-rules` (1.52.3): after each quick lint the
full rule set runs out of process, as plain `lsp --full-rules` does, and its
findings replace the quick set in the merged publish (the CLI `lint` count).
The merge flags do nothing without `--proxy`.

A lint is never dropped by a full queue (1.52.3): hover, completion and
definition jobs wait in one queue of at most 8, and a ninth is
dropped; a lint is always queued (one per file at a time), so a burst of hovers
right after opening a file cannot leave it without drag-lint findings.
Guard: DLTester twin `DLT.V170bb.LspProxyMergeDiagnostics` case (n) (`tests\dltester\areas\v170bb`; it replaced `run_lsp_proxy_merge_diagnostics_guard.ps1` in 1.70.1).

Guards: `tests\autotest\run_lsp_proxy_*_guard.ps1`.

### Hover does not wait for a search (2.10)

The proxy works on two threads, each with its own connections to the index. One answers hover, completion and
definition. The other does what can take seconds: references, workspace symbols, the calls of `--merge-navigation`
and the lints. A hover sent during a long references search gets its answer inside `--merge-budget-ms`, not the
text "analysing".

* An edit reaches both threads in its place between the requests: a request is answered from the text you had when you sent it.
* A hover part that was computed before an edit is not used after the edit.
* After a re-index both threads open the new index. An index that another process writes (a `drag-lint index` run beside the editor) is noticed at the next hover; hover, completion and definition go on during the run.
* When the editor ends the session, a search or lint that still runs is given up. It does not hold the process.

DelphiLSP answers signature help itself; the proxy relays that answer unchanged.

Guard: `DLTester DLT.V300r2.Lanes`.

### Which symbol the merged hover describes (2.0)

DelphiLSP's hover starts with a link to the declaration. `--merge-hover` looks that file and line up in the index and
appends the facts of the symbol with the name under the cursor that is declared or implemented there. Up to 1.70 the
symbol was chosen by name, and a method, `Result` or `Length` could get the facts of a namesake.

* No link, no such symbol in the index, or two of them on that line: nothing is appended.
* After you insert or delete lines, the index still has the old line numbers. Symbols below the edit then get no
  drag-lint part until the file is saved and indexed again.
* The summary, parameter, return, remark and `Called from` lines that DelphiLSP already shows are not repeated.
* DelphiLSP has no hover at all: drag-lint's own hover stands alone, as before.
* The work starts when DelphiLSP's reply arrives, and `--merge-budget-ms` counts from then.

`--db` names the whole index set for the proxy, as for plain `lsp`. An engine with `"isolated": true` in its own
`drag-lint.json` also ignores the libraries of the user's context defaults.

Guard: `tests\dltester\areas\v171hoverlink`.
## Protocol extensions

Without a proxy, `drag-lint lsp` answers from the index: `textDocument/documentSymbol`,
`implementation`, `declaration`, `prepareRename` / `rename`, `codeLens` (caller
counts), `semanticTokens/full`, `inlayHint`, `workspace/executeCommand`
(`draglint.showCallers`) and the `draglint/ping` request. The per-method
behaviour is in [lsp](lsp.md).

## Full rule set on save

`drag-lint lsp --full-rules` runs `drag-lint lint "file" --json` on save, so the
editor shows the same findings as the CLI, including `dl:ok` review markers.
Without the flag the server keeps its small built-in check set unchanged.
With `lsp --proxy --merge-diagnostics` it applies to the merged set (see above).

### From a save to the new findings

The full check of a saved unit takes some seconds. What the editor shows until its
answer is there (2.15), the same in `lsp --full-rules` and in `lsp --proxy
--merge-diagnostics --full-rules`:

| Event | What is shown |
|---|---|
| Edit | Nothing is sent: the editor moves what it shows with the text. When something has to be sent while the editor has unsaved text (the answer of a running check, findings of DelphiLSP), each finding goes to its line in that text. One whose first or last line was changed is left out. |
| Save | The findings of the last full check stay, each at its line in the saved text. One whose first or last line was changed or deleted goes at once. What the quick check can judge is judged anew at once: a repaired finding goes, a new one comes. The answer of the full check then replaces all of it. |
| Another save while the check runs | That check is ended and its answer is never shown. |
| Close | All findings go and a running check is ended. When the unit is opened again, nothing old is shown. |
| The check fails | Nothing newer will come, so the old findings go. The quick check stays, with the notice `full-check-missing`. |

A line keeps its place only when it is the same line, character by character. A message
that names another line in its text may name the old one until the check has answered.
Until 2.14 `lsp --full-rules` took the findings away for the time of the check, and the
proxy left them at the line numbers of the text before the save.

Guard: `tests\battery.bat run --run DLT.V315lspend.Held`.

## VS Code extension: DelphiLSP proxy (1.6.8)

The drag-lint VS Code extension starts plain `lsp` by default. Setting
`dragLint.delphiLsp` = `true` makes it start `lsp --proxy` plus the flags of
`dragLint.delphiLspMerge` (default all five `--merge-*` flags; an empty list is a
plain relay), then the usual `--db` pairs and `--full-rules` (applied to the
merged diagnostics since 1.52.3). The args line is written to the drag-lint output channel. Changing
either setting restarts the server.

What DelphiLSP needs to start (measured headless against
`Studio\37.0\bin64\DelphiLSP.exe`, 2026-11-20): the proxy finds `bin64\DelphiLSP.exe`
itself, but DelphiLSP learns the project only from a
`workspace/didChangeConfiguration` carrying the `settings` of the IDE's
`<Project>.delphilsp.json` (RAD Studio writes it when the project is opened).
Without it DelphiLSP publishes no diagnostics and hover answers null. The
extension sends it after every server start and when the active Pascal unit
changes project, and shows a warning when none is found. It picks, in order:
`dragLint.delphiLspConfig`; the `*.delphilsp.json` nearest the active unit
(walking up to the workspace root); the config it already sent, when the active
unit has no usable nearest one; the first one found in the workspace. Files
under `.claude`, `worktrees`, `node_modules` and `.git` are never picked, so a
unit opened from a stale agent worktree does not move DelphiLSP to that
worktree's project or to an unrelated one (1.52.3). The `.delphilsp.json` must
carry the unit search path (`-U`/`-I` in `dccOptions`); a file without it gives
`F1027 Unit not found: 'System'` from DelphiLSP.

Exit code (1.52.3): `lsp --proxy` exits with DelphiLSP's exit code, except after
the client's `shutdown` request: then it exits 0 and writes DelphiLSP's code to
stderr. DelphiLSP itself (Studio 37.0) exits `0xC0000005` or 1 in about a third
of sessions after a correct shutdown/exit, with or without a config; that was
the "access violation at shutdown" seen in the proxy, and it is not drag-lint's.

If DelphiLSP dies BEFORE a `shutdown` (it crashed, or something killed it), the
proxy still exits with DelphiLSP's code and now also writes one stderr line:
`drag-lint lsp --proxy: DelphiLSP exited with code 0x... before the client's
shutdown request (it crashed or was killed)`. Code `0xFFFFFFFF` (VS Code shows
`4294967295`) means DelphiLSP was terminated from outside: on 2026-11-21 the
proxy tests killed every DelphiLSP on the machine, including the one under VS
Code. Those tests now kill only DelphiLSP processes they started themselves.

## RAD Studio switch (off by default)

`drag-lint-switch.exe` makes RAD Studio 37.0 use the proxy for Pascal, and undoes it:

```
drag-lint-switch --delphi --status
drag-lint-switch --delphi --on --exe "<engine folder>\drag-lint.exe" --params "lsp --proxy --merge-diagnostics --merge-completion --merge-hover --merge-definition"
drag-lint-switch --delphi --off
```

Two registry places decide this, both under `HKCU\Software\Embarcadero\BDS\37.0`
(`--profile <name>` for an IDE started with `bds -r <name>`):

| place | meaning |
|---|---|
| `LSP\UserDefined\drag-lint` | the server is registered: executable, parameters, timeout |
| `Editor\Source Options\Borland.EditOptions.Pascal`, value `Insight Manager` | the server RAD Studio really uses for Pascal; stock value `Borland.CodeInsight.LSP.Pascal` |

* `drag-lint-switch --delphi --on` writes both and remembers the value it replaced. Until 1.69.0 it wrote only the first, so RAD Studio
  kept its own server while the switch said `on`; the same command without a server path completes such a
  registration. While it is on, the same command with another `--exe` or `--params` changes the registration (since 2.13; before,
  it answered `already on` and kept the old command line); the one you do not give stays.
* `drag-lint-switch --delphi --off` puts the remembered value back exactly (also an empty or an absent one) and removes the registration. A
  server you chose in the IDE later is left alone. Nothing remembered: the stock value. It
  first writes a `.reg` backup; importing that file switches it on again.
* `drag-lint-switch --delphi --status` prints the registered command, the selected server and `active for Pascal: YES` or `no` with the reason.
* Close RAD Studio first (exit 2 otherwise): it reads these values when it starts and writes them when it
  ends. A profile RAD Studio never saved has no editor options; switching on then fails (exit 3) and writes nothing.

RAD Studio sends a server registered this way no project settings; the proxy supplies them (next section).

Guard: `tests\dltester\areas\v1691mergeproxy`.

## Project settings for DelphiLSP (1.70)

DelphiLSP learns a project only from a `workspace/didChangeConfiguration` message with the project file, the compiler
options and the unit list. RAD Studio sends it to its own DelphiLSP right after `initialize`. The command line and the
initialize options name no project, and a server registered with `drag-lint-switch` gets empty options and no such message.
Without it, completion after `Ta` gave 2 items; with it, 1183 (measured 2026-12-16).

`lsp --proxy` therefore sends the message itself, with the `settings` of the project's `<Project>.delphilsp.json`, or with
settings it makes from the `.dproj` when that file is missing, unusable or older than the `.dproj` (2.16):

* **When:** before the first Pascal file the client opens, when the file in use belongs to another project, and when
  the `.delphilsp.json` or the `.dproj` changed on disk.
* **Which project:** the one whose `.delphilsp.json` or `.dproj` lists the file. A file that no project lists keeps the current
  project; if there is none yet, the nearest folder upwards that holds a `.delphilsp.json` or exactly one `.dproj` decides. A `.dpr` or `.dpk` is
  used only with its own file.
* **The client wins:** once the client sends settings with `dccOptions` or `settingsFile` (as the VS Code extension does),
  the proxy sends none for the rest of the session.
* **No settings possible:** nothing is sent and the proxy is a plain relay. One line on stderr, and in the trace as `NOTE`, says why,
  and the reason stands as a warning (`project-settings`) at the first line of each open file of the project, because completion is then almost empty. It goes away when settings are there. An editor that shows messages of a server also gets it once as `window/showMessage`; RAD Studio shows none of those.
* **A file older than the `.dproj`** is used only when settings cannot be made from the `.dproj`, and the line says that it is older.

### Settings made from the .dproj (2.16)

No file is written: a `.delphilsp.json` that RAD Studio wrote is never changed, and none is created. The settings live in the proxy.

* **What DelphiLSP needs** (measured with 37.0, one field left out at a time): `project`, `dllname` and `dccOptions`; without any of the
  three it answers nothing. `browsingPaths` adds the documentation text to a hover. All nine fields RAD Studio writes are sent.
* **Where the compiler options come from:** from RAD Studio's own build rules. The proxy asks `msbuild` for the command line of the
  compiler and gives it a text file in the place of the compiler, which Windows refuses to start, so nothing is compiled, no file of the project is written and no build event runs.
  It takes about a second, once for each state of the `.dproj`, and stops after 20 seconds. The options were equal to those
  RAD Studio wrote for every project compared, except for `-LU` (the packages), which is added.
* **Platform and configuration:** the ones the `.dproj` names as active; Win32 and Win64 only. A change made in RAD Studio counts when the
  project was saved.
* **Not made, with the reason in the message:** the main source is missing, RAD Studio 13 is not found, `msbuild` reports an error, or the
  project brings build steps of its own that would run here (a target tied to a step other than an ordinary build step, `InitialTargets`,
  `TreatAsLocalProperty`, a `UsingTask`, a changed `...DependsOn` list, an import from a folder that is not known). Opening a unit must not start a program a project file names.

RAD Studio writes its file when **Generate LSP Config** is on in its Code Insight options **and its own server is the one
selected for Pascal**. While the proxy is selected it writes none (seen in RAD Studio 13, 2.13). Until 2.15 a new project therefore
had two entries (`nil`, `not`) as completion, no hover and no definition; since 2.16 nothing has to be done for it. Where settings cannot
be made: `drag-lint-switch --delphi --off`, open the project once in RAD Studio, close it, then `--on`. Check the `NOTE` lines of `--trace <file>` when completion looks too short. A message the proxy
sent is in the trace as `P>S`. `--no-project-settings` switches all of this off. DelphiLSP's answers are relayed unchanged
either way.

Guard: `tests\dltester\areas\v170proxyset`.

## Findings of a form (2.16)

With `--merge-diagnostics --full-rules` the full check of a unit also reads its form. Those findings are published for the `.dfm` / `.fmx`
file, with the lines of that file, and are taken away when the unit is closed. Before, they stood at the same line numbers of the unit.

## VS Code switch

`drag-lint-switch.exe` switches VS Code's Delphi MCP entry off and on
(`drag-lint-switch --vscode --off` / `--on`), keeping a whole-file backup of the `mcp.json` it edits. See the end of
[lsp](lsp.md).

## Verification

The proxy merge and the extensions are covered by fixture guards that drive the
built engine over stdio with a stub DelphiLSP; each names a positive control so
that a silent run cannot pass with the feature off. Run the targeted set with
`tests\autotest\run_lsp_*_guard.ps1`.

## VS Code extension 1.6.10 and proxy delivery (1.52.2-alpha)

This section records the state after the heading above was written. The 1.6.8 section still
describes the `dragLint.delphiLsp` setting correctly; the extension version is now 1.6.10.

- Version history: VS Code 1.6.8 and 1.6.9 carried the `dragLint.delphiLsp` setting (it runs
  `lsp --proxy`, with `delphiLspMerge` and `delphiLspConfig`) and push `.delphilsp.json` to DelphiLSP.
  The config pick skips worktrees and `node_modules` and prefers the nearest json of the active unit.
  Version 1.6.10 is the extension build that ships with 1.52.2-alpha (`editors/vscode/drag-lint/package.json`).
- Diagnostics: in `lsp --proxy`, drag-lint's part of a merged answer is delivered late, never dropped.
  Live confirmation in VS Code is owner card A; until it is run, the fix is verified by the fixture guards only.
- Hover: the null-hover root cause in `lsp --proxy` is fixed, an overloaded routine is chosen by argument
  count, and the publish race is closed.
