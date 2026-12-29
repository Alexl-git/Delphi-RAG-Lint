# Export Graph (DOT)

Uses `graph` to export the indexed call/reference graph in DOT format,
either whole or rooted at a name substring. Reach for it to visualize
dependency structure with Graphviz.

## Running it from the CLI
```
drag-lint graph --db <file.sqlite> [--format dot|mermaid|json|html|graphml] [--name <root-substr>] [--output <file>]
drag-lint graph --db <file.sqlite> --format graphify [--level unit|symbol] [--root <dir>] [--members] [--name <substr>] [--output <file>] [--with-report]
drag-lint graph --db <file.sqlite> [--rationale on|none] [--rationale-max <n>] [--no-rationale-mask]   (any --format; notes are on by default)
```
`--format` selects `dot`, `mermaid`, `graphml` (GraphML 1.0 for Gephi, yEd and Cytoscape: one node per unit with `kind` and `file`, one directed edge per pair with `weight`, `provenance` and `confidence`; the `line` and `community` keys are declared for tools that add them), `json` (`drag-lint.graph/1`: an edges list of from/to/weight) or `html` (one self-contained page). `json` and `html` also carry the **Markdown text nodes** of the index: `text_nodes` (one per heading, paragraph or list item of the `.md` files beside the project file: `id`, `file`, `path`, `line`, `kind` md-heading|md-text, `section`, `text`) and `text_edges` (`from` a node `to` the unit declaring a `` `backticked` `` name it mentions, with that `name`; a name declared in more than one file, or in none, makes no edge). Since 1.69 (GDK-1) the text nodes also cover the **SQL scripts, `.ini` / `.json` configuration files and PDF documents** beside the project file: kinds `ini-section` / `ini-entry` (`key=value`, section = the ini section), `json-value` (`key=value`, section = the dotted key path), `pdf-text` (the text of one content stream, in pieces of at most 1,000 characters; line = the piece number; encrypted PDFs, CID-font text and images give none) and `sql-table` (one node per table a `.sql` script creates). Every edge carries `via`: `name` (a Markdown `backticked` name, or a code-like token of a config / PDF node -- camel case such as TWidget, an underscore or a dotted chain -- declared in exactly one file), `key` (a unit's Pascal string literal equals the ini section / key or json key; a key found in more than 5 units links nowhere) or `table` (a unit's string literal names the .sql table as a whole word; first 20 units by path). A plain word never links. A directory index admits none of these files; only `index --project` does. In `html` the text nodes are DRAWN as well as listed: one note box per node, a dashed line from each note to the unit box it mentions, a legend (note box = Markdown text node, dashed line = mentions by name, box = unit declaring the name) and a "Show text nodes" checkbox, on by default, that hides or shows the whole layer (pure CSS, no script). An index with no Markdown gets neither the layer nor the checkbox. `--name` roots the graph at a
substring match; `--output` writes to a file instead of stdout.

### Which edges are facts
The edges of `dot`, `mermaid`, `json`, `html`, `graphml` and `obsidian` match names: a unit that mentions a word another unit declares
gets an edge, when it can mean that unit. Since 2.13 two units get no edge when the one does not use the other: an equal name there is a
coincidence. An edge by the name alone is left where the index does not know better: a `uses` entry it could not link to a file, an
include file, a form. A unit and its form file are one node, without an arrow to itself.
Since 2.1 `json` and `dot` say what backs each edge. `"provenance":"EXTRACTED","confidence":1.00` = the index holds a resolved
`uses`, ancestor, certain call or bound handler from the one file to the other. `"provenance":"INFERRED","confidence":0.25`
(dashed in `dot`) = the name alone.

`dot` and `--render` draw at most 60 units and 180 arrows (2.10): the ones with the most references, links the index can vouch
for first. The yellow field at the bottom of the drawing says how many were left out. `--node-limit N` sets another number, 0 draws
all; `--name <part>` draws one part of the program. The other formats always hold every link.

`html` is a page to read: the units with the number of units they name and are named by, and the links with their references and
whether the index can vouch for them. The search field keeps the rows with a given text. For a picture to click through take
`--interactive`.

## One graph file for AI clients: `--format graphify`
Writes one `graph.json` in the node-link form that graphify reads (schema version 1). Any client that can read a JSON file
can use it; no MCP server is needed. Only resolved facts become links; calls without a known target are counted on stderr and
in the header (`graph.drag_lint.no_link`).

