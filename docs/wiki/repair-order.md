# Where to start: the repair order

**A project has 800 findings. Which unit do you open first?** `metrics --repair-order` puts the units and routines that have lint
findings in an order, from the weight of the findings, how often the code changes, how many others depend on it, how hard it is to
read and what coverage says. You can sort by each of these columns yourself. Each entry says in one line why it stands there and gives the commands for the next step.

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
| T | not tested | with imported [coverage](import-coverage) the part not covered; for a unit the mean of its measured routines, each weighing its complexity. Without coverage 0 for a routine that a DUnitX test reaches within 6 calls. In all other cases *not known*, and left out |

* The square root is there because forty findings of one rule are mostly one decision, made once.
* A unit without findings is not in the list: there is nothing to repair.
* A number does not change because another unit was repaired: no factor is measured against the rest of the project.
* The formula with the weights in use stands in every answer, and every number can be traced: `--json` and the page list the findings and
  the commits of each entry.
* The same input gives the same order. The age of a commit is counted from the newest commit of the history, not from today.

## Is this better than "most findings first"?

A little, and mostly for routines. We read the first ten entries of both orders in two large projects and asked of each entry
whether we would start there:

| first ten | this order | most findings first |
|---|---|---|
| project A, units | 4 | 3 |
| project A, routines | 3 | 3 |
| project B, units | 6 | 6 |
| project B, routines | 5 | 2 |

One reader, two projects, forty entries: a hint, not a proof. In a third, small project both lists began with the same units.

* The gain comes from the severity and from counting many findings of one rule as one decision. Sorting by the weight of the findings
  alone (`--sort findings`) gives eight or nine of the same ten entries: history, callers and complexity seldom change the top, they
  sort what lies close together.
* What we would not have started with stood there because of false findings of one rule, or because the unit is simply very large.

So take the list as a place to look, and use the columns: `--sort change` for the code that changes most, `--sort callers` for the code
most others use, `--sort complexity` for the hardest.

## What you get

Two lists, units and routines, 10 entries each (`--top <n>`, 0 = all). `--sort <column>` orders them by `priority` (default), `count` (number
of findings), `findings` (F), `change`, `callers` or `complexity`. `by number of findings alone: place 5` beside an entry says where
it would stand if only the number of findings counted, so you see what the other factors changed.

* **Text**: the default.
* **`--json`**: schema `repair-order/1`. `sort`, `formula`, `history`, `tests`, `notes`, then `units[]` and `routines[]` with `place`,
  `place_by_count`, `name`, `file`, `line`, `priority`, `why`, `factors` (a factor that is not known is `null`), `findings[]`,
  `commits[]` (`id`, `date`, `weight`) and `next[]`. `--top` cuts the lists; `units_total` and `routines_total` hold the whole numbers.
* **`--html --output <file>`**: one page, light and dark, without external links. Below the entries a table holds all units and all
  routines; select a column head to sort by it. A line number opens the source in RAD Studio or VS Code.
* **DL Console**: Charts tab, question *Project: Repair order (where to start)*.
* **MCP**: the tool `repair_order`.

## History: git and hg

The commits are read from the working copy the units lie in, with `git log` or `hg log`; several repositories in one project are
read each. Nothing is written. As in [change-coupling](ask-change-coupling), merge commits do not count, a commit over 40 files (a
formatter run, a first import) is left out and counted, and a renamed file starts again. `--since <rev|YYYY-MM-DD>` reads only later
commits.

* Without a repository the report says `history: none` and orders by the rest; C is then "not known", which is not the same as 0.
* A unit has the commits of its file. A routine has the commits its lines come from ([routine-history](routine-history)): a commit whose
  lines were all changed again is not counted, so the number is the least that can have happened.
* A run reads at most 200 files line by line, those with the heaviest findings first, and keeps the answer beside the index; the next run
  goes on. A routine in a file that was not read has the C of the file, and its line says so: "not read line by line, its file has 3
  commits". In the JSON `change_from` is `routine` or `file`.
* The answer holds commit ids and days. It holds no author, no commit message and no count per person.

## Tests

The tests of the index itself are followed. When they are in an index of their own, name it: `--coverage-db <index of the test project>`.
Only DUnitX tests are recognised. A test that goes through an interface, or that starts the program as a process, leaves no link in the
index. The report therefore never calls code untested because it found no link: T is then "not known". Only imported coverage can raise a place.

## Weights of your own

In `drag-lint-lint.json`; every name is optional, and a name or a value the report does not know stops it with exit 2:

```json
{
  "repair_order": {
    "severity": { "error": 10, "warning": 3, "info": 1, "hint": 0.3 },
    "automatic_fix": 0.5,
    "weights": { "change": 2, "callers": 1, "complexity": 1, "not_tested": 0.5 },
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
