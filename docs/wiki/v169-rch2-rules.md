# SetLength uninitialised read and thread global write rules (1.69)

Two lint rules from the 2026-12 rule-source research (candidates #31 and #33), shipped as a narrow first cut. Both are
OFF by default and both need a project index: #31 reads the DECLARED type of a local from it, #33 asks it whether a
class descends from `TThread` and which unit variables the unit declares. A lint without `--db` reports neither.
Candidate #32 (`taint-ssrf`) shipped separately in 1.69 and is not part of this page.

```
drag-lint lint <unit.pas> --db <project.sqlite> --enable setlength-uninitialized-read --rule setlength-uninitialized-read
drag-lint lint <unit.pas> --db <project.sqlite> --enable thread-writes-global-unlocked --rule thread-writes-global-unlocked
drag-lint lint-all --db <project.sqlite> --enable setlength-uninitialized-read,thread-writes-global-unlocked
```

| rule | category | severity | default | fix | CWE |
|---|---|---|---|---|---|
| `setlength-uninitialized-read` | bug-patterns | warning | OFF | no | CWE-908 |
| `thread-writes-global-unlocked` | bug-patterns | warning | OFF | no | CWE-362 |

## setlength-uninitialized-read

`SetLength` on a string keeps the old characters and adds new ones that the RTL does NOT clear (it writes only the
terminating #0), so reading the string before every new character is written reads heap garbage.

```pascal
function Padded(N: Integer): string;
var
  S: string;
begin
  SetLength(S, N);
  Result := S;      // reported: S holds N uninitialised characters
end;
```

What it covers: a LOCAL variable the index declares `string`, `UnicodeString`, `AnsiString` (with or without a code
page), `RawByteString`, `UTF8String` or `WideString`; the `SetLength(S, N)` is the first use of S in the routine body;
and the next statement of the SAME statement list that mentions S reads it whole: `X := S` or `Exit(S)`.

Silent on purpose: a dynamic array (the RTL's `DynArraySetLength` zero-fills every new element), a short string, a
parameter, field, unit variable or `Result` (they may already hold characters), a length written as `0`, a routine
with a nested routine or an anonymous method (either could fill S), a `with` or `goto` between the two statements, a
local used before the `SetLength`, and a read in any other shape: an argument (`Foo(S)` may be a `var` parameter that
fills it), a concatenation, `PChar(S)`, a read nested in an `if` or a loop.

## thread-writes-global-unlocked

A unit-level variable written by thread code with no lock: the main thread and every other thread read and write it at
the same time.

```pascal
procedure Helper;
begin
  GDone := True;       // reported: TWorker.Execute -> Helper
end;

procedure TWorker.Execute;
begin
  GStatus := 'running';  // reported
  Helper;
  Synchronize(procedure begin GStatus := 'sync' end);  // silent: runs on the main thread
end;
```

Thread code is `TX.Execute` of a class the index proves descends from `TThread`, and every routine of the same unit it
reaches, up to 8 calls deep. Since 2.9 the path goes through every form of a call:

* a bare name, `Self.Name`, `TClass.Name`, `Obj.Name` when the unit declares the class of `Obj`, and `inherited`, with or
  without parentheses;
* a function without parentheses in a condition (`if not Ready then`), in an expression, or assigned to a variable of its type;
* a nested routine, and a method of an ancestor declared in the unit;
* a virtual method: the override of the thread class, and of each descendant in the unit that has no `Execute` of its own.

Not followed: an overloaded name, a virtual method of another object, and a method that is only named
(`Report(OnDone)`, `Handler:= Ready` with a method pointer). A write is `G := ..` or the first argument of `SetLength`, `Delete`, `Include`,
`Exclude`. The variable must be a unit-level `var` of the same unit the index lists (not a `threadvar`, not a class var).
The message prints the call path.

Silent on purpose: `Inc` / `Dec` / `G := G + e` (that is `thread-unsafe-increment`), a write inside an anonymous method
(`Synchronize` / `Queue` / task bodies), under `with`, or of a name a local, a parameter or a member of the class or of an
ancestor hides; a write and a
call between a lock (`Enter`, `Acquire`, `Lock`, `LockList`, `BeginWrite`, `TryEnter`, `EnterCriticalSection`, ..) and the
last release of the same lock in the routine; a method passed by name to `Synchronize`; a class whose `TThread` ancestry
the index cannot prove; a write that a signal hands over (below). A lock the routine takes later, or has given back, guards nothing: that write is reported.

### Write, then signal

```pascal
procedure TWorker.Execute;
begin
  GAnswer := 42;
  GReady.SetEvent;
end;

procedure ShowAnswer;
begin
  GReady.WaitFor(INFINITE);
  Writeln(GAnswer);      // right: the value is there
end;

procedure TMain.TimerTick(Sender: TObject);
begin
  if GAnswer > 0 then ..  // wrong: polls without the event, so the write in Execute is reported
end;
```

Silent when the routine writes the variable, then signals, and every reader in the project waits for that signal first. Signals:
`SetEvent`, `ReleaseSemaphore`, `PostMessage` (the reader is the `message` method of that constant), `Queue`, `ForceQueue`,
`Synchronize`. A wait counts with `INFINITE`, or in a condition that tests for `wrSignaled` / `WAIT_OBJECT_0`. Still reported: a reader
that waits for another event, a write in a loop of that routine or after the signal, and a variable nobody reads. Not seen: a
routine the thread calls again before the reader took the value.

Not seen (first cut): `TTask` / anonymous-thread bodies, routines of other units, writes through a pointer or a
`var` parameter, a variable of another unit.

## Measured

lint-all on DB copies, both rules enabled (1.69 RC-H-2; with and without the platform library index):

| project | setlength-uninitialized-read | thread-writes-global-unlocked |
|---|---|---|
| drag-lint | 0 | 1 (plausible) |
| a large client/server app, client | 0 | 0 |

The drag-lint hit is `GShutdownSeen` in `DRagLint.LSP.Proxy`: the pump thread sets it
(`TPumpThread.Execute -> PumpFramed -> DrainFramed`) and the main thread reads and resets it with no lock or barrier.

Measured again for 2.9 on 23 code bases: 4 findings, all read: a shutdown flag written two calls below `Execute` (new; it is set before an event, but both readers poll it), a flag of a
freeze watcher (two places) and an address that a thread hands over. Each is written with no lock; three of them are single
aligned values that work on x86 today.
