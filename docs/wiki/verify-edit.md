# verify-edit: does the edit compile, and do its users still compile?

`verify-edit` checks an edited unit, and the units that depend on it, for compile errors before anybody trusts the edit. The errors come from DelphiLSP, the compiler front end of RAD Studio; drag-lint says which other units must be checked. DelphiLSP checks only the document it is given and does not say that an edit broke a caller somewhere else.

```
drag-lint verify-edit <unit.pas>
drag-lint verify-edit <unit.pas> --buffer <edited.txt>
drag-lint verify-edit --stdin
```

Nothing is written: not the sources, not the settings, not the index. DelphiLSP ends with the verb.

## The answer

| verdict | exit | meaning |
|---|---|---|
| `OK for what was checked` (JSON `ok`) | 0 | the unit and every dependant found was checked; no error |
| `ERRORS` | 1 | at least one compile error, listed as `file(line): Error code: message` |
| `NOT CHECKED` | 2 | nothing is known about the unit; the line says why |
| `INCOMPLETE` | 3 | no error found, but something was not checked; the lines `not checked:` say what |

`OK` is never given for something that was not checked:

| situation | verdict |
|---|---|
| no usable `.delphilsp.json`, no DelphiLSP.exe, DelphiLSP ends | NOT CHECKED |
| DelphiLSP does not answer for the edited unit within `--timeout-ms` | NOT CHECKED |
| DelphiLSP does not answer for a dependant | INCOMPLETE |
| more dependants than `--max-dependants` (default 40) | INCOMPLETE |
| no index of the project, or the unit is not in it | INCOMPLETE |
| the edited unit has errors | ERRORS; its dependants are listed as not checked, because they would repeat those errors |

The answer always says what was checked and what was not. The text line names the unit and `N of M dependant(s)`, then the unresolved name matches: uses, in units that are not dependants, of a name the edited unit declares, where the index does not know which symbol is meant. Such a use may or may not be a call of the edited unit, and nobody checked it. JSON has the same in `coverage`: `text`, `editedUnit`, `dependantsFound`, `dependantsChecked`, `unresolvedMatches`, `unresolvedUnits`. Without an index `unresolvedMatches` is `null` (unknown), not 0. A common name such as `Create` gives a high number; the count does not change the verdict.

An `OK` is still not a build. DelphiLSP checks the listed units with one project and one configuration. Linking, resources, form files, warnings and other projects that use the unit are not checked.

## Which units are dependants

1. Units of the project whose uses clause names the unit. These are read from the sources, so a stale index cannot hide one.
2. From the project's index: units that refer to a symbol of the unit without using it, for example a method called through a field of another unit's class, and units with a descendant of one of its classes.
3. Units of the project that are not in the index or changed since it was made. Whether they belong to group 2 is unknown, so they are checked. Many of them means that the index is old: run `drag-lint index --project <x.dproj>`.

They are checked in this order until `--max-dependants` is reached. A call the index could not resolve, in a unit that does not use the edited one, is not checked; the answer counts it as an unresolved name match.

## Settings

DelphiLSP needs the project's `<Project>.delphilsp.json`. RAD Studio writes it when the Code Insight option **Generate LSP Config** is on and the project is opened. The file is found as [lsp --proxy](lsp-proxy-merge) finds it: in the folder of the unit and the folders above it, the project that lists the unit first, else the nearest. A project in another folder (`src\app` for a unit in `src\lib`) is not found that way: name it with `--project <x.dproj>` or `--delphi-lsp-config <file>`. A file older than the `.dproj` is used, with a note.

## Options

| option | meaning |
|---|---|
| `--buffer <file>` | check this text as the unit, before it is written; the dependants see it too |
| `--project <x.dproj>` | use the settings file beside this project |
| `--delphi-lsp-config <file>` | use this settings file |
| `--db <file>` | the project's index; default: the project's own |
| `--max-dependants <n>` | check at most n dependants (default 40; 0 = the unit only) |
| `--timeout-ms <n>` | longest wait without an answer (default 60000); DelphiLSP always gets at least 30 s to start; a value below 1 or not a whole number is refused (exit code 2) |
| `--stdin` | answer many requests with one DelphiLSP, see below |
| `--json` | one JSON object: `verdict`, `exitCode`, `coverage`, `reasons`, `errors`, `checked`, `notChecked`, `notes`, `warm`, times |
| `--delphi-lsp <exe>`, `--delphi-lsp-bits 32\|64` | another DelphiLSP.exe |
| `--trace <file>` | append every message |

## Warm session

Starting DelphiLSP and reading the project is the slow part. `--stdin` keeps one DelphiLSP: write one request per line, `<unit>` or `<unit><TAB><buffer file>`, and read one JSON line per answer. Files that changed on disk between two requests are read again. Another project, or a missed answer, starts a new DelphiLSP; `warm` in the answer says which it was. The end of the input ends it.

Measured 2026-12-16 on a busy machine, all times in ms:

| project | start of DelphiLSP | unit, cold | unit, warm | dependants, warm | whole request, cold / warm |
|---|---|---|---|---|---|
| 4 sources, 3 dependants | 220 - 340 | 1340 - 1520 | 530 | 530 - 580 | 2300 - 3000 / about 1100 |
| drag-lint (700 files), 2 dependants | 235 - 280 | 7500 - 9000 | 590 - 750 | 4250 - 4940 | 15600 - 18300 / about 6900 |

A unit that nearly every other unit uses (236 dependants) took 30 s for the first 40 of them.

`rename` and `lint --fix` can run the same check before they write: [--verify-edits](verify-before-write).

Guard: `tests\dltester\areas\v170verifyedit`.
