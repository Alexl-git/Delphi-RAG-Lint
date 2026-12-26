# Where the time of a lint-all goes, and what `--rule` saves (2.9)

`drag-lint lint-all --rule a,b` computes only what the rules `a` and `b` need, and `--timings` says where the
time of a run went.

## `--rule` with one rule or a list

The rows of a narrowed run are the rows that the full run reports for these rules. What changes is the work:

| Part of the run | Before 2.9 | 2.9 |
|---|---|---|
| flow checks (`used-before-assignment`, `object-leak`, `write-only-local`, ...) | every analysis, for one flow rule too | only the analyses the listed rules read |
| rule groups (about 100 groups, most of the newer rules) | up to ten listed rules took one pass each, a longer list ran every rule | one pass; a group without a listed rule is not called |
| type checks | every comparison looked up | the string comparison rule looks nothing up when it is not listed |
| per-file scan with only project rules listed | every file read, preprocessed and looked at | each file is opened (one that cannot be read is still named), nothing else |
| search for review markers | every file read | left out when every listed rule is reported anyway |
| class metrics and taint rules | a list ran all of them | only the listed ones |

The full run profits too: a rule group whose rules are all switched off is not called.

Two rules can report the same place, and then the full run keeps the row of the more exact one. Ask for the other
one alone and you get its row at that place as well, as before.

A list that names a rule about unused or stale review markers (`review-marker-unused`, `review-marker-stale`) needs the
findings of every other rule, so it costs a full run.

## `--timings`

```text
drag-lint lint-all --db app.sqlite --rule object-leak,write-only-local --timings
```

prints a table on stderr when the run is over:

```text
lint-all timings: phase                                 seconds      cpu s
  open store                                               0.02       0.01
  per-file scan                                            9.15       8.90
  project-rules                                         skipped   no rule of this run needs it
  ...
  total                                                   12.31      11.72
  checks of the per-file scan, all files together
    flow checks                                            6.02
    rule groups                                         skipped   no rule of this run needs it
```

- `seconds` is elapsed time, `cpu s` the processor time of the whole process in the phase. On a busy PC compare the
  processor time.
- A skipped row says why: no rule of this run needs it, its rules are switched off, or the project has no layers file.
- The findings, the exit code and stdout are the same with and without `--timings`.

For a script, add `--notices-file times.json`: the row with `"rule": "lint-timings"` has a `timings` object
(see [run-notices](run-notices)).

```json
{ "rule": "lint-timings", "kind": "notice",
  "timings": { "seconds": 12.31, "cpu_seconds": 11.72,
    "phases": [ { "phase": "per-file scan", "ran": true, "seconds": 9.15, "cpu_seconds": 8.9 },
                { "phase": "project-rules", "ran": false, "seconds": 0, "cpu_seconds": 0, "skipped_because": "no rule of this run needs it" } ],
    "checks": [ { "check": "flow checks", "ran": true, "seconds": 6.02 } ] } }
```

The time of writing the report is in the table, not in the object: the object is part of the report.

A query rule (a `.scm` file) that is switched off does not run its query either, in `lint` and in `lint-all`. It runs when
`--enable`, the configuration, `--rule` or a review marker names it.

## Measured

CPU seconds of one run (Win64, no progress sink), before and after this change. The rows of the narrowed runs are the
same before and after, and the same as in the full run. The full run reports the same bytes as before; its time did not
change, the differences are noise of a loaded machine.

| Code | Full run | Five rules (`write-only-local`, `string-equality-comparison`, `member-could-be-private`, `unused-public-symbol`, `double-free`) | Twelve cheap rules on inheritance and exceptions |
|---|---|---|---|
| a library of about 300 files | 143 -> 135 | 18 -> 12 | 60 -> 6 |
| a client program of about 600 units | 453 -> 450 | 54 -> 34 | 192 -> 17 |
| drag-lint itself, 1028 files | 1658 -> 1707 | 271 -> 129 | 542 -> 50 |

See also [lint-all-project-phase-speed](lint-all-project-phase-speed), [Run-Lint-All-Full-Report](Run-Lint-All-Full-Report).