| In the index | In the file |
|---|---|
| unit, form file, document | node |
| class, record, interface, enum, other type, routine, enum value | node (`--level symbol`, the default) |
| field, property | node only with `--members` |
| owner and its symbol | `contains`, `method`, `case_of` |
| `uses` | `imports` |
| ancestor of a class or interface | `inherits` |
| call | `calls`: EXTRACTED when certain, AMBIGUOUS when several candidates remain |
| form component to its handler | `references`, context `event`, EXTRACTED |
| event, callback, method pointer | `references`, INFERRED |
| document that names a unit's symbol | `references`, INFERRED |
| library unit or class outside the index | one stub node with `external` |

Local variables, parameters, constants and global variables are never exported. Links of the same kind between the same two
nodes are one link; `weight` counts the places and `source_location` is the first one. `dl_confidence` is the index's own word
and `dl_qname` the full name of the target.

* `--level unit` keeps files only and adds up the calls between them.
* `--root <dir>` sets the folder the paths are relative to. Default: the version-control root above the project file, else the
  project folder. A file outside keeps its full path, and a warning counts those files.
* `--name <substr>` keeps the links that touch a path or full name containing the text.
* `--with-report` also writes `GRAPH_REPORT.md` beside the output file: the text of `drag-lint report`.

The file is large: drag-lint itself (739 files) gives 67 MB at symbol level and 4.5 MB at unit level. That does not fit into
the context of an AI model. Let it read `GRAPH_REPORT.md` first, cut a part with `--name`, or use the MCP server instead.

The same sources give the same bytes: nothing in the file depends on the time of the run.

## Rationale notes: on in every format (2.1)

Comments that open with NOTE, WHY, RATIONALE, IMPORTANT, HACK, WARNING, TODO, FIXME or BUG (in capitals, or followed by `:` or
`(`, with text after them) are drawn as **note nodes** next to the code they explain, in `graphify` (node `file_type`
`rationale`, link `rationale_for`, EXTRACTED), `json` (`rationale_nodes`, `rationale_edges`), `dot`, `mermaid` and `html`.
`--rationale none` leaves them out; `--rationale-max <n>` keeps at most n (default 300). Secret-looking tokens in the note text are masked (`***`); `--no-rationale-mask` or the setting `rationaleMask: false` keeps
them, and `DL:UNMASK` inside one comment keeps that comment as written. What exactly makes a comment a note, and which symbol
it hangs on: [Graph Rationale Nodes](Graph-Rationale-Nodes.md).
## Documents outside the index: `--with-docs`

The text layer above covers only what the index read: the `.md`, config, SQL and PDF files beside the project file. `--with-docs <dir|file|glob>` (with `--format json`, `html`, `graphify` or `cypher`) reads more documents at export time -- a `docs` tree elsewhere, a wiki checkout -- and links them to the units **and symbols** they name. Nothing is stored in the index.

* Read: `.md`, `.markdown`, `.txt`, `.sql`, `.ini`, `.json` and `.pdf`, in path order; a folder is searched with its subfolders, a glob (`docs\*.md`) in its folder and the subfolders. Other files, files over 4 MiB and files with a NUL byte are not read and are counted (`skipped_files`). Fenced code blocks are not read.
* Nodes: one `document` per file, one `section` per Markdown heading (graphify: sections only at `--level symbol`).
* A name links only when the index declares exactly one entity of that name (the overloads of one routine count as one): an exact qualified name (`MyUnit.TWidget.Run`, also in plain prose) links `certain` (graphify EXTRACTED); the only match of a backticked bare or partly qualified name (`TWidget`, `TWidget.Run()`) links `inferred` (graphify INFERRED). A backticked name with several candidates makes no link and is counted (`dropped_ambiguous`, names in `doc_dropped`); one nothing declares is counted as `unknown`. A dotted word in prose that is not a qualified name (`README.md`, `e.g.`) is ignored.
* `.sql`, `.ini` and `.json` files have no backticks: every bare identifier (or dotted chain) is a mention and links `inferred` only when the index declares exactly one entity of that name, so a table or routine named in a `.sql` file links to its symbol. A bare word with several candidates or none is skipped silently (not counted). No sections, no fenced-block rule. A `.pdf` is one `document` node with the file name and its `/Title` (plain ASCII only); its text is never read and it links nothing.
* html: the page gets a list of the documents, sections and their links (section `dl-docs`) beside the text layer; the JSON data block carries the same `doc_*` members as `--format json`.
* json: `doc_nodes`, `doc_links` (from, to = the declaring file, unit, qname, kind, name, confidence, line, weight), `doc_counts`, `doc_dropped`. graphify: `document` nodes, `contains` document -> section, `references` (context `mentions`) node -> symbol, and `drag_lint.doc_links` counts in the header. stderr gets one summary line.
* `dot`, `mermaid`, `graphml` and `obsidian`, and a path that does not exist, end with exit code 2 and write no file.

