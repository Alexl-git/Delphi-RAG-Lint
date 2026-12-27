# Per-rule time budget (BUDGET, 1.52)

The budget is **processor time** of the thread that runs the rule (2.10; until 2.9 it was wall time): the same
program gives the same findings on a busy and on an idle machine.

One slow rule on one huge unit used to hold up a whole `lint-all` (a v151 rule once took
148-166 s on a 20k-line file). Since 1.52 the v151/v152 rule frame gives every rule a time
budget per file: a rule that needs longer than the budget on a file is skipped for that
file, and the file gets one `rule-skipped-budget` note that names it.

## The budget

| Setting | Meaning |
|---|---|
| default for `lint` (one file, the IDE path) | 2000 ms of processor time per rule per file |
| default for `lint-all` (2.5) | a coarse 60000 ms ceiling per rule per file (scaled like any budget); a `rule_time_budget_ms` the lint config gives replaces it |
| `"rule_time_budget_ms": 5000` in the lint config (`drag-lint-lint.json`, or `--config`) | another budget |
| `"rule_time_budget_ms": 0` | budget off: no rule is ever skipped |
| `--no-budget` on `lint` / `lint-all` | budget off for this run (release measurements) |
| environment `DRAGLINT_NO_BUDGET=1` | budget off for the process (same as `--no-budget`) |

The budget grows with the file (1.64): one more base budget per 256 KB, at most 8x. Since 1.69
(DFMFLAKY) the size is the unit PLUS its form file, because the form rules run under the same budget.

The time is measured in the frame: each `Wants(<rule>)` a rule group makes before it
computes a rule starts that rule's time slice, and the slice ends at the next rule or when
the group hands control back. Time a group spends before it asks for any rule is charged to
the group (`lane:<NAME>` in the note). A rule that comes back late is not interrupted: its findings
for that file are dropped and it is not asked again for that file (its DFM and raw-byte
passes included).

## A rule that never comes back (2.10)

Windows gives no safe way to stop one thread in the middle of a rule. So a second thread watches, and when a rule
stands still the run is given up and done again without that rule on that file; `lint-all --jobs` repeats only the scan.
stderr says so at once, and the report names the rule and the file like any other rule that was not finished in time:

```
rule writeln-in-gui-app did not end on C:\src\Big.pas: ended after 60 s of processor time. The run starts again without it there.
```

| A rule stands still when | Limit |
|---|---|
| it has a budget and used 10 times that budget, and at least 60 s of processor time (its findings were lost at the budget already) | processor time |
| one rule on one file has not come back for 30 minutes, whatever it does | wall time |
| a rule over the whole project has not come back for 2 hours | wall time |

After more than 8 such rules the run ends with exit code 2 and no report. `--no-budget` and `DRAGLINT_NO_BUDGET=1` switch the
watch off too, and a config with `"rule_time_budget_ms": 0` does for the rules that have a budget. Only `lint`,
`lint-all` and `lint-project` are watched: not a lint inside another command, not the MCP server.

## Other time limits

| Limit | Counts | When it is reached |
|---|---|---|
| a rule of your own on the index (`timeout_ms`), and all of them together: 10 s in `lint`, 60 s in `lint-all` | processor time (2.10) | the notice `index-rule-failed` names the rule |
| the same in the editor: 1.5 s together | wall time, because the answer must come soon | the same notice at the top of the file |
| the full check of a saved file in the editor: 8 s without output and without processor time (16 s for a library unit) | wall time | the findings of the quick check stay, with the notice `full-check-missing` at the top of the file (2.10) |
## What you see

A run that left a rule out says so everywhere (2.8); "not finished" never looks like "clean".
`drag-lint lint Big.pas --rule writeln-in-gui-app`, where that rule overran, prints

```
0 finding(s) -- incomplete: 1 rule(s) not finished in time on 1 file(s): writeln-in-gui-app (Big.pas)
```

and exits 2 instead of 0, as after a rule that failed, which the same line names: `7 rule(s) failed on 1 file(s): ..` (2.10; 1 stays 1: there are findings). Up to 2.7 it printed
`0 finding(s)` and exited 0. The summary of `lint-all` ends the same way. (The MCP tool `lint` and the language server's own pass have no time budget.)

stderr names the rules and their files, at most three each (not with `--quiet`):

```
lint-all: rule budget: 3 skip(s) on 2 file(s): dictionary-get-without-check (1 file: Big.pas), writeln-in-gui-app (2 files: Big.pas, Main.pas)
```

`--json` holds one row per file, with every rule that was left out there:

```json
{ "rule": "rule-skipped-budget", "severity": "info", "file_path": "Big.pas", "start_line": 1, "start_col": 1,
  "end_line": 1, "end_col": 1, "message": "writeln-in-gui-app (2140 ms) exceeded the per-rule time budget of 2000 ms of processor time on this file and was skipped for it; raise rule_time_budget_ms in the lint config (0 = off) or run with --no-budget to get its findings",
  "skipped_rules": ["writeln-in-gui-app"], "incomplete": true, "kind": "notice" }
```

SARIF has the same text as a `toolExecutionNotifications` entry and `properties.incomplete` on the invocation.
The row is a [run notice](run-notices), no finding: it does not count, `--fail-on` and baselines ignore it, and
since 2.8 neither `--rule` nor `"disabled": ["rule-skipped-budget"]` hides it.

## Things to know

- Processor time differs a little too: the same work costs more of it on another machine, and some more when all
  processors are busy. So `lint-all` keeps its coarse 60 s ceiling, which only a pathological unit reaches, and a tight
  `rule_time_budget_ms` can still decide differently for a rule that is close to it. Windows counts processor time in
  steps of about 16 ms, so a budget below 50 ms says little.
- Only the v151/v152 rule groups are budgeted in 1.52; the tree-sitter query rules, the AST
  checks and the project-wide pass are not.

## Near the parse limit

The indexer does not parse a unit larger than `settings.maxParseFileKB` (default 2048 KB):
it prints `SKIP <path>: <n> KB exceeds parse limit` and the unit has no symbols. Since 1.52
a unit within 10% of that limit gets a warning line at index time, so you can split it
before it silently drops out of the index:

```
  WARN C:\src\Big.pas: 1900 KB is within 10% of the parse limit (2048 KB); a little more code
  and the unit is no longer indexed (settings.maxParseFileKB)
```
