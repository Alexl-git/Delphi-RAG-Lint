# Rename Symbol...

Renames a symbol across the whole indexed project. Reach for it instead of
a text find/replace when a symbol appears in many units, so every
reference is updated together.

## Reaching it in the IDE
drag-lint > Refactor > Rename Symbol...

Keyboard shortcut: Ctrl+Alt+R.

**Which symbol the dialog opens with (1.69).** `Symbol qname` is filled in only when
the index is certain which symbol the caret is on: a use the index has bound, the
name in a declaration or an implementation header, or a parameter of the routine.
Otherwise the field holds the bare identifier and the output box says why; type the
qualified name, or click Preview: with a bare name it changes nothing and lists the
candidates. The dialog refuses to pick when

- the file is not in the project index, or the editor text differs from the saved file
  at the caret (save first);
- the index has not bound this use (put the caret on the declaration instead);
- the symbol belongs to a library;
- the qualified name also names another parameter or local: two overloads that both have
  a parameter `X` share `Unit.TClass.Method.X`, and a rename by name would change both.

The LSP's `textDocument/rename` and `prepareRename` follow the same rule.

The dialog passes the platform library index to Preview and Apply (`--library-db`), the
one the other menu commands use. Without it Apply refuses every symbol that is not local
to a routine (`no-library`).

