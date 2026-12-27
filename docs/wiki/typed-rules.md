# typed-rules: lint rules that read DelphiLSP types (experimental, opt-in, 2.2)

drag-lint's index types most names, not all: a receiver inside a `with`, a typecast operand, a call chain, a member of a library
nobody indexed. A typed rule asks DelphiLSP (the language server of RAD Studio) for the type of exactly those names, once,
through the `typefacts` verb, and reads the answer from a SIDECAR file beside the index. A rule never calls DelphiLSP itself
and never guesses: where it has no fresh fact it behaves as it did before 2.2.

**Opt-in (owner question Q6).** Nothing changes until you run `typefacts` for the project. A project without a sidecar prints the
same `lint-all` output as 2.1. **Community Edition: untested (owner question Q4).** DelphiLSP ships with the commercial editions;
no run on Community Edition has been made, so do not rely on it there.

## Use it

```
drag-lint typefacts --project <x.dproj> --db <project.sqlite> --sites rules      # ask DelphiLSP (minutes; needs RAD Studio)
drag-lint typefacts --project <x.dproj> --db <project.sqlite> --sites rules --dry-run   # list the sites, start nothing
drag-lint lint-all --db <project.sqlite> --enable interface-object-mixing,unsafe-typecast-without-is
```

`--sites rules` asks the places the rules below judge, found in the parse tree of each project unit: a bare `FieldByName` in a `with`
body, a variable read through `As<Type>` after being assigned from `FieldByName`, the last name of every `with` target, the operand of
every `TName(x)` cast, both sides of a `:=` that is not a bare local, the dotted operands of `=` / `<>`, non-literal `Format`
arguments, `Ord()` arguments, `ParamByName` values and the object an interface variable is given (`I := X`, `I := X as IFoo`,
`Supports(X, IFoo, I)`). On a unit with one alias site the dry run says:

```
...\proj\mix.pas(28,7) C
...\proj\mix.pas(37,7) C
...\proj\mix.pas(46,7) C
typefacts: DRY RUN sites=3 asked=0 answered=0 null=0 error=0 skipped=0 cached=0 stale=0 unasked=0
```

## The rules

Most are shipped rules that now see one more case; the new ids are marked. A "fact" never ADDS a finding where the index already
knows the type and says no.

| rule | default | what a DelphiLSP fact adds |
|---|---|---|
| `schema-type-mismatch` | ON | the type of the receiver of `As<Type>` in `with Q do FieldByName('X').AsXxx` and `F := Q.FieldByName('X'); F.AsXxx`, compared with the column type of the field repository |
| `schema-precision-loss` | OFF | the same two site shapes, for an accessor that loses digits of its column |
| `nullable-read-as-value` (new) | OFF | the same two site shapes, for a nullable column read with no `IsNull` check |
| `with-hides-outer-symbol` | ON | the type of a `with` target the index cannot type, so its members can be compared with the enclosing scope |
| `unsafe-typecast-without-is` | OFF | the static type of a cast operand the index cannot type, so an unguarded narrowing is reported |
| `assignment-narrows` | ON | the type of an Int64 property / field / variable the index cannot bind, read into an Integer (a function is never taken: overloads are unknown) |
| `float-equality-comparison` | OFF since 2.9 | the type of a dotted or called operand of `=` / `<>` the index cannot type; the comparison with a zero literal stays exempt, and so does `Result := A = B` on two parameters of the routine (it is the equality test itself; its callers decide on a tolerance), with or without an index |
| `format-specifier-type-mismatch` | ON | the type of a non-literal `Format` argument (`%d` / `%u` / `%x` with a float or a string, `%f` / `%g` / `%e` / `%n` / `%m` with an integer or a string, `%s` with a number). Without a fact the rule checks literal arguments and bare parameters and variables whose declaration in the unit names a type it knows (`Format('%s rows', [ACount])` with `ACount: Integer`); a field, a property or a call needs a fact, run `typefacts` first |
| `interface-object-mixing` | OFF | the type of the object aliased into an interface variable: a TComponent, TNoRefCountObject or TSingletonImplementation descendant ignores `_AddRef` / `_Release`, so its manual `Free` is no dual handle and the finding goes away (suppress-only) |
| `enum-ord-out-of-domain` (new) | OFF | `FieldByName('COL').AsInteger := Ord(X)` where X is an enumeration other than the column's `ENUMTYPE` in the field repository; an integer literal outside the enumeration's values needs no fact |
| `param-type-mismatch` (new) | OFF | the value's type when a float or a wider integer goes into `ParamByName('P').AsInteger`; the SQL half needs no fact, only the field repository of the project: a parameter compared with or stored in a column of another kind, for example text into a date. Since 2.9 it judges UPDATE, INSERT, DELETE and a WHERE column that is not selected, not only selected columns. A query that the routine gets as a parameter is not judged: the caller may have given it another SQL text |

