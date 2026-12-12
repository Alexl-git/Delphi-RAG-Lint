# const-string-param-mutated (1.69)

A routine that mutates a `const` string parameter in place corrupts the caller's string. The rule reports it.

```
drag-lint lint <unit.pas> --rule const-string-param-mutated
drag-lint lint-all --db <project.sqlite> --rule const-string-param-mutated
```

| rule | category | severity | default | fix |
|---|---|---|---|---|
| `const-string-param-mutated` | bug-patterns | warning | ON | no |

## Why

`TStringHelper.Insert` is `System.Insert(Value, Self, StartIndex + 1); Result:= Self`. Inside a helper `Self` is the
CALLER's string, reached through the `const` slot, so the RTL reallocates it in place and leaves the caller with a
dangling pointer. The compiler does not refuse it. The 1.68.3 t4e10 hang was exactly this: `InsertAfterUses(const
pText, pLine: string)` called `pText.Insert(...)` on a 23 KB string; the free lists of the memory manager were
corrupt, an access violation followed inside `SysGetMem` and the lock was never released (docs\INBOX-t4e10-hang.md).

## Reported

On a `const` parameter of type string, AnsiString, UnicodeString, RawByteString, WideString or UTF8String:

* `P.Insert(..)` -- the helper call above, the only `TStringHelper` method that writes `Self`
* `Insert(Src, P, ..)` / `System.Insert(..)` with P as the target (second argument)
* `Delete(P, ..)`, `SetLength(P, ..)`, `UniqueString(P)` with P as first argument
* `PChar(P)[I]:= ..` (also PWideChar, PAnsiChar)

A nested routine is checked against its own parameters. The finding sits on the call or assignment.

## Silent

A non-const parameter (value, `var`, `out`), a local copy (`Result:= P; System.Insert(.., Result, ..)`),
`P.Remove(..)` and `P.Replace(..)` (both copy first), P as the Insert SOURCE, a non-string `const` parameter, any
read of P.

The direct intrinsic forms (`Insert(.., P, ..)` and the rest) are normally refused by the compiler; they are reported
anyway.

Fix: `Result:= P;` first, then mutate `Result`.
