# Round-trip data-flow diagram

**Where one edited field's value goes, as a picture: control, dataset, stream, process boundary, server, SQL, column -- and back.** The same report as [`round-trip`](Field-Round-Trip-Report), drawn without the calls and conditions.

There are two pictures of the same report:

| `--mode` | Draws |
|---|---|
| `full` (default) | Every step, condition and contract, in cards per routine. Complete, and large. |
| `data-flow` (1.69) | Only where the value goes: control, dataset, stream, process boundary, SQL, column, and back. |

```
drag-lint ask round-trip --target frmBlueprint4.dxDBGrid1OperationVName --mode data-flow --project C:\Projects\MyApp\CLIENT\MyApp.dproj --open
```

How to read the data-flow diagram:

* Begin at **START**, the box of the control. **SAVE starts here** marks the first
  step of the way there (thick solid orange arrows, from the control to the
  database), **LOAD starts here** the first step of the way back (thick dashed blue
  arrows). The legend at the top shows the lines (since 2.10).
* Four lanes: CLIENT, PIPE (the process boundary), SERVER, DATABASE. Each stands in
  a column, the way there above, the way back below. An arrow leaves and enters at
  the row of its step and never runs across a box. The numbers
  are the step numbers of the trace.
* **A box row** is a step that holds or moves the value (`BINDS`, `SERIALIZES`,
  `CROSSES`, `RUNS`, `WRITES`, ...). Hover for the trace line, click for the source.
* **An arrow** leads to the next such step. `via [15]-[23]` names the steps
  between them that only pass control (`CALLS`, `ROUTES`, `ATTACHES`, `OPENS`,
  `OMITS`); hover over the label to read them.
* A process boundary and a database column are one box each, holding the request
  and the response, the write and the read.
* A red box is a `STOPS`: the trace could not be followed further there.
* A dotted arrow from *other routes to the same data* shows where an `ALSO` step
  enters the path. An `ALSO` step with no arrow reaches a routine the path does
  not name.

Nothing is folded or left out: every numbered step is in one box or on one arrow.
A step that runs only under a condition says so in the box (`only when ...`, since 2.11);
`(2 condition(s))` counts the conditions of the trace at that step, their text is in
`trace.dlgraph` and in the full chart.

## What runs only sometimes (2.11)

* **`ONLY when ...`** below a step, in the text answer and in `trace.dlgraph`: the step
  stands in an `if`, in a `case` arm, or behind an early `Exit`. The nearest condition
  is quoted; `and 2 more, at Unit.pas:12, ...` gives the places of the others, three at most.
  `ONLY when step 23 runs` means the same condition as step 23.
* **`ASIDE steps 15 to 18 -- side branch, comes back to ...`**: these steps do other work
  under a condition, for example an audit entry, and then the way goes on. The
  data-flow picture draws them in a dashed frame with dotted arrows, beside the way
  of the value.
* **`OMITS 9 step(s) that this request cannot reach`**: the server decides by a key of
  the request (`TABLE=ORDERS|BLOBS=0|WHERE=...`), and the client sends that request as
  literal text. The steps are left out, and this one line says which key and which
  condition decide it. When a part of the request comes from a variable that could
  bring further keys, nothing is left out; the steps are marked.

`meta.json` in the bundle has the same as lists: `Conditional`, `SideBranches`, `LeftOut`.

The trace reads conditions as text. It does not follow a flag that another routine
sets, and it does not judge whether a condition is ever true.

## Calls of the RTL (2.11)

`Format`, `IntToStr`, `Trim` and other routines of `System.*` units that touch no dataset and no statement are no steps, also when the
sources of the RTL are in the index. The step of the routine that calls them counts and names them:
`3 calls of the RTL not listed: SameText, Trim, Format`. A condition that uses one stays in the trace. A routine of
such a unit that reaches a dataset or a statement keeps its step.

## Needs

A program that talks to the database itself needs one index: its own (since 2.11). For a client with a server name the server index too (`--server-db`, or a pair in `report-pairs.json`). The SQL-script index (`--sql-db`) is optional for one program; without it the answer says that the columns were not checked. The pictures need Graphviz. A `--mode` other than `full` or `data-flow` is refused.

## Related

- [Field round-trip report](Field-Round-Trip-Report) -- the trace itself, step by step.
- [ask](ask) -- the verb and its other questions.
