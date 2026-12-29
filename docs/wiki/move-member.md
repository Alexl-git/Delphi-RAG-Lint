# move-member

Moves one unit-level routine, constant or type from its unit to another unit of the same project, and adds the `uses`
entries every user of it needs. Reach for it when a declaration sits in the wrong unit and you cannot afford a broken
`uses` clause, a hidden uses cycle or a name that quietly binds to a different declaration after the move.

With `--to-unit` it moves a **unit-level** symbol: a routine, a `const` or a `type` declared in a unit's interface
section. With `--to-class` it moves a **class member** (a field, method or property) to another class, of the same unit or of another unit;
see [Moving a class member](#moving-a-class-member---to-class) below.

## Running it from the CLI

```
drag-lint move-member --name <unit.Symbol> (--to-unit <Unit> | --to-class <Class> [--via <Field>] [--widen-visibility])
                      (--plan | --apply [--project <X.dproj>] | --preview-json)
                      --db <db> [--json|--format json] [--no-backup] [--no-compile-gate]
                      [--platform <p>] [--rsvars <bat>] [--build-timeout <s>] [--build-in-project] [--library-db <L>|none]
```

Give exactly one of `--to-unit` and `--to-class`; `--via` and `--widen-visibility` only with `--to-class`.

`--plan` writes nothing and prints the plan: the uses entries added and the edits (a delete or an insert, per file and
line). `--preview-json` prints the same plan as `refactor-preview/1`: the files with unified hunks and the `apply_cmd`
that applies them (the bytes shown are the bytes `--apply` writes). `--apply` writes the edits of all files, or none.

`--apply` goes through the compile gate: baseline build, write under backups, build again; any compile error restores
every file byte for byte. The project is `--project`, else the database's own project, else the one that names the source
file. `--no-compile-gate` writes without a build. Reindex after a good apply.

Exit codes: 0 plan printed or applied; 1 the compile gate refused the write (nothing changed); 2 the plan was refused (the
code is printed), a usage error, or `--apply` with no project to build and no `--no-compile-gate`.

## What moves

* The declaration with the `///` lines directly above it goes to the end of the target's interface; a routine's body goes
  to the end of the target's implementation (before `initialization`, `finalization` or the final `end.`).
* A `const` or `type` takes its section keyword along; the keyword is deleted from the source when the symbol was the only
  declaration of its section.
* Every unit that names the symbol gains the target in its `uses` clause, in the section its reference needs. The target
  gains the project units the moved text names. **No `uses` entry is removed**, even one that becomes unused.

## What refuses

A refusal prints a stable code and one sentence naming the blocker.

| code | why |
|---|---|
| `bad-request` | no symbol or no target unit given, or the target is the source unit |
| `no-target` / `ambiguous-target` | no unit-level symbol of that name, or several (overloads) |
| `no-target-unit` | the target is not a unit of the index |
| `not-unit-level` | a class member, field, parameter or local (a class member moves with `--to-class`) |
| `implementation-only` | declared in the implementation section only |
| `type-with-methods` | a type whose methods have bodies |
| `name-clash` | the target unit already declares that name |
| `not-visible` | the moved text names something private to the source's implementation section |
| `uses-cycle` | a `uses` entry the plan adds would close a cycle of interface uses (the chain is named) |
| `dfm-reference` | a form names the symbol (an event handler keeps its unit) |
| `ambiguous-reference` | a reference of that name is unresolved, or resolved with less than certainty |
| `caller-outside-index` | an edit would land outside the project's folders or in a file that is not on disk |
| `stale-file` | a file the plan edits changed since it was indexed: reindex |
| `ambiguous-reference` / `unparsed-site` (code that this build leaves out) | the name, or a value of the enumeration, stands in a branch or an include file that the index did not read (`ambiguous-reference`), or the moved text itself has such a branch or an include directive (`unparsed-site`). The refusal names the file and the line |
| `unparsed-site` | a unit layout the planner cannot read with certainty (no implementation line, no final `end.`, a `uses` in an include, a reference written `Source.Name`), or a text that means something else in another unit: an `{$IFDEF X}` whose X the unit defines for itself, an `external` routine of its `{$L x.obj}` (2.11) |

A call of **another** routine that has the same name and is written unit-qualified (`uOther.Clash(1)`) does not make the
move ambiguous: the index binds it, and the move proceeds.

## Limits

* RTTI string references to the symbol are not detected; a `.dpk` that lists the units refuses.
* Comments other than the `///` lines directly above the declaration are not carried along.
* An overloaded routine refuses (`ambiguous-target`); there is no overload selector yet.
* Names the index cannot resolve (library units without a library index) make the target gain every non-project unit the
  source uses in that section: always compilable, sometimes with a `uses` entry left over.

## Moving a class member (`--to-class`)

`--name` is the member's qualified name, `unit.TFoo.Member` (a generic class may be written without its type
parameters); `--to-class` is the class it moves to, `TBar` or `unit.TBar`. The planner picks one of two shapes, and
neither edits a caller:

* **pull-up** -- the target is an ancestor of `TFoo` in the index. The declaration (with its `///` lines) moves into the
  ancestor, in front of its `end;`, under its own visibility keyword (`public`, `protected`, ...). A method's
  implementation stays where it is; only its header is requalified (`TFoo.Bar` -> `TBase.Bar`). Fields, methods and
  properties can move up.
* **delegate** -- the target is the type of a field of `TFoo` (`FBar: TBar`). `TBar` gains the declaration (`public`) and
  the body; `TFoo` keeps the method, whose body becomes one call through the field (`Result := FBar.Bar(A, B);`). Only
  methods delegate. When several fields have the target type, name one with `--via FBar`.

