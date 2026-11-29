# Live routine metrics (Structure form)

Shows the length and the cyclomatic complexity of the routine under the caret,
read from the project index. Reach for it when you want to know how long and
how branchy the routine you are editing is, without running a report.

## Reaching it in the IDE

Open the Structure form (drag-lint > Show Structure). The line under the tree
names the routine the caret is in, for example
`TOrders.Post: 42 lines, cyclomatic 7`. Move the caret into another routine and
the line follows; outside any routine it is empty. In a nested routine the
innermost one is named.

## Where the numbers come from

The `metrics` verb's routine rows (`symbol_facts.body_loc` and
`symbol_facts.cyclomatic`), one engine run per file and index state:

```
drag-lint metrics --db <db> --level routine --in <file> --top 0 --json
```

A caret move inside a file already read runs nothing. After a reindex the next
caret move reads the file again.

## Limits

* The numbers are those of the last index of the file, not of the editor
  buffer: unsaved and unindexed edits are not counted until the project is
  reindexed.
* The first caret move in a file shows nothing until the engine answers.
