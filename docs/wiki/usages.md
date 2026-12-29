# usages

Finds usage sites of a named symbol, with a choice of report width. Reach for
it when you want a usages listing outside the IDE, or want to understand what
backs the "Usages" search kind in the Symbol Search dialog.

## Running it from the CLI
```
drag-lint usages --name <X> | --in <file> --line <L> [--col <C>] [--scope symbol|project|group|everywhere] [--group <x.groupproj>] [--width narrow|wide|very-wide] [--db <path>] [--depth N] [--format json] [--limit N]
```
`--limit N` keeps the first N rows of each JSON group and adds `"limit"` and
`"totals"` (every group's full count); `declarations` is a group too, so it is capped like the others. Without it the document is unchanged.

**`--db` is required.** Unlike `query` / `find-callers`, `usages` never reads the manifest: without `--db` it exits 2 (`usages does not read the manifest`). A qualified call such as `FHost.Feed(x)` is counted once (the stored call + member-access pair is collapsed at read time).

**`--in <file>` instead of `--db`** lets the file find its own project. When that project has no index yet, a deployed engine builds it at its proper path and says so on one stderr line (since 1.44, the same rule as `query --project`); `--no-create` keeps the old error, which prints the index command. A private engine copy never builds, and neither do the `lsp` and `serve` servers.
`--name <X>` is the symbol to search for. `--width` controls report width
(`narrow`, `wide`, or `very-wide`). `--depth N` is in the usage line with no
further description -- not documented. `--format json` is the only format the
usage line lists.

## Scope (`--scope`, 1.52)
`--scope` picks which objects count (the same four words in the IDE, the LSP and the
MCP `find_usages` tool):

* `symbol` (the default) -- the declaration a position (`--in <file> --line <L> [--col <C>]`)
  or a qualified `--name uJob.TJob.Run` is BOUND to, in this project. Same-named fields,
  properties and routines elsewhere are left out.
* `project` -- every object of that name in this project (the answer before 1.52). A platform library index (`library-*.sqlite`) is not part of the project: `symbol` and `project` skip it -- in the CLI, the LSP references and the IDE panel alike -- unless it is the only database given.
* `group` -- the name in every project of `--group <x.groupproj>` (each project's index:
  the manifest's, else `<project folder>\_D-RAG\<name>.sqlite`). A project without an index is named, with
  the command that builds it: on stderr and in `scope_note`.
* `everywhere` -- the name in every index the manifest knows for the platform.

A bare `--name X` with no position binds nothing, so it is answered as `project`, as
before. The JSON says which scope it answered: `scope`, plus `scope_requested` and
`scope_note` when that is not the one asked, `bound` (the bound qualified name) and
`databases` (what was read). An unknown scope word exits 2.

```
drag-lint usages --in src\uMain.pas --line 13 --col 5 --db <db> --json
drag-lint usages --name Run --scope group --group C:\Projects\MyApp\MyApp.groupproj --db <db>
```

## A component named in a string (2.13)
`FindComponent('PageOne')` uses the component PageOne. The list ends with `named in a string: N` and the places; in the JSON they are the group
`named_in_strings`. See [components named in a string](component-names).

## A value given to a routine (2.8)
`CurrToStr(FOrder.Total)` only reads the field. A call can also change its argument when the parameter is `var` or `out`. Where the index does not know the routine, the list used to say `write`. Now it says `maybe by reference`, and the row stands with the reads. For a known routine the row says `read`, or `var` when its parameter is `var` or `out`.

## Reaching it in the IDE
In the IDE choose drag-lint > Find Usages... with the caret on a symbol. The
"Symbol Search..." dialog (drag-lint > Symbol Search...) also has a "Kind"
dropdown with Symbol, Text, and Usages options; choosing "Usages" and running a
search shells out to this verb (source: TSearchHandler.RunSearch, SearchForm.pas).

## What it needs
Optional, per the feature map's Index column.

## Example
Illustrative only:
```
drag-lint usages --name TCustomerOrder --width wide --db C:\Projects\MyApp\_D-RAG\MyApp.sqlite --format json
```
This would list usage sites of `TCustomerOrder` as JSON, at "wide" report
width.

## Readers and writers (`--rw`)
`usages --rw --name TFoo.Plain --db <db>` answers "who reads this and who writes it", even when
the property has no getter or setter method:
- for a **property**: its accesses, the mentions of a plain backing field, and direct calls of its accessor methods;
- for a **field**: the same, for every property it backs, plus its own mentions;
- for a **getter**: reads only (and writes through the object it returns); for a **setter**: writes only;
- for a routine that is no accessor: its callers, under `calls`.

A site the index stores as a read is reclassified from the source when you ask: the whole argument of `Inc`/`Dec` is a writer (`arg: inc-dec`), the whole argument of a `var` parameter of a resolved call is a reader and a writer (`var-arg`), and of an `out` parameter a writer (`out-arg`). An argument of an unresolved or ambiguous call, or one inside a longer expression (`F + 1`, `F.X`, `@F`, `F[I]`), stays a reader.

A write through a member chain (2.0) is a write of everything it passes through, as in plain `usages`: `Edit1.Font.Size := 9` is a writer of `Edit1` and of `Font`, tagged `[write-through]` (`--json`: `"access": "write-through"`), and stays a reader of both, because the chain reads them. A direct assignment has no tag. It is no writer of the setter of `Font`, which the assignment does not call. A line that holds both a direct write and a write through the same member is listed once, as the direct write. Still readers only: `Inc`/`Dec` of a chain (`Inc(Edit1.Font.Size)`), the body of a `with`, and a chain with a cast, a call or an index in it (`Items[0].Font.Size := 9`).

Each row names the route it came by (`property`, `field`, `getter`, `setter`, `direct`). A bare name gives
one block per declaration and counts the unbound name matches separately; a qualified name leaves them out.
`--json` gives `targets[]` with `readers`, `writers`, `calls`, `totals`, `read_accessor` / `write_accessor` and
`backs_properties`. Sites are per line. A symbol nobody declares or mentions exits 1.

Limit: directions are the index's, so a site of the forms named above as readers counts as a read even when the code writes there.

## No `--db`: name the unit (`--in`)
A unit does not exist by itself, so `usages --name X --in <file.pas>` with no `--db` finds its context:
1. The project: a `.dproj`, `.dpr` or `.dpk` in the file's folder or an ancestor that names it, or whose index holds it, or a manifest project whose index holds it. Its database answers; stderr says which.
2. That project has no index: exit 2 and the `drag-lint index --project ... --db ...` command to create it.
3. Two projects own it: exit 2, both named with their `--db`. Nothing is guessed.
4. No project: a library unit on an assumed platform (stderr says which), answered from the library index, or `--library-db`. If it uses units that library lacks, exit 2 and the message names them and asks for the project. A file the library itself holds is not asked about.

The CLI cannot prompt: every "ask" is a message on stderr and a non-zero exit, with stdout left empty.
