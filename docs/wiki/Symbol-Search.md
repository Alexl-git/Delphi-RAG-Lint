# Symbol Search...

Searches symbols by name across the indexed projects. Reach for it to jump
to a type, method, or field when you know (or can guess) its name but not
its file.

## Reaching it in the IDE
drag-lint > Symbol Search...

Keyboard shortcut: Ctrl+Alt+T.

The box finds a symbol by PART of its name (1.70). The selector beside the box has three positions, all case-insensitive,
matched against the symbol name (not the unit or path); the last one is remembered:

* **Anywhere in order** (default): the letters in this order with anything between (`ABC` = `*A*B*C*`).
* **Contains**: `*ABC*`.
* **Starts with**: `ABC*`. One typed letter always uses this.

Order of the list: exact name, starts with, contains, letters at word starts (`OT` finds `OrderTotal`), then the rest;
shorter names first inside a group. The ranking happens before the list is cut at 100 rows; the status line says when it was cut.
Every index the box was given is searched (`drag-lint sql`, one run each): the project indexes first, shown at once, then the platform library (2.4 million symbols; 1.70 searches it by rank tiers -- name index, trigrams, a scan only when the list is still short -- in a few hundred milliseconds instead of seconds; 1.71 scans the 0.74 million distinct names of the `symbol_names` table instead of every symbol, so no search waits on a full scan; an index built before 1.71 is searched the 1.70 way until its next index run adds the table), added when it answers. The Index column names the index a hit is from.

## Running it from the CLI
```
drag-lint query --name <symbol-name> [--db <file.sqlite>] [--json] [--case-sensitive] [--exact]
drag-lint query --qname <qualified> [--db <file.sqlite>] [--json] [--case-sensitive]
```
`--name`/`--qname` match case-insensitively by default (`--case-sensitive`
restores byte-exact matching); `--name` also accepts a qualified name.
`--exact` suppresses the fuzzy fallback, so zero rows means "no such
symbol". The same lookup is also exposed over stdio as the language
server's "workspace symbols" method (the [Features](Features) page lists
it under `drag-lint lsp`).

## What it needs
The `--db` flag is optional -- drag-lint auto-resolves the index when
omitted. An index must still exist.

## Example
Illustrative only:
```
drag-lint query --name TCustomerOrder --db C:\Projects\MyApp\_D-RAG\MyApp.sqlite --json
```
This would return every symbol named `TCustomerOrder` (exact or fuzzy) as
JSON.
