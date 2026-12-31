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
                    [--define A;B] [--depth N] [--own] [--json | --html] [--output <file>]
```

| Argument | Meaning |
|---|---|
| `start` | everything before `Application.Run` |
| `end` | everything after it returns, to the end of the process |
| `--project <file>` | the program. A `.dpr` needs no `.dproj` |
| `--platform`, `--config` | the build whose conditional code counts. Without them, the ones the project has as active |
| `--define A;B` | more conditional symbols. Name those that your build script passes to the compiler. EurekaLog and other libraries come compiled with symbols of their own; name them too if their uses clauses depend on them |
| `--depth N` | how many calls deep the content of a step is followed, 1 to 10. Without it 3 |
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

Below each step stands what it calls, creates and frees. A call to a routine whose source is found is
followed, three calls deep or as deep as `--depth` says. What the called routine does stands below the
call, further to the right.

```
  42  uChain: initialization  C:\App\uChain.pas(61)
        calls One  C:\App\uChain.pas(62)
            calls Two  C:\App\uChain.pas(36)
                calls Three  C:\App\uChain.pas(32)
                    calls Four  C:\App\uChain.pas(27)  [not followed: deeper than --depth]
```

The report says what it did not follow:

| In the text | In JSON (`not_followed`) | Why |
|---|---|---|
| `[not followed: deeper than --depth]` | `depth` | the routine lies deeper than `--depth`. The limits at the end name these routines; `below-depth` has all of them |
| `[listed above]` | `listed-before` | the same step has listed the routine already, or the routine calls itself |
| `[not followed: called inside Delphi's own code]` | `delphi-source` | what the RTL and the VCL do inside is followed only one call |
| no remark at the call, a number in the limits | `no-source` | a method called through an object, whose class is not known, a routine of Windows, or a unit without source |
| `.. and 5 more action(s)` | `left_out` at the call, `left-out` in `not_followed` | a called routine with more than 12 actions is cut |

The destructor that a `Free` runs is not followed.

A step with `?` is not certain. The compiler puts a class constructor or destructor into the program
only when the program uses the class.

`SysInit` starts before `System` and ends after it, on Win32 and Win64. A map file names `System` first: that
is the order of the code in the file, not the order of the run.

The compiler links `System.Variants` without a word in a uses clause. It starts before the first unit
that works with a variant. When the units only name the type, for a parameter or a field that nobody
touches, it starts last.
## The marks

A mark is a **warning** or a **note**, and the report lists and counts them apart.

- **Warning**: the source shows that something is used which a finalization frees. Look here first.
- **Note**: a thread or hook is still there at the end, and no harm is shown. Either its routine uses no
  unit variable that a finalization frees, or the source of the routine was not found. The note says which.

In the graph and the chart a warning has a red frame and a note a dashed one. In JSON each mark has
`"severity": "warning"` or `"note"`. Neither is a proof: whether the routine really runs that late is
not known.

| Mark | Meaning |
|---|---|
| `used-after-finalization` | a step calls into a unit that was finalized before, and the call uses a variable that this unit has freed. A test with `Assigned` in front of it is respected |
| `thread-not-waited-for` | a thread is started and nobody waits for it, or somebody waits with a time limit and then lets it go. It can still run while the units are finalized. A warning when its `Execute` uses a freed variable. A task of the thread pool is marked at the finalization of `System.Threading`, where the pool waits for it. The mark finds what the rule [thread-not-waited-for](thread-not-waited-for.md) finds, in the units of the project |
| `hook-not-removed` | a unit sets a hook, an error procedure or a memory manager, and nothing found in the whole program takes it back. A warning when the hooked routine uses a freed variable |

Delphi's own units are not asked: `System.SysUtils` clears its error procedures only in its own finalization,
nearly the last one.

A hook that another unit takes back is not marked, also when that unit does it through the parameter of
the routine that set it (`Install(False)`). If the hooked routine uses a freed variable and the hook is
taken back in another unit, a note names both places, because the moment is not known. The same is true
when another unit only sets the hook to `nil`, whoever has set it.

## What it does not know

- A unit without source keeps its place in the order. Its content is not known, and the report says so.
- The marks look at unit variables, as deep as `--depth` says. A class variable, a variable reached
  through another object and a deeper call are not seen.
- A unit that gets a variant from another unit and never names the type itself is not known to need
  `System.Variants` before it.
- Packages and DLLs that the program loads at run time are not followed.
- `Halt` in the middle of the program goes straight to the exit procedures.
- An exception in an initialization ends the start there. Only the units that were initialized are
  finalized then.
- A library unit is read from its source. If the compiled unit was built with other symbols, its uses
  clause can differ; name the symbols with `--define`.
- A package or a DLL project is refused: only a program has a start and an end of its own.

An AI client asks the same through the MCP tool `run_order` (`side`, `project`, `platform`, `config`,
`define`, `depth`, `own`); it returns the JSON form.

See also [finalization-after-dependency](finalization-after-dependency.md), the rule for one frequent
fault of this kind, and [happens-before](happens-before.md).
