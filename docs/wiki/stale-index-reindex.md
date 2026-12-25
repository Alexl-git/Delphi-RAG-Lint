# Stale index: lint refreshes it first (2.4)

A lint run reads the index for everything that is not in the file text: who calls a routine, which units a
unit uses, which types a name has. When a unit was saved after the index was built, those answers describe the
code as it WAS. Up to 2.3, `lint` and `lint-all` said so in one stderr note
(`note: N of M indexed file(s) changed since this index was built`) and linted the old answers anyway.

Since 2.4 they refresh the index first.

## What happens

Before `lint` or `lint-all` reads a **project index** (one built with `index --project`), it compares the stamps
of the indexed files with the files on disk. When at least one file changed:

1. It says so on stderr **before** it starts (since 2.8), so a long wait has a reason and a way out:
   ```
   drag-lint: notice: stale-index -- 1 of 214 indexed file(s) had changed since the index was built; reindexing now, before linting (index --project "C:\App\App.dproj" --db "C:\App\_D-RAG\App.sqlite"). --no-reindex lints the index as it is.
   ```
2. It runs an incremental `drag-lint index --project <P> --db <db>` in a child engine (only the changed files are
   parsed again). `<P>` is the `--project` you passed, else the project the index was built from.
3. It prints the result on stderr:

   ```
   drag-lint: notice: stale-index -- 1 of 214 indexed file(s) had changed since the index was built; reindexed incrementally before linting (index --project "C:\App\App.dproj" --db "C:\App\_D-RAG\App.sqlite", 3120 ms). --no-reindex lints the index as it is.
   ```

4. It lints. The findings describe the code as it is now.

With `--notices-file <path>`, the notices file carries the same fact as a notice row (kind `notice`; it is never in the `--json` findings array, and takes no part in
`--fail-on`, the baseline or the exit code):

```json
{ "rule": "stale-index", "kind": "notice", "severity": "info", "file_path": "C:\\App\\_D-RAG\\App.sqlite",
  "message": "stale-index -- 1 of 214 indexed file(s) had changed ...", "reindexed": true,
  "changed": 1, "checked": 214, "project": "C:\\App\\App.dproj", "reason": "", "reindex_ms": 3120 }
```

## When it takes minutes

If an engine with an older **extractor** built the index, the refresh cannot stop at the changed files: every file is
read again, once. The first line then says `Extractor 2.6.0 built this index and this engine has 2.7.0, so every file is
read again: this can take minutes.`, and the result line says `reindexed completely`. On a large project run
`drag-lint index --project` yourself after an upgrade: lint waits at most 10 minutes for its refresh and then lints the
index as it is.

## When it does NOT reindex

The index is only reported, never written, when:

| Case | `reason` in the notice |
|---|---|
| `--no-reindex` was passed | `--no-reindex` |
| no project file is known (no `--project`, and the index names no single project source on this machine) | `no project file is known for this index; pass --project <file.dproj>` |
| the index file is read-only (a frozen copy) | `the index file is read-only` |
| the index file cannot be opened for writing | `the index file cannot be opened for writing: ...` |
| the incremental index failed (for example another run holds the index) | `the incremental index failed, see the line above` |

In each case the notice says `NOT reindexed (<reason>): findings may describe the code as it was.`, the 2.3 stale
note is printed as before, and the run lints the index as it is.

A library or folder index is never refreshed by lint (a library walk takes far longer than a lint). An up-to-date
index is never touched: no notice, no child engine, the same run time as before. A `lint --fix` run handles a
stale file itself and is not refreshed.

## `--no-reindex`

Pass it when the index must stay exactly as it is:

* measurements and A/B runs over frozen index copies (a writable copy would otherwise be refreshed against the
  live tree, and the run would measure a different index);
* CI that indexes in its own step and must not write the index again.

```
drag-lint lint-all --db C:\copies\App.sqlite --json --no-reindex
```

## Read-only paths only report

The MCP server's `lint` tool and the LSP lint in-process over the index they hold open; they never refresh it.
Call `reindex` (MCP) or `drag-lint index --project` yourself when they say the index is stale.