`--json` adds `target_class` and `mode` (`pull-up` or `delegate`) to `move-member/1`; the plan text shows `mode:`.

### Target class in another unit

The target class may live in another unit of the project (2.1), when it is declared in that unit's interface section:

* **pull-up across units** -- the declaration moves into the ancestor as above, and so does the implementation: it leaves
  the member's unit and goes to the end of the ancestor's implementation (before `initialization`, `finalization` or the
  final `end.`), its header requalified.
* **delegate across units** -- the field type's unit gains the declaration and the body; the member's unit keeps the
  one-line delegate.
* The target's unit gains the `uses` entries the moved text needs: a unit the **declaration** names goes into its
  interface `uses`, a unit only the **body** names into its implementation `uses` -- enough to compile, and an
  implementation entry never closes an interface cycle. An interface entry that would close a cycle refuses
  `uses-cycle` with the chain (`uBar -> uFoo -> uBar`). A new `uses` clause is written when the unit has none in that
  section. No entry is removed from the member's unit. Callers are not edited: an inherited method needs no `uses` entry.
* **Visibility.** In one unit `private` is visible to the whole unit; across units it is not. A pull-up of a `private` or
  `strict private` member that something outside the moved text uses, or of a `protected` member used outside the
  methods of the target's descendants, refuses `visibility` and names the user. `--widen-visibility` declares the member
  `public` in the target instead; the plan prints `visibility: private -> public` (and `--json` a `visibility` field).
  The flag also widens a `strict private` member used by a staying member in a one-unit pull-up. A delegate needs no
  widening: the class keeps its member.

| code | why |
|---|---|
| `not-class-member` | the symbol is not a field, method or property of a class (use `--to-unit`) |
| `no-target-class` | no class of the target name, or several (qualify it as `unit.TBar`) |
| `not-related` | the target is neither an ancestor of the class nor the type of one of its fields |
| `cross-unit` | the target class is declared in the implementation section of another unit, or in a file that is not a unit |
| `generic-class` | the member's class or the target has type parameters |
| `unsupported-member` | a constructor, destructor or class method; or a field or property sent to a class that is not an ancestor |
| `virtual-chain` | the member is `virtual`, `dynamic`, `abstract`, `override`, `reintroduce` or a `message` handler, or its body calls `inherited` |
| `published` | the member is `published`, or has default visibility in a form unit (the form reader binds it by name) |
| `dfm-reference` | a `.dfm` names the member (an event handler, a component) |
| `visibility` | a pull-up of a member declared before any visibility keyword, or of a `strict private` member that a member which stays uses; across units also a `private` member used outside the moved text, or a `protected` one used outside a method of a descendant of the target (pass `--widen-visibility` to make it `public`) |
| `not-visible` | across units: the moved text names a routine, type or variable of an implementation section, a symbol of the program file, or a `private` / `protected` member of a class outside the target's ancestor chain. In one unit too: the declaration names a type or constant that is declared below the target class, and a declaration sees only what stands above it (2.11) |
| `uses-cycle` | across units: the interface `uses` entry the target's unit needs for the declaration would close a cycle (the chain is named) |
| `name-clash` | the target, one of its ancestors or one of its descendants already declares that name |
| `self-use` | the moved text uses a member that stays behind (in `TFoo`, or in a class between `TFoo` and the target); in a delegated body also `Self`, a `TObject` method, or a bare name that may come from an ancestor outside the index |
| `ambiguous-via` | several fields have the target type (pass `--via`), or the `--via` field is not one of them |
| `ambiguous-target` | the member is overloaded |
| `caller-outside-index` / `stale-file` / `unparsed-site` | as for a unit-level move; `unparsed-site` also when the member shares a line or a name list (`A, B: T`, on one line or on several) with another declaration, has no implementation in its own file, or the target's `end;` shares its line |

**A limit of the order in `uses`.** New entries go to the end of the clause. When a body moves that calls a name two units have (`FindClose` of
`Windows` and of `SysUtils`), the new last unit wins and the text may not compile. The compile gate finds this and nothing is written; with
`--no-compile-gate` you find it at the next build.

**What to expect in real code (2.11, measured on four open source projects).** Of 250 pairs asked per project, 13 to 53 pull-ups were allowed, but at
most 5 moves to the class of a field: almost every body uses something of its own class. Expect `--via` to refuse, and use it for routines that work
on the field alone.

The name checks are textual over the moved text (comments and strings masked), so a local that carries a staying
member's name refuses too: the planner never guesses.
## Reaching it in the IDE

Put the caret on the declaration (a unit-level routine, constant or type) and choose drag-lint > Refactor > Move Member... The dialog opens
with the qualified name of the symbol at the caret and a Target unit list filled from the units of the project's index. Preview shows
the declaration leaving its unit, the body arriving in the target, and every `uses` change in the other units, or the refusal
with its code. Apply stays disabled until the preview matches the current symbol and target. Apply goes through the compile gate and
never saves for you: if a unit it edits has unsaved changes the dialog says so and writes nothing; save it, then Apply. After Apply the
editor reloads the changed files.

The **Move** list switches the dialog between `to unit` (the Target unit list, as above) and `to class` for a class member:
the caret on a method, field or property gives its `unit.TFoo.Member` name, the **Target class** list offers the ancestors of
that class and the class types of its fields, and the optional **Via field** names the field to delegate through when several
have the target type (`--to-class` / `--via`). The field that does not belong to the chosen mode is greyed out, and changing
the mode asks for a new Preview.

## From an assistant

The MCP tool `move_member` (arguments `name`, `to_unit` or `to_class`, optional `via`) runs `move-member --preview-json`
and never applies: it returns the `refactor-preview/1` document, and the `apply_cmd` in it is run on the command line.
