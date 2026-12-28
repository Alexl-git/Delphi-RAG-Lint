# ask: form-data-map

**Everything data-related on one form or data module, on one page.** Its datasets, its data sources, the master-detail links between them, the controls and grid views bound to them, the lookup datasets and list sources, and the components of other modules it binds to. A loop of `DataSet` / `MasterSource` / `DataSource` / `DataSetField` links -- the shape the lint rule `dfm-circular-datasource` reports -- is drawn red. One of the diagram questions of the `ask` verb -- see [Diagrams and Charts](Diagrams-and-Charts).

## Asking it

Answered in-process by the engine (`drag-lint ask`) (see [Charts and the IDE](Charts-and-the-IDE)).

```
drag-lint ask form-data-map --target TfrmOrders --db <project.sqlite>
drag-lint ask form-data-map --target dmOrders --db <project.sqlite>
```

`--cap N` bounds the control rows drawn (default 40, DFM order); the chart says how many were left out. Every node and every link, drawn or not, is also written as `form_data_map.csv` (row, kind, name, target, class, detail, path, line): a `node` row per dataset / datasource / control / external, an `edge` row per link (kind `dataset`, `master`, `params`, `nested`, `lookup`, `bind` or `list`; name = from, target = to; a link in a loop says `cycle`).

## You select

A form or data module: its root object name (`frmOrders`), its form class (`TfrmOrders`) or the base name of its `.dfm` (`Orders`, `Orders.dfm`), case-blind. Ask the index that holds the forms.

## The chart shows

* Datasets (purple): every component whose class ends in Query, Table, DataSet, MemTable or StoredProc, or that states a table, an SQL list or a MasterSource; the row says its class and the tables it reads.
* Data sources (teal), each linked to its `DataSet`.
* Bound controls (blue): every other component that names a `DataSource`, `DataController.DataSource`, `DataBinding.DataSource`, `ListSource`, `Properties.ListSource` or `LookupSource` and is not a persistent field. A grid view says how many bound columns it holds (columns are not drawn one by one); a single control says its `DataField`.
* Other modules (grey): a link written `Module.Component` (`DM.dsOrders`). When the index holds that module's `.dfm`, the row clicks through to it and says what the component is (`TDataSource -> qryOrders (TFDQuery) ORDERS`).
* Links: `master` (a detail dataset to its MasterSource, with MasterFields), `params` (a dataset's DataSource), `nested` (DataSetField), `lookup` (a dataset to the LookupDataSet of its lookup fields, the fields on the edge), `bind` and `list` (a control to its data / list source).
* A link that is part of a loop is red and thick; `Cycles` counts the loops, `CycleEdges` their links.

Rows click through to the component's line in the `.dfm`.

## It stands on

`dfm_objects` / `dfm_properties` of the index, nothing new extracted. The loop test follows the same four properties as `dfm-circular-datasource`, but on the index rows instead of the `.dfm` text.

## Read it carefully

* Components are linked by NAME inside one `.dfm`; a link to another module is followed one step only (to name what it is), never drawn further.
* A dataset or data source created in code is not on the page; neither is a binding set in code.
* Inherited forms show only what their own `.dfm` states.