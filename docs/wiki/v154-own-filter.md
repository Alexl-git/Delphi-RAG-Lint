# Third-party code in a project lint-all (OWNFILTER, 1.54)

A project index holds everything the project compiles, third-party source included. `lint-all` leaves the
findings located in that code out, says how many and why, and never hides a unit of your own.

```
drag-lint lint-all --db <project.sqlite>
drag-lint lint-all --db <project.sqlite> --lint-third-party
```

`--lint-third-party` is the switch that shows everything again (only `exclude_paths` still applies).

## What counts as third-party

The first line that matches a file decides. **When none matches, the file is yours** (a project with only a `.dpr` is the exception, line 9).

| # | Test | Verdict |
|---|---|---|
| 1 | `exclude_paths` in `drag-lint-lint.json` | skipped |
| 2 | `excludeRoots` in `<project>\_D-RAG\drag-lint-project.json` (inside or outside the project folder) | skipped |
| 3 | `own_paths` in `drag-lint-lint.json` (path globs) | yours |
| 4 | a folder named `third_party`, `third-party`, `thirdparty`, `3rdparty`, `3rd_party`, `3rd-party` or `vendored` on the path, or one of `vendored_folders` | skipped |
| 5 | under a declared `ownRoots` folder, or under the project folder when none is declared | yours |
| 6 | `ownRoots` is declared and the file is outside it | skipped |
| 7 | under an `include` folder of the manifest's Library section | skipped |
| 8 | under an IDE library path, and the project file does not list the unit (an `.inc` counts as listed when it lies in the folder of a listed file) | skipped |
| 9 | the project has only a `.dpr` (or `.dpk`), no `.dproj` (2.10) | skipped; but the folder of a unit the `.dpr` names with a path is yours, before lines 4, 7 and 8 |
| 10 | nothing matched | yours |

So a `COMMON` folder beside the project, shared by several projects, is reported without any declaration. It
stays yours when it is on the IDE library path too, as long as the project lists its units (line 8).

A vendored folder name says nothing when the project itself lives under that folder, or when an `ownRoots` entry
names that folder or one inside it. A library folder that contains the project says nothing either. A folder named `vendor` is not a
built-in name, because in business code a vendor is a supplier: add it yourself.

```json
{ "vendored_folders": ["vendor", "-vendored"], "own_paths": ["*\\third_party\\our-fork\\*"] }
```

`vendored_folders` adds names; `-name` takes a built-in one out. Both keys go into `drag-lint-lint.json`.

## A project that has only a .dpr (2.10)

An old program has no `.dproj`, so nothing tells which search path is a library. There these files are yours:

* the folder of the `.dpr` and everything below it;
* the folder of every unit the `.dpr` names with a path. `uShared in '..\shared\uShared.pas'` makes `..\shared` yours, with every
  unit of that folder the project uses, but not the folders below it. This holds for a library too: FastMM4 named with a path is yours.

A file that only a search path or a library path finds (the VCL source, a folder of components) is left out. The report says so:

```
lint-all: Shop.dpr has no .dproj, so the files in its folder and below are yours, and those in the folders of the units it names with a path: ..\FastMM4 (2), ..\shared (2); "excludeRoots" in _D-RAG\drag-lint-project.json takes one out. 1 file(s) found over a search path only left out: --own-root <folder> adds a folder of yours, --lint-third-party reports every file.
```

`--own-root <folder>` (as often as needed, relative to the current folder) makes one more folder yours for this run:

```
drag-lint lint-all --project Shop.dpr --own-root ..\components
```

To keep it for every run, declare `{ "ownRoots": [".", "..\\shared", "..\\components"] }` in `_D-RAG\drag-lint-project.json`; the list then
decides alone, so name the shared folders too. To take a named folder out, write `{ "excludeRoots": ["..\\FastMM4"] }` there. `--fix` changes
files of the own roots only, not those of a named folder. `--own-root` works in a
project with a `.dproj` too, for example to bring back a folder named `third_party` that is yours. A folder that does not exist
ends the run with exit code 2. In `--json` the reason of such files is `outside-program-folder`.

## god-class and vendored code (2.5)

`god-class` (and only it) skips a class of a unit the same signals mark third-party -- a vendored folder name, a manifest library folder, a conditional copy -- even on a folder index, where there is no project and the filter above is off: a vendor class is not your design debt. Every other rule still reports inside that unit. Two ways back: `"god_class_include_vendored": true` in `drag-lint-lint.json` (a profile may override it), or `--lint-third-party` for one run. Skipped findings are counted in the third-party summary line.

## What the report says

```
lint-all: third-party: 3 file(s) not scanned, 5 project-wide finding(s) dropped (per-file rules did not run there); --lint-third-party shows them
          vendored folder 'third_party': 2 file(s), 4 finding(s)
          library path <library folder>: 1 file(s), 1 finding(s)
          dropped by rule: unused-public-symbol 5
lint-all: 41 finding(s) -- 0 error(s), 41 warning(s), 0 info, 0 hint -- 12 file(s) scanned; 3 third-party file(s) skipped
```

A skipped file is not read, so only the findings of project-wide rules can be counted; `--lint-third-party` gives
the full number. The same lines stand in the report file.

`--json` ends with one note row when something was skipped: `rule` `third-party-skipped`, `severity` `info`,
`files_skipped`, `findings_dropped`, `reasons` (`reason`, `where`, `files`, `findings`), `rules` (rule id to
count), `show_with`. It is not a finding: it has no part in the exit code, `--fail-on` or a baseline. SARIF has no such row.

A `drag-lint-project.json` that exists but is not a JSON object (truncated, a stray comma, a list) used to default
to the project folder in silence, which widens the report. It now says so: a `lint-all: NOTE: ... is malformed` line (and in the
report file), and in `--json` a second note row, rule `own-roots-malformed`, severity `info`, `file_path` = the file.

## Limits

* A file you name (`lint <file>`, the editor, the LSP, VS Code) is always reported, third-party or not.
* A `--fix` run keeps to the own roots (the project folder when none is declared): it skips an unmarked file
  outside them, also one that `own_paths` names or `--lint-third-party` shows, instead of rewriting it, and says so
  (`--lint-third-party` widens the report only, never the write scope). `document`, `exceptions-sync` and the refactorings use
  the own roots as before.
* An index with no project folder (a copy outside `_D-RAG`, no `--project`) is not filtered; a note says so.
