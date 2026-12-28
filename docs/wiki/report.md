# report -- codebase health

`drag-lint report --db <db>` summarises the health of a project's OWN code in one bounded call: the routines and
units everything leans on (god nodes, god units) and the calls that cross folders against the grain (surprising
connections). Library code is cut out first and counted, so it never crowds the list. Since 1.69.

```
drag-lint report --db <db> [--limit N] [--format text|json|dot] [--json] [--output <file>] [--render <folder>]
```

* `--limit N` -- rows per section (default 10). A cut section ends with `-- K omitted by cap N; rerun with --limit M`.
* `--json` / `--format json` -- schema `report/1` (below).
* `--format dot` -- the folder map as Graphviz DOT, drawn by the shared report DOT writer (the one butterfly, graph
  and cycles use): one box per folder, one edge per folder pair labelled `xN` (call edges), surprising pairs red.
* `--render <folder>` -- Graphviz lays the folder map out into a chart bundle (index.html, graph.svg, graph.png),
  prints `BUNDLE <folder>`; exit 3 and `DOT <file>` without Graphviz (see [Show as Graph](Show-as-Graph)).
* Exit 0 = report written; 2 = no `--db`, the file is missing, or another `--format`.

## What is measured -- the graph

* **Nodes**: the routines of OWN code -- symbols of kind function, procedure, method, constructor, destructor,
  initialization, finalization.
