# site

Writes a **static API reference site** for one Delphi project from its index: a hub page with
the unit / class tree, one page per unit and one per class or interface with
its DocInsight text, its members, who calls each routine, its impact, its .dfm wiring, the tables it touches and its charts. The site is plain files -- open `index.html`
from disk, publish the folder anywhere; no server, no internet, nothing to install.

The MVP came in 1.60 (G-77 S3); 1.61 (S4) added the depth facts, the collaboration chart and
incremental regeneration.

To get the same pages with a project overview, a page for each area and a map in front, use
[`explorer --wiki`](explorer).

## Running it from the CLI

```
drag-lint site (--db <project.sqlite> | --project <x.dproj>) --output <dir> [--max-pages N] [--full] [--source] [--guides <dir>] [--history [--no-names]]
               [--link <name>=<folder>[=<url>] ...] [--rtl-help] [--library-db <db>|none ...]
drag-lint site (--db <project.sqlite> | --project <x.dproj>) --guides <dir> --check-guides
```

* `--db` -- the project index to document.
* `--project` -- instead of `--db`: the project's `.dproj`; its index is the manifest section that
  owns it, else `<project folder>\_D-RAG\<project name>.sqlite`. No index = exit 2 naming the
  `index` command to run.
* `--output` (alias `--out`) -- the site folder. It must be new, empty, or a site an earlier run wrote (it holds a
  `.drag-lint-site` marker): then the run is **incremental** (below) and anything else you put
  there is left alone. A folder with other files and no marker is refused (exit 2) and not touched.
* `--max-pages N` -- write at most N pages, in page order (each unit, then its classes). A name
  whose page was cut is shown as code, never as a dead link; the hub says how many were cut.
* `--full` -- lay out every chart again with `dot.exe` instead of reusing the picture the old page
  holds (use it after a Graphviz upgrade). The files written are the same either way.

The charts are laid out by Graphviz: `dot.exe` is found the way `ask` finds it (`DRAGLINT_DOT`,
the `dot` setting, beside the engine, the installed copy, `PATH`).

Index the project first (`drag-lint index --project <x.dproj>`): the site is exactly as current
as the index.

## What is in the folder

