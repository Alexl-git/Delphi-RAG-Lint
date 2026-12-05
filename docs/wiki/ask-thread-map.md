# ask: thread-map

**What runs on a thread, and what it touches.** Every thread entry of a project on the left -- the `Execute` of each TThread descendant and each lambda handed to `TTask.Run` / `TParallel.For` / `TThread.CreateAnonymousThread` -- and, on the right, what that code reaches over its calls: UI objects, global variables and dependency-injection resolves. A UI object touched off the main thread is red; a global two threads write is orange. One of the diagram questions of the `ask` verb -- see [Diagrams and Charts](Diagrams-and-Charts).

## Asking it

Answered in-process by the engine (`drag-lint ask`) (see [Charts and the IDE](Charts-and-the-IDE)).

```
drag-lint ask thread-map --target project --db <project.sqlite>
drag-lint ask thread-map --target TImportWorker --db <project.sqlite>
```

* `--target project` draws every entry; any other text keeps the entries whose name contains it.
* `--depth N` bounds the call hops followed from each entry (default 4); `--cap N` the entries drawn (default 30; the entries with the most touches win).
* Every row (entry, touch, target, mode, via, hops, path, line), drawn or not, is written to `thread_map.csv` beside the diagram.

## You select

Nothing, or a part of an entry name.

## The chart shows

* Left: one box per thread entry, captioned with what starts it (`TThread`, `TTask.Run`, ...).
* Right, in three groups:
  * **UI** -- a form, frame or control class whose objects the thread code reads or writes (a variable or field of that type, a member of that class, `Application`, `Screen`): red;
  * **marshals** -- a called routine that itself names `Synchronize`, `Queue` or `ForceQueue`: yellow, not walked further (it is taken to hand its UI work to the main thread);
  * **globals** -- unit-level variables, orange when two or more entries touch one and one of them writes, yellow when they only read it, grey when one entry does;
  * **DI** -- `Resolve<I>` sites, with the lifetime the container registers I with: orange for a singleton (one instance shared by every thread), green for singleton-per-thread, grey otherwise.
* Each edge says read or write and, when the touch is in a called routine, which one and how many hops away (dashed = read).

Boxes click through to the entry and to the declaration of what is touched.

## It stands on

Facts already in the index: class heritage (TThread descent), the call references and their resolved `call_edges`, the symbols the references bind to (variable, field, property; their declared type and owner), the `di-resolve` references and `di_bindings`. The span of an anonymous method is read from the source (from the `procedure` inside the start call to its matching `end`). Nothing new is extracted.

## Read it carefully

* The thread set is the one `ui-access-in-thread-typed` uses. A routine passed to `Synchronize` / `Queue` is not thread code and is not walked; a lambda started some other way (a thread pool of your own) is not found.
* UI is decided by the project's ancestry: a control class declared only in the library (a bare `TLabel` field of a non-UI class) is not recognised; a field of a form is.
* Calls the index could not resolve end the walk, so a touch behind a virtual or interface call can be missing. `ui-access-in-thread-transitive` and `ui-access-in-thread-typed` (lint) follow more.
* A `threadvar` is drawn as a global; check its declaration before reading orange as a race.
