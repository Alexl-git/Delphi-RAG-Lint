# Dataset homes (repository schema 9)

Since 1.67 `drag-lint repo read-dfm` also reads datasets that have no Firebird table -- a memory table
(TFDMemTable, TkbmMemTable, TClientDataSet), a TTable / TQuery with no TableName and no SQL, or a dataset filled by
CopyDataSet / AttachedTo from such a one. Their persistent fields go into a DATASET HOME: DL_FIELDS_INFO rows whose
TABLE_NAME is `@<Form>.<Dataset>`, plus one DL_DATASET_HOMES row naming the form, the dataset, its class, the DFM
path, LINKED_FROM and the FieldDefs.

```
drag-lint repo migrate --project <App.dproj> --apply                       schema 8 -> 9 (adds DL_DATASET_HOMES)
drag-lint repo read-dfm --project-dfms --db <project index> --direction dfm-to-repo --project <App.dproj>
drag-lint repo read-dfm --dfm <form.dfm> --direction dfm-to-repo --project <App.dproj> --apply
drag-lint repo check --project <App.dproj>                                 dataset-home-missing
```

* `--project-dfms --db <index>` reads every DFM the project index holds (dfm_objects) instead of a `--dfm` list.
* A home name longer than 68 characters is BLOCKED, never truncated. A schema-8 repository skips homes with one
  warning (`repo migrate --apply` first).
* Every other stated property of a data field (Required, EditMask, ReadOnly, Precision, Size of a non-string field;
  not Origin) goes to FIELD_PROPS.
* `repo write-dfm`, `gen-calc` and `gen-handlers` use the home of a dataset with no table; `gen-orm`,
  `gen-dataservice` and `gen-const` never generate a home; `alter-table` refuses one.
* `repo check` reports `dataset-home-missing` (WARN) when the DFM of a home is gone or no longer has the dataset; the
  rows are never deleted.
* Grid columns (TT-2): `repo write-grid` finds the table of a view on a dataset with no table (its home), on a query
  with SQL only, or on a CopyDataSet / AttachedTo dataset without `--table`, and adds data, calculated,
  internal-calculated, lookup and aggregate columns; `read-dfm` stores the grid columns of such views under the home
  or the linked table, so `read-grid` and `read-dfm` agree.

* A lookup field on a dataset with no table stores the home as its lookup table, and what fills that dataset (schema 12,
  1.71): see [lookup caches](repo-lookup-caches.md).

Covered by the regression tests.