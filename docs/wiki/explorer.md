# Project Explorer

Writes one HTML file that shows what a project consists of: its units in areas, their classes and routines, who calls what, and a link to each source file. Open the file in any browser. It needs no server, no network and no Graphviz. It can also write a wiki: a folder of linked pages.

## Running it from the CLI

```
drag-lint explorer --project <App.dproj> --output <file.html>
drag-lint explorer --db <project.sqlite> --output <file.html> --no-source-links
drag-lint explorer --db <project.sqlite> --json
drag-lint explorer --project <App.dproj> --wiki <dir>
```

`--project` finds the index of the project. Without `--output` the page goes to stdout. The verb only reads. The same index, README, coverage and findings give the same bytes.

| option | effect |
|---|---|
| `--output <file.html>` | the file to write; its folder must exist |
| `--findings <lint.json>` | adds the lint findings as a colour of the map; write the file with `drag-lint lint-all --db <project.sqlite> --json --output <lint.json>` |
| `--changes-since <rev or YYYY-MM-DD>` | adds the number of commits since then as a colour of the map; works in a git or hg working copy |
| `--owners` | adds the number of people who changed each unit as a colour of the map; works in a git or hg working copy. The page gets counts, no names |
| `--json` | prints the data instead of the page, schema `drag-lint.explorer/1` |
| `--no-source-links` | leaves out every full path and every source link; paths inside comments become `[path]` |
| `--wiki <dir>` | writes a folder of linked pages instead of one file; see below. It goes without `--output`, `--json` and `--no-source-links`; `--findings`, `--changes-since` and `--owners` colour its map |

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
* `--guides <dir>` adds the Markdown guides below that folder; the overview lists them. See [guides in the site](site#guides).
* `--link <name>=<folder>[=<url>]` links the names of another project to its site or wiki, and `--rtl-help` links the units and types of the RTL, VCL and FireDAC to the online help. `--library-db <db>` names the library index that says which unit declares a name; `none` uses no library. These three need `--wiki`. See [links in the site](site#links-to-other-documentation).

## Opening it from RAD Studio

Choose **drag-lint > Generate & Export > Project Explorer...**. The page of the active project opens in the drag-lint Chart window. It opens in your browser instead when that window is not available, for example without the WebView2 runtime.

## Opening it from VS Code

Open the Command Palette (Ctrl+Shift+P) and choose **drag-lint: Open Project Explorer**. The page of the current project opens in your browser. Its source links start with VS Code as the editor, unless you chose another editor on the page before.

## When the index is missing or old

Both editors check the index first.

| state | RAD Studio | VS Code |
|---|---|---|
| no index | offers to build it in the background at `<project folder>\_D-RAG\<project file>.sqlite`; choose the menu item again afterwards. **No** writes nothing. A platform library index does not count: the page always shows the project | offers to build it, then opens the page |
| source files changed after the index was built | **Yes** updates the index in the background, **No** opens the page with the old state | **Update index, then open** or **Open anyway** |

The page stands beside the index: `<App>.explorer.html` for RAD Studio, `<App>.explorer.vscode.html` for VS Code. It is written again only when the index or the engine is newer than the page.

## Sending the page to others

The normal page holds the full path of every source file, so its links open the file in your editor. Add `--no-source-links` for a copy that leaves the team. Paths below the project folder, such as `core/Orders.pas`, stay.

## The views

| view | what it shows |
|---|---|
| **Map** | The whole project on one screen. A box is an area: units that belong together, with their number. The second line of a box names the folder and the most used unit. What others build on is at the bottom. **Larger map** makes the boxes bigger; **Whole map** goes back. |
| **Folder** | A project with more than 40 areas shows folders first. Such a box has a second edge behind it and opens a map of its own. |
| **Area** | Its units, most used first, between the areas that use it and the areas it uses. |
| **Unit** | Its classes and interfaces, and the routines outside them, between the units that use it and the units it uses. A row shows the number of calls. |
| **Class** | Its routines, between the classes that call them and the classes they call. |
| **Routine** | The routines that call it on the left, the routines it calls on the right. Select one to go a step further; Back returns. |
| **Tour** | A guided walk in steps. A link back to your step stays on the page when you leave the tour. |

An arrow goes from the user to the used; a thicker arrow stands for more `uses` entries. A dashed red arrow is the weaker direction when two areas use each other. An orange arrow is part of a circle. A full map starts with the strongest arrow of each box: select a box to see all of its arrows, or choose **Show all arrows**. Select an arrow to see the `uses` lines behind it.

The panel on the right describes what is selected. It has the link to the source and, for a unit or class, `drag-lint ask` commands that draw a chart. Choose RAD Studio or VS Code at the top of the page.

| key | effect |
|---|---|
| `/` | search a unit, class, routine or area |
| Esc | one level up |
| Tab, Enter | go to a box and select it; Enter again opens it |
| arrow keys | next box, or next step of the tour |

Every view has its own address, so Back and bookmarks work. The page follows the light or dark setting of the system.

## Colouring the map

Choose a measure at **Colour by** above the map. A stronger colour stands for more; every box also shows its number, and the line above the map explains the steps. The panel says what the measure means and lists the units or routines that stand out. An area lists the value of each of its units.

| measure | what it shows | where it comes from |
|---|---|---|
| size | all lines of the files, comments and blank lines too | the index |
| complexity | the share of routines with more than 10 decision points: places where the code can go two ways | the index |
| lint findings | findings per 1,000 lines | `--findings` |
| test coverage | the lines that the tests ran; a strong colour means few, a dashed box is not in the report | [import-coverage](import-coverage), without a flag |
| changes | commits that changed a file, as the average of the units; merges and commits with more than 40 files are not counted | `--changes-since` |
| authors | how many people changed a file, as the average of the units; a strong colour means few: units at risk, see [ask: knowledge-map](ask-knowledge-map) | `--owners` |

Only measures with data can be chosen. The choice is part of the address, for example `#colour=size`.

**Communities** (the box above the map, next to Colour by) gives each box the colour of its group instead: the groups that the explorer cut out of a large folder by uses and calls (see [communities](communities)). Up to 8 colours are used; a dashed box is a folder that was not split. It replaces the measure colour while it is on, and it is part of the address too (`#communities`).

## What the page shows

* **The day of the index.** The panel beside the map says when the index last took in a file, in UTC.
* **Own code only.** These are the units the project file names and all indexed units below their folders, so also a unit that only the `.dproj` names. Library and vendored folders stay out. The header counts the units left out. A unit that only the `.dproj` names, alone in a folder outside the project, is not found: name it in the `.dpr` too.
* **The README.** The tour begins with the title and the first paragraph of the nearest README. It looks in the folder of the project file, then in the folders above it up to the version-control root, and names the file.
* **The main window** is the form with most events among those the project file creates with `Application.CreateForm`. If it creates none, it is the first form the project file shows or runs. When neither is certain, the tour says that the project file does not show which window opens first, and links the units it calls.
* **Links between units** come from the `uses` entries that the index resolved. Two units that only have a method of the same name are not linked.
* **Calls between routines** are those the index is certain of. A call through an interface or a virtual method is shown at the routine that is declared there. An event that a form fires is not shown, so an event handler often has no caller on the page.

## Read it carefully

* **A missing unit.** A unit outside the folders of the project that the `.dpr` does not name is not on the page. Run `reconcile-project` to find such units.
* **An old index gives an old page.** Index the project again, then write the page again.

## Exit codes

| code | meaning |
|---|---|
| 0 | written |
| 1 | the index cannot be read, or the file cannot be written, or Graphviz is missing for `--wiki` |
| 2 | wrong use, no index, an index without own units, or findings or a history that cannot be read; nothing is written |
| 3 | unknown flag |

See also: [arch-diagram](arch-diagram), [site](site).
