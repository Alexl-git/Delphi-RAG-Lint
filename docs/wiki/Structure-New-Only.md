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

A circular-unit finding is recorded for every unit of the cycle (since 1.70), although the lint-all report names the
cycle once. A baseline written by an older version holds only the cycle's first unit: write it again.

Since 1.72 the file works in every checkout of the project, so it can be committed; a file written before 1.72 still
works in the folder it was written for. See [finding-fingerprints](finding-fingerprints).

When the file does not exist the root reads `Diagnostics (9, no baseline)` and
every finding is shown.

## Limits

* For the file in the active editor tab the line text is read from the EDITOR BUFFER (since 1.59), so an
  edited, unsaved line is judged by what it says now: edit a baselined line and its finding reads as new at
  once. The baseline itself holds the text as it was SAVED when it was written. A file that is not the active
  tab is read from disk, as the CLI reads it.
* There is no setting for another baseline path yet; the file name is fixed.
