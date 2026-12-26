# Data-shape rules: records, dictionary keys, guards and exceptions that do not do what they look like

Seven lint rules for code that compiles, usually works, and fails on one value, one platform or one compiler option.
They read the syntax tree; a record or class of another unit is found through the index, so run them with `--db`.

```
drag-lint lint <unit.pas> --db <project.sqlite> --rule record-key-compared-as-bytes
drag-lint lint-all --db <project.sqlite> --rule raw-record-write,owning-record-copied
```

| Rule | Severity | Default | CWE | Fix |
|---|---|---|---|---|
| `full-evaluation-defeats-guard` | warning | **OFF** | CWE-768 | no |
| `exception-as-loop-control` | warning | ON | - | no |
| `record-key-compared-as-bytes` | warning | ON | CWE-1025 | no |
| `mutable-dictionary-key` | warning | **OFF** | - | no |
| `raw-record-write` | warning | ON | CWE-188 | no |
| `owning-record-copied` | warning | **OFF** | CWE-415 | no |
| `hides-rtl-name` | warning | **OFF** | - | no |

None of them has an automatic fix: each one needs a decision about the data.
The rules that are OFF found nothing, or only harmless names, in more than 18,000 source files: switch them on for a code base
that uses `$B+`, records with resources, or classes as keys.

## full-evaluation-defeats-guard

`{$B+}` (`{$BOOLEVAL ON}`) makes the compiler evaluate both sides of every `and` and `or`. In
`if (P <> nil) and (P.X > 0)` the right side then runs with `P = nil`.

Reported guards: `<> nil`, `= nil` with `or`, `Assigned`, `is` before a cast to the same type, a test of a divisor, a test of
an index. Nest the `if` statements or switch `$B` off.

Silent: code behind `{$B-}`, a directive inside `{$IFDEF}` (its state is unknown), and the project option "Complete boolean
evaluation", which is not in the source.

## exception-as-loop-control

Two shapes, only inside a loop:

* `raise` whose own `try..except`, in the same routine and the same pass, catches that class: a jump written as an exception.
  Use `Continue`, `Break` or an `if`.
* `try N:= StrToInt(S); except N:= 0; end;` -- also `StrToFloat`, `StrToDate`, `EncodeDate` and their relatives. Use
  `TryStrToInt` and the like.

Silent: a handler that raises again or calls something (it may log), a handler for another class, and a raise that leaves the loop.

## record-key-compared-as-bytes

`TDictionary<TRec, V>.Create` (also `TObjectDictionary`, `THashSet`) without a comparer compares and hashes a record key byte
by byte:

* a `string`, dynamic array or `Variant` field is only a pointer, so a key with the same text is not found;
* a `ShortString` field includes its unused characters;
* alignment holes between the fields hold whatever was in memory.

Declaring `class operator Equal` and `GetHashCode` in the record does **not** help: the RTL uses them only after the program
assigns `System.TypInfo.GetRecCompareAddrs`. When the project names that variable, such a record is silent. Otherwise pass an
`IEqualityComparer<TRec>` to `Create`.

## mutable-dictionary-key

The key is a class whose `GetHashCode` reads a field that a property writes or a method other than a constructor assigns. After
the change the entry sits under the old hash and is not found again. Silent when only constructors set the field.

## raw-record-write

A call of `Write`, `WriteBuffer`, `BlockWrite`, `FileWrite`, `WriteFile`, `SendBuf` or a named-pipe routine with
`SizeOf(record)` as the byte count (also times a number), where the record

* is not packed and has alignment holes on Win32 **and** Win64: random bytes are written, and the layout depends on `$A`; or
* holds a string, dynamic array, object or pointer: only the address is written.

The size of every field in front of a hole must be known. `packed`, `{$A1}`, records without a hole, and records the project does
not declare are silent.

## owning-record-copied

`B:= A` for two variables of a record type whose own method frees one of its fields (`FreeMem`, `FreeAndNil`, `.Free`,
`CloseHandle` ..). Both variables then hold the same resource and the second release frees it again.

Silent: the record declares `class operator Assign`; the routine later overwrites the source or clears the field of either
variable, which moves the ownership; the source is a call.

## hides-rtl-name

A variable, parameter, constant, type, enum value or plain routine named like a routine, type or constant of the `System` unit
(`Pos`, `Copy`, `Length`, `Integer`, `MaxInt`, `Low` ..). Members of classes and records are not reported. OFF by default: a
local `Pos` or `Str` is common and rarely harmful.

## overwrite-before-read

Since 2.1 the default rule also reports two plain stores in a row to `Result` or to a `var` / `out` parameter
(`Result:= 1; Result:= 2;`). It stays silent when the second value may raise or reads the variable.

Since 2.7 it reports an object created twice before a `try` (`L := TBox.Create; L := TBox.Create; try .. finally L.Free; end;`):
the first object is lost. Before, every assignment between a store and the `try` was skipped, one to the same variable
included. `L := nil; L := TBox.Create;` inside an outer `try` whose handler reads `L` stays silent, because the constructor may
raise.

A comment that says the store is there for the compiler silences nothing; a `dl:ok` review with its reason does. Since 2.8 `X := nil` after `X` was freed, and a store to a
value parameter that a `with` body may read stay silent.

Since 2.9 an empty value given to a managed variable is a release, not a dead store: `X := nil` for an interface (also one the index
does not know, by its name with `I`), an anonymous method or a dynamic array, `V := Unassigned` for a Variant, and `S := ''` or
`A := []` where the variable can hold something and the next statement does not fill it. Still reported: `S := ''` before anything is written to `S` (it is empty at the
start), `nil` for an object or a pointer, and any other value nobody reads.

## use-after-free

An object is used, or passed on, after it was freed and before the variable gets a new value. Since 2.7 the rule follows the
statements in the order they run instead of one statement list at a time:

* the free may stand in a `finally`, a nested `begin..end`, a nested `try`, or in every branch of an `if` or `case`;
* `L.Free`, `L.Destroy`, `L.DisposeOf` and `FreeAndNil(L)` count; after `FreeAndNil` the message says the variable is nil;
* a branch that leaves the routine does not count for the code after it, and `if Assigned(L)` or a new value ends the tracking.

A free in only one branch stays silent, and so does a second `L.Free` in another block: that is `double-free`.

## code-after-exit

A statement that can never run because the one before it always leaves. Since 2.7 a `begin..end`, a `try..finally` and an `if`
with both branches leaving count, not only a bare `Exit`, `raise`, `Break`, `Continue` or `Halt`. A label in between ends it.

## comparison-same-operands

`X = X`, `A.Left - A.Left`, `N div N`, `B and B`: both operands are the same stored value, so the result is constant or the
operand itself, and one side was meant to be another name. Since 2.7 also for `<=`, `>=`, `-`, `/`, `div`, `mod`, `and`, `or`,
`xor` and for dotted names. An operand must be a local, a parameter, a variable or a field of the unit, or a coordinate
(`R.Left`). A function or a property may return two different values (`ReadByte - ReadByte`), so it is silent, and so are
`X = X` and `X <> X` on a floating-point value, the test for NaN.

## with-hides-outer-symbol

A bare name inside `with` binds to a member of the target although the routine, its class or the unit has the same name. Since
2.7 the target may be a record (`with R do Left := 0`), also one of the library, and the hidden name may be a variable
of the unit or a local of the routine around a nested one. When two units declare a record of the same name, only the
members both have count.
