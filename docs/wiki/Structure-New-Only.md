# New findings only (Structure form)

Shows only the findings of the current unit that the saved lint baseline does
not hold. Reach for it in an old unit with hundreds of accepted findings, when
you want to see what your own change added.

## Reaching it in the IDE

Open the Structure form (drag-lint > Show Structure). Tick **new only** in the
filter row above the tree, beside **regex**. The Diagnostics root then reads
`Diagnostics (2 new of 9)`: 2 rows shown, 9 findings in the unit. Untick it to
see every finding again.

## The baseline it reads

`<project folder>\_D-RAG\lint-baseline.json`, the file the CLI writes:

```
drag-lint lint-all --db <db> --write-baseline <project folder>\_D-RAG\lint-baseline.json
```

The decision is the CLI's own (`--baseline`): a finding is old when the
baseline holds the same rule id, the same file and the same trimmed line text
(occurrence by occurrence). Moving a line keeps it old; editing the line makes
it new.

When the file does not exist the root reads `Diagnostics (9, no baseline)` and
every finding is shown.

## Limits

* The line text is read from the SAVED file, as the CLI reads it: a finding on
  a line you edited but did not save can read as new until you save.
* There is no setting for another baseline path yet; the file name is fixed.
