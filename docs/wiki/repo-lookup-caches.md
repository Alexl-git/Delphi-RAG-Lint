# Lookup caches and what fills them (repository schema 12)

A lookup field often takes its values from a memory table instead of a database table: the rows are loaded once, so that
lookups and calculations are fast. Since 1.71 the field repository stores such a lookup completely, with the ORIGIN of the
cache: which tables or SQL the rows come from, and which unit and routine fills it.

```
drag-lint repo migrate --project <App.dproj> --apply              schema 11 -> 12 (a backup is written first)
drag-lint repo read-dfm --dfm <form.dfm> --db <project index> --direction dfm-to-repo --project <App.dproj> [--apply]
drag-lint repo write-dfm --dfm <form.dfm> --dataset <Name> --names <FIELD,...> --direction repo-to-dfm --project <App.dproj>
drag-lint repo check --project <App.dproj>
```

## What is stored

* `DL_FIELDS_INFO.DESTTABLE` of the lookup field is the [dataset home](tt1-dataset-homes.md) of the memory table,
  `@<Form>.<Dataset>`, up to 68 characters (35 before schema 12). `DESTKEY` and `DESTVALUE` are its field names.
* `DL_DATASET_HOMES` has a row for the cache, also when the cache is in another form or data module.
* `DL_DATASET_ORIGINS` has one row for each place that fills the cache: `PATTERN`, `SOURCE_DATASET`, `SOURCE_TABLES`
  (separated by a semicolon), `SOURCE_SQL`, `FILL_UNIT`, `FILL_ROUTINE` and `NOTE`.

| PATTERN | Code | Source |
|---|---|---|
| `copy-dataset` | `CopyDataSet`, `LoadFromDataSet`, `CopyData`, `AppendData` | the dataset that is the first argument |
| `data-assign` | `Cache.Data := Query.Data` | that query |
| `shared-data` | `CloneCursor`, `AttachTable`, `AttachedTo` | the other dataset; of another cache, the tables of that cache |
| `stream` | `LoadFromStream` | the one dataset the routine saves to a stream, or the one table a request text `TABLE=<name>` names |
| `append-loop` | `Append` / `Insert` inside a loop | the one dataset whose `Next` the loop calls |
| `append-rows` | `AppendRecord` / `InsertRecord` outside a loop | the rows are written in the code |
| `file` | `LoadFromFile` | a file |
| `code-source` | the dataset's own `TableName` or SQL is set in code | that table or SQL |
| `unknown` | nothing found | `NOTE` says why |

The table or SQL of a source dataset comes from its DFM, or from the one text the code gives `SQL.Text`, `CommandText` or
`TableName`. When the cache is an argument of the routine that fills it, the routine is recorded and `NOTE` names the
caller. When the rows go into another dataset that shares the data of the cache (`Other.AttachTable(Cache.Table, nil)`), the
fill of that dataset is recorded and `NOTE` names it.

## Rules

* The fill is traced in the project index, so give `--db`. Without it every origin is `unknown`, and an origin that is
  already stored is kept.
* Nothing is guessed. Two possible source datasets, SQL that is put together at run time, or a unit that changed after the
  project was indexed leave the source empty, and `NOTE` gives the reason.
* A `DESTTABLE` that already names a database table stays: the cache is offered as an unchecked change.
* `repo check` gives one NOTE `lookup-origin-unknown` for each cache with an unknown source. Notes do not change the exit
  code: `check: clean, 2 notes` exits 0.
* `repo write-dfm` makes the lookup field again when the form, or a module its unit names, has the memory table.
* The lookup resolver, the lookup layer generator and the rule `lookup-source-filtered` work on database tables only and
  leave caches out. The chart `table-relations` draws such a lookup to the tables the cache is filled from.
* A lookup with more than one key field is still blocked. So is a lookup on a memory table that only code creates: the form
  has no component to name.
