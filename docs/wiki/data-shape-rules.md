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
