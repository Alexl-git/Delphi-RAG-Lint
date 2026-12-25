# Setup installer

`drag-lint-setup-<version>.exe` installs the whole drag-lint tool set in one go:
the engine, its rules and parser DLLs, the `draglint://` helper, the DL Console,
Graphviz `dot`, the RAD Studio plugin, ConvRulesEditor, drag-lint-graph and YADF. It is an Inno
Setup 6 installer; **status: experimental** until it has passed a clean-machine
test.

For the manual, zip-based route see [Installation](Installation.md).

## What you choose

**Who it is for.** The first page asks *Just for me* (the default -- no admin
rights, installs under `%LOCALAPPDATA%\Programs\drag-lint`) or *All users*
(Windows asks for admin rights, installs under `Program Files`). The IDE plugin
registration and the `draglint://` links are per user in both modes.
Per user means the account that RUNS setup: if Windows asks for a different
administrator account, the plugin and links are registered for that account,
not yours -- install *Just for me* from your own account instead.

**Components.** Everything is ticked in a full install.

| Component | What you get |
|---|---|
| engine, rules and tools | always installed: `drag-lint.exe`, its rules and parser DLLs, the tools beside it (`drag-lint-config.exe`, `dl-project-setup.exe`, `drag-lint-switch.exe`, the `draglint://` helper `drag-lint-open.exe`, the chart viewer `drag-lint-view.exe`, `dl-field-repo.exe`, `dl-field-repo-std.exe`), the data modules in `bin\modules`, `bin\casts.castlib`, the starter rule books in `bin\convrules` and the IDE help line's `bin\help\dl\index.json`. The charts are answered by the engine; no chart script file is installed |
| ConvRulesEditor | the conversion-rules editor |
| DL Console | `dl-console.exe`, a window for every drag-lint command, with a **DL Console** entry in the Windows Start menu -- see [DL Console](dl-console.md) |
| drag-lint-graph | the call-graph tool |
| Graphviz dot | `dot.exe` and its DLLs -- the charts need it |
| IDE plugin (32-bit IDE / 64-bit IDE) | the `drag-lint` menu in RAD Studio 13 |
| YADF formatter | `YADF.exe` and `YADFSetup.exe` (its settings editor) |
| YADF IDE plugin (32-bit IDE / 64-bit IDE) | YADF's RAD Studio menu and Options page |
| VS Code extension | installed through `code` when VS Code is there; else the file `vscode\drag-lint.vsix` stays in the install folder, and in VS Code **Extensions: Install from VSIX...** installs it |
| WebView2 Runtime | offered only when it is missing: Microsoft's bootstrapper, shipped in the setup, downloads and installs it from Microsoft. Windows 11 has it already |

**Selection types:** *Full installation*, *No RAD Studio 13 (Delphi 5 to 12, VS Code, AI tools)* -- everything but the
IDE plugins, preselected on a first install when no RAD Studio 13 is found -- and *Custom*.

**Not in the setup** (the last page before installing names those not found, with the download page): the Firebird
client (only for reading a live Firebird database), the Borland Database Engine (only for Paradox tables) and Git (only
for change history). VS Code, RAD Studio and other editors are yours; see `licenses\THIRD-PARTY-NOTICES.txt` in the
install folder.

An IDE plugin is offered only for an IDE that is actually installed: on a
machine without RAD Studio 13 those lines are greyed out and say why. A BPL
loads only in the IDE version it was built for, and this release builds for
RAD Studio 13 (37.0) only.

**Folders** inside the install folder:

