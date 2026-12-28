# callgraph

Prints an N-deep resolved call tree for a symbol, in either direction.
Reach for it to see who calls a routine or what a routine calls, several
levels deep, from the CLI.

## Running it from the CLI
```
drag-lint callgraph --qname <X> [--direction callers|callees] [--depth N] --db PATH [--json]
```
`--qname <X>` is the symbol to root the tree on. `--direction` selects
`callers` or `callees` (which one is the default is not documented in the
usage line). `--depth N` bounds how deep the tree walks; the tree is
cycle-guarded. `--json` emits machine-readable output.

## Address edges and --calls-only (1.68)
A routine that is only ASSIGNED or PASSED (`R.OnPage := HandlePage`, `R.Attach(HandlePage)`, `@Proc`) is an
address edge (GitHub #24). The tree walks it by default in both directions; `--calls-only` leaves it out,
so the tree shows what actually runs when the routine runs.

## Calls under a condition (2.11)
A call that runs only under a condition is marked: `CONDITIONAL only when FVerbose` behind the routine, `only_when` in the
JSON (also in the answer of the MCP tool `call_tree`). A routine that is called at several places has a mark only when none of
the calls always runs. When the source changed after it was indexed, the call says `CONDITION NOT READ: uStockStore.pas changed after it was
indexed` (JSON `condition_not_read`).

```
uStockStore.TStockStore.HandleTableLoad
  uStockCache.AnswerFromCache
  uStockStore.TStockStore.WriteAudit CONDITIONAL only when FVerbose, and 1 more, at uStockStore.pas:68
```

## Reaching it in the IDE
In the IDE choose drag-lint > Uses & Dependencies > Call Tree (callers or callees, N-deep)... with the caret on a routine.

## What it needs
An index IS required. The project's DB lives at
`<project folder>\_D-RAG\<project file>.sqlite`; run
`drag-lint resolve-dbs --project <X.dproj>` if unsure.

## Example
Illustrative only:
```
drag-lint callgraph --qname CustomerOrder.TCustomerOrder.Total --direction callers --depth 3 --db C:\Projects\MyApp\_D-RAG\MyApp.sqlite --json
```
This would print the 3-deep tree of everything that (transitively) calls
`Total`.
