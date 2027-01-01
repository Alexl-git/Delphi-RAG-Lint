# Smell rules and the repair-time estimate (`data-clump`, `speculative-generality`, lint-all repair time)

Two rules promoted from sections of the `metrics` verb, and one summary line of `lint-all` (1.62). Both rules are project-wide, severity `hint`; `data-clump` is ON by default since the 1.67 defaults step (measured precise on real projects), `speculative-generality` stays OFF.

## Running them
```
drag-lint lint-all --db <project.sqlite> --rule data-clump
drag-lint lint-all --db <project.sqlite> --rule speculative-generality
drag-lint lint-all --db <project.sqlite> --enable data-clump,speculative-generality
```
Or opt in per project with `"enabled": ["data-clump", "speculative-generality"]` in `drag-lint-lint.json`. A plain `lint-all` runs `data-clump` (1.67) and not `speculative-generality`.

## data-clump (G-58)
The same group of three or more parameters (name AND type) travels together through three or more differently named routines. The rule asks the same reader as `drag-lint metrics` (`LoadMetrics`), so the `metrics` "repeated parameter groups" section and the rule never disagree: same thresholds, same counting (overloads, overrides and a declaration with its implementation count once; a routine contributes its first 12 sorted parameters).

One finding per group, anchored at the first routine of the group (alphabetical by qualified name); the message lists the parameters and up to five routines. Fix: introduce a record or class for the group. Review: a `dl:ok data-clump` marker on the anchored routine's line reviews the whole group.

Since 1.67 a parameter list a contract fixes is not a carrier: event handlers (a Sender parameter), interface methods and the class methods implementing them, and overrides; thin wrappers (<= 6 lines) that forward to another routine of the group are dropped too. The `metrics` section still lists the whole group.

Not a clump: two shared parameters; overloads of one name; the same names with a different type in one routine.

## speculative-generality (G-59)
An interface with exactly one implementor, or a class with exactly one direct descendant, counted inside the index. One finding per base type, anchored at its declaration; the message names the single heir.

Limits, stated: only ancestor references the index resolved are counted, so a heir in a unit outside the index is not seen (that is why the rule is a hint and OFF by default); an interface with NO implementor is not reported (it is another rule's business); a second implementor that is yet to come is a reason for a `dl:ok` review, not a defect of the rule.

Silent: an interface whose ancestor interface has other implementing classes in the project (one contract per entity is a family; since 2.6 the ancestor may be declared in a unit of a package the project requires), and an interface a Spring4D container registers or resolves.

Silent since 2.7, each only when code other than the heir's own declaration names the base type:
* an exception class that is raised or caught: its base is what a caller names in `on E: EBase do`;
* an interface whose one direct implementor has descendants: they implement it too, so there are several;
* an interface whose one implementor is a `TInterfacedObject` of the same unit: it is there for the reference count, and inlining it would mean freeing the object by hand.

Silent since 2.18:
* a class whose one heir is an empty class of another unit that code only casts to, `TPartAccess = class(TPart);` with `TPartAccess(APart).Hidden`: the heir is there to reach a protected method. The test units that `repo gen-orm-tests` writes hold one for each table;
* a class `TCustomBox` whose one heir `TBox` publishes its properties: the usual form of a component that others may derive from.

Silent since 2.18: a class with a field `vTable`, in the class itself or above it, because a C++ library fixes its layout (`IStatus` of `Firebird.pas` with the heir `IStatusImpl` for your own code); and a base whose one heir or implementor is a test double by its name (`TFakeStore`, `TClockStub`, `TMock..`, `TSpy..`, `TDummy..`): the double is the reason for the base.

Still reported: a base whose empty heir is created, asked for with `is`, passed as a class or named by the head of a routine, a `TCustomBox` whose heir publishes nothing, an exception base that is neither raised nor caught, an interface nothing holds (also when its implementor has descendants), an interface declared in another unit than its implementor, and one whose implementor is not reference-counted.

A second heir in another project (2.10): the test double of an interface usually lives in the test program, which has its own
index. Name that index and the interface is not reported:

```
drag-lint lint-all --db App.sqlite --rule speculative-generality --companion-db AppTests.sqlite
```

`--companion-db` can stand several times. The base type must have the same qualified name in the same source file there, and the
heir must be one that the project itself does not hold. A finding that stays names the indexes that were asked. An index that is
missing or cannot be read ends the run with exit 2; one whose files changed since is used, with a note on stderr. No other rule reads it.

## Estimated repair time (G-52)
`lint-all` prints one extra line after its summary (text output only; never under `--json`, `--format json` or SARIF):

```
lint-all: estimated repair time ~35 min over 3 finding(s); largest share 20 min in <file> (per-rule minute ESTIMATES, not a measurement)
```
The number is the sum, over the findings of the run, of a minutes-per-finding table (`DRagLint.Lint.RepairTime`): an entry per common rule (1 minute for an unused unit in `uses`, 5 for a missing doc comment, 20 for a god class), and for a rule without an entry a default by severity (error 15, warning 5, info 2, hint 2). The constants are estimates a developer would give for reading, deciding and fixing ONE finding -- a planning aid, never a measurement, and the line says so. No findings (or all of zero estimate) print no line.

## Retired: stat-gated-destructive
`stat-gated-destructive` (pattern 3) is retired for good: the measured population was 0, so nothing is built and no registry entry exists for it.

## Tests
`tests\autotest\run_q2rules.ps1` -- positive fixtures (`uClumpPos.pas`, `uSpecPos.pas`) and negative fixtures (`uClumpNeg.pas`, `uSpecNeg.pas`) under `tests\lint-project\q2rules\`; the positive-control runs fail on an engine where the rule is missing or off.
