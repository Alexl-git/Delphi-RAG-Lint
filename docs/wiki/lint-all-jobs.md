# `lint-all --jobs`: the files in several processes (2.9)

```text
drag-lint lint-all --db app.sqlite --jobs 4
```

runs the per-file part of a lint-all in four processes. The report is the same as with one process, byte for byte: the
same findings in the same order, in text, JSON and SARIF, and the same exit code.

## What runs where

1. The first process opens the index, lists the files and starts n more of itself.
2. These begin with the long project-wide passes: `project-rules`, `v151 project checks`, `class-metrics`, `duplicate-code`,
   `taint`, `interface-cycles` and `missing-doc` (before 2.12 only `project-rules` and `taint`). Each process takes the next
   pass, as long as there is one. Then it goes on with the files: each takes the next one from a common list, the longest
   files first, until none is left. Then they share the check of the doc comments (`doc-drift` and its three relatives) in
   the same way.
3. The first process puts what they found into the order of the files. Then it goes through the project-wide rules in their
   order, takes over what is done and does the others, the review markers, the baseline and the report, as it does without
   `--jobs`.

Only step 2 gets faster. `--timings` shows how much of a run it is (`per-file scan`, `doc-drift` and the passes named above in a run
without `--jobs`; with it the first row holds them all); see [lint-all-speed](lint-all-speed).

## How many

- `--jobs` takes a number from 1 to 32. Anything else is refused with exit code 2. There are never more processes
  than files.
- Without `--jobs` (since 2.10) the run chooses: one process for each 40 files, at most 8, and a quarter of the
  processors stays free. When the free memory is short, or a process cannot be started or ends early, one process does
  the whole run; only the second case prints a note. `DRAGLINT_LINT_JOBS=1` makes one process the rule, another number
  sets that number.
- Each process counts as 1024 MB, and 2048 MB stay free for the rest of the PC. When the free memory does not hold
  n processes, fewer start, and a line that begins with `WARNING: lint-all: --jobs` says how many.
- All of them together may use 2048 MB for each process and 2048 MB more for each project-wide pass, and not more. Since 2.12 a
  process gives the memory of the syntax trees back after each pass. `--timings` says how much memory they and the first
  process had at most, how many ran and what the limit was. In the `timings` object of `--notices-file` these are
  `scan_peak_mb`, `scan_processes` and `scan_limit_mb`; `scan_doc_drift_cpu_seconds` is the share of `doc-drift` and
  `scan_project_wide_cpu_seconds` that of the project-wide passes; `--timings` names them.
- A run with `--fix` uses one process and says so.

## When a process fails

A process that cannot start, ends early, hands back half a result or needs more memory than there is ends a run with `--jobs`: exit
code 2, a line `ERROR: lint-all --jobs: scan process 2 of 4 (process id 1234) ...` with its last output lines, and no report. A
shorter report never appears.

A file that ends the process that reads it (a crash, not a memory limit and not a kill from outside) does not end the run: the
files are looked at again without it, at most four times, and the summary counts it as a file that was not read, with the exit
code of the process.

When one of the project-wide passes raises an error in such a process, the first process does it once more itself, and the run
names the rule as it does without `--jobs`.

When the run itself is ended, by Ctrl+C or by the task manager, Windows ends its processes with it.

## Two things to know

- A rule that takes more than 60 seconds for one file is left out for this file, and the run names it (`rule-skipped-budget`).
  The time is counted on the clock, so such a file can fare differently on an overloaded PC, with any number of
  processes. `--no-budget` switches the limit off.
- `DRAGLINT_PROFILE` describes the first process; of a pass that ran in another one it shows the lines of that pass and the
  memory held after it.

## Measured

On a PC with other work running at the same time, so take the times as a rough guide:

| project | processes | time | processor time | most memory, all together |
|---|---|---|---|---|
| a thread library | 1 | 120 s | 119 s | |
| | 4 | 73 s | 156 s | 1.5 GB |
| a business application, more rules on | 1 | 338 s | 336 s | |
| | 4 | 174 s | 412 s | 1.6 GB |
| drag-lint itself, 1127 files | 1 | 1687 s | 1647 s | |
| | 8 | 299 s | 1900 s | 6.6 GB |

In the last run the work of the eight processes took 240 s and the rest, which one process does, one minute.

See also [lint-all-speed](lint-all-speed), [lint-all-project-phase-speed](lint-all-project-phase-speed), [run-notices](run-notices).
