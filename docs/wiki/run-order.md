# run-order

Shows what a program runs before `Application.Run`, and what it runs after `Application.Run` returns.

A crash at the start or at the end of a program is hard to find: the code that fails stands in no
method you call. It is an `initialization` section, a class destructor or a finalization, and the
compiler decides their order. `run-order` writes this order down, step by step, with the place of each
step in the source.

It needs no index. It reads the source files and changes nothing.

## Running it

```
drag-lint run-order start|end --project <x.dproj|x.dpr> [--platform win32|win64] [--config <name>]
                    [--define A;B] [--own] [--json | --html] [--output <file>]
```

| Argument | Meaning |
|---|---|
| `start` | everything before `Application.Run` |
| `end` | everything after it returns, to the end of the process |
| `--project <file>` | the program. A `.dpr` needs no `.dproj` |
| `--platform`, `--config` | the build whose conditional code counts. Without them, the ones the project has as active |
| `--define A;B` | more conditional symbols. Name those that your build script passes to the compiler. EurekaLog and other libraries come compiled with symbols of their own; name them too if their uses clauses depend on them |
| `--own` | leaves out the steps of library units. The numbers stay, so you see where the gaps are |
| `--json` | the steps as JSON, schema `run-order/1` |
| `--html` | two pages, see below. Needs `--output` |
| `--output <file>` | writes to a file instead of the screen |

Exit code 0 = written, 1 = the output cannot be written, 2 = wrong usage or no such program,
3 = unknown flag.

## The pages

```
drag-lint run-order end --project App.dproj --html --output end.html
```

writes `end.html` (Program end) and `end-start.html` (Program start). Each links to the other, and has
three views: the steps as a graph, as a chart over the units, and as text. Every unit, class and line
is a link that opens the source in RAD Studio, or in VS Code if you choose that at the top.
In RAD Studio, **drag-lint > Reports > Program start** and **Program end** show them for the active project.
In the console program of drag-lint the same pages are the chart questions **Project: Program start**
and **Project: Program end**.

The text form writes each place as `file(line)`.

## What the steps are

At the start: the units in the order of their initialization, each with its class constructors first,
then its `initialization` section; then the main block up to `Application.Run`.

At the end:

1. the rest of the main block after `Application.Run`
2. exit procedures (`AddExitProc`, `ExitProc`), the last one registered first
3. the units, the last one initialized first. In each unit: the `finalization` section, then its
   variables of managed types, then its class destructors, in the reverse order of the constructors
4. the memory manager, as the last statement of the unit `System`
5. what Windows does: all other threads stop where they are, then the DLLs are told

Below each step stands what it calls, creates and frees. A call to a routine of the program is followed
one level.

A step with `?` is not certain. The compiler puts a class constructor or destructor into the program
only when the program uses the class.

## The marks

Marks are the places to look at first. They are no proof of a fault.

| Mark | Meaning |
|---|---|
| `used-after-finalization` | a step calls into a unit that was finalized before, and the call uses a variable that this unit has freed. A test with `Assigned` in front of it is respected |
| `thread-not-waited-for` | a thread is created, and its unit neither frees it nor waits for it. It can still run while the units are finalized |
| `hook-not-removed` | a unit sets a hook, an error procedure or a memory manager and never puts the old one back. The code of a program stays loaded, so this hurts only when the hook uses something that is gone |

## What it does not know

- A unit without source keeps its place in the order. Its content is not known, and the report says so.
- Packages and DLLs that the program loads at run time are not followed.
- `Halt` in the middle of the program goes straight to the exit procedures.
- An exception in an initialization ends the start there. Only the units that were initialized are
  finalized then.
- A library unit is read from its source. If the compiled unit was built with other symbols, its uses
  clause can differ; name the symbols with `--define`.
- A package or a DLL project is refused: only a program has a start and an end of its own.

See also [finalization-after-dependency](finalization-after-dependency.md), the rule for one frequent
fault of this kind, and [happens-before](happens-before.md).
