# call-path

Finds the shortest resolved call path from one symbol to another. Reach for
it to answer "does A ever reach B, and how" without manually walking a call
tree.

## Running it from the CLI
```
drag-lint call-path --from <A> --to <B> [--max-depth N] --db PATH [--json]
```
`--from <A>` and `--to <B>` are qualified symbol names. `--max-depth N`
bounds the search. Exit code 1 means no path was found. `--json` emits
machine-readable output.

A unit's sections are nodes too: `--from MyUnit.initialization` or
`--from MyUnit.finalization` walks the calls those sections make.

## Calls that run only sometimes (2.11)
A call that stands in an `if`, in a `case` arm or behind an early `Exit` gets a line under the path:
```
uStore.TStore.Load -> uCache.AnswerFromCache -> uCache.RefillCache
  CONDITIONAL uCache.AnswerFromCache -> uCache.RefillCache @uCache.pas:50 -- only when not (GCache = nil)
```
The nearest condition is quoted; `and 2 more, at Unit.pas:12, ...` gives the places of the others, three at most. When a routine calls the
next one at several places, the line appears only if every place has a condition. A step from an interface method to its
implementation is no call and has none. `--json` has the list `conditional` with `from`, `to`, `at` and `only_when`;
it is empty when every call always runs. `--uses` has no such lines.

A condition is read from the source. When the file changed after it was indexed, the line says so instead of leaving the call without a mark:
`CONDITION NOT READ A -> B @uCache.pas:50 -- uCache.pas changed after it was indexed`. In the JSON, `condition_not_read` stands in the place
of `only_when`. Reindex and ask again.

## Run-time links: --run-time (2.8)
`--run-time` counts window messages, timers, events, and what a form, a thread or a dataset runs as steps too, and prints
each such step below the path (JSON: `links`). See [flow](flow); `flow --to B` alone shows everything that starts B. Not with `--calls-only`. Without it the answer is the one it
always was.

## Address edges and --calls-only (1.68)
A routine whose ADDRESS is taken -- assigned to an event (`R.OnPage := HandlePage`), passed as an
argument (`R.Attach(HandlePage)`) or `@Proc` -- is an address edge in the index (GitHub #24). call-path
walks it by default, so "does A reach B" includes a handler A wires up. `--calls-only` walks real calls
only: then the same question exits 1 when the only route is a wiring.

## Unit-level: why does A depend on B (--uses, 2.1)
```
drag-lint call-path --from <UnitA> --to <UnitB> --uses [--max-depth N] --db PATH [--json]
```
With `--uses`, `--from` and `--to` name two UNITS (a unit name or file name, case-insensitive) and the answer is the
shortest chain of `uses` entries from A to B, one line per hop:
`ChainA -> ChainB  (interface, <file>:6)`. At equal length an interface entry is tried before an implementation one, so
the chain shown is the one that also shapes the compile order. `--json` gives `{found, hops: [{from, to, section, file, line}]}`.
Exit 1 = no chain within `--max-depth` (default 20); exit 2 = a unit that is not in the index (a library unit is not an
endpoint of a project DB).
## Reaching it in the IDE
In the IDE choose drag-lint > Uses & Dependencies > Call Path Between Two Routines... with the caret on the first routine.

## What it needs
An index IS required. The project's DB lives at
`<project folder>\_D-RAG\<project file>.sqlite`; run
`drag-lint resolve-dbs --project <X.dproj>` if unsure.

## Example
Illustrative only:
```
drag-lint call-path --from TfrmMain.btnSaveClick --to CustomerOrder.TCustomerOrder.Total --db C:\Projects\MyApp\_D-RAG\MyApp.sqlite --json
```
This would report the shortest resolved call chain from the button handler
down to `Total`, or exit 1 if no such chain exists.
