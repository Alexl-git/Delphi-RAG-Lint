# Fix tiers: certain, possible, suggestion

Since 2.4 every fix `drag-lint lint --fix` / `lint-all --fix` plans carries a **tier**. A batch `--fix --apply` writes the `certain` ones only, so a whole-project fix never makes a change drag-lint could not prove safe.

**The rule for `certain` (2.7):** a fix is `certain` only if a fixture with the edge inputs was compiled and run before and after it with the same result, or if it touches only comments, layout or text that the compiler proves equal; every other fix is `possible`.

| tier | meaning | batch `--apply` | one finding (`--fix-line L --fix-rule R --apply`) |
|---|---|---|---|
| `certain` | the fixer produced edits and every safety net of the rule passed | written | written |
| `possible` | a fix is imaginable, but one named net could not prove it (`possible_reason`) | never | the IfThen arm rewrite and every `result-may-differ` row (on request) |
| `suggestion` | the rule's fix is a design change; drag-lint says what to do | never | `raise-bare-exception` only |
| `none` | the rule has no fix, or another rule's fix of the same code won (`superseded_by`) | -- | -- |

## Running it from the CLI
```
drag-lint lint-all --db <db> --fix --json          (rows: fix_tier, possible_reason, superseded_by, suggestion)
drag-lint lint-all --db <db> --fix --diff          (unified diff of the certain edits + possible: + suggestion:, writes nothing)
drag-lint lint-all --db <db> --fix --preview-json  (the same plan as one refactor-preview/1 document: certain edits as hunks, possible / suggestion rows in notes, writes nothing)
drag-lint lint-all --db <db> --fix --apply         (writes the certain edits)
drag-lint rules --json                             (fix_tier per rule: auto, auto-guarded, possible, resolver-certain, suggestion, none)
```
Every text run ends with one line: `fix: N certain (<what happened>), M possible (<reason>=k, ...), K suggestion`. With `--apply` the line is made after the write (2.10), so it says what is in the files:

| words | the file |
|---|---|
| `applied` | holds the fix |
| `refused, not written` | was not touched: the project did not build before the write, or the edits did not pass a check |
| `taken back, the file is as before` | was written, did not build, and was restored |
| `dry run` | no `--apply` |

A run over several files can do more than one: `fix: 2 certain (1 applied, 1 taken back, the file is as before)`. A `possible` fix is written only when you ask for it
(`--fix-rule`); the line then ends with `; possible fixes of this run: applied` (or the other words). With `--json` each row that has an edit says the
same in `write_state` (`applied`, `refused`, `taken-back`, `restore-failed`) beside `applied`. `restore-failed` means that a file could not be restored: `recovery.txt` names the backups.
When two certain fixes rewrite the same code, one run writes one of them and the line says so:
`fix: 2 certain (1 applied, 1 left for the next --fix run), ...`. Run `--fix` again for the other.

