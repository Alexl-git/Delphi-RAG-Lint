# dl-console

`dl-console.exe` (the DL Console) is a window for every `drag-lint` command. It needs no IDE, no
plugin and no AI: it starts `drag-lint.exe`, shows what it prints and can stop it. It is meant for
users of IDE versions that cannot load the plugin, and as a worked example of how to call the engine
from your own program.

**Without the IDE plugin (older Delphi versions, no Delphi 13).** If you cannot load the BPL, for example on Delphi 5, you still have all of DL: install the setup or unpack the Win64 zip, which both hold the 64-bit `drag-lint.exe`, `dl-console.exe` with `console-commands.json`, the 32-bit `modules\x86\dl-data-paradox.exe` (Paradox/BDE) beside the 64-bit data modules, and the settings, project-setup and graph tools. Open the console, pick your `.dproj` or `.dpr`, and run any command; no IDE, no plugin and no AI are involved.

**State: 1.70.** The console ships: `dl-console.exe` and `console-commands.json` (the command data it reads
beside the engine) are in the Win64 release zip and the installer (component **DL Console**, with a Start menu
entry DL Console in the drag-lint group). It also runs from the source tree (below). The settings pages and the MCP tools are tabs of the window;
the MCP tools tab is described in [[dl-console-mcp-tab]]. The tab Own rules writes, tries and saves a lint rule of your own; see [[own-rules]].
The tab Form Check draws the forms of the project with their findings, tries another font, screen scaling or longer texts, and repairs cut texts after a question; see [[form-check]].

## Start it

```
build\build_dl_console.bat
src\tools\dl-console\Win64\Debug\dl-console.exe --engine <folder>\drag-lint.exe --project C:\Work\App.dproj
```

