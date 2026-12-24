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

`drag-lint lint Big.pas` on a file where `writeln-in-gui-app` overran:

```
Big.pas:1:1: info: [rule-skipped-budget] writeln-in-gui-app (2140 ms) exceeded the per-rule
time budget of 2000 ms on this file and was skipped for it; raise rule_time_budget_ms in the
lint config (0 = off) or run with --no-budget to get its findings
```

`lint-all` prints one summary line after its totals when anything was skipped:

```
rule budget: 3 skip(s) on 2 file(s): dictionary-get-without-check (1 file), writeln-in-gui-app (2 files)
```

With `--json` (or another machine-readable format) the same line goes to stderr (1.69), so a
narrowed `--rule <id> --json` run no longer drops a skipped rule's findings without a trace.

`rule-skipped-budget` is category `other`, severity `info`, ON. Disable it like any rule
(`"disabled": ["rule-skipped-budget"]`) to hide the notes; the skips still happen.

## Things to know

- Wall time on a machine at 100% CPU is longer than on an idle one, so a rule near the
  budget can be skipped on one run and not on the next. That is why `lint-all` has only a
  coarse 60 s ceiling by default since 2.5 (only a pathological unit reaches it): the same engine, index and sources gave 13513 findings on
  one run and 13514 on the next on a busy machine. A `lint-all` report now depends only
  on the engine, the index, the sources and the lint config. Give `rule_time_budget_ms`
  in the lint config to bound a `lint-all` run anyway, and accept that its counts then
  depend on machine load.
- With `--rule <id>` the note is only shown when `<id>` is `rule-skipped-budget`; the
  skipped rule's findings are still dropped.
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
