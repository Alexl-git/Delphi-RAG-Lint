# Implicit ANSI conversion and inconsistent lock rules (1.69)

Two lint rules from the 2026-12 rule-source research (candidates #27 and #28), shipped as a narrow first cut. Both are
OFF by default and both need a project index: they read the DECLARED types of locals, parameters, fields, unit
variables and routine results from it and infer nothing. A lint without `--db` reports neither.

```
drag-lint lint <unit.pas> --db <project.sqlite> --enable implicit-ansi-string-conversion --rule implicit-ansi-string-conversion
drag-lint lint <unit.pas> --db <project.sqlite> --enable inconsistent-lock-protection --rule inconsistent-lock-protection
drag-lint lint-all --db <project.sqlite> --enable implicit-ansi-string-conversion,inconsistent-lock-protection
```

| rule | category | severity | default | fix | CWE |
|---|---|---|---|---|---|
| `implicit-ansi-string-conversion` | bug-patterns | warning | OFF | no | CWE-176 |
| `inconsistent-lock-protection` | bug-patterns | warning | OFF | no | CWE-362, CWE-667 |

## implicit-ansi-string-conversion

A variable declared `string` / `UnicodeString` assigned to a name declared `AnsiString` (with or without a code page),
`RawByteString`, `ShortString` or `string[N]` -- or passed to a value / `const` parameter declared so. The compiler
converts to the ANSI code page and every character that page lacks becomes `?`; it warns (W1057 / W1058) only in some
of these cases, and many projects hide those warnings.

```pascal
procedure TAnsiHolder.Store(const AText: string);
begin
  FAnsi := AText;          // reported: FAnsi is AnsiString
  TakeAnsi(AText, 1);      // reported: TakeAnsi(const A: RawByteString; ...)
  FAnsi := UTF8Encode(AText); // silent: an explicit conversion
end;
```

What it covers: `X := Y`, an inline `var X: AnsiString := Y`, `Result := Y` in a function declared to return an ANSI
string, and arguments of a routine of the SAME unit. Both sides must be bare identifiers whose type the index declares.

Silent on purpose: an explicit cast `AnsiString(S)` (that is `unicode-to-ansi-cast`, research #18), any expression
other than a bare identifier (`S + '!'`, a function call), a constant or literal, ANSI to `string` (widening loses
nothing), a `var` / `out` parameter (a type mismatch there does not compile), an overloaded call target or a method of
another class, anything inside `with`, a name the index does not type (an alias such as `type TMyAnsi = AnsiString` is
not followed).

## inconsistent-lock-protection

Per class, per unit: a field written inside a lock region in one method and written outside any lock region in
ANOTHER method of the same class. Another thread can see a half-done update, or the unlocked write is lost.

```pascal
procedure TCounter.Add;
begin
  FLock.Enter;
  try
    Inc(FCount);
  finally
    FLock.Leave;
  end;
end;

procedure TCounter.Reset;
begin
  FCount := 0;   // reported: written under FLock in TCounter.Add
end;
```

A lock region runs from `X.Enter` / `X.Acquire` (X declared `TCriticalSection`) to the next `X.Leave` / `X.Release` of
the same X, or from `TMonitor.Enter(O)` to `TMonitor.Exit(O)`, in source order inside one method body (to the end of
the method when it is never left). A write is `F := ..`, `Self.F := ..`, or the first argument of `Inc`, `Dec`,
`Include`, `Exclude`. One finding per (field, method), on the method's first unlocked write; the message names the
method that locks.

A method that is only ever called with the lock held -- every call site of it in the unit (bare or `Self.`) lies
inside a lock region -- is not reported; such caller-held writes also never make a method count as a locked writer.

Not counted: constructors, destructors, `AfterConstruction`, `BeforeDestruction` (the object is not shared yet, or any
more); a local or parameter that hides the field; anything inside `with`; a field of another class.

Not seen (first cut): `TRTLCriticalSection` with `EnterCriticalSection`, `TMultiReadExclusiveWriteSynchronizer`,
`TSpinLock`, `TMonitor.TryEnter`, a lock taken by a caller, writes through a method call (`FList.Add`), a method
implemented in another unit or an include file.

## Measured

lint-all on DB copies, both rules enabled (1.69 RC-H-1):

| project | files | implicit-ansi-string-conversion | inconsistent-lock-protection |
|---|---|---|---|
| drag-lint | 724 | 0 | 2 (1 plausible, 1 false positive) |
| a large client/server app, client | 593 | 0 | 0 |

The false positive is a field only one thread touches that happens to be written under a lock once: the rule cannot see thread confinement. That client had one more (a `*Locked` helper only ever called with the lock held) before the caller-held rule above.
