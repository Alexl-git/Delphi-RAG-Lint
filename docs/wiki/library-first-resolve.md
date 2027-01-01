# Library-first resolve

A project index resolves calls into platform units (System, Vcl, FireDAC ...) against the
platform LIBRARY database (`library-Win32-D13.sqlite` / `library-Win64-D13.sqlite`). A manifest section
opts in with `"libraryResolve": true` (default false). If the library is not ready when the
project is indexed, the project is still indexed - but its library-bound edges are missing, and
the engine records that instead of pretending.

## What `index` does

Before the walk, `index --all` / `index --project` probe the section's platform library (platform
= `--platform`, else the project DB `plat=` stamp, else the `.dproj` platform, else the manifest
default) and print one line:

```
library: <path> (<platform>) READY
library: <path> (<platform>) NOT READY -- <why>
```

Not-ready reasons: rebuilding, stale extractor, schema old, never completed, incomplete (2.6: an index run of the library, also an incremental one, did not finish; the line names the command that finishes it), missing.

| Situation | Behaviour |
|---|---|
| ready | resolve against the library; marker `bound` |
| not ready (default) | continue against the project only; print `library: PENDING ...`; marker `pending` |
| not ready, `--wait-library <min>` | poll every 30 s for up to `<min>` minutes, then fall back to the default; anything but a whole number from 0 is refused with exit code 3 |
| not ready, `--require-library` | error, exit 2, nothing is marked |

`index --all --dry-run` lists `library: <path> (<platform>, <state>)` per opted-in section.

## A library named by the section

For a Delphi with no installed RAD Studio library (Delphi 5), the key takes a string:

```json
{ "name": "Library-D5", "db": "library-d5.sqlite", "include": ["C:/delphi5/lib"], "targetCompiler": "5" },
{ "name": "MyOldApp", "db": "myoldapp.sqlite", "include": ["C:/app/app.dpr"], "libraryResolve": "Library-D5" }
```

The value is the name of a section of `drag-lint.json` (case is ignored), or the path of its index
(a value with `\`, `/`, `:` or `.sqlite`; a relative path starts at the folder of `drag-lint.json`).
`true` and `false` keep their meaning. An unknown name is an error that lists the section names, and
nothing is built for that section. `--library-db` on the command line wins. The platform of a named
library is not checked; its other readiness stamps are.

## Listed units and the library

A unit that the program or package lists, whose file is found neither in the project nor on its
search path, is looked up in the library of the run (`--library-db`, else the section's
`libraryResolve`). A unit that is there is not reported. A unit whose file is there with 0 symbols
is reported as "found in the library, but nothing could be read from it".

## The marker

`schema_meta.library_resolve_state` holds a small JSON object: `state` (`pending` | `bound`),
`platform`, `library`, `reason`, `since_unix`, `last_check_unix`, `engine`. No schema bump.
A later `index` run with a ready library re-runs the resolve pass once (as `--resolve-only`) and
flips `pending` to `bound`. Only writers touch the marker; readers never write it.

## What readers say

* `context` prints one NOTE on stderr for a pending DB: the answer is INCOMPLETE for callers and
  callees into the platform library, with the exact remedy.
* JSON envelopes of such a DB carry `index_notes[]` with `kind: library-pending`, `reason`,
  `since_unix` and `remedy`.
* `info --json --db <file>` gives the verdict `library-resolve-owed` and a
  `library_resolve {state, reason, since_unix, library_state}` object; the text form adds a
  `library_resolve` line.

## Repair

Once the library is ready: `drag-lint index --project <X.dproj> --resolve-only` (the NOTE prints
the exact command). Check with `drag-lint info --db <file>`: verdict `current`.

## What binds to the library (1.51.1)

Besides calls and member accesses, the resolve pass binds these to `refs.external_target`:

| Source | Bound to | `refs.external_kind` |
|---|---|---|
| a bare read of a library var / const / inherited field or property: `Application` in a `.dpr` main block | `Vcl.Forms.Application` | `value` |
| a bare read of a library function that needs no argument: `if AFlag and GetTickCount64 > T then` | the function; purity takes its effect summary as for a call | `parenless-call` |
| a member of the library run by a member access without parentheses (2.8): `X := TStringList.Create`, `if Dlg.Execute then`; also a call with type arguments, `TArray.Sort<Integer>(Rest)` | the routine | `parenless-call` |
| a library routine named as a value: `@LibFn`, `@Dlg.Execute`, a procedural argument, a method assigned to an event | the routine (identity, not a call) | `proc-value` |
| a member called on a library function's result: `Printer.Canvas`, `LibFn().M`, `var R := LibFn; R.M` | the member of the function's declared result type | (as for any call) |

None of these has a row of kind `call` (a call with parentheses and a call that is a whole statement have one). A query
that wants every library call of a routine takes `kind = 'call'` or `external_kind = 'parenless-call'`.
Where the type of the target is not known (`Obj.Slot := Other.Fn`) the mark stays empty.

A read stays unbound when the project declares the name where the site can see it (a type, an enum
value, a unit-level declaration anywhere in the index, a local, a member of the enclosing class),
when an enclosing `with` target may supply it, when two used library units declare it, or when it
names an overloaded function not every overload of which can be called without arguments. Library
enum values (`alClient`) are not bound. All of it needs the library store: a DB never resolved with
`--library-db` (or the section's library) has NULL targets. A later resolve pass run without the
store KEEPS the targets of the last library run, it does not clear them (since 1.52; it warns
`library bindings are kept from the last library run, not refreshed`, see below). Only a pass with a
library store clears the targets in its scope and writes them again. The 1.67 `type_use` targets
(`external_kind` `type`) follow the same rule.
See also: [[Index-DB-Schema]] (`schema_meta` keys), [[info]].

## Resolver fixes (1.52)

- A generic type receiver is typed: `TObjectList<TFoo>.Create` binds to the project type when the generic head is
  the project's, else to the library by name plus generic arguments (`TArray<..>` excluded).
- A `Name(...)` receiver keeps `Name` as its type text only when it reads as a type (a built-in, or T/I/E/P plus a
  capital); `Copy(...)` and `StyleServices(...)` give an empty type text.
- `index --resolve-only` with no library store attached KEEPS the library bindings (calls, member accesses and
  library reads) of the last library run and warns `library bindings are kept from the last library run, not
  refreshed`; the `external_stores` key is marked partial so the next library run resolves whole.

## Resolver fixes (1.52.3)

- `var X:= L[K]` types `X` through a default indexed property declared on an ANCESTOR of L's type, not only on
  the type itself: `TFooList = class(TObjectList<TFoo>)`, `TOwn<T> = class(TObjectList<T>)` used as
  `TOwn<TFoo>`, `TDerived<T> = class(TBase<T>)` where `TBase<V>` declares `Items[I]: V; default`, and a
  project class two or more parents below the one that declares the property. Each heritage edge carries the type
  arguments up (`class(TBase<B>)` of `TSwap<A, B>` used as `TSwap<TFoo, string>` gives `string`). Only the class
  parent is climbed; an edge that mixes a passed-through parameter with a written type (`class(TBase<T, TFoo>)`)
  or wraps a parameter (`class(TBase<TList<T>>)`) still declines, as does a chain longer than eight parents.