```text
drag-lint graph --db app.sqlite --format graphify --with-docs ..\docs --output graph.json
```

## A graph database: `--format cypher`
Writes the graphify graph as Cypher text instead of JSON, for Neo4j or FalkorDB. It takes the options of `--format graphify` (`--level`, `--root`, `--members`, `--name`, `--with-docs`) except `--with-report`. One statement per line: a `MERGE` for every node (label Unit for a file, Class for a type, Routine, Text for a document or one of its sections, Symbol for anything else) and a `MATCH ... MERGE` for every link (USES, INHERITS, CALLS, MENTIONS, CONTAINS, HAS_METHOD, CASE_OF) with `provenance` (the index's own confidence word), `confidence` (EXTRACTED, INFERRED or AMBIGUOUS) and `weight`. Strings are single-quoted; a quote, a backslash, a line end and every non-ASCII character is escaped. The same index gives the same bytes. There is no driver and no network call: you load the file yourself.

```
drag-lint graph --db app.sqlite --format cypher --level unit --output graph.cypher
cypher-shell -f graph.cypher
```

## A Markdown vault: `--format obsidian`
Writes a folder, not a file: `drag-lint graph --db app.sqlite --format obsidian --output vault`. Every unit that takes part in an edge gets `<Unit>.md` with front matter (`unit`, `folder`, `community`, `fan_in`, `fan_out` and, when it has a community, the tag `community-N`), its unit summary if the source documents it, a `## Uses` list and a `## Used by` list of `[[wikilinks]]`, and a `## Classes` list with their DocInsight summaries. `index.md` links the community notes in `_communities/` and the units that have none. The communities are the ones of `drag-lint communities` (a failed map only drops the tags). The same index gives the same bytes. A folder that already holds files is refused (exit code 2, nothing written); `--force` writes into it beside the old files. `--name` limits the units as for the other formats; `--level`, `--root`, `--members`, `--with-report` and `--with-docs` are refused.

## The community of each unit: `--communities`
`--communities` (with `--format dot`, `json`, `html`, `graphml`, `graphify` or `cypher`) groups the own units by the Louvain method (the pass of `drag-lint communities` and of Project Explorer) and puts the group number on every node. A unit that is in no group gets -1: the project file, an external or document node, a unit that links to nothing.

| Format | Where the number goes |
|---|---|
| `graphify` | the node field `community` (the name graphify's node-link reader uses), on every node |
| `cypher` | the node property `n.community` |
| `json`, `html` | a `nodes` array next to `edges`: `{"id": "<unit>", "community": N}` |
| `graphml` | the `community` key of each node |
| `dot` | one fill colour per community, the label's second line reads `community N`, and a legend row at the bottom |

`--format mermaid` has no place for it and refuses the flag (exit code 2). Without the flag no output changes by a single byte. A symbol node (`--level symbol`) takes the community of the unit it lies in. Units that share a file name in two folders share one number (the groups name members by unit name).

```
drag-lint graph --db app.sqlite --format dot --communities --output graph.dot
```
## One interactive page: `--format html --interactive`
`drag-lint graph --db app.sqlite --format html --interactive --output graph.html` writes ONE self-contained HTML file of the project's own units (the library is left out, as in `report`, `explorer` and `communities`). Open it in any browser; it needs no server, no Graphviz and no network (a Content-Security-Policy of `default-src 'none'` keeps the browser from fetching anything).

* Every unit is a dot, coloured by its Louvain community (the numbers of `drag-lint communities`); each community sits in its own disc, the most linked unit in the middle.
* Type in the search box (or press `/`): the units whose name or path matches are listed; Enter jumps to the first.
* Click a unit: the side panel shows its file, its community, fan-in and fan-out, the units it **uses** and the units that **use** it (each a link), and the `drag-lint` commands to ask next.
* Hover a unit to light up its links (red = it uses, blue = used by). Drag to pan, wheel to zoom, **Fit** to see everything again.
* The legend is a list of check boxes: untick a community to hide it.
* **Open symbols** in the panel (or double-click a unit, or open the file with `#<unit name>` after it in the address) drills into the unit: its classes and interfaces, each one disc with its methods around it, and its other routines in a disc of their own. Lines show which class a method belongs to and which routine calls which inside the unit. Click a symbol for its line, its members, its calls and callers in the unit, the calls **into and from other units** (each a link that opens that unit), and the `drag-lint` commands for it. **Back** (or Esc) returns to the project view where you left it. A unit with fewer than two symbols opens as a list, without a drawing.

Scope and size:

| Flag | What it does |
|---|---|
| `--node-limit N` | default 400. Above it the page shows one node per community instead of one per unit, with a notice that says so; the panel of a community gives the command that opens its units. When even the communities are above the limit the run stops (exit code 2) and says to scope it. |
| `--community <id>` | only the units of one community (their links to other communities are left out). |
| `--name <part of a path>` | the units whose path below the project folder, or name, contains the text, plus the units they link to. With `--community` it only filters that community. |
| `--symbol-budget <KB>` | default 8192. The symbol drill-down data of all units together may take this much; each unit's data is its own element, parsed only when the unit is opened. A unit whose data no longer fits gets none (later, smaller units still do), and the page and the run say how many and which flag to raise. `0` = no drill-down. Only unit-level pages carry it (a community-level page has no units to open). |

Measured on two real project indexes (page size, and the time from opening the file to the first drawing in headless Edge):

| Index | Units | Links | Page | First drawing |
|---|---|---|---|---|
| drag-lint itself, default (community level, above 400) | 827 | 3862 | 11 KB | 37 ms |
| drag-lint itself, `--node-limit 100000` (unit level) | 827 | 3862 | 200 KB | 34 ms |
| a 234-unit VCL application | 234 | 2010 | 58 KB | 37 ms |

With the symbol drill-down (2.2, default budget), same machine:

| Index | Units | Symbols | Page | Largest unit | First drawing | Page opened at the largest unit (`#<unit>`) |
|---|---|---|---|---|---|---|
| drag-lint itself, `--node-limit 100000` | 827 | 23,100 | 4.7 MB (detail 4.3 MB) | 535 symbols, 159 KB | 72 ms (35 ms with `--symbol-budget 0`) | 72 ms |
| a 234-unit VCL application | 234 | 11,086 | 1.9 MB (detail 1.8 MB) | 2,106 symbols, 252 KB | 35 ms (31 ms with `--symbol-budget 0`) | 41 ms |

The drill-down costs about 190 bytes per symbol. The default budget of 8192 KB holds about 43,000 symbols; a project above it gets the drill-down for the units that fit and a notice for the rest, so scope it with `--community` or `--name`, or raise the budget. The first drawing grows only with the bytes the browser has to read past (about 8 ms per MB): the data of a unit is parsed when it is opened, not when the page loads.

The page grows by about 200 bytes per unit (most of it the path) and 12 per link, on top of 10 KB of script and style. The limit of 400 is for reading, not for speed: above a few hundred dots the labels overlap and a community view says more.

The same index and flags give the same bytes: the layout is computed by drag-lint (no random start), not by the browser.

```
drag-lint graph --db app.sqlite --format html --interactive --output graph.html
drag-lint graph --db app.sqlite --format html --interactive --community 3 --output community-3.html
drag-lint graph --db app.sqlite --format html --interactive --symbol-budget 0 --output small.html
```r

## Reaching it in the IDE
drag-lint > Generate & Export > Export Graph (DOT)...
drag-lint > Generate & Export > Interactive Graph...

**Interactive Graph...** writes the clickable page (`graph --format html --interactive`) beside the project's index as `<project>.graph.html` and shows it in the drag-lint Chart window (the default browser when that window is not available). It is written again when the index or the engine is newer. In VS Code the command **drag-lint: Open Interactive Graph** does the same; in the DL Console a graph run with `--interactive --output <file>` opens the file it wrote.

## What it needs
An index IS required. The project's DB lives at
`<project folder>\_D-RAG\<project file>.sqlite`; run
`drag-lint resolve-dbs --project <X.dproj>` if unsure.

## Example
Illustrative only:
```
drag-lint graph --db C:\Projects\MyApp\_D-RAG\MyApp.sqlite --format dot --name TCustomerOrder --output order.dot
```
This would write a DOT graph rooted around `TCustomerOrder` to `order.dot`.

See [Graphs in drag-lint](Graphs-in-drag-lint) for every graph surface on one page, and for how `graph --format obsidian` differs from `export obsidian`.
