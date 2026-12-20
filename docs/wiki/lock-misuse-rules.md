# Lock misuse rules (2.1)

Four lint rules find locks that are used in a way that cannot work. Three are ON by default, `lock-empty-region` is
OFF. All need a project index (`--db`): a call counts as a lock call only when the index gives its receiver a lock type. Without an index they report
nothing.

```
drag-lint lint <unit.pas> --db <project.sqlite> --rule lock-release-kind-mismatch
drag-lint lint-all --db <project.sqlite> --library-db <library.sqlite> --enable lock-empty-region --rule lock-empty-region
```

| rule | category | severity | default | fix | CWE |
|---|---|---|---|---|---|
| `lock-release-kind-mismatch` | bug-patterns | error | ON | no | CWE-667, CWE-832 |
| `lock-empty-region` | bug-patterns | warning | OFF | no | CWE-585 |
| `lock-record-copied` | bug-patterns | warning | ON | no | CWE-667 |
| `lock-on-unsuitable-object` | bug-patterns | warning | ON | no | CWE-667 |

There is no automatic fix: in each case only the author knows which of the two calls is the wrong one, or where the
shared lock has to live.

## What counts as a lock

| type | unit |
|---|---|
| `TCriticalSection`, `TSpinLock`, `TLightweightMREW` | System.SyncObjs |
| `TRTLCriticalSection`, also through `EnterCriticalSection` / `LeaveCriticalSection` | Winapi.Windows |
| `TMultiReadExclusiveWriteSynchronizer`, `TMREWSync`, `TSimpleRWSync`, `IReadWriteSync` | System.SysUtils |
| `TMonitor` (`TMonitor.Enter(X)`, `MonitorEnter(X)`) | System |
| `ICriticalSection`, `TInterfacedCriticalSection`, `Lock`, `ReadWriteLock` | Spring (Spring4D) |

An alias of one of these types and a class that descends from one count too. A type of your own project that only has the
same name does not.

## lock-release-kind-mismatch

A read lock given back with the write release of the same lock, or the reverse. The lock that was taken stays held and
the lock's internal state is wrong; the program usually hangs later, in another place.

```pascal
FSync.BeginRead;
try
  Result := FCount;
finally
  FSync.EndWrite;   // reported: a read lock was taken
end;
```

Reported when the release stands in the `finally` of the `try` that directly follows the acquire, or when the routine
takes the lock in one kind only and has more acquires than releases of that kind.

Not reported: a routine that takes both kinds (an upgrade, or a kind chosen by a condition) unless the pair is the
direct one above; a release with no acquire in the same routine; a write release directly behind a read acquire (the
routine downgrades a lock its caller holds).

## lock-empty-region

A lock taken and given back at once, with nothing in between, or with an empty `try` body. It protects nothing: most
often the protected work was moved or deleted.

```pascal
FLock.Enter;        // reported
FLock.Leave;
Inc(FCount);        // this was meant to be inside
```

The rule is OFF by default because the same two calls are also a way to wait for another thread: one side holds the lock
while it prepares something, the other side takes it and gives it back before it goes on. The code cannot tell the two
apart. Write a comment between the two calls, or behind
the first one, and the rule is silent. Also not reported: a destructor (the usual wait for the last user), a pair with
conditional code between the calls, `TryEnter`.

## lock-record-copied

`TRTLCriticalSection`, `TSpinLock`, `TLightweightMREW` and the Spring `Lock` / `ReadWriteLock` are records. An
assignment or a value parameter makes a second lock with its own state, so the two do not exclude each other; a copied
critical section that is in use is corrupt.

```pascal
procedure Work(pLock: TRTLCriticalSection);        // reported: use var
procedure Spin(const pLock: TSpinLock);            // reported: four bytes, so const is a copy as well
FSpin := pOther.FSpin;                             // reported
```

Not reported: `var` / `out` / `[ref]` parameters, `const` parameters of the larger records, a pointer to a lock, a new
value (`TSpinLock.Create(..)`, `Default(..)`, a function result), and a copy of a larger record that has a lock field.

## lock-on-unsuitable-object

A lock on something that cannot protect the data, or that unrelated code can lock too:

* a string or a class reference cast to `TObject` or `Pointer` for `TMonitor`: there is no object there;
* the global `Application` or `Screen`: any code in the program may lock it;
* an object, or a lock record, that the routine created itself and uses for nothing but locking: every call has its own
  lock, so no two threads ever wait for each other.

```pascal
Gate := TObject.Create;
try
  TMonitor.Enter(Gate);       // reported: each call locks its own Gate
```

Not reported: `TMonitor.Enter(Self)`, a lock on a field or a parameter, a local object that is stored, passed on or used
by an anonymous method or a nested routine, and a cast of an untyped pointer.

## Measured

`lint-all` on copies of the indexes: a large client / server program (both projects), a data loader, drag-lint itself and
Spring4D have 0 findings of the four rules. Delphi's own rtl and data sources have 1, from `lock-empty-region`: a thread
that waits for its creator in exactly the way described above. To check that the silence is real, every read release in
the lock code of these projects was changed to a write release in a scratch copy: all 7 changed pairs were reported.

## Limits

Each routine is read on its own; a lock taken in one routine and given back in another is not followed. Lock calls inside
`with` are recognised only when the index proves the receiver. Locks of other libraries are not known.

See also: `lock-taken-twice` in [Thread safety rules](thread-safety-rules), `criticalsection-not-released`, `wait-while-holding-lock`, `lock-order-inversion`,
`inconsistent-lock-protection` in [Features](Features).
