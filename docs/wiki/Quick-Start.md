# Quick Start

About ten minutes from a download to your first answers. This page is the short path; every step links to the full page.

## 1. What drag-lint is

* It reads your Delphi project once and keeps a **local index** (a SQLite file, no cloud, no AI inside).
* No LLM calls in analysis, indexing, linting or charts. The only allowed model call is the opt-in, labelled description layer (aiDescribe): one OpenAI-compatible endpoint, off by default, behind IAiTransport, credentials only through the shared AI credential store (Windows Credential Manager).
* From that index it answers "where is X", "who calls X", "what breaks if I change X" in milliseconds.
<!-- dl:registry:begin rule-count -->
* It checks your code with **well over 900 lint rules**.
<!-- dl:registry:end rule-count -->
* You use it from the **RAD Studio 13 menu**, from the **command line**, from the stand-alone **DL Console** window, or through an **AI agent** (MCP).

## 2. Download and install

1. Open the [Releases page](https://github.com/Alexl-git/Delphi-RAG-Lint/releases) and take the entry marked **Latest**.
2. **Easiest: the installer** `drag-lint-setup-<version>.exe`. The first page asks *Just for me* (no admin rights, installs in your own user folder) or *All users* (Program Files). Leave **Full installation** ticked. It installs the engine, the DL Console, the charts and Graphviz, and the IDE plugin for the 32-bit and 64-bit RAD Studio 13 IDE.
   ![The installer component page](https://raw.githubusercontent.com/Alexl-git/Delphi-RAG-Lint/main/docs/Images/quick-start/01-installer-components.png)
3. **Without the installer:** unzip `drag-lint-vX.Y.Z-win64.zip` and keep every file of the folder together (`drag-lint.exe`, the parser DLLs, `sqlite3.dll`, `rules\`). The zip holds the command-line tools and **no RAD Studio plugin**: the plugin comes only with the installer. Details: [Installation](Installation.md).
4. **Open RAD Studio 13.** If you used the installer, the plugin is registered and you have a top-level **drag-lint** menu. After a zip install there is no such menu; use the command line or the DL Console.
   ![The drag-lint menu in the RAD Studio menu bar](https://raw.githubusercontent.com/Alexl-git/Delphi-RAG-Lint/main/docs/Images/quick-start/02-ide-menu.png)

Where files land: program files in the install folder (`bin\` holds `drag-lint.exe`); your settings in the registry under the IDE plugin; the index of each project beside it, in `<project folder>\_D-RAG\<project name>.sqlite`. The list of your projects (the manifest) is `%APPDATA%\drag-lint\drag-lint.json`; the installer creates it, after a zip install `register-project --apply` does. An existing `drag-lint.json` beside `drag-lint.exe` is used only while there is none in `%APPDATA%`. More: [Installed layout v2](installed-layout-v2.md). Check what your engine uses with `drag-lint manifest where`. Full installer reference: [Setup installer](Setup-Installer.md).

## 3. Index your project (once)

The index is what every other step reads. Build it first.

* **In the IDE:** open your project, then **drag-lint > Index & Maintenance > Rebuild Index for This Project**.
  ![Rebuild Index for This Project in the menu](https://raw.githubusercontent.com/Alexl-git/Delphi-RAG-Lint/main/docs/Images/quick-start/03-rebuild-index.png)
* **On the command line:**

```
drag-lint index --project C:\Work\App\App.dproj
```

It walks the project's compile closure and writes `C:\Work\App\_D-RAG\App.sqlite`. The first run takes a while; later runs only re-read changed files. A query with `--project` and no `--db` also builds the index on first use. More: [Rebuild Index for This Project](Rebuild-Index-for-This-Project.md).

**If Reports says *no index covers ...*:** the project is not in drag-lint's list of projects (the manifest) yet. In RAD Studio, Reports offers to register and index the active project for you: answer Yes, then ask again. Or add it once on the command line; without `--apply` the command only shows what it would add:

```
drag-lint register-project C:\Work\App\App.dproj
drag-lint register-project C:\Work\App\App.dproj --apply
```

To see which index file belongs to a project: `drag-lint resolve-dbs --project C:\Work\App\App.dproj`. Below, `<db>` means that file.

## 4. Lint, read a finding, fix it

* **In the IDE:** **drag-lint > Code Quality > Run Lint All (Full Report)...**
  ![The lint report with findings](https://raw.githubusercontent.com/Alexl-git/Delphi-RAG-Lint/main/docs/Images/quick-start/04-lint-all-report.png)
* **On the command line:**

```
drag-lint lint-all --db <db> --project C:\Work\App\App.dproj
drag-lint lint C:\Work\App\Main.pas
```

A finding names the **rule**, the **file and line**, a **severity** and a message. Not every finding is a mistake: a rule you disagree with can be turned off in **drag-lint > Code Quality > Disable Rule...**, and one reviewed line is marked with **drag-lint > Refactor > Allow a Finding on This Line...**.

Many findings can be repaired by the tool. Put the caret on the finding in the editor and choose **drag-lint > Code Quality > Fix with drag-lint (finding at cursor)**. On the command line a fix is a preview until you add `--apply`:

```
drag-lint lint-all --db <db> --fix
drag-lint lint-all --db <db> --fix --apply
```

`--apply` writes the files and keeps a `.bak` beside each; an older backup stays ([Backup copies](Refactoring.md#backup-copies)). Keep your sources in version control first. More: [Run Lint All](Run-Lint-All-Full-Report.md).

## 5. Find a symbol, and who calls it

* **In the IDE:** **drag-lint > Symbol Search...** finds a name; with the caret on a symbol, **drag-lint > Find Usages...** lists every use; **drag-lint > Uses & Dependencies > Reverse Call Tree (who calls this, N-deep)...** shows the callers.
  ![Symbol Search result](https://raw.githubusercontent.com/Alexl-git/Delphi-RAG-Lint/main/docs/Images/quick-start/05-symbol-search.png)
* **On the command line:**

```
drag-lint query --name TCustomerForm --db <db>
drag-lint query find-callers --name Save --db <db>
```

For `find-callers` give the bare member name (`Save`, not `TCustomer.Save`). A "N file(s) changed since this index was built" note means: run step 3 again first.

## 6. One chart

* **In the IDE:** **drag-lint > Reports**, then pick a question. The answer opens in the **drag-lint Chart** window. To draw one routine and its callers and callees: **drag-lint > Uses & Dependencies > Show as Graph > Call Graph (Butterfly)...**
  ![A chart in the drag-lint Chart window](https://raw.githubusercontent.com/Alexl-git/Delphi-RAG-Lint/main/docs/Images/quick-start/06-chart-window.png)
* **On the command line**, the "which units are big and complex" treemap:

```
drag-lint ask hotspots --target project --db <db>
```

Charts need Graphviz, which the full installer provides. More: [Diagrams and Charts](Diagrams-and-Charts.md).

## 7. Use it from an AI agent (MCP)

```
drag-lint mcp-config --all --dry-run
drag-lint mcp-config --all --db <db>
```

The first line shows what would change, the second registers drag-lint with Claude Code, VS Code and Cursor (whichever are installed). Restart the client; it can now ask the index instead of reading whole files. More: [Register the MCP Server](Register-MCP-Server.md) and [AI usage](https://github.com/Alexl-git/Delphi-RAG-Lint/blob/main/docs/AI-USAGE.md).

## 8. No IDE plugin? Use the DL Console

The **DL Console** is a window for every drag-lint command. It needs no IDE and no plugin, so it suits older Delphi versions. The installer adds it to the Start menu as **DL Console**; it also sits in `bin\` as `dl-console.exe`.

1. Start **DL Console**.
2. Type or browse to your `.dproj`; the console finds the index file.
3. Pick a command, fill the fields, press **Run**.
   ![The DL Console with a command filled in](https://raw.githubusercontent.com/Alexl-git/Delphi-RAG-Lint/main/docs/Images/quick-start/07-dl-console.png)

If the console says it found no engine, start it with `dl-console.exe --engine <folder>\drag-lint.exe`. More: [DL Console](dl-console.md).

## 9. Where to go next

* Every feature, by area: [Features](Features.md), and the IDE menu: **drag-lint > Help > IDE Menu Reference**.
* Quick answers per task: [Quick Help](Quick-Help.md).
* Charts and diagrams: [Diagrams and Charts](Diagrams-and-Charts.md), [Charts and the IDE](Charts-and-the-IDE.md).
* Settings: [drag-lint Options](drag-lint-Options.md).
* Lint rules and per-project rules: [drag-lint Project Rules](drag-lint-Project-Rules.md).
* Every command and flag: `drag-lint --help`.