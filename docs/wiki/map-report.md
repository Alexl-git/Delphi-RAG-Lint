# map-report

Lists the units a Delphi linker map links, biggest first.

A unit that is in your `uses` clauses is not always in your executable, and the units that are
there differ a lot in size. `map-report` reads the linker map of a build and answers "what is this
exe made of?": one row per linked unit with the bytes of all its segments, its share of the image
and the number of segments.

It needs no index and no project. It reads one file and writes nothing.

## Running it

```
drag-lint map-report --map <file.map> [--top N] [--json]
```

Build the program with a DETAILED map first: `DCC_MapFile=3` in the project options (Linking >
Map file > Detailed), or `dcc -GD`. A map without the "Detailed map of segments" section is refused
and the message says so.

```
map-report: C:\proj\SbomApp.map
units linked: 15   image bytes: 158236
       bytes   share  segs  unit
       64224   40.6%     5  System
       54324   34.3%     5  System.SysUtils
       25752   16.3%     3  System.Character
        7788    4.9%     2  SbomApp
(11 more unit(s); --top 0 shows all)
```

| Flag | Meaning |
|---|---|
| `--map <file.map>` | the detailed linker map (required) |
| `--top N` | text shows the N biggest units; default 20, `0` = all. `--json` is never cut |
| `--json` | one JSON document, schema `map-report/1` |

`--json` carries `map`, `total_bytes`, `unit_count` and `units[{unit, bytes, segments}]`, biggest
first; units of equal size are ordered by name, so two runs give the same bytes.

## What counts

* A unit is LINKED when at least one of its segments has a length above zero. A unit whose segments
  are all empty is not listed.
* `bytes` is the sum over all segments of the unit: code, initialisation code, data, bss, tls.
* Unit names are compared without case, so one unit is one row.
* The other sections of the map (publics, line numbers, resources) are not read.

The same reader (`DRagLint.Report.MapFile`) feeds `sbom --map`, which marks each component of the
bill of materials as linked or not linked.

Exit 0: written. Exit 1: the map is missing, is not a detailed map, or names no linked unit. Exit 2:
no `--map`, or `--top` is not a whole number. Exit 3: unknown flag. Errors go to stderr and stdout
stays empty.
