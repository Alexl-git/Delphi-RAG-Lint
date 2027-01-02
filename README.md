# drag-lint

> **As of 2026-11-16 this GitHub page is no longer kept up to date, except for Releases, bug reports (Issues), pull requests and the Discussions forum. Current documentation, instructions and articles are at [www.delphi-rag-lint.com](https://www.delphi-rag-lint.com).**

[![Release](https://img.shields.io/github/v/release/Alexl-git/Delphi-RAG-Lint)](https://github.com/Alexl-git/Delphi-RAG-Lint/releases)
[![License](https://img.shields.io/github/license/Alexl-git/Delphi-RAG-Lint)](LICENSE)
[![Website](https://img.shields.io/static/v1?label=website&message=delphi-rag-lint.com&color=blue)](https://www.delphi-rag-lint.com)

> **The website is the up-to-date source:** **[www.delphi-rag-lint.com](https://www.delphi-rag-lint.com)** --
> [help](https://www.delphi-rag-lint.com/help/), [articles](https://www.delphi-rag-lint.com/articles/) and
> [downloads](https://www.delphi-rag-lint.com/downloads/). This README can lag behind it.

> Keep your sources in version control before you run a command that writes to
> them. **Feedback and suggestions are very welcome** -- please open an
> [Issue](https://github.com/Alexl-git/Delphi-RAG-Lint/issues) with ideas, bugs,
> or "I wish it could...".

**Code intelligence for Delphi: explains, checks, documents and refactors your projects.**
It keeps an index of your code (901 lint rules, 434 on by default, 168 auto-fixable), and AI assistants and the IDE ask that index instead of grepping.
Pure Object Pascal at runtime -- no Python, Node, or Rust. No cloud AI.

**Use it as:** CLI tool &middot; LSP server (Zed / VS Code) &middot; MCP server (Claude / Cursor) &middot; RAD Studio 13 plugin.

**Driving it from an AI agent? See [docs/AI-USAGE.md](docs/AI-USAGE.md)** -- copy-paste instructions so your AI uses drag-lint over CLI or MCP (resolved callers and impact, instead of grepping and opening whole units).

> **What it does today, and what is coming -- the feature list.**
> A single readable document covering every capability by area (indexing, search,
> analysis, linting, diagnostics, documentation, refactoring, AI integration, IDE
> integration, reporting and the Component Converter), plus **what changed in this
> release** and an **upcoming roadmap** of everything currently planned.
> [Features](docs/wiki/Features.md) (generated from the feature registry), and Word, [`docs/drag-lint-features-2026-09-16.docx`](docs/drag-lint-features-2026-09-16.docx).
> Every count in it is read from the shipping build, not from the previous edition.

## What it does

### Explains

- Ask a question about a symbol, a form or the whole project and get an answer or a chart: [ask](docs/wiki/ask.md), [diagrams and charts](docs/wiki/Diagrams-and-Charts.md).
- See who calls what and what a change can break: [impact](docs/wiki/Impact-Blast-Radius-symbol.md), [call graph](docs/wiki/Call-Graph-Butterfly.md).
- Get a project overview in one call, or a static HTML site of the project: [overview](docs/wiki/Overview-first-turn.md), [site](docs/wiki/site.md).

### Checks

- Lint rules for Pascal code, including data flow (taint) rules: [rules and features](docs/wiki/Features.md), [taint analysis](docs/wiki/taint-analysis.md).
- SQL text checks and form (DFM) checks: [SQL rules](docs/wiki/sql-text-rules.md), [form and unit rules](docs/wiki/form-unit-consistency-rules.md).
- Fixes for many findings, shown first and written only when you ask: [fix all](docs/wiki/Fix-all-in-project.md).

### Documents

- Writes DocInsight comments from facts in the index: [document](docs/wiki/document.md).
- Finds comments that no longer match the code: [doc drift](docs/wiki/doc-drift.md).
- Builds a static documentation site: [site](docs/wiki/site.md).

### Refactors

- Rename, extract method, extract interface: [rename](docs/wiki/Rename-Symbol.md), [extract method](docs/wiki/extract-method.md), [extract interface](docs/wiki/extract-interface.md).
- Clean up `uses` clauses, checked by the compiler: [uses clean-up](docs/wiki/Uses-Cleanup-Preview-compiler-verified-this-unit.md).
- Convert components to other components with a rules file: [component conversion](docs/wiki/Convert-Components.md).

### Field repository (2-way)

drag-lint is also a 2-way field repository, on top of the four groups above. One file per database keeps what your project knows about each field: caption, format, width, lookup, calculation and event code. See [field repository](docs/wiki/field-repository.md).

- **Database to repository:** from a Firebird database or a DDL script. CSV, Excel and Paradox work too (experimental).
- **Repository to database:** the DDL of a new Firebird 4 database, or changes to one table ([alter table](docs/wiki/repo-alter-table.md)).
- **Forms to repository and back:** field and grid column properties of forms and data modules ([forms](docs/wiki/field-repository-forms.md)).
- **Repository to Delphi units:** ORM units, data services and a constants unit.
- **Event code travels with the field:** `OnCalcFields`, `OnGetText`, `OnSetText`, `OnValidate` and `OnChange`, and grid column and view events. Read it from a client form and write it into another form or a server data module that has persistent fields ([handlers](docs/wiki/field-repository-handlers.md)). The generated ORM and data service units do not hold this code.
- **Checks:** `repo check`, and lint rules that compare code and forms with the repository (some are off by default): [repository rules](docs/wiki/repo-lint-rules.md), [schema rules](docs/wiki/schema-lint.md).
- **One way only today:** a new column that exists only in code or in a form does not go into the DDL, and Delphi units are not read back into the repository.

## Who it is for

- **RAD Studio 13 users:** the IDE plugin.
- **Older Delphi versions:** [DL Console](docs/wiki/dl-console.md) runs every command without the IDE. [Which components does my old program use?](docs/wiki/Which-components-does-my-old-program-use.md)
- **VS Code and other editors:** the [language server](docs/wiki/lsp.md) and the [VS Code extension](docs/wiki/vscode-extension.md).
- **AI assistants:** the MCP server and the command line, see [AI-USAGE](docs/AI-USAGE.md).

## Stability

The command line and the MCP tools are the supported interface, and they only grow:
a command, an option or a tool is not removed, and does not change its meaning,
without notice in [CHANGELOG.md](CHANGELOG.md). Commands marked experimental can
still change.

The index file is an internal format. It is documented
([docs/INDEX-SCHEMA.md](docs/INDEX-SCHEMA.md)), but it may change between versions, so
do not read the file directly: ask through the command line or MCP.

---

Built on [`tree-sitter-delphi13`](https://github.com/Alexl-git/tree-sitter-delphi13)
(sibling project) and a vendored Pascal binding for libtree-sitter.

> **Background reading -- why that foundation.**
> **["Three Ways to Read Delphi"](docs/PARSING-LAYERS.md)** compares a raw lexer,
> DelphiAST and tree-sitter as three answers to one question: *what should happen
> when the source does not fit?* Covers the conditional-compilation fork, byte-exact
> round-trip fidelity, and three case studies -- including where a hand-written AST
> still wins.
> Also as styled HTML -- [`docs/PARSING-LAYERS.html`](docs/PARSING-LAYERS.html)
> ([rendered](https://htmlpreview.github.io/?https://github.com/Alexl-git/Delphi-RAG-Lint/blob/main/docs/PARSING-LAYERS.html))
> -- and Word, [`docs/PARSING-LAYERS.docx`](docs/PARSING-LAYERS.docx).

**Companion:** [`Delphi-RAG-Lint-Graph`](https://github.com/Alexl-git/Delphi-RAG-Lint-Graph)
-- a standalone VCL viewer (Win64) that turns this index into an interactive symbol
graph: UML class boxes, a **Code Flow View** that renders your DocInsight comments,
a **Where-Used** caller list, search with Back/Forward history, and **editor-sync**
(the graph follows the active unit in RAD Studio). Click-to-jump back into the IDE.

---

## Screenshots

### Out-of-process compiler intelligence, inside the IDE
Live diagnostics come from compiling your buffer in a **spawned** process -- even
unsaved code -- so the IDE never freezes. The Structure panel and a dockable code
graph sit beside the editor.

![drag-lint live diagnostics in RAD Studio with a docked code graph](docs/Images/IDE_Out_of_process_compilation.png)

### Your DocInsight `///` comments, in Help Insight
`<summary>` and `<remarks>` render natively in the IDE's Help Insight tooltip.

![A DocInsight doc-comment shown in the IDE Help Insight tooltip](docs/Images/IDE_DOCInsight.png)

### Code Flow View
Trace a routine's calls as a flowchart -- each box carries its DocInsight summary
(here `TCompileChecker.Run`).

![Code Flow View of TCompileChecker.Run with DocInsight summaries on each box](docs/Images/Graph_Calls_out.png)

### UML class view, with doc on hover
Search a type to see its members (visibility glyphs + full signatures); hover a
member for its DocInsight doc.

![UML class box for TCompileChecker with a member doc tooltip](docs/Images/Graph_Find.png)

### Where Used
A precise, clickable list of a symbol's callers -- 7 callers of
`ResolveActiveIndexDbs` -- beside its unit's call graph.

![Where-Used caller list for ResolveActiveIndexDbs in the graph viewer](docs/Images/Graph_Who_uses.png)

### AST-exact symbol query (CLI)
`drag-lint query --name TCompileChecker --json` returns every match with kind,
qualified name, section, file and precise line/impl ranges -- no comment or
string-literal noise.

![drag-lint query --json output for TCompileChecker](docs/Images/DRAG-Lint.exe_query_example1.png)

### Find callers, with source context (CLI)
`drag-lint query find-callers` lists every caller (7 here) with the surrounding
source lines.

![drag-lint find-callers output with code context](docs/Images/DRAG-Lint.exe_query_example2_Find_Callers.png)

### Semantic compile-check from the CLI
`drag-lint check-unit` compiles a unit in its project's context and reports
findings (here: clean).

![drag-lint check-unit clean result](docs/Images/DRAG-Lint.exe_query_example2.png)

---

## Diagrams and charts

**Ask the index a question about one symbol, get a clickable chart back.**
45 formal questions -- `butterfly`, `who-calls`, `what-it-calls`,
`who-writes`, `who-reads`, `change-impact`, `tested-by`, `effects`,
`touches-tables`, `class-surface`, `hierarchy`, `deps`, `cycles`, `wiring`,
`lifecycle`, `event-wiring`, `architecture`, `protocol-trace`,
`crosses-boundary`, `shown-where`, `exception-paths`, `consumers`,
`feeds-from`, `lands-where`, `round-trip` (one grid field, client -> pipe ->
server -> SQL and back; `--mode data-flow` draws only where the value goes, 1.69; since 2.11 a step under a condition says `only when ...`, and what the request rules out is left out with one note), `path`, `implementors`, `value-origin`, `value-use`,
`class-diagram`, `sequence`, `control-flow`, `sent-not-handled`,
`dependency-matrix`, `main-sequence`, `architecture-delta` (what changed in the unit dependencies between two indexes; `--db` the after index, `--counterpart-db` the before index), `risk` (complexity x missing coverage, from `import-coverage`), `hotspots` (a treemap of units by size, coloured by complexity) `change-coupling` (units that change together in the version-control history; `--since <rev|YYYY-MM-DD>`, `--min-support N`), `container-map` and `field-journey` (1.65), and since 1.66 `table-relations` (the ER page of the field repository: foreign keys, stored relations, lookups), `form-data-map` (one form or data module: datasets, sources, master-detail, bound controls, lookups), `findings-map` (a treemap of lint findings per unit; `--mode severity`, `--to <older lint-all.json>` for new / fixed) , `thread-map` (thread entries and the UI, globals and DI resolves they reach) and `datamodule-map` (one data module: its components by role, who binds / calls each, links to other modules, unused components marked; 1.67). `knowledge-map` (2.9) lists the units at risk because few people have changed them: people per unit from the git or hg history, units with a single owner with the most used one first, `--if-leaves "<person>"`, `--no-names`, `--html`. `value-origin` shows where the value
of a field, unit variable, property, parameter or function result comes from
(`data_flows`, numeric / Boolean / date-time value rows since 1.56; `--depth N`
steps, `--cap N` rows per step) and `value-use` where that value goes; a row
carries the class of the value, e.g. `[currency value]`. `sent-not-handled`
needs `--counterpart-db`.

**From RAD Studio:** put the caret on the symbol and pick the question from
**drag-lint > Reports**. The menu groups the questions by what you select
(routine, field or grid column, type, unit, project, table), resolves the
symbol under the caret to its full name, and runs the report in the
background. The chart opens in your browser; the text answer is copied to the
clipboard (and shown in a small IDE window) as a DocInsight `/// <remarks>`
block you can paste above the declaration -- it carries no autodoc marker, so
Auto Document leaves it alone. The same submenu holds **Forms for testers
(CSV)...**, a spreadsheet of every form and how to reach it. See
[IDE Menu Reference](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/IDE-Menu-Reference).

**From a terminal or an AI agent:** `drag-lint ask <id> --target <name>
--project <x.dproj> [--open]` -- it finds the indexes itself and prints the
answer as text. Every question is answered in-process by the engine; no
PowerShell is needed (pictures need Graphviz; `dot.exe` is found via env `DRAGLINT_DOT`, the settings.json `dot` key, PATH, then `%ProgramFiles%\Graphviz\bin`).

drag-lint is not a model: every chart comes from a formal call, and every row in
it is a fact from the index with a file and a line. Each answer is a bundle --
`graph.svg` whose rows link back to the source (`draglint://open`: a click is received by
`drag-lint-open.exe`, which hands it to the IDE plugin, once `drag-lint protocol register` has made
the link clickable -- see
[Click-to-source links](#click-to-source-links-draglint)), PNG and PDF exports of the same layout, a browser shell, a
`meta.json` that fingerprints the index and records the command that regenerates
the chart, and a `facts.json` that holds the chart as data (nodes, edges, file:line), and a ready-to-paste DocInsight `<remarks>` reference. Full reference,
one page per question: **[Diagrams and Charts](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Diagrams-and-Charts)**.

The three charts below are drag-lint's own code, produced by the engine's
`drag-lint ask` verb against a copy of its self-index at v1.17.0-alpha. (The PowerShell
emitters under `charts\src` remain in the repository only as an internal parity reference.)

### change-impact -- one function feeds closure, parse and lint

![change-impact of DRagLint.Preprocess.Profile.ProfileFromDproj: 15 routines in src/cli reach it within 3 caller hops](docs/Images/charts/change-impact-ProfileFromDproj.svg)

Question `change-impact`, target `DRagLint.Preprocess.Profile.ProfileFromDproj`,
depth 3. **15 routines** reach it: `pp-profile` and the index-profile resolver
directly, then the project closure (`BuildProjectFileScope`), `index`, `lint`,
`lint-all`, `reconcile-project` and `document` for a project. This is why reading
the platform PropertyGroups in that one function moved the extractor version.
Produced by `drag-lint ask change-impact --target DRagLint.Preprocess.Profile.ProfileFromDproj --depth 3 --cap 16`
(with every row shown).

### deps -- where the linter sits in the layering

![deps of DRagLint.Lint.Linter: 6 units use it, it uses 9, grouped by src folder](docs/Images/charts/deps-Lint-Linter.svg)

Question `deps`, target `DRagLint.Lint.Linter`. **6 units use it** (the CLI and
its program file, two LSP units, the MCP server, one lint unit); **it uses 9**
(core, parser, diagnostics, tree-sitter and three lint units). Boxes are `src\`
folders; a dashed edge is an implementation-section `uses`. Produced by
`drag-lint ask deps --target DRagLint.Lint.Linter`. The
whole-project `architecture` question on the same index draws 129 units in 23
zones with 598 internal edges -- correct, and too dense for a page, which is why
the one-unit view is shown here.

### butterfly -- the enum-value binding entry point

![butterfly of TCallResolver.ResolveEnumValueRead: 2 callers, 14 callees](docs/Images/charts/butterfly-ResolveEnumValueRead.svg)

Question `butterfly`, target
`DRagLint.Index.CallResolver.TCallResolver.ResolveEnumValueRead`, depth 2.
**2 callers** (the store's enum-value and call-target resolve passes) and
**14 callee rows** (scope checks, the identical-copy collapse, the symbol-store
lookups). Produced by
`drag-lint ask butterfly --target DRagLint.Index.CallResolver.TCallResolver.ResolveEnumValueRead --depth 2`.

---

## Quick start

**No project at hand?** Try the commands on the demo program [demos/OrderDesk](demos/OrderDesk/README.md): the same
small order desk with faults and repaired, with a table of the faults.

### Install: the setup or the zip

`drag-lint-setup-<version>.exe` on the [Releases page](https://github.com/Alexl-git/Delphi-RAG-Lint/releases)
installs the engine with its rules and parser DLLs and, as ticked components, the
DL Console, the conversion-rules editor, the call-graph tool, Graphviz, the RAD
Studio 13 plugin, the VS Code extension, the WebView2 Runtime (when missing) and the
YADF formatter, for you alone (no admin rights) or for all users. Without RAD Studio 13
(Delphi 5 to 12, VS Code or AI tools only) pick the second selection type. Its status is **experimental** until it has passed a clean-machine test.
The alternative is the zip `drag-lint-vX.Y.Z-win64.zip`: unzip it into an empty
folder and keep the files together. The zip holds neither the IDE plugin nor
Graphviz: both come with the setup (for Graphviz your own install also works, see
[Where the charts find Graphviz](docs/wiki/Chart-Graphviz-Lookup.md)). What the setup changes and what uninstall
undoes: [Setup installer](docs/wiki/Setup-Installer.md).

### Common questions -> command

The fastest command for each question people actually ask. This table is also the
first thing `drag-lint --help` prints, and it lives in `docs/AI-USAGE.md` too;
the three must agree (see the DOCS-IN-SYNC rule in `CLAUDE.md`).

| Question | Command |
|---|---|
| What is in this unit? | `drag-lint outline --in <U.pas> --db <db>` |
| Is this report still true? | `drag-lint compare --in <U.pas> --line <L>` |
| Which unit declares `X`? | `drag-lint find-unit --name X --in <U.pas> --db <db>` |
| Where is `X`, what is its signature? | `drag-lint query --name X --db <db>` |
| Who calls `X`? | `drag-lint query find-callers --name X --db <db>` |
| Who calls `X` in all my projects? | `drag-lint query find-callers --qname Unit.X --group all` |
| Which program handles the command this one sends? | `drag-lint query border-links --group app --name cmdLoad` ([more](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/query-border-links); `--candidates` finds likely constants) |
| Change `X` without reading the file | `drag-lint context --task "modify <Unit.TType.X>" --db <db> --format markdown` |
| Is unit `U` part of project `P`? | `drag-lint query --name U --db <P.sqlite> --exact` |
| What are the members of a type? | `drag-lint surface --qname <Unit.TType> --db <db>` |
| Where does a DOC COMMENT say this? | `drag-lint query find --doc-contains "<phrase>" --db <db>` |
| Which DECLARATIONS say this? | `drag-lint query find --decl-contains "stored IsFontStored" --kind property --db <db>` |
| Where is this message / caption / SQL? | `drag-lint query --text "<phrase>" --db <db>` |
| Find by meaning / doc prose (name unknown)? | `drag-lint query --concept "<words>" --db <db>` |
| Which files reference unit `U`? | `drag-lint query unit-usage --unit U --db <db>` |
| Which database covers this file? | `drag-lint resolve-dbs --in <U.pas>` |
| Re-hash a stale review marker? | `drag-lint allow <U.pas> --fix-line <L> --fix-rule review-marker-stale --apply` |
| What is wrong with this file? | `drag-lint lint <U.pas>` |
| ...with the whole project? | `drag-lint lint-all --db <db>` |
| ...only on what changed since a revision? | `drag-lint lint-all --db <db> --changed-since <rev>` (git or hg; refuses with exit 2 instead of guessing: unknown revision, no working copy) |
| Record that a finding was reviewed | `drag-lint allow <U.pas> --fix-line <L> --fix-rule <id> --apply` (re-stamp after re-reading: add `--reason "REVIEWED <yyyy-mm-dd> <why>"`; one quoted string, never split at a comma); exit 1 when lint reports no such finding on the line. A stale marker is re-hashed in place with `--fix-rule review-marker-stale --fix-line <marker line>` (reason kept, REVIEWED stamp dropped). |
| Repair what the linter can repair | `drag-lint lint-all --db <db> --fix` (preview), then `--fix --apply` |

> **An explicit `--db` must exist.** If any path you pass is not there, the verb
> names it (with its position, `--db #2 of 3`) on stderr and exits 2 -- it never
> answers from the databases that happened to open. A narrowed answer is
> indistinguishable from a complete one. Omit `--db` and the manifest resolver
> supplies the set, dropping absent files itself. With `--project`, a reader
> resolved through the consumer DB list opens the project's OWN index (its exact
> manifest section, else `<project dir>\_D-RAG\<base>.sqlite`) plus the platform
> library -- no sibling project's DB. Two readers are exceptions: `outline --in
> F --project P` also opens the DBs that hold or folder-match `F` (siblings
> included), and the unused-code rules of `lint` and `lint-all` open the indexes
> of the other projects that compile a unit: those of the manifest, of the same
> `.groupproj`, of the unit's `dl:shared` header and of `--shared-db`, never one
> that only lies in the same folder (2.8); `lint-all` names the indexes it asked. `index` (given `--project` or a `.dpr`/`.dproj`) and
> `refresh-findings` write to that own index and refuse when two sections claim
> the project; `compile-check` caches only into an explicit `--db` or the
> project's unique manifest section. A `"db"` in `.drag-lint.json` counts as an
> explicit `--db`.
>
> **Output encoding (every verb, stdout and stderr).** The default is 7-bit ASCII:
> each non-ASCII UTF-16 code unit is written `\uXXXX` (lower-case hex; a character
> outside the BMP is its surrogate pair), which inside `--json` is the JSON escape
> itself, so a JSON reader gets the exact string back; in text output it is
> reversible unless the original held a literal backslash-`u`-four-hex sequence.
> ASCII output is byte-for-byte what it always was. `--output-encoding utf8` or
> `utf16` writes UTF-8 / UTF-16LE instead (no BOM); `"outputEncoding": "utf8"` in
> `.drag-lint.json` sets it when the command line does not; any other value is an
> argument error (exit 3). Files a verb writes (`--output`, reports) obey it too. When an ascii run turns non-ASCII characters into `\uXXXX` escapes it prints ONE stderr warning naming the count and how to switch (`--output-encoding utf8`, or `"outputEncoding"` in `.drag-lint.json`); a JSON file written with `--output` then also carries a leading `"lossy_output": N`.
> Non-ANSI characters in paths are stored in the index intact (they were `?`
> before 2026-10-26).

> **User defaults (1.69).** `--no-user-defaults` (every verb) makes the engine read no
> `.drag-lint.json` found by walking up from the working directory -- no `"db"`, `"project"`
> or `"docs"` default and no `(loaded defaults from ...)` note. The same is switched on by the
> environment variable `DRAGLINT_NO_USER_DEFAULTS=1` (inherited by `index --all` workers), by
> a file named `drag-lint.no-user-defaults` beside the exe (a copy-local marker for engine
> copies), or by `"settings": {"ignoreLocalConfig": true}` in the engine's own `drag-lint.json`.
>
> **Engine isolation (1.70).** `"isolated": true` at the top of the `drag-lint.json` beside the
> exe isolates that engine copy fully: no walked-up `.drag-lint.json` and no `%APPDATA%` manifest
> (layout v2) -- only `DRAGLINT_MANIFEST` / `--manifest` can replace that file. The library
> Studio is `"settings": {"studio": "<BDS key>"}` when set (it beats a `.dproj` ProjectVersion;
> `--target-compiler` beats it), else BDS 37.0 (Delphi 13) when registered, else the newest
> installed BDS.

> **Exit codes of the read-only verbs follow grep -- `1` is an ANSWER.** `0` = answered with
> results; `1` = answered, EMPTY or NOT FOUND (`query`, `query find-callers` -- `--json` prints
> `[]` --, `ancestors`, `descendants`, `context`, `call-path`, `reverse-calltree`); `2` = usage
> error, an unknown `callgraph --format`, or a `--db` that is missing or at an OLD SCHEMA (also a
> manifest-resolved list whose every database is stale) -- nothing was answered; `3` = FATAL,
> or a stdout pipe the reader closed early (`| head`): one plain sentence on stderr (2.11), and never 0, so a truncated run never reads as
> clean. `10` (2.12) = one of the DLLs of the program (tree-sitter, a grammar, sqlite3) is missing, damaged or of the wrong kind: stderr names the file, stdout is empty, no window opens. `lint` / `lint-all` use the opposite polarity: `1` = findings survived (`--fail-on`).
> A source file that exists but cannot be opened (locked by another process, no access) is skipped and named on stderr (`drag-lint: notice: unreadable-files -- SKIP <path>: ...`; notice row `unreadable-files`); the other files are linted, and a run that would exit 0 exits 2.
> A rule that raises an exception (2.7) costs only its own findings for that unit, in `lint`, `lint-all`, `lint-project`, the language server and the MCP server. stderr says `rule <id>: skipped for <file> (<class>: <message>)`, and the `--json` array holds a `rule-skipped-error` row marked `"kind": "notice"`. Every other rule reports, and a run that would exit 0 exits 2. A rule that runs out of memory is skipped in the same way (2.20), and the run ends with exit 3. A broken database, an index that is too old and unreadable settings still end the run. A rule that runs over its time budget (`rule_time_budget_ms`) on a file makes the run incomplete in the same way (2.8): the count line ends ` -- incomplete: N rule(s) not finished in time on M file(s): <rules>`, stderr names the rules, the `--json` array holds a `rule-skipped-budget` row per file (`"kind": "notice"`, `skipped_rules`, `"incomplete": true`), SARIF has `invocations[0].properties.incomplete`, and a run that would exit 0 exits 2.
>
> From 2.7 this holds for every command. The engine waits up to half a second for a locked file (one second for a settings file, three seconds in one run), then:
>
> - Commands that answer over many files (`lint`, `lint-all`, `lint-project`, `query`, `usages`, `syntax-count`, `todos`, `metrics`, the `bookmarks` list) go on without the file. It is named on stderr and in the `--json` document: an `unreadable-files` row at the end of an array, the member `unreadable_files` in an object. The exit code is not 0.
> - Commands that need the file (one routine, a rename, a project's settings, `index`) stop with `error[unreadable-file]: ...` (one JSON object on stderr under `--json`) and exit 2.
> - A settings file that cannot be read (`drag-lint-lint.json`, a baseline, a rule file, `drag-lint-project.json`) stops the run with `error[unreadable-settings]: ...` and exit 2. Nothing is linted with other settings than yours.
> - The servers (`lsp`, `serve`) wait anew in every request and go on running. MCP: the answer of the tool names the file (a row or the member `unreadable_files` in a JSON answer, a last line in a text answer); a tool that needs the file answers `isError`. LSP: one `window/showMessage` warning per file and request, never a diagnostic.
> - Before 2.7 the second and third kind ended with `FATAL` and exit 3 (for example `index` with a locked source or project file). A script that tests for 3 there has to test for 2.
>
> Under `--json` stdout holds the document only: lines for a person (`ERROR: ...`, `Database not found ...`) go to stderr. The exit code did not change.


**The traps, because each one turns a correct command into a silent zero:**

* `find-callers` (plain form) matches the **bare member name**. `--name TFoo.Bar` returns 0 there;
  `--name Bar` returns the call sites. With `--resolved`, `--name TFoo.Bar` (or `--qname Unit.TFoo.Bar`, 1.66)
  narrows to ONE class, while `--resolved --name Bar` lists the callers of every `Bar` in the project.
  The 0-caller hint says so and names the bare name. A name NO symbol has answers `no symbol <name> in this database` on
  stderr instead of the `usages --rw` hint (1.66; exit stays 1), so a typo no longer reads as "nobody calls it". A property getter/setter (`GetFoo`) is also 0 in the plain form -- the default
  stays name-based -- and its hint points at `usages --rw`, which lists the readers and writers of a member, plain backing fields included (`find-callers --resolved` still reaches it through the property).
  `usages` counts a qualified call `FHost.Feed(x)` once (it used to count the stored call + member-access pair twice).
  `usages --scope symbol|project|group|everywhere` (1.52): the default `symbol` answers the declaration a position (`--in F --line L --col C`) or a qualified name is bound to, in this project; `project` every object of the name in this project (a bare `--name` with no position; `symbol` and `project` skip a `library-*.sqlite` database unless every `--db` is one), `group` the name in every project of `--group <x.groupproj>`, `everywhere` the name in every index the manifest knows. The IDE (Find Usages submenu + panel scope box), the LSP references (`dragLint.usagesScope`) and the MCP `find_usages` tool use the same four words.
* `find-callers` also reports interface dispatch (RB-5): a method reached only THROUGH an interface method it implements
  lists those sites as a separate `via <IFoo.Bar> dispatch` group; `--json` rows gain `via` (the interface method),
  `via_kind` (`interface`) and, when the `implements` edge is ambiguous, `via_edge`, all placed before `resolution`.
  `impact` lists an interface method's implementors (`--format json`: `implementors`, `via_dispatch` [of via, kind, sites]),
  `context` adds `## Callers via interface dispatch` sections (JSON: a `via_dispatch` array of `{via, kind, sites}`), and `call-path` follows an interface method to its implementors.
* `implementors --target <IFoo|IFoo.Bar|TFoo|TFoo.Bar>` is the interface report (1.40): which classes implement an
  interface and how (`lists` / `via` a derived interface / `inherited` / `delegated` by an `implements` property), which
  method answers an interface method in each class (resolution clauses `IJob.Execute = RunJob` included), the call/read/write
  sites of an interface member (attributed to the member, RB-5), a class's interfaces and what answers each member, and for a
  class method the members it answers (`--uses`: the sites reaching it; `--max-sites N` caps the list). `--json` = `implementors/1`; `--format dot|mermaid`;
  `--library-db` adds library implementor counts (`--include-library` lists them). Chart: `ask implementors`. `query implementors` is an alias of the same verb (same flags and exit codes; `--name` is accepted for `--target`). MCP: `get_implementors`.
* `find-unit` for an **RTL / VCL / third-party** symbol needs the **platform
  library** database (`resolve-dbs --platform win64`), not a project DB - a
  project DB holds only that project's own units.
* `query --name U --exact` against a **project** DB answers MEMBERSHIP in both
  directions: a project DB is exactly the compile closure, so a miss is a real
  answer, not a lookup failure.
* `query unit-usage` without `--in` answers the project-wide question (which files
  reference the unit, and which merely IMPORT it; `--limit N` lists the first N and
  keeps the full counts); with `--in` it answers about one file. Its candidate set is the uses graph, since in Delphi you cannot name an
  export without a uses entry. For an RTL/VCL/third-party unit whose exports live
  in the platform library index, the project DB alone still answers the
  project-wide form: you get the importer list with the `uses` line, and an
  explicit note that reference counts were NOT computed -- never `DEAD IMPORT`,
  which without the export surface would be an artefact rather than a fact. Pass
  the library DB as a second `--db` for the breakdown. The `--in` form still
  exits 2, because "which of U's exports does this file use" is unanswerable
  without U's exports.
* `query --text` searches **string literals, DFM, SQL and COMMENT PROSE** -- `//`,
  `{ }`, `(* *)` and `///`. It still does NOT search source text (identifiers,
  declarations); use `query find --decl-contains` for a declaring line.
  Narrow with `--kind literal|const|resourcestring|format|comment|doc|dfm-prop|sql-exception|sql-joined|name-ref`;
  `--kind literal` reproduces the behaviour from before comments were indexed.
  SQL built over several `SQL.Add` lines or a `SQL.Text` / `CommandText` concatenation is also
  stored JOINED, so a phrase spanning the lines matches (`--kind sql-joined`, also under `--source sql`).
  A parameter or field named through a constant (`ParamByName(FLD_X)`, `FieldByName`, `FindParam`,
  `FindField`) answers the constant's VALUE: each `const` hit is followed by those call sites
  (`--kind name-ref`, text `FLD_X = value`; matched by the constant's name).
* `lint <file>` is a strict **subset** of `lint-all`: project-wide rules
  (unused-public-symbol, unused-unit-in-uses, the uses-edge and duplicate-global
  rules) can only fire in `lint-all`. Never report "clean" from a per-file run.
* A desktop tool acting on its own user's command line, environment, registry / INI and dialog choices can run the
  taint rules with `--taint-profile desktop` (or `"taint": { "profile": "desktop" }` in the lint config): those
  sources are trusted, typed text / network / database sources stay. The default, `strict`, trusts none; servers and
  services keep it.
* `context` wants the **fully qualified** name - `Unit.TType.Member`. It returns the
  relevant slice instead of whole source files; add `--full-surface` only when the
  task is about a form's components, DFM or event wiring.
* A `note: N of M indexed file(s) changed since this index was built` line means
  **reindex first**. The answer may be stale. A file saved while an `index` run is reading
  is read once more by that run (`read again, edited during this run: <file>`).
  The note is on **stderr**, never inside a JSON document. The object envelopes of
  `reverse-calltree`, `butterfly`, `callgraph`, `sql`, `schema` and `deps-report`
  also carry `"stale": true|false` and `"stale_files": <n>`, so a consumer can
  surface staleness without reading stderr (`stale` is `false` for an index too
  old to carry the freshness stamp, exactly as the note is silent then).

  `lint-all --json` (and `--format json|sarif`) writes NOTHING to stderr on the success path (no
  progress lines, no control-channel line, no scope notes), so a `2>&1` capture is still one
  parseable document; errors and warnings stay on stderr.

Add `--json` to any query for machine-readable output.

**Under `--json` stdout is exactly one JSON document** (2.8, also with `--preview-json` and `--format json|sarif`): on
success and when nothing is found. Notes and progress go to stderr. A usage error or a refusal leaves stdout empty, the
message on stderr and the exit code. With `--output <file>` the answer is in the file and stdout stays empty. A verb that has no answer of its own writes one of two documents: `drag-lint/not-found/1` (nothing found, with the `message`),
`drag-lint/cli-result/1`
(a text answer, its lines in `lines`). A change refused under `--apply` (2.12, exit 1 or 2) is the exception to the empty
stdout: `drag-lint/apply-result/1` with `"applied": false` and `refused` (`code`, `reason`); `rename`, `safe-delete`,
`extract-method` and `find-unit` answer a written change with the same schema and `"applied": true`. New document names: `drag-lint/cycles/1` (`cycles --json`; `--format json` keeps
the bare array), `drag-lint/cycles-plan/1`, `drag-lint/find-deadcode/1`, `drag-lint/pp-profile/1`,
`drag-lint/uses-report/1`, `drag-lint/index/1`, `drag-lint/resolve-dbs/1` (`resolve-dbs --project` that names no index).
`find-callees --json` rows also carry `file` and `line` of the call. `lsp` and `serve` are not affected.

### Standalone CLI

1. Download the [latest release](https://github.com/Alexl-git/Delphi-RAG-Lint/releases)
   (`drag-lint.exe` + `tree-sitter*.dll`).
2. Put them in the same directory.
3. Index a Delphi project:
   ```
   drag-lint index --project C:\Projects\MyApp\MyApp.dproj --db myapp.sqlite
   ```
4. Query symbols:
   ```
   drag-lint query --name TFoo --db myapp.sqlite
   drag-lint surface --qname Unit.TFoo --db myapp.sqlite
   drag-lint impact --qname Unit.TFoo.DoBar --db myapp.sqlite
   ```

### Scan type and mode: two independent axes

**Scan TYPE is declared by the target, not by a flag:**

| Target | Type | What lands in the DB |
|---|---|---|
| `.dpr` / `.dproj` | **Project** | exactly the **compile closure** - the project's members, the project-local units they use transitively, each unit's sibling `.dfm`, the `{$I}` include files, and the project file. Units resolved through a Delphi **Library/Browsing** path are excluded (they belong to the library index), and loose unreferenced files in the project folder are excluded. |
| a folder | **Library** | every scannable file under the tree (subject to excludes). |

The project row means `index --project <file>` or a manifest `include` naming the
project file. A POSITIONAL `index <file.dproj>` is not a closure scan: it refreshes
only that one file, with no project defines, into the project's own database.

**A project DB belongs to one project.** A project-scoped run (`--project`, or a
positional `.dpr`/`.dproj`) into a DB whose `project_tag` names a DIFFERENT project
is refused (exit 2, naming both and suggesting `resolve-dbs --project <x>`), leaving
the DB byte-identical; `--rebuild` proceeds with a NOTE, replacing the other closure
wholesale. An untagged DB (fresh, folder-built, or pre-1.18) is accepted. (1.31.2)

**First use builds the project index (1.44).** A query verb given `--project <x.dproj>` and no `--db` builds a missing project index at its proper path (the manifest owner, else `<project dir>\_D-RAG\<base>.sqlite`) and says so on one stderr line; `--no-create` skips that. It never builds with an explicit `--db`, with no project known, or from a private engine copy, and `resolve-dbs` stays read-only: it marks each missing path on stderr and prints the index command. `usages --in <file>` finds the project itself and follows the same rule; the `lsp` and `serve` servers never build.

**MODE is chosen per run, independently of type:**

| Mode | Meaning |
|---|---|
| `--recompile` (default) | incremental - only content-changed files are re-parsed, then the resolve passes re-run. |
| `--rebuild` | from scratch. A safety valve, not a correctness requirement: on the same input both modes converge to identical content. It clears the WHOLE database, so a folder or file target narrower than what the database holds (`index <subdir> --rebuild --db <library>`) is refused with exit 2 before any write; re-parse just that target with `--force-reparse`. A project rebuild (`--project`) still clears the whole project database. |

Prefer **one DB per project**: a project DB answers questions about that project
exactly. A question that spans projects needs several `--db` flags -
`drag-lint resolve-dbs --platform <p>` lists every configured DB, and
`resolve-dbs --project <x.dproj>` / `--in <x.pas>` resolves a single target.

**The first `--db` is the primary; every later one is an extra store.** The
primary answers the query and is the only store contributing *resolved* call
edges - extras are searched by *name* for callers and used-in units. So the DB
that owns the code under the question goes first, the platform library after it.
The rule is the same for `document`, `lint-all`, `lint-project` and the
exporters, so one `--db` list works across verbs: a block written by
`document --db P --db L` is accepted by `lint-all --db P --db L`.

### First install and updates: the library re-index

After the first install, and after any update that bumps the extractor (1.52.1 is one: extractor 1.42.0-alpha), drag-lint re-indexes the platform libraries (Win32 and Win64) in the background. Measured with 2.6.0 on a fast development machine that was busy with other work: about 46 minutes per library, both side by side. It uses a lot of CPU, but the machine stays usable. Later indexing is incremental.

### Indexing the Delphi RTL/VCL libraries

To build one index over everything Delphi itself knows about - the IDE's
**Library** and **Browsing** search paths, read straight from the registry,
deduplicated, with `$(BDS)` / `$(Platform)` macros expanded - use the
`--scan-libraries-*` flags (no project or path needed):

```
drag-lint index --scan-libraries-win --db Library.sqlite   # Win32 + Win64 (default)
drag-lint index --scan-libraries-all --db Library.sqlite   # every registered platform
```

- **`--scan-libraries-win`** covers the IDE's native targets (Win32 + Win64).
  Because the RTL / VCL / FMX `.pas` source is shared across platforms, this
  already captures essentially all library source. (Its older spelling is listed
  under "Flag aliases:" in `drag-lint --help`.)
- **`--scan-libraries-all`** enumerates **every** platform subkey under
  `...\BDS\37.0\Library` (Android*, iOS*, Linux64, OSX*, Win64x, ...). On top of
  the Win set it pulls in the platform-specific source trees - `source\rtl\posix`,
  `source\rtl\ios`, `posix\osx` - so symbols like `Posix.*`, `iOSapi.*`,
  `Macapi.*` and `Androidapi.*` resolve too.

Both probe HKCU + HKLM in both the 32- and 64-bit registry views and fold the
results into a single deduplicated folder set. Add `--dry-run` to print the
resolved folder list without indexing.

### I installed new 3rd-party components. How to rebuild the library index

When you install a new third-party package (DevExpress, TMS, Raize, Async
Professional, ...), its component installer registers its source/DCU folders on
the IDE's **Library** and **Browsing** search paths. The library index does
**not** update itself - it is a snapshot of those paths from the last scan, so
symbols from the new components stay unresolved until you rebuild it.

**1. Confirm what's missing (optional but quick).** `library-drift` lists every
registry root that is not yet in the index and exits non-zero if there's drift -
run it right after installing to see the new folders:

```
drag-lint library-drift                       # active platform
drag-lint library-drift --platform win64      # a specific platform
```

Any `MISSING: <path>` line is a component folder the current index doesn't cover.

**2. Rebuild the library index.** Pick whichever matches how your indexes are
managed:

- **This repo's managed indexes (recommended here).** The `Library` section of
  the named-DB manifest (`third_party/dll-win64/drag-lint.json`) has
  `"source": "registry-libraries"` and rebuilds both platform DBs
  (`<shared library dir>\library-Win32-D13.sqlite` /
  `library-Win64-D13.sqlite`: one library per platform AND compiler, `D13` =
  Studio 37.0; a legacy `library-<Platform>.sqlite` is still read until
  `drag-lint migrate-dbs --apply` renames it) straight from the registry.
  Since 2.1 that section's `include` also lists the JVCL source tree (JVCL units are in the library DB after the next rebuild; a directory scan of JVCL = 8524 files, 594k symbols, about 29 min on a loaded machine).
  Rebuild **only** that section - no need to touch the project indexes:

  ```
  drag-lint index --all --only Library            # both platforms, from the manifest
  drag-lint index --all --only Library --dry-run  # preview: prints the two target DBs first
  drag-lint index --all --fresh                  # 1.68: rebuild every platform library FROM SCRATCH, in parallel, swapped in on success
  ```

- **A standalone library DB (no manifest).** Re-run the same `--scan-libraries-*`
  scan that first built it, pointing at the same `--db` file (it is rebuilt in
  place):

  ```
  drag-lint index --scan-libraries-win --db Library.sqlite   # Win32 + Win64
  drag-lint index --scan-libraries-all --db Library.sqlite   # every registered platform
  ```

**3. Verify.** Re-run `library-drift` - it should now report **0 missing** (exit
0). If a folder still shows as `MISSING`, the component didn't register that path
on the IDE search paths; add it under **Tools -> Options -> Language -> Delphi ->
Library** (Library or Browsing path) for the right platform, then rebuild again.
A root listed as `EXCLUDED BY CONFIG` (JSON `excludedRoots`) is pruned by the
section's `exclude` globs (e.g. `"Win64"`) and is not counted as drift.

Notes:

- **Close nothing / rebuild anytime** - this is a CLI (`.exe`) scan; RAD Studio
  can stay open. If the target `.sqlite` is locked, an orphaned `drag-lint.exe`
  is holding it - stop that process (not the IDE) and retry.
- **After rebuilding, restart the IDE plugin's LSP** (or reopen the project) so
  the running plugin picks up the refreshed `library-*.sqlite`. The CLI sees the
  new DB immediately.
- The scan reads the RTL/VCL/FMX and third-party **source** paths; components
  shipped as DCU-only still resolve for uses/dependency purposes but won't have
  browsable source bodies.

### Conditional defines: project copies and per-project notes

A project index is built with the project's own defines (`DEBUG`, `madExcept`,
...), the platform library with the compiler's built-ins. Since 1.67 every index
records each unit's conditional header and an active-code fingerprint, and:

- **Project copies** (`"settings": { "conditionalCopies": "auto" }`, the default:
  only for a project that resolves against a library -- section `"libraryResolve": true` (or `"libraryResolve": "<section name or path>"`)
  or `--library-db`; `"on"` always, `"off"` never). `index --project` gives the project its own copy of a
  library unit it reaches when its defines select different code in it. The `Done.`
  line ends with `copies=<n>` (`off`, or `n/a` for a library built before 1.67).
  Environment defines (compiler, platform, CPU) never cause a copy. Copies are
  never linted, dead-code-checked or documented as project code, and autodoc never
  writes into a vendor unit.
- **Lookup order**: the project index answers first; readers that merge several
  indexes drop the library's rows for a file the project holds as a copy.
- **Per-project notes**: when two indexes compile a unit differently (a copy vs.
  the library, or a common unit under different defines), `hover` (md / json), the
  LSP / IDE popup and MCP `get_symbol_doc` show every build's notes under its
  project label, first a divergence line naming projects and defines:

  ```
  - Conditional code differs: ProjA (proj_x) | ProjB = library
  - [ProjA] Called from: LibUnit.LibRun (LibUnit.pas), LibUnit.TLibThing.XOnly (LibUnit.pas), main block (ProjA.dpr)
  - [ProjB] Called from: LibUnit.LibRun (LibUnit.pas), main block (ProjB.dpr) ?
  ```

  JSON: `project_notes[]` and `conditional_divergence`. `--project` narrows the
  answer, not the notes. Builds that agree print exactly what they printed before.

Wiki: [conditional-index](docs/wiki/conditional-index.md).

### Untangling unit dependencies (cycles + uses cleanup)

This works because of the thorough index of the Delphi platform library and of your project: every unit, `uses`
edge, symbol and reference is already in a local database, so drag-lint knows which symbol ties a cycle together
and who uses it. The work runs locally and needs no AI and no internet: `cycles`, `--plan` and `--fix` make no
network or model call (the only programs they start are your own `msbuild`, to prove an edit, and this engine
re-indexing). In short: `index --project X.dproj --db d.sqlite`, then `cycles --db d.sqlite --causes`, then
`cycles --fix --project X.dproj --db d.sqlite` (dry run), then the same with `--apply`; the steps are spelled out on the
wiki page [Circular Uses Report (cycles + fix plan)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Circular-Uses-Report-cycles-fix-plan).
Find circular unit dependencies and the exact `uses` lines that form them:

```
drag-lint cycles --db myapp.sqlite --edges
drag-lint cycles --db myapp.sqlite --hub
```

`--hub` tells a star from a tangle: for each group it names the hub units (a unit whose
removal leaves the rest acyclic), the uses edges and reference weights on each side of
the hub, whether cutting one side alone breaks the group, what the spokes take from the hub
(globals with the member names read through them, routines), what the hub takes from the
spokes, and the dead `uses` inside the group. Read-only; it never runs the planner.

`cycles --plan --hub-surface [--cycle <n> | --unit <stem>] [--apply] [--no-backup]` plans recipe R3
for a group with exactly one hub that the spokes read through ONE global instance (a main form):
a new leaf unit `<Hub>.Hub` with an interface that has one property per field and one method per
method the spokes read through the global, the hub class implementing it (heritage, accessors, a
hand-over in AfterConstruction / BeforeDestruction) and a receiver-only rewrite in every spoke
(`frmMain.edtX.Text` becomes `MainHub.edtX.Text`); a spoke that names nothing else of the hub drops
it from its uses; `Inc` / `Dec` of an integer field becomes an assignment.
Since 1.49 (hub-SCC P3) a free routine of the hub that a spoke still calls goes through an R1 pointer in
`<Hub>.Hub` (`T<Name>Ptr` / `<Name>Ptr`, assigned in the hub's initialization), and with a platform library an
ancestor's public member (`frmMain.Invalidate`) is on the surface. P6 prep: the dry run is the normal playbook with R3
(and the `--hub` block) in place of Part A for a hub-shaped group, and `cycles --causes --format json --hub-surface`
gives R3's `fix` object (`part: r3`) for such a group without running the planner. A bare use, a write to the global or to a designer field, another var-parameter use or
an ancestor's member refuses that spoke only. Since 1.51 (P6, after the recipe was applied to a 78-unit
application that then built with 0 errors and had no cycle left) `cycles --plan` asks R3 first WITHOUT the switch:
a group R3 predicts to break gets R3 in place of Part A / Part B, every other group its plan as before;
`--no-hub-surface` gives the planner's own plan for every group. `--hub-surface` by name is still what
`--apply` and the `--causes --format json` fix object need (`--fix` cannot run R3 yet), and it also shows R3 for
a group it cannot break and a note for each group it refuses. The dry run writes nothing, `--apply`
writes one group and runs no compile gate yet: build the project after it.

Each cycle lists its `A uses B [interface|implementation]` edges, marks the
**interface** edges as move-to-implementation candidates, and flags layering
inversions (e.g. a COMMON unit reaching into CLIENT). Add **`--causes`** to
pinpoint the *specific symbols* in `A`'s interface that force the dependency on
`B` (the types/vars/methods to move or extract) -- with the line numbers, and an
honest note where the index couldn't resolve a reference.

Or generate a **mechanical refactoring playbook** -- written so that a model with
no project context (or a junior dev) can follow it literally to a compiling tree:

```
drag-lint cycles --db myapp.sqlite --plan > cycle-plan.md
```

Per cycle it gives:

* **what moves where** -- each load-bearing symbol with its kind and a recipe for
  that kind: an enum / record / constant / variable moves unchanged (exact
  `file` lines, doc comment included); a class whose method bodies use the cycle
  is NOT moved -- a base class carrying just the members its consumers use is
  extracted into the leaf unit instead, and the reason is given. Every unit that
  uses a moved symbol is listed with its section and first-use line;
* **uses decisions** -- per unit, whether the old cycle partner is kept, moved
  from the interface to the implementation uses, or removed (only when nothing
  else from it is used in that section);
* **the new units** (`<Declaring>.Untangle.pas`; an existing `<Declaring>.Untangle` that still uses no unit of the cycle is extended in place instead) with their full text, and the
  rule for their uses clause (never a unit of the cycle);
* **every edit** to every file, `.dpr` and `.dproj` included, as current text +
  new text, listed bottom-up so line numbers stay valid;
* **DONE** and a **checklist** that ends with the re-index command and the exact
  output `drag-lint cycles` must print afterwards -- predicted by replaying the
  plan on the uses graph -- plus what to do for each compile error the edits can
  produce.

Since 1.43: two units whose moved types need each other (the F2047 shape) share ONE
new unit, with forward declarations, instead of two new units that would be F2047
again; a set that cannot share one `type` block refuses `coupling-remains`, as does
a plan whose own prediction still shows the interface coupling. `Unit.GVar` follows
its move to `Unit.Untangle.GVar` (code only, never a comment or a string). A routine
passed as a whole argument goes through its pointer. A call run from the consumer's
`finalization` section is no `init-order` case any more; it is cut unless the
declaring unit, finalized first after the cut, could show finalized state
(`finalization-order`).

An interface-coupled cycle is cut to a legal implementation-only one (Part A); an
**optional Part B** names the edge whose globals can move next, and re-running
`--plan` on the edited tree prints it as the same kind of steps. On the
`circular-demo` project, applying Part A and then Part B literally compiles,
prints exactly the predicted output at each stage (the last being `No circular
unit dependencies found.`), and the program's output is byte-identical to the
original's. **Followability is measured, not claimed:** Haiku at its lowest
effort, given only that report and a fresh copy of the project ("Break the
cycle."), produced a tree that compiled with 0 errors and matched the predicted
`cycles` output -- 4 of 4 criteria, first on 2026-09-23 and again on 2026-09-28
against engine 1.19.0-alpha. The report shape before it failed the same test,
which is how the playbook got its current form.

> **Worked example:** [docs/examples/circular-uses-demo/](docs/examples/circular-uses-demo/)
> is a tiny compiling two-unit cycle, with the exact `--edges` / `--causes` /
> `--plan` output drag-lint produces for it captured verbatim in
> [REPORT.md](docs/examples/circular-uses-demo/REPORT.md). (`circular-uses` is
> also a built-in lint rule, off by default since 2.13; `--enable circular-uses`, or
> its id under `enabled` in `drag-lint-lint.json`, switches it on.)

Then propose and apply the
cleanup, **verified by the compiler** so it never breaks the build:

```
drag-lint uses-audit MyUnit.pas --db myapp.sqlite                       # propose
drag-lint uses-fix --project MyApp.dproj --db myapp.sqlite              # dry-run sweep report
drag-lint uses-fix MyUnit.pas --project MyApp.dproj --db myapp.sqlite --apply   # apply (.bak backup)
```

> **Caveat (important):** `uses-fix`'s per-unit verify is **best-effort, not a
> faithful full-build check** -- a single-unit `dcc` compile can reuse a stale
> `.dcu` (masking a real error) or abort on an RTL dependency. Treat
> `cycles`/`uses-audit` as **advisory** (they pinpoint candidates, and the index
> can miss refs like `set` types), and **always do a full project build** after
> `--apply` (revert from the newest `.bak` if it fails; an older one is never overwritten). Reliable bulk cleanup needs
> full-project-build verification, not per-unit compiles.

### A cycle report, generated not written

[`circular-demo/`](circular-demo/) is a small sample project (10 units) with
three genuine `uses` cycles that still compile, each a different shape: a
four-unit cycle coupled through `interface` uses and shared globals (one of its
four edges is an `implementation` uses, which is exactly what makes it legal
Delphi); a three-unit implementation-only cycle whose only cheap cut is a single
routine call; and a two-unit implementation-only cycle whose only cheap cut is a
member access behind `is` / `as`. The report plans the first one mechanically
and says, per edge, why it refuses the other two. The full writeup is at
[circular-demo/CYCLE-REPORT.md](circular-demo/CYCLE-REPORT.md).

**This report is produced by drag-lint, not written by an AI.** It is the
literal stdout of two commands, run against the indexed project:

```
drag-lint index  --project circular-demo\CircularDemo.dproj --db circular-demo\_D-RAG\CircularDemo.sqlite
drag-lint cycles --db circular-demo\_D-RAG\CircularDemo.sqlite --edges --causes --plan --format text
```

An excerpt of the real output (every quoted line is verbatim; `...` marks an
elision):

<!-- dl:excerpt-cycles --edges --causes --plan --format text -->
```
## Cycle 1: demologger <-> democonfig <-> demoaudit <-> demosession

### Why it cycles
- `demologger` interface uses `TDemoSession` (class) at `DemoLogger.pas:40`; declared in `DemoSession.pas:20`.
- `democonfig` interface uses `TDemoLogLevel` (enum) at `DemoConfig.pas:23`; declared in `DemoLogger.pas:15`.
- `demosession` interface uses `TDemoAuditKind` (enum) at `DemoSession.pas:35`; declared in `DemoAudit.pas:24`.
...
### Step 1: what moves where
1. `TDemoSession` -- **class with methods**, declared at `DemoSession.pas` lines 14-47; method bodies at `DemoSession.pas` lines 64-73, 75-80, 82-86, 88-95, 97-100.
   - Recipe: **extract a base class** and keep `TDemoSession` where it is. Why: its method bodies use `GDemoSessionCount`, `GDemoAuditCount`, `GDemoAuditTrail`, which live in units of this cycle; moving the class would mean moving those bodies (lines 64-73, 75-80, 82-86, 88-95, 97-100) AND everything they use.
...
12. [ ] Run `drag-lint cycles --db "circular-demo\_D-RAG\CircularDemo.sqlite"`. It must print exactly:
3 circular unit group(s) found:
...
  [4 units] demologger <-> democonfig <-> demoaudit <-> demosession   (implementation-only -- legal, lower impact)
```

`circular-demo/CYCLE-REPORT.md` is the full, unabridged output -- the file to
hand to a model. It, this excerpt and the wiki's are regenerated from and
checked against the current engine by `tests\autotest\run_cycle_examples_fresh.ps1`,
so none of them can silently fall behind the playbook again.

**Or let drag-lint make the edits: `cycles --fix`.** `drag-lint cycles --fix --project
circular-demo\CircularDemo.dproj --db circular-demo\_D-RAG\CircularDemo.sqlite` is a dry run
of the same plan for ONE group (the first mechanical one, or `--cycle <n>` / `--unit <stem>`):
it builds the project first (a baseline that fails refuses the run; `--no-compile` skips
the build), stages the edits in a shadow tree and prints the verdict, writing no source
file. Add `--apply` to write them: every touched file is backed up as `<file>.BCK<n>`
first, the project is built again (a compile error rolls every file back), the index
refreshed, and `cycles` re-run against the prediction -- exit 0 written and verified (or
written with `--no-reindex`, unverified); 1 refused, rolled back after a compile error or build
timeout, or written but not verified; 2 error -- a write or build failed part-way (rolled back,
project not changed, or the rollback failure is named), or bad flags (`--part all` applies
Part A then Part B in one run). A group the engine cannot cut
mechanically is refused with a named reason, never guessed at. A class the consumer constructs goes through a New<TX> pointer next to its base class (constructor inversion, since 1.44); a site outside its whitelist refuses `ctor-inversion-surface`. `--ctor-wide` (off by default) widens that whitelist for a hub-shaped group such as data modules a worker owns; it can lift sites without cutting the cycle. The IDE offers it under
*Uses & Dependencies*, on the Uses & Deps tab's *Circular uses* section, and on the
Diagnostics row of the Structure window; details on the wiki page
[Circular Uses Report (cycles + fix plan)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Circular-Uses-Report-cycles-fix-plan).

Longer walkthrough: [wiki -- Circular Dependency Report](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Circular-Dependency-Report).

### Third-party dependency report

See which external/library units the project leans on -- RTL, DevExpress,
Spring4D, and anything not in your own tree:

```
drag-lint deps-report --db myapp.sqlite                 # rollup (text)
drag-lint deps-report --db myapp.sqlite --edges --format csv
```

Per external unit it reports which project units import it, how many, the
shortest uses-path, and a library grouping; `--edges` gives the flat
project-unit -> external-unit list. A unit is "external" when it isn't indexed
or resolves to a library path (RTL / installed packages).

### Component conversion

Plan AND APPLY a component/type migration (`TDBEdit` -> `TcxDBEdit`, or any
`TPersistent`-rooted pair) from the REAL, AST-exact property trees of both types.
`proptree` enumerates a type's deep property tree; `convert-scaffold`
auto-drafts a validated reFind-superset rules file from both trees;
`convert-validate` checks a rules file's paths against those trees -- catching
typos that reFind's blind PCRE cannot -- and checks any `G[I/N]` glyph expression on a
`#link` (syntax, ranges, one alternative per N; see `docs\CONVERSION-RULES.md`); and `convert-apply` rewrites the real
`.pas` + `.dfm` files (dry-run by default, `--apply` to write for real, with
automatic `.BCK<n>` backups + a `recovery.txt` unless `--no-backup`; a value an ANSI `.pas` cannot hold refuses the unit as `encoding_refused`, and `--raise-encoding "<path>=utf8-bom"` re-stores that file as UTF-8 with BOM). The book's
unit rules act on the unit's uses clauses in the same run: `#unuse Old` removes Old,
`#use New` adds New to the implementation uses, `#useswap Old -> New1, New2` removes
Old and adds each New once into the section Old was in -- never a duplicate, a unit
both added and removed is kept, and an entry inside a `{$IF...}` region refuses the
unit rather than guess. A unit with no `.dfm` (or nothing a `#convert` block
matches) gets its unit rules alone; `info --json` advertises this as
`capabilities.apply_unit_rules: true`. **Uses reconciliation (1.27.0, default on;
`--no-reconcile-uses` restores 1.26.6):** the converted `.pas`/`.dfm` are re-indexed in
memory and `#unuse` becomes a WATCH LIST -- a unit is KEPT (a `kept` row + warning naming
the components) while a component the converted `.dfm` still streams needs it, REMOVED
when only `.pas` code needs it (the dangling references are named; the compile errors
are the intended signal), and kept when no `--db` knows it; presence is scope-alias aware
(`#unuse DBTables` matches `Bde.DBTables`, `#use DB` is satisfied by `Data.DB`); a name
the conversion introduces into the `.pas` gets its unit added (none since 1.27.0: a cast link no longer writes a `.pas` site, one `cast-not-applied` per site instead); a `#link X <- X : StripDB` value cast (shipped castlib, `value strip-db`) drops a trailing `.db` from the string in the `.dfm` and in single-literal `.pas` assignments ending the statement on their line, reporting every other site (a `with` block included) (capability `value_cast_strip_db`); an enum type `#migrate` maps members by the name after the lowercase prefix, and `--old-platform-db <file>` (1.43, capability `old_platform_enum_map`) reads the From members from the index of the platform the code was written against; inside a `#convert` block `#migrate Old -> New` renames a member (method, event, property) at every bound `.pas` access site and `#migrate Old -> DL_NONE` wraps it, `inst.Old` -> `DL_NONE(inst.Old)`, a deliberate break that does not compile until converted by hand (items[] `migrate-applied` / `deliberate-break` / `migrate-check`, capability `migrate_members`, C18 slice 1); every run lists what the `.pas` still uses that the map does not cover in `pas_uses[]` (status `mapped` / `cast-refused` / `not-rewritten` / `same-name` / `unmapped` / `global-dangling`, capability `pas_uses`; since 1.28.2 the From class is resolved through the unit's uses scope and each row carries `resolution` `resolved` / `ambiguous` (with `candidates[]`, nothing picked) / `class-not-found` / `member-not-found` / `kind-unknown`, capability `pas_uses_resolution`),
and a name two units declare is reported (`uses_unresolved`), never picked -- unless the
book's `#use` (or a uses entry of the unit) names one of them: a To type's unit is then
added to the INTERFACE uses when its retyped field is declared there, or moved there. After
`--apply` the unit's own project DB is refreshed (`index --project`, child process,
terminated as `failed` after 10 minutes; `--no-reindex` skips it). `capabilities.uses_reconcile: true`. A book can also REPORT without writing
anything (1.26.5): `#warn <FromPath> "<text>"` warns once per converted instance
whose source `.dfm` streams the property (`<value>`, `<name>`, `{Prop}`
placeholders), and `#check-ref <ToPath> <Class>.<Prop>[, ...]` warns when the
converted value looks like a file path or names nothing any `.dfm` of the
project carries (items[] kinds `book-warning`, `ref-path-like`, `ref-dangling`,
`ref-not-checked`). The usual
workflow: `convert-scaffold` -> `convert-validate` -> `convert-apply` (dry-run,
review the plan) -> `convert-apply --apply`. Before a glyph rule, `glyph-vacuum`
measures every streamed graphic in the legacy tree (class, property, strip
geometry, count property) and writes a reviewable gallery -- the input to
`docs\GLYPH-CLASSES.md` and the `G[I/N]` grammar (`--append` merges a rescan
into an existing run). Full DSL reference, the 5
conversion surfaces, and the safety scheme: **[docs/CONVERSION-RULES.md](docs/CONVERSION-RULES.md)**.

**`ConvRulesEditor.exe` -- the visual rule-book editor.** Shipped in the
**win64** archive next to `drag-lint.exe` (it is built by `dcc64` from a `.dpr`
with no Win32 configuration, so the win32 archive has the rule books and the CLI
verbs but not the GUI). It puts the source type's real property tree beside the
target type's -- both read from the index, so both are the actual deep trees
including inherited and nested members -- and lets you pair them up, author
conditional mappings, see which types on a form are already covered by a rule,
and compose the rules for one job out of several books. It authors the plan; the
CLI applies it. Starter books are in `convrules\`, and the class/enum cast
library `casts.castlib` sits beside the exe (`convert-apply --castlib` reads the
same file). Manual:
**[docs/converter/convrules-editor-manual.md](docs/converter/convrules-editor-manual.md)**;
rule language: [docs/converter/convrules-dsl.md](docs/converter/convrules-dsl.md).

### Consuming the index from another tool

Use the commands (most have `--json`) or the MCP tools; do not open the index file
yourself ([Stability](#stability)). [docs/INDEX-SCHEMA.md](docs/INDEX-SCHEMA.md)
describes every table and the project-vs-external boundary. To see the layout of one
index:

```
drag-lint schema --db myapp.sqlite --format json        # schema_version + tables + columns + row counts
```

When no verb answers the question you actually have, use the `sql` command. The query
names tables and columns of the internal format, so it may need a change after an update.
`sql` is read-only by construction -- an sqlite3 authorizer refuses ATTACH,
PRAGMA, DDL and every write, a row cap (default 200; `--limit 0` = none; `--output <file>` without `--limit` writes every row; `--json` reports `truncated`, `total_rows` and `row_limit`) and a wall-clock cap bound the answer,
and exactly one statement is allowed:

```
drag-lint sql --db myapp.sqlite --limit 5 \n  --query "SELECT kind, COUNT(*) AS n FROM refs GROUP BY kind ORDER BY n DESC"

# a lint rule of your own: one SELECT in a file, its rows are findings (docs/wiki/own-rules.md)
drag-lint rule-check own-class-member-count.dlrule.json --db myapp.sqlite
# rules that came with a project, or changed since, run on your machine only after this (--dry-run names them, --revoke takes it back)
drag-lint rule-allow --db myapp.sqlite
```

Ask `schema --format json` for the columns first: table names are
discoverable, semantics are not.

### Words the code does not spell

Every other query here assumes you already have an identifier. `wiki` starts
from a word a *person* uses. A `dl:wiki` block is written inside an ordinary
`///` comment -- on the type that owns the concept, or above `unit X;` when the
concept spans several types -- and names the aliases the team actually says:

```
/// <remarks>
/// dl:wiki Delta Streaming
/// Aliases: delta stream, cmdDelta pipeline, the streaming path
/// SeeCode: TDeltaStreamer, TDeltaSet.ApplyDelta
/// Body:
/// How row changes travel from client to server.
/// </remarks>
unit Micronite.Delta.Pipe;
```

```
drag-lint wiki --term "the streaming path"   # -> owning symbol, SeeCode targets, body
drag-lint wiki --list                        # every topic in the resolved indexes
drag-lint wiki --check                       # every SeeCode entry must resolve; exit 1 on drift
```

Nothing about this is a new index: the block lands in `symbol_docs.raw_block`
through the existing extractor, so authoring one costs no reindex beyond the
ordinary incremental walk any edited file already gets. Format:
[docs/wiki/Wiki-Blocks-Authoring.md](docs/wiki/Wiki-Blocks-Authoring.md).


### Semantic errors without a full build

`check-unit` compiles a single unit in its project's context, so you get real
compiler errors (e.g. `E2003 Undeclared identifier`) fast -- and on the
**unsaved** buffer via a shadow overlay:

```
drag-lint check-unit MyUnit.pas --project MyApp.dproj --platform win64 \
          --db myapp.sqlite --resolve-uses
```

`--resolve-uses` turns an undeclared identifier into a fix: *"add unit X to the
uses clause."*

### LSP server (Zed / VS Code)

Point your editor's LSP config at `drag-lint.exe lsp --db <path>.sqlite`.
The server speaks JSON-RPC over stdio.

Capabilities: hover, definition, references, completion, signatureHelp,
diagnostics (publishDiagnostics on didSave), workspaceSymbols, rename (prepareRename +
rename: a WorkspaceEdit the editor applies -- the server itself writes no file).

### MCP server (Claude / Cursor)

Register it with Claude Code, VS Code and Cursor in one step:

```
drag-lint mcp-config --all [--db C:\Projects\MyApp\_D-RAG\MyApp.sqlite] [--dry-run]
drag-lint mcp-config --claude-code --remove
drag-lint init --project C:\Projects\MyApp\MyApp.dproj [--dry-run]   # register + index + mcp-config --all for one project
```

`--claude-code` edits the top-level `"mcpServers"` object of `~\.claude.json`
(`%CLAUDE_CONFIG_DIR%\.claude.json` when that is set and no `--home-dir` is given); `--vscode` edits `"servers"` in
`%APPDATA%\Code\User\mcp.json`; `--cursor` edits `"mcpServers"` in `~\.cursor\mcp.json`; `--all` does all three and skips a client that is not installed.
The entry is `{"type":"stdio","command":"<engine>","args":["serve"(,"--db","<index>")]}`
(plus `"env":{}` for Claude Code); `--engine <exe>` overrides the default (this exe), `--name <n>`
the entry name (default `drag-lint`). The edit is **merged** (only that one entry changes; every
other key and server is kept, numbers keep their text), **backed up** (`<file>.bak-<stamp>`) and
**idempotent** (a matching entry is `unchanged` and nothing is written); keys you added to the entry,
such as `env`, survive an update, and `env` / `headers` values print as `***` (an entry refused as not ours is never printed). An entry by that name that runs
something other than `drag-lint.exe` is refused, as is a file holding comments or trailing commas
(the entry to paste by hand is printed instead) or one that is not valid JSON. `--remove` takes only
our entry out; `--dry-run` writes nothing; `--json` prints one object per target;
`--config-path <file>` edits another file (with exactly one target), and `--home-dir` /
`--appdata-dir` move where the default files are looked for (tests). Exit 0 done or unchanged,
1 refused, 2 usage/setup. This verb replaces `charts\src\Set-DragLintMcpConfig.ps1`.

Or add it to your MCP config by hand (e.g. `~/.claude/claude_desktop_config.json`):

```json
{
  "drag-lint": {
    "command": "drag-lint.exe",
    "args": ["serve", "--db", "C:\\Projects\\MyApp\\_D-RAG\\MyApp.sqlite"]
  }
}
```

58 tools are then available to Claude: `find_symbol`, `find_callers`,
`get_symbol_doc`, `get_context_bundle`, `rename_symbol`, `run_compile_check`,
and more (see [MCP tools](#mcp-tools-58) below).

### Click-to-source links (draglint://)

Chart rows link to `draglint://open?file=...&line=...`. One per-user registry key
(`HKCU\Software\Classes\draglint`, never HKLM, no elevation) hands such a click to
`drag-lint-open.exe`, which validates the link and hands it to the IDE plugin, which opens the line in the running IDE:

```
drag-lint protocol register [--handler <drag-lint-open.exe>] [--dry-run] [--force]
drag-lint protocol status [--json]          # ours | legacy-powershell | foreign | none; exit 0 only when ours
drag-lint protocol unregister [--dry-run] [--force]
```

`register` defaults to the `drag-lint-open.exe` beside `drag-lint.exe` and registers it in
place. It refuses a handler inside a `*-wt\` worktree and a registration that belongs to
another program unless `--force` is given; the older PowerShell registration made by
`charts\src\Register-DragLintProtocol.ps1` is replaced silently, and its copy
`%LOCALAPPDATA%\drag-lint\Open-DragLintUri.ps1` is deleted. `--dry-run` prints what would
be written and writes nothing. This verb replaces `Register-DragLintProtocol.ps1`.

### RAD Studio 13 plugin

The release zips do not hold the plugin. Either run the setup installer
`drag-lint-setup-<version>.exe`, which installs and registers it (then skip to
step 3), or build it from source:

1. Build the BPL:
   ```
   msbuild src/delphi-plugin/dclDragLintWizard.dproj /p:Platform=Win64 /p:Config=Debug
   ```
2. In RAD Studio: **Component > Install Packages > Add** -- browse to the BPL.
3. Restart RAD Studio.
4. The **Tools > drag-lint** menu now has 12+ entries. Settings live under
   **Tools > Options > Third Party > drag-lint** as four pages (General /
   Indexer / Linter / Editor); per-project lint rules are reachable via a
   **"drag-lint: Project Rules..."** right-click on the project node in the
   Project Manager.
5. On IDE startup, the drag-lint logo + version appear on the RAD Studio
   splash screen. **Help > About > drag-lint** shows an entry with live
   engine self-info (version, build date, tree-sitter versions,
   capabilities, exe path, plugin log location; `drag-lint info --db` also
   reports `grammar_dlls_differ` when an index was parsed with other
   tree-sitter DLLs), fetched from `drag-lint.exe`
   on a background thread so it never blocks IDE startup; if the exe call
   fails, the entry shows a structured diagnostic error block instead.

---

## Features
<!-- dl:registry:begin feature-summary -->
| Group | Features | Wiki |
|---|---:|---|
| [Indexing](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Features#indexing) | 28 | [Quick Help](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Quick-Help#indexing) |
| [Search and navigation](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Features#search-and-navigation) | 46 | [Quick Help](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Quick-Help#search-and-navigation) |
| [Linting](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Features#linting) | 200 (+ 901 rules, 168 fixable) | [Quick Help](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Quick-Help#linting) |
| [Documentation](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Features#documentation) | 18 | [Quick Help](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Quick-Help#documentation) |
| [Refactoring and code generation](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Features#refactoring-and-code-generation) | 38 | [Quick Help](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Quick-Help#refactoring-and-code-generation) |
| [Component conversion](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Features#component-conversion) | 26 | [Quick Help](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Quick-Help#component-conversion) |
| [Graphs and reports](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Features#graphs-and-reports) | 56 | [Quick Help](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Quick-Help#graphs-and-reports) |
| [Diagrams and charts](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Features#diagrams-and-charts) | 9 (+ 47 questions) | [Quick Help](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Quick-Help#diagrams-and-charts) |
| [Compiler integration](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Features#compiler-integration) | 17 | [Quick Help](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Quick-Help#compiler-integration) |
| [Database and Firebird](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Features#database-and-firebird) | 2 | [Quick Help](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Quick-Help#database-and-firebird) |
| [Editor integration](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Features#editor-integration) | 40 | [Quick Help](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Quick-Help#editor-integration) |
| [Maintenance and diagnostics](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Features#maintenance-and-diagnostics) | 70 | [Quick Help](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Quick-Help#maintenance-and-diagnostics) |
| [Uses and Dependencies](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Features#uses-and-dependencies) | 3 | [Quick Help](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Quick-Help#uses-and-dependencies) |
| [Documentation and guides](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Features#documentation-and-guides) | 3 | [Quick Help](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Quick-Help#documentation-and-guides) |
<!-- dl:registry:end feature-summary -->

The table is generated from the feature registry (`features\`); the one-line-per-feature
page is [Quick Help](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Quick-Help) and the
registry itself is described on [Feature Registry](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Feature-Registry).


### Editors

`drag-lint lsp` is a stdio language server: hover, go-to-definition,
**find-references**, **workspace symbols**, completion and signature help,
answered from the index across every project in your manifest at once -- no
compiler and no project open. DelphiLSP implements neither find-references nor
workspace symbols, so those two are drag-lint only.

It also answers one vendor-prefixed extension, `draglint/hoverBundle`: given a
document position it returns the hover markdown, the structured hover model
(the shape `hover --format json` emits) and the caller rows, in a single reply.
More than 200 rows are cut to those a card can show (`callersCut`: true).
The RAD Studio plugin uses it so a tooltip costs one warm request instead of a
hover round trip plus three `drag-lint.exe` spawns that each re-opened indexes
the server already had open. Any other client can ignore it; a server that
predates it answers the standard `-32601`.

* **VS Code** -- extension included (`editors/vscode/drag-lint/`); package it with
  `npm run package` and install the `.vsix`. Findings land in the **Problems**
  panel tagged `drag-lint`, on save. It runs a *private copy* of the engine from
  its own `globalStorage`, so an open VS Code window never blocks an engine
  rebuild -- which makes it usable as a read-only window onto units something
  else is editing. Compiler diagnostics from `DelphiLSP` merge there for free if
  you install an extension that runs it: VS Code gives every extension its own
  diagnostic collection, so unlike the RAD Studio plugin the two cannot clobber
  each other. Since **v1.5** it also ships a **Pascal TextMate grammar** and a
  colour theme **generated from your own RAD Studio scheme** (read out of
  `HKCU\Software\Embarcadero\BDS\<ver>\Editor\Highlight`), so the colours match
  the IDE literally rather than approximately -- before v1.5 nothing coloured
  Pascal in VS Code at all, since it has no built-in Pascal grammar.
* **Zed** -- tree-sitter highlighting and the language-server registration both live in the
  Rust extension at `tree-sitter-delphi13/editors/zed/`; see `docs/EDITORS.md`.
* **Neovim / Helix / any LSP editor** -- point it at `drag-lint lsp`. Add `--full-rules` (OFF by default for the
  bare server; the VS Code extension turns it ON through `dragLint.fullRules`, set it to `false` to switch it off) to
  publish the complete built-in rule set on every save instead of the subset; it runs `lint` out-of-process
  and reports its cost in ms on stderr. A platform-library unit (an RTL/VCL file covered by a `library-*.sqlite`)
  skips the project, flow and type-aware rules, in `lint` too: findings you cannot act on, and they blew the 8 s budget;
  the LSP and the IDE plugin's live lint also give such a file a 16 s budget instead of 8 s.
  Hovering a routine shows its `Raises:` line and the code lens says `raises N types, handles M types`
  (ON by default since 1.47; `--no-exception-facts` switches both off; MCP clients get the same rows from
  `get_exception_facts`).

`drag-lint lsp --proxy` is a different shape of the same server: instead of
answering alone, it spawns RAD Studio's own `bin64\DelphiLSP.exe` and relays
the protocol between the IDE and it. The IDE's Code Insight manager is
exclusive -- one server per language -- so registering drag-lint the plain way
would trade the compiler front end (generics, `with`, inline vars, the unsaved
buffer) for a symbol index. Proxying removes the either/or. Add
`--delphi-lsp <path>` to override which server is spawned, or
`--delphi-lsp-bits 32` to forward to the 32-bit `bin\DelphiLSP.exe` instead of
the default 64-bit `bin64` one (any value but 32/64 exits 3). By default the relay
is transparent: byte-for-byte identical to talking to DelphiLSP directly. Add
`--merge-diagnostics` and drag-lint's lint findings (source `drag-lint`) are
appended to DelphiLSP's own `textDocument/publishDiagnostics` notification, so
compiler errors and lint findings arrive in ONE notification per file. It fails
open: a file with unsaved edits, a clean file, a frame it cannot parse or a lint
that overruns `--merge-budget-ms <n>` (default 300) forwards DelphiLSP's
original bytes untouched. Add `--merge-completion` and drag-lint's completion
items (from the `--db` index, or the indexes plain `lsp` would resolve) are
appended to DelphiLSP's reply when their (label, kind) is not already there;
DelphiLSP's items stay first. No drag-lint items, no index, or drag-lint over
the budget forwards DelphiLSP's reply byte-identical. Add --merge-hover and
drag-lint's hover facts of the symbol that DelphiLSP's declaration link names
follow DelphiLSP's hover after a `---` rule, without the lines it already shows,
or stand alone when DelphiLSP has none; no single indexed symbol there
forwards DelphiLSP's reply (or its `null`) byte-identical. Add
`--merge-definition` and a `textDocument/definition` that DelphiLSP answers
with `null` or `[]` gets drag-lint's locations instead (a non-empty answer is
forwarded untouched); DelphiLSP's `initialize` reply gains `referencesProvider`
and `workspaceSymbolProvider` when it lacks them (or sets them `false`), and the proxy then answers
`textDocument/references` and `workspace/symbol` itself from the index --
those requests never reach DelphiLSP. Add `--merge-navigation` and the type and
call hierarchy, `textDocument/typeDefinition`, `documentHighlight` and
`foldingRange` are answered the same way, one provider at a time: a provider
DelphiLSP advertises stays DelphiLSP's.

`drag-lint-switch --vscode --status|--on|--off` toggles the `delphi-lsp` entry in a workspace's `.vscode\mcp.json` (backup on `--off`, restore on `--on`; refuses while VS Code runs).

`drag-lint-switch --delphi --status|--on|--off` selects drag-lint as RAD Studio's language server for Pascal and restores the previous one (off by default; refuses while RAD Studio runs). RAD Studio gives such a server no project settings, so `lsp --proxy` sends DelphiLSP the project's `.delphilsp.json` itself, or settings made from the `.dproj` when that file is missing or old (2.16; no file is written; `--no-project-settings` switches that off; see the wiki page lsp-proxy-merge). `lsp --proxy --typefacts-on-save` (2.2) refreshes the typefacts sidecar for a saved project unit from DelphiLSP, within `--typefacts-budget-ms` per save.

See **[docs/EDITORS.md](docs/EDITORS.md)**.

### CLI

`drag-lint <verb> [flags]`. The complete, authoritative flag list for every
verb is `drag-lint --help`; linked verbs below go to the matching wiki page
for more detail and IDE-menu context. (Wiki links point at
https://github.com/Alexl-git/Delphi-RAG-Lint/wiki and carry no `.md` suffix.)

> **Offline manual.** The whole wiki is also published as a single ordered
> document -- **[docs/drag-lint-manual.pdf](docs/drag-lint-manual.pdf)** (~250
> pages, bookmarked; a chapter per part, including Diagrams and charts) and **[docs/drag-lint-manual.docx](docs/drag-lint-manual.docx)**.
> Regenerate with `pwsh -File tools\build-manual.ps1`;
> `DLT.T4ds4.ManualFreshnessGuard` (DLTester) fails the battery if it falls
> behind the wiki.

#### Indexing

| Command | What it does | Notable flags |
|---|---|---|
| `index <path>` | Index a folder tree (a Library-type scan); every index run ends with the `prop-types` stage, which stores the declared type of each bare re-published property (`published property Text;`) from its declaring ancestor; `--target-compiler <ver|auto>` names the Delphi the preprocessor describes (VER<N>0 / CompilerVersion / RTLVersion; default: the `--project` .dproj's ProjectVersion -- for `index --all` each section's own .dproj, also in `--jobs` children -- then the installed RAD Studio, then 37), and the library path, platform list, IDE Environment Variables and `$(BDS)` come from that Delphi's BDS key, so units only its Search Path names join the closure (key not installed: 37.0 and a one-line note; `--json` on `index --project` ends with `library_path`, see [the wiki page](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/target-bds-library-path)) | `--db`, `--watch [--interval N]`, `--library-db <lib.sqlite>` (cross-DB resolution; also binds a value receiver typed by name, e.g. `S.Read` with `S: TStream`; a manifest section may opt in with `"libraryResolve": true`, default false), `--wait-library <min>` / `--require-library` (a manifest section that opts in with `libraryResolve` probes its platform library BEFORE the walk and prints `library: <path> (<platform>) READY|NOT READY -- <why>`; not ready = continue and say the run is pending, wait up to <min> minutes, or exit 2), `index --project` refuses (exit 2) a .dproj that lies under a library-section root and a library database (`library-*.sqlite`, or one a library section names) as its `--db`, naming the path and the fix, `--resolve-only`, `--codepage <number|system>` (the code page of old source files, `1251` for example; the project can declare it once, see [the wiki page](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/source-code-page); `info --code-pages` lists such files), `--dir <path>` (same as the positional path), `--use-ignore` (the default; kept so old scripts parse). **Exit 1 when any file failed to store** (an `ERROR` line on stderr names it; the file keeps its old rows) and, for `index --all`, when any section failed `--library-db` with a path that is no file (a folder, a missing file) is refused, exit 2, nothing written (1.69.1); `none` = no library; every other verb refuses a folder there too. |
| `index <path> --resolve-only` | Re-derive call edges, ancestry, helper targets and purity verdicts from the parses the index ALREADY holds, skipping the walk entirely. The cheap remedy when `resolver_fingerprint` reports stale edges: no stored parse became wrong, so re-parsing buys nothing. It writes edges INSIDE that one index only -- no cross-store edge is ever a `call_edges` row; a library-bound call is recorded by qualified NAME on `refs.external_target`, and only when a library store is open for the run (`--library-db`, or the section's manifest key `libraryResolve`, default off). `refs.receiver_type_text` records the receiver's declared type either way. **The walk is skipped, so nothing checks that the sources still match:** a file edited since its parse is withheld, and with the whole-DB clear it ends with NO call edges or member accesses until a plain `index` re-parses it (YADF, 3 edited files: 1810 -> 760 edges; the plain run restores them). A plain `index` after a resolver change re-derives every edge too and has no such gap; prefer it unless the walk itself is the cost. **It walks nothing, so it never marks a re-parse finished:** after a fingerprint change or a killed `--rebuild`, `indexer_fingerprint` and `rebuild_in_progress` stay as they are, and the run names the file count a plain `index` still owes (it re-parses those, good parses kept). A run killed in its calls pass, every file already current, IS promoted | `--db` |
| `index ... --stall-exit-min <min>` | A long stage prints `NO PROGRESS` after 15 minutes with a standing counter and `LOW MEMORY` under 512 MB free; both only print. With this flag, a counter that stands still for `<min>` minutes (a quarter of that when RAM is critical) ends the run with exit 8 (exit 9 when RAM is critical) and a `STALLED` line; a moving counter is never stopped, however slow. The open transaction rolls back. Set it above the longest counter-less step (use 60 on a library index). 0 = no exit; anything but a whole number is refused, exit 3. |
| `index --project <file.dproj>` | Index one project's **compile closure** -- members, transitively used project-local units, sibling `.dfm`, `{$I}` includes. A second `index` on a database another run is writing exits 2 at once (`<db>.indexing.lock`; `--dry-run` writes nothing and takes no lock). The scope is printed capped at 20 paths plus the count; `--dry-run` lists every one and indexes nothing | `--dry-run`, `--watch`, `--build-config <name>` (parse the project against this build config instead of its ACTIVE one: the `.dproj` `Config` marker, else the `delphilsp.json` defines); accepts a `.dproj`, `.dpr` or `.dpk` (without a `.dproj` the search path, defines and aliases come from its `.cfg` / `.dof`); a positional project file beats the `project` key of `.drag-lint.json`, an explicit `--project` beats both |
| `index --scan-libraries-win` / `--scan-libraries-all` | Index the IDE's registered Library + Browsing paths (Win32+Win64, or every platform incl. Posix/iOS/Android/OSX) | `--dry-run` |
| `index --all` | Index every section of the named-DB manifest (`drag-lint.json`) | `--only <Sec1,Sec2>`, `--platform win32\|win64`, `--jobs <n>`, `--dry-run [--json]`, `--build-config <name>` (project sections only) |
| `index --all --fresh` | Rebuild every platform library from scratch: one child engine per platform, in parallel, each building `<db>.fresh` beside the live DB, swapped in only on success (old kept as `<db>.before-fresh`); preflight refuses a held DB, checks disk and RAM | `--platform <p>`, `--sequential`, `--no-keep`, `--progress-sec <n>`, `--rebuild`, `--config <path>`, `--dry-run`; `--fresh-into <file>` is the child's own flag |
| any `index` run | Mode is chosen per run, independent of scan type | `--recompile` (default, incremental) / `--rebuild` (from scratch), `--force-reparse` (re-parse every walked file even when path+mtime+sha are unchanged -- needed once per DB after an engine upgrade that extracts something new), `--no-prune` (dry look), `--prune` |
| any `index` run (walk scoping) | Decide which files the walk admits before anything is parsed | `--exclude <glob>` / `--exclude-under <dir>` / `--include-only <glob>` (all repeatable), `--max-file-kb N` (skip any file larger than N KB, default 2048; 1.66: each skip is a stderr warning and is counted on the `Done.` line; 2.7: a form file counts without its picture data), a form saved in binary form is read like its text form (2.7; the places are the lines the IDE shows after View as Text; a damaged one is named and the run goes on), `--no-use-ignore` (opt out of the `.gitignore` / `.hgignore` pattern files, honoured by default; a folder holding a `.scanignore` marker file is always pruned), `--deep` / `--shallow` (usage refs on / off; a folder or project walk is deep by default, `--scan-libraries` and library sections shallow). Under `--project`, `--exclude-under` never drops a compile-closure unit: a project's members are its listed units plus every non-library unit reached through `uses`, so a closure unit under the root is kept and named in a NOTE. Since 2.4 a folder walk with `--exclude-under` keeps the rows already indexed under that root (it prunes the walk, it does not evict the tree; an `--exclude` glob still evicts what it now matches), and the root matches in `/` and relative form; an explicit `--deep` / `--shallow` re-parses a unit whose stored parse has the other depth (`Depth: re-parsed N file(s)`), while a run that names no depth, or the same one, keeps the up-to-date skip. |
| any `index` run (extraction workers, 2.1) | Parse and extract files on N threads; one writer stores them in walk order, so the rows are byte-for-byte those of a one-thread run | `--workers N` (or `DRAGLINT_INDEX_WORKERS`; default 1; capped to the logical processors - 2, in the 32-bit engine to 8, and to what the free memory carries; a value that is no number from 1 is refused, 2.20). More than one worker shortens reading the files; the resolve pass that follows runs on one thread and takes about as long as with one worker (before 2.11 it took longer). Above 1 the process switches to the Windows process heap as its memory manager before the first allocation (the RTL manager stalls the threads), with a stock of small blocks per thread; with 1 nothing changes. A file whose extraction fails on a worker is skipped with the same `SKIP` line as on one thread. `DRAGLINT_PROFILE=1` prints `INDEX WORKERS: N, memory manager: rtl\|process heap\|replaced`. |
| any project `index` run (rule cache) | Warm the `lint <file>` rule cache after a project index | `--rule-cache-warm wait` (default: warmed in the run -- it recomputes the whole-project rules, minutes on a large project) / `background` (a DETACHED process warms it and the run returns at once; it keeps the index open until it ends, so not for a script that deletes the index right after) / `off`; also each section of `index --all` (`--jobs N` children included); `DRAGLINT_RULE_CACHE_WARM=<mode>` sets the default; `warm-rule-cache --db <project.sqlite> [--library-db <lib.sqlite>]` warms it by hand (`--detached` is the form an index run starts, output to NUL). Until a warm finishes, the next `lint <file>` fills the cache itself |
| [`migrate-dbs`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/migrate-dbs) | Move project indexes into each project's `_D-RAG` folder | `--apply` |
| `register-project` | Add a NEW project to the manifest so `index --all` and the IDE can index it | `<file.dproj>`, `--name <Section>`, `--apply`, `--json` |
| [`resolve-dbs`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Show-Resolved-DBs-debug) | Show which DB(s) a project/file/platform resolves to | `--project <dproj>`, `--in <file>`, `--platform` |
| [`library-drift`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Library-Drift-Check) | Registry library roots with source on disk but not yet in the index | `--platform` |
| [`reconcile-project`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Reconcile-Project-Members-dpr-dproj) `<App.dpr\|.dproj>` | `<folder> --unused-files` (2.13) lists the .pas files that no project of the folder compiles, with the reason; it never deletes. Sync a project's member list against disk; flag stale used units. A STALE unit names its cause (built-in pattern, date stamp or indexes.exclude glob; `reason` per stale item in --json) and a package .dproj (MainSource .dpk) reconciles (1.66). Each MISSING unit is judged: under the project's own roots = a missed project unit (fix: `--apply`), outside = third-party (fix: `--apply --to library` adds its folder to the manifest library section's `include`); units already in the library (registry library path or that `include`) are not reported | `--apply`, `--to project\|library`, `--only <unit,...>` (restrict MISSING, and therefore `--apply`, to a reviewed selection -- a dry run with `--only` previews exactly what `--apply` would write), `--db`, `--full`, `--json` (carries `applied` -- the outcome, not the flag -- plus `backups` and `edited` when applying, and `refused` naming closure entries kept in the report but never written, today the `{$I}` includes) |

Wherever a database is *opened* (`index`, `query`, `lsp`, `serve`) the 32-bit
engine warns on stderr when it is larger than the size guard (1500 MB), because it can
run out of memory: `--size-guard-mb N` moves the threshold, `--force32` makes the
64-bit engine warn too. A process of the 32-bit engine can have 4 GB of addresses
(2.16; 2 GB before). A command of either engine that runs out of memory says so
and ends with exit code 3, never with 0 or 1 (2.16).

#### Search and navigation

| Command | What it does | Notable flags |
|---|---|---|
| `query --name <n>` / `--qname <q>` | Find symbols by name (fuzzy) or exact qualified name. place=<library|project|repository> on every row; repository rows (repo-field / repo-table, --text source repo) come from the field-repository copy in the project index; --place narrows; notes on stderr (`--quiet` drops them). | `--json`, `--case-sensitive`, `--exact`, `--place library,project,repository` |
| `query regions` | Indexed symbols per `{$REGION}` id (DB-RAD regions of generated code): `--in <unit mask> --region <id> [--list]`; a body-fragment region names its enclosing routine (1.65); with no `--db`, `--file` or `--project` only the index(es) holding a file under the current folder are read (2.4) |
| `query find-callers --name X --receiver-type <mask>` | Only the call sites whose receiver's static type matches; library-bound sites included (1.65) |
| `repo adopt-regions` | Wraps generator-identical members of existing ORM units in hashed DB-RAD A- regions; `--include-edited`, `--json`, dry run unless `--apply` (1.65) |
| `repo verify-preserve` | ORM redo T8: proof that a generator run changed nothing outside the generator's regions -- `outside_changed=<n>` per unit; `--before <folder|file> --after <folder|file>` or `--run <id>` (a recorded run), `--run-dir`, `--json`; exit 1 on a change (1.66) |
| `repo restore --run` | ORM redo T10: undoes one `--apply` run of the ORM generator verbs from its run manifest (`<repo folder>\dl-orm-runs\<id>\manifest.json`, moved by `--run-dir`, skipped by `--no-manifest`); a file changed since the run is REFUSED; dry run unless `--apply` (1.66) |
| `repo alter-table --to-bytetag` | Plans CHAR(1)/SMALLINT enum columns -> D_BYTETAG as alter.sql / rollback.sql / report.txt; never runs DDL (1.65) |
| `repo regen-plan` / `regen-build` / `regen-verify` | Database regeneration (public since 1.67): plan a NEW Firebird database from the field repository and a source database (data-losing changes BLOCKED until selected by id), build it into a NEW local file (dry run unless `--apply`; `--discard` removes a failed build) and verify it row by row; `--for-swap` prints the swap card. drag-lint never replaces a live database: the swap is an owner step. SQL dialect 1 databases refused, legacy UDFs declared again (1.66); `--via-modules` moves the rows through `modules\dl-data-firebird.exe` -- one commit and one BATCH journal line per 1000 rows (1.67, experimental, opt-in) `repo ddl` (2.5) writes the DDL of a NEW empty database from the repository as three phase files a loader runs around its own load: tables and primary keys, sequences, then unique keys / checks / foreign keys / indices (`--phase`, `--constraints-late`); `--none-record "<TABLE>:<COLUMN>=<value>;..."` (2.6, kept with `--save`) adds the row with key 0 or 'N/A' of a parent table before the foreign keys. |
| `repo gen-orm-tests --tests-dir <folder> [--table A,B] [--apply]` | Per-table DUnitX tests of the generated ORM units: Binary / MStreams / Component round trips, Assign + interface Assign deep copy, Initialize (Test.BinRoundTrip.<T>.pas), and SERVER Load miss / NULL (Test.ServerLoad.<T>.pas) (1.66, 1.67) |
| `query --name-like <substr>` | **Substring search over symbol NAMES** -- the discovery query, for when you do not know the identifier yet. Shortest-name-first; trigram-driven (12 ms vs 18.9 s for a bare scan on a 3.3 GB index) | `--kind class,interface,...`, `--limit N` (default 50), `--json` |
| [`wiki --term "<phrase>"`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/wiki) | **Route a human word to the code.** Looks a phrase or alias up against the `dl:wiki` concept topics authors write inside ordinary `///` comments -- "the scheduler", "delta streaming" -- and prints the owning symbol, its `SeeCode` participants (each resolved to `file:line`) and the body. Exits 1 when nothing matches, so a script can branch on it | `--list` (every topic), `--check` (SeeCode drift gate, exits 1 on drift), `--json` |
| `query --pattern <p> --name <n>` / `query --scm "<query>"` | Search **by syntax**: calls of a routine inside `except`, `finally`, a loop or a `with`, assignments to a name, or any tree-sitter query of your own; one unit (`--in`) or a whole index (`--db`), as `path:line:col` or `--json` (2.9, [query-scm](docs/wiki/query-scm.md)) |
| `query --text "<phrase>"` | Search **string literals AND comment prose** -- constants, resourcestrings, DFM captions, SQL exception text, and `//` / `{ }` / `(* *)` / `///` comments; each row carries `place=<library|project|repository>`, repository rows (`--source repo`) come from the field-repository copy in the project index | `--place library,project,repository`, `--any-order`, `--substring`, `--source pas\|dfm\|sql\|md\|number` (md: Markdown text nodes -- headings, paragraphs and list items of the `.md` files beside a project file; number (2.13): numbers written as a call argument, found by a phrase that is a number, `8080`), `--kind <k>`, `--near <QName>` (keep only hits in routines within `--hops` 1-3, default 2, of that symbol on the call graph; `--hops-uses` adds unit-uses edges, `--near-boost` ranks instead of filtering), `--limit N` |
| `query --concept "<words>"` | **Concept search** -- ranked BM25 search over identifier words (camelCase split) and doc-comment prose (summary / remarks), porter-stemmed; finds code by meaning when the name is unknown. Also finds fields by their screen caption (repository copy made by `index --project`) and lists where each field is shown, edited and used; each hit carries its place (`place=<p>`; JSON `place`, `tier`). Searches three places: the project index, the field-repository copy inside it, the library index. Notes (`repository: ...`, `library: ...`) go to stderr and to `places[]` in `--json`. Backfills on the next `index` run, no re-parse. Exit 0 hits / 1 none / 3 index has no concept table yet | `--place library,project,repository` (unknown value = exit 2), `--links N` (rows per link group of a field hit, default 5, 0 = counts only), `--limit N`, `--kind k,...` (also `repo-field`, `repo-table`, `dfm-caption`), `--json` |
| [`query find-callers`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/query-find-callers) `--name <n>` | Every call-site for a symbol, with source context; field write sites are listed too, tagged `[read]` / `[write]`; a site that takes the routine's address (`P := Handler`, `@Handler`) is marked `[address]` (JSON `"edge": "address"`, 2.6); `--calls-only` lists calls only (no address site, `.dfm` binding or `[callback]` row). A `.dfm` event binding is marked `[event-binding]` and counted apart; with `--resolved` it is listed under `dfm bindings:` (2.7) | `--context N`, `--dl-only` (2.2, experimental: leave out the call edges bound from DelphiLSP type facts -- [lsp edges](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lsp-edges), tagged `[lsp]` / JSON `resolved_by` -- for the answer that is identical on every machine; also on `usages`, `impact`, `context`), `--resolved` (precise call-edges; every row names the CALL SITE -- text `(<file>:<line>)`, JSON `line` -- with the caller's declaration line under JSON `caller_line`; every JSON row ends with a derived `resolution` key -- `exact` / `ambiguous` / `external` / `name-only` (the name-only rows matched by name alone); since 2026-09-16 a PROPERTY or FIELD name lists its bound reads/writes too, tagged `[certain, read]` / `[certain, write]` -- since resolver 1.8.0-alpha that includes BARE reads: a member of a `with` target, a property of the enclosing class, and `Self.X`; since 2026-09-23 an ENUM VALUE name lists every bound read the same way, tagged `[certain, read]`. **Two known wrong-bind risks, both on BARE enum reads only:** a `with` whose target the index cannot type -- since resolver 1.8.0-alpha the `with` scope IS modelled and a with member wins wherever the target types (and a bare CALL under an untypable target binds nothing), but an enum read there keeps its binding and `enum-read-inside-with` reports the collisions it can prove; 0 such bindings on a large client application -- and a `{$SCOPEDENUMS ON}` unit, which measured 0 across the whole project corpus but was NOT measured on the platform LIBRARY indexes, where RTL/VCL scoped enums live. In either place, verify a bare-name binding against the declaration before trusting it; qualified reads (`TEnum.Value`) are unaffected. Numbers and method: the enum-value bullet in `CHANGELOG.md`. Since 1.18.0-alpha (D31) a bound BARE write (`FFlag := True`) is listed too, tagged `[certain, write]`; since resolver 1.9.0-alpha (D22) a UNIT-QUALIFIED var or const (`uStyles.SkipRefresh`) lists its bound reads and writes, tagged by mode (a const is always `read`; an index resolved before 1.9.0-alpha answers 0 for them until `index --all --resolve-only`). Known gap: `Self.FField := X` is still reported as a `read` (`docs/INBOX-self-qualified-field-write-indexed-as-read.md`)) |
| `query --kind <k> --all` | **List every symbol of one kind** -- e.g. every unit in a DB. No name, no doc clause, no row cap | `--public`, `--json` |
| `query find` | Find symbols by documentation state, or by declaration text (`--kind` / `--name` narrow `--doc-tag` / `--doc-contains` too, 2.4). `--no-docs` is a FILTER (undocumented symbols only; `--unit U` keeps only unit U, 2.4) -- to list them all use `query --kind <k> --all` | `--doc-tag`, `--doc-contains`, `--decl-contains`, `--no-docs`, `--kind`, `--name`, `--unit`, `--public` |
| [`query type-usage`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/query-type-usage) `--in <f.pas>` | Of a LIST of type names, which does this file actually **reference**? Counts declarations, `X.Create` sites and inheritance; a name only in a comment or string literal is not a reference -- the difference from grep. Name-keyed | `--names A,B,C`, `--names-file <f>`, `--json` |
| `query unit-usage` `--in <f.pas> --unit <U>` | Of unit **U's exported surface**, which symbols does this file reference? `0 of N` means the `uses` entry is a dead import. The unit is resolved in whichever index HAS it, so a project file can be asked about an RTL/VCL unit (pass both `--db`s). Comments and string literals are excluded structurally | `--json` |
| [`query ancestors`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/query-ancestors) `--name <t>` | Transitive class/interface ancestry | `--of <ancestor>` |
| `query descendants` `--of <a>` | The reverse of `ancestors`: every **class** descending from `<a>`, across all scanned DBs. Derived interfaces are excluded by design (this backs the conversion editor's class pickers) | `--json` (exit 1 = no such ancestor) |
| [`query typecat`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/query-typecat) `--name <t>` | Resolve a type's category (class/interface/float/string/...) | |
| `query hints` | List stored compiler hints/warnings | `--name <code>`, `--rule <severity>` |
| [`usages`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/usages) `--name <n>` | Grouped usage report (backs the IDE Symbol Search dialog); `--width wide\|very-wide` prints `<group> file:line:col` site rows | `--width`, `--rw` (readers and writers of a member, Inc/Dec and var/out arguments of resolved calls included; 1.64: a site that reads and writes is tagged `[readwrite]`, a var / out argument `[var]`, JSON field `access`; 2.0: `--rw` lists a write through a member chain, `Edit1.Font.Size := 9` for Edit1, as a writer tagged `[write-through]`), `--in <file>` (no `--db`: finds its project and DB), `--width narrow\|wide\|very-wide`, `--depth N`, `--limit N` (JSON: first N rows per group, declarations included, plus `limit` and `totals`); 2.13: strings that name a form component (`FindComponent('Page1')`) are listed as `named in a string: N` |
| [`exception-facts`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/exception-facts) `(--target <routine> | --name <Type>)` | Which routine raises and handles which exception type, one row per site; no ancestry, no callers | `--db`, `--json` |
| [`bookmarks`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/bookmarks) `--in <file.pas|dir> [--name <code>] [--json]` | Lists or finds the `dl:bk` comment-anchor bookmarks in a unit or a folder; read-only |
| [`arch-diagram`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/arch-diagram) `--db <db>` | One self-contained HTML layer diagram of the units by folder; layers measured from `uses`, no Graphviz | `--output <f.html>`, `--json` (the model) |
| [`explorer`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/explorer) `(--db <db> \| --project <dproj>)` | One offline HTML page with the units, classes and routines of the project by area, who calls what, and links to the source; its map can be coloured by size, complexity, test coverage, lint findings (`--findings`) commits (`--changes-since`) and number of authors (`--owners`); `--no-source-links` writes a copy without full paths, `--json` the data, `--wiki <dir>` a folder of linked pages from an overview down to each class |
| [`bookmarks-strip`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/bookmarks) `--in <file.pas|dir> --output <sidecar.json> [--name <code>] [--apply] [--json|--format json]` | Takes the `dl:bk` anchors out of a unit or a folder, on request, recording them in a sidecar; dry run without `--apply` |
| [`bookmarks-restore`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/bookmarks) `--from <sidecar.json> [--apply] [--json|--format json]` | Puts the anchors a `bookmarks-strip` removed back, byte-identical on an unchanged file; dry run without `--apply` |
| [`outline`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/outline) `--in <f.pas>` | Unit outline (backs the IDE Structure form); REGION pairs are listed as kind `region` rows (line, end_line, depth) | `--format text\|json`, `--kind <k[,k...]>` (only those kinds), `--no-locals` (drop `local_var` / `param`), `--limit N` (first N rows, and how many matched); a routine row carries its body span `[impl A-B]` and a `class` routine `[class]` (JSON `impl_start_line` / `impl_end_line` / `end_line` / `is_class_method`, 1.40) |
| [`syntax-count`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/syntax-count) `--db <f> \| --in <p>` | Count modern syntax features in the parse of every unit, uncapped: `if-expr`, `is-not`, `not-in` (Delphi 13), `inline-var`, `inline-const`, `anon-method`, `multiline-string`; shapes, not text, so strings and comments never count (1.42) | `--feature <a,b>\|all`, `--per-file`, `--hits` (path:line:col), `--json` (exit 2 = no source / unknown feature, 3 = unknown flag) |
| [`uses-recover`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/uses-recover) `--db <db> --hpp-dir <dir>` | Units the project uses that have **no source** in any index (compiled-only vendor libraries): their interface `uses`, recovered from the vendor's C++Builder `.hpp` headers, followed through sourceless targets; never reads a `.dcu`; read-only unless `--apply`, which stores the recovered headers in `--db` (one `files` row per `.hpp`, its includes as `interface` `unit_uses`) so the project's `uses` rows bind to them | `--library-db <db>` (repeatable; source there = `library`), `--map <file.map>` (dcc `-GS`/`-GD` map: `in_map`, `map_only`), `--project <x.dproj>` (unit aliases: `DCC_UnitAlias` + the Delphi defaults, `aliases`), `--apply`, `--json`; exit 0 / 2 / 3 |
| [`compare`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/compare) `--old <report\|csv\|bundle> [--command "<id> --target T --project P ..."]` / `--in <U.pas> --line <L>` | Rerun a saved report's question and show before / delta / after (exit 0 same, 1 differs, 2 setup, 3 stale index) | `--new <f>` (two saved outputs), `--question <id> --target <T>`, `--update-doc`, `--old-db`, `--db <f>`, `--auto`, `--save`, `--snapshot-dir <dir>`, `--show`, `--format text\|json\|html`, `--open` |
| `migrate-reports <file-or-folder>... [--project <P.dproj>] [--dry-run] [--json]` | Rewrites the old-style `COMMAND <id> -Target ..` line of saved reports to the CLI style (`--target ..`) and lists every file it left alone, with the reason (no `COMMAND` line, wrapped or mixed-style line, unknown argument, not a report). Only that line changes; forms CSV / chart DOT carry none. Optional: `compare` reads both styles. Exit 0 done, 1 missing path / unreadable file, 2 usage | `--project` (adds that project's snapshot folder), `--dry-run`, `--json` |
| `metrics --db <db> [--level routine,class,unit,folder\|all] [--in <path prefix>] [--top <n>] [--save] [--trend] [--halstead] [--duplication] [--json]` | Size and complexity rows from the index (read-only): a total, then folders, units, classes and routines with cyclomatic (sum / max), routines, body_loc, lines, comment lines, params, fan_in, fan_out; then repeated parameter groups (3+ parameters shared by 3+ differently named routines) and interfaces / classes with exactly one heir. Nothing is estimated: a routine without stored facts has no row. `--save` appends a snapshot to `<db>.metrics.jsonl` beside the index, `--trend` compares the last two snapshots. Exit 0 answered, 1 history file unreadable / not writable, 2 usage / bad index, 3 unknown flag | `--level`, `--in`, `--top <n>` (default 20, 0 = all), `--save`, `--trend`, `--halstead` (1.63: Halstead volume / difficulty / effort and the 0..100 maintainability index per routine, JSON `halstead_*` / `maintainability(_min)`, text column `mi`; opt-in because it parses every routine), `--duplication` (1.69, SQ-7: the duplicated-lines percentage, blocks and files from the duplicate-code engine, JSON member `duplication`, one text line; opt-in because it parses every unit), `--json` (schemas `metrics/1`, `metrics-trend/1`) |
| `metrics --repair-order --db <db> [--findings <lint-all.json>] [--sort <column>] [--since <rev\|day>] [--coverage-db <idx>] [--json \| --html] [--output <file>]` | Where to start with many lint findings: units and routines ordered by findings, change history (git, hg; a routine by the commits its lines come from), callers, complexity and coverage, each with the reason and the next command (wiki page `repair-order`) | `--sort` (2.8: one column instead of the priority: `count`, `findings`, `change`, `callers`, `complexity`), `--html` (one page), `--json` (schema `repair-order/1`), `--config` (weights: `repair_order`) |
| `routine-history --db <db> [--in <path prefix>] [--name <part>] [--top <n>] [--max-files <n>] [--no-names] [--json]` | Who changed each routine last and when, with the number of commits and people its lines come from and the lines not committed (git blame, hg annotate). Kept beside the index in `<db>.routine-history.txt`, so a second run reads only changed files; the hover card, `site --history` and `metrics --repair-order` use it. `--no-names` prints letters. Exit 0 answered, 1 no history, 2 usage, 3 unknown flag | `--name`, `--in`, `--top 0` = all, `--no-names`, `--json` (schema `routine-history/1`) |
| `import-tests --in <results.xml> [--in <results.xml> ...] --db <db> [--json]` | Reads the result file of a test run (NUnit 2 as DUnitX writes it, NUnit 3, JUnit XML), matches every test to a `[Test]` method of the index and keeps the last import in `<db>.tests.json` plus one summary line in `<db>.tests.jsonl`; the index is not written. Tests that match no method are listed. Exit 0 imported / 1 a file not writable / 2 usage, unknown root element, unreadable index / 3 unknown flag. Page: [test-results](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/test-results) |
| `tests --db <db> [--failed] [--slowest <N>] [--not-run] [--fail-on-failed] [--json]` | The last `import-tests` of this index: counts and every test with outcome, seconds and file:line; `--failed` only the failed and errored, `--slowest N` the slowest, `--not-run` the `[Test]` methods that no result covers (the unregistered test unit), `--fail-on-failed` exits 1 on a failure. Exit 0 answered / 1 a failure with `--fail-on-failed` / 2 usage or no import yet / 3 unknown flag. Page: [test-results](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/test-results) |
| `doc-coverage (--db <db> \| --project <x.dproj>) [--unit <name>] [--under <pct>] [--missing] [--baseline <file>] [--write-baseline <file>] [--changed-since <rev>] [--fail-under <pct>] [--json]` | Share of the public declarations that have a doc comment a person wrote, per unit and in total (the population of the rule `missing-doc`; a comment with generated text only is counted on its own). A gate for new code: `--baseline` fails for a declaration without documentation that is not in the file `--write-baseline` wrote, `--changed-since` for one on a line changed since a git or hg revision. Exit 0 = written, gate passed; 1 = gate failed; 2 = usage, no index, no baseline, unknown revision; 3 = unknown flag |
| `coverage --db <db> [--by unit|routine] [--under <pct>] [--changed-since <rev>] [--fail-under <pct>] [--json]` | Line coverage from the last `import-coverage`, per unit (or `--by routine`); `--under` lists only those below the percentage; `--changed-since` counts only the lines changed since a revision (coverage of new code); `--fail-under` exits 1 when the covered share is below it (a CI gate). Read-only. |
| `sbom --project <x.dproj> [--output <file.cdx.json>] [--exe <delivered.exe>] [--app-version <v>] [--db <project.sqlite>] [--library-db <db>\|none]... [--catalogue <file.json>] [--map <file.map>] [--bsi [--creator <name>] [--creator-email <address>]] [--vex <vulnerabilities.json>] [--fonts]` | CycloneDX 1.6 JSON software bill of materials from the project index (v1 slice: source closure): one component per unit group, from the project index and, transitively, the library index; the editable catalogue `rules\sbom-libraries.json` gives supplier, name, version, licence, purl (a group with no row is listed as "unknown supplier", never dropped). `--exe` adds the SHA-512 of the delivered file. `--map` reads a detailed linker map (DCC_MapFile=3) and marks every component `drag-lint:linked` yes / partial / no (`linkedUnit` / `notLinkedUnit`); `--bsi` adds the BSI TR-03183-2 fields (`--creator`, `--creator-email`) and names what it cannot fill (`drag-lint:bsi:unfilled`, never invented). `--vex` reads known vulnerabilities (id + vulnerable routines) and writes a CycloneDX VEX verdict each: `not_affected` (`code_not_reachable` when nothing in the closure references the routine by name and no dispatch -- virtual / override / message, destructor, class operator, interface -- can reach it, or (1.66) when every reference sits in a library routine the caller walk proves nothing in the project reaches, `code_not_present` when `--map` does not link its unit), else `in_triage`; never `exploitable` / `affected`. Read-only. Exit 0 written, 1 unreadable index / catalogue / exe / map / vex, 2 no `--project` / no index / `--creator-email` is no address, 3 unknown flag | `--out`, `--exe`, `--app-version`, `--db`, `--library-db`, `--catalogue`, `--map`, `--bsi`, `--creator`, `--creator-email`, `--vex` |
| `component-report (--project <x.dproj\|x.dpr\|x.dpk> \| --db <file.sqlite> \| --root <folder>) [--library-db <file.sqlite\|none>] [--class <A,B>] [--by-library \| --by-unit] [--units] [--places] [--fit <class>] [--json \| --html] [--output <file>]` | The components on the forms (text and binary `.dfm`): per class the number of components and forms, the properties and events that are really set, what the code sets, reads and creates, by library or unit (read-only; the form counts need no index). `--class` also shows the values: `BevelOuter 23: bvNone 20, bvLowered 3; not set: 11 (default bvRaised)` (2.13). `--fit` names the used properties and events that another class does not have, before you convert. `--units` lists used units that give no component and no type. `--html` is one page with links to the lines. |
| `font-report (--project <x.dproj\|x.dpr\|x.dpk> \| --root <folder>) [--places] [--allowed-fonts] [--json \| --html] [--output <file>]` | The fonts the forms (text and binary `.dfm`) and the code set: units, places, sizes and styles per font, and the fonts per unit (read-only, no index; a `.dpr` needs no `.dproj`). Marks fonts that are not installed, names that differ only in case or spaces, and fonts used in one place only, and says where each font comes from (Windows 10, new in 11, optional, Office, none); a font the source does not tell is listed as such. It gives the height of the letters for each size, marks a size too small to read, and `--allowed-fonts` prints the fonts in use as a list the team can agree on. `--html` is one page: font, units, places, each place a link to the source. `sbom --fonts` lists the same fonts as external components (CycloneDX 1.7). |
| `code-list <list>\|all (--db <file.sqlite> \| --project <x.dproj>) [--unit <name>] [--json \| --html] [--output <file>]` | Ten lists of your own code to read before a clean-up (read-only): interface names only their unit uses, `var` parameters that could be `out` or `const`, names other units use, names several units declare, routines called once, recursive routines, names marked `deprecated` / `platform` / `inline`, conditional symbols, literals, help contexts |
| `export-texts (--project <x.dproj\|x.dpr\|x.dpk> \| --root <folder>) [--repo <repository>] [--output <file.csv>] [--separator comma\|semicolon\|tab] [--skip-marked] [--language <code>] [--only-open]` | Every text the program can show in one CSV table for Excel: forms (text and binary `.dfm`, inherited forms, frames, lists), field repository, code. Each text once with its place, a key that stays when other texts change, and a hash that shows a changed text. What probably is no text for the user is marked, not left out. Passwords are masked; a word that can be one is named at the end of the answer (read-only, no index, nothing is sent) |
| `import-texts --project <x.dproj\|x.dpr\|x.dpk> --language <code> (--from <table.csv> \| --undo) [--repo <repository>] [--output <file.csv>] [--clear-empty] [--remove-gone] [--apply]` | The translated table comes back. Each row is checked (placeholders, accelerator key, damage by the spreadsheet, length, passwords); the good ones are kept in one PO-like text file for each language beside the project, the others are named with row, reason and text. A preview without `--apply`; `--undo` takes the last import back. |
| `check-texts --project <x.dproj\|x.dpr\|x.dpk> --language <code> [--repo <repository>]` | Which translations are new, outdated, only offered or gone, after the program changed. Exit code 1 when something is open. Read-only. |
| `form-check (<form.dfm\|unit.pas> \| --project <x.dproj> \| --db <file.sqlite>) [--form <name>] [--library-db <file.sqlite\|none>] [--font-change "<Old[:size]=New[:size]>"] [--scale <percent>] [--text-growth <percent>] [--language <code>] [--font-as "<Old=New>"] [--target-compiler <ver\|auto>] [--html <file>] [--pages <folder>] [--json]` | Checks how the forms look without starting them: runs every rule of the category `visual` and shows each finding as a numbered frame in a picture of the form (read-only, needs the index). `--html` writes a page with the pictures; a page that is not open at the start gets its own picture. Text and binary `.dfm`. `--font-change`, `--scale`, `--text-growth` and `--language` (the translations of `import-texts`) show what such a change would do to the forms, without writing it; `--pages` writes a page for each form. `--target-compiler 5` draws and judges the forms as Delphi 5 has them after loading (TextHeight), `--font-as` names a font that stands in for a missing one. The DL Console has a page for it. Exit 0 also with findings |
| `format-method --in <U.pas> (--line <n> \| --qname <TClass.Method> \| --range <a-b>) [--ini <yadf.ini> \| --no-ini] [--file-name <U.pas>] [--formatter <YADF2.exe>] [--apply] [--json]` | Formats ONE method and leaves every other byte of the unit as it was; a preview unless `--apply` is given. The formatter comes with drag-lint (folder `yadf2`, MPL-2.0). When a method cannot be formatted it says why. |
| `undo-change --in <U.pas> [--json]` | Takes back the last change that `format-method`, `rename`, `document`, `font-replace` or `lint --fix` wrote to this file with `--apply`; refused when a file of that change was changed since |
| `form-colours (--project <x.dproj> \| --db <file.sqlite>) [--library-db <file.sqlite>] [--form <x.dfm[;y.dfm]>] [--code] [--all] [--apply \| --undo] [--json \| --preview-json] [--output <file>]` | Turns fixed colours that are exactly the colour of Windows for their role into its name: a white background into `clWindow`, black text into `clWindowText`, `$F0F0F0` into `clBtnFace`. A preview unless `--apply` is given; `--undo` gives back the bytes. A text and the background behind it are looked at together, also in forms that inherit. `--code` changes statements in the units too, `--all` lists every colour that stays with its reason (a meaning, a real colour, DevExpress, a VCL style, code). |
| `form-realign (--project <x.dproj> \| --db <file.sqlite>) [--library-db <file.sqlite>] [--form <x.dfm[;y.dfm]>] [--max-client-width <px>] [--max-client-height <px>] [--target-compiler <ver\|auto>] [--apply \| --undo] [--json \| --preview-json \| --html] [--output <file>]` | Gives cut texts, labels that run under a field, and controls that their panel or window cuts off, the room they need: moves labels and fields apart, keeps columns, enlarges the frame around them. A preview unless `--apply` is given; `--undo` gives back the bytes. Every finding it cannot repair has its reason. A form keeps its size unless a limit is given; only a form whose buttons are cut off by the window border gets the lost pixels back. With `--target-compiler 5` a form that Delphi 5 multiplies at loading gets `Scaled = False`. |
| `form-remove-container (--project <x.dproj> \| --db <file.sqlite>) [--library-db <file.sqlite>] [--form <x.dfm>] [--name <Panel>] [--apply [--no-compile-gate] [--platform <p>] [--rsvars <bat>] [--build-timeout <s>] \| --undo] [--json \| --preview-json]` | Takes a panel or a group box off a form: its object and its field go, its controls stay where they stand on the screen. Without `--name` it lists every container, the refused ones with file and line of each reason. A preview unless `--apply` is given; `--undo` gives back the bytes. |
| `font-replace (--project <x.dproj\|x.dpr\|x.dpk> \| --root <folder>) --from "<font>" [--from "<font>"]... --to "<font>" [--size-map "<old=new,...>"] [--include-alike] [--select <file>] [--db <index>] [--library-db <index>] [--fail-on-new-visual] [--apply [--backup-dir <folder>]] [--json \| --preview-json \| --html] [--output <file>]` | Replaces one font by another in the forms (text and binary `.dfm`) and the code of a project. A preview unless `--apply` is given; then all files or none, each with a backup, beside it or in `--backup-dir`. Several `--from` make one plan (2.13). Names the inherited forms and frames that follow, lists what it cannot decide, keeps encoding, line ends and the binary form. Sizes stay; `--size-map "8=9"` changes them. `--include-alike` also takes other spellings, `--select` only the chosen places, `--html` writes a page with a box per place. With an index of the project the preview warns about texts the new font would cut; `--fail-on-new-visual` then writes nothing. |
| `map-report --map <file.map> [--top <n>] [--json]` | The units a Delphi linker map links, biggest first: bytes over all segments, share of the image, segment count (read-only, no index). Needs a DETAILED map (`DCC_MapFile=3`); the same reader feeds `sbom --map`. `--top` cuts the text (default 20, 0 = all), `--json` (`map-report/1`) is never cut. |
| `team-export --project <x.dproj> [--db <db>] --output <store folder> [--revision <rev>] [--commit-time <iso time>] [--branch <name>] [--name <project>] [--author] [--no-messages]` | Runs `lint-all` and stores its result, the metrics line and the coverage totals as one zip per project and revision in a shared folder; no source text, full path or user name ([team-results](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/team-results)) |
| `pr-report --project <x.dproj> [--db <db>] --base <rev> --output <comment file> [--previous <bundle.zip>] [--format markdown\|github\|gitlab] [--min-new-coverage <pct>] [--fail-on error\|warning\|info\|hint\|none]` | Runs `lint-all` and writes the text of a pull-request comment: the new findings on lines changed since `--base` (20 at most, then a count), the fixed ones and the status pass / fail; `--previous` names the `team-export` zip of the base revision (a finding it holds is not new). `--min-new-coverage` adds the coverage of the changed lines (from `import-coverage` line data) and fails the status under the limit; `--format gitlab` writes a GitLab Code Quality report (JSON) instead of a comment, with a sample `.gitlab-ci.yml` in the wiki page. A hidden marker line lets the build step replace its earlier comment; drag-lint never posts. Exit 0 written + pass, 1 written + fail (a finding reaches `--fail-on`, or new-code coverage is under the limit), 2 usage, 3 unknown flag ([pr-report](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/pr-report)) |
| `team-site --store <store folder> --output <html folder>` | Static pages of that folder, no server: trend by severity, new and fixed findings since the previous revision, top rules and units, size, coverage. A trend breaks, with the reason, where runs are not comparable |
| `site (--db <project.sqlite> \| --project <x.dproj>) --output <dir> [--max-pages N] [--full] [--source] [--guides <dir>] [--link <name>=<folder>[=<url>] ...] [--rtl-help] [--library-db <db>\|none ...] [--history [--no-names]]` / `site ... --guides <dir> --check-guides` | Static offline API reference site of one project index: index.html hub (unit / class tree, search), one page per unit and class / interface with DocInsight text (summary, params, returns, exceptions, remarks, see also), members and one viewer-v1 chart (nodes link to their pages, the centre opens the declaration via draglint://). Same index -> byte-identical files. --output must be new, empty or an earlier site (.drag-lint-site marker). Needs Graphviz dot.exe. Read-only. A re-run into the same folder is incremental (changed files only, unchanged charts reused, gone pages removed); --full rewrites every page. `--history` says on each routine when and by whom it was last changed (`--no-names`: letters). `--source` adds a page with the highlighted source text of each unit (an anchor per line, names linked). `--link` links another project's types and units to its site, `--rtl-help` those of Delphi to the online help (no connection while building); a type page lists its inherited members. Exit 0 written, 1 index / dot failure, 2 usage / no index / not a site folder, 3 unknown flag | --db, --project, --output, --max-pages, --full, --source |
| `datamodule report <module> (--db <project.sqlite> \| --project <x.dproj>) [--json]` | One data module or form: components by connection / transaction, per-dataset tables, fields, SQL, code calls and .dfm bindings, consumers in code and .dfm files, links to other modules, unused components; a ViewModel with dataset fields and no .dfm is a code holder. Read-only, no re-parse (1.67) | --db, --project, --json |
| `datamodule list [--all] (--db <project.sqlite> \| --project <x.dproj>) [--json]` | One line of sizes per data module, biggest first (components, datasets, consumers, links out, unused ...); --all adds forms holding a data component and code holders (1.67) | --all, --db, --project, --json |
| `datamodule split (<module> \| --name <module>) (--plan \| --part N (--preview-json \| --apply)) [--threshold N] (--db <project.sqlite> \| --project <x.dproj>) [--plan-hash H] [--no-backup] [--rsvars <bat>] [--platform win32\|win64] [--json]` | 2.2: how to cut one data module into smaller modules, and move one part out. `--plan` writes nothing: parts with their components, handlers, routines and the consumers to rewrite, the core that stays, refusals (single-part, shared-handler, cross-part-code, inherited-module, has-descendants, not-a-datamodule); a refused plan is still printed; exit 0 a plan that can be applied, 1 refused. `--part N --preview-json` (needs `--project`): every edit of moving part N into a new module as a refactor-preview/1 document, nothing written. `--part N --apply --project`: builds, writes all files or none, builds again, restores the tree when that fails; exit 0 applied, 1 the compile gate refused, 2 a named refusal | --name, --plan, --threshold, --part, --preview-json, --apply, --plan-hash, --no-backup, --rsvars, --platform, --db, --project, --json |
| `data modules\|probe\|list\|export\|resume\|discard [--kind <k>] [--conn-file <file.json> \| --conn-env <VAR>] [--password-stdin] [--table <T>[,...]]... [--describe <table>] [--output <new folder>] [--to csv\|excel] [--job-dir <folder>] [--batch-rows N] [--timeouts <name=ms,...>] [--apply] [--verbose] [--json]` | (1.67, experimental) The plug-in data modules `dl-data-<kind>.exe` (protocol dl-data 1): `modules` lists every module found (manifest `data.modules.<kind>`, then `<engine>\modules\`, then `modules\x86\`) with version, bitness and capabilities; `probe` starts one; `list` shows the tables (`--describe` one table's columns); `export` writes every (or each `--table`) table of a source into a NEW folder of CSV files through the CSV module, in journaled batches of `--batch-rows` (default 1000), checking counts and checksum chains of both ends (dry run without `--apply`; `--timeouts` overrides the host waits; `--verbose` echoes module stderr); `resume` continues an interrupted export from its last committed batch; `discard` deletes only a job-owned export folder. No credential on the command line: `--conn` and `--password` are refused; give `--conn-file` / `--conn-env` and `--password-stdin`. See [data-modules](docs/wiki/data-modules.md) |
| `happens-before (--a <event> --b <event> \| --preset randomize\|format-settings\|before-app-run\|before-login [--a <event>]) --db <db> [--json]` | Has event A (a write, a read, a call, a source line, an Application.Run) happened before event B on every execution? YES / NO (proven) / MAY (with a reason per judged site). Events: `write:<QName>`, `read:<QName>`, `call:<QName>`, `extcall:<Name>`, `extwrite:<Name>`, `app-run:<program>\|*`, `site:<file>:<line>[:<col>]`; in-force events `use:`, `free:` / `final-free:` / `held:` (a state that lasts from a site of A until a re-assignment or another mention); presets `randomize`, `format-settings`, `before-app-run`, `use-after-free`, `finalization`, `lock-held-when`. Read-only, on demand. Exit 0 YES, 1 NO or MAY, 2 usage / unknown target / missing or stale `--db`, 3 unknown flag | `--a`, `--b`, `--preset randomize`, `--max-routines N` (default 2000), `--max-seconds S` (default 60, 0 = none), `--json` |
| `run-order start\|end --project <x.dproj\|x.dpr> [--platform win32\|win64] [--config <name>] [--define A;B] [--depth N] [--own] [--json \| --html] [--output <file>]` | What the program runs before `Application.Run` (`start`) or after it returns (`end`), step by step in the true order: units, class constructors and destructors, exit procedures, what each step calls and frees. Warnings and notes for threads nobody waits for, units used after their finalization and hooks nobody takes back. Text, JSON, or two linked pages with graph and chart; `--own` leaves out library units. Reads the source, needs no index |
| [`ask`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/ask) `<question> --target <T> [--project <P.dproj>\|--in <U.pas>\|--db <idx>]` | Ask one report question (the 39 formal questions) and print the answer: the DocInsight remarks block the Reports menu copies, or the plain answer. All 39 questions answer in-process in the engine (exit 0 answered, 1 refused, 2 setup, 3 stale index) | `--to <B>`, `--server-db`, `--sql-db`, `--counterpart-db`, `--depth N`, `--cap N`, `--surface-cap N`, `--control <C>`, `--mode write\|read\|both`, `--max-rows N`, `--since <rev\|YYYY-MM-DD>`, `--min-support N`, `--coverage-db <idx>`, `--out-root <dir>`, `--pairs-file <f>`, `--allow-stale`, `--plain`, `--open`, `--resolve-only` |
| `describe --bundle <folder>` (or `ask ... --describe`, `--describe-dry-run`) | Add an opt-in, labelled **AI-written** paragraph beside an existing chart bundle (`description.ai.md`, a grey box in `index.html`, `meta.json` `aiDescription`), written from its `facts.json` only -- never source text. **Off by default** (`aiDescribe.enabled` in `settings.json`); one OpenAI-compatible endpoint (default local Ollama); `--dry-run` prints exactly what would be sent. The answer is validated (every cited id exists, 120 words) or nothing is written. `document --qname X --describe-in-remarks <bundle> [--apply]` copies it into X's DocInsight block as an `<ai-description>` element, one `AI-written (model, date, facts sha):` line per sentence; `document --apply` and `--strip` never touch those lines | `--bundle`, `--dry-run`, `--describe-in-remarks` |
| `ai-credential set\|clear\|status` | The shared AI credential of every drag-lint AI feature, in **Windows Credential Manager** (`drag-lint/ai/<integration>/<host>`); `set` reads the key from a prompt or stdin, never from the command line; `DRAGLINT_AI_KEY` is only the headless fallback | `--integration describe`, `--endpoint <url>` |
| `hover --qname <q>` | Hover card for a symbol (incl. declared type; a re-published property names its declaring ancestor; an overloaded qname names its overloads on stderr) | `--line N` (pick an overload by its declaration or implementation line), `--format plain\|md\|json` |
| `typeat <file>:<line>:<col>` | Resolve the type of the expression at a cursor position | `--format text\|json` |
| [`find-unit`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/find-unit) `--name <X> --in <file>` | Find which unit declares `X`, to add to `uses`. place=<library|project|repository> on every row; repository rows (repo-field / repo-table, --text source repo) come from the field-repository copy in the project index; --place narrows; notes on stderr (`--quiet` drops them). | `--apply`, `--place library,project,repository` |
| [`find-callees`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/find-callees) `--qname <X>` or `--name <bare>` | Resolved outgoing calls of a routine (`--name` = every routine of that bare name, each under a `# <qname>` header when several; 1.52.1), one line per call site; exits 1 when the routine calls nothing (1.52, GitHub #17) (a target called N times repeats; for the distinct list use `callgraph --qname <X> --direction callees --depth 1`); library-bound callees follow, marked `(library`, bound from a stored `refs.external_target` or at read time through a second `--db` / `--library-db`; with no library open the text says `M external (library not open)`; a routine only assigned or passed there (`R.OnPage := Handler`, `@Proc`) is marked `[address]` (1.68, GitHub #24) | `--json` (`external`, `via`: `edge`\|`oracle`; `edge`: `address`), `--library-db`, `--calls-only` (leave address edges out), `--all` (2.13: list the `GetEnumerator` / `MoveNext` rows of a for-in over an array, a string or a set too) |
| [`flow`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/flow) `--from <A> [--to <B>]` | What can run after a routine: calls, and the links a call graph does not have -- `PostMessage` / `SendMessage` / `Perform` to `message` methods, timers to `OnTimer`, event properties, the events of a form, a thread (`Execute`, `Synchronize`) and a dataset. Each link with place, condition, delay and confidence; `?` marks a target only known at run time. Not covered: messages that Windows or a library sends. With `--deadlocks` and no `--from`: where threads of the project can wait for each other for ever, proved with both ways, possible with what is missing | `--only-project`, `--min-confidence medium`, `--depth N`, `--deadlocks`, `--json` |
| [`call-path`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/call-path) `--from <A> --to <B>` | Shortest resolved call path A -> B; walks address edges (a handler assigned or passed, 1.68); names the condition of a call (2.11) | `--max-depth N`, `--calls-only` (calls only), `--run-time` (messages, timers, events, forms, threads, datasets count as steps, 2.8), `--uses` (with two UNIT names: the shortest `uses` chain, one hop per line with section and file:line, 2.1) |
| [`ambiguous-calls`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/ambiguous-calls) | Resolver-coverage diagnostic: unresolved/ambiguous call sites | `--qname`, `--in` |
| [`helpers-of`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/helpers-of) `<T>` | Record/class helper edges targeting type `T` | `--json` |
| `impact --qname <q>` | Blast radius: callers/units affected by a change, per depth level (a routine walks its RESOLVED callers, the rows `query find-callers --resolved` lists, so a same-named routine of another class is never counted; a qname that names no symbol exits 1); an interface method also lists its implementors (`implementors`, `via_dispatch` in JSON). `--all-projects` asks every manifest database instead of one (project DBs answer callers and implementors, the library declarations), with a line for each section that could not answer; a project the manifest does not name is not seen | `--depth N`, `--all-projects`, `--platform`, `--config` |
| `surface --qname <q>` | Public interface (declaration lines) of a class/record | `--include-impl`, `--all-visibility` |
| `slice --qname <q>` | Minimal self-contained call-slice reachable from a symbol | |
| [`context`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/context) `--task "verb qname"` | Compact context bundle for AI prompts -- doc + surface + body + resolved callers in one answer, instead of opening each unit | `--max-callers N`, `--context N`, `--no-docs`, `--max-body-tokens N` (whole-type body cap, default 20000; 0 = every body; a capped type's surface drops the docs of the omitted members) |
| [`bench-context`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/bench-context) | Benchmark context-bundle throughput | `--n N` |
| `wiring --qname <IIntf\|TForm>` | Spring4D DI edges (impl + lifetime + resolve-sites) and DFM event handlers | `--coverage` (unresolved DI registrations) |

#### Lint

**901 rules across 23 categories -- 739 built-in + 157 external `.scm` + 5 sample query rules (off), 434
enabled by default, 168 with an auto-fix.**

| Command | What it does | Notable flags |
|---|---|---|
| [`rules`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/rules) | List the rule catalog | `--json`, `--category <name>`, `--rules-dir <dir>` (load the external `.scm` pack from another folder; `lint` takes it too), `--target-compiler <ver|auto>` (answer for an older compiler target: each row gains `needs_compiler` / `compat_since` / `target_active`; `auto` reads `--project`; `lint` takes it too) |
| `lint <path>` | Run built-in + external `.scm` rules on a file/folder (no index needed). Pass `--db <index>` and the store-backed checks join in -- exact type resolution, cross-unit virtual-in-constructor, and the expected `type-name-prefix` letter is traced through the project index AND the `--library-db` / manifest library index (`EKeyViolation = class(EDatabaseError)` -> E); an ancestor in neither index is an error-severity index-gap finding. Without a store those degrade conservatively, which is why an editor buffer linted with no `--db` can show findings `lint-all` does not | `--rule <id>`, `--disable id1,id2`, `--json`, `--db <index.sqlite>`, `--library-db <lib.sqlite>` (override the manifest-resolved library index; the cross-store ancestry hop that lets a project class reach `TCustomForm` is otherwise untestable) |
| `lint <file> --db <db> --project-rules` | Also runs the per-declaration doc rules (`doc-drift`, `missing-doc`) for that one file. **Off by default on purpose:** they rebuild the expected facts block per declaration at ~16 ms each, so a 53-decl unit costs 0.83 s and a real DataCopy unit reached 8.75 s -- past the IDE plugin's hard 8 s timeout, whose failure branch shows *no* diagnostics at all. `--rule <doc-drift id or missing-doc>` (2.3) runs that one rule without the flag, so `lint <file> --rule doc-engine-refresh` answers what lint-all answers | |
| `lint <snapshot> --stand-in-for <realpath>` | Analyse `<snapshot>`'s **text** under `<realpath>`'s **identity**. For editors that lint an unsaved buffer by writing it to a temp file: store membership, file id, `unit-name-matches-file` and the reported path all answer for the real file, so a temp path no longer defeats the index | Used by the IDE plugin's live diagnostics |
| `lint --in <f> --fix [--fix-line <L> --fix-rule <id>] [--fix-naming] [--apply [--no-backup]]` | **Autofix one file.** Without `--apply` it is a dry run: reports what it would change, writes no source file (and no index: a stale owning index is reported `index=stale`, not reindexed; `--apply` may reindex it first). `--fix-line`+`--fix-rule` narrow to one finding; omit both to apply every fixable finding. `--fix-rule` takes one known rule (a list or an unknown id is exit 2; for several use `--rule a,b`). A form file (`lint uForm.dfm`) shows what the rules of its unit find in it; its repairs run with the unit. `--apply` leaves a `.bak` beside each file it writes unless a build proved the change; `--no-backup` skips it (use it under version control). Only rules with `"fixable": true` are ever applied. Every fix is ON by default (since 1.37.0), the naming renames (every owning project) included; `"autofix_off": [...]` in `drag-lint-lint.json` is the only brake, `--fix-naming` is a no-op kept for compatibility (it still prints `rename-local: <N>` on stderr). A rename the engine cannot prove complete is skipped and counted (`skipped (dfm-referenced): N` for a symbol a binary form file names, `skipped (dfm-unindexed): N` for one a text form beside the unit names in a row the index holds no reference for (another form, or a non-`On*` row of its own form), `skipped (with-block): N` for a field read bare inside a `with`) | This is what the Structure form's right-click **Fix it** / **Fix all in unit** run |
| `lint --project <dproj>` | One project-scoped rule (e.g. `unit-not-in-dpr`, or `unit-not-in-library` -- a used third-party unit that is neither a project member nor in the library). A plain `lint-all --db <db>` now evaluates that rule too, inferring the project file from the manifest section that owns the DB -- passing `--project` additionally *scopes* the report, which inference deliberately does not | `--rule` |
| `explain <rule-id>` | What one lint rule means, why it matters, a bad / good example, its default, whether it is fixable and how to suppress it; text or `--json`. An unknown id lists the nearest ids and exits 2 | `--json`, `--rules-dir <dir>` |
| [`check-init <QName>`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/check-init) | Is a unit variable, class var or field set before every use? SET / NEVER-SET / MAY-BE-UNSET / UNKNOWN-CALLEE per use with reason codes, witness hops and the writers (property writes included). `--at <file>:<line>[:<col>]` judges one use, `--explain` adds roots and reasons, `--json` one object; `--max-routines N` (default 2000) and `--max-seconds S` (wall clock, default 60, 0 = none) cap the work: a cap that runs out answers MAY-BE-UNSET (`budget`), never SET. Exit 0 all SET, 1 otherwise, 2 error |
| `repo <sub>` | Field repository (TableTools), `<sub>` = `preview-change` (2.14: what a change of one field touches, before it is made; read-only: `--field <TABLE.FIELD> --change <kind>=<value>` with caption, width, format, type, not-null, check or rename, `--connection` adds the database, `--max-places <n>` the places per kind, `--html --output <file>` a page with links), `suggest-by-domain` (2.18: a display format, edit format and alignment from the other fields of the same database domain; offered when two or more fields have it, 80 % of them agree and half of the domain's fields have one, otherwise only shown; same flags as `suggest-by-name`, but `--all` instead of `--offers-only`: only offered values are printed, with a count per reason for the rest), `suggest-by-name` (2.14: a first caption and width for columns that have none, from columns of the same name in other tables; offered when two or more tables of the same type agree and none differs, otherwise only shown; `--table <T,...>`, `--field <F,...>`, `--offers-only`, `--select <id file>` writes what you chose, `--undo`), `long-label` (2.15: the long caption of a field for hints and places with room, `--list` or `--set TABLE.FIELD=text`), `sensitive` (2.15: marks a field as personal, health, financial, secret or other, `--list` or `--set TABLE.FIELD=kind`; `gen-dataservice`, `update-orm` and the rule `schema-sensitive-field-exposed` then warn; `describe --field-marks` shows both texts, `write-grid --header-hints` puts the long label into `HeaderHint` of cxGrid columns), `setup-like` (2.20: `--table <dataset>=<table>` names the table of a dataset that states none, a `TFDMemTable` for example; without a table the field names decide and nothing is checked; 2.19: event code names the grid columns of the target, `--library-db <file>` for the units of other names; 2.16: `--charset` for a target database with another character set; 2.14: sets up one dataset and its grid like another one: fields, captions, events, calculated fields and columns in the order of the source; `--from <form.dfm> --dataset <name> --to <form.dfm> --to-dataset <name>`, `--view` / `--to-view <name>` for the grid views; one plan, `--apply`, `--select <id file>`, `--undo`), `read-orm` (2.9: the properties of hand-edited ORM units against the repository; `--code-dir <folder>`, a new property is an unchecked `add-column`, `--size <TABLE.FIELD>=<n>[,<scale>]` for a string or TBCD, `--select <id file>` writes it to the repository; then `alter-table` or `ddl`), `event-side` (2.9: which side runs each stored field event, client, server or both; `--list`, `--set <TABLE.FIELD.Event>=<side>` by hand, `--derive [--apply]` stores the sides of the rule; code for the server that uses the user interface gets a warning; `describe --json --event-sides` adds the sides; `gen-orm`, `gen-dataservice` and `update-orm --field-events on` write the events for the server into the generated units, `off` takes them out), `runtime-sources` (2.16: where the program connects its data sources in code, for example to datasets of view models; read-only), `sync-events` (2.16: `--from-repository` writes the stored field events into a form, handler and code in one step, `--undo` takes the last run back; 2.9: the field events of one form, `--from`, into the repository and into other forms, `--to`, and server data modules, `--to-server`, or a list, `--targets`, as one plan; `--apply` / `--select`; `--server-project` also lists server code that sets a field past a client-only check), `init`, `info`, `import-fb`, `seed-fb`, `refresh-schema`, `import-fields` (2.4, experimental: the tables a data module with cap field-meta describes, as a change set; `--kind`, `--conn-file` / `--conn-env`, `--table`, `--table-prefix <P>` names the imported tables, `--zone <Z>` the zone recorded for zone-less timestamps, `--text-size <TABLE.FIELD or DOMAIN>=<n, text or none>` (2.6) a saved size for a text column; a kind without field-meta is refused E_CAP_MISSING), `backup`, `restore`, `migrate`, `check`, `paths`, `gen-const`, `check-const`, `read-dfm`, `reconcile`, `write-dfm`, `read-grid`, `write-grid`, `gen-memtable`, `gen-param-array`, `gen-orm`, `gen-orm-tests` (1.66), `update-orm`, `upgrade-orm-headers`, `gen-dataservice`, `alter-table`, `gen-handlers`, `gen-maxlen`, `renumber-regions`, `copy-grid`, `field-usage`, `fib-readers`, `gen-calc`, `gen-events`, `gen-wiki`, `describe`, `lookup-source`, `read-origins` (2.2), `gen-lookup-layer`, `gen-fib-consumer`, `enum-candidates`, `enum-gen`, `ddl` (2.5: the DDL of a NEW empty database as three phase files), `regen-plan`, `regen-build`, `regen-verify`: create / inspect the `.dlrepo`, import or seed it from Firebird, refresh the schema, list the relation paths between two tables (`paths`: FKs onto a key plus confirmed form relations, depth 3, ambiguous paths reported, never picked), text backup / restore of the repository, a verified backup of the Firebird database itself (`backup --connection`, `backup list`, `backup purge`), write stored event code and MAXLEN constants into hash-checked DLFR regions of existing units (`gen-handlers`, `gen-maxlen`; `renumber-regions` renames DB-RAD n to DLFR n), generate a memtable unit, generate the FireDAC Array-DML loop of a unit from its DFM (a braced comment before the final `end.`; print / `--plan` / `--apply` through one compile gate; needs no repository; `--prepare-queries` first does the IDE assistant's query preparation), generate ORM units (`gen-orm`), rewrite only their DB-RAD regions (`update-orm`), upgrade the old `with` headers around them once (`upgrade-orm-headers`) and DataService units (`gen-dataservice`): dry-run diff, `--apply` writes; `backup` / `restore` take `--format text\|sql\|zip` (text, the default, is the diffable file; sql = DDL and one INSERT per row; zip = a consistent copy of the repository file); `copy-grid` copies the events of a grid view, its columns and their events to another view of the SAME form (table / banded table / card / layout views), or with `--event` ONE event, dry run unless `--apply` or `--select`; `field-usage` answers, per field, where the project index finds it (`dfm`, `grid`, `lookup`, `code`; a field nothing uses is left out); `gen-wiki` writes one Markdown page per repository table, one anchored section per field (caption, type, kind, descriptions, shown / edited / used by code from the project index); a second run with no change writes nothing, a page of a table that left the repository is listed as `stale page: FILE`, never deleted; `gen-calc` writes a dataset's stored calc bodies into one volatile `OnCalcFields` region (dependency order, macros expanded, calc cycles refused; `gen-handlers` skips it); `gen-events` writes stored grid column event code into new hashed DLFR handlers and assigns the DFM event (table, banded and layout views; add only); `fib-readers` lists every routine that names a FIB$ table or generator, classed write / read / pipe / name / message (read-only); `read-grid` / `write-grid` also handle TcxGridDBBandedTableView (bands, Position.BandIndex / ColIndex / RowIndex) and TcxGridDBLayoutView (layout groups): these need schema 7, a band or group the form lacks is built from DL_GRID_CONTAINERS, write stays add-only; at schema 7 read-dfm / write-dfm also keep LOOKUP_DATASET, LOOKUP_CACHE and FIELD_PROPS of non-data fields; `gen-dataservice` adds the base units only when absent from the target folder, `--code-dir` and the index | `--repo <file>` / `--project`, `--replace`, `--dry-run`, `--format text\|sql\|zip` (backup / restore); copy-grid: `--dfm <file.dfm>`, `--unit <file.pas>`, `--from <view>`, `--to <view>`, `--event <name>`, `--from-column <col>`, `--to-column <col>`, `--list`, `--apply`, `--select <id file>`, `--json`; field-usage: `--fields "A,B,C"`, `--json`, `--db <index>` \| `--project`; gen-wiki: `--output <dir>`, `--per-field` (one page per field, the table page becomes an index), `--table <T,...>`, `--db <project db>`, `--json`; paths: `--from <table>`, `--to <table>`, `--depth <n>` (default 3), `--stats` (reachable / ambiguous table pairs), `--json`; seed-fb / refresh-schema: `--ddl <file.sql>` instead of `--connection`, `--select <id file>` (a change set; `--apply` writes it); read-dfm (a form's persistent fields into the repository, dry run unless `--apply`): `--dfm <file.dfm>[;...]` or (1.67) `--project-dfms --db <project index>` (2.0: with `--db` a lookup on a memory table is stored with the tables or SQL, unit and routine that fill it, repository schema 12) (every DFM of the project index; datasets with no table go to a dataset home `@<Form>.<Dataset>`, schema 9), `--dataset <Name>`, `--direction dfm-to-repo`, `--select <id file>`, `--json` (with `--dataset` also the field lists); write-dfm (the repository into a form: persistent fields and their declarations, dry run unless `--apply`): `--dfm <file.dfm>[;...]`, `--dataset <Name>`, `--names <FIELD,...>\|all`, `--charset <name\|none>` (2.14, also of read-dfm: character set of the FireDAC connection when the DFM does not state it; it decides between TStringField and TWideStringField), `--direction repo-to-dfm`, `--select <id file>` (needs the `# plan` line of its dry run), `--json`; gen-const: `--unit`, `--output`, `--table`, `--datamodule <Name>` (a pre-filled data module + .dfm); check-const: `--unit-file <file.pas>`; gen-param-array: `--in`, `--dfm`, `--all`, `--only`, `--query`, `--table`, `--step-size`, `--progress-form`, `--plan`, `--apply`, `--no-backup`, `--platform`, `--rsvars`, `--build-timeout`, `--prepare-queries`, `--json`; gen-orm / update-orm / upgrade-orm-headers / gen-dataservice: `--code-dir`, `--server-dir`, `--client-dir`, `--table`, `--save-form legacy\|current`, update-orm / gen-dataservice `--timestamp-bind <Unit>.<Routine>|none`, `--save` (2.5, opt-in: region 9 binds a timestamp with your routine and the unit joins the uses clause; `--save` with `--apply` keeps it as the repository setting `timestamp_bind` for every later run, `none` overrides it for one run, and without option or setting update-orm REFUSES a unit whose region 9 already calls a bind routine; 2.7: the same four verbs take `--stream-form both|services|binary` (default since 2.10 `binary`: no `Writer` / `Reader` and no `MStreams`; `services` keeps both methods in the row classes, `both` also sends through them; without option or setting `update-orm` leaves each existing unit in the form it has and counts the older ones; it never removes hand code, it names it and exits 4) and `--base-units on|off` (writes the small public base units a new project needs, binary form only) and `--begin-end on|off` (2.11: `begin`..`end` around one statement) and `--field-labels on|off` (2.16: short and long label as an attribute of the property, unit `uMicFieldLabels`; update-orm and check-all name a label that differs); update-orm takes `--clean-uses` (2.18: takes the units nothing needs out of the uses clauses; it finds the index of `--project` and stops with exit 1 when there is none); update-orm / gen-dataservice take `--new-key-reply` (2.12: the client saves a new row with the key 0 and gets the key from the reply); gen-dataservice takes `--list-delete` (2.14: the server units get List with a filter and Delete, unit `uMicServerListService`); `--save` stores them (`stream_form`, `base_units`); 2.6: gen-orm / update-orm / gen-dataservice / gen-orm-tests `--domain-bind "<DOMAIN>:<key>=<Unit>.<Name>;..."` (repeatable; keys `type`, `read`, `write`, `same`, `reset`, `save`, or `<DOMAIN>:none`) binds every column of a domain to a Delphi type and functions of your own, `--save` with `--apply` keeps it in the repository, `repo info` lists it, and a unit with a binding nobody declares is REFUSED), `--apply`, `--no-backup`, update-orm `--overwrite-edited <id,...\|all>` (hand-edited regions, 1.55) (2.6: a table's units are written together or not at all; exit 4 = regions kept, 5 = units not written, `--legacy-exit-codes` = 1 for both); upgrade-orm-headers `--fix-callers --db <index>` (1.66, T5: also rewrites the calls of `AssignI` the index resolves onto a converted pair's `Tmc<T>` / `Imc<T>`, in any file; other receivers and untyped calls stay, a file that no longer matches the index is listed as stale); gen-orm / update-orm / gen-dataservice `--db <index>` / `--library-db <db>` (1.59: the uses clauses follow the units the index says declare each symbol; update-orm then adds the needed units and removes a TableTools unit only when every name resolves, and never rewrites a clause holding `{$IFDEF}` or a comment); alter-table: `--table`, `--direction`, `--connection`, `--apply`, `--safe-path`, `--select`, `--rename`, `--order`, `--hook`, `--backup-dir`, `--backup-name <name>`, `--verify full\|quick`; backup of a database: `--connection`, `--verify`, `--table`, `--backup-dir`, `--backup-name <name>`, list / purge `--keep <N>`, `--apply`; gen-handlers / gen-maxlen / renumber-regions: `--dfm`, `--dataset`, `--code-dir`, `--table`, `--in`, `--apply`, `--json`; gen-calc: `--dfm`, `--unit`, `--dataset`, `--select`, `--apply`, `--json`; gen-events: `--dfm`, `--unit`, `--to <view>`, `--table`, `--select`, `--apply`, `--json`; fib-readers: `--db` \| `--project`, `--all`, `--json`, `--output`; describe (1.62; read-only, the field repository's per-field attributes of one table, the reader contract of the FDGridProvider): `--table <T>`, `--form <F> --view <V>` (overlay the grid rows), `--kinds <list>` (default data,calc,lookup,unbound), `--json`; lookup-source (1.62; read-only, which dataset feeds each lookup field of a form): `--table <T>`, `--form <file.dfm>`, `--tables`, `--field <Dataset.Field>`, `--explain`, `--fail-on blocked\|ranked`, `--db <index>`, `--json`; gen-lookup-layer (1.62; dry run unless `--apply`): `--client-dir`, `--server-dir`, `--impl none\|orm`, `--table <T,...>`, `--no-backup`, `--json`; write-grid `--columns <names\|*>` (1.62: differing properties of the chosen existing columns as unchecked changes, written only via `--select`; `--apply` alone still only adds); lookup-source `--server-unit <file>` (1.63: the ORM3 server cache unit whose region DL-LOOKUP-TABLES proves the server route per table; refused with `--tables`); gen-fib-consumer (1.63; the consumer of one FIB$ table, `const` = constant array + Find<Stem>Row, `dfm` = pre-filled data module + Locate<Stem>Row): `--table <DL_ or FIB$ table>`, `--mode const\|dfm`, `--unit <name>`, `--datamodule <name>`, `--output <file.pas>`; write-grid (1.63) also writes into an FDGridProvider TFDGPGridTableView (new columns are TFDGPGridColumn, the table from DescribeKey TABLE=, handler macros of unbound entries expanded in the provider dialect); repository schema 8 (1.63): `migrate` takes a schema-7 file to 8, `seed-fb` / `refresh-schema` capture the column / index / constraint facts, `check` has 9 schema-8 rules; `enum-candidates` (1.64; read-only: the columns, fields and properties that are really enums, scored from code, DFMs, the repository and the database; `--db <index>` (repeatable), `--project`, `--repo` (reads the ISENUM column), `--connection`, `--fields`, `--json`, `--output`), `enum-gen` (1.64; writes Delphi enums, record helpers and DUnitX round-trip tests from the candidates, ordinal = stored code; `--in <enum-candidates.json>`, `--legacy <file or folder>`, `--output <Unit.pas>`; docs\wiki\enum-gen.md) and `regen-plan` / `regen-build` / `regen-verify` (1.64 / 1.65, public since 1.67: plan a NEW Firebird database from the schema-8 repository, build it into a NEW local file, verify it; never replaces a live database -- `--for-swap` prints the owner's swap card; `--output`, `--plan-dir`, `--seed-dir`, `--select`, `--apply`, `--discard`, `--for-swap`, `--backup-manifest`, `--source`, `--target`; docs\wiki\repo-regen-db.md); `gen-events` / `read-grid` also take an FDGridProvider TFDGPGridTableView and `write-grid` writes a calculated field's column read-only (1.64); `check-all` (2.14; the one check of a build server, read-only: do repository, database, forms and generated units agree; `--connection`, `--dfm` or `--project-dfms --db`, `--code-dir`, `--server-dir`, `--client-dir`, `--unit-file`, `--skip <part,...>`, `--json`; exit 0 clean, 1 differences, 2 could not check; docs\wiki\repo-check-all.md), `compare-db` (2.14; the structure of two Firebird databases, read-only, no script: `--connection <first>`, `--other-connection <second>`, `--skip <kind,...>`, `--json`; same exit codes; docs\wiki\repo-compare-db.md), `reconcile` (1.69; per field x property every value the forms and grids state, with sources, votes, a status and a majority preselect; `--dfm` or `--project-dfms --db <project index>`, `--table <T,...>`, `--property <P,...>`, `--only-status <status,...>`, `--include-agree`, `--absent-votes`, `--json`; `--apply --select <picks file>` writes the picks into DL_FIELDS_INFO and DL_FIELD_PROVENANCE, schema 10; docs\wiki\repo-reconcile.md); `read-origins` (2.2; the memory tables the classes of the project own: each fill traced in the project index, recorded as DL_DATASET_ORIGINS rows under the home `@Class.Field`; the schema rules then read a FieldByName of such a table as a column of the ONE table every fill names, never a table picked by field name; dry run unless `--apply`; schema 12): `--db <project index>`, `--apply`; docs\wiki\repo-read-origins.md) |
| `settings list\|get\|set\|unset` | Per-project settings in `_D-RAG\drag-lint-project.json` (lint.config, lint.profile, taint.envSource, fieldrepo.bde) | `--project <.dproj>` / `--db` / `--in`, `--local` (this machine only, `drag-lint-project.local.json`), `--json` |
| [`lint-project`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-project) `--db <db>` | `--rule help` lists every rule id. Project-wide structural rules -- god-class, circular-uses, layering-violation, unused-public-symbol, and more | `--rule <id>`, `--layers <f.json>`, `--quiet` (2.4: one `lint-project: <phase>` stderr line per phase -- project-rules, interface-reference-cycle, used-unit-not-resolvable, missing-doc, doc-drift, report -- so a minutes-long run on a large index is not silent; `--quiet` / `--json` suppress them) |
| `lint-all --db <db>` | Full project report. An old program with only a `.dpr` (2.10): its own code is the folder of the `.dpr` and below and the folders of the units the `.dpr` names with a path, `--own-root <folder>` (repeatable) adds a folder, what only a search path finds is left out and counted; `--profile legacy` leaves out the rules of pure style; `--no-tips` drops the advice line under a report with more than 1,000 findings. `--companion-db <db>` (repeatable, 2.10) names the index of the test program: `speculative-generality` stays silent for a type with another heir there. Call edges (2.2): stderr says `edges: dl N, lsp M, facts coverage X %` (`--json`: a `lint-edges` note row once lsp edges or facts are in play); a finding only a DelphiLSP-bound (lsp) call edge makes ends in `[lsp]` (JSON `"via": "lsp"`); a `--baseline` of the other edge mode is refused; `--dl-only` reads no DelphiLSP data -- the DL edges alone, and (2.4) the typed rules read no type facts from the typefacts sidecar; a run that read type facts records edge mode `dl+lsp` and tags the findings only the facts make `[lsp]` (also on `lint`, `pr-report` and `ask`, where `findings-map --target project` lints with `--dl-only` too; see [lsp-edges](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lsp-edges)). `--shared-db <db>` (repeatable) adds the other projects' indexes as evidence for a closure-dependent `dl:ok` on a `dl:shared` unit: it is called stale or unused only if NO given DB produces the finding. Without the flag the peers are the manifest projects named in the `dl:shared` headers of scanned units that carry a `dl:ok` marker (their DBs from `--config` or the machine manifest; an unresolvable name keeps the skip). Each peer costs a full `lint-all`; without the flag those markers are skipped, not judged. On a `--db` copy inside a `_D-RAG` folder of a git worktree (1.58) each sibling is taken from the same relative place under the worktree root, so a worktree is judged by its own copies of the sibling projects. A second `--db` stays the library slot, and `--library-db <lib>` names it too: it wins over the second `--db` and the manifest, a missing file refuses (exit 2), `none` means no library. Since the per-file verb gained the store-backed project rules, what `lint-all` *uniquely* adds is narrower than it used to be: cross-file duplicate code, `interface-reference-cycle`, exception-class enrichment, and doc-drift/missing-doc across the whole project (`review-marker-unused` and `review-marker-malformed` moved to the per-file verb too, 2026-09-03) | `--project <.dproj>` (report only that project's compile closure), `--library-db <lib>|none`, `--rule <id>` (report only that rule, and run only the checkers that can emit it; an OFF-by-default rule named here is opted in for the run, as with `lint`; a project-dependent rule that cannot run -- no project resolves: `ifdef-undefined-symbol`, `platform-divergent-define`, the `repo-*` / `schema-*` / `lookup-*` field-repository rules -- is named in a `note: N project rule(s) not run` line and counted in the summary; a DB copy finds its project through the program file it recorded), `--output <file>` (aliases `--out`, `--report`; without it the text report is `lint-report-YYYYMMDD.txt` in `<temp>\drag-lint\reports\<db base name>\` (the summary line names it) -- never the source tree, the DB folder or the current directory; with `--json` or `--format sarif` it receives the JSON / SARIF document, with a note on stderr and nothing on stdout; `lint <path>` takes it the same way), `--json`, `--quiet` (no per-file progress lines on stderr), `--lint-third-party` (also lint roots outside the project's own -- set by `ownRoots`, minus `excludeRoots`, in `<project>\_D-RAG\drag-lint-project.json`), `--no-preprocess` (lint the raw bytes, including branches the compiler never sees -- the default now resolves conditionals the same way the indexer does), `--no-stand-down` (1.52: a measurement run opens no stand-down channel, so an engine stage or a maintenance stand-down elsewhere cannot cut it to PARTIAL / exit 4), `--no-budget` (1.52: no per-rule time budget for this run -- a rule that would exceed `rule_time_budget_ms` on a file is not skipped, so no `rule-skipped-budget` note; see [rule-time-budget](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/rule-time-budget)); `lint <path>` takes `--no-budget` too. `--notices-file <path>` (2.4: the run's notices -- `rule-skipped-budget`, `third-party-skipped`, `lint-edges`, `library-rules-not-run`, `shared-unit-checks-withheld`, `own-roots-malformed`, `missing-indexed-files` (2.5: N of M indexed files are gone from disk and were not linted; when all are gone `lint-all` exits 2 with `nothing to lint`) -- as a JSON array of rows with `kind: notice`, written even when empty; the `--json` array and the SARIF results hold findings only, SARIF carries the notices as `toolExecutionNotifications`, stderr names them in one line; a notice takes no part in `--fail-on`, the exit code, the count or a baseline) and `--notices-in-findings` (the 2.3 shape: notice rows inside the array; will be removed in a later release), both on `lint` and `lint-all`. `--no-reindex` (2.4, also on `lint`): do not refresh a stale project index first. **Stale index (2.4):** `lint` and `lint-all` over a PROJECT index whose indexed files changed on disk first run an incremental `index --project` of it (the `--project`, else the project the index was built from; a writable project index only -- a library, folder or read-only index is only reported) and say so on stderr: `drag-lint: notice: stale-index -- N of M indexed file(s) had changed ...; reindexed incrementally before linting ...` (or `NOT reindexed (<why>)`); `--notices-file` holds a `stale-index` notice row (kind notice; never in the `--json` findings array) (`reindexed` true/false, `reason`, `changed`, `checked`, `reindex_ms`) -- a notice, never a finding. `--no-reindex` lints the index as it is (frozen copies, measurements, A/B runs) and keeps the stale note. Since 2.8 they also finish an index run that was stopped, and stderr says every 10 seconds how many files are read. `--reindex-limit <seconds>` ends the refresh after that time (0 = no limit; default 600, and no limit when every file is read again); what is read stays and the next run goes on. An up-to-date index is never reindexed. The MCP server and the LSP only report. `--timings` prints where the time of the run went and which phases were skipped, and why; a run with `--rule a,b` costs in proportion to those rules (2.9). A copy of a project index lints like the original (1.61): config and `ownRoots` / `excludeRoots` come from the project it was indexed from, and `lint <file> --db` finds its config the same way. |
| `lint-all --db <db> --repo <file.dlrepo>` | (2.2) The field repository the `schema-*` rules read in this run: it wins over the project's `fieldRepository` (`_D-RAG\drag-lint-project.json` or the manifest section), so two projects can lint against one repository kept in a third folder; `lint <file> --db <db> --repo <file>` takes it too. A repository older than this engine still serves its facts and is named once on stderr with the fix (`run repo migrate --apply`). `--rule schema-precision-loss` (OFF by default): a field read that loses digits of its column -- `AsInteger` on a BIGINT or a NUMERIC with decimals, `AsFloat` on a DECFLOAT(34) or a NUMERIC(p,s) with p > 15, `AsSingle` on INTEGER and wider, `AsCurrency` with more than 4 decimals; only where the dataset states its table (see [schema-precision-loss](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/schema-precision-loss)) | `--repo <file.dlrepo>`, `--rule schema-precision-loss` |
| `lint-all --fix [--apply]` | **Autofix every fixable finding across the whole project.** Dry run without `--apply` -- this is what "Fix all in project" runs; it can rewrite many files at once. `lint-all` refuses `--in`/`--in` (exit 2) -- for one unit use `lint <file> --db <db> --fix` | |
| `lint-all --fix [--diff \| --preview-json \| --apply]` | **Fix tiers (2.4).** Every planned fix carries `fix_tier`: `certain` (a batch `--apply` writes it), `possible` (a named safety net -- `rtti-mapped`, `name-in-string`, `cross-project-referenced`, `arm-evaluation`, `dfm-referenced`, `resolver-uncertain`, `nan-semantics`, ... -- could not prove it, or since 2.7 `result-may-differ`: the program could give another result for some input, and it is not proved that this place is no such case (2.8 proves it at many places and says on stderr why a fix is held back); `--fix-rule <id>` asks for it; never batch-written, `possible_reason` names the net) or `suggestion` (`raise-bare-exception`, `concat-in-loop`, `mutable-global-variable`: advice only, `suggestion` text). Where two rules fix the same code the more specific wins (`superseded_by`). `--diff` prints the certain edits as a unified diff plus the possible rows with the command that carries its own proof, and writes nothing. `--preview-json` prints the same plan as one `refactor-preview/1` document: the certain edits as hunks, every possible / suggestion fix as a `notes` row (file, line, rule, `fix_tier`, `possible_reason` or `suggestion`), `apply_cmd` the same command with `--apply`; it needs `--fix` and no `--apply` (exit 2 otherwise) and writes nothing. `rules --json` gives each rule's `fix_tier`. An IfThen arm that dereferences what its condition guards is warned about and rewritten only on request (`--fix-line <L> --fix-rule ifthen-both-branches`). | |
| `lint-tree --unit <B.pas> --db <db>` | **Does an interface edit to `B.pas` reach any dependent?** Fingerprints the interface and diffs it against an edit-episode baseline, then reports the dependents whose references no longer resolve. Answers what `lint-all` cannot: removing an interface symbol dependents still use produces ZERO `lint-all` findings (measured 2026-09-10) -- the count actually goes DOWN. Exit 0 whether or not anything was found; 2 means it could not run. | `--write-baseline <f.json>` captures the OLD side once per edit episode, `--baseline <f.json>` diffs against it, `--buffer <f>` reads an UNSAVED buffer, `--compile` also compiles the dependents in a shadow dir, `--with-rules`, `--project`, `--platform`, `--format json` / `text` |
| `exceptions-sync --db <db> [--apply] [--json]` | **Materialise the project's derived exception classes.** Harvests every bare `raise Exception.Create('literal')` in the project and declares ONE class per **distinct** message inside a `drag-lint:auto` managed block in the exceptions unit, creating that unit if it does not exist. Dry run without `--apply`. Opt in with an `"exceptions"` block in `drag-lint-lint.json` -- an empty one is enough. **The same-line `//` comment after each declaration is the KEY**, which is what lets you rename a mediocre generated class and keep its binding; edit the comment instead and the next run adds a second class for the old message. It is a verb rather than a `--fix` because its input is project-wide and its output is one file | `--config <lint.json>`, `--apply`, `--json` (one document on stdout, prose to stderr); config keys `unit` (default `uExceptionDefinitions`) and `root` (ancestor, default `Exception`) |
| `lint <f> --db <db> --fix --fix-rule raise-bare-exception [--apply]` | The **call-site** half, and a genuine fix-it: rewrites `raise Exception.Create('msg')` to the class `exceptions-sync` generated for that message and adds the exceptions unit to `uses`. Reads the name **out of the generated unit** rather than re-deriving it, so a rename survives; needs `exceptions-sync --apply` to have run and the index refreshed. **Skips any file that tests the class exactly** (`ClassType = Exception`, `ClassNameIs('Exception')`) -- narrowing a raise would break that test -- and names the file it skipped | Reachable as an IDE code action, which `exceptions-sync` deliberately is not |
| [`allow`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/allow) `<file>` | Record a `dl:ok` reviewed-finding marker (dry-run unless `--apply`) | `--fix-line`, `--fix-rule` |
| [`shared-unit`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/shared-unit) `--in <file>` | Read/extend the `dl:shared` marker for units several projects document | `--add-project` (repeatable), `--apply` |

CI flags (apply to `lint` / `lint-all` / `check-ast`): `--format sarif` (SARIF
2.1.0), `--fail-on <level>` (nonzero exit at error\|warning\|info), `--baseline
<file>` / `--write-baseline <file>`, `--enable id1,id2`, `--profile <name>`.
A baseline written in one checkout holds in every other one, and SARIF results carry the same
fingerprint as `partialFingerprints` (1.72; [finding-fingerprints](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/finding-fingerprints)).
`lint-all --changed-since <rev>` keeps only the findings on lines changed since a
git or hg revision (the working copy on disk against `<rev>`; a file the revision
does not hold counts whole) and refuses (exit 2, before the scan) an unknown
revision or a folder under no version control.

**Naming fixes in a unit several projects compile (1.29.0).** A naming fix
(`const-casing`, `method-pascalcase`, `local-var-casing`, `field-name-prefix`,
`param-name-prefix`, `type-name-prefix`, `local-field-prefix`) on a unit owned
by two or more project indexes renames it in EVERY owner, or in none. Owners are
found by the unit's full path in every DB the manifest lists; a stale owner is
reindexed first (`index --project`); the new name must be free in all of them.
An owner whose index is stamped with ANOTHER project's tag (the DB is some
other project's closure) is unverified and refuses the rename; one that lacks a
member its `.dproj`/`.dpr` declares is stale (the apply reindexes it).
A single-finding fix (`--fix-line` + `--fix-rule`) is all-or-nothing and ends
`autofix: rename refused -- <reason>`; a batch drops only the unsafe renames. A
manifest that did not load completely refuses every naming fix (fail-closed).
Only for 2+ owners (or unknown ownership) the run prints its plan --
`rename-owners: N of M indexes`, `rename-project: <name> index=fresh|reindexed|stale|unverified [(<reason>)]`,
`rename-target: L<line> <old> -> <new> apply|dropped ...`, `rename-unknown:`,
`rename-dropped-at-write:` -- and `--json` gains `projects` and
`dropped_reason`. The IDE's Fix it / Fix all in unit preview first and confirm
before writing. Details: [Multi-Project-Rename](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Multi-Project-Rename).

An autofix with several edits (a uses-clause move, `unused-unit-in-uses`) is an
atomic group: every edit is validated against the on-disk file before anything is
written, and one that would not apply drops the whole group. `lint --fix --json`
marks such a finding `"declined": true` with a `"decline_reason"` (and `applied:
false`); text output ends `, N declined (...)`.

`unused-unit-in-uses` and `uses-movable-to-implementation` (2.4) put every finding in one of two
categories, shown as `"certainty"` in `--json`: `certain` -- the fixer removes or moves it -- or
`possible` -- the message says `POSSIBLE` and names its reasons (`init-effect`, `registration`,
`dfm-streamed`, `resource`, `inactive-branch`, `include-not-found`, `init-order`; for a move `interposer`, `shadowing`,
`inactive-branch`, `include-not-found`, `dfm-streamed`), and no fixer touches it. An unused unit that stays linked through
another unit of the project is `certain`: removing one entry drops none of its initialization.

`lint` / `lint-all` / `lint-project` / `check-ast` `--fix --apply --project <X.dproj>
[--platform <p>] [--rsvars <path>] [--build-timeout <s>] [--build-in-project]` writes through the compile gate (1.47 opt-in with
`--compile-gate`; the default with an existing `.dproj` since 1.51, `--no-compile-gate` opts out, naming renames
stay gated): build 1 before the write keeps every message and any error stops the run, nothing written; build 2
after the write rolls every edited file back on an error, so the run is all or nothing. stderr gives the error,
warning and hint counts of both builds, every error line, and the warnings / hints build 2 added
(`compile gate: new: ...`). Since 2.12 a single file without a project and without an index is compiled by itself,
before and after: a repair that breaks the unit is not written (exit 1), and where the unit cannot be compiled only
repairs that change no code are written. `convert-apply`, `font-replace`, `form-realign` and `uses-fix` build no project
and say so: build it after them.
The builds of every command that checks a rewrite write into temporary folders and hold the build events
back (2.12): your exe, bpl, dcp and dcu files stay as they are. A project that names an output folder in a place that cannot be moved is refused
(`own-output`); `--build-in-project` builds as the project says.

#### Docs

| Command | What it does | Notable flags |
|---|---|---|
| `document --qname <q>` | Generate/repair a managed DocInsight comment for one symbol (every overload of the name) | `--apply`, `--json` |
| `document --unit <f.pas>` | Document every public decl in a unit (facts-only by default; trivial accessors skipped) | `--apply`, `--stubs`, `--include-accessors` |
| `document --project <p>` | Document every public decl the project owns (vendored roots skipped unless told otherwise); `--apply` refuses (exit 1) an unfinished index and a file whose rescan failed | `--stubs`, `--apply`, `--reindex`, `--document-third-party` |
| [`document-all`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/document-all) | Document every public decl in every indexed unit (no project scope) | `--stubs`, `--apply` |
| `document ... --strip` | Remove drag-lint-generated doc tags/blocks (marker-keyed; hand-written docs untouched) | works on `--qname` / `--unit` / `--project` / `document-all` |
| `document ... --only-stale` | Refresh only: rewrite the lines between existing `drag-lint:auto BEGIN`/`END` markers; no new block, nothing outside the markers touched (withheld decls counted) | works on `--unit` / `--project` / `document-all` |
| `document --check-examples` | Compile the `<code checked="true">` examples of the doc comments against the project and report those that do not compile; writes no source file, needs RAD Studio | with `--qname` / `--unit` / `--project`; `--platform`, `--json` |
| `document ... --no-seealso` / `--since` | `<seealso cref>` links to related symbols (callees + siblings) are emitted **by default** in every document mode; `--no-seealso` turns them off (`--seealso` is still accepted and does nothing -- it was the opt-in before it became the default). `--since [--base-dir <repoRoot>]` adds a git-derived `<since>` date and degrades silently when git is absent | works on `--qname` / `--unit` / `--project` / `document-all` |
| `document ... --migrate-pure` | Regenerate stored legacy `<para>Pure</para>` facts (purity v1). **Without it** a block whose ONLY difference from a fresh render is that line is left byte-identical and `doc-drift` agrees -- the purity migration is one deliberate run, not churn on every `document` | works on `--qname` / `--unit` / `--project` / `document-all` |
| `document ... --library-db <file>` | accepted and IGNORED (2.3): `document` opens no library index, so it warns once on stderr and judges from the `--db` index(es) alone |
| `document` on a shared unit -- **project tags** | On a block reconciled across projects (a `dl:shared` unit, or one holding facts this index cannot see) inbound entries (`Called from:`, `Used by:`, `Used in:`, `Used in units:`, `Covered by:`) carry the projects that rendered them: `Called from: [DataCopy,DataCopyTests]uX.Foo (uX.pas)`. The tag is the project's name, recorded in the index (the `--db` base name for indexes built before 1.18.0; none with several `--db`). A run adds or removes only ITS tag; an entry goes when its set empties; untagged legacy entries keep the old rules (kept while this index cannot see their unit). `Registered as:` is tagged the same way (1.54.1), in every block of a unit another project is seen in. Lists on such a block are never windowed `(+N more)` -- except `Covered by:`, capped at 5 by its producer (a capped line is not merged). A private unit never gets a tag. Grammar: `[Tag1,Tag2]entry` -- the tag set sits directly before the entry, tags de-duplicated case-insensitively, sorted, comma-joined with no blank (a comma inside `[...]` never separates entries). A `[YADFSetup]` prefix in a doc comment is this grammar, not leaked text: `doc-forget --list-tags` counts the tags, `--project <Tag>` removes one | automatic |
| `doc-forget --scope <file\|dir>` | Reap project tags from inbound doc facts, text-only (no index needed -- for a project that was retired or renamed) | `--project <Tag>` (remove), `--rename <Tag>=<New>`, `--untagged` (drop untagged entries in tagged blocks), `--list-tags`, `--apply`, `--no-backup` |
| [`doc-drift`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/doc-drift) `--qname <X>` | Deterministic doc-vs-code drift findings for one symbol | `--json` |
| `generate-docs --qname <q>` | Generate an XML doc-comment stub | `--format xmldoc\|pasdoc` |
| `generate-test --qname <q>` | Generate a DUnitX/DUnit test-method stub | `--framework dunitx\|dunit` |

#### Refactor

| Command | What it does | Notable flags |
|---|---|---|
| `rename --kind symbol --name <q> --to <new> --db <db>` | Cross-unit rename (declaration + every reference). Refuses (exit 2, naming the file) when the old name is used in an indexed `.inc` include: refs inside `{$I}` text are not indexed until extractor 1.22. Renaming an event handler also rewrites its `OnClick = Name` binding in the form's text `.dfm`; a binary `.dfm` that holds the name refuses (exit 2, naming the `.dfm`). `--json` reports each edit at the identifier it replaces **`--apply` is proved and gated (1.44.1):** every identifier token of the old name is decided as an edit, another symbol's (binding, or the receiver's static type via `ref_types` + `ref_receivers`), or a named refusal (exit 2, nothing written); every token of the new name is checked for capture, because a rename that compiles can still bind differently. A method renames with its overloads, overrides and implementers. `--plan [--json]` reports it all, exit 0. A write needs `--project <X.dproj>` (or a DB at `<folder>\_D-RAG\<base>.sqlite`, whose project it is) and passes the compile gate: baseline build, all-or-nothing write, after build, rollback. `--no-compile` is refused with `--apply`. A form component (a published field of a form class) renames with its text `.dfm` (`object` / `inherited` headers, `Prop = Name`) and its descendants' forms; a string that names it (`FindComponent('Name')`) refuses `[name-in-string]`, a frame's component overridden in a host form under `inline` refuses `[dfm-name-unbound]`; `--apply` prints the `compile gate:` lines of both builds on stderr (1.51). | `--apply`, `--no-backup`, `--json` |
| `rename --kind unit --name <Unit> --to <New> --project <X.dproj> --db <db>` | Rename of a whole unit, also to another unit scope: the `.pas` with its form and include files, the heading, every uses entry with its path, the `.dpr` / `.dpk` / `.dproj` entries, unit aliases and the unit name before a dot, in every project whose index holds it and each `--also-project <Y.dproj>`. All places or none; refuses with file and line; projects are built before and after; `undo-change` takes it back | `--apply` |
| `rename --kind param --in <f> --line <L> --col <C> --to <new>` | Routine-local rename (parameter/variable), a parameter also from its heading in the class or interface section. An occurrence under a `with` is decided by the index (`--db`), else refused; a routine already using the new name refuses; `--apply` passes the compile gate like `--kind symbol` | `--apply` |
| `rename ... --apply --verify-edits`, `lint <f> --fix --apply --verify-edits` | DelphiLSP checks the new texts and the units that depend on them in memory before anything is written. A new compile error: nothing written, file and line shown, exit 1. Old errors do not stop it. Not verifiable (no `.delphilsp.json`, no answer): said, and written as before | `--verify-strict` (an edit not fully verified is not written, exit 2), `--timeout-ms`, `--max-dependants`, `--delphi-lsp-config` |
| `find-unit --name <X> --in <file> --apply` | Add the declaring unit to `uses` (gated by default) | `--project`, `--no-compile-gate`, `--rsvars`, `--build-timeout` |
| [`safe-delete`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/safe-delete) `--name <q> --db <db>` | Delete a symbol iff it has zero references +
| [`change-signature`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/change-signature) `--name <QName[/N]> [--line <L>] (--add "<decl>=<default>" [--position N] [--keep-default] \| --remove <p> \| --order a,b,c) --db <db>` | Add, remove or reorder one parameter at the declaration, the implementation and every certain call site; a plan by default, `--apply` is gated and all-or-nothing; `--preview-json` prints the plan as `refactor-preview/1` (the IDE dialog); refuses (exit 2, with a code) instead of guessing |

| [`extract-method`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/extract-method) `--in <f> --from-line --to-line --name <n>` | Pull a statement run into a new method | `--apply` |
| [`unwith`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/unwith) `--db <db> [--in <f> [--line <n>]] --plan` | Remove `with` blocks, proved binding by binding; every refusal named | `--apply --project` |
| [`move-member`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/move-member) `--name <unit.Symbol> --to-unit <Unit> --plan --db <db>` | Move one unit-level routine, const or type to another unit with the uses entries it needs, or (`--to-class <Class>`) one class member to another class (of the same or another unit; the target unit gains the uses entries it needs, cycle checked): pull-up to an ancestor, or to the class of a field with a delegate left behind; every refusal named | `--to-class`, `--via <Field>`, `--widen-visibility`, `--apply [--project]` (compile gate), `--preview-json` (refactor-preview/1), `--no-compile-gate` |
| [`create-overload`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/create-overload) `--db <db> --name <QName[/N]> [--line <L>] --signature "<params>" [--body-args "<a,b>"] --plan` | Add an overload of a routine whose body calls the original; every refusal a named code | `--apply --project`, `--preview-json` |
| [`narrow-param`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/narrow-param) `--routine <QName> [--param <name>] --plan --db <db>` | Retype a class-typed parameter to the deepest ancestor its uses need; every refusal named | `--all`, `--apply --project`, `--show-bound` (each member binding with its reason); without `--project` the index's own project bounds the plan |
| [`extract-interface`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/extract-interface) `--class <name>[,<name>...] [--members <a,b>] [--name <IFoo>] [--own-unit <UnitName>] [--reparent-interfaced[=norefcount]] [--retype-consumer <Routine>.<param>] --plan --db <db>` | Declare an interface from the members of a class the project uses and add it to the class (several classes: the members they have in common, added to each; `--own-unit`: the interface in a new unit): plan by default, `--apply` through a scratch build and the compile gate; after a re-index, `--retype-consumer` retypes one parameter to it when the class never counts references |
| `--preview-json` on `rename`, `safe-delete`, `extract-method`, `create-enum-helper`, `extract-interface`, `lazy-init`, `narrow-param`, `unwith`, `change-signature`, `move-member`, `create-overload`, `extract-superclass` and `lint --fix --fix-rule extract-constant` | Print the edit preview as one `refactor-preview/1` JSON document (files, unified hunks, the exact `--apply` command) computed from the bytes `--apply` would write; writes nothing; a refusal is `refused` + exit 2 | IDE refactor dialog, MCP plan-only tools |
| [`extract-superclass`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/extract-superclass) `--class <unit.TFoo> --name <TBase> --members <a,b,c> (--plan | --preview-json | --apply --project <X.dproj>) --db <db> [--base-unit <Unit>]` | Pull members of a class up into a new base class of the same unit (generic, nested and helper classes too), or with `--base-unit` of a new or an existing unit the class's unit then uses (an existing unit that would close a uses cycle is refused with `base-unit-cycle`): the plan is guarded text edits (new base in front of the class, pulled members moved, heritage rewritten); `--apply` writes through the compile gate; a pull-up that would not compile (a pulled method reads a member that stays, a private member used by one that stays, ...) is refused with a named code, exit 2 |
| [`lazy-init`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lazy-init) `(--unit <name> | --all) --plan --db <db>` | First phase of moving heavy initialization: names the heavy statements and globals; `--apply` moves the body verbatim into a run-once routine, through a scratch build and the compile gate; `--defer` (one `--unit`) moves the call to the first use |
| [`create-enum-helper`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/create-enum-helper) `--qname <TEnum>` | Generate a Byte-family record helper for an enum | `--methods <csv>`, `--tostring rtti\|case` |
| `uses-audit <unit.pas> --db <db>` | Propose interface->implementation moves + unused units | `--format text\|json` |
| `uses-fix <unit.pas> --project <dproj> --db <db>` | Compiler-verified `uses` cleanup; `--only <Unit>` also decides a library (RTL/VCL) unit: remove, else move to implementation | `--apply`, `--remove-unused`, `--format json\|text`, `--only <unit,...>` |
| `format <file>` | Format a `.pas` file with the YADF formatter. **Rewrites the file in place.** Pascal source only (.pas, .dpr, .dpk, .inc, .pp, .lpr): any other file, a form file too, is refused with exit 2. Refuses a YADF older than 1.0.6.6 (exit 4, nothing written) and restores the file if formatting changed what the unit *declares* (exit 5). A YADF *decline* (its exit 3: content guard refused, file unchanged) is not a failure: exit 0 with a `Declined:` line | `--yadf-path`, `--dry-run`, `--diff` |

**Formatting is safe for your suppressions.** drag-lint drives **YADF** for the
current unit or the whole active project straight from the IDE menu, and neither
`// drag-lint:ignore` comments nor `// dl:ok <rule>@<hash>` reviewed markers are
invalidated by it. A `dl:ok` hash is computed over a *normalised* line --
comments and whitespace stripped, identifiers lowercased, string literals kept
verbatim -- so reindenting and re-spacing cannot change it. Measured, not
assumed: 10 markers in a real file survived a `drag-lint format` run with
whitespace as the only difference, and one-line `try ... except end;` statements
were not rewrapped. (Splitting or joining a line *would* re-hash a marker; that
is the boundary of the guarantee.)

**Generated units are exempt from the size rules (1.62).** A unit carrying a generator `DB-RAD` region marker with `hash=` (gen-orm / gen-dataservice output) is skipped by `cyclomatic-complexity`, `cognitive-complexity`, `god-class`, `duplicate-code`, `unit-too-large` and `method-too-long`; every other rule still runs. Since 2.20 `duplicate-code` also skips a unit whose heading names a generator and says "do not edit" or "do not modify".

**A group of one-statement arms is one decision (2.18).** Against its threshold `cyclomatic-complexity` counts the one-statement arms of one `case`, or of one `if` / `else if` chain, once together. One statement is at most one call, assignment or jump (`Exit`, `raise`, `goto`, `inherited`), also alone between `begin` and `end`, without an `if` expression, `and`, `or` or anonymous method in it. Every other arm counts in full with all decisions in it, as does an `and` or `or` in a condition; ifs that stand one after the other are no group. Since 2.20 `for X in Y do` counts like every other loop. When the two numbers differ, the message gives both (`82 (max 30; 42 when each group of one-statement arms counts once)`). What follows: `lint`, `lint-all`, the editor, `pr-report` and `allow`. What does not, and still counts every arm: the number a `dl:ok` marker is bound to, the `metrics` verb, the charts, the autodoc `Complexity:` fact and `cognitive-complexity`. A baseline names the place, not the number, and stays valid.

**Whole-routine metric reviews are bound to the number.** For the seven rules
whose subject is an entire routine -- `too-many-exit-points`,
`cyclomatic-complexity`, `cognitive-complexity`, `method-too-long`,
`too-many-locals`, `too-many-parameters`, `deep-nesting` -- the marker's four hex
digits are computed from the declaration line *and* the measured value. Without
that, a `dl:ok` on one of them could never go stale: the marker hashes the
routine header, which does not change when the body grows. Allow a 6-exit
routine, add a seventh `Exit`, and `lint` used to report nothing at all --
neither the finding nor a stale marker. It now reports both, and the hint names
the live number. An unrelated body edit that leaves the metric where it was does
*not* invalidate the review. The marker grammar is unchanged; `allow` refuses a
line that produces no metric finding rather than writing a hash that could never
verify, and `lint --json` carries a `metric` field on these findings.

**A marker that suppresses nothing is reported, whatever the reason.** Besides
`review-marker-stale` (the code moved), `review-marker-unused` (the finding is
gone) and `review-marker-malformed` (not a rule id -- in a `dl:ok` or in a
`drag-lint:ignore` list, with a "did you mean" for a near miss), **`review-marker-placeholder-hash`**
(ON) flags a `dl:ok` whose `@hash` was never computed -- `@0000` or a non-hex
`@xxxx` on a `//` marker, or an `@0000` marker written inside a `{ }` block
comment, where no marker is ever read. Record the real one with `allow`.

**The `REVIEWED` stamp (optional).** The `@hash` covers code only, so a marker's
*reason* can go false without the marker ever going stale. Write
`REVIEWED <yyyy-mm-dd>` (uppercase keyword, ISO date, anywhere in the reason) to
record when a human last re-read it:

```pascal
S := S + T; // dl:ok concat-in-loop@1a2b -- REVIEWED 2026-09-23 the loop is bounded
```

The stamp lives in the comment, so adding or refreshing it never changes the
hash. **`review-marker-reason-unreviewed`** (OFF by default -- every older marker
would report; opt in per project with `"enabled"` or `--enable`) flags a
reason with no stamp, an invalid or future date, or a stamp older than
`max_age_days` (default 180; `"thresholds": {"review-marker-reason-unreviewed": N}`,
`0` = presence only). A run judges every stamp against ONE day, fixed at its start (2.4); `DRAGLINT_REVIEW_TODAY=yyyy-mm-dd` pins it for a reproducible run.
#### Component conversion

| Command | What it does | Notable flags |
|---|---|---|
| [`proptree`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/proptree) `--qname <T>` | Recursive deep-property enumerator (foundation for component conversion) | `--depth N` (else the `--rules <book>`'s `#depth N`, else 5), `--rules <book>`, `--no-to-persistent` (climb past the `TPersistent`/`TObject` stop), `--refs-as-leaves`, `--no-write-back` (accepted, without effect since 2.16: the command only reads), `--min-visibility published\|public`, `--format text\|json`, `--progress-interval S` (off by default: one JSON line on STDERR at most every S seconds while the tree is built -- `{"progress":{"elapsed_s","verb","class","depth","max_depth","classes_done","classes_queued","nodes"}}`; stdout unchanged; every stderr line is flushed BEFORE the stdout document, which is written in one piece -- a merged pipe reads notes, then the whole document; cancel = kill the process) |
| [`convert-scaffold`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/convert-scaffold) `--from F --to T` | Auto-draft a valid conversion-rules file from the real F/T property trees | `--output <f>`, `--only-used` with `--project` (only what the project uses), `--all-paths`, `--surface dfm\|pas`, `--depth N` / `--rules <book>` (`--depth` > the book's `#depth` > 5), `--progress-interval S` (as `proptree`) |
| [`convert-validate`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/convert-validate) `--rules <f>` | Validate a conversion-rules file against the real members of the `--from`/`--to` types (paths resolved segment by segment, no depth limit; a path whose members all exist but one is inaccessible -- private, protected, a public leaf -- is a `line N: warning: <path>: <Member> is <visibility> in <Class>; never applied unless a descendant class changes its visibility` line on stdout, not an error; a From-only header is a `line N:` error -- `#convert TFoo has no To type`, `#useswap X has no replacement unit` (1.20.6, R27)) | `--print-parsed`, `--glyph-stitch` (also errors on a G-link whose `--from` class has no glyph-count reader) |
| [`convert-apply`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/convert-apply) `--unit F.pas [--unit G.pas ...] --rules <f> --db <db>` | Rewrite all 5 conversion surfaces (dry-run unless `--apply`) | `--glyph-stitch` (OFF by default; without it a `G[I/N]` book is refused) slices and stitches a `TBitmap` strip per the book's glyph expressions on the `.dfm` surface; apply/1 `glyphs[]` (always present) lists each outcome. Repeatable `--unit` = one process, one validation + member cache, json `apply-batch/1` with `units[]` of `apply/1` (1.23.0, `capabilities.batch_units`); `--progress` (1.33.0, `capabilities.batch_progress`: one JSON line per finished unit on STDERR, stdout unchanged, off by default); every `apply/1` carries `exit_code`; a `--unit` no `--db` indexes is refused; `--only Name1,Name2` (case-insensitive; unknown names ignored and reported in json `only_matched[]` / `only_unmatched[]`), `--only-type Type1,Type2` (1.47: every instance of those bare `#convert` From types, nested and inline too; exclusive with `--only`, both = exit 2; capability `only_type`), `--no-backup`, `--castlib <f>`, `--no-warn-unlinked` (keep the json unlinked count, drop the per-(source type, property) warnings), `--format json` (schema `apply/1`; `uses[]`, `uses_removed`, `uses_added`, `component_part` for the unit rules). Also applies the book's unit rules `#unuse` / `#use` / `#useswap` to the unit's uses clauses -- alone when there is no `.dfm` or nothing to convert. Validates EVERY `#convert` block against its own From/To types, each path resolved segment by segment with no depth limit (published leaf; each hop published, or public and class-typed; private never), and freshness-checks every block (json `classes_built`). A `#link`/`#default`/`#mapping` path through a member that exists but is inaccessible is SKIPPED and warned, never an error (json `unreachable[]` `{line,path,member,visibility,class,reason,message}`, the same text in `warnings[]`, `items[]` kind `rule-path-unreachable`). An `inherited`/`inline` `.dfm` object of a From type is SKIPPED and reported -- the unit's own instances, code and unit rules still convert (1.22.0) -- as a `line N: warning:` line and json `inherited[]` `{name,type,line,ancestor_unit,ancestor_state,reason,action}` (`ancestor_state` `unconverted`/`converted`/`mismatched`/`outside`; `items[]` kind `inherited-instance-skipped`; `info --json` `capabilities.inherited_instances`). One whose declaring ancestor ALREADY has the To type is RETYPED instead (1.26.0, C8 N2): `inherited X: TTo` (keyword kept, nested and `inline`-frame children too), its overridden properties converted per the book (what the block does not stream it inherits: no default resolved, no `#default`), its code access sites rewritten and the To unit added; every code access to a field a converted ancestor declares is rewritten too, `.dfm` block or not (N2a) -- `action` `retyped`/`code`/`skipped`, a `converted[]` line with `items[]` kind `inherited-instance-retyped`; `capabilities.inherited_retype`. A DESCENDANT unit -- a class descending from the converted unit's root class at any level, or a form hosting it `inline` -- that still streams a converted instance in its `.dfm` or uses it in code is a WARNING, never a refusal (1.25.0): `line N: warning: descendant <Unit> still streams <Name> as <TOld> -- convert it next (needs C8 N2)` (N = the instance's object line in the converted `.dfm`), json `descendants[]` `{unit,name,type,line,reason}` (`reason` `dfm`/`code`/`both`; `line` the descendant `.dfm` block, else its first code reference; `--only` filters it), `items[]` kind `descendant-not-converted`, `capabilities.descendant_warnings`; only descendants in the `--db` index are seen. A plan the edit applier would refuse in part (overlapping delete ranges -- an engine defect) FAILS the whole unit before anything is written, dry run too, and a write failing part-way is ROLLED BACK byte-identical -- exit 2, `-- rolled back, unit not changed`; a failed rollback names the files it could not restore (1.25.1): exit 1, `ERROR: refused N edit(s) to <file> -- overlapping delete ranges (an engine defect) -- unit not changed, nothing written`, json `ok:false`; a `.dfm` component nested in another converted one (a `TField` in a `TTable`) is spliced into its parent's re-emit, and `--only` naming the parent converts it too (json `only_included[]` `{name,parent}`). A collection property (`FieldDefs = < item ... end>`) whose item members the book links (`#link X.Items.* <- X.Items.*`, identity) is carried whole when the To type publishes `X` with the same collection type, else reported NOT carried with its item count and counted as dropped -- an `#ignore X` beside the item links does not silence it (1.25.1). Refuses a unit whose uses entry to change sits in a `{$IF...}` region, or whose `.dfm` no longer holds the instance at the span the index recorded -- lines added or removed, a block shrunk onto a sibling's `end`, or the `.dfm` cut short (`<Name>: index is stale for this .dfm -- reindex`) --, or where a `#unuse`/`#useswap` would remove the unit declaring the From type of an instance left unconverted, skipped, inherited/inline or excluded by `--only` (`<rule> would leave <N> unconverted instance(s) of <Type> -- unit not changed`; with `--only`, a removal stranding ONLY instances `--only` left out is skipped instead -- `uses[]` action `skipped`, 1.23.0), or whose `#convert` type resolves in no `--db` (an index gap, 1.23.0: `<Type> (line N) resolves in no --db -- index gap ...`) (1.20.6): exit 1, nothing written, text `REFUSED: <reason>`, json `ok:false`, `refused:true`, `reason` (always present; `false` / `""` on every other outcome -- the editor keys its "refused -- not changed" row on `refused == true`) A class cast whose `dfm` hint is `keep-bytes-if-compatible` carries a streamed graphic RE-FRAMED for the target property's filer format -- the castlib's `dfmdata graphic|bitmap|metafile|picture`, else the VCL `yields` class -- never the source bytes verbatim; an unknown TPicture wrapper class, a size field that disagrees with its bytes, an image format outside `compat` or an unknown target framing is reported per instance (`mismatched <path>: ... -- bytes NOT carried`) and nothing is written (1.26.2). convert-* verbs do NOT read a `.drag-lint.json` defaults file (1.26.2): pass `--db` explicitly; a file holding a key the defaults reader applies gets one stderr note naming it, and one holding `"db"` or `"project"` with no `--db` on the command line is an ERROR (exit 3) naming the file and key -- never a silent fall back to an index the verb picks itself. Stream order (1.20.6): every stderr line (notes; the `(loaded defaults ...)` banner of a non-convert verb) is flushed BEFORE the JSON document, which is written in one piece -- a merged pipe reads notes, then the whole document; the same holds for `convert-reemit`, `info --json`, `query --name --json`, `outline --format json` and `sql`. Finding the declaring ancestor of an `inherited` component reads the `dfm_objects` index table while the index is current for that `.dfm` (byte-identical output; `DRAGLINT_NO_FILE_FACTS=1` forces the text scan). |
| `glyph-vacuum --root <dir> --output <dir>` | Measure every streamed graphic (Picture.Data / Glyph.Data) under the roots before writing a glyph rule: decodes each blob (binary `.dfm` converted in memory), pairs it with its count property, and writes `instances.tsv`, `classes.tsv`, `skipped.tsv`, the images and a `gallery.html` | `--root` (repeatable), `--append` (merge a rescan; idempotent), `--db` (qualify class units and runtime refs) |

#### Graphs

| Command | What it does | Notable flags |
|---|---|---|
| `cycles --db <db>` | Circular unit dependencies -- see the [worked example](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Circular-Dependency-Report) below | `--edges`, `--causes` (blame the exact symbols), `--plan` (refactoring playbook), `--f2047 [--unit <stem>]` (only the interface-only cycles dcc rejects with F2047: each interface edge with its forcing symbols and the next `--plan` / `--fix` commands; `--unit` takes the name from dcc's message, a unit in no such cycle is exit 0 with a note; JSON `[{units[],edges[{from,to,symbols[]}],plan,fix}]`), `--unit <stem>` with the plain list, `--edges`, `--causes`, `--plan` or `--format dot` = only the group that unit is in, `--fix --project <X.dproj>` (mechanical fix of one group: `--cycle <n>`, `--unit <stem>`, `--part a\|b\|all`, `--no-compile`, `--shadow-out <dir>` (debug: where the shadow tree of the result is staged, default `C:\TEMP\draglint_cyclefix_<pid>\`), `--rsvars <rsvars.bat>` (the Studio build environment the compile gate calls, when the registry / BDS names none); `--build-timeout <s>` (whole seconds one build may take; default 0 = no limit; a stand-down request -- `stop-now --db` or the IDE Cancel -- kills the build, rolls an `--apply` back and exits 1 "cancelled -- rolled back"); dry run exit 0 mechanical / 1 refused / 2 error; `--apply` writes with `.BCK<n>` backups (`--no-backup`), builds, re-indexes (`--no-reindex`) and verifies: exit 0 written and verified (or written with `--no-reindex`, unverified) / 1 refused, rolled back after a compile error or build timeout, or written but not verified / 2 error: a write or build failed part-way (rolled back) or bad flags), `--format json\|text` `--format dot` / `--render` mark `fix breaks this` on exactly the edges the default `--plan` / `--fix` removes: R3's in a group R3 breaks, else the planner's; `--no-hub-surface` = the planner's everywhere (1.69.1). |
| `top --db <db>` | Top symbols by fan-in | `--by fanin`, `--limit N` |
| `gain` | Counted savings: sums the per-user usage log (`%LOCALAPPDATA%\drag-lint\usage.log`, one line per `context` / `query` / `find-callers` run; `DRAGLINT_USAGE_LOG=0` turns it off) per verb and day | `--since yyyy-mm-dd`, `--json` |
| `overview --db <db>` | One bounded first-turn call: freshness, symbols per kind, units by dependency layer, top fan-in, entry points, forms -- every section capped, each cap reported as `N omitted by cap M; rerun with --max-rows K` | `--max-rows N`, `--json` |
| `report --db <db>` | Codebase health of the OWN code in one bounded page, library stubs excluded: god nodes (distinct callers + callees >= max(10, mean + 3 sd)) with a role (hub / widely-used / orchestrator), god units, surprising connections between folders (against-flow, rare-link), communities (2.1: the unit groups of `communities`), a graph header line, cross-community links as a third kind of surprise, the isolated units, "questions to ask next" (runnable drag-lint commands) and the key paths of the top surprising pairs; metrics on the wiki page `report` (1.69) | `--limit N`, `--json` (report/1), `--format dot`, `--output <file>`, `--render <folder>` |
| [`communities`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/communities) `--db <db>` | Groups of own units (or routines) that use and call each other, by the Louvain method Project Explorer splits large folders with: per group id, size, cohesion (link weight inside / all that touches it), label (most used unit + shared folder) and members; byte-identical for the same index (2.1) | `--level unit\|routine`, `--resolution <r>` (default 1.0; higher = smaller groups), `--exclude-hubs` (leave out units linked to more than a fifth of all), `--limit <n>` (members per group), `--algorithm louvain\|leiden` (2.1; leiden = no disconnected group; default louvain), `--stability` (2.1: modularity, disconnected groups, stability score across 0.75-1.25 x the resolution), `--json` (communities/1), `--output <file>` |
| [`codemap`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/codemap) `new\|add\|remove\|related\|group\|note\|show\|check\|list\|edit` `--db <db>` or `--project <X.dproj>` | A map of the units, types, routines and fields you choose, kept in `_D-RAG\maps\<name>.dlmap.json` with groups and notes. The links are read from the index at every `show` (`--html` one page without Graphviz, `--dot`, `--json`) and never stored; `related --kind callers\|callees\|uses\|used-by\|ancestors\|descendants\|fields [--add]` lets it grow; `group` and `note` take `--clear` to remove; `check` names entries that were renamed or removed (exit 1) `edit --do <step>` is what a click in the DL Console (Charts, Project: Maps) or RAD Studio (drag-lint > Reports > Maps of the project) runs: a working copy, one page, exit 1 = refused. |
| `graph --db <db>` | Export the symbol graph | `--format dot\|mermaid\|json\|html\|graphml\|graphify\|cypher\|obsidian` (graphml = the unit graph as GraphML for Gephi, yEd and Cytoscape, with weight, provenance and confidence on each edge; json = `drag-lint.graph/1` edges, each with its provenance; html = a self-contained page; graphify = one `graph.json` of resolved units, symbols and links for graphify and other AI clients, with `--level unit\|symbol`, `--root <dir>`, `--members`, `--with-report`; cypher = the graphify graph as Cypher statements (`MERGE` per node, `MATCH` + `MERGE` per link, one per line; labels Unit, Class, Routine, Text) to paste into Neo4j or FalkorDB, same options except `--with-report`; json, graphify and cypher take `--with-docs <dir|file|glob>` (json, html, graphify, cypher): `.md` / `.txt` / `.sql` / `.ini` / `.json` documents (a `.pdf` as a name-and-title node) outside the index linked to the units and symbols they name; obsidian = a Markdown vault folder (`--output <dir>`, `--force` into a non-empty one): one note per unit with `[[wikilinks]]` for the units it uses and those that use it, its community as a tag, an `index.md` and a note per community; `--communities` puts the Louvain community of each unit on every node, a fill colour and legend in dot; `--format html --interactive` = one self-contained page of the own units coloured by community, with search, a side panel per unit (file, uses, used by) and zoom / pan, `--node-limit N` (default 400; above it one node per community), `--community <id>`, and a drill-down per unit into its classes and routines with their call edges, `--symbol-budget <KB>` (default 8192; 0 = none); dot, mermaid, json, html and graphify draw NOTE / WHY / HACK / TODO comments as note nodes next to the code they explain: `--rationale on\|none`, default on, secret-looking text masked unless `--no-rationale-mask` or the setting `rationaleMask: false`, at most `--rationale-max <n>` notes (default 300, 0 = all), see docs/wiki/Graph-Rationale-Nodes.md), `--name <substr>`, `--output <f>` |
| [`callgraph`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/callgraph) `--qname <X> --db <db>` | N-deep resolved call tree (walks address edges, 1.68); marks calls that run only under a condition (2.11) | `--direction callers\|callees`, `--depth N`, `--calls-only`, `--json` / `--format text\|json` (dot/mermaid: `reverse-calltree`) |
| `reverse-calltree --qname <X> --db <db>` | N-deep call tree, cycle-guarded; marks calls that run only under a condition (2.11) | `--direction`, `--depth N`, `--calls-only`, `--format text\|json\|dot\|mermaid`, `--output F` |
| [`butterfly`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/butterfly) `--qname <X> --db <db>` | Callers (upward wing) + callees (downward wing) composed into one chart; the DOT (shared by `reverse-calltree`, `implementors`, `graph` and `cycles --format dot`) merges two call sites into one edge `x2`, labels nodes Class.Method + unit, colours them by unit with a legend and highlights the root; marks calls that run only under a condition (2.11) | `--depth N`, `--calls-only`, `--format dot\|mermaid\|text\|json`, `--render <folder>` (Graphviz lays the DOT out: `index.html`, `graph.svg`, `graph.png`; IDE: Show as Graph) |
| `todos [<path>]` | Scan TODO/FIXME/HACK/XXX/REVIEW/NOTE comments | `--json` |
| [`deps-report`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/deps-report) `--db <db>` | Third-party dependency rollup | `--edges`, `--format text\|json\|csv` |
| `uses-report --output <f.csv>` | Uses graph as CSV; `--json` without `--output` prints the rows instead (`rows[]` of `drag-lint/uses-report/1`) | `--depth N`, `--include-external`, `--all-sources` (every unit across every `--db`, not just the first DB's files; `deps-report` takes it too), `--name <pattern>` (substring on the unit stem; a pattern matching NO source unit exits 2 with `ERROR: uses-report: no index passed contains a source unit named ...` and writes nothing, the same refusal `outline` gives an unindexed file) |
| `find-deadcode` | Symbols with no callers outside their own unit; a form component that a string of the code names (`FindComponent('Page1')`) is left out (2.13) | `--kind`, `--include-private` |
| `forms-csv --project <dproj> --db <db>` | Tester CSV, one row per form: menu/ribbon/tab path from the main form, control, handler, opening routine, modal, before-you-start preconditions for every hop, confidence (algorithm v9: menu items added in code under a `.dfm` menu item, and DevExpress bar items linked in code into a `.dfm` bar / popup / sub-item, are part of the path; a `?` modal always carries its reason in Notes; popup forms the index cannot trace are declared under `popupForms` in the project's `_D-RAG\drag-lint-project.json`; each form's `.dfm` tree is read from the index's `dfm_nav_nodes` / `dfm_nav_props` tables while the index is current for it, byte-identical to the text read that `DRAGLINT_NO_FILE_FACTS=1` forces; from 1.50 its `.dfm` Caption / Action / shown-on-create reads answer from `dfm_properties` under the same rule; from 1.69 every row ends with Launch proof (PROVED / UNPROVED), Proved launch path (the chain from the .dpr's Application.CreateForm, every hop with its file:line) and Unproved reason (metaclass hand-over, dispatch hop, text-scan-only edge, no launch site ...), and `--unproved <f.csv>` writes the UNPROVED list with reason and evidence -- see docs\wiki\Generate-Test-Helper-CSV.md) | `--output <f.csv>`, `--root <TfrmMAIN>`, `--unproved <f.csv>` |
| `menu-tree --project <dproj> --db <db>` | The menu tree a program BUILDS IN CODE (`TMenuItem.Create` + `Caption :=` + `Add`/`Insert`, item/separator/header helpers recognised by their body, click wrappers, procedural-parameter callbacks, const-array and case-literal captions), read statically from the index + a tree-sitter re-parse; DFM items given code-added children appear as external roots; `--with-dfm` adds the `.dfm` menus themselves (DevExpress bars / ribbon tabs / backstage / bar popups, VCL `TMainMenu` / `TPopupMenu`) as roots and grafts the code-added links (`ItemLinks.Add` / `Insert`, `Bars[n]`, `with` receivers, helpers) into them. Exit 0 ran, 2 usage/setup, 3 stale index (refused, never answered) -- see docs\wiki\Menu-Tree.md | `--root <QName>`, `--with-dfm`, `--format text\|json\|paths`, `--output <f>` `<verb> --help` prints this verb's own help. |
| `menu-drift --project <dproj> --db <db> --registry <features dir>` | The code-built menu tree (`menu-tree`) against the registry's `ide-menu` surfaces, by PATH -- and an application's `app-menu` surfaces (`{ "type": "app-menu", "form": "TfrmMain", "path": "Main menu > Lists > Customer List" }`, keyed by form + path; they imply `--with-dfm`; `--registry` defaults to `<project>\_D-RAG\menu-registry`): MISSING (registered, not built; `renamed?` hint), MOVED (the caption lives under another parent), UNREGISTERED (built, not registered; a skeleton surface line), NOTE (dynamic captions, unparented items, exemptions the kind model no longer needs). Exit 0 no drift, 1 drift, 2 usage/setup, 3 stale index; guarded on the IDE plugin by `run_menu_drift_guard.ps1` | `--with-dfm`, `--format text\|json`, `--output <f>` `<verb> --help` prints this verb's own help. |
| `export enums --db <db>` | Export enums | `--format firebird-sql\|csv\|json\|delphi-const`, `--output <file>` |
| `export obsidian --db <db> --output-dir <dir>` | Export the index into an Obsidian vault | `--open` |
| [`diff`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/diff) `--db <old> --db <new>` | Diff two index snapshots; with `--meaning` the calls that lead to another declaration although nobody changed them | `--meaning`, `--json` |
| [`ask`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Diagrams-and-Charts) (charts release) | Render one of the diagram questions for the symbol under a caret position as a clickable SVG/PNG/PDF bundle -- see [Diagrams and charts](#diagrams-and-charts) | question id, caret position, depth |

#### Compiler

| Command | What it does | Notable flags |
|---|---|---|
| `check-unit <unit.pas>` | Compile one unit in its project's context; real compiler errors | `--project`, `--platform`, `--shadow <dir>` (unsaved buffer), `--resolve-uses` |
| `verify-edit <unit.pas>` | After an edit: compile errors of the unit and of the units that depend on it, from DelphiLSP, without a build. Says `INCOMPLETE` or `NOT CHECKED`, never `OK`, for what it did not check; `OK` names what was checked and counts the unresolved name matches in other units | `--buffer <file>` (a text not written yet), `--stdin` (one warm DelphiLSP for many requests), `--project` / `--delphi-lsp-config` (the settings file), `--max-dependants`, `--json` |
| `typefacts --project <x.dproj> --db <db>` | EXPERIMENTAL (2.2). Asks DelphiLSP the static type of the names the index cannot type (project units only; `--sites doubtful` default, `--sites chains` (2.4, opt-in) adds the chains the index typed but could not bind, `--sites rules` adds the positions the typed rules read, `--sites all` for measurement, `--sites-file <list.txt>` (2.3) asks exactly the listed `file:line:col` sites instead), keeps the answers in `<db base>.typefacts.sqlite` beside the index (`--facts <file>`), and asks again only missing or stale sites (`--rebuild` empties it). `--max-sites`, `--budget-s` (default 300), `--timeout-ms`, `--in-flight` (1; DelphiLSP 13 drops concurrent hovers). Exit 0 COMPLETE, 2 NOT CHECKED, 3 INCOMPLETE; DelphiLSP 13.2 access-violates while it shuts down, and a crash AFTER every site was answered stays COMPLETE (exit 0) with one stderr `warning` line, while a loss before that is INCOMPLETE. A hover that fails (an error reply such as `Request removed` or `Server not responding`, or a timeout) is asked once more (`retried=`); a site that still fails is an `error` and stderr names it (`file(line,col) name: reason`). A run the budget, `--max-sites` or a lost DelphiLSP cut short lists the sites it did not ask in `<facts base>.unasked.txt` (a `--sites-file` list; JSON `unaskedFile`, also named on stderr); a hover DelphiLSP does not answer within `--timeout-ms` (2.5) is listed there too (JSON `timedOut`), never stored as a fact, so a run with a longer `--timeout-ms` on that list asks it again; a run that leaves none removes it. [Wiki](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/typefacts) |
| `lsp-stats --db <db>` | EXPERIMENTAL (2.2). Deterministic DL-versus-DelphiLSP report from the `typefacts` sidecar (no model, no DelphiLSP start): GAPS (DL bound nothing, DelphiLSP resolved) by site kind -- cast, generic, with, inline-var, chain, intrinsic, other -- with counts and `--examples` file:line (3), CONFLICTS (both answers), and the counts stored per DL version in the index table `lsp_stats_trend` (`--dl-version`, `--no-record`; `--trend` lists them with the change). A site DL stored as a compiler intrinsic or namespace segment counts as agree; `--library-db <db>` (2.3) also agrees a site bound to a library name that library declares where DelphiLSP says. `--json`. Exit 0 report, 2 NOT CHECKED. [Wiki](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lsp-stats) |
| `compile-check <target>` | Run msbuild/dcc and store diagnostics. With no `--db` it caches only into the project's unique manifest section (`--project`, else a project-file target); otherwise it reports without caching | `--db`, `--project <dproj>`, `--format json\|text` |
| `refresh-findings --project <dproj> [--db <db>]` | Recompile only stale units and refresh stored findings (no `--db`: the project's own DB) | `--full` (force full build) |
| [`ghost-check`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/ghost-check) `<dproj>` | Compile an **unsaved** editor buffer (single- or multi-unit overlay); restores files byte-for-byte | `--unit --buffer` or `--overlays <manifest>`, `--platform` |
| [`ghost-recover`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/ghost-recover) `<dproj>` | Restore files left overlaid by an interrupted ghost-check | |
| `import-log <logfile> --db <db>` | Parse a saved dcc/msbuild log into the DB | |
| [`pp-profile`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/pp-profile) | Print the resolved `{$IFDEF}` define profile for a project: platform built-ins plus the `DCC_Define` of the `.dproj`'s `Base`, `Base_<Platform>`, `Cfg_N` and `Cfg_N_<Platform>` groups (the platform groups since v1.17.0-alpha / extractor 1.18.0-alpha, which is why every index re-parses once) | `--dproj`, `--platform`, `--config Release\|Debug` |
| `project-facts --dproj <X.dproj>` | What the project's **build** does for one platform + config: every define that is ON and which group, option set or built-in turns it on; every `<Import>`; the exe/dcu output paths; the runtime packages; and a notice when a post-processor (EurekaLog, madExcept) is compiled in but no import brings in its build step -- the msbuild-exe-dies-at-start-up case. With `--db`, the units whose uses name that tool | `--platform`, `--config Release\|Debug`, `--db`, `--json` |
| [`preprocess-file`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/preprocess-file) `--in <f>` | Print `{$IFDEF}`-resolved source to stdout (diagnostic) | `--define`, `--numeric K=V`, `--include-mode off\|defines-only` (how `{$I}` includes are handled; default `off`), `--no-near-search` (resolve includes strictly beside the source, no near-directory search), `--tolerances` (opt into the dcc-tolerance `;` replacement pass), `--include-sites` (list the active includes instead of the source) |

#### Database

| Command | What it does |
|---|---|
| [`fb-snapshot`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/fb-snapshot) `--connection "..." --db <db>` | Snapshot a live Firebird schema into an index |
| [`link-orm`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/link-orm) `--db <projDb> --db <sqlDb>` | Link ORM classes/fields to tables/columns |

`index` also indexes `.sql` migration scripts, including `CREATE EXCEPTION`
messages from `MS*.sql` files by default (`--no-sql-ms` to index every `.sql`).

#### Servers

| Command | What it does |
|---|---|
| [`serve --db <db>`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/serve) | Start the **MCP** stdio server -- for AI agents (Claude, Cursor). Nothing in the IDE uses this. |
| [`lsp --db <db>`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lsp) | Start the **LSP** stdio server -- what the IDE plugin (and Zed/VS Code/Neovim/Helix) starts. Add `--proxy [--delphi-lsp <path>] [--trace <file>] [--merge-diagnostics] [--merge-completion] [--merge-hover] [--merge-definition] [--merge-navigation] [--merge-budget-ms <n>]` to relay in front of RAD Studio's DelphiLSP instead; `--trace` records every relayed message with a direction tag; the proxy gives DelphiLSP the project's `.delphilsp.json` settings when the editor sends none (`--no-project-settings`: off); `--merge-diagnostics` appends drag-lint's lint findings to DelphiLSP's own publishDiagnostics; `--merge-completion` unions drag-lint's completion items into DelphiLSP's reply, keyed on (label, kind) (both fail-open, budget `--merge-budget-ms`, default 300). `--parent-pid <n>` makes the server exit when that process dies (the IDE plugin passes its own pid, so a killed IDE never leaves an orphaned engine); `--stdio` and `--clientProcessId <n>` are accepted and ignored -- editor clients send them, and stdio is the only transport. |

#### Maintenance

| Command | What it does | Notable flags |
|---|---|---|
| [`schema`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/schema) `--db <db>` | Self-documenting live index schema: tables, columns, row counts | `--format text\|json`, `--output <f>` |
| [`sql`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/sql) `--query "SELECT ..."` / `--in <q.sql>` `--db <db>` | **Guarded read-only SQL over the index** -- one statement, an sqlite3 authorizer refuses ATTACH/PRAGMA/DDL/writes, plus a row cap and a wall-clock cap (a query the cap stops exits 2: no answer; 1.52, GitHub #17; with `--json` stdout then has an object with `error` and no `rows`, 2.17; zero rows is an answer and exits 0, the one exception to the grep convention) | `--limit N` (default 200), `--timeout-ms N` (default 10000), `--format text\|json`, `--output <f>` |
| [`info`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/info) | Engine self-info: version, build date, tree-sitter versions, capabilities (`fts5`, `cli_verbs`, `apply_unit_rules`, `book_depth`, `progress_lines`, `lazy_validate` -- the last four the JSON literal `true`); with `--db`, per-index freshness (`current` / `files-changed` / `resolve-owed` / `reparse-owed` / `index-newer` / `incomplete` = an index run was stopped or killed, 2.6; `stale_files` under `--json`, 1.66) -- an `indexes` array under `--json`, an `index: <path>  verdict: <v>` line (plus `remedy:` when owed) in text | `--json`, `--db <index>` (repeatable) |
| [`ide-release`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/ide-release) | Ask a running Delphi IDE plugin not to respawn `drag-lint.exe` while a hold lasts, so the engine can be **rebuilt while the IDE stays open**. Frees nothing by itself -- `build\stage-engine.ps1` kills the holder. Expires on its own | `--seconds N` (default 120), `--owner NAME` (per-owner hold: a resume ends only that owner's), `--resume [--all]`, `--status`, `--json` |
| [`manifest where`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/installed-layout-v2) | Read-only: which `drag-lint.json`, log folder and library folder this engine resolves, and each lookup rung. Order: explicit `DRAGLINT_MANIFEST` / `--manifest <path>`, then (installed layout v2, the default since 2.1; `DRAGLINT_LAYOUT=v1` turns it off) the file in `%APPDATA%\drag-lint`, then beside the exe. A missing explicit file never falls through. Also shows the local `.drag-lint.json` found from the working folder and its effect (JSON key `local`): one that declares `"indexes"` REPLACES the resolved file's indexes block whole -- sections are never merged (1.67) -- one without it only overrides `settings` / `docs` keys. `migrationPending` (text: a `migrate:` line) is true while a v2 engine still reads the exe-side file. Creates, moves and renames nothing | `--manifest <path>`, `--json` |
| [`manifest migrate`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/installed-layout-v2) | One-time move of the exe-side `drag-lint.json` to `%APPDATA%\drag-lint` (installed layout v2, phase 2). Without `--apply` it plans and touches nothing; with `--apply` under layout v2 (the default since 2.1; refused with `DRAGLINT_LAYOUT=v1`) it writes the roaming file (outDir and relative includes made absolute, so every DB stays put) and RENAMES the old one to `drag-lint.json.migrated-<date>`. Never deletes, never overwrites; the engine never runs it by itself -- until it is done, a v2 engine prints a one-line note per run (`DRAGLINT_MIGRATE_NOTED` silences it). `--dry-run` overrides `--apply` | `--apply`, `--dry-run`, `--json` |
| [`project-context`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/project-context) `--project <x.dproj>` | Write `<base>.dlcontext.json` beside the project (platform, config, the effective define set, the `.dproj` SHA-1) for the LSP; `--check` writes nothing and exits 1 when missing or stale | `--platform P`, `--config C`, `--output <file>`, `--json`, `--check` |
| `stop-now` | **Maintenance stand-down.** Ask every running engine of this user and logon session that was started in `lsp` mode (an editor's language server -- the process that lingers and holds an index) to close its stores and exit 0, so an index can be re-parsed or the engine re-staged without `TerminateProcess` and the `-wal`/`-shm` sidecars a kill leaves. Transport is a Windows **named pipe** with an explicit per-user DACL (`\\.\pipe\drag-lint-ctl-<sid>-s<session>-p<pid>`), never a TCP port; the channel answers only `status` and `stop-now`. An engine mid-request answers **BUSY** and keeps running; every honoured or refused request is audited on the engine's stderr and in `%LOCALAPPDATA%\drag-lint\control-channel-audit.log` | `--db <f>` (only engines holding it), `--exe-dir <folder>` (2.6: only engines whose exe lies in that folder; every other engine is sent nothing), `--dry-run`, `--wait <sec>` (default 5; 0 asks once and does not wait), `--force`; `--all` is refused with an error (exit 2) since 1.64: stop-now already asks every reachable engine, `--db` narrows it (TerminateProcess **only** after a refusal, said loudly) |
| [`check-init`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/check-init) `<QName> --db <db>` | Is a unit variable, class var or field set before every use? Verdict SET / NEVER-SET / MAY-BE-UNSET / UNKNOWN-CALLEE (exit 0 = all SET, 1 = otherwise, 2 = error) with the writers, the first reason why not and a witness. `--at <file>:<line>[:<col>]` judges the use at that position (alone it also names the target), `--explain` adds the root chain and the reasons under every use, `--max-routines N` caps the analysis (default 2000; out of budget = MAY-BE-UNSET, reason `budget`), `--max-seconds S` caps the wall clock (default 60, 0 = no cap; a stopped query is never SET), `--json` for tools. Also the MCP tool `check_init` and the IDE command Analyze > Check Initialization of Identifier at Cursor... |
| [`rules disable` / `rules enable`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v152-disable-rule) `--rule <id> --scope line\|unit\|project --reason "<text>"` | Turn one rule off for a line (a `dl:ok` marker), a unit or the project (`rule_overrides` in the project lint config, with reason and date); `--in <F> --line <N>` place a line-scope marker, `--reason` is required; `enable` undoes one disable. IDE: Code Quality > Disable Rule... |
| [`dump-refs`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/dump-refs) `<file> --db <db>` | Diagnostic: refs + enclosing-symbol attribution | |
| [`dump-call-edges`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/dump-call-edges) `--db <db>` | Diagnostic: resolved call edges | |
| `check-ast <file>` | Run tree-sitter lint rules without compiling | `--rule <id>`, `--format text\|json` |
| [`purge-locals`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/purge-locals) `--db <db>` | Size escape hatch: drop local-var/param symbols + VACUUM (call graph unchanged; re-inflated on next index) | `--json` |
| [`workspace index`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/workspace-index) / [`status`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/workspace-status) / [`add <dproj>`](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/workspace-add) | Multi-project workspace management | `--config <file>` |
| `--version` / `--help` | Print version / usage. `--help` is accepted **after any verb** too -- `drag-lint lint --help` prints this same full banner and exits 0. Only `menu-tree` and `menu-drift` print help of their own. The banner ends with an **Environment variables** section listing every `DRAGLINT_*` variable the engine reads. | |

### Flag aliases

<!-- dl:registry:begin flag-aliases -->
A verb's usage line names the canonical flag only. Each alias is accepted wherever its canonical flag is and means exactly the same, so scripts that use one keep working; write the canonical spelling. `drag-lint --help` lists them in its "Flag aliases:" section. Policy: `docs/CLI-FLAG-ALIASES.md`.

| Canonical | Aliases | Why |
|---|---|---|
| `--force-reparse` | `--no-skip` | back-compat: the first spelling of the index re-parse switch |
| `--help` | `-h`, `-?` | convention: the short help tokens every CLI user tries first |
| `--in` | `--file` | one input-file option (TArgs.InFile); --in is the spelling the ask verb's own parser accepts, so it is the one that works on every verb |
| `--output` | `--out`, `--report` | back-compat: scripts that use --out keep working; --report (1.52) names the lint-all report file |
| `--scan-libraries-win` | `--scan-libraries` | back-compat: the spelling before --scan-libraries-all existed |

<!-- dl:registry:end flag-aliases -->

### MCP tools (58)

Verified against `src\mcp\DRagLint.MCP.Server.pas` (`HandleToolsList`) -- this
is the complete set the server registers; it does not expose `import_log`,
`format_file`, `workspace_status` or `workspace_index` as MCP tools (those are
CLI-only verbs).

| Tool | Description |
|------|-------------|
| `find_symbol` | Find symbols by exact name (fuzzy fallback) or by qualified name; returns file:line:col |
| `find_callers` | Callers of a method/event-handler resolved through the call graph (as `query find-callers --resolved`), callbacks marked; a name match only when nothing resolves, said so; `context` adds surrounding source lines; `calls_only` leaves out address sites, callbacks and `.dfm` bindings; `.dfm` bindings are listed apart |
| `find_usages` | Where a name is used (reads, writes, calls, type uses ...) in one of four scopes -- `symbol` (default: the declaration a position or qualified name is bound to), `project`, `group`, `everywhere` -- the same words as `usages --scope`; a bare name with no position is answered as scope project, said so |
| `lint` | Run the linter (built-in + external `.scm` rules) on a file or folder |
| `get_symbol_doc` | Structured DocInsight comment for a qualified symbol -- summary, params, returns, exceptions, since, deprecated, raw block; a method without a text of its own answers with that of the nearest base (`doc_source` = `inherited`, `inherited_from`); `project_notes` + `conditional_divergence` when the loaded indexes compile the unit differently |
| `find_by_doc_tag` | Symbols tagged `deprecated`, or carrying a `since` annotation |
| `find_undocumented` | Symbols with no doc comment; filter by `kind` / `public_only` |
| `get_impact` | Transitive blast radius of a symbol: callers/units affected, per depth level; `group` asks several projects at once, and so it does for `find_callers` (2.8) |
| `get_neighbors` | Call-graph neighbourhood of a symbol within 1..3 hops (callers and callees), capped at 200 rows with the omitted count stated |
| `shortest_path` | Fewest-hop call path from one routine to another (`from` / `to`, bare or qualified; `max_depth` 1..20, `calls_only`): the same path as `call-path --json`, with its `conditional` list (2.11), `found` false with an empty path when none exists |
| `god_nodes` | The god nodes: the routines (`level` unit: the units) whose degree is far above the rest, most connected first, with fan-in, fan-out and role; `limit` 1..200, `omitted` stated: the rows of `report --json` |
| `get_community` | The community (group of units that use each other) holding a unit or one of its routines: label, folder, cohesion and members (at most 200, `omitted` stated); unknown name = `found` false and an empty list: the members of `communities --json` |
| `graph_stats` | The project graph at a glance: own files, units, links, isolated units, communities, routines, call edges, god nodes and god units |
| `get_exception_facts` | Which routine raises and handles which exception type, by routine (`target`) or by type (`name`): the JSON of `exception-facts --json` |
| `get_implementors` | Interface report (`implementors/1`): who implements an interface, which method answers each interface method per class, and the member's call/use sites |
| `get_wiring` | Spring4D DI edges (interface -> impl class + lifetime + resolve-sites) plus DFM event handlers for a form |
| `get_surface` | Public interface (declaration lines) of a class/record; `include_impl` / `all_visibility` widen it |
| `get_slice` | Minimal self-contained source slice (header + class decl + method bodies) for a class |
| `get_context_bundle` | Curated context bundle for a task on a symbol -- the counts plus the doc, surface, slice, callers and impact themselves (JSON); `max_body_tokens` caps a whole type's method bodies (default 20000, 0 = every body); a served library binds the Library calls count by default (library_calls.via oracle), `library_db: none` opts out |
| `get_type_at_position` | Resolve the identifier at file/line/col to a symbol |
| `rename_symbol` | Rename a symbol in every unit: writes the source files unless `dry_run` is true |
| `run_ast_checks` | Compiler-less AST diagnostics on a file (unbalanced begin/end, undeclared identifiers) |
| `run_compile_check` | Spawn dcc/msbuild against a file or project; return H/W/E/F diagnostics as JSON |
| `check_init` | Is a unit variable or field set before it is used: SET, NEVER-SET or MAY-BE-UNSET (scaffold answer in 1.52 until the happens-before solver lands) |
| `find_unit` | Which unit declares a symbol, and the uses-clause edit that adds it to one file (returned, never applied): the JSON of `find-unit --json` |
| `search_text` | Where a message, caption or SQL text comes from; `any_order`, `substring`, `source`, `kind`, `place`, `limit`: the JSON of `query --text --json` |
| `outline` | Every symbol of one source file in file order; `kind`, `no_locals`, `limit`: the JSON of `outline --json` |
| `get_unit_usage` | Which files use a unit, or (`in`) what one file uses of it: the JSON of `query unit-usage --json` |
| `find_callees` | What a routine calls, one row per call site; `calls_only`, `limit`: the JSON of `find-callees --json` |
| `index_status` | Is the index up to date: the verdict, the changed-file count and the repair command: the JSON of `info --json` |
| `reindex` | Writes the index, never a source file: an incremental run for one project; refuses another project's index and one that needs a rebuild |
| `change_signature` | Plans adding, removing or reordering one parameter at the declaration, the implementation and every certain call site; plan only, never writes: the JSON of `change-signature --plan --json` |
| `safe_delete` | Preview (never apply) deleting a symbol that has zero references (plan only, never applies); returns the refactor-preview/1 JSON of `safe-delete` (preview) |
| `extract_method` | Preview pulling a statement run into a new method (plan only, never applies); returns the refactor-preview/1 JSON of `extract-method` (preview) |
| `extract_interface` | Preview an interface extracted from a class (plan only, never applies); returns the refactor-preview/1 JSON of `extract-interface` (preview) |
| `lazy_init` | Preview lazy initialisation of the fields of a unit (plan only, never applies); returns the refactor-preview/1 JSON of `lazy-init` (preview) |
| `narrow_param` | Preview narrowing a parameter type (plan only, never applies); returns the refactor-preview/1 JSON of `narrow-param` (preview) |
| `unwith` | Preview removing with blocks (plan only, never applies); returns the refactor-preview/1 JSON of `unwith` (preview) |
| `create_enum_helper` | Preview a record helper for an enum (plan only, never applies); returns the refactor-preview/1 JSON of `create-enum-helper` (preview) |
| `rename_unit` | Preview renaming a whole unit with its files, uses entries and project entries (plan only, never applies); returns the refactor-preview/1 JSON of `rename --kind unit` |
| `move_member` | Preview moving a unit-level routine, constant or type to another unit (plan only, never applies); returns the refactor-preview/1 JSON of `move-member` (preview) |
| `create_overload` | Preview an overload of a routine whose body calls the original (plan only, never applies); returns the refactor-preview/1 JSON of `create-overload` (preview) |
| `extract_superclass` | Preview a base class extracted from members of a class (plan only, never applies); returns the refactor-preview/1 JSON of `extract-superclass` (preview) |
| `datamodule_split_plan` | How a data module would split into smaller ones, plan only (2.1); `name`, `threshold`: the JSON of `datamodule split --plan --json` |
| `datamodule_split_preview` | Preview moving one part of a data module into a new module (plan only, never applies; 2.2); `name`, `part`, `project`, `threshold`: the refactor-preview/1 JSON of `datamodule split --part N --preview-json` |
| `lsp_stats` | Where DL binds less than DelphiLSP and where they disagree (read-only): the JSON of `lsp-stats --no-record --json` |
| `uses_audit` | Which uses entries of one file can move to implementation or go (candidates): the JSON of `uses-audit --format json` |
| `unit_cycles` | The circular unit groups: the JSON of `cycles --format json` |
| `call_tree` | The resolved call tree of a routine over several levels (`qname`, `direction`, `depth`, `calls_only`): the JSON of `callgraph --json` |
| `type_ancestors` | What a class or interface descends from or implements: the JSON of `query ancestors --json` |
| `helpers_of` | The class and record helpers of a type: the JSON of `helpers-of --json` |
| `border_links` | Which program sends a command constant and which one handles it, over a group of projects: the JSON of `query border-links --json` |
| `run_order` | What a program runs before `Application.Run` or after it, in order, with marks for threads nobody waits for and for units used after their end: the JSON of `run-order --json` |
| `find_deadcode` | Routines, methods and fields nothing in the index uses, candidates only (optional `kind`, `include_private`): the JSON of `find-deadcode --json` |
| `metrics` | Size and complexity of the project, its folders, units, classes and routines (optional `level`, `in`, `halstead`): the JSON of `metrics --json` |
| `happens_before` | Has event A happened before event B on every execution (`a`, `b` or `preset`): the JSON of `happens-before --json` |
| `flow` | What can run after a routine (`from`), also through window messages, timers and event properties; with `to` the shortest way there: the JSON of `flow --json` |
| `repair_order` | Where to start with many lint findings (optional `findings`, `top`, `in`, `since`, `coverage_db`): the JSON of `metrics --repair-order --json` |

### Lint rule pack (901 rules)

Run `drag-lint rules` for the authoritative, always-current catalog (built-in +
external `.scm`). Today: **901 rules across 23 categories -- 739
built-in, 157 external `.scm` and 5 sample query rules (off), 434 enabled by default, and 168 with an
auto-fix.** The table below is a small sample of the built-in rules:

| Rule id | Severity | Description |
|---------|----------|-------------|
| `writeln-in-source` | info | Direct `WriteLn` -- use a logger |
| `goto-statement` | warning | `goto` considered harmful |
| `with-statement` | info | `with` makes scope ambiguous |
| `nested-with` | warning | Nested `with` -- scope ambiguity compounds |
| `empty-procedure-body` | info | Empty `begin..end` block |
| `large-magic-number` | info | Unaliased numeric literal |
| `case-magic-numbers` | info | Integer literal as `case` label |
| `string-equality-comparison` | info | `=` comparison on string expressions |
| `parser-error` | error | Tree-sitter `ERROR` node (malformed syntax) |
| `compiler-magic-comments` | info | TODO/FIXME/HACK/XXX in a comment |
| `assert-call` | info | `Assert()` -- ensure descriptive second argument |
| `boolean-comparison-true` | info | `X = True` or `X = False` -- redundant |
| `redundant-as-tobject` | info | `(X as TObject)` -- every object is already TObject |
| `inherited-bare` | info | Bare `inherited;` -- verify it calls the right ancestor |

#### Compiler messages

**Compiler messages.** drag-lint tracks and passes through every message the Delphi compiler reports (hints,
warnings, errors, under their own codes): `refresh-findings` / `index --recompile` / the `run_compile_check` MCP
tool store them in the project DB, `query hints` lists them, and the LSP server publishes them with `source: "dcc"`
(`lsp --proxy --merge-diagnostics` puts the lint findings next to DelphiLSP's own). Rules that overlap a compiler
message stay counted as rules: they come from drag-lint's own analysis, run without a build and go further where
the wiki page `compiler-messages` says so: `used-before-assignment` and `function-result-not-set` are
path-sensitive (must / may over the control-flow graph, raise / Halt / Abort paths excluded),
`hides-ancestor-virtual` follows ancestors across units, `unused-private-member` is project-wide from the index,
`write-only-local` has the liveness-based sibling `dead-store-before-out-arg`; `unused-local` detects the same as
H2164 and adds availability without a build plus a fix. Only exact duplicates of a compiler message are refused as
NEW rules (W1033 implicit package import, W1010 component create without override; W1080 noreturn-returns only if
dcc reports it).

#### Rules added in 1.56

Counts above are the live catalog (`drag-lint rules --json`). New ids, with category, severity and default:

| Rule id | Category / severity | Description |
|---------|---------------------|-------------|
| `ambiguous-unit-reference` | bug-patterns / warning, ON | Name declared by two used units: the last one in the uses list wins (`lint-all`) |
| `assignment-narrows` | bug-patterns / warning, ON | Wider integer assigned to a narrower integer variable (needs `ref_types`) |
| `abstract-method-not-overridden` | bug-patterns / warning, ON | Class leaves an inherited abstract method open |
| `handler-type-never-raised` | bug-patterns / warning, ON | Exception handler for a project type that nothing raises or builds |
| `noreturn-contract` | bug-patterns / warning, ON | Code after a call to a noreturn routine, or a routine that never returns and is not declared noreturn |
| `user-input-inside-transaction` | bug-patterns / warning, OFF | `Application.ProcessMessages`, a message box or a modal form lets the user click while a database transaction is open, directly or up to 5 calls deep (`lint-all` only) |
| `ui-handler-reaches-blocking-wait` | bug-patterns / warning, OFF | A form event reaches `Sleep`, `WaitFor` or a similar wait through other routines, up to 6 calls deep (`lint-all` only) |
| `main-thread-deadlock` | bug-patterns / warning, OFF | The main thread waits for a lock or a thread, and the worker that keeps it needs the main thread first (`Synchronize`, `SendMessage`); both ways of calls are named (`lint-all` only) |
| `lock-order-inversion` | bug-patterns / warning, ON | Two locks are taken in opposite order in two places (directly or through a call, 4 calls deep) -- two threads can deadlock (`lint-all` only) |
| `container-items-leak` | resource-lifetime / warning, ON | Objects added to a container that does not own them are never freed |
| `class-passed-as-interface` | resource-lifetime / warning, OFF | Object of a reference-counted class passed to an interface parameter |
| `fresh-instance-as-argument` | resource-lifetime / info, OFF | Freshly created object passed to a parameter that the callee only reads (now a built-in rule; needs an index) |
| `taint-deserialization` | security / error, ON | Tainted data reaches a deserializer sink (CWE-502) |
| `taint-html-output` | security / error, ON | Tainted data reaches an HTML response write (CWE-79) |
| `taint-log` | security / warning, OFF | Tainted data reaches a log sink (CWE-117 log forging) |
| `credential-exposure` | security / warning | A credential value reaches a log, an exception text or a file (CWE-532, CWE-209, CWE-312) |
| `credential-in-url-or-header` | security / warning | A URL literal with user and password, or a literal Authorization header value (CWE-798) |
| `overflow-test-after-arithmetic` | bug-patterns / warning | `A + B < A` tested after the sum it should guard (CWE-190) |
| `float-loop-counter` | bug-patterns / warning | A while / repeat loop that counts in steps of 0.1 |
| `math-argument-out-of-domain` | bug-patterns / warning | `Ln(0)`, `Sqrt(-1)`, `ArcSin(2)` with a constant or proven argument |
| `nan-comparison` | bug-patterns / warning | `X = NaN` is always False; use `IsNan` |
| `abs-of-smallest-integer` | bug-patterns / warning | `Abs(Low(Integer))` and `Abs` of a hash can stay negative (CWE-190) |
| `xor-used-as-power` | bug-patterns / warning | `2 xor 8` where a power was meant |
| `random-constant-range` | bug-patterns / warning | `Random(1)`, `RandomRange(5, 6)`: always the same value |
| `randomize-in-loop` | bug-patterns / hint | `Randomize` inside a loop |
| `variant-in-loop` | refactoring / hint, ON | Arithmetic on a Variant inside a loop (late-bound calls) |

#### Compliance labels
Each rule can carry the CWE, CERT and MISRA ids it answers (data file `rules\compliance.json`; see `docs\wiki\compliance-labels.md`). `drag-lint rules` shows them (`[CWE-476 EXP34-C]`; `--json` adds a `compliance` object; `--standard cwe|cert|misra` lists only the rules labelled under one standard; `compliance.owasp` carries the OWASP Top 10 2021 categories of `rules\sonar-labels.json`), `lint --json` / `lint-all --json` add `compliance` to each labelled finding, and `lint --labels` appends the ids to text findings. Labels never change a severity or an exit code.

#### Coupling rules

Newest additions, and a different kind of question: these ask which unit really
depends on which, and why, rather than commenting on the code in front of you.
They run project-wide, so they only fire under `lint-all` -- `lint <file>` is a
documented subset that never reaches them.

| Rule id | Severity | Description |
|---------|----------|-------------|
| `global-only-uses-edge` | info | A global variable is the ONLY link from one unit to another -- relocating it (or injecting it, when it is interface-typed) deletes the `uses` edge |
| `uses-global-census` | info | How many of a used unit's globals and consts this unit actually draws, **against how many that unit declares** -- 7 of 9 is a unit that travels with you, 7 of 206 is one you are dragging in for almost nothing. Acknowledge a travels-together pair with `// dl:unit <unit> accepted` |
| `duplicate-global-decl` | warning | The same name declared at interface level in two or more units -- const, var, type, record, class, interface, enum or routine -- so which one compiles depends on `uses` order. **Library tier** (2026-09-16): a project global that also exists in a library unit the declaring file USES (interface or implementation `uses`) is reported too -- masking an RTL name is almost always a naming error; 2+ project units AND the library is the stronger 3-declaration message. No autofix on purpose: only you know which one is meant |
| `with-hides-outer-symbol` | warning | A bare name inside a `with` body binds to the with-target while an outer scope declares the same name -- the compiler never warns |
| `enum-read-inside-with` | warning | A bare name inside a `with` body names both an enum value and a with-target member -- the compiler binds the member, the index records the enum value. Since resolver 1.8.0-alpha the index binds the member wherever it can type the with-target, so this reports only targets the resolver could not type (a library class, an ambiguous type name) |
| `stat-gated-destructive` | warning | Destructive act gated on a file-existence check (a failed stat answers False) |

`global-only-uses-edge` (OFF by default since 2.8) and `uses-global-census` (OFF by default since 2.12)
each cost a full `refs` scan (0.92 s and 1.26 s on a 144 MB index). A rule that
is off is not run at all, so switching one off saves its time.

Drop custom `.scm` + `.json` pairs in the `rules/` directory; see
[rules/README.md](rules/README.md) for the schema.

### RAD Studio plugin

The plugin exposes **66 entry points across four surfaces**: 50 main-menu items,
2 under `View > Tool Windows`, 13 on the Structure form's **right-click** menu,
and 1 on the Project Manager's. Auto-fix (*Fix it* / *Fix all in unit* / *Fix all
in project*) and *Allow this message* live **only** on that right-click menu.
There are also 12 `Ctrl+Alt` shortcuts (`H` hover, `C` completion, `S` signature,
`D` diagnostics, `R` rename, `M` extract-method, `I` inline info, `F` find usages,
`T` symbol search, `U` quick-fix uses, `K` reverse call tree, `B` butterfly).

**`drag-lint` menu** (top-level on the main menu bar -- falls back under Tools -- organized into submenus): Hover at Cursor, Show Completion, 
Show Signature Help, Run Diagnostics, Rename Symbol, Compile & Diagnose, Import Build Log,
Format with YADF, Show Structure, Run AST Checks, Find Usages, Symbol Search, dockable 
panels (Structure / Usages / Graph), **Reports** submenu (every chart question, plus Forms for testers (CSV)...), 
**Uses & Dependencies** submenu (cycles, uses-audit, uses-fix, reconcile, wiring, impact, reverse call tree,
**Call Graph (Butterfly)...**), 
**Reverse Call Tree (clickable, Messages window)** -- posts the N-deep upward
call tree for the symbol under the cursor as clickable rows in the IDE
Messages window (double-click a row to jump to that call site), 
**Call Graph dock tab** -- callers above and callees below the symbol as a
navigable tree (double-click a node to jump to file:line); open it via
Ctrl+Alt+B, the Uses & Dependencies menu item above, or right-click a symbol
in the Structure tab -> "Show in Call Graph", 
**Inspect Symbol** submenu (surface, slice, type-at-cursor), 
**Code Quality** submenu (dead code, undocumented, TODOs, compiler hints, top symbols),
**Generate & Export** submenu (docs, tests, enums, graph, Obsidian),
**Index & Maintenance** submenu, plus diagnostics & test tools, and
**drag-lint Options...** (opens Tools > Options focused on the drag-lint
pages).

**Keystroke bindings** (registered via `IOTAKeyBindingServices`):

| Shortcut | Action |
|----------|--------|
| Ctrl+Alt+H | Hover at Cursor |
| Ctrl+Alt+C | Show Completion |
| Ctrl+Alt+S | Show Signature Help |
| Ctrl+Alt+D | Run Diagnostics |
| Ctrl+Alt+I | In-editor diagnostic hint popup |
| Ctrl+Alt+R | Rename Symbol |
| Ctrl+Alt+F | Find Usages |
| Ctrl+Alt+T | Symbol Search |
| Ctrl+Alt+K | Reverse Call Tree (clickable, Messages window) |
| Ctrl+Alt+B | Call Graph (Butterfly) |

**In-editor diagnostics**: gutter dot markers + wavy underlines via
`IOTAEditViewNotifier.BeforeDrawLine`. Severity colours from the IDE colour
scheme registry.

**Ghost-compile (live, out-of-process)**: as you type, drag-lint compiles your
**unsaved** buffer(s) in a *spawned* process and surfaces real compiler errors
(e.g. `E2003 Undeclared identifier`) in the gutter -- without saving, and without
ever freezing the IDE. Fires automatically on idle and on tab-switch, with
multi-unit overlays so edits across several open units are all seen.

**Your files are never written.** Since 2026-09-08 each dirty buffer is staged
into a temporary shadow directory and compiled there (`dcc` with the shadow dir
first on the unit search path, in full project context). The real paths are not
touched, no mtime is stamped and no `.dcu` is deleted -- so the IDE has nothing
to notice and no "changed on disk" reload prompt can appear, let alone discard
the edits being compiled. All dirty buffers are staged before any compile, so a
dirty unit that uses another dirty unit sees its buffer too, not the stale disk
copy.

The trade-off, stated rather than discovered later: only the dirty units are
compiled, and their dependencies resolve through existing `.dcu` files, so an
error in a **saved** unit newly caused by a dirty unit's interface change is not
caught. `ghost-check --in-place` restores the historical whole-project
behaviour, which briefly overwrites the real files and then restores them
byte-for-byte with a crash-safe recovery journal. It is opt-in and marked
dangerous; nothing in the plugin passes it.

**Hover tooltip** (v0.35): a 200ms timer shows `Application.HintWindow` with
the diagnostic message when the cursor is stable for 600ms over a row that has
a diagnostic. Caret-based (not pixel-precise). Toggle via Settings.

**Code lens** (v0.32): dim grey `[N callers]` text next to method declarations.
The number is that of `query find-callers --qname` for this very routine, overloads apart. A routine without a sure caller
also names what cannot be decided: `[0 callers, 3 possible, 1 form event]`. The notes are asked for again after each index run.

**Structure form** (v0.30): floating `fsStayOnTop` form showing the symbol
tree of the active file, updated on view activation.

**Find Usages form** (v0.33): `Ctrl+Alt+F` prompts for a symbol name; shows
callers grouped by file in a TTreeView; double-click jumps the editor.

**Symbol Search form** (v0.33): `Ctrl+Alt+T` debounced live search over the
indexed symbol table; Enter navigates the editor to the selected location.

**Native Tools > Options pages** (v0.30, split into four in Batch B): four
pages -- General / Indexer / Linter / Editor -- under Tools > Options > Third
Party > drag-lint, each backed by `INTAAddInOptions`. **All plugin settings
(exe path, DB template, indexer/linter/editor toggles) live here** -- edit a
value, click OK, and the next hover / lint / index action picks it up (no IDE
restart needed). Reopen them anytime via **drag-lint > drag-lint Options...**.
`drag-lint-lint.json` also accepts `"exceptions": { "unit": "MyApp.Exceptions" }`.
The `unit` key is optional and defaults to `uExceptionDefinitions`, so
`"exceptions": { }` is enough to turn the feature on; omitting the BLOCK is what
leaves it off. With it set, `raise-bare-exception` names the existing exception
class whose message already covers each bare `raise Exception.Create(...)` --
matched on the normalized message text, so `'Invoice not found'` and
`'Invoice was not found'` resolve to the same class -- or, when none exists,
derives and names the class that SHOULD be added (`EInvoiceNotFound`), so the
advice is something you can paste rather than something you still have to invent.
Omit it and the rule's output
is unchanged.

Per-project lint rules (`drag-lint-lint.json`) are edited on the page **Lint rules**: one
list with groups and a search field, in Tools > Options > Third Party > drag-lint, in the
settings of DL Console, and as the drag-lint dock's Lint Options tab, reachable via **Project Manager right-click a project >
"drag-lint: Project Rules..."**. That tab now has a **naming-convention preset
selector** (v0.97) -- pick *Embarcadero* (`AValue` params) or *House*
(`pMyParam` / `FMyField` / `TMyClass`) to bulk-set the naming rules, or *Custom*
to hand-tune them. The combo also lists **your own saved presets** (v0.99):
tune the 8 naming values, click **Save as...** and give it a name, and it's
added to the combo alongside the built-ins; **Delete** removes a saved preset
(built-ins and Custom cannot be deleted). Saved presets persist per-project in
`drag-lint-lint.json` under a top-level `naming.presets` array -- IDE-written
only; the CLI does not yet read this key.

---

## Architecture

```
drag-lint.exe
  |
  +-- CLI dispatch (DRagLint.CLI)
  |     |
  |     +-- Indexer (DRagLint.Core.Indexer)
  |     |     +-- tree-sitter-delphi13.dll  (Delphi 13 grammar)
  |     |     +-- tree-sitter-dfm.dll        (DFM grammar)
  |     |     +-- tree-sitter.dll            (libtree-sitter runtime)
  |     |     +-- SQLite storage
  |     |
  |     +-- Query / Surface / Impact / Slice
  |     +-- Lint (rule runner over .scm files)
  |     +-- Refactor (rename, doc stubs, test stubs, YADF format)
  |     +-- Compiler diagnostics (msbuild integration)
  |     +-- Workspace (one index per project + a shared folder index)
  |
  +-- LSP server (DRagLint.LSP.Server) -- stdio JSON-RPC
  |
  +-- MCP server (DRagLint.MCP.Server) -- stdio JSON-RPC
  |
  +-- CLI context bundler (DRagLint.Context.Bundler)

Source layout (src\): core, parser, preprocess, index, storage, resolver,
analysis, lint, diagnostics, doc, refactor, report, query, context, cli, lsp,
mcp, ... -- the deps chart above shows how the linter sits between them.

dclDragLintWizard.bpl  (Delphi IDE plugin)
  +-- Wizard / menu / keystrokes / EditViewNotifier
  +-- LSP client -> drag-lint.exe lsp
  +-- DiagnosticCache -> in-editor markers + hover tooltip
  +-- CodeLensCache -> inline [N callers]
  +-- Structure / Refactor / Usages / SymbolSearch forms
  +-- Options (INTAAddInOptions, 4 pages: General/Indexer/Linter/Editor)
  +-- Project Manager menu (per-project "Project Rules..." -> Lint Options dock)
```

All three entry-points (CLI, LSP, MCP) call the same indexer, query, lint,
and refactor engine. The IDE plugin is a thin wrapper around the LSP client
plus direct CLI calls for features the LSP protocol doesn't cover.

---

## Building from source

Prerequisites:
- RAD Studio 13 Florence (37.0) with Win64 target
- `tree-sitter-delphi13` DLLs in `third_party/dll-win64/` (Win64) / `third_party/dll-win32/` (Win32)

Build the CLI (Win64 Debug -- the configuration that is deployed): run
`build\build_draglint_win64.bat`. It loads `rsvars.bat`, builds
`src\cli\drag-lint.dproj`, stages the tree-sitter companions beside the linked
exe, syncs `rules\` and deploys to `third_party\dll-win64\`. By hand:
```
call build\rsvars64.bat
cd src\cli
msbuild drag-lint.dproj /p:Config=Debug /p:Platform=Win64
```

Build the IDE plugin:
```
msbuild src/delphi-plugin/dclDragLintWizard.dproj /p:Config=Debug /p:Platform=Win64
```

Run the test battery -- by default the release tier; `tests\battery.bat --tier all` runs every `run_*.ps1` under `tests/`, enumerated recursively
(~10 min). The driver prints the number it found; that printed denominator is the
count, not any figure written in a document. See [tests/README.md](tests/README.md) for
the definition and the rules that go with it:
```
tests\battery.bat                        # the RELEASE tier (default since 1.68)
tests\battery.bat --tier weekly          # slow / environment-bound runners (scheduled weekly, Sun 01:00)
tests\battery.bat --tier all             # everything
tests\battery.bat --list                 # enumerate only, print the denominator
tests\battery.bat run --include selftest # one test area, for a fast inner loop
```
Every runner has exactly one tier in `tests\battery-tiers.tsv` (with its reason). A new runner: `tests\battery.bat tiers --add-missing`; the test `DLT.T4cs1.BatteryTierGuard` fails until it is classified.

Individual runners can be invoked directly, e.g.:
```
pwsh -File tests/autotest/run_smoke.ps1       # CLI + LSP server smoke
pwsh -File tests/autotest/run_formsmap.ps1    # forms-csv navigation-map smoke (fixture project)
```

Older batch harnesses in `tests/fixtures/` (`T61_hovertracker.bat`, ...) are not part of
the PowerShell battery.

[Autopilot for Delphi](https://github.com/GabrielOnDelphi/Autopilot-for-Delphi) by [Gabriel Moraru](https://gabrielmoraru.com) is used
for the IDE tests as part of our test battery. It is not included in this repository. (The IDE tests join the battery in
1.70; they are not part of the 1.69 battery.)

---

## Version history

See [CHANGELOG.md](CHANGELOG.md) for the detailed history and
[Releases](https://github.com/Alexl-git/Delphi-RAG-Lint/releases) for the current release.

---

## License

MIT. See [LICENSE](LICENSE).
