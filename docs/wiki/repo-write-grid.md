# Write grid columns from the field repository

```
drag-lint repo write-grid --dfm <file.dfm> [--unit <file.pas>] --to <view> [--table <TABLE>]
                          (--repo <file> | --project <project file>) [--apply | --select <id file>] [--dry-run] [--json]
```

Gives a grid of a form a column for every field and unbound entry of a repository table that the grid does not
show yet (IDE: `drag-lint > Field Repository > Write to Grid or Layout...`). `--to` names the grid: a
`TcxGridDBTableView`, a `TcxGridDBBandedTableView`, a `TcxGridDBLayoutView` or a plain `TDBGrid`. The table is `--table`, else the
table of the grid's dataset (`UpdateOptions.UpdateTableName`, `UpdateTableName`, `TableName`), else the table the
repository's `DL_GRID_COLUMNS` rows of that view name.

**What is offered.** Every `DL_FIELDS_INFO` row of the table that is a data field (FIELD_KIND NULL or 1), a
calculated field (2), a lookup field (3) or an unbound entry (10: a column with no data field, `graphic` or `text`,
see `UNBOUND_KIND`). Internal-calc and aggregate fields are not offered.

**Add only (owner ruling Q160-5 A).** A column the grid already has is never touched and nothing is deleted. A cxGrid
column stands for a row when its `DataBinding.FieldName` is the field, or its name is the `COLUMN_NAME` the
repository holds for the row or the name a new column would get; a TDBGrid item when its `FieldName` is the field.
Every byte of the form outside the new lines stays as it was.

**Order.** Repository order: the rows the repository holds a `DL_GRID_COLUMNS` row of this view for come first, by
`COLUMN_INDEX` (with the stored name, caption, width and editor), then the other rows in the order they were stored.
New columns go after the last existing one.

**A new cxGrid column** is a `TcxGridDBColumn` named `<view><FIELD>` (or the stored `COLUMN_NAME`; a number is added
when the name is taken) and declared in the form class after the view's columns. It states `Caption`
(`DISPLAY_LABEL`), `DataBinding.FieldName` (fields only), the stored editor (only when another item of the form
already uses that `PropertiesClassName`, so that the form loads it; else a note says it was left out) and `Width`
(`DISPLAY_WIDTH`). An unbound entry with code gets its handlers: `OnCustomDrawCell = <column>CustomDrawCell` from
`GRID_DRAWCELL_BODY` and `OnGetDisplayText = <column>GetDisplayText` from `GRID_DISPLAYTEXT_BODY`, new methods
whose body is the `DLFR` region `repo handlers` keeps current (field macros such as `{{QTY}}` become the field
component).

**A banded column** is a `TcxGridDBBandedColumn` with `Position.BandIndex` (the stored band `Band<n>`), `ColIndex` and `RowIndex` when not 0, and the other `Position.*` lines of the stored `LAYOUT`. A band the view lacks is added to `Bands` from `DL_GRID_CONTAINERS` (Caption, Width, parent band, other lines), with every band below its index and its parent; existing `Bands` items stay byte for byte. `Columns` items with `FieldName`, `Title.Caption` and `Width`. A grid without persistent columns
(it showed every field of its dataset) gets a `Columns` list, so from then on it shows exactly the columns written:
the plan says so.

**Blocked** (never applied): an unbound entry on a TDBGrid (`TDBGrid has no unbound column`); a cxGrid column
without a unit that declares the form class; a view the DFM inherits; a handler name the unit already has; a handler
whose types the interface uses clause lacks (`cxGridCustomTableView`; for `OnCustomDrawCell` also `cxGraphics` and
`cxGridTableView`); a handler whose code names a field the dataset does not have. A field the dataset's persistent
fields lack gets a note (`Write Field Info into Dataset` adds it).

Nothing is written without `--apply` (every change that is not blocked) or `--select` (exactly the ids in the
file; one id per line, or `all`; the file must hold the `# plan <id>` line of the dry run). `--dry-run` wins over
both. Every changed file (`.dfm`, `.pas`) gets a backup beside it: `<file>.before-write-dfm-<yyyymmdd-hhnnss>`.
The new DFM text is converted by the Delphi reader before anything is written; the test runner also compiles the
written form and LOADS it.

| Exit | Meaning |
|---|---|
| 0 | ok, a dry run and a plan without changes included |
| 1 | a DFM / unit that cannot be read, a view the form does not have or that is no table, banded, layout or TDBGrid view, a repository that is missing, below schema 6, or below schema 7 for a banded / layout view (`repo migrate --apply`), a plan the `--select` file does not belong to, a write failure |
| 2 | usage: no `--dfm`, no `--to`, no table known, a `--select` file that is missing, has no plan line or names an unknown or blocked id |

`--json` prints one object: `verb` (`write-grid`), `mode` (`dry-run` / `apply` / `select`), `plan`, `form`, `dfm`,
`view`, `class`, `table`, `columns[]` (the columns the view has after the write: `column`, `index`, `field`,
`caption`, `width`, `propertiesClass`, `properties`, `events[]`, `unbound`, `new`, and for banded / layout views `container`, `rowIndex`, `colIndex`, `layout`), `containers[]` (the bands / groups the plan adds: `name`, `kind`, `index`, `parent`, `caption`, `width`, `new`), `changeSet` (direction
`repo-to-dfm`), `notes[]` (one per change), `remarks[]`, `applied`, `written` and `backups[]`.

Not built: event code for bound columns, kind-specific properties (a read-only
calculated column, a lookup combo editor), other vendors' grids.

Tests: `tests\autotest\run_v160_FRWRITE.ps1` (unit tests on the bytes, the CLI on a schema-6 repository, banded / layout views, and the
written form compiled and loaded).
