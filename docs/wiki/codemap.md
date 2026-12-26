# codemap

A map of the code you choose yourself, kept with the project.

A chart of a whole program shows too much. When you explain one feature, or plan one change, ten or
twenty units, classes and routines matter. `codemap` keeps such a selection in a small file, with groups
and notes. It does not store who calls whom: each time you look, the links are read from the index, so the
drawing is as current as the index.

No AI model is used. The index is only read.

## A first map

```text
drag-lint codemap new orders --text "how an order is saved" --project App.dproj
drag-lint codemap add orders UOrders.TOrder.Save UStore.TStore.Put --project App.dproj
drag-lint codemap related orders UOrders.TOrder.Save --kind callers --project App.dproj
drag-lint codemap show orders --project App.dproj
```

`--db <file.sqlite>` names the index directly and can stand instead of `--project` in every command.

The last command prints:

```text
map orders: 2 nodes, 1 links
note: how an order is saved
  method      UOrders.TOrder.Save  UOrders.pas:11
  method      UStore.TStore.Put  UStore.pas:5
links (read from the index now):
  UOrders.TOrder.Save  calls  UStore.TStore.Put
```

## The actions

| Action | What it does |
|---|---|
| `new <map> [--text "<note>"]` | makes an empty map; an existing one is never replaced |
| `add <map> <qname>... [--group <group>]` | adds units, types, routines, fields, properties, constants or variables |
| `remove <map> <qname>...` | takes them off |
| `related <map> <qname> --kind <kind> [--add]` | lists the neighbours of a symbol; `*` marks those on the map; `--add` takes all of them |
| `group <map> <qname>... --group <group>` | puts nodes into a group; `--clear` instead of `--group` takes them out |
| `note <map> [<qname>] --text "<note>"` | writes a note on a node, or on the map; `--clear` instead of `--text` removes it |
| `show <map> [--html, --dot or --json] [--output <file>]` | the nodes and the links between them |
| `check <map> [--json]` | names the nodes that no longer fit |
| `list [--json]` | the maps of the project |

An action on several names does all of them or none.

### Names

`add` takes a qualified name (`UOrders.TOrder.Save`), its last parts (`TOrder.Save`) or the bare name when only
one symbol has it. Otherwise it stops and lists the choices. The map always stores the qualified name.

An overload is stored with its parameter types. Put the name in quotes, because of the brackets:

```text
drag-lint codemap add orders "UOrders.TOrder.Add(Integer)" --project App.dproj
```

`UOrders.TOrder.Add@13`, with the line of the declaration, means the same. A generic type beside a plain one of the
same name is written with its parameters: `"UBase.TPair<K,V>"`.

### The kinds of `related`

| Kind | For | Finds |
|---|---|---|
| `callers`, `callees` | unit, type, routine | the routines that call it or anything in it; the routines it calls. A routine handed over as an event or a callback counts and is marked |
| `uses`, `used-by` | everything; `uses` not for a field | for a unit the units in its `uses` and the units that use it; else the types it names, and the routines and types that name it |
| `ancestors`, `descendants` | type | all of them, the nearest first |
| `fields` | type, routine | the fields a type declares; the fields a routine reads or writes |

Units and ancestors that this index does not hold (the RTL, a component library) are named in one line and cannot be added.

## The links

| Link | Meaning |
|---|---|
| `contains` | the second node is declared inside the first |
| `inherits` | the first type has the second as ancestor or implements it |
| `uses` | a unit uses a unit; a routine or type names a type. The class in the heading of its own method does not count |
| `calls` | a resolved call |
| `hands over` | the routine is given away, not called: an event set in a form, a callback, an address |
| `reads`, `writes` | a routine and a field, property, constant or variable |

A node also stands for what it holds. When a method is not on the map, its calls belong to its class, and when the class is
not there, to its unit. When you add the method, it takes its links back. Links from a node to itself are not shown.

A `?` behind a link, or a dashed line, means the index is not certain: a call with several possible targets, or a field given to a
`var` parameter. A call the index could not resolve is not shown at all; the map does not guess from names. A call through an
interface leads to the method of the interface, not to the classes behind it.

## The page

```text
drag-lint codemap show orders --html --output orders.html --project App.dproj
```

This writes one page with the drawing and two tables. It needs no Graphviz and no network, and follows the light or dark setting
of your system. Paths on it are relative to the project folder, and a file from another top folder or drive is named without its path, so the page can be passed on. Look at your notes first: they are on it.

## When the code changes

After a rename or a deletion, run `check`:

```text
missing: UOrders.TOrder.Save  -- nearest: UOrders.TOrder.SaveAll
map orders: 2 nodes, 1 not found or not clear
```

A node is also reported when its name means more than one symbol now, for example after a second overload was written. `show`
keeps such a node and draws it dashed. Update the index first; `check` compares with the index, not with the files.

## The file

`<index folder>\maps\<name>.dlmap.json`, normally `_D-RAG\maps` in the project folder:

```json
{
  "schema": "codemap/1",
  "note": "how an order is saved",
  "nodes": [
    { "name": "UOrders.TOrder.Save", "kind": "method", "group": "orders", "note": "called by the form", "x": 40, "y": 40 }
  ]
}
```

Only `name` is needed in a node. `x` and `y` place it on the page; nodes without them are laid out below. The nodes are sorted by
name, so two versions of a map compare well. The file holds no path and no link and can be committed. A folder `_D-RAG` that
your version control ignores hides it; give a full path instead of the name to keep a map elsewhere:
`drag-lint codemap show C:\Projects\App\docs\orders.dlmap.json --db <file.sqlite>`.

A file with another `schema` or an unknown key is refused and left as it is.

## Exit codes

| Code | Meaning |
|---|---|
| 0 | done |
| 1 | a name does not stand for one symbol or node; `check`: at least one such node |
| 2 | wrong command line, no index, no such map, or a map file that cannot be used or written |
| 3 | unknown flag |

## See also

- [callgraph](callgraph): the tree of calls from one routine
- [communities](communities): groups of units found by the program, not by you
- [graphs-in-drag-lint](graphs-in-drag-lint): every other graph
