# Type at Cursor

Resolves the static type of the expression under the editor caret. Reach
for it when you are not sure what type an expression evaluates to.

## Reaching it in the IDE
drag-lint > Inspect Symbol > Type at Cursor

No keyboard shortcut is documented for this menu item.

## Running it from the CLI
```
drag-lint typeat <file>:<line>:<col> [--db <file.sqlite>] [--format text|json]
```
The position is given as `<file>:<line>:<col>`; `--format` selects text or
JSON.

When the index holds a stored type for the reference at that position (the
`ref_types` table, from 1.44), the answer adds it: a `StaticType:` line in
text, `static_type` and `static_type_via` in JSON. `Resolved:` names the symbol,
`StaticType:` the type the reference has: on `TThing.Create` the resolved symbol
may be an inherited `TBase.Create` while the static type is `TThing`. An older
index has no such table and gets the rest of the answer unchanged. See
[schema](schema).

`Resolved:` answers the hover question, so for a parameter in a file the index
does not hold it is the parameter's TYPE. A tool that edits needs the symbol
itself: JSON carries `rename_target`, the qualified name of the one symbol the
position certainly names, and `rename_refusal`, the reason when there is none
(1.69). Exactly one of the two is empty. [Rename Symbol](Rename-Symbol.md) uses
this pair and never `resolved`.

## Facts and guesses
An answer is a fact when the index bound the use, or when Delphi's scope order
finds the name: a parameter or local, `Result`, a member of the enclosing type or
of its ancestors, a unit-level name of the unit itself or of a unit it uses, a
name the compiler supplies (`Length` answers `System.Length`).

When only the spelling is left (1.71):

* one candidate is answered and marked: a `Guess:` line in text,
  `"by_name_only":true` in JSON;
* several candidates give no answer. `resolved` is empty, `note` names two of
  them, and the exit code is 1.

`by_name_only` is always present in the JSON, also from the MCP tool
`get_type_at_position`. The LSP hover ends with a "By name only" line in both
cases.

## What it needs
The `--db` flag is optional -- drag-lint auto-resolves the index when
omitted. An index must still exist.

## Example
Illustrative only:
```
drag-lint typeat C:\Projects\MyApp\Orders.pas:42:15 --db C:\Projects\MyApp\_D-RAG\MyApp.sqlite
```
This would report the static type of the expression at line 42, column 15
of `Orders.pas`.
