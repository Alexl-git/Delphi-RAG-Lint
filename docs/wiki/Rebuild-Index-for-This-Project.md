# Rebuild Index for This Project

Walks a project's `.dproj` compile closure and (re)builds its index. Reach
for it after adding or moving units, or when hover, Find Usages, or lint
results feel stale.

## Running it from the CLI
```
drag-lint index --project <file.dproj> [--db <file.sqlite>] [--dry-run] [--watch [--interval N]]
```
`--dry-run` previews without writing; `--watch [--interval N]` keeps
re-indexing on an interval. Mode is chosen per run: `--recompile` (default)
updates the index in place; `--rebuild` first empties it of source, then
walks (implies `--force-reparse`). `--force-reparse` (alias `--no-skip`)
re-parses every walked file even when unchanged. `--prune` forces the
delete-sweep for a single-file walk; `--no-prune` computes and reports what
would be removed without deleting anything.

## Documents beside the project file, and what is masked
Besides the compile closure, a project index holds the documents that lie DIRECTLY beside the project file (no
subfolders): `.md`, and since 1.69 `.sql` (parsed as SQL) and `.ini`, `.json`, `.pdf` (text rows, found by
`query --text` and linked to units by `graph --format json|html`). A folder walk takes none of the text documents.

**Credentials are not stored.** A value of an `.ini` / `.json` / `.pdf` that may be a secret is replaced by `<masked>`
before it is written; its key stays searchable (`Password=<masked>`). The name of the key, its section or its JSON path
decides (password, pwd, secret, token, apiKey, accessKey, privateKey, credential, ConnectionString and the like, any
case or separator), and so does the value under any name: a connection string with a password, `user:password@host`, a
PEM block, a Bearer header, a known token prefix, a long random token. When unsure it masks, so a GUID or a hash is
masked too. Comments of an `.ini` / `.json` are not read. Not recognised: a short plain password under a name
that does not say what it is. `.md`, `.sql`, `.pas` and `.dfm` text is indexed as written: the mask does not cover it.

**Keep a file out** with `--exclude <glob>` (repeatable) or the `exclude` list of the manifest (global or section), matched
against the file name: `drag-lint index --project MyApp.dproj --exclude *.ini --exclude appsettings*.json`. It is dropped
from an index that already holds it, and comes back on the next run without the flag -- use the manifest to keep it out
for good. An exclude never drops a compile-closure unit.

## Reaching it in the IDE
drag-lint > Index & Maintenance > Rebuild Index for This Project

A project that is not registered with drag-lint yet (it is in no manifest) is registered first: a box names the project
and the manifest, and nothing is written before you answer Yes. Since 2.7 a question from drag-lint > Reports about a
unit that no index covers offers the same step; ask the question again when the index is built.

## What it needs
The `--db` flag is optional -- drag-lint auto-resolves the project's index
when omitted. An index must still exist.

## Example
Illustrative only:
```
drag-lint index --project C:\Projects\MyApp\MyApp.dproj --db C:\Projects\MyApp\_D-RAG\MyApp.sqlite
```
This would re-index `MyApp`'s compile closure in place (default recompile
mode).
