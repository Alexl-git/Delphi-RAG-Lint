# Project Explorer

Writes one HTML file that shows what a project consists of: its units in areas, their classes, and a link to each source file. Open the file in any browser. It needs no server, no network and no Graphviz.

## Running it from the CLI

```
drag-lint explorer --project <App.dproj> --output <file.html>
drag-lint explorer --db <project.sqlite> --output <file.html> --no-source-links
drag-lint explorer --db <project.sqlite> --json
```

`--project` finds the index of the project. Without `--output` the page goes to stdout. The verb only reads. The same index and the same README give the same bytes.

| option | effect |
|---|---|
| `--output <file.html>` | the file to write; its folder must exist |
| `--json` | prints the data instead of the page, schema `drag-lint.explorer/1` |
| `--no-source-links` | leaves out every full path and every source link; paths inside comments become `[path]` |

## Sending the page to others

The normal page holds the full path of every source file, so its links open the file in your editor. Add `--no-source-links` for a copy that leaves the team. Paths below the project folder, such as `core/Orders.pas`, stay.

## What the page shows

* **Own code only.** These are the units the project file names, outside library folders. The header counts the units left out.
* **The README.** The tour begins with the title and the first paragraph of the nearest README. It looks in the folder of the project file, then in the folders above it up to the version-control root, and names the file.
* **The main window** is the form with most events among those the project file creates with `Application.CreateForm`. If it creates none, it is the first form the project file shows or runs. When neither is certain, the tour says `Main window not found`.
* **Links between units** come from the `uses` entries that the index resolved. Two units that only have a method of the same name are not linked.

## Read it carefully

* **A missing unit.** A unit that the project file does not name is not on the page. Run `reconcile-project` to find such units.
* **An old index gives an old page.** Index the project again, then write the page again.

## Exit codes

| code | meaning |
|---|---|
| 0 | written |
| 1 | the index cannot be read, or the file cannot be written |
| 2 | wrong use, no index, or an index without own units; nothing is written |
| 3 | unknown flag |

See also: [arch-diagram](arch-diagram), [site](site).
