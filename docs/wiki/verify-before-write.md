# --verify-edits: does the edit compile, before it is written?

`rename --apply` and `lint --fix --apply` can show their new texts to DelphiLSP, the compiler front end of RAD Studio, before they write a file. When the edit brings a new compile error, nothing is written and the error is shown with its file and line.

```
drag-lint rename --kind symbol --name <QName> --to <New> --db <db> --project <X.dproj> --apply --verify-edits
drag-lint lint <unit.pas> --db <db> --project <X.dproj> --fix --apply --verify-edits
```

`--verify-strict` does the same and also refuses an edit that could not be fully verified.

The check is off unless one of the two options is given. It comes before the [compile gate](lint-fix-compile-gate) and does not replace it: the gate builds the project before and after the write, the check needs no build and changes no file.

## What is checked

1. Every edited unit, with all edited texts in memory at once.
2. The dependants of each edited unit whose part above `implementation` changes, found as [verify-edit](verify-edit) finds them. Other edits cannot be noticed by another unit, so only the edited units are checked then, and the answer says so.
3. If there are errors, the same units as they are on disk now. An error that is there already does not stop the write. The answer counts such errors, because they can hide a new one.

Not checked: form files (`.dfm`), include files, linking, and other projects that compile the same units. An edit of an include file, or of a unit that another project compiles too, is never called fully verified.

## The answer

One line on standard error starts with `verify-edits:`.

| line | meaning | `--verify-edits` | `--verify-strict` |
|---|---|---|---|
| `OK for what was checked` | no new compile error; the line names what was checked and what was not | writes | writes |
| `ERRORS` | new compile errors, listed above the line as `file(line): Error code: message` with the lines of the edited text | exit 1, nothing written | exit 1, nothing written |
| `NOT FULLY VERIFIED` | no new error, but a dependant, the index or another project was missing | writes | exit 2, nothing written |
| `NOT VERIFIED` | no `.delphilsp.json`, no DelphiLSP, or no answer in time | writes | exit 2, nothing written |

Writes means: goes on as without the option, the compile gate included.

Example: `missing-const-param` adds `const` to a parameter. The unit itself is right, but another unit assigns the routine to a procedure variable of the old shape:

```
C:\demo\DemoUser.pas(16): Error E2009: Incompatible types: 'Parameter lists differ'
verify-edits: ERRORS -- 1 new compile error(s); checked 1 edited unit(s) and 3 of 3 dependant(s) found; ...
REFUSED (verify-edits): lint --fix: the edit brings 1 new compile error(s), listed above with the lines of the edited text; nothing written
```

## Options

`--delphi-lsp-config <file>`, `--max-dependants <n>`, `--timeout-ms <n>`, `--delphi-lsp <exe>`, `--delphi-lsp-bits 32|64` and `--trace <file>` work as for [verify-edit](verify-edit). The settings file is the one beside `--project`. A `--timeout-ms` below 1 or not a whole number is refused (exit code 2), by `rename` with or without `--verify-edits`, by `lint` with `--verify-edits` or `--verify-strict`.

* A run that writes nothing (`--plan`, a dry run, `rename --json`) says that nothing was checked.
* The fixes of `redundant-cast` and `with-statement` write through a build of their own and are not shown to DelphiLSP. `--verify-edits` says so; `--verify-strict` refuses them.
* `lint-all --fix` does not have the options yet.

## Time

Each call starts its own DelphiLSP, which is most of the time. Added time per rename, measured 2026-12-16 on a busy machine:

| project | edited units + dependants | rename alone | added by the check |
|---|---|---|---|
| 4 sources | 3 + 1 | 0.15 - 0.2 s | 2.8 - 5.0 s |
| drag-lint (700 files) | 2 + 2 | 1.4 s | 13 - 14 s |

Rename alone is without the compile gate. Errors cost one more round, for the texts on disk.

Guard: `tests\dltester\areas\v170verifywrite`.
