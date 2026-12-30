# change-signature

Adds, removes or reorders one parameter of a routine, at its declaration, its
implementation header and every certain call site, or refuses with a named
reason. Reach for it when a signature has to change and you want every caller
rewritten by the index instead of by hand.

## Running it from the CLI

```
drag-lint change-signature --name <QName[/N]> [--line <L>] (--add "<decl>=<default>" [--position <N>] [--keep-default] | --remove <param> | --order a,b,c) --db <db> [--plan | --apply] [--json] [--no-backup] [--no-compile-gate] [--project <X.dproj>]
```

Exactly one operation per run:

| Flag | What it does |
|---|---|
| `--add "<decl>=<default>"` | New parameter, e.g. `"pTag: string='x'"`. The value after the first `=` is written at every call site. `--position N` places it (1-based, default last). `--keep-default` also declares it with that default (only when it is last). |
| `--remove <param>` | Removes a parameter and the matching argument at every call site. Refused when the body reads it. |
| `--order a,b,c` | The same parameters in a new order, every name exactly once. Arguments move with their parameter. |

`--name` is the qualified routine name (`Unit.TClass.Method` or `Unit.Routine`);
for an overload set add `/N`, the parameter count: `Unit.TClass.Ov/2`. Overloads with the same number of
parameters are told apart by their types, `"Unit.TClass.Ov(Integer, string)"`, or by `--line`, the line of the
heading or any line of the body. The refusal of an ambiguous name lists each overload with its line and types.

Without `--apply` the verb prints the plan and writes nothing (`--plan` says so
explicitly). `--json` prints one document (`change-signature/1`): `refused`,
`refusal` (the stable code), `reason`, `before`, `after`, `callSites[]`,
`edits[]`, and `notSeen[]` when there is any. `--apply` writes every file or none, and builds the project first:
`--project <X.dproj>`, else the project that names the unit; a rewrite that does
not build is rolled back (exit 1). `--no-compile-gate` writes without building.

Exit codes: 0 a plan was printed or the change was applied; 1 the compile gate rolled the write back;
2 incomplete request, missing index, no project to build, or a refusal.

## What it refuses

A refusal exits 2 and prints `REFUSED (<code>): <reason>` on stderr, naming a
file and line. It never guesses.

| Code | Meaning |
|---|---|
| `no-target`, `ambiguous-target` | No such routine, or an overload set without `/N`, types or `--line`. |
| `ambiguous-caller` | A call edge to the routine that is not certain, or an unresolved reference that carries its name. On an index built without the platform library the refusal adds `hint: re-index with the platform library: drag-lint index --project <dproj> --library-db <library db>` (also the `hint` field of `--json`); with the library built in, there is no hint. |
| `method-pointer` | The routine is used other than as a call (`@Routine`, an event assignment, a property accessor). |
| `dfm-handler` | A `.dfm` binds an event to the routine. |
| `overload-collision` | The new signature equals a sibling overload's, or it takes a number of arguments that a call of a sibling (or a changed call) has, so that the call could go to the other routine and still compile. Siblings are the overloads of the class, of its ancestors and descendants, and for a routine of no class those of the other units. |
| `unread-branch` | The name stands in a branch of a conditional (`{$IFDEF X}`) that the index did not read, or in an include file, in a unit that can reach the routine: a call there would keep its old arguments. The refusal names the line; change that place by hand, or index the project with the defines of that branch. |
| `override-family`, `interface-method` | `virtual`, `dynamic`, `override`, `abstract`, `message`, or a method of an interface or of an interface the class implements. |
| `external` | An `external` routine. |
| `caller-outside-index` | An edit would land outside the project's own folders. |
| `param-read` | `--remove` of a parameter the body reads. |
| `argument-has-call` | An argument holding a call would be dropped, or two of them would change places. The same holds for an argument that changes something when it is read: a call without brackets (`Src.NextNo`) or a property whose getter does more than answer. When two arguments change places and one of them changes something, the other one has to be a constant. The refusal names the call and what it changes. When that is not known (a virtual method, a routine in no index), it says so and changes nothing; with the library index in the run (`--library-db`) more is known. |
| `omitted-argument`, `unparsed-site` | A call omits a defaulted argument the new order needs, or a site cannot be read with certainty (generic call, bare `inherited`, attribute on a parameter, nested sites). |
| `stale-file` | A file the plan edits changed since it was indexed: reindex and run again. |
| `bad-request` | Unknown parameter, not a permutation, a parameter without a default after defaulted ones, or an added parameter whose name a member already uses: a parameter, a local or any name its body reads, `Result` of a function, `Self` of a method. |
| `family-mismatch` | The routine and an interface member are one family under two names (a method resolution clause `procedure IFoo.Bar = Baz`), a delegated (`implements`) answer, or members with other parameter counts. |
| `comment-in-list` | A comment the rewrite would lose: any comment in a rewritten header's parameter list, a `//` comment or a directive in a rewritten argument list, a comment on an argument that is removed, or one between the routine name and its `(`. |

