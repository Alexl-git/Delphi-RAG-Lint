# Run Lint All (Full Report)

Runs the full rule catalog (890 rules, 433 on by default across 23 categories,
168 auto-fixable) against a project's indexed code and reports every surviving
finding. Reach for it as the overall project health check.

## Running it from the CLI
```
drag-lint lint-all [--db <file.sqlite>] [--library-db <lib>|none] [--project <.dproj>] [--disable id,...] [--output <report.txt>] [--json] [--quiet] [--no-tips] [--lint-third-party] [--own-root <folder> ...] [--shared-db <db> ...]
```
`--project <.dproj|.dpr>` reports only on the units that project compiles (its
compile closure + their `.dfm` siblings) -- use it when one folder holds
several projects, or when the DB spans more than the project you are
reviewing. `--quiet` suppresses per-file progress lines written to stderr.
`--lint-third-party` restores the old unscoped whole-index count instead of
only the project's own roots. The own roots come from `ownRoots` in
`<project>\_D-RAG\drag-lint-project.json` (default: the project folder, and since 1.54
every undeclared file that is not third-party, see [v154-own-filter](v154-own-filter));
`excludeRoots` carves a vendored subfolder out of them, e.g.
`{ "ownRoots": ["."], "excludeRoots": ["vendor"] }` -- an excluded folder is
named in the skip block like any third-party root. A project with only a `.dpr` owns the folder of
the `.dpr` and below and the folders of the units it names with a path, and `--own-root <folder>` adds a folder ([v154-own-filter](v154-own-filter), 2.10). `--disable id,...` turns off specific rule ids;
`--output` writes the report to a file; `--json` emits JSON.

The shared Output/CI flags also apply: `--format sarif`, `--fail-on <level>`,
`--config <file>`, `--enable id1,id2`, `--profile <name>`, `--baseline <file>`,
`--write-baseline <file>` (a baseline works in every checkout of the project, see
[finding-fingerprints](finding-fingerprints)).

## A report with thousands of findings (2.10)

A text report with more than 1,000 findings ends with one line such as

```
lint-all: tip: 3518 of 8167 findings are style (ifthen-to-if-expression 822, collapsible-if 373, commented-out-code 265). Without them: drag-lint.exe lint-all --db App.sqlite --profile legacy. Only new findings from now on: run once with --write-baseline lint-baseline.json, then with --baseline lint-baseline.json. (--no-tips: no such line)
```

`--no-tips` and `--quiet` leave it out; `--json`, `--format`, `--rule` and `--fix` runs never have it. What the profile
switches off, and why: [house-profiles](house-profiles).

## Which drag-lint-lint.json a run uses

The first of these that exists:

1. `--config <file>`; then the project setting `lint.config`.
2. With `--project`: the project folder, then its `_D-RAG`.
3. The nearest one at or above the `--db` file (each folder, then its `_D-RAG`).
4. The nearest one at or above the project: the `--project` file, else the project the index was built
   from (its `project_tag` and indexed `.dpr` / `.dpk`). So a COPY of a project index in a scratch
   folder keeps the project's rulings (1.53).
5. The working folder, only when no project is known (an index of a folder, or `lint <file>` without an index). For a
   project without settings of its own the default rules apply, wherever the command is started (2.12).

`lint-all` says in one line what it took, and names a file of the working folder that it left aside:

```
lint-all: settings: C:\App\drag-lint-lint.json, profile strict (the setting lint.profile)
lint-all: settings: the default rules, the project has no drag-lint-lint.json. Not used: C:\Work\drag-lint-lint.json of the working folder, it is not the project's (--config uses it)
```

When nothing is found for a project index whose project file is not on this machine, one note on stderr
names the folders looked in; `--quiet` and `--json` / `--format sarif` runs stay silent. The project
settings file (`_D-RAG\drag-lint-project.json`) follows the indexed project in the same way.

## Judging a marker on a unit several projects share

A `dl:ok` for a closure-dependent rule (project-scope, class-metric, taint,
doc-drift, cross-file `duplicate-code`) on a unit whose `dl:shared` marker lists
several projects may be live only under another project's compile closure. One
index cannot tell, so a plain `lint-all` skips the verdict on such a marker and
says how many it left unjudged, in one note on stderr.
`--shared-db <db>`, repeatable, names the other projects' indexes. Without it, the peers are the manifest projects named in the `dl:shared` headers of scanned units that carry a `dl:ok` marker (DBs from `--config` or the machine manifest; a name the manifest cannot resolve, or whose DB is missing, is no peer and the marker keeps the skip):
```
drag-lint lint-all --db <A.sqlite> --shared-db <B.sqlite>
```
Each `--shared-db` runs as its own `lint-all --db <it>` (a full run per peer, with
the same `--rule`, `--enable`, `--disable`, `--config`, `--platform`,
`--target-compiler`, `--no-preprocess` and `--lint-third-party`), and the report stays the primary's:

