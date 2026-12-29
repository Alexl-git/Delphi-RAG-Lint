# Extract a superclass from members of a class

`extract-superclass` pulls chosen members (fields, methods, properties) of a class up into a NEW base class declared in the same unit, or (2.2, `--base-unit <Unit>`) in a new unit of its own or in an existing unit of the index. The class then inherits from the new base, and the new base inherits what the class inherited before. The change is one set of guarded text edits; nothing else in the project is touched.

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

## Generic, nested and helper classes (2.2)

- A generic class `TBox<T: class> = class(TAnc)` gets `TBoxBase<T: class> = class(TAnc)` (the constraints repeated) and inherits `TBoxBase<T>`; the headers become `TBoxBase<T>.Get`.
- A class nested in another type gets its base in the same nested type block, at the class's indent; the headers become `TOuter.TInnerBase.Deep`.
- A class helper `TH = class helper for TX` gets `THBase = class helper for TX` and becomes `TH = class helper(THBase) for TX` (an existing helper ancestor moves to the base). A record helper is not a class and is not found.

## A base class in a new unit (2.2)

```
drag-lint extract-superclass --class <unit.TFoo> --name TFooBase --members FCount,Calc --base-unit FooBase --apply --project <X.dproj> --db <db>
```

The new unit `FooBase.pas` is written next to the class's unit. Its interface holds the base class and uses the class's unit's interface uses; its implementation holds the pulled method bodies and uses the rest of that unit's uses. The class's unit loses the pulled declarations and bodies and uses the new unit; with `--project` the `.dpr` and `.dproj` register it. The gate writes all files, and creates the unit, in one run: all or nothing.

It refuses when the new unit could not compile or would change what compiles: `names-source-unit` (a pulled declaration or body names something declared in the class's unit, or the base's ancestor is declared there: the new unit cannot use that unit back), `visibility-narrows` (a pulled private or protected member is used in the class's unit outside the class: declared in another unit it would be hidden there), `base-unit-exists` (a file of that name the index does not know), and a generic, nested or helper class (`generic-class`, `nested-class`, `unparsed-shape`), or a class in a program or in the implementation section.

### Into an existing unit

When `--base-unit` names a unit the index knows, nothing is created. The unit gets the base class as a `type` block in front of its `implementation`, the pulled method bodies in front of its `initialization` (or `end.`), and every uses entry of the class's unit that the pulled code needs and it lacks (2.3: a unit only the pulled bodies need goes to its implementation uses, or stays there when it already lists it; a library unit is judged by the pulled declarations: one that names only built-in types and project symbols needs none in the interface). The class's unit uses it. It refuses with `base-unit-cycle` when that unit already uses the class's unit through interface uses, or when an entry it would gain uses it through interface uses (the message names the unit); with `unparsed-shape` when it lists a unit the pulled DECLARATIONS need in its implementation uses only (a unit only the pulled bodies need is not refused). The project files are not touched (the unit is already in the project).

## Refusals

A refusal names a code and exit 2; nothing is written. `--preview-json` prints the code in `refused.code`.

`bad-request`, `no-target`, `ambiguous-target`, `stale-file` (the file changed since it was indexed: re-index), `name-taken`, `generic-class` and `nested-class` (with `--base-unit` only), `form-streaming` (a pulled member is published in a unit with a .dfm: the form reader binds it by name), `reads-staying-member` (a pulled member reads, writes or calls a member that stays; it would not compile in the base), `private-used-by-staying` (a pulled private member is used by a member that stays, also in a branch or an include file left out of this build), `base-unit-cycle` (an existing base unit would close a uses cycle), `interface-split` (the methods implementing one interface would split between the base and the class), `names-own-scope`, `unparsed-shape` (a directive inside the class, an attribute line, a class helper, an implementation in another file, a branch left out of this build or an include directive in a pulled method's body, ...), and `outside-roots` (with `--project`: the class's file lies outside the project's own roots, so a vendor or shared unit is never rewritten).

## Apply

`--apply --project <X.dproj>` writes the file through the compile gate: the project builds before and after, and a failure rolls the file back (exit 1). The gate leaves a `.BCK<n>` backup unless `--no-backup`. `--no-compile-gate` writes the plan without building and without `--project`; use it only when the project cannot be built here. Re-index the project afterwards.

## Not in this release

`--base-unit` takes plain unit-level classes only; an existing base unit must be a `.pas` file of the index. A private member used by a staying member is refused rather than widened to protected. The MCP tool `extract_superclass` takes `base_unit` and plans only; it never writes.

## From an agent

The MCP tool `extract_superclass` (arguments `class`, `name`, `members`, optional `db`) returns the same `refactor-preview/1` document as `--preview-json`. It never writes; to apply, run the `apply_cmd` it returns.

## In the IDE: drag-lint > Refactor > Extract Superclass...

Put the caret on the class name and choose the menu item (the editor context menu has it too). The dialog opens with three fields:

- **Class**: the class at the caret (`--class`, `unit.TFoo`).
- **Base class**: the new name, suggested as the class name plus `Base` (`TFoo` gives `TFooBase`; `--name`).
- **Members**: a check list of the fields, methods and properties of the class from the project index, none ticked; tick the ones to pull up (`--members`). Preview refuses to run with none ticked.

Preview shows the engine's diff (the new base class in front of the class, the moved members, the changed class head) or its refusal code as text; Apply writes it through the compile gate and reloads the changed file. Apply needs the active project (`.dproj`) and a saved unit: with unsaved changes it refuses and writes nothing. Change a field after Preview and Apply is off until the next Preview. The list is read from the index, so re-index after you add members.