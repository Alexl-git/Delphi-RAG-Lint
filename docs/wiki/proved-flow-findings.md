# Proved and uncertain data-flow findings

Two questions are asked of every Delphi linter: which variable is read before it has a value, and which object is never
freed. Each has two rules since 2.9. One reports what is proved and is on. The other reports what may be wrong and is off.

| Rule | Default | Reports |
|---|---|---|
| `used-before-assignment` | ON, error | a local or an `out` parameter is read and nothing before the read can have set it |
| `maybe-used-before-assignment` | OFF, warning or hint | some way to the read sets it and another does not, or something before the read may have set it |
| `object-leak` | ON, warning | an object made in the routine is not freed, stored, returned or handed over: never, or not on a way out of the routine that no condition links to anything else |
| `maybe-object-leak` | OFF, info or warning | some way does not free it, or what happens to it cannot be followed |

```
drag-lint lint-all --db <project.sqlite>
drag-lint lint-all --db <project.sqlite> --enable maybe-used-before-assignment,maybe-object-leak
drag-lint lint-all --db <project.sqlite> --rule maybe-object-leak
```

Both rules of a pair together report what the one rule reported in 2.8.

## What proves a read before assignment

Every mention of the variable that can run before the read is looked at, and the read itself. Each must be a plain read:

* an operand, a condition, an index, a `for` limit;
* an argument that the callee takes by value or as `const`, when the callee is known. An untyped `const` counts. A record in a
  `const` parameter does not: it travels as an address, and a Windows function behind it may fill it;
* `Write`, `Writeln`, `Str`, `Ord`, `Chr`, `Inc`, `Dec` and the other routines of the compiler, by the position of the argument: `Inc(X)` reads X,
  `Val(S, X, Code)` and `Str(N, S)` write their last ones.

`Sum := Sum + Items[I]` in a loop is proved too: the loop has set `Sum` when it comes back, but the first pass reads what was on the
stack. A read that a condition skips on the first pass is not.

No proof, so the uncertain rule reports it: the address of the variable is taken, the callee is not known, a nested routine or an
anonymous method uses it, a `with` or `asm` block names it, a type whose declaration the index does not have.

## What proves a leak

The object is made with a constructor and kept in one local variable. Then:

* nothing after the creation frees it, stores it, returns it, gives it away or takes its address; or
* a way out of the routine is reached with the object still in the variable: an `Exit`, or a `raise` that no handler of
  the routine catches, and what comes before that way out never frees it.

The class is read as well, with its ancestors. A class that frees itself, a constructor that hands the object to an owner or a list, an
interface that counts references, a method that stores `Self`, a thread with `FreeOnTerminate`: none of these is a proved leak. The
index must hold the source of the class. Since 2.10 the well-known classes of the RTL and the VCL (string lists, lists, streams, ini files,
the registry, locks, generic collections, bitmaps, forms and common controls) need neither a platform library nor their source, so a
project without a library index, such as one of an old Delphi version, gets leak findings too. The unit of the class has to stand in the
`uses` clause. A class that is not in that list stays unknown without a library: the uncertain rule reports it, `object-leak` does not.

## Markers and configurations of earlier versions

A `dl:ok used-before-assignment` or `dl:ok object-leak` marker covers the proved finding only. When the uncertain rule is enabled and
reports the same line, the marker needs the new id. The same holds for `enabled`, `disabled` and severity settings.

A configuration that enabled the two rules after 2.8 had switched them off now gets the proved findings only; add the two `maybe-` ids to
get all of them.