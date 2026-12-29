# create-overload

Adds a second routine of the same name with another parameter list, whose body calls the original. Reach for it when a
routine needs a shorter form (the common values filled in) or a form that takes another type (the conversion written once),
and you want every existing call to keep meaning exactly what it meant.

## Running it from the CLI

```
drag-lint create-overload --name <QName[/N]> [--line <L>] --signature "<parameter list>" [--body-args "<a,b>"] --db <db>
                          (--plan | --apply --project <X.dproj> | --preview-json)
                          [--platform <p>] [--rsvars <bat>] [--build-timeout <s>] [--build-in-project] [--library-db <L>|none]
                          [--no-compile-gate] [--no-backup] [--json]
```

* `--name` is the existing routine, qualified (`Unit.TClass.Method` or `Unit.Routine`). Several overloads: add `/N`, N = the
  parameter count, or the types when two have the same count (`"Unit.TClass.Grow(Integer, string)"`); `--line` takes a line of the
  heading or of the body instead.
* `--signature` is the new parameter list as you would declare it, without parentheses (`A: Integer`, `const S: string`;
  `""` for none).
* `--body-args` is what the new body passes to the original, one value per parameter of the ORIGINAL, comma separated. An
  empty entry means "the new parameter of the same name". A value is a literal, a constant, a new parameter of exactly the
  original's type, a typecast to it, or a call of a function the index declares with exactly that result type. A comma
  inside parentheses does not separate: `A,Abs(B, 2)` is two values.

Example. `Grow(A, B: Integer)` gets a one-parameter form:

```
drag-lint create-overload --name Calc.TCalc.Grow --signature "A: Integer" --body-args "A,1" --plan --db calc.sqlite
```

adds `overload;` to the declaration, in front of `inline`, `static` and the other directives as the compiler wants it (and the implementation header, when the routine has no separate declaration), the new
declaration after it, and the new routine after the old one: `function TCalc.Grow(A: Integer): Integer; begin Result := Grow(A, 1); end;`.

`--plan` writes nothing and prints the edits. `--json` prints a `create-overload/1` document (`target`, `existing`, `new`,
`body_call`, `edits`, `call_sites`, and `refused` with `code` and `reason` when refused). `--preview-json` prints
`refactor-preview/1` (the files, the unified hunks, the exact `apply_cmd`) and writes nothing. `--apply` writes through the
compile gate: baseline build, write under backups, build again, and every file is restored byte for byte if either build
fails. Without `--project` it needs `--no-compile-gate` (write unbuilt).

Exit codes: 0 plan printed or applied; 1 the compile gate refused or rolled back; 2 the plan is refused (the code is
printed), or a usage error.

## What refuses

Each refusal has a named code, and the same shape without the blocker gets a plan.

| code | why |
|---|---|
| `ambiguous-call` | an existing call of the overload set would become ambiguous (the compiler's E2251: default parameters overlapping the new list), or it would silently move to the new overload, or the plan cannot prove it stays; an unresolved reference of the name; the routine used as a value |
| `overload-collision` | the new parameter list equals one of the set's, or that of a routine of the same name in an ancestor class (the project index, then the library index); also when the routine has no `overload` yet and a used unit has a routine of that name: the compiler would then look at both |
| `published-method` | a published method, a method of an unlabelled section of a class with an ancestor (it may be published under `{$M+}`), or a method a `.dfm` binds as an event handler |
| `message-method` | a `message` method |
| `interface-method` | declared in an interface, linked to one by dispatch, or named by an interface the class implements (also one only the library index holds); without a library, an implemented interface the project index does not hold |
| `override-family` | a virtual / override family of more than one member, or one the index cannot see whole |
| `external` | an `external` routine |
| `unproven-conversion` | a `--body-args` value the index cannot prove has the original parameter's type |
| `unparsed-site` | a header or call the planner cannot read with certainty (generic, a one-line routine) |
| `unread-branch` | the name stands in a branch of a conditional that the index did not read, or in an include file, in a unit that can reach the routine: a call there could go to the new overload |
| `outside-roots` | the routine is in a unit outside the project's folder |
| `bad-request`, `no-target`, `ambiguous-target` | wrong argument count, unreadable list, no such routine, or an overload set without `/N`, types or `--line` |
| `stale-file` | a file changed since it was indexed: reindex and run again |

## Limits

Overload resolution is approximated: parameter types are compared as text, and an argument is proved by a variable or
parameter the index types, or a literal of a known family (number, string, boolean). `Variant`, untyped and generic types never
prove a call stays. The calling convention and other directives of the original are not copied. Ancestors neither index holds are not
walked, unless the library index holds them (2.2: with `--library-db` the walk over ancestor classes and implemented interfaces goes
on in the library). The compile gate stays necessary: it catches what the proof rules do not.

## In the IDE

Choose drag-lint > Refactor > Create Overload... (or the same item in the editor's drag-lint submenu) with the caret on the
routine name. The dialog opens with the qualified name filled in; for one routine of an overload set add `/N`
or its types, `(Integer, string)`. Type the new
parameter list (for example `A: Integer`) and, optionally, the arguments the new body passes to the original (for example
`A,1`). Preview shows the new declaration, its implementation and the `overload;` added to the original, or the refusal and its
code. Apply stays disabled until the preview matches the values in the boxes; it runs the compile-gated `--apply` for the active
project, so it builds before and after. It never saves for you: if the target unit has unsaved changes the dialog says so and
writes nothing; save it, then Apply. After Apply the editor reloads the changed file. Without an open project the command says so
and does not open.

## In an assistant

The MCP tool `create_overload` (arguments `name`, `signature`, `body_args`, `db`) is plan-only: it runs the verb with
`--preview-json` and returns the `refactor-preview/1` document. It cannot write a file; to apply, run the `apply_cmd` it
returns on the command line.
