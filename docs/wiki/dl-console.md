# dl-console

`dl-console.exe` (the DL Console) is a window for every `drag-lint` command. It needs no IDE, no
plugin and no AI: it starts `drag-lint.exe`, shows what it prints and can stop it. It is meant for
users of IDE versions that cannot load the plugin, and as a worked example of how to call the engine
from your own program.

**Without the IDE plugin (older Delphi versions, no Delphi 13).** If you cannot load the BPL, for example on Delphi 5, you still have all of DL: install the setup or unpack the Win64 zip, which both hold the 64-bit `drag-lint.exe`, `dl-console.exe` with `console-commands.json`, the 32-bit `modules\x86\dl-data-paradox.exe` (Paradox/BDE) beside the 64-bit data modules, and the settings, project-setup and graph tools. Open the console, pick your `.dproj` or `.dpr`, and run any command; no IDE, no plugin and no AI are involved.

**State: 1.70.** The console ships: `dl-console.exe` and `console-commands.json` (the command data it reads
beside the engine) are in the Win64 release zip and the installer (component **DL Console**, with a Start menu
entry DL Console in the drag-lint group). It also runs from the source tree (below). The settings pages and the MCP tools are tabs of the window;
the MCP tools tab is described in [[dl-console-mcp-tab]].

## Start it

```
build\build_dl_console.bat
src\tools\dl-console\Win64\Debug\dl-console.exe --engine <folder>\drag-lint.exe --project C:\Work\App.dproj
```

| switch | meaning |
|---|---|
| `--project <file>` | open this `.dproj`, `.dpr` or `.dpk` at once |
| `--engine <drag-lint.exe>` | use this engine; a path that does not exist is an error, never replaced by another engine |
| `--test-names` | mark every control with a window property for GUI tests |
| `--open-with "<command>"` | the editor a double-clicked result row opens, with `{file}` and `{line}`, e.g. `--open-with "code -g {file}:{line}"`; without it the file opens with its Windows program (no line) |
| `--open-log <file>` | for GUI tests: a double-clicked row appends `file:line` to this file and starts nothing |

Without `--engine` the console looks for `drag-lint.exe` in its own folder, then in the sibling
folder `dll-win64`. It never searches `PATH`: an old engine found there would answer, and wrongly.
When none is found, the window lists the paths it tried and **Run** stays off.

## Use it

1. **Project**: type a path and press Enter, or **Browse...**. The console asks the engine for the
   project's index database (`resolve-dbs --project <file> --json`) and fills **Database**. You can pick
   another index file there. A project that no `drag-lint.json` names gets `<project folder>\_D-RAG\<name>.sqlite`,
   the place where `index --project` writes. The status line says when that index does not exist yet.
2. **Find** narrows the command list: a verb, a flag, or a word of the help text.
3. Pick a command. Its help and one field per parameter appear; `*` marks what the command needs. The
   database, and the project where the command needs it, are filled in.
4. **Command line** shows the exact command. You can edit it, or ignore the list and type any command;
   a question goes as `ask "<question>"`.
5. **Run**. The answer appears while the engine works; the status line shows the time and, at the end,
   the exit code. **Cancel** ends the engine and every process it started, and so does closing the window.

A command that changes files (`--apply`, `--fix --apply`, ...) asks first: **This command changes files. Run?**, with the exact
line, the buttons **Run** and **Cancel** (Cancel is the default; Cancel starts nothing and writes nothing) and a box **Always run
without asking**. Tick the box and press Run, and the console never asks again; the yes is kept in the console's state file
(`%LOCALAPPDATA%\DragLint\console-history.json`). Take it back any time with **Options > Ask before a command that
changes files** (ticked = the console asks). A command that only reads never asks.

The **Settings** tab (also **Options > Settings...**) holds the same switch, ticked = asks, and the IDE plugin's four option pages (General, Indexer, Linter, Editor). The pages read and write the plugin's own settings, so a value saved in the console is the value the IDE plugin uses, and the other way round; **Save plugin settings** writes them, **Reload** reads them again. Unticking the switch there is the permanent yes; ticking it takes it back.

The engine's output is shown as UTF-8: add `--output-encoding utf8` to a command to see non-ASCII text (the default output is ASCII).

A `communities ... --json` answer is shown as a list (id, size, cohesion, label). After a `graph ... --interactive --output <file>` run that ended with exit 0 the console opens the file in the default browser.

## Where the commands come from

The list and the fields are read from `console-commands.json` beside the engine (generated from the feature
registry: groups, a help text per field where the `--help` states one, which commands write), else from the `--help` of
the engine in use, so a newer engine brings its new commands along. `a|b|c` becomes a pick list, `<file>` and `<dir>` get a "..." button, a flag without
a value becomes a check box. A parameter that may repeat takes several values separated by `;`.

`index <path>` gets no database filled in, on purpose: indexing a folder into a project's database
widens that database, and only a rebuild undoes it.

## Error reports

When the console meets an error it does not handle itself, it writes a bug report with the full call stack
(unit, routine and line of every frame) and shows a dialog with the details. Nothing is sent anywhere: the
report stays on your machine.

- Where: `%LOCALAPPDATA%\drag-lint\logs\dl-console-<yyyymmdd>.el`, one file per day (every error of that day is
  appended). Start the console with `--error-log-dir <folder>` to put it elsewhere.
- What to send: that `.el` file, with one line on what you clicked. It is plain text; it also holds machine
  facts (Windows version, memory, screen), so read it first if that matters to you.
- The dialog offers to copy the report to the clipboard.

For scripted runs `--test-names` turns the dialog off: the report is written and the console ends with exit
code 3, so a test never leaves a window open. `--test-raise` raises a deliberate error once the window is up,
to check that reports work.

Building it: `build\build_dl_console.bat` compiles, then runs the EurekaLog post-processor (`ecc32
--el_alter_exe`, options in `src\tools\dl-console\dl-console.eof`) and checks the result
(`build\check_eurekalog_exe.ps1`). An exe that missed that step is deleted: it would show a modal
"no EurekaLog options on board" box instead of starting.
## Limits

- One command at a time.
- The answer box shows the first 4 million characters; use the command's `--output` for more.
- Non-ASCII characters appear as `\uXXXX`, the engine's default output encoding.
- During a maintenance hold ([[ide-release]]) nothing is started; the status line names the holder.

## Read the code

`src\tools\dl-console\DRagLint.Console.Runner.pas` starts and cancels the engine without blocking the window,
`DRagLint.Console.Model.pas` turns usage lines into fields and fields into a command line, and
`DRagLint.Console.Engine.pas` finds the engine and reads `resolve-dbs`. Only the window needs the VCL.
