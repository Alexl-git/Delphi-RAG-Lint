# Fix tiers: certain, possible, suggestion

Since 2.4 every fix `drag-lint lint --fix` / `lint-all --fix` plans carries a **tier**. A batch `--fix --apply` writes the `certain` ones only, so a whole-project fix never makes a change drag-lint could not prove safe.

| tier | meaning | batch `--apply` | one finding (`--fix-line L --fix-rule R --apply`) |
|---|---|---|---|
| `certain` | the fixer produced edits and every safety net of the rule passed | written | written |
| `possible` | a fix is imaginable, but one named net could not prove it (`possible_reason`) | never | the IfThen arm rewrite only (on request) |
| `suggestion` | the rule's fix is a design change; drag-lint says what to do | never | `raise-bare-exception` only |
| `none` | the rule has no fix, or another rule's fix of the same code won (`superseded_by`) | -- | -- |

## Running it from the CLI
```
drag-lint lint-all --db <db> --fix --json          (rows: fix_tier, possible_reason, superseded_by, suggestion)
drag-lint lint-all --db <db> --fix --diff          (unified diff of the certain edits + possible: + suggestion:, writes nothing)
drag-lint lint-all --db <db> --fix --preview-json  (the same plan as one refactor-preview/1 document: certain edits as hunks, possible / suggestion rows in notes, writes nothing)
drag-lint lint-all --db <db> --fix --apply         (writes the certain edits)
drag-lint rules --json                             (fix_tier per rule: auto, auto-guarded, resolver-certain, suggestion, none)
```
Every text run ends with one line: `fix: N certain (applied|dry run), M possible (<reason>=k, ...), K suggestion`.

## The safety nets (possible_reason)
- `rtti-mapped` -- the field (or its class) carries an attribute: RTTI or an ORM may read it by name.
- `name-in-string` -- the old name is a whole string literal in the project (`FindField('Title')`).
- `cross-project-referenced` -- a counterpart index (`--counterpart-db`) names the symbol.
- `cross-project-unverified` / `cross-project-stale` -- a project that compiles the unit could not be verified.
- `dfm-referenced`, `dfm-unindexed`, `with-block` -- the rename could not be proved complete (form files, a bare read inside `with`).
- `not-proved`, `no-library` -- the rename proof could not decide every occurrence (without `--library-db` field renames are refused).
- `arm-evaluation` -- `IfThen()` evaluates both arms, an if-expression one: the rewrite changes what runs. Where an arm dereferences what the condition guards (`IfThen(X <> nil, X.Name, '')`) the `ifthen-both-branches` warning says so: a possible access violation. The rewrite to `if X <> nil then X.Name else ''` is made only on request: `drag-lint lint <file> --db <db> --fix --fix-line <L> --fix-rule ifthen-both-branches --apply`.
- `resolver-uncertain` -- `unwith` could not prove the `with` target.
- `nan-semantics`, `unordered-bounds`, `operand-type` -- `manual-min-max` over floating operands, unproven `EnsureRange` bounds, or operands not proven Integer / Int64.
- `dcc-shape` -- an `ifthen-to-if-expression` statement shape the compiler cannot take.
- `stale-edit` -- the file changed since it was indexed: reindex and run again.

`--diff` names, for each possible rename, the command that carries its own proof, for example
`drag-lint rename --kind symbol --name uA.TBox.Tag --to FTag --plan --db <db>`.

## Overlapping fixes
`if A < B then M:= A else M:= B` is both `manual-min-max` and `ifthen-to-if-expression`. The more specific fix wins whatever the pass order: `manual-min-max` over `ifthen-to-if-expression`, `is-not-operator` over `nonminimal-bool`. The loser's row has `superseded_by` and no edit, and is not reported as deferred.

## What changed in the rules for 2.4
- `ifthen-to-if-expression` now also fixes `X := IfThen(C, 'a', 'b')` (both arms literals) to `X := if C then 'a' else 'b'`.
- `local-var-casing` accepts a trailing underscore (`Name_`, `Text_`): the casing is judged on the stem.
- `manual-min-max` writes `System.Math.Min(A, B)` qualified, so a `Min` of the unit itself can never take the call.

## What changed in the rules for 2.7
- `nil-comparison` is silent when the operand is a dynamic array: there `= nil` is the test for empty.
- `local-var-casing` accepts `lName` in a unit where at least three locals and three quarters of all of them wear the `l` prefix.

## Reaching it in the IDE
Fix all in project and Fix all in unit run the same batch: possible and suggestion rows are listed, not written. Fix it on one finding is a request.