| Folder | Holds |
|---|---|
| `bin\` | the engine and tools, the 32-bit IDE plugin, `rules\`, `convrules\`, `modules\` (32-bit Paradox module in `modules\x86\`), `help\dl\` |
| `bin\x64\` | the 64-bit IDE plugin |
| `bin\graphviz\bin\` | `dot.exe` |
| `yadf\`, `yadf\x64\` | YADF and its IDE plugins |
| `licenses\`, `docs\` | licence texts; the chart wiki-block authoring page |

**The index manifest (`drag-lint.json`)** is not in the install folder. Setup writes a
starter manifest with no projects to `%APPDATA%\drag-lint\drag-lint.json`, with library
indexes under `%LOCALAPPDATA%\drag-lint\library` ([installed layout v2](installed-layout-v2.md)).
An existing file is never overwritten. Upgrading an older install that kept
`bin\drag-lint.json`, setup runs `drag-lint manifest migrate --apply` instead, which moves
it to the user profile (the old file is renamed, not deleted). With the variable
`DRAGLINT_LAYOUT=v1` set, the migration is refused and the old layout stays.

**Tasks.**

* *Register draglint:// links* (ticked) -- clicking a node in a chart opens that
  line in the IDE. If links are already registered, setup asks before replacing
  them.
* *Register drag-lint as an MCP server* (not ticked) -- runs
  `drag-lint mcp-config --all`, which registers it with Claude Code, VS Code and
  Cursor, whichever are installed.
  See [Register the MCP Server](Register-MCP-Server.md).

## What it needs

* **Windows 10 x64 or later** (the engine uses the Universal CRT, part of Windows since 10).
* **No VC++ redistributable.** `bin\vcruntime140.dll` (Microsoft signed) is installed beside the
  engine; the tree-sitter parser DLLs import it.
* **No PowerShell.** Every chart question is answered by the engine itself; setup
  neither bundles nor looks for PowerShell and installs no `.ps1` file.
* **RAD Studio must be closed** when installing a plugin, and for any uninstall --
  a loaded BPL is locked. Setup refuses with that message rather than half-copying.

## Running engines

Installing over an earlier copy, setup asks the IDE plugin not to restart its
engine for a while, then asks the engines running **from this install's own
`bin` folder** (language server, index, `lint-all`) to stop cleanly. Engines
running from any other folder are not contacted. A stopped index run leaves its
database consistent; run the same command again to resume. An engine that does not
comply is left to Windows' "close applications" step. Setup holds the IDE plugin's
restarts while it works and ends that hold itself when it finishes, is cancelled or
fails ([ide-release](ide-release.md), owner `drag-lint-setup`).

**Uninstall** asks the engines of this install's `bin` folder to stop the same way,
also in a silent run, before it removes anything. If a program still runs from that
folder (an MCP server, the DL Console, the rules editor), uninstall names it and
removes nothing; close it and run uninstall again.

## What it changes, and what uninstall undoes

| Change | Uninstall |
|---|---|
| files under the install folder | removed |
| `bin\casts.castlib`, `bin\convrules\*.rules` | removed; a copy you edited is renamed `<file>.user.bak` and kept |
| `%APPDATA%\drag-lint\drag-lint.json` (starter index manifest, no projects) | **kept** -- after the first run it is your file |
| index databases (`_D-RAG` beside your projects, `%LOCALAPPDATA%\drag-lint\library`) | **kept** -- setup did not create them |
| Start menu entry **DL Console** | removed |
| one `Known Packages` value per plugin, named by its installed path | that value removed; other packages untouched |
| plugin setting `HKCU\Software\drag-lint\DelphiPlugin\ExePath` | removed only if it still points at this install |
| `HKCU\Software\YADF\ExePath` | removed only if it still points at this install |
| `draglint://` registration | unregistered only if this setup registered it |
| MCP entries (if ticked) | removed |

Setup never overwrites an `ExePath` that already points at a working engine or
YADF elsewhere without asking, and a silent install never overwrites one.

If the same plugin is already registered from another folder (a developer's
repository build, say), setup warns: two copies of one package make the IDE
refuse to load one of them. A silent install does not ask: it skips that plugin and
says so in the setup log.

## First library index (heavy CPU, one-time)

After the first install, DL builds the platform library index in the background: it parses every RTL, VCL, FireDAC and component unit on your library and browsing paths. This is heavy, CPU-bound work. Measured with 2.6.0 on a fast development machine that was busy with other work: about 46 minutes per library, Win32 and Win64 side by side. Yours may be faster or slower. Windows stays usable meanwhile, just busy. It is a one-time cost. Afterwards DL indexes incrementally and only re-reads the units that changed. An update that changes how DL reads source code rebuilds the library index once more; the release notes say when that applies.

## Updating

Run the newer setup over the old one; it upgrades in place and keeps your
settings and `drag-lint.json`. A rule book or `casts.castlib` that differs from the new one is
replaced and the previous file kept beside it as `<file>.bak`. *drag-lint > About > Check for Updates* in the
IDE tells you when a newer release exists.

If a release changes the extractor version, every index on the machine is
re-parsed on its next use -- the release notes say when.

## Building the setup

```
pwsh -File installer\Build-Installer.ps1            # -> installer\Output\drag-lint-setup-<version>.exe
pwsh -File installer\Build-Installer.ps1 -DryRun    # checks only
```

The version comes from `DRAGLINT_VERSION`; the build stops if the engine being
shipped reports a different one, or if any source file is missing. Sources
default to the deployed `third_party\dll-win64` / `dll-win32`, the YADF build folder
(Release builds), the Graphviz 16.1.0 `bin` folder and the newest Visual Studio C++ redist
folder (for `vcruntime140.dll`: signature and bitness are checked, a missing one stops the
build); each is a parameter. `-EngineSha256` pins the exact engine.
Licences shipped: drag-lint (MIT), tree-sitter and both grammars (MIT),
delphi-tree-sitter (MIT), Graphviz (EPL-2.0), the WebView2 loader, YADF.