## The safety nets (possible_reason)
- `rtti-mapped` -- the field (or its class) carries an attribute: RTTI or an ORM may read it by name.
- `name-in-string` -- the old name is a whole string literal in the project (`FindField('Title')`).
- `cross-project-referenced` -- a counterpart index (`--counterpart-db`) names the symbol.
- `cross-project-unverified` / `cross-project-stale` -- a project that compiles the unit could not be verified.
- `dfm-referenced`, `dfm-unindexed`, `with-block` -- the rename could not be proved complete (form files, a bare read inside `with`).
- `not-proved`, `no-library` -- the rename proof could not decide every occurrence (without `--library-db` field renames are refused), or the unit or one that uses it links an object file (`{$L ..}`) that can use the old name (2.18, `const-casing` and `method-pascalcase`). A name that `{$EXTERNALSYM}` or `{$NODEFINE}` names keeps its spelling for the same reason: it belongs to a C header. The fix of `unused-unit-in-uses` leaves such a unit alone too: the linker can need the import.
- `arm-evaluation` -- `IfThen()` evaluates both arms, an if-expression one: the rewrite changes what runs. Where an arm dereferences what the condition guards (`IfThen(X <> nil, X.Name, '')`) the `ifthen-both-branches` warning says so: a possible access violation. The rewrite to `if X <> nil then X.Name else ''` is made only on request: `drag-lint lint <file> --db <db> --fix --fix-line <L> --fix-rule ifthen-both-branches --apply`.
- `result-may-differ` (2.7) -- the program could give another result for some input after the fix. Either the fix is a repair that changes the result on purpose (a loop bound, a missing `inherited`, an epsilon compare; these rules have `fix_tier` `possible` in `rules --json`), or it changes something only at some places (`FreeAndNil`, `const` on a parameter; see "Fixes that change a result" below), or it is a rewrite that keeps the result only for some operand types, and this place is not proved (see below), or nobody has shown yet that the result stays the same (`redundant-cast`, `interface-without-guid`, `enum-bare-read-scoped`, `unit-missing-from-uses`, `param-name-mismatch`, `inherited-bare`). It is written when the run names the rule: `--fix --fix-rule <rule> --apply`, with `--fix-line <L>` for one place; the summary then ends with `(possible fix: the result can change for some input)`.
- `text-may-be-wanted` (2.8) -- `commented-out-code` on a comment of several lines. Deleting it does not change the program, but it can be text
  somebody keeps on purpose. A batch lists it, `--fix-rule commented-out-code` deletes it, and only when every line is a statement: a
  block with prose, a licence, a `dl:ok`, a conditional or another comment inside, a doc comment and a block before a declaration stay.
  Comments of one line are `certain`, as before. A `//` line that is a part of a longer comment stays when the other lines would stay (2.18).
- `resolver-uncertain` -- `unwith` could not prove the `with` target.
- `nan-semantics`, `unordered-bounds`, `operand-type` -- `manual-min-max` over floating operands, unproven `EnsureRange` bounds, or operands not proven Integer / Int64.
- `inline-routine` (2.19) -- `manual-min-max` in a routine that the interface part declares `inline`: units that expand it would need `System.Math` too (hint H2443).
- `dcc-shape` -- an `ifthen-to-if-expression` statement shape the compiler cannot take.
- `stale-edit` -- the file changed since it was indexed: reindex and run again.
- `inline-operator` (2.19) -- `unused-unit-in-uses`, named in the message: the code meets a record of the unit that has an inline `class operator`, for example a parameter of that type that is given a number. The compiler calls the operator without a word in the source; without the unit it still compiles, but the call is not expanded (hint H2443).
- `declined` -- the fix does not handle the way this place is written: a loop inside the loop, two units to move on one line. Stderr says for each place what it is (2.8).

`--diff` names, for each possible rename, the command that carries its own proof, for example
`drag-lint rename --kind symbol --name uA.TBox.Tag --to FTag --plan --db <db>`.

Since 2.12 no fix writes `Assigned(..)` around the call of a function, which does not compile (E2036): `is-always-true` writes `(Next <> nil)`
there, and `nil-comparison` leaves the line as it is.

`contains-before-remove` reads the key once instead of twice. Since 2.12 it is certain only for a key that is a literal, a variable, a parameter, a
field or a constant. For a property, whose getter may do something, it is a possible fix.

## A fix that needs a unit (2.12)
`InRange` wants `System.Math`, so the fix also adds the unit to the uses clause of the implementation section, or of the interface section when
it is needed there. A unit, program or library without any uses clause gets one: below `implementation`, or below the heading of the program.
Several fixes of one run share it. When there is no place for a clause (an include file, a clause that comes from an `{$I}` file, or
`implementation uses X;` on one line) nothing is written, and stderr says `it needs the unit System.Math, and this file has no place for a uses clause`.

