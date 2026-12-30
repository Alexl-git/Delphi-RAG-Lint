# Rename Unit...

Gives a whole unit a new name, also in another unit scope (`Shop.Orders` to `Store.Sales.Orders`). The file and every place that names the unit
change together, or nothing changes.

## Reaching it in the IDE
drag-lint > Refactor > Rename Unit...

Open the unit in the editor and choose the command. Type the new name. When a project group is open, the other projects of the group are listed below:
check the ones that must change too. **Preview** lists every file; a file that gets another name is shown as `Old.pas -> New.pas`. Below the
count it names each project that compiles the unit and would keep the old name. **Apply** refuses while one of the files has unsaved text, or a
project of the change has unsaved options: save first.

After Apply the plugin closes the old file in the editor and opens the new one. The IDE reads the changed project file. If the Project Manager still
shows the old name, choose File > Reopen and open the project again.

## Running it from the CLI
```
drag-lint rename --kind unit --name Shop.Orders --to Store.Sales.Orders --project C:\Projects\MyApp\MyApp.dproj --db C:\Projects\MyApp\_D-RAG\MyApp.sqlite
drag-lint rename --kind unit --in C:\Projects\MyApp\src\Shop.Orders.pas --to Store.Sales.Orders --project C:\Projects\MyApp\MyApp.dproj --db <db> --apply
```
Without `--apply` nothing is written: the run lists every file, line and column. `--json` prints the same as one `rename-unit/1` document,
`--preview-json` as the [shared preview](Refactoring.md) of all refactorings.

| option | meaning |
|---|---|
| `--name <Unit>` or `--in <Unit.pas>` | the unit, by name or by file |
| `--to <New>` | the full new name, with its unit scope |
| `--project <X.dproj>` | the project that compiles the unit; it is built before and after |
| `--also-project <Y.dproj>` | another project that changes too and is built too; may be given more than once |
| `--library-db <lib>` | the platform library, to see whether a library has the new name |
| `--plan` | list places and reasons, exit code 0 even when it is refused |

## What changes
- the `.pas` file, and the files beside it that the unit itself names: the form (`{$R *.dfm}`, `{$R *.fmx}`), its resource and its include file.
  A file with the same base name that the unit does not name stays, and a note says so;
- the heading of the unit;
- every entry in a `uses` or `contains` clause, with its path (`Orders in 'src\Shop.Orders.pas'`). A short entry (`uses Orders;` with `Shop` in the
  unit scope names of the project) gets the full new name;
- the unit name before a dot in code (`Shop.Orders.Total`, `Orders.Total`);
- the references in the `.dproj`, and the target of a unit alias there;
- `cref="Shop.Orders..."` in a documentation comment, and a `dl:unit` review.

Other words in comments stay. A text (`'Shop.Orders.Total'`) stays too, and a note names its place.

## Which projects change
Each project whose index holds the unit, and each one named with `--also-project`. All of them are built before the write and after it. A project that the
manifest or a project group names, that compiles the unit and is not part of the run, is **only reported**: it will not compile until its entries are changed.

## When it refuses
It names the reason with file and line and writes nothing (exit code 2).

| refusal | why |
|---|---|
| `no-unit` | the project compiles no such unit; a program, a package and a library unit cannot be renamed |
| `unit-exists` | a file, a unit of one of the projects or a library unit has the new name |
| `name-clash` | the new name is no unit name, or it already means something at a place: a uses entry that would mean the renamed unit, a variable with the name of its first word |
| `qualifier-uncertain` | the word before a dot can be the unit or something else of that name, and the index has not decided it |
| `inactive-branch` | a place is in a branch of `{$IFDEF}` that none of the projects compiles, so no build could prove it |
| `in-directive` | a conditional asks for a name of the unit (`{$IF Declared(Shop.Orders.Total)}`) |
| `name-in-string` | a text is the full name of a type of the unit; a lookup by that name would find nothing afterwards |
| `read-only`, `unreadable` | a file cannot be written, or not without losing a character; a file is written in the [code page the project declares](source-code-page.md) |
| `owner-library`, `owner-unknown`, `owner-unverified` | it is not certain which projects own the file |

If the build after the change fails, every file gets its old name and content back (`compile-error`, exit code 1).

## Taking it back
One command takes back the whole change, with every file as it was, byte for byte:
```
drag-lint undo-change --in C:\Projects\MyApp\src\Store.Sales.Orders.pas
```
Any file of the change can be named. It refuses when one of them was changed since, or when a file with the old name exists again.

In RAD Studio close the project first (File > Close All), then run the command and open the project again. RAD Studio may write the project file by itself
when it saves; then the undo refuses and names the backup of the project file.

## Version control
The files are renamed on disk; no version control command runs. Git sees the rename by itself when you add both names. In Mercurial run `hg addremove --similarity 90`,
or `hg rename --after <old> <new>`.

## Afterwards
The index still has the old name until the next index run. The plugin starts one; on the command line run `drag-lint index --project <X.dproj> --db <db>` for each project.