**The preview (2.1).** Rename uses the same dialog as every drag-lint refactoring. Fields at the top: `Symbol qname`,
`New name` and the `Write .bak backup before applying` box (an older backup stays: [Backup copies](Refactoring.md#backup-copies)). **Preview** runs `rename ... --preview-json` and lists every file the
rename would rewrite, one row per file, with its change hunks (`@@ -old +new @@`) beside it: what you see is the bytes
Apply writes. A rename the engine could not prove is shown as a refusal and Apply stays disabled. Editing a field after
Preview disables Apply until you Preview again, and Apply refuses while a file it would rewrite has unsaved changes in the
editor (save it first; the dialog never saves for you). Apply runs the preview's own command line, so a rename of a unit that
several projects compile covers every owner, as the CLI does.

**A unit has its own command.** This one takes the symbols inside a unit. The name of a unit is also the name of its file:
[Rename Unit...](Rename-Unit.md) (`rename --kind unit`) changes both.

**One rename after the other (2.9).** Apply writes the source files, not the index, so the plugin queues an index run for
the project right after it. A Rename Symbol asked for while that run is open waits for it: the status bar shows
*Rename Symbol waits until the index knows the last change...* and the dialog opens as soon as the index is ready (after
60 seconds at the latest).

## Running it from the CLI
The feature map's Mechanism column marks this row "delegates" -- the menu
item runs the CLI `rename` verb rather than an in-process edit:
```
drag-lint rename --kind symbol --name <QName> --to <New> [--json] [--apply|--no-backup] --db <db>
```

`--apply --json` writes and answers with one `drag-lint/apply-result/1` document: `applied`, `edits`, `files`, or `applied: false` with the reason in `refused` and exit code 1 or 2 ([JSON output](JSON-Output.md)). Without `--apply`, `--json` lists the edits. (2.12)
Two related forms also exist: `--kind param --in <F> --line <L> --col <C> --to <New> [...]` for a routine-local parameter/var rename, and
`--qname <Foo.TBar.Baz> --to <NewName> [--db PATH] [--dry-run] [--no-backup]`.
A parameter can be named at its place in the heading (class, record, interface, interface section) as well as in the
implementation; both headings and the body change together, and an overload with other parameters stays as it is (2.11).
`<param name="...">` and `<paramref name="..."/>` in the `///` comment directly above each of these headings change with it. The words of the text
stay, and so do the headings of other classes (the ancestor, an override, an interface): rename the parameter there too, with one call for each.
A local name is renamed in its own scope (2.12): the same word stays where it is another symbol, such as a parameter or a variable of an anonymous
method or a nested routine, an inline or `for var` variable of another block, a member that a `with` target brings in, a field in a record constant,
a named argument, or `inherited X`. The rename is refused when the new name would hide, or be hidden by, another declaration at one of the places. Inside a `with` the engine
must know the members of the target: without the platform library (`--library-db`) it refuses.
Without `--apply` (or with `--dry-run`), the run is a preview only. `--plan [--json]` adds what was decided and every refusal, exit 0.

**Include files.** The index records no references inside `{$I}` included
text yet. So when the old name is used as an identifier in an
`.inc` file the index holds (comments and string literals are ignored), both
the preview and `--apply` REFUSE with exit 2 and name the `.inc` file(s),
instead of renaming the declaration and leaving those uses stale. Rename the
include's uses by hand together with the declaration.

## Same-named handlers and .dfm bindings
A handler name shared by several forms (for example `Button1Click`) is renamed
only on the form that owns the symbol being renamed, and on forms that inherit
from it. A same-named handler declared on any other form is left untouched, and
so is its `.dfm` binding. The `.dfm` event bindings (`OnClick = Button1Click`)
that point at the renamed handler are rewritten with the declaration, again only
for the owner form and the forms inheriting from it. `--apply` keeps each file's
encoding, BOM and line breaks. A BINARY `.dfm` of the owner form that holds the name as an identifier refuses every form of the verb (exit 2, naming the file), because event bindings are rewritten in text `.dfm` files only. Since 2.7 the index holds the bindings of binary forms too, so a binary `.dfm` of any other form whose event binding would have to change refuses the same way. A binary `.dfm` of a descendant form that holds the name elsewhere, or a text `.dfm` that is not in the index, is noted on a preview and refuses `--apply` (`dfm-not-rewritten`): a form that no longer loads is no compile error.

## What --apply proves
A rename that compiles can still bind differently, and dcc cannot see it. So `--apply` walks every identifier token of the
old name in the project's sources, not only the refs the index holds, and decides each one:

- the target's: a declaration, an implementation header, a ref bound to it, an unbound ref whose receiver's static type
  reaches the target first, a property's `read`/`write`/`stored`, an `inherited` call, the iterator of `for X in`, a field
  name in a record constant (decided by the constant's declared type: `(Alpha: 1)` on a `TOtherPt` is not `TPoint2.Alpha`);
- another symbol's: bound elsewhere, or the receiver's chain reaches another declarer or the library first;
- otherwise a refusal, by name, with `file:line:col`. Nothing is written.

A method renames with its overloads, overrides and interface implementers, all or nothing. Then every token of the NEW name
is checked: a bare `Helper` that bound to a global would bind to a member renamed to `Helper` inside its class, and that
compiles. So would a call renamed to a name a local of that routine already has.

A form component (a published field of a form class) renames with its form: `object Name: TType`, `inherited Name: TType`, `Prop = Name` and `Prop = Owner.Name` in the owning form's and its descendants' text `.dfm`. A same-named component of another form is that form's and is left alone. A string in the code that is the component's name, or ends in `.Name` (`FindComponent('Name')`, `FieldAddress('Name')`), refuses as `name-in-string` (1.51): the lookup compiles either way and finds nothing after the rename. A comment never refuses. A frame's component that a host form overrides under `inline` refuses as `dfm-name-unbound`, and the message names the embedded frame. `--apply` prints the gate's `compile gate:` lines for both builds on stderr.

A symbol declared inside a routine (a local, a parameter, a local constant or type, a nested routine) is proved inside that routine, in every form of the verb: no other unit can name it or capture the new name, and no library is needed. A parameter's implementation header renames with its declaration. Any bare occurrence of the new name in the routine, a declaration included, refuses (`capture-local`); so does an `{$I}` inside the routine (`no-ref-occurrence`), because included text holds no refs.

| refusal | why |
|---|---|
| `receiver-untyped` | an unbound ref whose receiver has no typed ref: a subscript the index cannot type (`F()[0].X`, a generic parameter), a chain over lines, a library-only cast. A default or indexed property (`Bag[0].X`, `Bag.Items[0].X`), a `class(TList<T>)` descendant and a receiver of a library type (`Lines.Capacity`) are typed and decided (1.47) |
| `bare-unbound` | an unbound ref with no receiver |
| `no-ref-occurrence` | a token the index holds no ref for: an inactive `{$IFDEF}` branch, a chain the parse dropped, or a name with letters outside ASCII written in another case (the compiler takes both as one name, the index does not) |
| `unresolved-ancestor`, `no-library`, `ambiguous-type` | the receiver's chain cannot be walked to its end |
| `helper-member`, `overload-set`, `invisible-member` | the first declarer is not certainly what the compiler picks |
| `low-confidence`, `conflicting-binding` | the resolver's binding of the token is not certain |
| `for-in-site` | a `for ... in` loop calls the renamed member implicitly (`GetEnumerator`, `MoveNext`, `Current`): the loop has no token to edit (1.61) |
| `override-of-library`, `implements-unindexed`, `group-name-differs`, `group-uncertain` | the method group cannot be renamed whole |
| `redeclared-property` | a descendant declares a property of that name with a type of its own, or `property X;` republishes a property of a class outside the index. A `property X;` of an indexed ancestor is renamed together with it, from either end (2.11) |
| `linked-object` | the routine is `cdecl`, `stdcall` or `external` in the implementation of a unit with `{$L x.obj}`: the object file calls it by its name (2.11) |
| `dfm-not-rewritten`, `dfm-name-unbound` | a form may name it and cannot be rewritten: binary, a published property, or a component name under an `inline`, in a list, in a form whose root class is not indexed |
| `name-in-string` | a string literal in the code is the component's name (`FindComponent('Name')`): a lookup by name the compiler cannot check |
| `new-name-collides`, `new-name-in-library` | the new name meets a member of the class family, a unit-level symbol, or the library |
| `capture-bare`, `capture-unbound`, `capture-no-ref`, `capture-in-with` | an occurrence of the new name could bind to the renamed symbol |
| `shadowed-at-site`, `shadowed-in-with` | something nearer answers to the new name at a renamed site |
| `local-include` | a routine's local: an include file (`{$I x.inc}`) read inside the routine holds the old or the new name, or is not found; it can be read in other places too, so it is not rewritten |
| `column-ambiguous` | a routine's local: the place does not tell which local is meant (a byte column and a character column name two), or the routine has a second implementation in the other branch of a conditional, which would keep the old name |
| `with-undecided`, `with-needs-index`, `capture-local` | a routine's local: an occurrence under a `with`, or a routine already using the name |
| `no-facts` | the index predates `ref_receivers`: run `index --resolve-only` |
| `no-project`, `no-compile` | a write needs the compile gate |

A proved rewrite then passes the compile gate (`--project`; `--platform`, `--rsvars`, `--build-timeout`, `--no-backup`):
baseline build (`dirty-baseline`), all-or-nothing write, after build, rollback (`compile-error`, exit 1). `--library-db`
names the platform library. `--plan` and the MCP dry run default to the manifest's / the served library; a WRITE (`--apply`, MCP `dry_run=false`) reads a library ONLY when `--library-db` / `library_db` is passed explicitly (1.52.2) -- without it a proof that needs the library refuses (`no-library`).

The same proof stands behind the LSP's `textDocument/rename` (a refusal answers error -32803 with its kind) and the
`lint --fix` naming fixes (`skipped (not-proved): N` on stderr, one `note:` per finding; `--fix-line` prints
`autofix: rename refused`). The only exception is a re-casing (`doIt` to `DoIt`): identifiers are case-insensitive, so it
cannot change a binding and a token it misses still compiles. Neither path builds: the LSP only describes the edit, and
`lint --fix` writes without the gate.

**A unit other projects compile.** The manifest's indexes say which projects own each edited file (by full path, as
[Multi-Project Rename](Multi-Project-Rename.md) does). Every owner's index is proved too, its edits merged, its refusals
named `project B: ...`; `--plan` prints `also: the gate builds <dproj>`; `--apply` builds every owner before and after the
write and rolls all of it back when any of them fails, naming that project. A stale owner is reindexed first by `--apply`,
never by a preview.

**A sibling project with no index (1.52.3).** A project the manifest names whose index was never built is not an owner
and is never proved, but when its compile closure holds an edited file the gate builds it too: `--plan` names it on the
`also:` line, a note says `project <dproj> compiles <unit> but has no index`, and `--apply` builds it before and after the
write. A reference in that project's own units is not renamed, so a rename that breaks it is refused `[compile-error]`
naming its `.dproj` and rolled back; build its index (`drag-lint index --project <dproj> --db <db>`) and the rename
reaches those units too. Only `rename` and the MCP rename tool do this; a `lint --fix` naming rename still skips an
unindexed sibling (it names it on a `rename-unindexed:` line).

| refusal | why |
|---|---|
| `owner-library` | a registry library's index holds the file: a library unit is not project code |
| `owner-unknown` | an index or the manifest could not be read, so a project may be missed |
| `owner-unverified` | an owner's index cannot be trusted (another project's closure, still stale) or does not hold the target |

A folder index that owns the file is proved but cannot be built; a `note:` says so.

## What it needs
An index IS required. The project's DB lives at
`<project folder>\_D-RAG\<project file>.sqlite`; run
`drag-lint resolve-dbs --project <X.dproj>` if unsure.

## Example
Illustrative only:
```
drag-lint rename --kind symbol --name CustomerOrder.TCustomerOrder.Total --to GrandTotal --db C:\Projects\MyApp\_D-RAG\MyApp.sqlite --apply
```
This would rename `Total` to `GrandTotal` everywhere it is referenced in
the index.

A check without a build, before anything is written: [--verify-edits](verify-before-write).

## Take it back

Since 2.16: `drag-lint undo-change --in <U.pas>` gives every file of the change its old bytes ([undo-change](undo-change)); the run prints this command. A write-protected file refuses the change with exit code 1 (before the first build), or 2 when no build is made, and nothing is written.
