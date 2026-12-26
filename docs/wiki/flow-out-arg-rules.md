# Data-flow rules that know a parameter's mode

`write-only-local` and `overwrite-before-read` count every call argument as a use, and
`used-before-assignment` used to ask a parameter's mode for bare-name calls only. So a local passed to
`G.GetOut(X)` looks read, and a local passed to `G.Take(X)` before it is assigned went unnoticed. Two
OFF rules report the `out` shapes; since 1.52 the by-value shape is part of the default
`used-before-assignment`.

```
drag-lint lint <file.pas> --db <project.sqlite> --enable local-only-out-arg,dead-store-before-out-arg
drag-lint lint-all --db <project.sqlite> --rule dead-store-before-out-arg
drag-lint lint-all --db <project.sqlite> --rule used-before-assignment
```

| Rule | Default | Reports |
|---|---|---|
| `local-only-out-arg` | OFF, info | A local passed as an `out` argument that nothing in the routine reads |
| `dead-store-before-out-arg` | OFF, warning | `X := 1; G.GetOut(X); Use(X);`: the store is overwritten before any read |
| `used-before-assignment` (method by-value arm) | ON, error | `G.Take(X);` and nothing before it can have set X. Message: `Local "X" is passed by value to a method before it is assigned.` |
| `maybe-used-before-assignment` (the same arm) | OFF, warning | the same when some path assigned X or when it is not proved. Which of the two rules reports: [Proved and uncertain data-flow findings](proved-flow-findings) |

**1.52:** the 1.46 id `by-value-arg-before-assignment` is folded into
`used-before-assignment` and removed from the catalogue. Its findings now report under
`used-before-assignment` in every default run; a config or `--enable` that still names the old id
names a rule that no longer exists, and a `dl:ok by-value-arg-before-assignment` marker suppresses
nothing (re-review it as `used-before-assignment`).

## Where a mode comes from

A bare callee: its signature, from the index or from this unit. A method: the receiver's static type
in `ref_types`, the method's overload set over the type's whole ancestry, and every applicable overload
agreeing. So on an index older than 1.44, or with no index, only the bare `out` shapes report, and
the method by-value arm of `used-before-assignment` reports nothing.

## What keeps a rule silent

* The mode is not proved: a type name with two declarations, an ancestor the index cannot follow, a
  helper with a method of that name, a member that is not a method, overloads that disagree, a `with`.
* A `var` argument: the callee may read it.
* An argument that is not a bare local: `G.GetOut(R.A)` writes part of R.
* A second mention of the local in the same statement: `G.Two(X, X)`.
* An `out` argument that may not run: right of `and` / `or`, or in a branch of an `if` expression.
* A local a nested routine captures, and the stores `overwrite-before-read` also forgives: a nil
  initialisation before a `try`, `X := nil` on an interface, and a default that only some paths to the
  end of the routine overwrite.
* For the by-value arm: a managed local, a static array (Delphi passes its address, and the callee may
  fill it), an untyped parameter, a pointer-typed parameter (`^T`, `Pointer`, `PChar`, `P` + capital,
  `LP` + capital), an assignment under the same guard, a statement that already reports the local as
  an ordinary read (so one line never carries the finding twice).

"The same guard" means two tests of one condition: `if C then X := 1; if C then Use(X);`. Since 2.8 a number (`if DC = 0`)
and `Assigned(P)` count as well as a Boolean and `nil`, and one `if` around both the assignment and the read proves nothing,
so the read below an inner `if` is reported.

## What fills a record or an array (2.8)

A record and a static array are filled in many ways that are no assignment. `used-before-assignment` and `maybe-used-before-assignment` count these as a filling
of the local, for the statement and for all that follows it in the same statement list:

* a part of it in a `var` or `out` argument, or in an argument whose mode the index cannot tell: `Load(4, Head.Sign)`,
  `Recv(Buf[0], N)`. A parameter known to take its value (`Keep(Head)`) still reports the local;
* `with Head.Range do First := 1;`, a method of the record or of a record inside it, `FillChar`, `Move` into it;
* its address: `@Head`, and `Item.pszText := Buffer` for a character array;
* `High(X)`, `Low(X)`, `SizeOf(X)` read nothing, nor does `X.MaxValue` on a number;
* a record without fields has nothing to read, and `X: T absolute Self` is no storage of the routine at all.

The price: a wrong value that goes to a routine the index does not know stays unreported.

## Limits

An `out` is taken at its word: a callee that reads what it was handed is not seen. A by-value call still
counts as a possible definition inside the lattice, so a later read of the same local stays silent; the
by-value arm reports the first call only. Making the call a real read belongs in
`DRagLint.Analysis.Flow.Lattices`, an extractor-fingerprint unit, and waits for an extractor bump.

Cost: `lint-all` now always runs the by-value replay pass while `used-before-assignment` is kept (1.47
PF had skipped it for the OFF id).

