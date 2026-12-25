# ask: findings-map

**Where the linter finds the most, as a map.** A treemap of the units of a project: the area of each rectangle is the unit's size in lines, its colour what `lint-all` found in it. `hotspots` draws the same map coloured by complexity; this one is coloured by lint findings, and it can compare two lint runs. One of the diagram questions of the `ask` verb -- see [Diagrams and Charts](Diagrams-and-Charts).

## Asking it

Answered in-process by the engine (`drag-lint ask`) (see [Charts and the IDE](Charts-and-the-IDE)).

```
drag-lint ask findings-map --target project --db <project.sqlite>                     (lint now)
drag-lint lint-all --db <project.sqlite> --json > now.json
drag-lint ask findings-map --target now.json --db <project.sqlite>                    (a saved run)
drag-lint ask findings-map --target now.json --to old.json --db <project.sqlite>      (what changed)
drag-lint ask findings-map --target project --mode severity --db <project.sqlite>
```

* `--target project` runs `lint-all --db <idx> --json` itself (the same engine, one child process; a large project takes as long as `lint-all` takes). `--target <file.json>` reads a document `lint-all --json` wrote earlier.
* `--mode density` (default) or `--mode severity` picks the colour; `--to <old.json>` (a second `lint-all --json` document) switches to the delta colours.
* `--cap N` bounds the units drawn (default 60; the units with the most findings win). Every unit, drawn or not, is written to `findings_map.csv` (unit, lines, findings, errors, warnings, infos, hints, density, worst, new, fixed, band, top_rules) beside the diagram.

## You select

Nothing but the findings: the map is project-wide.

## The chart shows

One rectangle per unit, area = lines, labelled with the unit name and its count. The colour:

* **density** (findings per 100 lines): green none, yellow below 1, orange 1 to 5, red 5 and more;
* **severity** (the worst finding): green none, yellow info or hint, orange warning, red error;
* **delta** (`--to`): red = the unit has new findings, green = it only lost findings, grey = unchanged.

The tooltip gives the counts per severity and the three most frequent rules. Every rectangle clicks through to the unit. The line under the map names the source of the findings, the findings that fell in files this index does not hold, and the units not drawn.

## It stands on

Findings are not stored in an index (a finding exists only while `lint` runs), so the findings come from a `lint-all --json` run, the sizes from the index's metrics rows (the same numbers `metrics` and `hotspots` read). A finding belongs to the unit with the same file path; a document written in another folder or on another machine is matched by file name when that name is unique.

## Where to start

The map shows where the findings are. In which order to repair them, with the change history and the callers taken into account: [repair order](repair-order).

## Read it carefully

* Delta compares by rule and message per unit, not by line: a finding that only moved is not new. A message that names a line or a changed identifier counts as new.
* The map colours what one `lint-all` run reports: the rule set, profile and `dl:ok` reviews of that run decide the counts. Compare two runs only with the same options.
* `lint-all --baseline` hides baselined findings from its output; a map of that output shows only the new ones.
