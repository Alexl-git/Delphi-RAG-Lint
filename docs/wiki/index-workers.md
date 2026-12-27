# Index on several extraction threads (`--workers N`)

Since 2.1. Any `index` run (folder walk, `--project`, `--all`, the dictionary build) accepts
`--workers N`, or the environment variable `DRAGLINT_INDEX_WORKERS`.

```
drag-lint index <folder> --db <file.sqlite> --workers 4
drag-lint index --project <App.dproj> --db <file.sqlite> --workers 4
drag-lint index --all --only <Section> --workers 6
```

## What it does

* N worker threads parse each file and extract its rows (symbols, refs, facts).
* One writer, on the main thread, admits files in walk order and stores each one in that same
  order. Ids and rows are therefore those of a one-thread run: the DLTester area `v210parwalk`
  compares every table and every column at 1, 4, 6 and 8 workers, with random delays that make the
  workers finish out of order.
* N is capped to the logical processors minus 2. Without a number an `index` run takes 4 (since
  2.10); `--workers 1` is the one-thread path. Each child of `index --all --jobs N` takes 1, because the
  sections already share the processors.
* The queue of extracted-but-not-stored files is capped by source size (32 MB of source), so memory
  stays bounded however far the workers run ahead.

## Memory manager

With more than one worker the process runs on the Windows process heap instead of the RTL memory
manager: the RTL manager made the workers wait on each other (a 4-worker walk took as long as one
thread). The switch is decided before the first allocation, from the command line and the
environment, and only when N > 1. It is refused, and the RTL manager kept, when another unit
already replaced the memory manager (EurekaLog, FastMM). `DRAGLINT_PROFILE=1` prints

```
INDEX WORKERS: 4, memory manager: process heap
```

(`rtl` with one worker; `replaced` when another unit owns the memory manager).

## When a file fails

A file whose extraction raises on a worker is skipped with exactly the line a one-thread walk
prints for it (`  SKIP <file>: <class>: <message>`); the other files are stored. Where a
one-thread run would stop (an `index --all` section, the dictionary build), the worker failure
stops it the same way.

## Pitfalls

* `DRAGLINT_INDEX_WORKERS` set in the environment applies to every drag-lint process started from
  it, so each of them runs on the process heap.
* The walk is writer-bound from about 4 workers: more workers do not make it faster.
