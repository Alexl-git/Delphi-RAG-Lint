# Data sources that the program connects at run time (`repo runtime-sources`)

In a program with view models the form has a data source, but the form designer shows no dataset for it. The code connects it:

```pascal
dsrOrders.DataSet := FViewModel.OrdersMT;
```

The commands of the field repository that read a form (`repo read-dfm`, `repo write-dfm`, `repo write-grid`) do not see this dataset.
Since 2.16 one command lists all such places, so you know which forms are concerned. It is a report. It changes nothing.

```
drag-lint repo runtime-sources --project App.dproj
C:\Shop\Orders.pas:41: dsrOrders.DataSet := FViewModel.OrdersMT  [view model TOrdersViewModel]
C:\Shop\Orders.pas:52: dsrOrders.DataSet := nil  [taken away]
C:\Shop\Pick.dfm:12: dsrPick of TfrmPick gets no dataset that this index shows
2 places connect a dataset or data source in code:
  1 from view models
  1 take it away (nil)
1 data sources without a dataset in the form or in code
```

## What is listed

Every statement that sets `DataSet` of a data source or a grid view, or `DataSource` of a control (`edtQty.DataBinding.DataSource`,
`tvOrders.DataController.DataSource`). `Field.DataSet` is not listed: it makes a field, it connects nothing. Nor is a property
`DATASOURCE` of an ORM class that holds a number or a text.

| text | `kind` in the JSON | the right side is |
|---|---|---|
| `view model TX` | `view-model` | a member of the class, interface or record `TX`, which has no form |
| `of TX` | `other-form` | a member of another form or data module |
| `its own` | `own` | a member of the class whose method has the statement |
| `a parameter or local variable` | `passed-in` | handed over by the caller, or made in the routine |
| `taken away` | `cleared` | `nil` |
| `not clear` | `not-clear` | anything else, for example the result of a function |

"View model" means only that the type has no form file. drag-lint does not look at names.

Then follow the data sources of forms with no `DataSet` in the form and none in code. An inherited data source is not listed there: look at
the ancestor form.

`--db <file>` names the index instead of the project. `--json` prints one object `repo-runtime-sources/1` with `counts`, `places` and
`open`.

## Limits

* The table behind a dataset is not told. For the memory tables of view models `repo read-origins` finds it ([[repo-read-origins]]).
* Data sources that are connected through a routine of your own (`Connect(dsrOrders, 'ORDERS')`) are listed at the statement in that
  routine, as `a parameter or local variable`, and the data source itself as one without a dataset.
* Only units and forms of the index are seen. A unit that changed since the index was made is `not clear`, with the reason.

Exit code 0: answered. 1: the index cannot be read, for example because an older drag-lint made it. 2: no index.
