# Files that no project uses

Since 2.13. Lists the `.pas` files of a folder that no program, library or package compiles, and says why each one counts as unused.
Nothing is deleted or changed.

```text
drag-lint reconcile-project C:\Source\Shop --unused-files
drag-lint reconcile-project C:\Source\Shop --project C:\Source\Shop\App\Shop.dproj --unused-files
drag-lint reconcile-project C:\Source\Shop --unused-files --db C:\Source\Other\_D-RAG\Other.sqlite --json
```

Instead of a folder you can name a project; then its folder is looked at, and that project is the one you ask for.

## How it decides
Every `.dproj` below the folder is a project, and so is a `.dpr` or `.dpk` without one. From each of them the uses clauses and the include
directives are followed, through the search path of the project, the unit scope names, the unit aliases and the library path of Delphi. No index is needed.

**All conditional branches count.** A unit that only the Win64 build or only `{$IFDEF DEBUG}` uses is used.

## The four lists

| List | What it holds |
|---|---|
| UNUSED | no project compiles the file |
| ONLY INCLUDED | `{$I name.pas}` takes the text in; the file is no unit of a project, but it is needed |
| USED BY OTHER PROJECTS | with `--project`: only other projects compile it. With `--db`: the index of a project outside the folder uses it |
| NOT CLEAR | a project names the file, and it is not known whether this one is meant. Look before you decide |

The word in brackets is fixed, for scripts:

| Word | Meaning |
|---|---|
| `nobody` | no program, package or unit of the folder names it |
| `copy` | the projects compile another file with the same name, for example `old\uMain.pas` |
| `commented-out` | only a comment in a program file names it |
| `only-by-unused` | units name it, and all of them are unused themselves |
| `include` | only an include directive takes it in |
| `other-project`, `index` | another project of the folder, or of the index given with `--db`, uses it |
| `path-unknown` | a used unit names it, but the search path of the project does not lead to it. Often the path has a variable such as `$(LIB)`, or it is set in the IDE of a colleague |
| `other-tool` | a C++Builder or Lazarus project file names it; those are not followed |
| `program-in-pas` | the file is a program itself, saved as `.pas` |

## What it cannot see
* **A project outside the folder.** Start at a folder that holds all programs that share the units, or add the index of the other project with `--db`. The index
  must hold this very file; a unit of the same name in another place does not count.
* A file that something else than Delphi reads: a script, a code generator, documentation.
* A `.dpr` that nobody builds any more still counts as a project. The list of projects is in the `--json` answer.
* Folders whose name begins with a dot or two underscores (`__history`), `_D-RAG`, and linked folders are left out.

A file that is in use but missing from the project file is another question: see [Reconcile Project Members](Reconcile-Project-Members-dpr-dproj).

## Measured
Ten open source folders: GExperts, Graphics32, JCL, JVCL, DUnitX, Orpheus, DelphiAST, DSharp, Indy and Abbrevia, 7380 `.pas` files with 3557 projects. The largest
one, 4669 files, took about half a minute; the others took 1 to 8 seconds.

About 80 results were read, from all ten folders. The first round had four mistakes, all repaired: a word in a comment was taken for a unit that is commented out (two files),
and a file named like a unit of Delphi was not called a copy (two files). After that a separate text search looked for each `nobody` file of nine folders in every uses and
contains clause; it found none that is used.

Many of the files are test data for a parser or a formatter (440 of the 456 in GExperts). They are unused by a program, and still wanted.
