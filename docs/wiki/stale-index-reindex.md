# Stale index: lint refreshes it first (2.4)

A lint run reads the index for everything that is not in the file text: who calls a routine, which units a
unit uses, which types a name has. When a unit was saved after the index was built, those answers describe the
code as it WAS. Up to 2.3, `lint` and `lint-all` said so in one stderr note
(`note: N of M indexed file(s) changed since this index was built`) and linted the old answers anyway.

Since 2.4 they refresh the index first.

## What happens

Before `lint` or `lint-all` reads a **project index** (one built with `index --project`), it compares the stamps
of the indexed files with the files on disk. When at least one file changed, or when the last index run did not finish (2.8):

1. It says so on stderr **before** it starts (since 2.8), so a long wait has a reason and a way out:
   ```
   drag-lint: notice: stale-index -- 1 of 214 indexed file(s) had changed since the index was built; reindexing now, before linting (index --project "C:\App\App.dproj" --db "C:\App\_D-RAG\App.sqlite"). --no-reindex lints the index as it is.
   ```
2. It runs an incremental `drag-lint index --project <P> --db <db>` in a child engine (only the changed files are
   parsed again). `<P>` is the `--project` you passed, else the project the index was built from. Since 2.11 the command
   repeats the `--platform`, `--build-config`, `--target-compiler` and `--no-preprocess` the index was built with.
   Before, such an index was read again as a whole for the other build, and once more by your next `index`.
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
read again: this can take minutes.`, and the result line says `reindexed completely`.

The same happens, as it should, when the `.dproj` itself names other defines, another platform or another Delphi version than
at the last index run: each file can then have other active `{$IFDEF}` branches.

Since 2.8:

* **Progress.** While the refresh runs, stderr says about every 10 seconds how far it is:
  ```
  lint-all: 120 of 900 file(s) read, 13% refreshing the index, 40 s so far
  ```
* **No time limit for a full read.** Up to 2.7 lint stopped waiting after 10 minutes. That limit now holds only for a
  refresh of changed files, where 10 minutes mean that something hangs.
* **What is read stays.** The files are stored in groups (256 files or 5 seconds). When the refresh is stopped, the next
  `lint`, `lint-all` or `index --project` goes on with the files that are missing.
* **Stopping lint stops the refresh.** When lint is cancelled or killed, its index run ends with it and no process holds
  the index.
* **An unfinished index is finished first.** After a stop, the changed files may be in the index already while the rest of
  it is old. Lint no longer takes such an index for up to date: the notice says how far the stopped run came, and the
  result line says `that run was finished` (or `reindexed completely`).

To do it once without lint, for example at night after an upgrade: `drag-lint index --project <P> --db <db>`.

## `--reindex-limit <seconds>`

How long the refresh may take: `0` = no limit; without the flag 600, and no limit when every file is read again or a
stopped run is finished. When the time is over, lint works on the index as it is, and the notice says what is left:

```
drag-lint: notice: stale-index -- 1 of 900 indexed file(s) had changed since the index was built; NOT reindexed (stopped after 600 s: 640 of 900 file(s) are read and stay, 260 remain; the next run goes on with the rest): findings may describe the code as it was.
```

The commands of the RAD Studio plugin pass `--reindex-limit 600`, so that no menu item blocks the job queue for longer.
**Lint All** shows the progress in the status bar of the drag-lint window and the notice above in the Messages view.

## The library stays the same

An index built with `--library-db` keeps the name of that library (`schema_meta.external_stores`). The refresh uses it
again when the run names none, or names `none` (that is about what lint reads). Without it every call into the library
would have to be resolved anew by the next `index` run. The same holds for `uses-fix`, `rename`, `convert-apply`, the
language server and the MCP tool `reindex`. An index whose library comes from `libraryResolve` in `drag-lint.json` takes it
from there.

## When it does NOT reindex

The index is only reported, never written, when:

| Case | `reason` in the notice |
|---|---|
| `--no-reindex` was passed | `--no-reindex` |
| no project file is known (no `--project`, and the index names no single project source on this machine) | `no project file is known for this index; pass --project <file.dproj>` |
| no `--library-db` was given, and the library the index was resolved with is gone | `its library <file> does not exist any more; name another one with --library-db` |
| the index file is read-only (a frozen copy) | `the index file is read-only` |
| the index file cannot be opened for writing | `the index file cannot be opened for writing: ...` |
| the incremental index failed (for example another run holds the index) | `the incremental index failed, see the line above` |
| the refresh reached its time limit | `stopped after <n> s: <done> of <all> file(s) are read and stay, <rest> remain; ...` |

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

The MCP server's `lint` tool and the LSP lint in-process over the index they hold open; they never refresh it. When a run that wrote it
did not finish, they say so with the number of files that were done.
Call `reindex` (MCP) or `drag-lint index --project` yourself when they say the index is stale.