## Known limits

* A block comment inside a kept argument moves with that argument (`Mix(1 (* a *), 2)` reordered is
  `Mix(2, 1 (* a *))`); every other comment in a rewritten list refuses (`comment-in-list`) -- none is dropped.
* A call whose arguments span several lines is rewritten onto its first line.
* An unresolved reference carrying the routine's name refuses the plan, unless its unit reaches no unit of the
  routine: a common name on a large index can refuse a change that would have been safe.

## Units outside the index

A used unit that neither index holds could contain a caller or an override. It is searched in the folders of the
indexed files and on the search path of the project (`--project`, or the project beside the index), and it is read,
with the units it uses:

* it names the routine: `family-outside-index`, with the unit and the file;
* it does not: the plan goes on;
* it is found nowhere: the plan goes on and says so, `not seen: X (File.pas:line)`. Such a unit has no source, or
  the project does not compile. A call in it would normally no longer compile. When the change could turn an old
  call into another valid one (a new order, or a parameter in front of others with a default), the plan is refused
  until `--project` tells where to look.

A routine only its own unit can see (private, or of a class in the implementation section) needs none of this.
* A routine that answers an interface member through a method resolution clause (`procedure IFoo.Bar = Baz`)
  is refused (`family-mismatch`) from either end; such a family is not rewritten.

## Reaching it from an AI client

The MCP tool `change_signature` returns the same plan (`--plan --json`) and
never writes: pass `name` and exactly one of `add`, `remove`, `order`
(`position`, `keep_default` optional). Apply from the command line.

## In the IDE: Change Signature...

`drag-lint > Refactor > Change Signature...` (also in the editor's drag-lint context menu) opens one dialog on the routine
under the caret. The grid lists its current parameters:

* **Add** appends a row: type the declaration (`pTag: string`) and, in the second column, the value every existing call
  receives (`'x'`). **Keep default** (only when the new parameter is last) also writes the default into the declaration.
* **Remove** drops the selected row. **Up** and **Down** move it.
* **One operation per Apply** -- the verb plans one at a time. After the first change the other buttons switch off (after
  a move only Up and Down stay, after an add only the new row can move or go, after a remove only Reset); **Reset**
  starts again. Do the next change by opening the dialog again.

**Preview** runs the verb with `--preview-json` (the `refactor-preview/1` document): the changed files and their
hunks, byte for byte what Apply writes, or the refusal with its code in the banner (for example
`family-outside-index`). **Apply** runs the preview's own `apply_cmd` through the compile gate (it needs a project:
the active project is passed), then reloads the editors it changed. It never saves for you: a target file with unsaved
changes refuses Apply. The platform library index is passed so an added parameter type's unit is narrowed correctly.
## What it needs

An index of the project: `<project folder>\_D-RAG\<project file>.sqlite`
(`drag-lint resolve-dbs --project <X.dproj>`). Reindex after editing.

## Example

```
drag-lint change-signature --name Orders.TOrder.Total --add "pRound: Boolean=True" --db Shop\_D-RAG\Shop.sqlite
drag-lint change-signature --name Orders.TOrder.Total --add "pRound: Boolean=True" --db Shop\_D-RAG\Shop.sqlite --apply --project Shop\Shop.dproj
```

The first prints the edits; the second writes them and builds `Shop.dproj`.