| File | Content |
|---|---|
| `index.html` | the hub: every unit, its classes and interfaces under it, with their one-line summary |
| `units\<Unit>.html` | one unit: its DocInsight text, the uses chart, uses (interface / implementation), used by, its classes, and every interface-section declaration with its doc and depth facts |
| `types\<Unit.TClass>.html` | one class or interface: its DocInsight text, the inheritance chart, ancestors, descendants, every non-private member with its declaration, doc and depth facts, the [members it inherits](#inherited-members), its .dfm event wiring (a form), the tables its members touch, and the collaboration chart |
| `guides\<name>.html` | only with `--guides`: one guide of the project ([below](#guides)) |
| `source\<Unit>.html` | only with `--source`: the highlighted source text of a unit |
| `site.css`, `viewer.js` | the shared chart viewer v1 (the same script as `ask` bundles and the IDE chart panel) and the site styles |
| `search.js`, `search-data\` | the search field of every page and what it searches (below) |
| `search-index.json` | for tools: one row per page and per listed member (name, qualified name, kind, link, summary) |
| `.drag-lint-site` | the marker that lets a later run replace the generated files |

## The DocInsight text

Every doc comment the index stored is shown: summary, parameters, returns, **exceptions**
(`<exception cref>`), **remarks**, example, since, deprecated and see also. Inside the text,
`<para>` becomes a paragraph, `<c>` and `<paramref>` code, `<code>` a code block, `<list>` a
list, and `<see cref>` / `<seealso cref>` a link to the page (or the member on its page) that
documents the name -- a qualified name, a name of the same unit, or a short name exactly one
page carries. A name with no page stays code. The `drag-lint:auto` markers are dropped; the
generated lines between them (called from, calls, used by) are shown as written.

A method **without a text of its own** -- an override or the implementation of an interface method that has no comment, only
generated lines, or `<inheritdoc/>` -- shows the text of the nearest base that has one, under the line *Documentation inherited
from* with a link to it. The overridden method is asked before the interface methods, then their bases. The generated lines stay
those of the method itself. `drag-lint hover`, the tooltips of the editor and the MCP tool `get_symbol_doc` do the same
(`(inherited from <name>)` at the end of the summary; `doc_source` = `inherited` with `inherited_from`). A base outside the
project, such as a class of the RTL, is not in the project index and is not asked.

Private and strict-private members are not listed; a type page says how many it left out.

## Inherited members

A type page ends its member list with **Inherited members**: one line for each type it descends from, the nearest first, with a
link to every member that type declares. A name the class or a nearer ancestor declares again is not repeated, so each name leads
to the text that applies; overloads count as one name. Private members are left out. An interface lists the members of its parent
interfaces in the same way.

A type outside the project ends the list: *The members of TComponent are not listed: it is outside the project.* With `--rtl-help`
its name is a link.

## Links to other documentation

Without these flags a type of another project or of Delphi is shown without a link.

| Flag | Leads to |
|---|---|
| `--link <name>=<folder>` | the site that `drag-lint site` wrote for another project into that folder: the links are relative, so both folders can move together |
| `--link <name>=<folder>=<url>` | the same site at the address where you publish it. The folder is still read, to know which names it holds |
| `--rtl-help` | the online help of Embarcadero, for the units of the RTL, the VCL and FireDAC that come with Delphi |
| `--library-db <db>` | nothing by itself: the library index that says which unit declares a name. Default: the one of the manifest; `none` = without |

```
drag-lint site --project Common\Common.dproj --output docs\common
drag-lint site --project App\App.dproj --output docs\app --link Common=docs\common --rtl-help
```

`--link` can be given more than once; the sites are asked in that order. `<name>` is your word for the site; messages use it.
Linked are the used units, the ancestors, the types of a chart, and `<see cref>` in a doc comment.

**A link is never dead by guess.** A name is looked up the way the compiler does it: the units of the `uses` clause from the last
to the first, and the first one that declares the name decides. Only when the other site has a page for exactly that unit and name is
there a link. When a unit on the way is in no index, the name stays without a link and the summary counts it:

```text
site: 2 name(s) without a link: a used unit that may declare them is in no index (Vendor.Grids); --library-db names a library index
```

The site is built **without a connection**: nothing is asked or loaded, also not for `--rtl-help`. Its links open the search
of the help with the full name, for example `System.Classes.TStream`, which leads to the page of that name; for a name the help
does not have it shows the search result. Units of other vendors in the library index get no link to that help.

Run the site of the other project first. After it changed, run this one again: a name that is gone there loses its link here.
[`explorer --wiki`](explorer) does not take these flags.

## Search

Every page has a search field in its header: the hub, the unit, class and source pages, and the overview and area pages of a wiki
(its map has a search of its own). Press `/` to go to it.

| You type | You find, best match first |
|---|---|
| a name, `caller` | the name itself (also without its leading T, I, E or F), names that start with it, names with a part that starts with it (`GetCaller`), names that hold it |
| initials, `gcb` or `GeCaBu` | `GetCallerBundle`; capitals inside the query say where the parts start |
| a class in front, `tcrate.load` | that member of that class; `tcrate.` lists its members |
| words, `caller lock` | names with both words, then the entries whose documentation holds both, as a word or as the start of one |

Units and types stand before members of the same rank. A hit shows its kind, its class and unit, and one line: the text around the word,
or the declaration when there is no documentation. The arrows choose, Enter opens (the first hit when none is chosen), Esc closes the
list and a second Esc empties the field. At most 50 hits are shown.

Not searched: private members (they are not on the pages), the lines between the `drag-lint:auto` markers, and words that stand in
more than one text of eight. Text that a member inherits is found at the base that has it.

It works from disk and from a web server, without a request to anywhere else. Without JavaScript there is no field; everything else is
the same. The data is split: a page loads nothing before the field is used, then the list of names, and the texts and words a query
needs. Its cost:

| site | whole site | search data | first result, loading included | a later one |
|---|---|---|---|---|
| 818 units, 3640 pages | 169 MB | 5.0 MB (3.0 %) in 45 files | 0.07 s | under 0.03 s |
| 4697 units, 9081 pages | 218 MB | 7.8 MB (3.6 %) in 78 files | 0.05 s | under 0.03 s |

(Measured in Edge, from disk.) The one large file of earlier versions, `search-index.js`, is gone, so a site is a little smaller than before;
a later run removes it.

## Last change of a routine

`--history` puts a line on each routine: when and by whom it was last changed, and how many commits and people its lines come from.

```text
last changed 2026-06-30 by Ada North; 3 changes by 2 people in its lines
```

(The name is invented.) It is read with `git blame` or `hg annotate` and kept beside the index, as [routine-history](routine-history)
describes, with the limits of the numbers. One run reads at most 500 files; the next one goes on. `--no-names` prints letters instead of
names: use it for a site that leaves your team. Without `--history` no page names anybody.

## Guides
`--guides <dir>` makes a page of every Markdown file (`.md`) below that folder, folders in it included. The first page of the site lists
them, each page links to the one before and after it, and the search field finds their titles and words.

Guides and reference link both ways:

| In a guide | Leads to |
|---|---|
| `[[Unit]]`, `[[Unit.TClass]]`, `[[Unit.TClass.Member]]` | the entry of that name; upper and lower case do not matter. `[[TClass]]` works while only one page has that name |
| `[[Unit.TClass.Load(Integer; string)]]` | the overload with these parameter types; `Load()` is the one without parameters. Without brackets: the first one |
| `[[Unit.TClass\|the words to show]]` | the same with your own text |
| `[[guide:name]]`, `[[guide:folder/name#heading]]` | another guide, or a heading in it; `name` alone works while only one guide has it |
| `[text](other.md)`, `[text](other.md#heading)`, `[text](#heading)` | the same in plain Markdown |
| `[text](https://...)`, `<https://...>`, `[text](mailto:...)` | that address; any other address is shown as text without a link |

The page of a unit or class lists the guides that link to it or to a member on it under **mentioned in**.

A code block that names a source region is filled from the source file each time the site is written, so an example is always the
code that compiles:

````markdown
```pascal region:Store.Orders.Open the store
```
````

shows the lines between `{$REGION 'Open the store'}` and its `{$ENDREGION}` in the unit `Store.Orders`, with a link to the place.

**A name that is gone is found.** `--check-guides` reads the guides, writes nothing, and prints every link and region that leads
nowhere; the exit code is then 1, for a build server:

```text
docs\guides\start.md(14): Store.Orders.TOrderLst, nearest: Store.Orders.TOrderList
site: 3 guide(s) checked, 1 link(s) without a target
```

A normal run prints the same lines on stderr, counts them in its summary, shows the name without a link and still ends with 0. A name that
exists without an entry of its own -- a private member, a field of a record -- links to the class or unit around it and is no
error. Index the project first: the names are those of the index. A member that a class only inherits is written with the class that declares it.

An optional `guides.json` in the folder sets the order and titles; guides it does not name follow by file name:

```json
[
  "start.md",
  { "file": "packing.md", "title": "How to pack" }
]
```

Without a title there, the first heading is the title, else the file name.

**What is read:** headings, paragraphs, bold, italic, struck out, code, code blocks, lists in lists, quotes, tables, rules, line breaks
and the links above. Everything else stays text as you wrote it: HTML tags, links with a separate definition (`[text][1]`), footnotes.
A picture is shown as its description, because the site copies and loads no picture. A front matter block at the start is dropped, and so is
an HTML comment that starts a line, to the end of the line where it ends.

The text of a guide is never run: a page holds no script, tag or remote content from it.

A later run without `--guides` removes the folder `guides`; a folder of that name that the site did not make is refused.
[`explorer --wiki`](explorer) takes `--guides` too.

## Source pages
With `--source` every unit also has a page with its whole source text: highlighted, with line numbers, and an anchor per line
(`source\uOrders.html#L120`), so a colleague without the IDE can follow a link to a line. A name that the index resolves links
to its entry in the reference; one without an entry there (a private member, a routine of the implementation section) links to its
line in the source. Locals and parameters are not linked. Each entry of the reference has a *source* link to its line.

**The folder then holds the complete source text of the project.** Publish it, or give it away, only when that text may be public; a
site made without `--source` holds declarations, comments and short call examples.

The pages are plain files whose only script is the search field. They are off by default because they carry the source and cost space:

| project | without | with `--source` |
|---|---|---|
| drag-lint, 914 units | 65 MB | 171 MB |
| JVCL, 2541 units | 159 MB | 268 MB |

The run takes about as long as without them: the charts are most of the work.

A unit whose file is gone or changed after it was indexed gets no source page, because the line numbers of the index belong to the
older text; the run says how many. Reindex first. A later run without `--source` removes the folder `source`; a folder of that name
that the site did not make is refused.

## Depth facts on every member (1.61)

Under the doc of each listed routine and property:

* **how it is used** -- up to three real statements that call the routine or use the property, with the calling routine, file and
  line. One per unit comes first, the unit that declares it last. Not shown: the same statement twice, one over five lines, and a
  call that may also mean another routine. The text is read from the source file, and only when the file is still the one that was
  indexed. So the pages hold lines of your source: keep that in mind when you give a site to somebody else.
* **called from** -- every resolved call site: the calling routine (a link to its block) and the
  `file.pas:line` of the call (opens in the IDE). These are exactly the rows of
  `drag-lint query find-callers --resolved --name <Name>` whose `target_qname` is this member,
  a property's `read` / `write` mode and an interface `via` included. A by-name callback
  reach (`[callback]` in find-callers) names no single member and is not listed. "no caller in
  the index" means the lookup ran and found none.
* **impact** (routines with a caller) -- `depth d: c caller(s) in u unit(s)` for depth 1 to 3, the
  levels `drag-lint impact --qname <Unit.TClass.Method>` prints (its default `--depth 3`).
* **wired in the .dfm** -- the event a handler is bound to (`Button1.OnClick`), from the index's
  symbol facts.
* **tables** -- the tables the routine reads and writes, from its SQL text (the facts
  `touches-tables` uses).

A class that roots a `.dfm` (a form or data module) also gets a **DFM event wiring** list --
handler, `.dfm` file and line, the list `drag-lint wiring --qname <Unit.TForm>` prints -- and
every class a **Tables touched** line summing its members, private ones included.

## The charts

A unit page has one chart, a class / interface page two, drawn with the shared viewer (pan,
zoom, fit, back / forward on the first):

* a **unit** page: the units that use it on the left, the units it uses on the right (dashed =
  implementation uses, grey = outside the project);
* a **class / interface** page: its parent class and implemented interfaces on the left, the
  project types that inherit it on the right (grey = outside the project: the tooltip names its kind
  or qualified name when the index knows one);
* the **collaboration** chart of a class / interface page (has-a): the project types that hold it
  in a field or property on the left, the project types it holds on the right (private fields
  count; a generic `TObjectList<TFoo>` holds a `TFoo`). The lines under it name the field.

Every node but the centre links to its own page -- the site's *recentre* is a link, and the
browser's back button returns. The centre node, and every `file.pas:line` link on a page,
opens the declaration in the IDE through `draglint://` (register it once with
`drag-lint protocol register`). At most 30 nodes are drawn per side; the rest are listed on the
page.

## Incremental regeneration (1.61)

Run `site` again into the same folder after a reindex and it writes only what changed: every
page is rendered from the index, but a file whose bytes are already right is not touched (its
write time stays), a chart whose DOT text is unchanged reuses the picture the old page holds
(no `dot.exe` run), and a page of a symbol that is gone is removed. Edit one unit and the files
that change are that unit's pages and the pages that show a fact of it -- the callers and call-site
lines of the routines it calls, its place in a held-by list. The second summary line counts it:

```text
site: 3 page(s) written, 6 unchanged, 1 removed; 0 chart(s) laid out, 13 reused
```

Impact counts reach three calls deep, so a change in WHO calls what (not a doc or a line) can also
rewrite a page two or three calls away. The result is byte-identical to a fresh run into an empty
folder (a regression test checks exactly that).

## Deterministic output

The same index and the same source files give the same bytes: pages are read in name order, the charts are laid out
from DOT text built in that order, and no page holds a time, a run path or a random id. Run it
twice and compare the folders -- they are identical (a regression test does
exactly that). A re-published folder therefore only differs where the index differs.

## Exit codes

| Code | Meaning |
|---|---|
| 0 | site written; stdout names the page and chart counts, then the written / unchanged / removed pages and the charts laid out / reused |
| 1 | `--check-guides` found a link that leads nowhere; the index cannot be read, `dot.exe` is missing, or a chart could not be laid out |
| 2 | usage: no `--db` / `--project`, no `--output`, a bad `--max-pages`, no index, a `--guides` folder without a `.md` file or with a `guides.json` that is no list, a `--link` to a folder without a site, `--rtl-help` without a library index, or `--output` holds files and no site marker |
| 3 | unknown flag |

## Limits of the MVP

* Pages exist for units, classes and interfaces. Records, enums, routines and constants are
  listed (with their docs and anchors) on their unit or type page.
* Charts show direct ancestors and descendants only, not the whole chain.
* Callers, impact and wiring are as complete as the index's call resolution: a call the resolver
  could not bind is not listed (`find-callers` without `--resolved` lists name matches).
* Each overload lists its own callers; `find-callers --name` groups them under one qualified
  name with a header per overload.
* Pan and zoom work on the first chart of a page; the collaboration chart is a plain picture whose
  nodes still link.
