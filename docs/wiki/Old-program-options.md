# Programs without a .dproj: .cfg and .dof (2.12)

A program of Delphi 1 to 7 has no `.dproj`. Its options stand in two files beside the `.dpr` or `.dpk`: the `.cfg`, which the command line
compiler reads, and the `.dof`, which the IDE reads. drag-lint reads both, so a unit that is found only over the search path is in the index.

## Running it from the CLI

```
drag-lint index --project C:\Old\App.dpr --db C:\Old\_D-RAG\App.sqlite
```

The run says which file it used, how many folders it searches and which folders are missing. This is a made-up example:

```
Project: C:\Old\App.dpr
  Project options: App.cfg, then App.dof (App.dpr has no .dproj): 2 search folder(s), defines demo
  WARN: search folder does not exist: ..\grids (App.cfg), that is C:\grids
  NOTE: only App.dof names ..\common: searched last (dcc32 reads App.cfg, the old IDE App.dof)
  Compile closure: 41 file(s):
  ...
Done. Files: 63, Symbols: 5210, Refs: 48211, 9.10s, parse-errors=0
WARNING: 1 unit(s) that the program lists are missing from the index:
  unit uPrint: file not found: ..\print\uPrint.pas
```

`index --all` with a section that names the `.dpr` prints the same. The other commands work on the same files: `lint-all --project App.dpr`,
`form-check`, `font-report --project App.dpr`, `reconcile-project App.dpr`, and the pages of the DL Console, which run these commands.

## What is read

| Option | .cfg | .dof | Used for |
|---|---|---|---|
| Search path | `-U` | `SearchPath=` in `[Directories]` | where units are looked for |
| Include path | `-I` | the same `SearchPath=` | where `{$I}` files are looked for |
| Defines | `-D` | `Conditionals=` in `[Directories]` | `{$IFDEF}` in the program and in all its units |
| Unit aliases | `-A` | `UnitAliases=` in `[Compiler]` | `uses WinTypes` is Windows |
| Resources, object files | `-R`, `-O` | the same `SearchPath=` | only to name folders that are missing |

A `.cfg` line may hold several options, a value may be in quotes, and an option may name several folders with `;` between them. A relative
folder counts from the folder of the program. A line that begins with `;` is a comment.

## Which file wins

1. A `.dproj` beside the program: then neither old file is read.
2. The `.cfg` of the program. dcc32 reads it and never the `.dof`; the old IDE writes it anew from the `.dof` at every save.
3. A `dcc32.cfg` in the folder of the program, and the one beside the compiler when that Delphi is installed on this PC. dcc32 reads the
   first one when it is started in that folder.
4. The `.dof`. A folder that only the `.dof` names is searched last, and a NOTE says so.

Folders of all files are put together in this order. Defines are not: with a `.cfg` the defines of the `.dof` are not used, and a NOTE names
both lists when they differ.

`$(DELPHI)` is the folder of Delphi: its units belong to the library, not to the program, so such a folder is left out without a message.
Another `$(NAME)` is taken from the Windows environment; a name that is not known there is reported.

## Units that are listed and missing

A `.dpr` or `.dpk` can name a unit whose file is gone. dcc32 then looks for another unit of that name on the search path. When there is none:

* `index` names the unit after its last line, for a `.dproj` too;
* `reconcile-project` has a part `NOT FOUND`, and `unitsNotFound` with `unit` and `file` in `--json`;
* the rule `used-unit-not-resolvable` reports the line of the program. A unit with `in 'file'` is judged without a library as well.

A unit that is there only as `.dcu`, on the search path or in the library, is not missing. The units of Delphi itself are known by name.

## What it does not do

* The switches of the `.cfg` (`-$R-`) are not used for `{$IFOPT}`.
* A unit whose folder is in no file and that the program does not list with `in` cannot be found: add the folder in Project > Options >
  Directories/Conditionals > Search path, or write `in 'folder\unit.pas'`.

## Reaching it in the IDE

No command of its own.

## Related

* [index --build-config](index-build-config)
* [Reconcile Project Members](Reconcile-Project-Members-dpr-dproj)
