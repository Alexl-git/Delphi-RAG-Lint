# convert-scaffold

Auto-generates a valid conversion-rules file from the real property trees of a
from-type and a to-type: a concrete `#link` where exactly one source property
matches by leaf-name and type, a `???` marker for ambiguous matches, and a
`DROPPED` note for orphaned source properties. Reach for it to get a starting
rules file instead of writing one by hand.

## Running it from the CLI
```
drag-lint convert-scaffold --from <FromType> --to <ToType> [--output <file>] [--only-used [--project <x.dproj>]] [--all-paths] [--surface dfm|pas] --db PATH [--db ...]
```
`--from`/`--to` name the source and target types. `--output <file>` is where the
generated rules file is written. `--surface` picks the TO-side target bar:
default `dfm` (published properties only) or `pas` (published + public,
including public fields). A target with `is_writable=false` is never
auto-linked on either surface. `--db PATH` is required and may be repeated.

For form files the generated rules hold only what a form file can set. They list nothing below

- a property that is not published, such as `Parent`, `Canvas` or the `Controller` of a grid;
- a property that refers to another component, such as `PopupMenu`, `Images` or `Action`: the form file holds only its name there. A
  component that is a part of its owner, such as the `EditLabel` of a labeled edit, is listed with its properties.

`--all-paths` lists everything (this was the default before 2.11), and `--surface pas` always does.

Notes at the top of the rules say what is missing:
| Note | Meaning |
|---|---|
| `#note not listed: what is below Action, Images, ...` | these properties refer to other components |
| `#note not listed: what is below properties that are not published` | as above |
| `#note not listed: paths longer than 6 names` | `--depth` stopped the list; the note names the next value |
| `... with depth 5 there are more than 20000 paths` | such a file cannot be reviewed, so the default depth was lowered; the note names the `--depth` that lists them all the same |

## Only what your project uses
```
drag-lint convert-scaffold --from Buttons.TSpeedButton --to cxButtons.TcxButton --only-used --project App.dpr --db <App.sqlite> --db <library.sqlite>
```
A full book for two visual controls has hundreds of lines or more. `--only-used` writes one entry for each property that the form files or the
code of the project use:

| Line | Meaning |
|---|---|
| `#link Caption <- Caption` | the target has it too |
| `#link Options.GroupIndex <- GroupIndex` | the target has one property with this name and type at another path |
| `#link Kind <- ???` and `#note CHECK Kind: ...` | the type, or the parameters of the event, differ: decide |
| `#note DROPPED Flat (no T target; used in 11 component(s), ...)` | the target has nothing for it |
| `#note DROPPED Style (not published in T; used in 20 component(s), ...)` | the target has it, but a form file cannot set it |

Leave out `--db` when the project index and the library index are where drag-lint finds them. See what is used, and where, with
[component-report](component-report).

## When a class is not found
`--from` and `--to` need the unit: `Buttons.TSpeedButton`. When you give only `TSpeedButton`, the message lists the full names of the classes
with that name, ready to copy.

## Reaching it in the IDE
No IDE surface -- this is a CLI-only feature.

## What it needs
An index IS required -- `convert-scaffold` reads the project's index
database. The project's DB lives at `<project folder>\_D-RAG\<project file>.sqlite`; run `drag-lint resolve-dbs --project <X.dproj>` if you are
unsure which one.

## Example
Illustrative only:
```
drag-lint convert-scaffold --from TOvcTable --to TcxGrid --output C:\Projects\MyApp\convert-rules\OvcTable-to-cxGrid.rules --surface dfm --db C:\Projects\MyApp\_D-RAG\MyApp.sqlite
```
This would write a starting conversion-rules file linking `TOvcTable`
properties to `TcxGrid` properties on the DFM surface, flagging ambiguous or
orphaned properties for review.
