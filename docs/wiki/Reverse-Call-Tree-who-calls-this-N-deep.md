# Reverse Call Tree (who calls this, N-deep)

Builds the tree of callers of a chosen symbol, transitively, to a chosen
depth. Reach for it to see how far a change to one routine could ripple
backward through its callers.

## Running it from the CLI
```
drag-lint reverse-calltree --qname <X> [--direction callers|callees] [--depth N] [--format text|json|dot|mermaid] [--json] --db PATH [--db ...]
```
Default direction is `callers` (who calls X); `--direction callees` instead
shows what X calls. `--depth` bounds the tree; `--format` selects text, json,
dot, or mermaid output. The command is cycle-guarded.

## Calls that run only sometimes (2.11)
A call that stands in an `if`, in a `case` arm or behind an early `Exit` is marked:
```
uCache.ReadValue
  uStore.TStore.Load [uStore.pas:75] CONDITIONAL only when not (AnswerFromCache(pPayload))
```
Going up (`callers`) each line is one call and has its own condition. Going down (`callees`) a routine is one line for all
its calls, so it is marked only if every call has a condition. A call in a source that changed after
it was indexed says `CONDITION NOT READ: <file> changed after it was indexed` (JSON `condition_not_read`). `--json` has `only_when` at such a node; `dot` and
`mermaid` write the condition on the line.

## Address edges and --calls-only (1.68)
A site that only ASSIGNS or PASSES the routine (`R.OnPage := HandlePage`) is an address edge (GitHub #24):
the tree lists it as a caller by default; `reverse-calltree --calls-only` keeps real calls only.

## Reaching it in the IDE
drag-lint > Uses & Dependencies > Reverse Call Tree (who calls this, N-deep)...

## What it needs
An index IS required -- `reverse-calltree` reads the project's index
database. The project's DB lives at `<project folder>\_D-RAG\<project file>.sqlite`; run `drag-lint resolve-dbs --project <X.dproj>` if you are
unsure which one.

## Example
Illustrative only:
```
drag-lint reverse-calltree --qname CustomerOrder.TCustomerOrder.Total --db C:\Projects\MyApp\_D-RAG\MyApp.sqlite --depth 2
```
This would show, up to 2 levels deep, who calls the `Total` member of
`TCustomerOrder`.
