# Show as Graph

Draws the graph-shaped reports as a picture: the call graph (butterfly) of a routine, a call tree (callers or
callees), the implementors of an interface, the unit dependency graph and the circular uses. Since 1.69.

## In the IDE

* **Call Graph tab** of the drag-lint panel (fill it first with drag-lint > Uses & Dependencies > Call Graph
  (Butterfly)...): the **Show as Graph** button at the top draws the routine the tab shows. **Depth** (1, 2 or 3) sets
  how many levels of callers and callees are drawn.
* **Right-click** in the tab's tree: **Show as Graph** (the same as the button) and **Show &lt;routine&gt; as Graph**,
  which draws the routine you right-clicked as the new centre.
* **drag-lint > Uses & Dependencies > Show as Graph**:
  * **Call Graph (Butterfly)...** -- asks for a qualified name, draws callers and callees (depth 2).
  * **Call Tree (callers or callees)...** -- asks for a name, then Yes = callers, No = callees (depth 2).
  * **Interface Implementors...** -- asks for an interface (or class / method) name.
  * **Circular Uses (cycles, edge to break in red)...** -- the whole project.
* **drag-lint > Generate & Export > Show Graph (unit dependencies)...** -- the unit graph that Export Graph (DOT)...
  writes as text.

The picture opens as a new tab of the **drag-lint Chart** window (drag-lint-view.exe, WebView2). Without that
window the PNG opens in your default image viewer. Without Graphviz the DOT text opens in the editor and a message
says how to install Graphviz.

## What the picture shows

* **One edge per caller and callee.** When a routine calls the target from two places, the edge is drawn once and
  labelled `x2` (three places: `x3`). The unit graph labels each edge with its reference count the same way.
* **Short names.** A node reads `TClass.Method`; the unit is the second line. Hover a node for the full name.
* **Colours by unit.** Every unit has its own colour; the legend -- one row at the bottom of the picture -- names them (from two units on).
* **The root** -- the routine (or interface) you asked about -- has a thick dark-red outline.
* **Circular uses.** Each cycle is drawn as a dashed ring. Exactly the edges the default `cycles --plan` / `--fix`
  removes are red and labelled `fix breaks this`; every other edge of the cycle is plain
  (see [Circular Uses Report](Circular-Uses-Report-cycles-fix-plan)). Which edges those are depends on the group:
  * a star around one hub unit that recipe R3 (hub surface) breaks: every edge into the hub that R3 removes, so often
    several. In the Shop demo all three edges into `AppMain` are red (before 1.69.1 only one of them was);
  * any other group: the planner's cut -- one edge, or each interface `uses` entry its plan moves or removes.

  `cycles --no-hub-surface` marks the planner's edges in every group, as `--plan --no-hub-surface` plans them.
* **How sure each edge is (EXTRACTED / INFERRED).** A solid arrow is EXTRACTED: the index resolved that call to
  exactly this routine (confidence 1.00; hover the arrow). A dashed, lighter arrow labelled `inferred 0.50` is
  INFERRED: the resolver had to guess, for example between overloads it could not tell apart; `inferred 0.25` is a
  match by name alone. When one call site of a pair is resolved and another is a guess, the edge is drawn as resolved.
  The legend row adds `Edges: solid = extracted, dashed = inferred` whenever the picture has a guessed edge. The unit
  graph, implementors and circular uses draw resolved facts only, so all their edges are solid.

| Index confidence (`call_edges.confidence` and friends) | Edge |
|---|---|
| `certain`, `resolved`, `exact`, `external`, or none | EXTRACTED 1.00 |
| `ambiguous` | INFERRED 0.50 |
| `name-only` | INFERRED 0.25 |
| any other word | INFERRED 0.50 |

`butterfly --format json` and `reverse-calltree --format json` carry the same facts on every node below the root
(the edge into it): `"provenance": "EXTRACTED"` or `"INFERRED"`, `"confidence": 1.0` / `0.5` / `0.25`, and
`"index_confidence"`, the word stored in the index. `--format mermaid` draws an inferred edge as a dotted arrow
`-.->|inferred 0.50|`. The Charts butterfly and who-calls pictures mark an inferred edge the same way (who-calls
uses a dotted line, because dashed already means a cycle there).

## From the CLI

The same pictures come from the engine; the IDE only shows them.

```
drag-lint butterfly --qname <X> --depth 2 --format dot --db <db>
drag-lint reverse-calltree --qname <X> --direction callers --depth 2 --format dot --db <db>
drag-lint implementors --target <IFoo> --format dot --db <db>
drag-lint graph --db <db> --format dot
drag-lint cycles --db <db> --format dot [--no-hub-surface]
```

Add `--render <folder>` to any of them and Graphviz lays the DOT out into a chart bundle: `index.html` (the drawing
as an image, with its links over it), `graph.svg`, `graph.png` and `graph.dot`. Standard output names it (`BUNDLE <folder>`). Graphviz is found
through `DRAGLINT_DOT`, the setting `dot`, the engine folder, `PATH` and the Graphviz default install. Without
Graphviz the exit code is 3, `graph.dot` is still written and named (`DOT <file>`), and the reason goes to stderr.

## What it needs

An index (the project's `_D-RAG\<project>.sqlite`) and, for the picture, Graphviz `dot.exe`. The DOT text needs
neither Graphviz nor the Chart window.