* **Edges**: distinct resolved calls (the index's `call_edges`, address-taken routines included) from the routine
  that contains the call to the routine called, both own. A routine calling itself is not an edge; two call sites
  of the same pair are one edge.
* **Own code** = the units the project file names: every `uses X` of the .dpr / .dpk that the index resolved to a
  file, with or without an `in 'path'` clause (since 1.70), plus the project file. That is Delphi's own definition
  of a project member; a unit the project file does not name (found on the search path) is library.
  A file under a `Program Files` folder (EurekaLog lists its units in a .dpr) or under a `third_party`,
  `thirdparty` or `vendor` folder (vendored source such as drag-lint's tree-sitter binding) is library even when
  the project file names it. An index with no project file (a directory index) counts every file outside those
  folders as own.
* **Library stubs** never become nodes or edges. The `excluded` line counts them: library files, the routines in
  them, the own-to-library call pairs, and the own call sites whose target is not indexed at all (RTL/VCL without a
  library index). This is graphify's "stubs kept out of god nodes" rule (GDK-2).

## God nodes

* **Degree** of a routine = distinct callers + distinct callees.
* **Threshold** = max(10, ceil(mean + 3 x sd)) of the degrees of the CONNECTED routines (degree >= 1).
  Call-graph degrees are long-tailed, so mean + 3 sd marks the outliers of THIS project (about the top 1 %)
  instead of a fixed number that is too low for a big project and too high for a small one. The floor of 10 keeps a
  tiny project from calling a routine with four callers a god. The line prints the mean and sd it used.
* **Role**, so you know what kind of risk it is:
  * `hub` -- at least 3 distinct callers AND 3 distinct callees: a change ripples both ways.
  * `widely-used` -- fewer than 3 callees: a utility; changing its contract touches every caller.
  * `orchestrator` -- fewer than 3 callers, many callees: a god routine that knows too much (a dispatch table, a
    `RunCommand`, an `Assign` that copies every field).
* Rows: degree, in, out, role, name, file:line; highest degree first, then by name.

## God units

The routine edges folded to unit -> unit (calls inside one unit dropped). A unit's degree = distinct units that
call into it + distinct units it calls. Same threshold rule and roles, over the unit degrees.

## Surprising connections

Folders are the clusters: a unit's folder relative to the common root of the own files (`.` = the root). For every
folder pair A -> B with n call edges A -> B and r call edges B -> A:

* **against-flow** -- r >= 10 x n: the traffic between the two folders is one-way and these n calls run the
  other way. A shared layer calling up into its client, a core unit calling the CLI. Every one of the n edges is a
  row, with "(n / r)".
* **rare-link** -- n + r <= 2, both folders have at least 5 connected routines, and neither folder contains the
  other: two sizeable, otherwise unrelated folders touch at one or two call sites. Often a misplaced helper, or a
  dependency nobody meant to add.

Rows: against-flow first (largest r first), then rare links (largest folder sizes first); ties by folder, caller,
callee. A pair between a folder and its own subfolder is never a rare link (nesting is a relation).

## Communities (2.1)

The last section lists the groups of own units that use and call each other -- the same result as
[communities](communities) at unit level, resolution 1.0, hubs kept: id, size, cohesion (the share of the group's
link weight that stays inside it), a label (the most used member's unit and the folder all members share) and the
members, most used first. `--limit` caps both the groups and the members of each. Folders are where the files sit;
communities are what the code says belongs together, so the two views can disagree on purpose. An index without own
units says `communities: not computed (...)` and the rest of the report stands. `--format dot` leaves the section out.
The drawing shows at most 30 folders (`--limit N` sets another number) and says how many it left out.

With communities the report also carries (all absent when they are not computed):

* **Header line** `graph: nodes N, edges E, communities C, library excluded L` after the "excluded" line: own units, linked unit
  pairs, communities, and library files left out (JSON `stats`).
* **cross-community**, a third kind of surprising connection beside against-flow and rare-link: two communities joined by
  exactly one link whose weight is at most 2 (a uses entry, no certain call). The row names both communities, the two
  units (in key order, the link has no direction here) and the first unit's file. JSON rows add `from_community` and
  `to_community`; `pair_calls` holds the link weight. Two links between the same pair of communities are not "the only
  link": no row.
* **questions to ask next** and **key paths** (G04, no AI): drag-lint command lines built from what the report found, each
  one read-only and runnable as written (`--db` names this index): `ask butterfly --target <god node>` for the top 3 god
  nodes; `call-path --from A --to B --max-depth 8` for each surprising pair (folder kinds first, then cross-community;
  capped by `--limit`); `cycles --plan` when the units form a cycle; `ask architecture --target <unit>` for the biggest
  community. A section is left out when it has no row. The key paths are the first two surprising pairs as a path: a
  surprise is a direct link, so each is one hop (a call, or a uses link between two communities); the `call-path` line
  asks the index the same. JSON: `next_questions[{kind, command, why}]`, `key_paths[{from, to, via, hops, path[]}]`.
* **isolated units**: own units no own unit uses and that use no own unit. Not dead code -- the project file may name
  them. Capped by `--limit` like the other sections, with the "omitted" line (JSON `isolated{total, omitted, rows}`).

## Measured (1.69, copies of the real DBs)

| DB | own files | routines | edges | god nodes (threshold) | god units (threshold) | surprising |
|---|---|---|---|---|---|---|
| drag-lint | 725 | 20134 | 41646 | 163 (>= 26) | 12 (>= 49) | 113 (32 against-flow, 81 rare-link) |
| a large client/server app, client | 594 | 17100 | 17868 | 78 (>= 40) | 6 (>= 60) | 79 (all against-flow) |

Read against the code: the client's top surprise is `COMMON -> CLIENT (14 / 3214)` -- a start-up routine of the
shared code calls nine client routines, and a cache unit calls the pipe client's command method: shared code calling
up into its client. Its top god node is the pipe connection's `Connected` getter (600 callers, widely-used). drag-lint's top god node
is `DRagLint.V151.Dispatch.BuildLanes` (352 callees, orchestrator: the lint rule-group table). Without the third_party
rule the first nine drag-lint god nodes were tree-sitter's `TTSNodeHelper` accessors.

## JSON (`report/1`)

```
{ "schema": "report/1",
  "scope":    { "own_files", "routines", "edges", "rule", "root" },
  "excluded": { "library_files", "library_routines", "calls_into_library", "external_calls" },
  "god_nodes": { "threshold", "mean", "sd", "connected", "total", "omitted",
                 "rows": [ { "name", "unit", "path", "line", "fan_in", "fan_out", "degree", "role" } ] },
  "god_units": { same shape },
  "surprising": { "total", "omitted",
                  "rows": [ { "reason", "from_cluster", "to_cluster", "caller", "callee", "path", "line",
                              "pair_calls", "reverse_calls" } ] },
  "communities": [ { "id", "size", "cohesion", "inside", "outside", "label", "folder", "omitted",
                     "members": [ ] } ],
  "stats":    { "nodes", "edges", "communities", "library_excluded" },
  "isolated": { "total", "omitted", "rows": [ "unit name" ] },
  "next_questions": [ { "kind", "command", "why" } ],
  "key_paths": [ { "from", "to", "via", "hops", "path": [ ] } ] }
```

`external_calls` counts the calls of routines of the platform library, with or without parentheses (those without since 2.8).

`communities`, `stats`, `isolated`, `next_questions` and `key_paths` are present only when the communities are computed (the last two also need a row); `surprising` rows may then
also have reason `cross-community`.

## See also

[overview](Overview-first-turn) (the first-turn index summary), [cycles](Circular-Uses-Report-cycles-fix-plan), [arch-diagram](arch-diagram),
[Show as Graph](Show-as-Graph). Source: `src\report\DRagLint.Report.Health.pas` (metrics),
`DRagLint.Report.HealthStore.pas` (own code vs library). Tests: DLTester areas `v169chartreport`, `v210community` (the communities section), `v210g03` (header, cross-community, isolated), `v210g04` (questions, key paths).
