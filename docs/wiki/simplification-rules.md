# Simplification and platform-call rules: shorter code with the same result, and risky Windows calls

Ten lint rules. Six find code that says something the language or the RTL already has a word for; they are OFF by default
and five of them have a fix. Four find risky memory, COM string, certificate and generic declarations.

```
drag-lint lint <unit.pas> --rule manual-min-max
drag-lint lint <unit.pas> --rule manual-min-max --fix --apply
drag-lint lint-all --db <project.sqlite> --enable comparison-plus-one,exception-create-format,argument-equals-default
```

| Rule | Severity | Default | CWE | Fix |
|---|---|---|---|---|
| `comparison-plus-one` | hint | **OFF** | - | when the sum cannot wrap |
| `manual-min-max` | hint | **OFF** | - | whole-number locals |
| `hand-kept-loop-counter` | hint | **OFF** | - | no |
| `hand-written-rtl-loop` | hint | **OFF** | - | `StringOfChar` only |
| `exception-create-format` | hint | **OFF** | - | yes |
| `argument-equals-default` | hint | **OFF** | - | literal arguments |
| `writable-executable-memory` | warning | ON | CWE-119 | no |
| `com-string-ownership` | warning | **OFF** | CWE-415, CWE-401 | no |
| `root-certificate-added` | warning | **OFF** | CWE-295 | no |
| `unused-type-parameter` | warning | ON | CWE-1164 | no |

A finding and its fix are two separate promises. The finding says that the shorter form means the same. The fix is written
only when the result is proven equal, so many findings have none: rewrite those by hand after a look at the bounds. A fix
never touches code that holds a comment or a compiler directive, or that stands inside a `with`.

## comparison-plus-one

`X >= Y + 1` is `X > Y`, `I <= Length(S) - 1` is `I < Length(S)`. All eight forms are read, with the one on either side.

Silent: a side that is not proven to be a whole number (`D >= Y + 1` with a Double `D` is a different test), and a sum the statement
writes again: `(I + 1 <= Length(S)) and (S[I + 1] = C)` tests the very index it reads.

Fix: only when the other term is `Length(..)` or a `Byte`, `Word`, `ShortInt` or `SmallInt` local. `Y + 1` with `Y` at the
end of its range wraps around, and there the two forms differ.

## manual-min-max

`if X > Hi then X:= Hi` is `Min`, `if A > B then R:= A else R:= B` is `Max`, and a two-step if that keeps a number between
two bounds is `EnsureRange`. If expressions are read as well. A clamp is one finding, not two.

Silent: strings, unknown types, and an if that does anything besides the one assignment.

Fix: when all operands are `Integer` locals, or all `Int64` locals, or whole constants. For `EnsureRange` both bounds must be
constants in the right order. Floating-point code gets no fix: a NaN takes another branch in `Min` than in the if. The fix
writes `System.Math.Min`, so a `Min` of the unit itself cannot take the call, and adds `System.Math` to the uses clause.

## hand-kept-loop-counter

```pascal
K:= 0;
for I:= 0 to N - 1 do
begin
  A[K]:= I;
  Inc(K);      // K is always I here
end;
```

The message names the distance between the two variables. Silent for a pointer that walks along, when the raise is conditional, when the loop has a
`Continue`, when the counter is passed on as a bare argument (it may be a `var` parameter), and when it is read after the
loop.

## hand-written-rtl-loop

A loop whose whole body appends one character (`StringOfChar`), clears an array of plain values (`FillChar`), copies one
array to another (`Move` or `Copy`), or looks for a value and leaves (`IndexOf`, `Contains`).

Silent: arrays of strings, interfaces or other managed elements for clear and copy (`FillChar` and `Move` would break their
reference counts), an array copied onto itself, lists whose type is not declared in the unit, and a search over a part of the elements. `TStrings` is left out of
the search shape: its `IndexOf` ignores case, the loop does not.

Fix: only the `StringOfChar` shape, from `1 to N` or `0 to N - 1`, with a one-character literal and a `string` local. The loop
variable may be unused afterwards; the compiler then reports H2164.

## exception-create-format

`raise Exception.Create(Format(M, [..]))` is `raise Exception.CreateFmt(M, [..])`.

Silent: a class with a `Create` of its own between it and `Exception` (`CreateFmt` would skip that constructor), a class whose
ancestry is unknown, and `Format` with its own format settings.

## argument-equals-default

`Run(1, 'x', False)` where the third parameter is declared `B: Boolean = False`. Needs an index (`--db`).

Silent: overloaded routines (with fewer arguments another overload could be chosen) and an argument that stands before one
that is needed.

Fix: when all the arguments that go are literals. An argument written as a constant name stays: the name may say why.

## writable-executable-memory

`VirtualAlloc`, `VirtualAllocEx`, `VirtualProtect`, `VirtualProtectEx`, `CreateFileMapping`, `mmap` or `mprotect` asking for
write and execute rights together, by name or by value. Write the code first, then switch the page to `PAGE_EXECUTE_READ`.

Silent when the protection is a variable.

## com-string-ownership

`SysFreeString(PWideChar(W))` with a `WideString` or `string` `W` frees a buffer that the compiler frees again.
`W:= SysAllocString(P)` copies the new string into `W` and loses the original. Raw `PWideChar` code is not reported.

## root-certificate-added

A `CertAdd..` call on a store opened as `ROOT`, `CertAddEncodedCertificateToSystemStore('ROOT', ..)`, or a `certutil
-addstore root` command line. Every program of that user or machine then trusts what the certificate signs.

Silent when the store name is not a constant, or when the store variable also receives another store.

## unused-type-parameter

`TEmpty<T> = class X: Integer; end`: `T` is named neither in the declaration nor in a method body. Generic methods are read
as well.

Silent: interfaces (a container tells `IRepo<TA>` from `IRepo<TB>` by the parameter alone), forward declarations, virtual and overriding methods, and a type that holds a compiler directive.
