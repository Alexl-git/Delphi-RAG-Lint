# Where to start: the repair order

**A project has 800 findings. Which unit do you open first?** `metrics --repair-order` puts the units and routines that have lint
findings in an order: where the findings are heavy, the code changes often, many others depend on it, it is hard to read and no
test holds it. Each entry says in one line why it stands there and gives the commands for the next step.

```
drag-lint metrics --repair-order --db <project.sqlite>                                   (runs lint-all first)
drag-lint lint-all --db <project.sqlite> --json > now.json
drag-lint metrics --repair-order --db <project.sqlite> --findings now.json               (a saved run: seconds)
drag-lint metrics --repair-order --db <project.sqlite> --findings now.json --html --output order.html
```

It is an order to begin with, not a grade. The numbers compare places inside one project; they say nothing about its quality, and
two projects cannot be compared with them.

## The formula

```
priority = F x (1 + 2 C + 1 K + 1 S + 0.5 T)
```

| letter | what | how |
|---|---|---|
| F | findings | for each rule its weight x the square root of its number of findings, added up. Weights: error 10, warning 3, info 1, hint 0.3; half of that when the rule has an automatic fix (`fix_tier` `auto` in `rules --json`) |
| C | change | `s / (s + 10)`. s = the commits of the file; the newest commit of the history counts 1, and half of it for each 90 days of age |
| K | callers | `n / (n + 10)`. n = the units that use the unit, or the routines that call the routine |
| S | complexity | `n / (n + 20)`. n = the cyclomatic complexity; for a unit that of its hardest routine |
| T | untested | 0 when a DUnitX test reaches the routine within 6 calls, 1 when none does; with imported [coverage](import-coverage) the part not covered. For a unit the mean of its routines, each weighing its complexity |

* The square root is there because forty findings of one rule are mostly one decision, made once.
* A unit without findings is not in the list: there is nothing to repair.
* A number does not change because another unit was repaired: no factor is measured against the rest of the project.
* The formula with the weights in use stands in every answer, and every number can be traced: `--json` and the page list the findings and
  the commits of each entry.
* The same input gives the same order. The age of a commit is counted from the newest commit of the history, not from today.

## What you get

Two lists, units and routines, 10 entries each (`--top <n>`, 0 = all). `by number of findings alone: place 5` beside an entry says where
it would stand if only the number of findings counted, so you see what the other factors changed.

* **Text**: the default.
* **`--json`**: schema `repair-order/1`. `formula`, `history`, `tests`, `notes`, then `units[]` and `routines[]` with `place`,
  `place_by_count`, `name`, `file`, `line`, `priority`, `why`, `factors` (a factor that is not known is `null`), `findings[]`,
  `commits[]` (`id`, `date`, `weight`) and `next[]`. `--top` cuts the lists; `units_total` and `routines_total` hold the whole numbers.
* **`--html --output <file>`**: one page, light and dark, without external links. A line number opens the source in RAD Studio or VS Code.
* **DL Console**: Charts tab, question *Project: Repair order (where to start)*.
* **MCP**: the tool `repair_order`.

## History: git and hg

The commits are read from the working copy the units lie in, with `git log` or `hg log`; several repositories in one project are
read each. Nothing is written. As in [change-coupling](ask-change-coupling), merge commits do not count, a commit over 40 files (a
formatter run, a first import) is left out and counted, and a renamed file starts again. `--since <rev|YYYY-MM-DD>` reads only later
commits.

* Without a repository the report says `history: none` and orders by the rest; C is then "not known", which is not the same as 0.
* The history is one of files and lines, not of routines: a routine has the C of its file. Among the routines of one unit C therefore
  says nothing; findings, callers and complexity decide.
* The answer holds commit ids and days. It holds no author, no commit message and no count per person.

## Tests

The tests of the index itself are followed. When they are in an index of their own, name it: `--coverage-db <index of the test project>`.
Only DUnitX tests are recognised. A test that reaches a routine through an interface is not always seen, so read T = 1 as
"no test found", not as "not tested". Without tests and without coverage T is "not known".

## Weights of your own

In `drag-lint-lint.json`; every name is optional, and a name or a value the report does not know stops it with exit 2:

```json
{
  "repair_order": {
    "severity": { "error": 10, "warning": 3, "info": 1, "hint": 0.3 },
    "automatic_fix": 0.5,
    "weights": { "change": 2, "callers": 1, "complexity": 1, "untested": 0.5 },
    "half": { "change": 10, "callers": 10, "complexity": 20 },
    "half_life_days": 90
  }
}
```

With all four `weights` at 0 the order is that of the findings alone.

## Which code is in it

The findings are those of `lint-all`, so its settings hold: `exclude_paths`, the filter for third-party code, the profile and the
`dl:ok` reviews. Generated code that `exclude_paths` names is not in the order. `--in <path prefix>` keeps one folder.

## Read it carefully

* The order is no better than the findings. A rule that is wrong for your code pushes a unit up; switch it off or review it first.
* A large unit collects findings of many rules and commits for many reasons. If a unit is first only because it is large, go by the
  routine list.
* Old code that nobody touches stands low even when it has many findings. That is meant: a repair there pays later.

Related: [findings-map](ask-findings-map) and [hotspots](ask-hotspots) draw the units as a map, [risk](ask-risk) ranks routines by
complexity and coverage without findings, [metrics](metrics) prints the rows this report counts with.

Exit codes: 0 = written; 1 = the output file cannot be written; 2 = refused (a flag that does not fit, an index, config, findings
document or `--since` that cannot be used); 3 = unknown flag.
