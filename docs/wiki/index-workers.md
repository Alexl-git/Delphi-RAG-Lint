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
* N is capped to the logical processors minus 2. The default is 1 (the old path, unchanged).
* The 32-bit engine takes at most 8 workers (2.16): each thread needs 64 MB of addresses for its stack, and with 30 of
  them the run ended with `Thread creation error`.
* N is also limited by the free memory (2.20): 2048 MB stay free, and each worker counts as 128 MB. One worker always runs.
  When fewer workers run than you asked for, stderr says how many, and why:

```text
NOTE: index: --workers 999: 30 used: this computer has 32 logical processors, 2 stay free
```

* A value that is no whole number from 1 ends the run with exit code 2 before anything is indexed (2.20), also when it comes
  from `DRAGLINT_INDEX_WORKERS`.
* The queue of extracted-but-not-stored files is capped by source size (32 MB of source), so memory
  stays bounded however far the workers run ahead.

## Memory manager

With more than one worker the process runs on the Windows process heap instead of the RTL memory
manager: the RTL manager made the workers wait on each other (a 4-worker walk took as long as one
thread). The switch is decided before the first allocation, from the command line and the
environment, and only when N > 1. It is refused, and the RTL manager kept, when another unit
already replaced the memory manager (EurekaLog, FastMM). In front of the process heap each thread keeps a
stock of small blocks (up to 1 KB) of its own, so that most requests need no lock (2.11). `DRAGLINT_PROFILE=1` prints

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
* The walk is only the first part. The resolve pass that follows is one thread and does not get shorter. Until 2.10 it
  got slower with N > 1; since 2.11 it costs about the same. On our own source a whole index took 480 and 512 s of
  processor time with 4 workers and 460 and 486 s with 1 (two pairs of runs; 534 s with 4 workers before), and
  ended in 60 % of the time on a busy machine. Measure both on your project when much of the run is resolving.
