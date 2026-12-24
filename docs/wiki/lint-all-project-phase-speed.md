# lint-all project phase speed (1.68)

`drag-lint lint-all --db <project.sqlite>` runs a per-file scan, then the project-wide
rules, then the v151 rule groups' project checks. On a 1M-line server project 1.68 needed about
50 minutes for the 1.66 rule set where 1.66 needed about 16. The taint stage was fixed
first (LINTPERF2); this page covers the rest of the project phase (LINTPERF3).

## What changed

Nothing to switch on, and no finding changes: every fix reads the same index rows
fewer times.

| Where | Before | After |
|---|---|---|
| `ui-call-in-console-or-service` seed scan (APP2) | compiled the dialog pattern once per routine body LINE | one compiled pattern, dialog lines read once per file |
| `uses-movable-to-implementation`, `unused-unit-in-uses` (uses auditor) | one index query per bound symbol | symbol rows read one file at a time |
| DI checks (`di-duplicate-registration`, `di-registration-unreachable`, ...) | one scan of every reference per step of the reachability walk; a name scan of every symbol per lookup | the call index read once; name lookups remembered |
| `init-order-hazard`, `finalization-after-dependency`, `heavy-initialization`, `global-set-in-init-never-freed` | each built and filled its own copy of the unit / reference graph | one graph for the four; children and reach walks remembered |
| `duplicate-global-decl` | re-read every global declaration site for each compared group | read once |

## 2.6: names shared by many routines

Two more questions are asked once per name instead of once per routine that has the name
(`Create`, `Add` and `Free` have thousands of owners in a large project plus its platform library).
Nothing to switch on, and the findings are the same.

| Where | Before | After |
|---|---|---|
| `used-before-assignment`, `local-only-out-arg`, `dead-store-before-out-arg` (what a method does with an argument) | for every same-named method, one name lookup to see whether its owner is a class helper, again in each file | one lookup per owner name for the run |
| doc-drift (is a routine name unique, so that an unresolved call can be credited to it) | every routine of the name read all of them | one read per name for the run |

On a test program of 4,704 units (1.2 GB index) `lint-all` needed 20 % less processor time.

## A copy of an index and the library

`lint-all` on a COPY of an index (a `--db` the manifest does not register) treats the
other `*.sqlite` files beside it as the sibling projects (cross-project checks of
`unused-global`, `unused-public-symbol`, `read-never-assigned`, ...). A folder that
also held the platform library, passed as `--library-db`, made the multi-GB library a
"sibling project" too. From 1.68 a `--library-db` of the run is never a sibling; with
`DRAGLINT_PEER_TRACE=<file>` the trace says `sibling-skipped-library`.

## Reading the profile

`DRAGLINT_PROFILE=1` now names the v151 rule groups:

- the per-file breakdown has `DeadCodeChecker.Check`, `L0/G0 checker units` and
  `V151Dispatch.CheckFile` as three rows (one row before), and lists the costliest
  v151 rule groups under it (`v151 lane <name>  <seconds>  (<calls>)`);
- a `v151 project checks` phase follows `doc-drift` (its time was charged to
  `doc-drift` before), with the costliest groups listed the same way.

## Measured

A 1M-line server project, 1.66 rule set, the same copy-set layout before and after (seconds, on a
shared build machine):

| phase | before | after |
|---|---:|---:|
| per-file scan | 1010 | 915 |
| of which v151 rule groups (OOA2 `handler-type-never-raised`) | 257 | under 7 |
| project rules | 1242 | 835 - 980 |
| of which the four init-section rules | 500 | 130 - 155 |
| v151 project checks (APP2, DI, ...) | about 220 | 76 |
| total | 3019 | 2527 |

A desktop application: 633 -> 597 s. Findings: identical (250 = 250); the server project identical except the
per-rule time budget, which is wall-clock by design (a rule that no longer overruns its
2 s per file stops writing a `rule-skipped-budget` note and keeps its findings).
