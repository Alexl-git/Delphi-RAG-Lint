# Memory tables: record which table fills them (`repo read-origins`)

The schema rules (`schema-type-mismatch`, `schema-precision-loss`, `schema-unknown-column`) need the database table
behind a dataset before they can say that `FieldByName('ID').AsInteger` reads a BIGINT. A `TFDQuery` states its table in
its SQL text or `TableName`. A memory table (`TFDMemTable`, `TClientDataSet`, `TdxMemData`, ...) that a view model fills
from a pipe or a stream states none, so the rules stayed silent on it.

`repo read-origins` closes that gap without guessing.

## What it does

1. It lists every memory table a class of the project owns as a field (the project index, `--db`).
2. It traces every place that fills it, with the same tracer `repo read-dfm` uses for lookup caches:
   `LoadFromStream` in a routine whose request text names one table (`TABLE=ORDERS|...`, or `'TABLE=' + ORDERS_TABLE` with a unit constant whose value is the table name), also when the table name is
   passed to a shared load routine as a literal; `CopyDataSet` / `Data :=` / `CloneCursor` from a dataset of a known
   table; a loop of `Append` from such a dataset.
3. It records the fills as `DL_DATASET_ORIGINS` rows under the home `@Class.Field` (repository schema 12).

The schema rules then read a `FieldByName` of that memory table as a column of the table **only when every fill names
the same one table** and no fill is a SELECT text. Two tables, an SQL text, an unknown fill: no link. A table is never
picked because a field name happens to match one.

## Run it

```
drag-lint repo read-origins --repo App.dlrepo --db _D-RAG\App.sqlite
drag-lint repo read-origins --repo App.dlrepo --db _D-RAG\App.sqlite --apply
drag-lint lint-all --db _D-RAG\App.sqlite --repo App.dlrepo --rule schema-precision-loss,schema-type-mismatch
```

Without `--apply` it writes nothing. One line per memory table:

```
@TOrdersViewModel.FMTOrders -> ORDERS  (Orders.ViewModel: PATTERN=stream; SOURCE_TABLES=ORDERS; FILL_UNIT=Orders.ViewModel; FILL_ROUTINE=TOrdersViewModel.LoadOneTable)
@TOrdersViewModel.FMTLines -> -  (Orders.ViewModel: PATTERN=stream; FILL_UNIT=...; NOTE=the code does not say which rows the stream holds)
98 member datasets: 39 linked to one table, 59 not linked; 98 changes (dry run: --apply writes them)
```

A repository below schema 12 is refused with the fix: `repo migrate --apply --repo "<file>"`. Run the verb again after
the code changes; a home whose rows did not change is not rewritten.

## Not linked, and why

* `the code does not say which rows the stream holds` -- the request text is built from a variable, a parameter or a
  call (`'TABLE=' + ATableName`); only a literal and a unit constant that holds one name are read.
* `no code in the index fills it` -- the table is filled from outside the class, or not at all.
* `the code does not name one source dataset` -- a loop or copy whose source the index cannot name.