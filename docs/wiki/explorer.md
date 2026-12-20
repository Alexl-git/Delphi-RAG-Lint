# Project Explorer

Writes one HTML file that shows what a project consists of: its units in areas, their classes, and a link to each source file. Open the file in any browser. It needs no server, no network and no Graphviz. It can also write a wiki: a folder of linked pages.

## Running it from the CLI

```
drag-lint explorer --project <App.dproj> --output <file.html>
drag-lint explorer --db <project.sqlite> --output <file.html> --no-source-links
drag-lint explorer --db <project.sqlite> --json
drag-lint explorer --project <App.dproj> --wiki <dir>
```

`--project` finds the index of the project. Without `--output` the page goes to stdout. The verb only reads. The same index and the same README give the same bytes.

| option | effect |
|---|---|
| `--output <file.html>` | the file to write; its folder must exist |
| `--json` | prints the data instead of the page, schema `drag-lint.explorer/1` |
| `--no-source-links` | leaves out every full path and every source link; paths inside comments become `[path]` |
| `--wiki <dir>` | writes a folder of linked pages instead of one file; see below. It goes without the other three options |

## A wiki of the project

`--wiki` joins the map and the tour with the pages of [site](site). Open `index.html` in the folder.

| page | content |
|---|---|
| `index.html` | the overview: the README, where the program starts, an order to read the areas in, the most used units, the data, the routines to handle with care, and a table of all areas. The search box finds areas, units, classes and members |
| `areas\<area>.html` | one area: why these units belong together, a chart of the areas around it, how many `uses` entries link them, and its units with description and classes |
| `map.html` | the map and the tour. The button at the top right opens the wiki page of what you look at |
| `units\...`, `types\...` | a page for each unit and class, as `site` writes them, with links up to the area and to its place on the map |
| `reference.html` | the list of all units and classes |

* All text comes from comments, the README and measured facts. Nothing is invented: an item without a comment has no description. A description that is not the DocInsight summary of the item itself names its source.
* The charts need Graphviz, as for `site`.
* The folder must be new, empty, or an earlier wiki or site. Run the command again after you index the project: it writes only the files that changed.
* The unit and class pages hold source links with full paths, so `--no-source-links` does not go with `--wiki`.
## Opening it from RAD Studio

Choose **drag-lint > Generate & Export > Project Explorer...**. The page of the active project opens in the drag-lint Chart window. It opens in your browser instead when that window is not available, for example without the WebView2 runtime.

## Opening it from VS Code

Open the Command Palette (Ctrl+Shift+P) and choose **drag-lint: Open Project Explorer**. The page of the current project opens in your browser. Its source links start with VS Code as the editor, unless you chose another editor on the page before.

## When the index is missing or old

Both editors check the index first.

| state | RAD Studio | VS Code |
|---|---|---|
| no index | offers to build it in the background; choose the menu item again afterwards | offers to build it, then opens the page |
| source files changed after the index was built | **Yes** updates the index in the background, **No** opens the page with the old state | **Update index, then open** or **Open anyway** |

The page stands beside the index: `<App>.explorer.html` for RAD Studio, `<App>.explorer.vscode.html` for VS Code. It is written again only when the index or the engine is newer than the page.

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
| 1 | the index cannot be read, or the file cannot be written, or Graphviz is missing for `--wiki` |
| 2 | wrong use, no index, or an index without own units; nothing is written |
| 3 | unknown flag |

See also: [arch-diagram](arch-diagram), [site](site).
