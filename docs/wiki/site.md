# site

Writes a **static API reference site** for one Delphi project from its index: a hub page with
the unit / class tree and a search box, one page per unit and one per class or interface with
its DocInsight text, its members and one chart. The site is plain files -- open `index.html`
from disk, publish the folder anywhere; no server, no internet, nothing to install.

This is the **MVP slice (1.60, G-77 S3)**. Callers, impact, DFM wiring, tables touched and
incremental regeneration come in the next slice (1.61).

## Running it from the CLI

```
drag-lint site (--db <project.sqlite> | --project <x.dproj>) --output <dir> [--max-pages N]
```

* `--db` -- the project index to document.
* `--project` -- instead of `--db`: the project's `.dproj`; its index is the manifest section that
  owns it, else `<project folder>\_D-RAG\<project name>.sqlite`. No index = exit 2 naming the
  `index` command to run.
* `--output` (alias `--out`) -- the site folder. It must be new, empty, or a site an earlier run wrote (it holds a
  `.drag-lint-site` marker): then its generated files are replaced and anything else you put
  there is left alone. A folder with other files and no marker is refused (exit 2) and not touched.
* `--max-pages N` -- write at most N pages, in page order (each unit, then its classes). A name
  whose page was cut is shown as code, never as a dead link; the hub says how many were cut.

The charts are laid out by Graphviz: `dot.exe` is found the way `ask` finds it (`DRAGLINT_DOT`,
the `dot` setting, beside the engine, the installed copy, `PATH`).

Index the project first (`drag-lint index --project <x.dproj>`): the site is exactly as current
as the index.

## What is in the folder

| File | Content |
|---|---|
| `index.html` | the hub: every unit, its classes and interfaces under it, with their one-line summary; a search box over every page and member |
| `units\<Unit>.html` | one unit: its DocInsight text, the uses chart, uses (interface / implementation), used by, its classes, and every interface-section declaration with its doc |
| `types\<Unit.TClass>.html` | one class or interface: its DocInsight text, the inheritance chart, ancestors, descendants, and every non-private member with its declaration and doc |
| `site.css`, `viewer.js` | the shared chart viewer v1 (the same script as `ask` bundles and the IDE chart panel) and the site styles |
| `search-index.js`, `search-index.json` | the search index: one row per page and per listed member (name, qualified name, kind, link, summary) |
| `.drag-lint-site` | the marker that lets a later run replace the generated files |

## The DocInsight text

Every doc comment the index stored is shown: summary, parameters, returns, **exceptions**
(`<exception cref>`), **remarks**, example, since, deprecated and see also. Inside the text,
`<para>` becomes a paragraph, `<c>` and `<paramref>` code, `<code>` a code block, `<list>` a
list, and `<see cref>` / `<seealso cref>` a link to the page (or the member on its page) that
documents the name -- a qualified name, a name of the same unit, or a short name exactly one
page carries. A name with no page stays code. The `drag-lint:auto` markers are dropped; the
generated lines between them (called from, calls, used by) are shown as written.

Private and strict-private members are not listed; a type page says how many it left out.

## The charts

One chart per page, drawn with the shared viewer (pan, zoom, fit, back / forward):

* a **unit** page: the units that use it on the left, the units it uses on the right (dashed =
  implementation uses, grey = outside the project);
* a **class / interface** page: its parent class and implemented interfaces on the left, the
  project types that inherit it on the right.

Every node but the centre links to its own page -- the site's *recentre* is a link, and the
browser's back button returns. The centre node, and every `file.pas:line` link on a page,
opens the declaration in the IDE through `draglint://` (register it once with
`drag-lint protocol register`). At most 30 nodes are drawn per side; the rest are listed on the
page.

## Deterministic output

The same index gives the same bytes: pages are read in name order, the charts are laid out
from DOT text built in that order, and no page holds a time, a run path or a random id. Run it
twice and compare the folders -- they are identical (the test `run_v160_SITE_site.ps1` does
exactly that). A re-published folder therefore only differs where the index differs.

## Exit codes

| Code | Meaning |
|---|---|
| 0 | site written; stdout names the page and chart counts |
| 1 | the index cannot be read, `dot.exe` is missing, or a chart could not be laid out |
| 2 | usage: no `--db` / `--project`, no `--output`, a bad `--max-pages`, no index, or `--output` holds files and no site marker |
| 3 | unknown flag |

## Limits of the MVP

* Pages exist for units, classes and interfaces. Records, enums, routines and constants are
  listed (with their docs and anchors) on their unit or type page.
* Charts show direct ancestors and descendants only, not the whole chain.
* Every run writes every page; incremental regeneration is the next slice.