## The other doors
- RAD Studio: *Fix all in unit* and *Fix all in project* are a batch, *Fix it* is one finding on request; its summary says when the fix was `possible`.
- Editors over LSP: every *fix all* action takes `certain` rules only; the title of a single possible fix ends with `(possible fix: the result can change for some input)`. `source.addMissingImports` runs on save only if you switch that kind on in the editor.
- DL Console runs the command line shown, with the same tiers. No MCP tool writes a lint fix.

## Same result for every input (2.7)
A batch writes a rewrite only where the old and the new code give the same result for every input, also for nil, an empty string or list, a missing key, an exception, NaN, the ends of a type, and for the number and order of calls. The rules that need a proof at each place:

| rule | certain when | otherwise the result could differ because |
|---|---|---|
| `boolean-comparison-true`, `empty-conditional`, `collapsible-if`, `boolean-assign-if`, `boolean-result-returned-directly` | the conditions are Boolean, and where the fix writes `not (...)` they compare no floating-point numbers | for NaN the Win64 compiler gives `not (D > 1)` as False; a Variant holding 5 is not `= True` but `if V` runs; `and` over Variants reads both sides, as it does under `{$B+}` |
| `ifthen-both-branches` (two equal arms) | the condition runs no code and cannot raise, the arm is a variable | the condition and the second arm are no longer read |
| `nil-comparison` | the operand is a variable, field, parameter or array element of a class, interface, pointer or array type; no unit has its own `Assigned` (2.8) | `Assigned` takes no function result (E2036), and a property may run a getter; `F = nil` on a function variable calls the function, `Assigned(F)` does not |
| `redundant-assigned-free` | a variable of a class that inherits `Free` from TObject; no class helper in the project or the library has a `Free`, no unit has its own `FreeAndNil` or `Assigned`, and every used unit is indexed (2.8) | an own `Free` need not test nil, and the `Free` of a class helper also runs for nil |
| `nonminimal-bool` | no operand can be a Variant | `NullEqualityRule` can make `=` and `<>` both False |
| `manual-inrange` | whole-number variables and literals only | InRange rounds a Single to a Double and calls a function bound once |
| `ifthen-to-if-expression` | the target's type is known and no Variant, interface or record with operators; the types of both arms are known and fit each other | the two arms are first brought to one type: `TComponent` and `Pointer`, a Variant and an Integer, a class and an interface do not compile (E2010) |
| `identity-op` | a variable of type Integer or Int64 | `B + 0` of a Byte is an Integer, `V + 0` of a Variant makes a number of a text |
| `use-last-element`, `contains-before-remove` | the list is a variable or a field | a getter or function runs once instead of twice |
| `overwrite-before-read`, `dead-store-before-out-arg`, `write-only-local`, `self-assignment`, `identical-then-else` | the deleted expression cannot raise | `Q:= A div B` raises when B is 0, `X.Item` when X is nil |
| `uppercase-compare` | `UpperCase` / `LowerCase` with one argument | `AnsiUpperCase` folds accented letters, `SameText` only A to Z |
| `deprecated-rtl-function` | the argument is a PChar | of a PAnsiChar it gives an AnsiString |
| `explicit-default-property-reference` | the type of `X` in `X.Items[I]` is known, its nearest default array property is `Items`, no helper has another one, and no `with` stands around it (2.12) | a descendant with a default property of its own, or a class helper with one, takes `X[I]` over without a message; behind a pointer, or for a type parameter, `X[I]` does not compile |
| `empty-argument-list` | the call is a statement, stands before a dot or behind `raise`, or its value goes to a variable, result or parameter whose type is known and takes no routine, in every overload (2.12) | with an overload for a method reference `CreateTask(TWorker.Create, 'x')` does not compile (E2250), `CreateTask(TWorker.Create(), 'x')` does |
| `negated-condition-with-else` | the condition is a Boolean, ByteBool, WordBool or LongBool (2.12) | of a Variant that holds 5 both `V` and `not V` count as True; a record can have operators of its own |

The types come from the project index and, for RTL and third-party types, from the platform library; without them fewer places are proved.

