# coverage

Answers "how much of my code do the tests run?" from the report that `import-coverage` ([import-coverage](import-coverage)) stored
beside the index, and gates a build on it. It reads the index and that file only: it runs no test and writes nothing.

```
drag-lint coverage --db <file.sqlite> [--by unit|routine] [--under <pct>] [--changed-since <rev>] [--fail-under <pct>] [--json]
```

## What it prints

Without options, one line per unit (lines that ran, lines counted, percent) and the total last. A line counts when the report
counts it; comments and declarations are in neither number. `--under 80` lists only the units under 80 %.

`--by routine` reads the per-routine ratios of the report instead of the lines. It cannot be narrowed with `--changed-since`:
the index has no routine end line, and a guess is not an answer.

## Coverage of new code

`--changed-since <rev>` keeps only the lines that changed since the revision (git or hg; the working copy that holds the folder of
the index file; the same line reader as `lint-all --changed-since`). A new file counts whole. A changed file that the report does not
list is named (`changed file without coverage data`), not counted. A revision the tool does not know is refused (exit 2).

If no changed line can run (only comments or declarations changed, or nothing changed) the answer is `nothing to cover` and the exit
code is 0, with or without `--fail-under`.

A changed file whose source is newer than the report is refused: the report's line numbers belong to the older text and the verb does
not shift them. Run the tests, import the report again, then ask.

## The gate

`--fail-under <pct>` exits 1 when the percentage is under the limit. At the limit it passes (3 of 4 lines pass `--fail-under 75`;
`--fail-under 75.1` fails). The percentage is the one of the whole answer: all lines, or the changed lines with `--changed-since`.
A gate failure is not a lint finding, so this is a verb of its own and not a flag of `lint-all`.

## Needs line data

Line data comes from a report written with `-xml -xmllines` (DelphiCodeCoverage) or a Cobertura report with `line` rows. Without
line data, or with no report imported at all, the verb exits 2 and says why; it never falls back to a guess from the per-routine ratios
(except `--by routine`, which is that reading by design).

## JSON

`by`, `changed_since`, `items[{name, covered, counted, percent}]`, `covered`, `counted`, `percent`, `nothing_to_cover`,
`fail_under` and `passed` (with `--fail-under`), `changed_files_without_coverage`.

Exit 0 = answered, gate passed, or nothing to cover; 1 = gate failed; 2 = usage error or refusal (no `--db`, no imported report, no
line data, unknown revision or no working copy, stale changed file, bad percentage); 3 = unknown flag.

## How this was tested

DelphiCodeCoverage is not installed on the build machine, so the tests (`v210covgate`) use reports written by hand in the shape the tool's
source writes with `-xml -xmllines`, and a real git repository made in the scratch folder for the changed lines. A run of the tool on a real
test program is still to be checked.