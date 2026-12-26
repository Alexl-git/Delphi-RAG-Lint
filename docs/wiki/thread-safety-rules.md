# Thread safety rules (2.1)

Six lint rules about code that runs on a worker thread, and two about locks. `shared-database-component-in-thread` and the three rules added in 2.1 later (`task-synchronize-deadlock`,
`field-written-under-read-lock`, `threadvar-set-in-initialization`) are OFF by default, the others are ON. All need a project index
(`--db`): types and class ancestry come from it. Without an index they report nothing. There is no automatic fix.

```
drag-lint lint <unit.pas> --db <project.sqlite> --rule com-in-thread-without-coinitialize
drag-lint lint-all --db <project.sqlite> --library-db <library.sqlite> --enable shared-database-component-in-thread
```

| rule | category | severity | default | CWE |
|---|---|---|---|---|
| `thread-execute-called-directly` | concurrency | warning | ON | CWE-572 |
| `com-in-thread-without-coinitialize` | concurrency | warning | ON | CWE-665 |
| `shared-database-component-in-thread` | concurrency | warning | OFF | CWE-362 |
| `object-freed-while-task-runs` | concurrency | warning | ON | CWE-416 |
| `lock-taken-twice` | bug-patterns | error | ON | CWE-764 |
| `task-synchronize-deadlock` | concurrency | warning | OFF | CWE-833 |
| `field-written-under-read-lock` | bug-patterns | error | OFF | CWE-362 |
| `threadvar-set-in-initialization` | concurrency | warning | OFF | CWE-665 |

## What counts as thread code

* `Execute` of a class that descends from `TThread`;
* an anonymous method passed to `TThread.CreateAnonymousThread`, `TTask.Run` / `Create` / `Future` or `TParallel.For`;
* every routine of the same unit that this code calls by name or through `Self`, up to eight calls deep.

Code inside a further anonymous method (`Synchronize`, `Queue`) is not thread code. Calls into other units are not followed.

## thread-execute-called-directly

`Worker.Execute` runs the thread's code on the calling thread. No thread starts, and the caller waits until the work is done.

```pascal
Worker := TWorker.Create(True);
Worker.Execute;                 // reported: call Worker.Start
```

Not reported: `inherited Execute`, a call through `Self`, a variable declared as `TThread` itself, an `Execute` with arguments, and `Execute` of a class that is no thread.

## com-in-thread-without-coinitialize

COM is initialised per thread. Code that creates a COM object on a thread that never called `CoInitialize` fails with
"CoInitialize has not been called". The usual mistake is the call in the thread's constructor, which runs on the creating thread.

```pascal
procedure TReport.Execute;
begin
  Excel := CreateOleObject('Excel.Application');   // reported
```

Creating means: `CreateOleObject`, `GetActiveOleObject`, `CreateComObject`, `CoCreateInstance`, `CoGetClassObject`, the
`CoXxx.Create` of an imported type library, an ADO component, and `TXMLDocument` / `LoadXMLDocument` as long as the project
does not choose another DOM vendor. One finding per thread body.

Not reported: when the body calls `CoInitialize`, `CoInitializeEx` or `OleInitialize`, names a routine or class of the project
that does, or its class descends from such a class; a task when the project sets `InitializeCOM` of a thread pool.

## shared-database-component-in-thread

A connection and all its datasets can serve one thread at a time. Thread code that uses the connection or a query of the
global data module races with the main thread.

```pascal
procedure TLoader.Execute;
begin
  Query := TFDQuery.Create(nil);
  Query.Connection := MainData.Connection;   // reported: the thread needs its own connection
```

Reported for a `TCustomConnection` or `TDataSet` descendant of a data module, form or frame that a unit-level variable holds,
once per component and routine.

Not reported: a routine on a path that takes a lock; a module the thread code creates itself; reading `Params`,
`ConnectionDefName` and similar settings; `Assigned` and comparisons; components reached through `Self`, because a form that
only starts the query and waits for it is a valid design.

## object-freed-while-task-runs

A routine starts a task that uses a local object, then frees the object without waiting for the task.

