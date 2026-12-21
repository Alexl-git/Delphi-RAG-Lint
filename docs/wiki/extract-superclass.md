# Extract a superclass from members of a class

`extract-superclass` pulls chosen members (fields, methods, properties) of a class up into a NEW base class declared in the same unit. The class then inherits from the new base, and the new base inherits what the class inherited before. The change is one set of guarded text edits; nothing else in the project is touched.

```
drag-lint extract-superclass --class <unit.TFoo> --name TFooBase --members FCount,Calc,Count --plan --db <db>
drag-lint extract-superclass --class <unit.TFoo> --name TFooBase --members FCount,Calc,Count --preview-json --db <db>
drag-lint extract-superclass --class <unit.TFoo> --name TFooBase --members FCount,Calc,Count --apply --project <X.dproj> --db <db>
```

Exit: 0 plan printed, or applied and built. 1 the compile gate refused and the file was rolled back. 2 refused (a named code), bad flags, or a rollback that failed.

## What the plan does

- Inserts `TFooBase = class(<former ancestor>)` on the lines in front of the class, holding the pulled declaration lines verbatim, grouped by visibility (default-visibility members first, without a keyword). Directives such as `virtual` move with the declaration.
- Deletes the pulled declaration lines from the class.
- Renames the class qualifier of each pulled method's implementation header (`TFoo.Calc` becomes `TFooBase.Calc`).
- Changes the class heritage: `class` becomes `class(TFooBase)`, `class(TAnc, IFoo)` becomes `class(TFooBase, IFoo)`.

A name in `--members` pulls every overload of that name. Comments in front of a pulled member stay behind; a trailing comment on its line moves with it.

## Refusals

A refusal names a code and exit 2; nothing is written. `--preview-json` prints the code in `refused.code`.

`bad-request`, `no-target`, `ambiguous-target`, `stale-file` (the file changed since it was indexed: re-index), `name-taken`, `generic-class`, `nested-class`, `form-streaming` (a pulled member is published in a unit with a .dfm: the form reader binds it by name), `reads-staying-member` (a pulled member reads, writes or calls a member that stays; it would not compile in the base), `private-used-by-staying` (a pulled private member is used by a member that stays), `interface-split` (the methods implementing one interface would split between the base and the class), `names-own-scope`, `unparsed-shape` (a directive inside the class, an attribute line, a class helper, an implementation in another file, ...), and `outside-roots` (with `--project`: the class's file lies outside the project's own roots, so a vendor or shared unit is never rewritten).

## Apply

`--apply --project <X.dproj>` writes the file through the compile gate: the project builds before and after, and a failure rolls the file back (exit 1). The gate leaves a `.BCK<n>` backup unless `--no-backup`. `--no-compile-gate` writes the plan without building and without `--project`; use it only when the project cannot be built here. Re-index the project afterwards.

## Not in this release

A base class in another unit, generic classes, nested classes and helpers are refused. A private member used by a staying member is refused rather than widened to protected.

## From an agent

The MCP tool `extract_superclass` (arguments `class`, `name`, `members`, optional `db`) returns the same `refactor-preview/1` document as `--preview-json`. It never writes; to apply, run the `apply_cmd` it returns.

## In the IDE: drag-lint > Refactor > Extract Superclass...

Put the caret on the class name and choose the menu item (the editor context menu has it too). The dialog opens with three fields:

- **Class**: the class at the caret (`--class`, `unit.TFoo`).
- **Base class**: the new name, suggested as the class name plus `Base` (`TFoo` gives `TFooBase`; `--name`).
- **Members**: a check list of the fields, methods and properties of the class from the project index, none ticked; tick the ones to pull up (`--members`). Preview refuses to run with none ticked.

Preview shows the engine's diff (the new base class in front of the class, the moved members, the changed class head) or its refusal code as text; Apply writes it through the compile gate and reloads the changed file. Apply needs the active project (`.dproj`) and a saved unit: with unsaved changes it refuses and writes nothing. Change a field after Preview and Apply is off until the next Preview. The list is read from the index, so re-index after you add members.