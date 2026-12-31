# doc-engine-refresh

Lint rule, **ON by default, severity `info`, fixable**. New in 1.61, split out
of `doc-drift`.

## What it means

The text drag-lint *itself* wrote into a doc comment is behind the index:

- the managed facts block between `<!-- drag-lint:auto BEGIN -->` and
  `<!-- drag-lint:auto END -->` (`Called from:`, `Used by:`, `Calls:`,
  `Complexity:` ...) differs from what a fresh render would write -- a caller
  was added or removed, a routine was renamed, a fact line is over the width
  limit; or
- a marked (engine-owned) `<summary>` no longer matches the source comment it
  was harvested from.

Nothing a person wrote disagrees with the code. That is the difference from
`doc-drift`, which since 1.61 means exactly that: a human-written part of the
doc (a `<returns>` on a procedure, an `<exception cref>` the routine never
raises, a code identifier that is gone ...) is wrong.

Why the split: on a large application (measured for 1.60) 10 of 10 sampled `doc-drift` findings
were stale engine blocks and none came from a code change, so the warning
drowned the findings a person has to act on.

### Library calls the project index cannot render (2.3)

A `Calls:` entry for a library routine (`System.Generics.Collections.TList.Create/0`,
`System.SysUtils.SameText/2`) is not drift when the body still names it: a call, member access or read of
that member inside the routine whose external target is that routine, or has none and the platform
library (`--library-db` or the manifest) declares it. The fresh render of a project index cannot list such
a callee, so before 2.3 the block read as stale with `names facts in unit(s) this index does not hold`
(3,217 of 4,010 findings on drag-lint itself; 965 remain, mostly an indexer `GetItem` or a for-in enumerator the body never names). A library entry the body no longer names, a name the
library does not declare, or a unit neither index holds still reports.
`lint <file> --rule doc-engine-refresh` now runs the rule (before 2.3 it needed `--project-rules` and answered 0).

### Text an older engine wrote, or another project's index (2.6)

A block that states the same facts in an older spelling is not reported. The next `document --apply` still
writes the present spelling, once; a second run changes nothing.

- `Registered as: IFoo (transient), IFoo (transient)`: the engine used to write one entry per registration.
  It equals `IFoo (transient) in uRegClient, uRegServer`. Another interface, another lifetime or a unit list
  the code does not confirm is reported.
- `<seealso>` links that differ only in which members of the same class fill the free places of the list.
  A link to a member that no longer exists is reported.
- `Calls: Foo` where the engine now writes `Calls: uMath.Foo`. A callee the routine does not call is reported.
- A `Calls:` line without a library routine that the code calls without parentheses (`T := Now;`). The engine writes
  such a name since 2.8. It is not reported either when the block has the name and this index was built without the
  platform library.
- A block without the `Effect-free (proven)` line. A block that has the line on a routine that is no longer
  effect-free is reported.

When a block passes only because of this list, the engine-written `<returns>` and `<exception>` tags above it are
compared as well: a list of observed values that is too short, or an exception tag that is missing or no longer
true, is reported as `engine-written tag above the managed facts block is out of date: <returns>`. Hand-written
tags are never compared.

A unit compiled by several projects keeps what this index can neither render nor refute, in the check and in
the writer, so two projects no longer rewrite each other's comment: a `Registered as:` entry whose unit list
names only units this index does not hold, and an `Overrides:` / `Implements:` line that names a unit it does
not hold (for `Overrides:`, as long as the method still has the `override` directive).

## Clearing it

```
drag-lint lint-all --db <db> --fix --apply --fix-rule doc-engine-refresh
drag-lint document --unit <file.pas> --db <db> --apply
```

Either regenerates the block from the index. Reindex first if you edited code
since the last index: the facts are read from the index.

### With `--rule` (2.2)

`lint-all --rule doc-engine-refresh --fix --apply` applies only this rule's repair. The doc repair rewrites a
whole declaration comment (the facts block AND a missing `<returns>` stub), so a declaration that ALSO carries
another rule's fixable drift (for example `doc-drift`: a function with no `<returns>`) is left alone and
named on stderr (`N declaration(s) not repaired: ...`). Run without `--rule`, or name every rule listed
(`--rule doc-engine-refresh,doc-drift`), to repair it. `--fix-rule` narrows the same way. The same holds
for `--rule doc-drift`: a declaration whose block is also stale is left alone.

A block that names units this index does not hold (a test caller seen only by
another project's index) is reported with
`-- names facts in unit(s) this index does not hold; not auto-fixed`; the fix
leaves it alone so it does not delete true facts.

**Changed in 1.61:** `lint <file> --rule doc-drift --fix --apply` no longer
refreshes a stale facts block, because that finding is now
`doc-engine-refresh`. `--rule` takes one id, so a script that used
`--rule doc-drift --fix` to refresh facts blocks now passes
`--rule doc-engine-refresh`.

## What is not reported

- A file name that differs only in letter case: `(uCaller.pas)` vs
  `(UCALLER.PAS)`. The renderer prints the file name as the index stored it,
  and that spelling follows the path given to `index`, so it can flip between
  runs. Since 1.61 file names in the block compare case-insensitively.
- Entry order in an inbound list (`Called from:`, `Used by:` ...).

## Rule ids from the same analysis

| id | severity | meaning |
|---|---|---|
| `doc-drift` | warning | human-written doc text disagrees with the code |
| `doc-engine-refresh` | info | engine-written doc text is behind the index |
| `doc-param-not-in-signature` | error | a `<param>` names a parameter the routine does not have |
| `doc-param-no-description` | warning | a `<param>` tag has no description |

`document` writes a tag for every parameter and its declared type into it. A parameter without a type (`var Buffer`) gets an empty tag, and
since 2.18 the finding says that `document` left it empty. The description is still yours to write.

`--fix` on any of them regenerates the whole managed comment of that
declaration once; hand-written prose is kept.
