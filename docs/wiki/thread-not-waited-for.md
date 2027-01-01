# thread-not-waited-for

A lint rule, **off by default**: a thread is started, and nobody waits for it before the program ends.

## What can happen

A Delphi program does not wait for its threads. When the main thread leaves the message loop, it
finalizes the units one after the other, gives the memory of the RTL back and calls `ExitProcess`.
Only then does Windows stop the other threads. Until that moment they run:

- a thread that is still at work uses a list, a connection or a log that a finalization has freed
- a thread that was created a moment before takes its first step after the memory manager is gone. That
  is an access violation in `System.ThreadWrapper`, before a single line of your `Execute` has run

Both depend on a few milliseconds, so the crash comes on some machines only, and seldom. The program
has done its work by then; what the user sees is a message after the window is closed, or an exit code
that is not 0.

A task (`TTask.Run`) is different. The thread pool waits for its workers, but only in the finalization
of `System.Threading`, after the units that use it were finalized. The program hangs as long as the task
runs, and the task uses what these units have freed.

## What it reports

| Found | The message says |
|---|---|
| `CloseHandle(BeginThread(...))`, or the handle is not kept | nobody waits for it: its handle is not kept |
| `TPump.Create(False);` as a statement | nobody waits for it: the object is not kept |
| a field or variable that nothing frees or waits for | nothing waits for FPump |
| `if WaitForSingleObject(FPump.Handle, 5000) = WAIT_OBJECT_0 then FPump.Free` | the wait for it in line 40 has a time limit, and then it is let go |
| a class that sets `FreeOnTerminate`, or an object that gets it | it frees itself (FreeOnTerminate), and nothing counts it or waits for it |
| `TThread.CreateAnonymousThread(...).Start` | an anonymous thread frees itself, and nothing counts it or waits for it |
| `TTask.Run(...)` without `Wait` | nothing waits for this task |
| `FWatcher.Free` in a destructor, and the thread calls `WaitForSingleObject(Info.hProcess, INFINITE)` (2.17) | the wait for FWatcher has no time limit, and the thread itself waits for another program without one |

Each message says what to do about its case. In short:

- keep the object, leave `FreeOnTerminate` at False, and `Free` it before the program ends. `Free` of a
  `TThread` calls `Terminate` and waits
- when a thread is blocked in a read, end the read first (`CancelSynchronousIo`, an event, a closed
  pipe) and then wait without a time limit
- with many short threads, count them up before the start and down as the last statement, and wait at
  the end until the count is 0
- keep the `ITask` and call `Wait`
- when the thread waits for another program, let it wait for that program and for an event that `TerminatedSet`
  sets (`WaitForMultipleObjects`). Otherwise your program does not end before the other one does

## What keeps it silent

- `Free`, `FreeAndNil`, `WaitFor`, `WaitForSingleObject(..., INFINITE)` and their relatives, `Wait` and
  `Value` of a task, `TerminateThread`, also inside `with FPump do`
- a wait with a time limit in a loop that ends only when the thread has ended
- the thread sets an event or counts down, and something in the unit waits for that event or counter
- the thread sets a Boolean as its last act, and a loop in the unit goes on until it has that value (2.16):
  `while FBusy do Sleep(10)`, `repeat .. until FCopier.Done`, or `Finished` of the thread object. A loop that
  something else can end too, such as `while FBusy and (Rounds < 100) do`, is a wait with a time limit. A flag
  that is set before the work is done says nothing about the end. When the last act of the thread is the call of a
  routine of the unit, also of another object and under an `if` (`if GReader <> nil then GReader.Run`), the last act
  of that routine counts (since 2.18; before, only when the call was all that the thread did)
- the form stays open while the thread runs (2.16): the routine that starts the thread sets `FBusy := True`, and
  `OnCloseQuery` says `CanClose := not FBusy` or `if FBusy then CanClose := False`
- the thread is handed on: as an argument, into a list, as a result, into another variable, or it gives
  itself to somebody in its constructor. Then other code may wait for it
- the thread is added to an array, `FRuns := FRuns + [Run]` (2.17), and the unit waits for the elements of that
  array, walks through it or hands it on. An array that nobody reads again does not help: the thread is reported
- the thread waits for another program, and the unit has a `TerminateProcess` for it or keeps its handle in a
  variable; or the wait for the thread stands in the routine that starts it, which wants the result
- an anonymous thread or a task that is created and never started

With an index (`--db`) a thread class of another unit is known as one; without it only the classes of the
file itself.

## Running it

```
drag-lint lint-all --db App.sqlite --rule thread-not-waited-for
drag-lint run-order end --project App.dproj
```

The second line shows the same threads in the order of the program end, at the step that stops them, and
says whether the thread uses something that is freed before: see [run-order](run-order.md).

## What it found, and where it is wrong

Read by hand: the 94 different findings in 27 code bases (our own engine, business programs, component
libraries, demos; several of one kind in one file counted once) and 14 more in the test programs of one
library.

| Reading | Findings |
|---|---|
| nobody waits for the thread, as the message says | 92 |
| watchdogs in test programs: the thread sleeps and ends the program when a test hangs. True, and harmless | 12 |
| wrong: the program does wait, by a flag, a status, a signal with a time limit, or a form that stays open | 4 |

That is 85 % worth acting on. No code base alone gives a better figure: most have fewer than 20 findings, and in
the one library with the watchdogs about 60 % are worth acting on. That is why the rule is off by default. In our
own engine it found 8 places, four of them in the three units known from crashes at the end of the program.

Known limits:

- A variable is looked for in the unit that starts the thread. When another unit waits for a public
  field, the rule does not see it and reports the thread.
- A form that cannot be closed while its thread runs, because a Boolean field says so, is as good as a
  wait. The rule does not know that and reports the thread.
- A thread that only sleeps or waits for a handle until Windows stops it does no harm. It is reported.
