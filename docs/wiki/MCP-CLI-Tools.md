# MCP tools that answer like the command line

Eight MCP tools are a command-line verb offered to an AI client: the same options, the same JSON.
They cover the questions an assistant otherwise answers by searching source files or, worse, by
opening the index file. The index file's layout changes between versions; the tools and the command
line are the supported ways to read it.

| Tool | Question | Arguments (required in bold) | Command line |
|---|---|---|---|
| `find_unit` | Which unit do I add to `uses` for X? | **`name`**, **`in`**, `place` | `find-unit` |
| `search_text` | Where does this message, caption or SQL text come from? | **`text`**, `any_order`, `substring`, `source`, `kind`, `place`, `limit` | `query --text` |
| `outline` | What does this file contain? | **`in`**, `kind`, `no_locals`, `limit` | `outline` |
| `get_unit_usage` | Who uses unit U? What does this file use of it? | **`unit`**, `in`, `limit` | `query unit-usage` |
| `find_callees` | What does X call? | **`qname`** or **`name`**, `calls_only`, `limit` | `find-callees` |
| `index_status` | Is the index up to date? | none | `info` |
| `reindex` | Bring the index up to date | **`project`**, `dry_run` | `index --project` |
| `datamodule_split_plan` | How would this data module split into smaller ones? (plan only, 2.2) | **`name`**, `threshold` (a string, 0 to 1) | `datamodule split --plan` |

Every tool also takes `db`, the index to ask instead of the served one. `find_unit` with `db` still asks
the served library indexes, because the unit that declares a symbol is often a library unit.

## The answer
The first text item is the verb's JSON (for `reindex`, the end of the run's log). A second item, when
present, is what the verb says beside its answer: files changed since the index was built, the symbol's
unit is already used, rows were left out.

* An array holds at most `limit` rows (default 100, at most 500) and about 100,000 characters.
* Nothing found is an empty array, with the reason in the second item.
* A missing, unknown or wrongly typed argument is refused with error `-32602` and the reason. A value may
  not contain a double quote.

## Reading and writing
Seven of the tools only read; `datamodule_split_plan` proposes a split and writes nothing. `find_unit` returns the edit and never applies it. `reindex` writes the index
and never a source file. It runs only when called, parses only the files that changed, and refuses:

* an index that belongs to another project, or that is not a project index;
* an index that does not exist yet or needs a full rebuild, which can take long: the answer names the
  command to run instead.

Typical use: `index_status` says `files-changed`, call `reindex` with the `.dproj`, ask again.

## Which read verb has which tool

| Verb | Tool |
|---|---|
| `query --name`, `query --qname` | `find_symbol` |
| `query find-callers` | `find_callers` |
| `usages` | `find_usages` |
| `query find --doc-tag`, `--no-docs` | `find_by_doc_tag`, `find_undocumented` |
| `hover` (the doc part) | `get_symbol_doc` |
| `impact`, `call-path`, `implementors`, `wiring`, `surface`, `slice`, `context`, `typeat` | `get_impact`, `shortest_path`, `get_implementors`, `get_wiring`, `get_surface`, `get_slice`, `get_context_bundle`, `get_type_at_position` |
| `exception-facts`, `check-init` | `get_exception_facts`, `check_init` |
| `lint <path>`, `check-ast` | `lint`, `run_ast_checks` |
| `find-unit`, `query --text`, `outline`, `query unit-usage`, `find-callees`, `info` | the tools of this page |
| `query --name-like`, `--concept`, `ancestors`, `descendants`, `type-usage`, `regions`, `ask`, `callgraph`, `reverse-calltree`, `cycles`, `uses-audit`, `find-deadcode`, `lint-all`, `explain`, `rules`, `schema`, `sql`, `resolve-dbs` and the report verbs | command line only |

## Related
[Register the MCP server](Register-MCP-Server), [MCP get_neighbors](MCP-Get-Neighbors), [MCP shortest_path](MCP-Shortest-Path).