Two candidates are not rules: `string-length-overflow` was dropped because no live site reaches a sized VARCHAR column (the 5 sites measured in a large client project hit memory tables with no table link), and the Spring4D `Implements<IFoo>` check is the shipped
`di-impl-not-implementing`, which types the generic chain from the index and needs no fact.

## When a fact counts

A fact counts only while the site file, the declaring file, the DelphiLSP settings and the DelphiLSP executable are unchanged and
the answer has a type. A missing, stale, null or error row is silent. `lint-all` prints one line on stderr when a typed rule judged a
site in the run:

```
typed rules: 31 facts, 2 stale, 5 sites without a fact
```

`facts` = fresh facts a rule used, `stale` = rows met whose files or settings changed, `sites without a fact` = sites with no row
(or a failed one). A high `stale` count after an edit means: run `typefacts` again (it re-asks only the missing and stale sites).
`typed rules: no facts (DelphiLSP not run)` says the sidecar does not exist.

## Proof on a small library

The `interface-object-mixing` row is pinned by a fixture, not by an assumption (DLTester area `v220lsps6`). The fixture unit has
`C: TWidget` where TWidget is declared nowhere the index sees, `I:= C; ... C.Free;` in three routines, and a library DB with a
stand-in `TComponent` and `TLibControl = class(TComponent)`:

```
Mix.pas:29  [info] interface-object-mixing: C is both aliased into an interface (reference-counted lifetime) and manually freed in the same routine -- ...
Mix.pas:38  [info] interface-object-mixing: ...
Mix.pas:47  [info] interface-object-mixing: ...
```

That is the output with no sidecar. With a fresh fact for the alias source of the second routine answering `TLibControl`, line 38 goes
away and 29 and 47 stay (one routine has no fact, one has a fact for a plain class). Three controls keep the drop attributable: no
sidecar (all three report), a sidecar but `--library-db none` (all three report: the type cannot be placed under `TComponent`), and
the fact for the plain class (reports). Before this fixture the fallback was unreachable: the index carried an unresolved name
(`TWidget`) as a type, which the code took as an answer; now an unresolved or undecidable index answer defers to the fact.

## Limits

* Experimental: the sites, the counts and the sidecar layout may still change; run `typefacts` again after a DelphiLSP update.
* No live measurement on a large project yet (needs DelphiLSP on a project copy); every typed path is opt-in and the rules that were
  OFF stay OFF until a measured true-positive rate says otherwise.
* The coverage line counts the lookups of the three schema rules and of `format-specifier-type-mismatch`, `float-equality-comparison`, `interface-object-mixing`, `enum-ord-out-of-domain` and `param-type-mismatch`; the lookups of `with-hides-outer-symbol`, `unsafe-typecast-without-is` and `assignment-narrows` are not in it yet. A plain `lint-all` on a project without a sidecar prints nothing extra.

See also [typefacts](typefacts) (the verb, exit codes, limits), [nullable-read-as-value](nullable-read-as-value) and
[schema-precision-loss](schema-precision-loss).
