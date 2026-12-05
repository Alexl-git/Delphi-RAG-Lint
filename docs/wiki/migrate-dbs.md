# migrate-dbs

Moves project index databases into each project's own `_D-RAG` folder,
matching the current index layout: a project's DB lives at
`<project folder>\_D-RAG\<project file base name>.sqlite`. Only the
per-platform library indexes stay in a shared folder. Reach for it after an
index layout change, or to fix DBs stranded in an old shared location.

## Running it from the CLI

```
drag-lint migrate-dbs [--config <drag-lint.json>] [--apply]
```

Without `--apply` this is a dry run -- it reports what it would move
without moving anything.

Since 1.67 it also RENAMES a platform library index that still has its legacy
name, `library-<Platform>.sqlite`, to the compiler-labelled name the manifest
now uses, `library-<Platform>-D13.sqlite` (dry run: one line
`Library[Win64]  <old> -> <new>`). A rename, never a copy or a delete: the
fingerprint is unchanged, so nothing is re-parsed. Until it runs, readers use the
legacy file and `resolve-dbs` prints a NOTE naming this command. See
[conditional-index](conditional-index.md).

## Reaching it in the IDE
In the IDE choose drag-lint > Index & Maintenance > Migrate Index DBs to _D-RAG...

## What it needs

No index required -- `migrate-dbs` operates on the index FILES themselves
(moving them), not on their content, so there is nothing to query first.

## Example

Illustrative:

```
drag-lint migrate-dbs --apply
```

This would move every project's index database into that project's own
`_D-RAG` folder.