| switch | meaning |
|---|---|
| `--project <file>` | open this `.dproj`, `.dpr` or `.dpk` at once |
| `--engine <drag-lint.exe>` | use this engine; a path that does not exist is an error, never replaced by another engine |
| `--show "<drag-lint command>"` | run a command that only reads and show its answer in the right tab, see [Show this](#show-this-from-another-program) |
| `--view-host <drag-lint-view.exe>` | use this chart viewer; without it the console takes the one beside itself, then the one beside the engine |
| `--test-names` | mark every control with a window property for GUI tests |
| `--open-with "<command>"` | the editor a double-clicked result row opens, with `{file}` and `{line}`, e.g. `--open-with "code -g {file}:{line}"`; without it the file opens with its Windows program (no line) |
| `--open-log <file>` | for GUI tests: a double-clicked row, a source line clicked in a chart and a page for the browser are appended as `file:line` to this file, and nothing starts |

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

The **Settings** tab (also **Options > Settings...**) holds the same switch, ticked = asks, and the IDE plugin's option pages (General, Indexer, Linter, Lint rules, Editor). **Lint rules** (2.11) is the list of all rules with a search field, see [drag-lint Options](drag-lint-Options); it has its own Save and Cancel. The pages read and write the plugin's own settings, so a value saved in the console is the value the IDE plugin uses, and the other way round; **Save plugin settings** writes them, **Reload** reads them again. Unticking the switch there is the permanent yes; ticking it takes it back.

The engine's output is shown as UTF-8: add `--output-encoding utf8` to a command to see non-ASCII text (the default output is ASCII).

A `communities ... --json` answer is shown as a list (id, size, cohesion, label). After a `graph ... --interactive --output <file>`, a `font-report ... --html --output <file>`, a `metrics --repair-order --html --output <file>` or a `code-list ... --html --output <file>` run that ended with exit 0 the console shows the page in the **Charts** tab.

## Charts

The **Charts** tab shows inside the window what the IDE plugin shows in its [drag-lint Chart panel](drag-lint-Chart-panel). It is the
same viewer, `drag-lint-view.exe`.

1. Open a project; its index is what the chart is drawn from.
2. **Question**: the same list as the plugin's Reports menu ([Diagrams and Charts](Diagrams-and-Charts) explains each one), and nine
   project pages: the interactive unit graph, the project explorer, the health report with its folder map, the [repair order](repair-order) (where to start with many findings; it runs lint-all, so it takes a while), the reference site, the [fonts](font-report) of the project, its [components](component-report), [Replace a font](font-replace), where you name the new font and, if you want, other **Sizes** (`8=9`), tick places and press **Replace selected**, the [code lists](code-list), and the [maps](codemap) you put together yourself: they change by clicking. The two font pages and the components are read from the files: they need no index, but the components show more with one.
3. **Target**: the full name of the routine, field, type, unit or table, for example `Orders.TOrder.Post`. A project question needs none;
   *Call path* asks for a second routine.
4. **Show**, or Enter in the target. The exact command line stands above the chart and the text answer below it.

| in the tab | does |
|---|---|
| click a row of the chart | opens that source line in your editor (`--open-with`) |
| recentre in the chart | asks the same question about that symbol, in the same tab of the chart |
| **Back**, **Forward** | walk through the charts you have seen |
| **Refresh** | draws the chart on screen again, after you have edited and reindexed |
| **Save as...** | the picture as `.svg`, `.png` or `.pdf`, or the page as `.html`. The unit graph, the explorer, the repair order, the fonts and the components are pages without a picture: `.html` only |
| **Browser** | opens the page in the default browser |
| **Reindex** | appears when the index is older than the source: brings the index of this project up to date and asks again |

The pictures need Graphviz, the window needs the Microsoft Edge WebView2 Runtime. Without the runtime, or without `drag-lint-view.exe`, the
chart opens in the default browser and the tab says why; Save as works all the same.

## Current file

The **Current file** tab shows one unit and one place in it, the way the IDE plugin's panes do.

1. Type the unit, or **Browse...**, and if you like a line and a column. **Show**, or Enter.
2. On the left stands the structure of the unit: its types, routines and their lines. Type in **Filter** to see only the rows that contain
   the text, in the structure and in every list.
3. The tabs on the right are about the symbol: the one at line and column, else the routine or type around the line. Pick a row of the
   structure, or type a name into **Symbol** and press **Ask**, to ask about another one.

| list | shows |
|---|---|
| **Calls** | who calls it (a tree that opens level by level), what it calls, where it is used, and which form events and tests reach it. The same view as in RAD Studio: [drag-lint Callers](drag-lint-Callers-dockable). One click opens the line; **Pin** keeps the symbol |
| **Usages** | every use of the symbol, with its kind (read, write, call, declaration) |
| **Uses** | the units this file uses, interface and implementation |
| **Uses audit** | units this file uses but does not need, or could name in the implementation section |
| **Findings** | the lint findings of this file |

The page **Format method** (2.12) shows one method as it is and as it would look. Put the line into **Line** or click the method in the structure, then **Format
this method** (Ctrl+D). **Apply** writes the method and no other byte of the file, **Undo** takes it back; a method that cannot be formatted is
refused with the reason in plain words. See [format-method](format-method).

**Source > Undo the last change** takes back what drag-lint wrote last to the unit: a formatted method, or a repair of `lint --fix --apply`
that you ran on the **Commands** tab. It refuses when the file was changed since. See [undo-change](undo-change).

Enter or a double click opens the line in your editor. Ctrl+C copies the selected row. **Chart** draws who calls the symbol and what it
calls (*butterfly*) in the Charts tab. Everything comes from the index of the open project: reindex after you have changed the source.

`dl-console --show "<drag-lint command>"` runs one command and shows its answer: a chart for `ask`, a list for `query`, `usages`, `lint`,
`lint-all`, `impact` and `communities`, text for the rest.

```
dl-console --project C:\Work\App.dproj --show "ask butterfly --target Orders.TOrder.Post"
dl-console --project C:\Work\App.dproj --show "usages --name Post"
```

Nobody clicks Run here, so only commands that read are run. The console has a list of verbs and a list of flags that only read; anything else
(`--apply`, `--output`, `--open`, `--describe`, an unknown verb or flag) is **not run**: the line is put into the command box, the status
line says why, and you decide. The line that runs is always shown. The database of the open project is added when the command names none. `font-report` gets the open project instead, because it has no database. `site` is written by the console into its own temporary folder and shown in the **Charts** tab; nothing is written into the project. `flow`, `font-report` without `--output`, `site` and `query border-links` are run; `font-replace` never.

## Start it at the cursor of another editor

`dl-console --file <unit> --line <n>` opens the Current file tab at that place. The console finds the project from the index that holds
the file, so an editor needs to know nothing else. When a console window is already open, the new start hands the place (or the `--show`
command) to it and ends; `--new-window` opens a second one. Only the project, the file, the place and the command are handed over, never
an engine or an editor. In Delphi 5 the parameter line is `--file $EDNAME --line $ROW --column $COL`, without quotes (tried there). A macro that the
IDE did not replace is named in the bottom line, and **Line** and **Column** show the place that was found, also from `--word` (2.11). A file that cannot be read is
shown with the command line as it arrived (2.8). [Using drag-lint without the Delphi IDE](Using-drag-lint-without-the-Delphi-IDE) shows the settings for an old
Delphi, VS Code and Claude Code.

`dl-console --format-method --file <unit> --line <n>` opens the page **Format method** with the preview of the method at that line (2.12). It writes nothing until
you press **Apply**. [format-method](format-method) shows the entry for the Tools menu of Delphi 5 and later.

## Open source lines in your editor

**Settings > Double click on a row opens** lists the editors found on this machine; the choice is remembered.

| editor | command line |
|---|---|
| Windows default (no line) | the program Windows opens the file with |
| Visual Studio Code | `Code.exe -g "{file}:{line}"` |
| RAD Studio with the drag-lint plugin | `drag-lint-open.exe "draglint://open?file={fileurl}&line={line}"` |
| Notepad++ | `notepad++.exe -n{line} "{file}"` |

For any other editor start the console with `--open-with`: `{file}`, `{line}` and `{fileurl}` (the file encoded for a link) are filled in.
It wins over the choice in Settings for that window.

## When the index changes

The console watches the index of the open project. When it has changed, a button **The index has changed. Refresh what is shown (F5)**
appears at the bottom; nothing is loaded before you press it. A command that writes is never run again by a refresh.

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

## Help on the command line

`dl-console.exe`: `--help` (`-h`, `/?`) prints the switches and `--version` the version; both exit 0 and open no window. An unknown switch, or a switch without its value, prints the reason and the help and exits 2. Without a console or redirected output the text is a message box.
