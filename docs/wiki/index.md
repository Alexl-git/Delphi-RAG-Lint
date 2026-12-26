# index

`drag-lint index` parses Delphi sources and writes the index database that every query and lint verb reads. It takes a project (`--project`), a folder, every section of the manifest (`--all`) or the RAD Studio library paths, and a later run re-parses only the changed files.

```
drag-lint index --project <file.dproj> --db <file.sqlite>
drag-lint index --all
```

## When to use it
Run it once for a new project, and again after editing or building, before you query or lint.

## Main options
--project indexes the compile closure of a .dproj; --db names the database; --all builds the manifest sections; --rebuild starts from an empty database; --recompile (the default) re-parses only files whose content changed; --resolve-only re-derives call edges from the stored parses; --watch keeps indexing changes.

## Pitfalls
- Do not index a folder into a project database: it widens the database. Use `--project`.
- An index of a project is only as complete as its .dproj / .dpr file list.