## Fixes that change a result, at the places where they cannot (2.8)
Some fixes change what the program does on purpose, so their rule is `possible`. At many places nothing can change all the same: no other code reaches the local array of the loop, and nothing between `Enter` and `Leave` can raise. There the fix is `certain` and a batch writes it; everywhere else it stays `possible`. In `rules --json` these rules have `fix_tier` `auto-guarded`.

| rule | certain where | hostile cases that stay |
|---|---|---|
| `index-loop-to-for-in` | the body runs no code that could reach the array or list; or the array is a local nobody else has a pointer to and each pass reads its item before any other code runs; or the list is created here and never handed on. Items are no interfaces, Variants or records with operators | a call that resizes the field array; a second variable for the same array; an inner loop that reads again; a list class of the project; an array that starts at 1; a `Byte` counter; a write through a pointer |
| `bare-except` | the `try` part holds plain code, RTL conversions (`StrToInt`, ...), a list created here or `raise Exception.Create('...')` | a call of a routine, a property, the release of an interface, `raise` of an object that is no `Exception` |
| `uses-movable-to-implementation` | every unit with start-up or shutdown code that the moved unit brings in is brought in by an earlier unit of the same clause that stays | a class constructor, a global interface variable, a condition or an include in any uses clause on the way, a unit that uses this one back |
| `free-then-nil-to-freeandnil` | the variable is a local nobody else can see, and no `except` or `finally` around it reads it; or a private field that only ever holds a plain `TStringList`, `TList<T>`, `TMemoryStream` ... without an event handler | a field or global the destructor reads, a nested routine, an own `Free`, a class helper with a `Free`, a destructor that raises inside a `try` |
| `begin-end-pair-not-in-finally`, `criticalsection-not-released`, `unprotected-object-free` | only plain stores stand between the two calls: nothing can raise or leave | `div`, an index, a range check, a nil object, a setter, a Variant, a compared float (NaN raises on Win32), `-X`, `Exit`, another closing call first |
| `create-inside-try` | a local that gets a plain RTL list or stream, whose constructor cannot raise | a variable that already holds an object |
| `discarded-effect-free-result` | the called routine is one known body that cannot raise, and so are the arguments | `100 div N`, an index, a nil object or a nil Self |
| `missing-const-param` | only this unit can call the routine, and nothing in the body can change the variable the caller passed | a call that writes the global that was passed, a `var` parameter for the same variable, an interface, a routine used as a value |
| `method-could-be-static` | a private method that is only called without an object or through `Self` | a method pointer, a call through a function result |

A `--fix` run says on stderr what it holds back:
```
drag-lint: C:\src\uStore.pas:49 criticalsection-not-released: possible, not written: `10 div AValue` may raise
drag-lint: float-equality-comparison: 3 possible fix(es) not written: two values closer than the epsilon are equal afterwards. --fix-rule float-equality-comparison writes them.
drag-lint: C:\src\uSum.pas:31 index-loop-to-for-in not fixed: another for loop stands inside
```
The first form is one line per place of a rule that can be proved, the second one line for a rule that is certain nowhere, the third a place the fix cannot write (after 20 such places, one line per rule and reason with their number). `--rule X --enable X --fix` alone does not write possible fixes: add `--fix-rule X`.

What is assumed: other threads do not change a field, a global or a list between two statements of a loop, and no index is older than the files.
## The comment above a deleted statement (2.9)
The fixes of `overwrite-before-read` and `dead-store-before-out-arg` delete a statement. The comment directly above goes with it when it speaks of that statement alone: same indent, and after the statement comes a blank line, the next comment or the `end` of the block. It stays when it may speak of more or has another use:
- the next statement follows without a blank line, also the one that overwrites the value;
- it is the first comment of a block and no other comment follows;
- a review or tool marker (`dl:ok`, `NOSONAR`), a `TODO` or note, a heading, a ruler, old code, a `///` comment, a compiler directive or region next to it;
- the statement has a comment of its own at the end of the line, which stays too.
## Characters outside ASCII (2.9)

