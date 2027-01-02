# lint-all

`drag-lint lint-all` lints every unit of a project index with the full rule set. `drag-lint lint <file>` is a
strict subset: the project-wide rules (unused-public-symbol, unused-unit-in-uses, the uses-edge and
duplicate-global rules and every taint-* rule) can only fire here, because they need the whole index.

```
drag-lint lint-all --db <db>
drag-lint lint-all --project <App.dproj>
drag-lint lint-all --db <db> --rule god-class,unused-public-symbol --json
drag-lint lint-all --db <db> --changed-since <rev>
drag-lint lint-all --db <db> --fix            (preview; --fix --apply writes)
```

## What it needs
An up-to-date index of the project: reindex first (`drag-lint index --project <App.dproj> --db <db>`), because a
stale index lints code that no longer exists. A second `--db` is the library slot, not another project;
`--library-db <lib>|none` names it explicitly and a missing file refuses with exit 2.

## Main options
- `--db <file.sqlite>` / `--project <.dproj>`: the index to lint; `--project` reports only the units that project compiles.
- `--rule <id>[,<id>...]`: run and report only those rules; naming an off-by-default rule opts it in for the run.
- `--disable id,...`: switch rules off for this run; `--profile <name>` picks a rule profile.
- A source file that cannot be opened (locked, no access) is skipped and named on stderr (notice `unreadable-files`, from 2.7 also a row with `"kind": "notice"` in the `--json` array); the other files are linted, and a run that would exit 0 exits 2.
- A rule that raises an exception costs only its own findings for that unit (2.7): stderr and a `rule-skipped-error` row in the `--json` array name the rule, the file and the message, all other rules report, and a run that would exit 0 exits 2. A stack overflow in a rule is handled the same way, in the 32-bit engine since 2.15.
- A rule that runs over its time budget on a file is left out there, and the run is incomplete, not clean (2.8): the summary ends `-- incomplete: N rule(s) not finished in time on M file(s): <rule> (<files>), ..`, see [rule-time-budget](rule-time-budget).
- A settings file that cannot be read (locked) is waited for one second; then the run ends with `error[unreadable-settings]` and exit 2, and nothing is linted. The same holds for a baseline and a rule file.
- `--changed-since <rev>`: keep only findings on lines changed since a git or hg revision (exit 2 when it cannot decide).
- `--json`, `--output <report.txt>`, `--labels`, `--quiet`: report format, destination and progress output.
- `--fix [--apply]`: repair every fixable finding across the project; a dry run without `--apply`. With `--json --output <file>`
  the list of repairs goes to the file (2.8; before, it went to the console and the file was not written).
- `--shared-db <db>`: another project's index, repeatable; units both projects compile are judged with it too. See [shared-unit](shared-unit) for which projects are asked.
- `--own-root <folder>` (2.10), repeatable: one more folder of the project's own code. A project with only a `.dpr` owns the folder of the `.dpr` and below and the folders of the units the `.dpr` names with a path; what only a search path finds is left out and counted; see [own filter](v154-own-filter).
- `--profile legacy` (2.10): for old programs, without the rules of pure style; see [house profiles](house-profiles).
- `--no-tips` (2.10): no advice line at the end of a text report with more than 1,000 findings.
- `--companion-db <db>` (2.10), repeatable: the index of the test program, or of another project with the same units. `speculative-generality` stays silent for a type that has another heir there; see [smell rules](smell-rules-and-repair-time).
- `--counterpart-db <db>`, `--dl-only`, `--no-budget`, `--lint-third-party`, `--no-preprocess`: see `drag-lint --help`.

## Pitfalls
- A vendored folder inside the project folder is linted as your own code until `excludeRoots` names it in
  `<project>\_D-RAG\drag-lint-project.json`.
- Run both `lint <file>` and `lint-all` before calling code lint-clean; the per-file run misses the project-wide rules.
- `--fix` can rewrite many files at once: read the preview first.

## One cause, one finding (2.11)
A cause that one change repairs is reported once, with the number or the names of the places:
- `used-before-assignment`, `maybe-used-before-assignment`, `not-assigned-interface`: once per variable and routine.
- `foreign-form-control-access`: once per unit and form. `component-palette-icon`: once per unit. `legacy-tlist`: once per list and unit.
- `used-unit-not-resolvable`: once per missing unit; the other files that use it stand in the message. A unit of the IDE that exists only in `designide.dcp` (`DockForm`, `DeskUtil`) counts as known when Delphi is installed (2.17).
- `duplicate-unit-on-search-path`: once per name. In the index of a folder, copies that each lie beside a program of their own
  (the `Unit1` of every demo) are no conflict.
