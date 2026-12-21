# communities: which units belong together

`communities` finds the groups of own units that use and call each other more than they use and call the rest of the
project. Folders say where the files sit; communities say what the code itself holds together. It is the pass Project
Explorer already used to split a folder of more than 60 units into areas, now on the whole project and as its own verb.

```
drag-lint communities --db <db> [--level unit|routine] [--resolution <r>] [--exclude-hubs] [--limit <n>]
                      [--json] [--output <file>]
```

## What is measured

* **Nodes** -- the own units, as `explorer` and `report` tell own code from the library. The project file is no node:
  its uses clause names every unit, which is membership, not a link.
* **Links** -- per unit pair, both directions added: 2 for a uses entry, plus floor(log2(certain calls)) + 1 for the
  calls (at most 8 from the calls of one direction). The weights are Project Explorer's.
* **Method** -- Louvain: every unit moves to the neighbouring group that gains most, until nothing moves; then each
  group becomes one node and the pass runs again. Integer weights, a fixed visit order, every tie to the lower number.
* **`--level routine`** -- one node per own routine, weight 1 per certain call between two of them.
* **`--resolution`** (default 1.0) -- higher gives smaller groups, lower merges them; 0.01 joins everything that is
  linked at all.
* **`--exclude-hubs`** -- leaves out the units linked to more than a fifth of all units (the rule Project Explorer uses).
  A shared helper unit that everything uses otherwise pulls the group it joins towards itself.

## What it prints

```
communities: 2 (level unit, resolution 1.0; 29 units, 22 links, 19 isolated; hubs left out: none)
  #0  5 members  cohesion 0.91  A5 (src)
      A5, A4, A3, A2, A1
  #1  5 members  cohesion 0.91  B5 (src)
      B5, B4, B1, B2, B3
```

* **id** -- 0 is the largest group; equal sizes by their first unit in path order.
* **cohesion** -- the weight of the links inside the group divided by all the weight that touches it. 0.91 = 91 % of
  the group's links stay inside.
* **label** -- the most used member's unit (most members of the graph link to it) and the folder all members share
  (`.` = none below the root).
* **members** -- most used first, then in path order; `--limit` per group (default 20), and a cut list says how many it
  omitted.
* Units without any link are in no group; the header counts them as **isolated**.

`--json` writes the same as one document: `{ "schema": "communities/1", "level", "resolution", "nodes", "links",
"isolated", "hubs_excluded": [ ], "communities": [ { "id", "size", "cohesion", "inside", "outside", "label", "folder",
"omitted", "members": [ ] } ] }`.

The same index gives the same bytes, whatever order the index holds its files in: the units are numbered by their path
before the pass runs.

## In report

`report` shows the unit-level result (resolution 1.0, hubs kept) as its last section, and its JSON carries the same
`communities` array: see [report](report).

## From the IDE, VS Code and the DL Console

**drag-lint > Uses & Dependencies > Communities...** runs the verb on the active project's index and shows the answer as a page in the drag-lint Chart window, or in the default browser when that window is not available (`<project>.communities.html`, beside the index). In VS Code, **drag-lint: Show Communities** opens the answer as a text file (`<project>.communities.txt`). On the [Project Explorer](explorer) map the **Communities** choice colours each box by its group. In the DL Console, `communities ... --json` is shown as a list: id, size, cohesion and label of each group. For the groups as a picture, use the interactive graph (see [Export Graph (DOT)](Export-Graph-DOT)).

## Exit codes

0 = written; 1 = the index cannot be read or the file cannot be written; 2 = usage error, no index, or an index without
own units; 3 = unknown flag.

## See also

[report](report), [explorer](explorer), [Export Graph DOT](Export-Graph-DOT). Source:
`src\report\DRagLint.Graph.Community.pas` (the pass), `src\cli\DRagLint.CLI.Communities.pas` (the verb). Tests: DLTester
area `v210community`.
