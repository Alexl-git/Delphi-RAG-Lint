# serve

Starts the MCP (Model Context Protocol) stdio server, for AI clients such as
Claude or Cursor to query a drag-lint index.

`serve` is DIFFERENT from `lsp`: `lsp` is the LSP stdio server that the IDE
plugin itself starts, and nothing in the IDE uses `serve`. If you are wiring
drag-lint into an AI assistant, this is the verb; if you are wiring it into
the RAD Studio IDE, it is `lsp` instead.

## Running it from the CLI

```
drag-lint serve --db <file.sqlite>
```

## Which databases it serves (1.51)

Every database it is given is opened: repeated `--db` as given, or with no
`--db` the project's own index plus every library section of the platform.
Other projects' indexes in the manifest are not served (stderr says how many),
and the served list is printed on stderr. `find_symbol` searches all of them,
project first; the declaration tools (`get_symbol_doc`, `get_surface`,
`get_slice`, `get_context_bundle`) answer from the first database that declares
the name; the call-graph tools stay on the first database.

## Tools that do more than read

The server's tools open the index read-only and answer questions, except these three:

| Tool | What it does |
|---|---|
| `rename_symbol` | Changes source files unless `dry_run` is true. The default is false. A write needs `project` and passes the compile gate; what it cannot prove it refuses. |
| `reindex` | Writes the index of one project (an incremental run), never a source file. With `dry_run` it writes nothing. |
| `run_compile_check` | Starts a compiler on a unit or a project. With `db` it also stores the messages in that index, and the answer says `stored`: true, or false and why. Without `db` nothing is stored. |

The refactoring tools whose description begins with PLAN ONLY return their edits and write nothing. If your client asks before it
calls a tool, let it ask for these three.

## A file another program holds

From 2.7 a tool waits up to half a second for a locked file. `lint`, `run_ast_checks`, `search_text` and the
`find_` tools then answer without it and name it in the answer: a row or the member `unreadable_files` in a JSON
answer, a last line in a text answer. A tool that needs the file (`rename_symbol`, for example) answers `isError`
with the path and the reason. The next call reads the file again.

## Reaching it in the IDE

No IDE surface -- this is a CLI-only feature.

## What it needs

An index IS required. The project's DB lives at
`<project folder>\_D-RAG\<project file>.sqlite`; run
`drag-lint resolve-dbs --project <X.dproj>` if unsure.

## Example

Illustrative only:

```
drag-lint serve --db C:\Projects\MyApp\_D-RAG\MyApp.sqlite
```

This would start the MCP stdio server over `MyApp`'s index, for an AI client
to connect to.