- `unused-global`: five or more unused interface constants of one unit are one finding; so are five or more unused interface types, five or more
  routines of the implementation that nothing calls, and five or more unused constants of the implementation with the same prefix.
- `duplicate-code` leaves out two files of the same name: `duplicate-unit-on-search-path` says it already. A finding in a unit whose heading
  names a generator and says "do not edit" or "do not modify" is left out too (2.20).
- An unused component of a data module is reported by `datamodule-component-unused` only, not a second time by `dfm-component-unused`.

The text report also prints the same sentence only once per file when it would stand there five times or more: the line ends with
`the same at lines ...`, and a note says how many findings are printed that way. The counts, `--json`, SARIF and the exit code
still hold every finding.

Rules of your own, written as a query on the index, run here too: see [own-rules](own-rules).

## What three rules leave out (2.18)
`case-same-branches`
- A `case` that is a table is not reported: one short statement per label, also between `begin` and `end` or on two lines. A branch with only a comment counts as a row.
- One row stays reported: at least four rows are the same statement with a text of their own, or with the name of their label in it, and a single row
  repeats another. It looks like a copy that nobody changed. Other copied rows of a table are not found.
- Branches that differ only in a part under `{$IFDEF}` are not the same.

`try-except-swallowed`: a handler that tells of the error is not reported. It
- raises, logs, shows a message or reads the exception,
- calls a routine whose name speaks of an error and hands something over (`SendErrorNotification(x)`, `SSLerr(x)`),
- writes `Result`, the name of the function, a `var` or an `out` parameter, also by `Inc`, `SetLength`, `VarClear` or `Finalize`,
- makes the same call as the `try` with the same first argument: `SetStatus(Row, True)` and `SetStatus(Row, False)`.

Two empty handlers hide nothing and are not reported: around `RaiseException` alone, which gives a thread its name in the debugger, and around a clean-up
inside the `except` part of another `try`. A handler that only sets a field stays reported.

`unused-global` does not report
- a routine, constant or variable whose name stands in an object file that the unit links with `{$L file.obj}`. When that file is not there, nobody can
  tell what it calls, and the routines and variables of the implementation are left out,
- a declaration marked `deprecated`: it is kept for callers outside,
- a constant in a list of codes (0, 1, 2, 3) or flags ($1, $2, $4) of at least four when two others of the list are used,
- a constant of the implementation whose neighbours have the same prefix and are partly used: the list is kept whole. The same holds for a routine taken over from a C
  header: an `external` one or a macro in capitals, with an underscore in its name. An import that is left over among used ones is not found any more.

- a constant in capitals with an underscore in the implementation of a unit that links object files, and the second name of a C structure
  (`SHITEMID = _SHITEMID`): both are taken over from the C header. In a list with one prefix and values one after the other one used neighbour is enough.

`--fix` leaves the one finding for a table alone: a person decides what is left over.

By default only the implementation part of a unit is judged (2.18): no other unit can see its names, so an unused one is left over. The interface part of a
library is meant for programs that the index does not hold. For a program of which the index has all the source, switch it on:

```json
{ "params": { "unused-global": { "sections": "all" } } }
```

`sections` takes `implementation` (default) or `all`. A `dl:ok unused-global` marker on a name of the interface part has nothing to do while that part is off; `lint-all` names it among the markers without a finding.

## What cyclomatic-complexity counts (2.18)
Against the limit (30) a group counts as one decision. A group is the one-statement arms of one `case`, or of one `if` / `else if` chain.
- One statement: nothing, or one call, one assignment or one jump (`Exit`, `raise`, `goto`, `inherited`), also alone between `begin` and `end`.
- In full: an arm with two statements, a nested `if`, a loop, a `with`, a `try`, an `if` expression, an `and` or `or`, or an anonymous method; every `and` and `or` of
  a condition; ifs that stand one after the other.
- The message names both numbers when they differ: `82 (max 30; 42 when each group of one-statement arms counts once)`.
- Since 2.20 `for X in Y do` is a decision, like `for`, `while` and `repeat`. The number of a routine with such a loop is higher than before, in the index too after the next
  `index` run; a `dl:ok` marker stays valid and counts as re-measured (`review-marker-remeasured`).
- The index keeps the full number. `metrics`, the charts, the line of the Structure form, the `Complexity:` line of `document` and the hash of a `dl:ok` marker use that one.

## Per-rule examples
Pages that show one rule or switch through lint-all (for example the taint rules, secret-files or the
changed-since gate) carry their own example; this page owns the verb's usage, flags and pitfalls.