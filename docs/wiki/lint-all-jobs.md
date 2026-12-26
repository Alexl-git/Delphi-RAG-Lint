# `lint-all --jobs`: the files in several processes (2.9)

```text
drag-lint lint-all --db app.sqlite --jobs 4
```

runs the per-file part of a lint-all in four processes. The report is the same as with one process, byte for byte: the
same findings in the same order, in text, JSON and SARIF, and the same exit code.

## What runs where

1. The first process opens the index, lists the files and starts n more of itself.
2. Each of these takes the next file from a common list, the longest files first, until none is left.
3. The first process puts what they found into the order of the files. Then it does the project-wide rules, the review
   markers, the baseline and the report, as it does without `--jobs`.

Only step 2 gets faster. `--timings` shows how much of a run it is (`per-file scan`); see [lint-all-speed](lint-all-speed).

## How many

- `--jobs` takes a number from 1 to 32. Anything else is refused with exit code 2. Without `--jobs` one process does
  everything. There are never more processes than files.
- A process is planned with 1024 MB, and 2048 MB stay free for the rest of the PC. When the free memory does not hold
  n processes, fewer start, and a line that begins with `WARNING: lint-all: --jobs` says how many.
- All of them together may use 2048 MB for each process and not more. `--timings` says how much memory they and the first
  process had at most, how many ran and what the limit was. In the `timings` object of `--notices-file` these are
  `scan_peak_mb`, `scan_processes` and `scan_limit_mb`.
- A run with `--fix` uses one process and says so.

## When a process fails

A process that cannot start, ends early, hands back half a result or needs more memory than there is ends the run: exit
code 2, a line `ERROR: lint-all --jobs: scan process 2 of 4 (process id 1234) ...` with its last output lines, and no report. A
shorter report never appears.

When the run itself is ended, by Ctrl+C or by the task manager, Windows ends its processes with it.

## Two things to know

- A rule that takes more than 60 seconds for one file is left out for this file, and the run names it (`rule-skipped-budget`).
  The time is counted on the clock, so such a file can fare differently on an overloaded PC, with any number of
  processes. `--no-budget` switches the limit off.
- `DRAGLINT_PROFILE` describes the first process only.

@MEASURED@

See also [lint-all-speed](lint-all-speed), [lint-all-project-phase-speed](lint-all-project-phase-speed), [run-notices](run-notices).
