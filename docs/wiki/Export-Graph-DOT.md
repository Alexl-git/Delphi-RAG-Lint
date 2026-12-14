# Export Graph (DOT)

Uses `graph` to export the indexed call/reference graph in DOT format,
either whole or rooted at a name substring. Reach for it to visualize
dependency structure with Graphviz.

## Running it from the CLI
```
drag-lint graph --db <file.sqlite> [--format dot|mermaid|json|html] [--name <root-substr>] [--output <file>]
```
`--format` selects `dot`, `mermaid`, `json` (`drag-lint.graph/1`: an edges list of from/to/weight) or `html` (one self-contained page). `json` and `html` also carry the **Markdown text nodes** of the index: `text_nodes` (one per heading, paragraph or list item of the `.md` files beside the project file: `id`, `file`, `path`, `line`, `kind` md-heading|md-text, `section`, `text`) and `text_edges` (`from` a node `to` the unit declaring a `` `backticked` `` name it mentions, with that `name`; a name declared in more than one file, or in none, makes no edge). Since 1.69 (GDK-1) the text nodes also cover the **SQL scripts, `.ini` / `.json` configuration files and PDF documents** beside the project file: kinds `ini-section` / `ini-entry` (`key=value`, section = the ini section), `json-value` (`key=value`, section = the dotted key path), `pdf-text` (the text of one content stream, in pieces of at most 1,000 characters; line = the piece number; encrypted PDFs, CID-font text and images give none) and `sql-table` (one node per table a `.sql` script creates). Every edge carries `via`: `name` (a Markdown `backticked` name, or a code-like token of a config / PDF node -- camel case such as TWidget, an underscore or a dotted chain -- declared in exactly one file), `key` (a unit's Pascal string literal equals the ini section / key or json key; a key found in more than 5 units links nowhere) or `table` (a unit's string literal names the .sql table as a whole word; first 20 units by path). A plain word never links. A directory index admits none of these files; only `index --project` does. In `html` the text nodes are DRAWN as well as listed: one note box per node, a dashed line from each note to the unit box it mentions, a legend (note box = Markdown text node, dashed line = mentions by name, box = unit declaring the name) and a "Show text nodes" checkbox, on by default, that hides or shows the whole layer (pure CSS, no script). An index with no Markdown gets neither the layer nor the checkbox. `--name` roots the graph at a
substring match; `--output` writes to a file instead of stdout.

## Reaching it in the IDE
drag-lint > Generate & Export > Export Graph (DOT)...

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
