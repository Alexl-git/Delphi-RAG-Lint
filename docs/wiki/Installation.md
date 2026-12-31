# Installation

**One-step alternative:** [Setup installer](Setup-Installer.md) installs all of it -- engine, charts, Graphviz, plugin, YADF -- with one exe (experimental).

drag-lint has three faces, and they install independently. Most people want the
first two.

1. **CLI** -- the engine. Everything else spawns it.
2. **RAD Studio plugin** -- the `drag-lint` menu, hover, dockable panels.
3. **Language server** -- for VS Code, Neovim, Helix, Zed.

---

## 1. CLI

1. Download `drag-lint-vX.Y.Z-win64.zip` from
   [Releases](https://github.com/Alexl-git/Delphi-RAG-Lint/releases). Win64 is
   the supported target; a Win32 build exists but is a frozen fallback.
2. **Unzip the whole folder and keep every file together:**

   ```
   drag-lint.exe                 the tool
   tree-sitter-delphi13.dll      } parser DLLs -- MUST sit next to the exe
   tree-sitter-dfm.dll           }
   tree-sitter.dll               }
   sqlite3.dll                   index storage -- without it a clean machine fails
                                 with "-314 Cannot load vendor library"
   rules\                        external lint rules (*.scm + *.json)
     builtin-symbols.txt         allow-list read by the AST checks
     enum-persist-sinks.txt      sink list for enum-ordinal-persisted
     README.md
   ```

3. Optionally add the folder to `PATH`, or call the exe by full path.

**Updating: unzip into an empty folder.** Unpacking over an older one keeps rule
files that the newer version no longer ships, and every file in `rules\` is loaded,
so their old reports come back. The engine names the retired shipped files it finds
there, once per run, on stderr (never in `--json` output); it recognises them by
name and content, so your own rule files are not listed, and it deletes nothing.
Delete the named files by hand. The setup installer removes, itself, the ones an
earlier setup installed.

### Two things that break a fresh install

**`rules\` must sit beside the exe.** The `.scm` rules load from
`<exe-dir>\rules`. Move the exe without the folder and the external rules
silently stop loading -- the built-in checks still run, so you get *fewer*
findings rather than an error. Use `--rules-dir <path>` if you must separate
them. Since 2.10 the flag also moves the data files of the folder (`visual-classes.json`, `taint-*.json`, `builtin-symbols.txt`,
`enum-persist-sinks.txt` and the others). A data file that your folder lacks is read from beside the exe, and stderr says so:
`drag-lint: note: visual-classes.json is not in <path>; <exe-dir>\rules\visual-classes.json is used`.

**The tree-sitter DLLs must be the matching bitness.** A Win64 exe that finds
Win32 parser DLLs on `PATH` dies at process start with `0xC000007B`
(`STATUS_INVALID_IMAGE_FORMAT`). That is a bitness mismatch, not a missing DLL
(`0xC0000135`), which is why it does not look like a staging problem.

### Verify

```
.\drag-lint.exe --version
.\drag-lint.exe rules            # the full, always-current rule catalogue
```

---

## First library index (heavy CPU, one-time)

After the first install, DL builds the platform library index in the background: it parses every RTL, VCL, FireDAC and component unit on your library and browsing paths. This is heavy, CPU-bound work. Measured with 2.6.0 on a fast development machine that was busy with other work: about 46 minutes per library, Win32 and Win64 side by side. Yours may be faster or slower. Windows stays usable meanwhile, just busy. It is a one-time cost. Afterwards DL indexes incrementally and only re-reads the units that changed. An update that changes how DL reads source code rebuilds the library index once more; the release notes say when that applies.

You can also build or rebuild it yourself, one platform at a time (`drag-lint index --all --only Library --platform win64`). Tip: Win32 and Win64 use separate databases, so you can run the two builds in parallel in two terminals (about 5.5 GB of memory for both on our machine), and building into a fresh, empty file is faster than re-parsing the old one. The full how-to, with the commands and how to keep or restore the old copy, is in [Maintenance](Maintenance.md), section "Platform library indexes". From 1.68, `drag-lint index --all --fresh` rebuilds every platform library from scratch, in parallel, in one command. [Step-by-step page on the website](https://www.delphi-rag-lint.com/products/dl/library-indexes/).

## 2. Build your first index

The linter works on a bare `.pas` file, but navigation, callers, impact analysis
and documentation all need an index.

```
.\drag-lint.exe index C:\path\to\project --db myapp.sqlite
.\drag-lint.exe query --name TMyClass --db myapp.sqlite
```

For real use, prefer the **manifest** so commands find databases themselves --
see [Maintenance](Maintenance#the-manifest).

---

## 3. RAD Studio plugin

**Zip users:** neither release zip holds the IDE plugin or Graphviz. The
[Setup installer](Setup-Installer.md) installs both; for Graphviz your own install
also works ([Where the charts find Graphviz](Chart-Graphviz-Lookup.md)). Building the
plugin from source is the other way.

The plugin is a design-time package, `dclDragLintWizard.bpl`. It adds a top-level
**`drag-lint`** menu to the IDE menu bar (falling back to *Tools* if the main
menu is unavailable) and two dockable windows under *View > Tool Windows*.

### Install

1. Close all RAD Studio instances. A design-time BPL cannot be replaced while
   the IDE holds it.
2. Copy the BPL and the CLI (with its DLLs and `rules\`) to a folder of your
   choice.
3. In RAD Studio: **Component > Install Packages > Add...**, select
   `dclDragLintWizard.bpl`.
4. Restart the IDE. A `drag-lint` item appears in the menu bar.

### It needs the CLI

The plugin does not contain the engine -- it **spawns `drag-lint.exe`**. If the
menu items fail, check that the exe is reachable and still has `rules\` beside
it. The Open Plugin Log button in the drag-lint About window shows what the plugin actually invoked.

### Bitness

The IDE is 32-bit, but the plugin spawns the **Win64** CLI by default: the 64-bit
engine handles large indexes that the 32-bit one cannot. A process of the 32-bit engine
can have 4 GB of addresses (2.16; 2 GB before) and says so when they are used up:
`FATAL: out of memory`, exit code 3.

---

## 4. Editors (LSP)

drag-lint ships a stdio language server:

```
drag-lint lsp
```

It provides hover, go-to-definition, **find-references**, **workspace symbols**,
completion and signature help from the index -- across every project in the
manifest at once. Find-references and workspace-symbols are not duplicated by
DelphiLSP, which does not implement them.

* **VS Code** -- extension included at `editors\vscode\drag-lint\`.
* **Neovim / Helix / anything else** -- point the client at `drag-lint lsp` over
  stdio.
* **Zed** -- The Zed extension (syntax highlighting and registration of the drag-lint language server) is not part of the drag-lint
  release; it lives in the grammar repository https://github.com/Alexl-git/tree-sitter-delphi13 under `editors/zed`.
  To get it, clone that repository and run `zed: install dev extension` in Zed on its `editors/zed` folder (Zed compiles
  it, so install Rust with rustup first).

Full settings and the Rust extension spec: `docs/EDITORS.md` in the repository.

---

## Suppressing a finding

A line comment on the offending line:

```pascal
Q.SQL.Text := 'SELECT * FROM t WHERE id=' + Id;  // drag-lint:ignore sql-injection-concat
X := X;                                          // drag-lint:ignore   <- all rules
```

For a finding a human has *reviewed and accepted*, prefer the reviewed marker,
which is self-invalidating -- it carries a hash of the line's code tokens and
re-reports itself if the code changes:

```pascal
except // dl:ok bare-except@7f3a -- rethrown by the caller
```

Reindentation and case changes do **not** invalidate it; a real edit does.
