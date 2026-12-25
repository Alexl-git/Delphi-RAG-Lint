# info

Prints engine self-info: version, build date, license (MIT), tree-sitter
details, and capabilities. Reach for it to check which build of drag-lint
you are running, or to script a version check.

## Running it from the CLI

```
drag-lint info [--json] [--db <file.sqlite>]...
```

Read-only.

With `--json --db <index>` (repeatable) it adds an `indexes` array: per index,
its `indexer_fingerprint` / `resolver_fingerprint`, the booleans
`indexer_stale` / `resolver_stale` / `indexer_newer` / `resolver_newer`, a
`verdict` and a `remedy`. The verdict is one of `current`, `resolve-owed`
(re-resolve: seconds to minutes), `reparse-owed` (every file is parsed again:
seconds for a small project, up to an hour for a platform library),
`index-newer` (the
index was built or resolved by a NEWER engine than this one -- reads work, but
`index` with this engine is refused because a writer never downgrades an index;
the remedy is to use a newer engine), `missing` or `unreadable`. Versions are
compared semantically (`1.10.0` is newer than `1.9.0`); an absent stamp is
stale, never newer.

`files` (2.8) is the number of files in the index, also those that are gone from
disk; about four are parsed again in a second.

Each `indexes` entry also carries `grammar_dlls_stored` (the size and SHA-256
prefix of the tree-sitter runtime, Delphi and DFM DLLs the index was last
fully parsed with; empty for an index that never recorded it),
`grammar_dlls_loaded` (this engine's) and `grammar_dlls_differ`. A difference
does NOT change the verdict (the parse is not invalidated automatically): the
text form prints a `grammar: DIFFERS` block and the remedy is
`index --rebuild`. An incremental run never relabels an index as parsed with
the new DLLs; only a `--rebuild` or an indexer-fingerprint change does.

### Unfinished index runs (2.6)

An index run marks its database when it starts and removes the mark when it has
finished. A run that is stopped (`stop-now`), crashes or is killed leaves the
mark, and the database says so instead of looking complete:

* `info`: verdict `incomplete`, plus a line such as `INCOMPLETE: the index run
  started 2026-12-24 08:41:02 UTC did not finish (at least 640 of 1000 file(s)
  were done)`. `--json` adds `incomplete` (true / false) and
  `incomplete_reason`. The remedy is the command that was interrupted.
* `query`, `lint`, `lint-all` and the other reading verbs print the same as a
  `NOTE:` on stderr; the MCP server puts it before its answer; the language
  server sends it as a warning, which the Delphi plugin shows in its messages.

The count is a lower bound: it is written about once a second. A run that had
read every file but was still linking them (uses, calls) says that instead.

The same command, run to its end, clears the mark; so does any run over the
whole database (a project, a manifest section, `--rebuild`). A run over one file
or another folder does not. While a run is still writing the database, nothing
is reported. An index built before 2.6 has no mark and is never reported.

## Reaching it in the IDE

CLI+internal: the plugin calls this internally from
`StartBackgroundSelfInfoFetch (DragLint.Plugin.About.pas)` (the About dialog). There is no menu item
for it beyond that internal call site.

## What it needs

No index required -- `info` reports on the engine binary itself, not on any
indexed project.

## Example

Illustrative:

```
drag-lint info --json
```

This would print the engine's version, build date, and capabilities as JSON.
