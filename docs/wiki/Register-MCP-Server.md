# Register the MCP Server

**Adds drag-lint's MCP server (`drag-lint serve`) to Claude Code, VS Code and Cursor in one command**, so an AI client can query the index without hand-editing JSON. The installer runs it with `--all` as an optional task; the verb is `drag-lint mcp-config`.

## Running it

```
drag-lint mcp-config --all --dry-run        (print the change, write nothing)
drag-lint mcp-config --claude-code --db C:\Projects\MyApp\_D-RAG\MyApp.sqlite
drag-lint mcp-config --all --remove
```

## Targets

* `--claude-code` -- user scope, the top-level `mcpServers` of `~\.claude.json`, by file edit (the verb never runs the `claude` CLI).
* `--vscode` -- `servers` in `%APPDATA%\Code\User\mcp.json`.
* `--cursor` -- `mcpServers` in `~\.cursor\mcp.json` (same entry as VS Code, no `env`); counts as installed with a `~\.cursor` folder or an existing `mcp.json`.
* `--all` -- all three; a client that is not installed is skipped. Claude Code counts as installed with a `~\.claude` folder, an existing `CLAUDE_CONFIG_DIR` or an existing `.claude.json` (with `--home-dir` the variable is not read: the given folder wins); VS Code with `%APPDATA%\Code\User`.

## What it writes

`{ "type": "stdio", "command": "<engine>", "args": ["serve", "--db", "<index>"] }` (Claude Code adds `"env": {}`). Without `--db` the args are `["serve"]` and the engine picks the index from its manifest when the client starts it. `serve` answers from ONE index, so register one entry per index with `--name`. The engine defaults to the running `drag-lint.exe`; `--engine <exe>` overrides it.

## Tools that do more than read

The server's tools open the index read-only and answer questions, except these three:

| Tool | What it does |
|---|---|
| `rename_symbol` | Changes source files unless `dry_run` is true. The default is false. A write needs `project` and passes the compile gate; what it cannot prove it refuses. |
| `reindex` | Writes the index of one project (an incremental run), never a source file. With `dry_run` it writes nothing. |
| `run_compile_check` | Starts a compiler on a unit or a project. With `db` it also stores the messages in that index, and the answer says `stored`: true, or false and why. Without `db` nothing is stored. |

The refactoring tools whose description begins with PLAN ONLY return their edits and write nothing. If your client asks before it
calls a tool, let it ask for these three.

## Safe on a real config

* `--dry-run` writes nothing.
* A real write backs the file up to `<file>.bak-<stamp>`, merges (other servers and keys untouched) and is idempotent: a second run says "unchanged" and writes nothing.
* `--remove` deletes only its own entry; an entry by that name whose command is not `drag-lint.exe` is refused, never touched.
* Keys you added to the entry, an `env` included, survive an update; every `env` and `headers` VALUE prints as `***` (the keys stay).
* Malformed JSON, or JSON with comments a rewrite would drop, is refused with nothing written (the entry to paste by hand is printed). JSON is written UTF-8 without BOM.

## Related

[serve](serve) -- the MCP server itself. [init](init-verb) -- registers, indexes and runs `mcp-config --all` for a project in one command. Tests: `tests\autotest\run_mcp_config_verb.ps1` (scratch copies; it asserts the real config files are unchanged).
