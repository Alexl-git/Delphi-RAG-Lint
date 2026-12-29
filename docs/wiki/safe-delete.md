# safe-delete

Deletes a symbol if and only if it has zero references in the index. Reach
for it to remove dead code with a guarantee against breaking a live caller.

## Running it from the CLI

```
drag-lint safe-delete --name <QName> [--json] [--apply|--no-backup] --db <db>
```

`--apply --json` writes and answers with one `drag-lint/apply-result/1` document: `applied`, `edits`, `files`, or `applied: false` with the reason in `refused` and exit code 1 or 2 ([JSON output](JSON-Output.md)). Without `--apply`, `--json` lists the edits. (2.12)

`--name` is the qualified symbol name to delete. `--db` is required (not
bracketed in the usage line). Without `--apply` the lines that would be deleted
are shown and nothing is written.

A qualified name that two indexed files declare (two units of one name in two
folders) is refused with both paths, exit code 2, and nothing is written.

A routine of a unit that links an object file (`{$L name.obj}`, `{$LINK name.obj}`) is refused too (2.11): the object
file may call it by its name, and the index does not see that.

A form component whose name stands in a string of the code (`FindComponent('PageOne')`, an array of names) is refused too (2.13), with
the places. See [components named in a string](component-names).

## Reaching it in the IDE
In the IDE choose drag-lint > Refactor > Safe Delete Symbol... with the caret on the symbol to delete.
The dialog opens with the qualified name of the symbol at the caret. Preview shows the lines that would be deleted, or the refusal
with the number of references that remain. Apply stays disabled until the preview matches the name in the box. It never saves
for you: if the target unit has unsaved changes the dialog says so and writes nothing; save it, then Apply. After Apply the editor
reloads the changed file.

## What it needs

An index IS required. The project's DB lives at
`<project folder>\_D-RAG\<project file>.sqlite`; run
`drag-lint resolve-dbs --project <X.dproj>` if unsure.

## Example

Illustrative:

```
drag-lint safe-delete --name Unit1.TMyClass.OldHelper --apply --db C:\Projects\MyApp\_D-RAG\MyApp.sqlite
```

This would delete `TMyClass.OldHelper` only if the index shows zero
references to it.
