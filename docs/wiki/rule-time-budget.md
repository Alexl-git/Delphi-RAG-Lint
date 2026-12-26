# Per-rule time budget (BUDGET, 1.52)

One slow rule on one huge unit used to hold up a whole `lint-all` (a v151 rule once took
148-166 s on a 20k-line file). Since 1.52 the v151/v152 rule frame gives every rule a time
budget per file: a rule that needs longer than the budget on a file is skipped for that
file, and the file gets one `rule-skipped-budget` note that names it.

## The budget

| Setting | Meaning |
|---|---|
| default for `lint` (one file, the IDE path) | 2000 ms per rule per file |
| default for `lint-all` (2.5) | a coarse 60000 ms ceiling per rule per file (scaled like any budget); a `rule_time_budget_ms` the lint config gives replaces it |
| `"rule_time_budget_ms": 5000` in the lint config (`drag-lint-lint.json`, or `--config`) | another budget |
| `"rule_time_budget_ms": 0` | budget off: no rule is ever skipped |
| `--no-budget` on `lint` / `lint-all` | budget off for this run (release measurements) |
| environment `DRAGLINT_NO_BUDGET=1` | budget off for the process (same as `--no-budget`) |

The budget grows with the file (1.64): one more base budget per 256 KB, at most 8x. Since 1.69
(DFMFLAKY) the size is the unit PLUS its form file, because the form rules run under the same budget.

The budget is wall time, measured in the frame: each `Wants(<rule>)` a rule group makes before it
computes a rule starts that rule's time slice, and the slice ends at the next rule or when
the group hands control back. Time a group spends before it asks for any rule is charged to
the group (`lane:<NAME>` in the note). A running rule is never interrupted -- there is no safe
way to stop it in-process -- so the skip takes effect when the rule returns: its findings
for that file are dropped and it is not asked again for that file (its DFM and raw-byte
passes included).

## What you see

A run that left a rule out says so everywhere (2.8); "not finished" never looks like "clean".
`drag-lint lint Big.pas --rule writeln-in-gui-app`, where that rule overran, prints

```
0 finding(s) -- incomplete: 1 rule(s) not finished in time on 1 file(s): writeln-in-gui-app
```

and exits 2 instead of 0, as after a rule that failed (1 stays 1: there are findings). Up to 2.7 it printed
`0 finding(s)` and exited 0. The summary of `lint-all` ends the same way. (The MCP tool `lint` and the language server's own pass have no time budget.)

stderr names the rules and the number of files (not with `--quiet`):

```
lint-all: rule budget: 3 skip(s) on 2 file(s): dictionary-get-without-check (1 file), writeln-in-gui-app (2 files)
```

`--json` holds one row per file, with every rule that was left out there:

```json
{ "rule": "rule-skipped-budget", "severity": "info", "file_path": "Big.pas", "start_line": 1, "start_col": 1,
  "end_line": 1, "end_col": 1, "message": "writeln-in-gui-app (2140 ms) exceeded the per-rule time budget of 2000 ms on this file and was skipped for it; raise rule_time_budget_ms in the lint config (0 = off) or run with --no-budget to get its findings",
  "skipped_rules": ["writeln-in-gui-app"], "incomplete": true, "kind": "notice" }
```

SARIF has the same text as a `toolExecutionNotifications` entry and `properties.incomplete` on the invocation.
The row is a [run notice](run-notices), no finding: it does not count, `--fail-on` and baselines ignore it, and
since 2.8 neither `--rule` nor `"disabled": ["rule-skipped-budget"]` hides it.

## Things to know

- Wall time on a machine at 100% CPU is longer than on an idle one, so a rule near the
  budget can be skipped on one run and not on the next. That is why `lint-all` has only a
  coarse 60 s ceiling by default since 2.5 (only a pathological unit reaches it): the same engine, index and sources gave 13513 findings on
  one run and 13514 on the next on a busy machine. A `lint-all` report now depends only
  on the engine, the index, the sources and the lint config. Give `rule_time_budget_ms`
  in the lint config to bound a `lint-all` run anyway, and accept that its counts then
  depend on machine load.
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