A file is read by its byte order mark; without one it is UTF-8 when its bytes are valid UTF-8, else the code page of Windows. It is
written back in the same encoding, mark included. Every fix counts columns in characters, so umlauts, Cyrillic or emoji in front of
the place do not move it. Up to 2.8.0 `uppercase-compare`, `begin-end-pair-not-in-finally`, `empty-conditional`,
`identical-then-else` and `unused-local` could write wrong text into such a file.

Checks before a file is written, also with `--no-compile-gate`:

- the text at the place is still the text the fix was made for;
- a fix that removes a named thing (a variable, a unit, a routine) removes exactly the name of the finding;
- a fix brings no characters above ASCII that the file does not hold (the text of your own rule may);
- every line outside the changed ones is the same as before;
- the encoding of the file has every character of the new text, and the file has no byte that is not valid in it.

A lint fix that fails a check is left out with a message, the others are written. A refactoring is one change: it ends with
`REFUSED (not-written)`, the name of the file and exit code 2, and no file is written.

When the encoding does not have a character, the message names the file, the character (`U+0416`) and its line. The encoding of a file
is never changed for you: save it as UTF-8, then run the command again.

Up to 2.8.0 `document --apply` wrote the words of an existing comment wrongly into a UTF-8 file when they had such characters.

Some fixes leave a line with such characters alone (`identical-then-else`, `trailing-whitespace`, `tab-character`,
`overwrite-before-read` and others): the finding stays, with the reason.

The line `fix: N certain, N possible` counts findings: two findings of one rule on one line are two.

## Overlapping fixes
`if A < B then M:= A else M:= B` is both `manual-min-max` and `ifthen-to-if-expression`. The more specific fix wins whatever the pass order: `manual-min-max` over `ifthen-to-if-expression`, `is-not-operator` over `nonminimal-bool`. The loser's row has `superseded_by` and no edit, and is not reported as deferred.

## What changed in the rules for 2.4
- `ifthen-to-if-expression` now also fixes `X := IfThen(C, 'a', 'b')` (both arms literals) to `X := if C then 'a' else 'b'`.
- `local-var-casing` accepts a trailing underscore (`Name_`, `Text_`): the casing is judged on the stem.
- `manual-min-max` writes `System.Math.Min(A, B)` qualified, so a `Min` of the unit itself can never take the call.

## What changed in the rules for 2.7
- `nil-comparison` is silent when the operand is a dynamic array: there `= nil` is the test for empty. Since 2.9 also for an element of a nested array (`Rows[0] = nil` with `Rows: TArray<TArray<Integer>>`).
- `local-var-casing` accepts `lName` in a unit where at least three locals and three quarters of all of them wear the `l` prefix.

## What changed in the rules for 2.12

- `is-not-operator` reports `not (X is C)` only where `C` can be the name of a class. `X is not Box.ItemClass` with a class reference does not compile (E2010, E2012), although `X is Box.ItemClass` does. The fix also needs an index that knows the class; without one the finding stays and the output says `not fixed: C is not known to be a class`.
- `redundant-parentheses` puts a blank where two words would join: `not(Up)` becomes `not Up`.
- `collapsible-if` keeps the `;` in front of a comment that ends on a later line. Two ifs in front of the `else` of a `case` are reported without a repair (2.20).
- `missing-begin-end` leaves a body alone when its `begin` or `end` would stand inside one branch of an `{$IFDEF}` block, also when the block is on one line (2.20).
- `ifthen-to-if-expression` is certain only when the types of both arms are known and fit each other, and no arm is a cast of an Int64 such as `TObject(I)`: there dcc32 stops with an internal error (F2084).

## Reaching it in the IDE
Fix all in project and Fix all in unit run the same batch: possible and suggestion rows are listed, not written. Fix it on one finding is a request.
