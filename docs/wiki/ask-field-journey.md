# ask: field-journey

**One database column, end to end, on one page.** The column -> the datasets that read its table -> their persistent field of that column -> the DFM controls and grid columns bound to it -> the routines that read or write it -> the save / post path of those datasets. This is the "round-trip as a chart" that [Charts and the IDE](Charts-and-the-IDE) listed under *Not yet*: `round-trip --target <Form>.<Control>` stays the text trace of ONE control across the client/server boundary, and every control row of this page names that command for its control. One of the diagram questions of the `ask` verb -- see [Diagrams and Charts](Diagrams-and-Charts).

## Asking it

Answered in-process by the engine (`drag-lint ask`) (see [Charts and the IDE](Charts-and-the-IDE)).

```
drag-lint ask field-journey --target ORDERS.STATUS --db <project.sqlite>
```

`--cap N` bounds the control rows and, separately, the routine rows drawn (default 40 each, in file and line order); the chart says how many were left out. Every row, drawn or not, is also written as `field_journey.csv` (stage, name, kind, detail, path, line) beside the diagram; `stage` is one of column, dataset, field, control, unresolved-control, reader, writer, field-event, save.

## You select

A database column as `TABLE.FIELD`, case-blind. Quotes, a schema prefix and a Paradox `.db` suffix on a `TableName` are ignored (`TableName = 'Osublot.db'` is table `OSUBLOT`). Ask the index that holds the forms and data modules.

## The chart shows

* Left: the column, with its type, nullability, default and display label when the index holds a Firebird schema snapshot ("no Firebird schema snapshot in this index" otherwise).
* Datasets: every DFM dataset whose `TableName` / `UpdateTableName` is the table, or whose `SQL` / `SelectSQL` list names it right after FROM, JOIN, UPDATE or INTO; under it, its persistent field whose `FieldName` is the column.
* Bound controls, one box per form: every object that binds the column (`DataField`, `DataBinding.FieldName`, `FieldName`) through a data source whose `DataSet` is a journey dataset; a grid column takes the data source of its view. A binding whose data source the index cannot resolve is drawn dashed from the column ("dataset not resolved").
* Reader / writer routines, one box per unit: every routine that reads or writes the column through the persistent field (`qryOrdersSTATUS.AsString := ...`) or by name on a journey dataset (`qryOrders.FieldByName('STATUS')`). Write edges are orange, read edges blue.
* Field events: `OnValidate`, `OnChange`, `OnGetText`, ... handlers of the persistent field.
* Save / post steps: the dataset's `BeforePost` / `AfterPost` / `OnUpdateRecord` / `OnUpdateError` / `OnPostError` / `BeforeApplyUpdates` / `AfterApplyUpdates` handlers and `UpdateObject`, and every routine that calls `Post`, `ApplyUpdates` or `CommitUpdates` on a journey dataset (one row per routine).

Rows click through to the source line (a DFM event row to its handler in the unit beside the .dfm).

## The events in facts.json

`facts.json` of this question has a list `events` (2.9): the events of the column with the side that runs them. It is always there, also when it is empty; the picture, `field_journey.csv` and `meta.json` do not show it. No model takes part.

```json
{"event": "OnValidate", "of": "DEMO_ORDER.QTY", "scope": "Field", "side": "both", "source": "derived", "calls": ["CheckStock", "Exception.Create"], "nodes": ["n4"]}
```

* `of`: the column, the table for an event of its dataset, or `@form.dataset` for a dataset that the [field repository](repo-event-side) does not know under the table.
* `side`: client, server or both. `source`: `derived` by the rule, or `set` by hand with `repo event-side --set`.
* `calls`: the names the code calls, each once; no arguments, no text. For a stored event it is the stored code, else the handler in the form.
* `nodes`: the chart rows of its handlers. An event that no form in the index has rests on the node of the column.

A project with a field repository (`fieldRepository` in `_D-RAG\drag-lint-project.json` or in the manifest) gives its stored events of the column and the dataset events whose code touches it; handlers that are only in a form are added with the side of the rule. Without a repository all events come from the forms. If the repository cannot be read, the question is answered all the same and `notes` says so.

The opt-in [AI description](ai-chart-description) may use the list. It is off by default.

## It stands on

Facts already in the index, nothing new extracted: `dfm_objects` / `dfm_properties` (datasets, persistent fields, bindings, data sources, events), `ds_field_accesses` (code reads and writes), call references for Post / ApplyUpdates / CommitUpdates, `symbols` (the handler line) and, when present, the Firebird snapshot `fb_relations` / `fb_columns` / `fb_field_info`.

## Read it carefully

* Datasets are linked by NAME (the last identifier of a `DataSet` value or of a call receiver), as `shown-where` links them: two data modules with a dataset of the same name are one dataset here.
* A binding of the same column name through ANOTHER table's dataset is counted under "not drawn", not drawn; so is a by-name access on a dataset that does not read the table.
* A table named only after a comma in a FROM list (`FROM A, B`) is not matched; neither is a dataset whose SQL is built in code.
* Code-driven display (`Label.Caption := Field.AsString`) shows as a read in the routine that does it, not as a control.
* A table with datasets but no field, binding or code access of the column is refused ("nothing in this index reaches"): a dataset alone does not reach a column.