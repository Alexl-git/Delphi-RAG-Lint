# ask: table-relations

**The tables of your field repository and how they hang together, on one page.** Tables are nodes; every N:1 relation of the repository is an edge from the child table to the parent table -- the foreign keys (`DL_CONSTRAINTS`), and the FORM / HAND relations stored in `DL_RELATIONS` -- and every lookup field (`DL_FIELDS_INFO.DESTTABLE`) is a dotted edge from its table to the table it looks up. Ask it for the whole project, for one table's neighbourhood, or for the tables one form reads. One of the diagram questions of the `ask` verb -- see [Diagrams and Charts](Diagrams-and-Charts).

## Asking it

Answered in-process by the engine (`drag-lint ask`) (see [Charts and the IDE](Charts-and-the-IDE)).

```
drag-lint ask table-relations --target project --db <project.sqlite>
drag-lint ask table-relations --target ORDERS --depth 2 --db <project.sqlite>
drag-lint ask table-relations --target TfrmOrders --db <project.sqlite>
```

`--depth N` (only for a table or form target) is how many relation steps out from the seed tables the page reaches, either direction (default 1). `--cap N` bounds the tables drawn (default 40): the seeds first, then the most related; the chart says how many were left out. Every selected table and every edge between selected tables, drawn or not, is also written as `table_relations.csv` (row, kind, name, target, detail): a `table` row per table (kind `table`, `seed` or `neighbour`) and an `edge` row per edge (kind `fk`, `form`, `hand` or `lookup`; name = child table, target = parent table, detail = constraint or field and the columns).

## You select

* `project` (or nothing, or `*`): every table that has at least one relation or lookup.
* A table name, case-blind: that table and its neighbours within `--depth` steps.
* A form or data module (its root object name, its form class or its `.dfm` base name): the tables its datasets read (`TableName`, `UpdateTableName`, or the tables after FROM / JOIN / UPDATE / INTO in its SQL) are the seeds. The form's datasets are drawn as clickable rows, each linked (dashed) to its table.

A name that is both a related table and a form is read as the table.

## Which repository

The one the project names, exactly as `repo` and the schema lint rules find it: `fieldRepository` in the project's `_D-RAG\drag-lint-project.json`, else the manifest section that includes the project. The project is `--project <x.dproj>` when you give it, else `<dir>\<base>.dproj` for an index at `<dir>\_D-RAG\<base>.sqlite`. No repository configured, or a missing file, is refused with the path that was looked at. The repository is opened read-only.

## The chart shows

* One box per table; seed tables are teal, the rest white. The tooltip counts the relations on the page.
* Foreign keys: a grey edge child -> parent labelled with the constraint name; the columns are in the tooltip.
* Stored FORM / HAND relations: a purple dashed edge labelled with the relation name.
* Lookups: a blue dotted edge `lookup <FIELD>` from the field's table to its `DESTTABLE`, the key columns in the tooltip.
* Two relations between the same two tables (two roles) are two edges.

## It stands on

The relation graph `repo paths` walks (`DRagLint.FieldRepo.RelationRepo.LoadRelationGraph`: an FK whose referenced constraint is a PK / UNIQUE of the parent, and the stored DL_RELATIONS rows), one SELECT of the lookup rows of `DL_FIELDS_INFO`, and, for a form target, the index's `dfm_objects` / `dfm_properties`. Nothing new is extracted.

## Read it carefully

* A relation whose parent side has no key is not an edge here either (`repo paths --stats` counts those as not-edges; the meta field `NotEdges` repeats the count).
* A FORM relation offered by `repo read-dfm` but never stored is not drawn: only stored relations are edges.
* A dataset whose SQL is built in code names no table; a form whose datasets name none is refused. Datasets without a table are counted (`DatasetsWithoutTable`).
* Tables with no relation and no lookup are never drawn in project mode.