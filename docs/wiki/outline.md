# outline

Prints the file-scoped symbol outline for one Pascal unit. Reach for it when
you want a unit's symbol list outside the IDE, or want to understand what
feeds the Structure tree.

## Running it from the CLI
```
drag-lint outline --in <path.pas> [--db <path>] [--format text|json]
                  [--kind <k[,k...]>] [--no-locals] [--limit N]
```
`--in <path.pas>` is the unit to outline. `--db <path>` is optional;
without it the database is resolved **from the file being read**. `--format`
selects `text` or `json`.

The outline lists every symbol, locals and parameters included -- a large unit
runs to thousands of rows. Three options narrow it, and without them nothing is
left out (the IDE's Structure form reads it whole):

* `--kind <k[,k...]>` keeps only those kinds, spelled as the outline prints them
  (`class`, `method`, `field`, `property`, ...);
* `--no-locals` drops the `local_var` and `param` rows;
* `--limit N` prints the first N rows and says how many matched -- on the last
  line in text, on stderr with `--format json` (the array stays the document).

## While an index run is writing the database (1.70)

When no index holds the file yet because an index run is writing one of the candidate
databases right now (its `.indexing.lock` file exists -- a `--rebuild`'s file walk, a
first index), `outline` parses the file itself instead of answering "no index contains",
and stderr says so:

```
outline: <db> is being written by an index run and does not hold <file> yet -- outlined from the file
```

Before 1.70 the IDE Structure panel stayed empty until the next visit.

## How the database is resolved

Without `--db`, `outline` resolves the same way
[`resolve-dbs --in <file>`](Show-Resolved-DBs-debug.md) does -- the manifest's
folder-based candidates **plus a membership probe** that asks each candidate
index whether it actually contains the file. It then reads from the first index
that holds the file.

The probe is what makes a unit living **outside its own `.dproj`'s folder**
resolvable -- a common shape, since a project file in one directory routinely
pulls in units from a dozen siblings. Before this, `outline` resolved only from
`--platform` / the current directory / the manifest default, and could report
"no project database resolves here" for a file `resolve-dbs --in` listed three
databases for.

A file that is in **no** index is refused (exit `2`) rather than answered with
an empty outline, which would be indistinguishable from a unit that declares
nothing.

## Forward declarations

A forward stub (`TFoo = class;` completed later in the same unit) and its real
declaration BOTH stay listed, and the stub row is tagged `[forward -> line N]`
(JSON: `forward_target_line`). Everywhere else a name is looked up -- `query`,
`hover`, completion, class metrics -- the stub is folded into the real
declaration. A lone stub with no completion in the unit is still a class.

## Implementation lines and class routines (1.40)

The line printed for a method is its DECLARATION in the class. A routine with a
body also carries the body span, `[impl A-B]` in the text row and
`impl_start_line` / `impl_end_line` in JSON (0 when there is no body, e.g. an
interface or abstract method); JSON also gives the declaration's `end_line`.
`query` prints the same `[impl A-B]` tag in its text view.

A routine declared with `class` is tagged `[class]` (JSON `is_class_method`).
A `class constructor` / `class destructor` has kind `constructor` /
`destructor`, so "class constructor" is that kind plus the tag; class
procedures, functions and operators keep kind `method`. `hover` names them
`class constructor`, `class method`, and so on.

## Reaching it in the IDE
In the IDE choose drag-lint > Show Structure. The plugin's structure cache
(TDragLintStructureCache.GetSymbolsForFile, DragLint.Plugin.StructureCache.pas)
shells out to this verb to populate the Structure form/tree used by that item
and by the drag-lint Panel (dockable), caching the result per file.

## A file that is not on disk (2.5)

`outline --in <path>` for a path that does not exist prints `ERROR: file not found: <path>` and exits 2 (with `--json` the error is a JSON object), like `query` / `usages` / `context`. Before 2.5 an indexed file that had been deleted still answered from the index, and a missing path that shares its file name with an indexed unit ended in `FATAL: EFileNotFoundException` (exit 3).

## What it needs
Optional, per the feature map's Index column.

## Example
Illustrative only:
```
drag-lint outline --in C:\Projects\MyApp\frmOrders.pas --db C:\Projects\MyApp\_D-RAG\MyApp.sqlite --format json
```
This would print the symbol outline of `frmOrders.pas` as JSON -- the same
data the Structure form displays as a tree.