```pascal
List := TStringList.Create;
try
  TTask.Run(procedure begin Fill(List); end);
finally
  List.Free;                                  // reported: the task may not even have started
end;
```

Not reported: when something between the start and the `Free` waits or may wait (a name with `wait` in it, `Value`, `Sleep`,
`CheckSynchronize`, ..) or uses the task variable for more than `Start`; a `Free` in an `except` part or in another branch;
a thread or task that is not started in the routine.

## lock-taken-twice

`TSpinLock` and `TLightweightMREW` are not re-entrant. A thread that takes one again while it holds it waits for itself for
ever. The second acquire can be in the same routine or in a method of the same class it calls.

```pascal
FLock.BeginRead;
try
  if FItem = nil then
    FLock.BeginWrite;                         // reported: BeginWrite waits for this thread's own read lock
```

Not reported: two read locks, the `Try..` calls, a method that takes the lock only under a condition, and the re-entrant locks
(`TCriticalSection`, `TMonitor`, `TMREWSync`).

## task-synchronize-deadlock

A form or frame method starts a task, or a `TParallel.For`, and waits for it while the task's code calls `TThread.Synchronize`.
`Synchronize` waits for the main thread, and the main thread waits for the task: the program hangs. The RTL's own comment on
`TThreadPool.Interactive` (default `False`) describes this.

```pascal
Task := TTask.Run(procedure begin TThread.Synchronize(nil, ShowProgress); end);
Task.Wait;                                    // reported
```

A wait is `Wait` without a time limit (or with `INFINITE`), `Value` of a future, `TTask.WaitForAll` / `WaitForAny` that names the
task, a `.Wait` straight on the start, and every `TParallel.For`. The `Synchronize` call may also be in a routine of the unit the
task calls.

Not reported: `TThread.Queue`; a wait with a time limit; a method of a class that is no form or frame, or one that thread code of
the unit also calls; a project with a unit that uses `System.Threading` and names `Interactive` (a pool set to pump synchronised calls while it waits).

## field-written-under-read-lock

A field of the class written between `BeginRead` and `EndRead`. Every reader holds the same read lock, so two readers write the
field at the same time.

```pascal
FLock.BeginRead;
try
  Inc(FHits);                                 // reported: take the write lock
```

A write is an assignment, `Inc`, `Dec`, `Include` or `Exclude` of a field, also through `Self`, and an assignment to an element
of a field (`FMap[Key] := Value`, the usual cache bug). Not reported: locals, a write after
the routine has taken the write lock as well, method calls on a field (`FList.Add` cannot be told from a read).

## threadvar-set-in-initialization

A `threadvar` that gets its value only in the unit's `initialization` section while a routine of the unit reads it.
Initialization runs on the main thread, so every other thread reads the default value (nil, 0, '').

```pascal
threadvar
  GLog: TStringList;
...
initialization
  GLog := TStringList.Create;                 // reported
```

Not reported: a threadvar that any routine, or another unit of the project, also assigns or passes to a routine (lazy creation
per thread); one that no routine reads.
## Measured

`lint-all` on index copies (library index attached): a large client and a large server project, a data loader, drag-lint itself,
the Delphi samples, a middleware library, an internet component library, a data access
library and parts of the Delphi run-time source, about 7,000 indexed files.
After one correction (the run-time library's own thread start routine was reported at first) there are no findings. So there is no
false alarm, and also no real defect to give a true share for.

To check that the silence is real, 176 units of real thread code were changed in scratch copies: `Start` to `Execute` (17 calls
reported) and a read lock released with a second acquire (both reported). The unchanged units gave nothing.

The three later rules had no finding in the four projects either and are OFF until real code shows them right.
`shared-database-component-in-thread` is OFF by default because the code cannot show whether a thread is the only user of a data
module, as it can be in a service.

## Limits

Only what one unit shows is judged. A thread body that calls into another unit is followed up to that call. A wait in a
called routine is recognised only by its name.

See also: [Lock misuse rules](lock-misuse-rules), [main-thread-deadlock](main-thread-deadlock), and `ui-access-in-thread`, `wait-while-holding-lock`,
`thread-use-after-free-on-terminate`, `waitfor-synchronize-deadlock` in [Features](Features).