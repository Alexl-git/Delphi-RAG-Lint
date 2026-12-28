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
Conditions are only counted (`(2 condition(s))`); their text is in `trace.dlgraph`
and in the full chart.

## Needs

What `round-trip` needs: the client, server and SQL-script indexes (`--server-db`, `--sql-db` or a pair in `report-pairs.json`) and Graphviz. A `--mode` other than `full` or `data-flow` is refused.

## Related

- [Field round-trip report](Field-Round-Trip-Report) -- the trace itself, step by step.
- [ask](ask) -- the verb and its other questions.