* `review-marker-unused` only if NO DB produces the finding.
* `review-marker-stale` when a peer's finding no longer matches the marker's hash,
  naming that peer.
* No verdict -- today's skip -- when fewer DBs scanned the unit than its `dl:shared`
  lists, when a DB has no evidence for the line (preprocessor-blanked, undecided),
  or when a peer could not run (named on stderr). A closing note counts the markers
  judged and left.

`--db A --db B` is NOT this: the second `--db` is the library slot.

`--library-db <lib>` names that slot as well: it wins over a second `--db` and the manifest, a file that does not exist refuses (exit 2), and `none` means no library. The type-aware rules read the library for ancestry (`TLabel`, `TStringList`, `TThread`). Without it such a type stays unknown: a rule that needs a known type stays silent on it, but a rule that stands down only on a KNOWN non-matching type keeps firing -- `dataset-open-without-close` reports `X.Open` on a receiver whose ancestry it cannot follow. lint-all says so in one stderr line, `drag-lint: warning: no platform library for this run (...)`, in every output mode; `--library-db none` says no library is meant and silences the line. Since 1.70 the run also names the rules that depend on the library, so a 0 from one of them is never read as "none found": the summary suffix ` -- no platform library: N rule(s) not run, M degraded (named in the report)`, a line in the report (`lint-all: note: no platform library: 3 rule(s) NOT RUN: ancestor-not-in-project, opaque-to-analysis, used-unit-not-resolvable; 26 rule(s) DEGRADED ...`; not on the console, where scripts grep finding lines by rule id), and under `--json` a note row `{"rule": "library-rules-not-run", "reason": "no-platform-library", "rules": {"<id>": "not-run" | "degraded"}}`. NOT RUN = the rule exits at once without a library; DEGRADED = it ran, but every type only the library knows was unknown to it (datamodule-form-global: 0 instead of 75 on Loader2025). Since 2.8 `used-unit-not-resolvable` is one of the rules that do not run: without a library every unit of the RTL looked missing; `lint-project` says `NOTE: used-unit-not-resolvable: not judged, no library index`. `--library-db none` keeps the summary suffix and the report line (the rules still did not run) but writes no JSON row, as it silences the warning; the exit code is unchanged. An engine whose manifest names no library section attaches none -- `settings.studio` (1.70) picks the library Studio for index, not a library index.

Run notices: when the index holds no program file (.dpr) -- a folder, library or section index -- lint-all says that `unit-used-by-no-unit`, `init-order-hazard` and `finalization-after-dependency` (the ones you asked for or that are on) were NOT RUN, because they start at a program file; build a project index (`index --project App.dproj`) to run them. The console, the report and a `program-file-rules-not-run` row in `--notices-file` carry it, and a `dl:ok` marker for one of them is not reported unused.

Since 2.0 the run says the same way when it withheld checks on shared units. An unused symbol of a unit that other projects list is reported only when none of them uses it, so when one of those indexes is missing or not fresh (for example right after `document --apply` rewrote the unit and only this project was reindexed) the check is withheld. The summary suffix ` -- N check(s) on shared units withheld (named in the report)` counts them, a report line names the rules and the projects, and `--json` gets a note row `{"rule": "shared-unit-checks-withheld", "reason": "sibling-index-not-current", "rules": {"unused-global": "withheld"}, "projects": {"otherapp": 12}}` (project names in lower case). It is not a finding: `--fail-on`, the baseline and the exit code ignore it. Fewer findings beside that row does not mean fixed: reindex the named projects and lint again.

## Reaching it in the IDE
drag-lint > Code Quality > Run Lint All (Full Report)...

## What it needs
The `--db` flag is optional -- drag-lint auto-resolves the project's index
when omitted. An index must still exist.

## Example
Illustrative only:
```
drag-lint lint-all --project C:\Projects\MyApp\MyApp.dproj --db C:\Projects\MyApp\_D-RAG\MyApp.sqlite --output report.txt
```
This would report every surviving finding across `MyApp`'s own compile
closure and write it to `report.txt`.
