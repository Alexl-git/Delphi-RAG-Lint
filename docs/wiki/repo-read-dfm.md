# Read a form into the field repository

```
drag-lint repo read-dfm --dfm <file.dfm>[;...] [--dataset <Name>] [--charset <name|none>] --direction dfm-to-repo (--repo | --project)
                        [--apply | --select <id file>] [--dry-run] [--json]
```

Reads the datasets of a form (one with `--dataset`, all without) and prints the change set that brings the repository
in line with their persistent fields. Nothing is written without `--apply` or `--select`; the form and its unit are
never written. The direction is required, there is no default. The repository must be schema 4 or later (`repo migrate --apply`); the editor of a grid column needs schema 5; `repo gen-handlers` needs schema 4 too.

| What | Where it goes |
|---|---|
| FieldKind (or the old `Calculated` / `Lookup` properties) | `FIELD_KIND`, with `ISCALCULATED` / `ISLOOKUP` |
| DisplayLabel, Visible, DisplayFormat, EditFormat, DisplayWidth, Alignment | the column of that name, only when the DFM states the property. A caption that differs from the field name only in case (`Net` for `NET`) is a caption: it is stored and compared with case (2.13.1). A property the DFM does not state is unknown and offers nothing |
| field class, Size | `FIELD_AS_TYPE`, `VAR_TYPE`, `STRING_SIZE`, for a NEW row only (the schema owns them afterwards); a FireDAC class of a column: see below |
| KeyFields, LookupDataSet, LookupKeyFields, LookupResultField | `SOURCEKEY`, `DESTTABLE` (the table of the lookup dataset, also in a data module of the same folder; of a memory table its dataset home, with what fills it, see [lookup caches](repo-lookup-caches.md)), `DESTKEY`, `DESTVALUE`, as columns (a SELECT alias is followed; a computed result is BLOCKED); a key that is not the primary key is a warning |
| TAggregateField.Expression | `CALC_BODY` |
| OnCalcFields | `CALC_BODY` of each calc / internal-calc field, see below |
| OnGetText, OnSetText, OnValidate, OnChange | `ONGETTEXT_BODY`, `ONSETTEXT_BODY`, `ONVALIDATE_BODY`, `ONCHANGE_BODY` of the field row |
| column events of a TcxGridDBTableView: OnGetDisplayText, OnCustomDrawCell | `GRID_DISPLAYTEXT_BODY`, `GRID_DRAWCELL_BODY` of the row of the column's field, also when the view shows a dataset home (`@Form.Dataset`, 1.69); of an unbound column, a banded view or a field without a row: listed, not stored |
| columns of every TcxGridDBTableView and TcxGridDBBandedTableView | `DL_GRID_COLUMNS`, see below |
| captions of grid columns, labels, check boxes and layout items (2.14) | `DISPLAY_LABEL` of a field without a caption, see "Captions the form shows" |
| events of a grid view itself: `OnCustomDrawCell`, `OnMouseDown`, ... (1.69.1) | `DL_GRID_VIEW_EVENTS`, see below |
| PropertiesClassName and the `Properties.*` lines of such a column (1.56) | `PROPERTIES_CLASS_NAME`, `PROPERTIES` of its `DL_GRID_COLUMNS` row, see below |

**The class of a data field (2.14).** FireDAC opens a dataset only when each persistent field has the class it expects. When a form
with a `TFDQuery`, `TFDTable` or `TFDStoredProc` states another class than the one FireDAC gives the column by default (say, a
`TFloatField` because `FormatOptions` maps the type), the class is stored as the line `ClassName = TFloatField` of `FIELD_PROPS`, and
`repo write-dfm` uses it for new fields of FireDAC datasets. The usual class is not stored. `FIELD_AS_TYPE` and `VAR_TYPE` stay as the
schema has them, because the ORM generator takes its types from them. BDE and other datasets say nothing here.
A class of your own that descends from one of the three counts too (2.15), when the project folder of the form has an index (`_D-RAG`) that knows it. One class is named and offered unchecked instead: the one `write-dfm` wrote before 2.14 and FireDAC refuses by default,
for example `TBCDField` for `NUMERIC(15,2)`. A string field (`TStringField`, `TWideStringField`) is never stored: its class depends on the character set of the connection. When that is known (`--charset <name|none>`, else the `CharacterSet` the DFM states for the connection), a warning names the string fields FireDAC refuses. Select the change of a class only if the form opens; which class FireDAC gives which column is
in [Write into a form](repo-write-dfm).

**Loops between calculated fields (2.14).** When `NET` reads `TAX` and `TAX` reads `NET`, none of them has a value to start from. Read-dfm
stores the code as the form has it and says so: `ORDERS: calculated fields need each other: NET -> TAX -> NET`. It also says so when the
repository has one half and the form brings the other. `repo check` reports the same loop as `calc-cycle`.

**Captions the form shows (2.14).** A persistent field states its caption with `DisplayLabel`. Many forms do not use that:
the user reads the caption in a grid title or in a label beside the edit. `read-dfm` takes these too:

| Where | What counts |
|---|---|
| a grid or tree column of any family | `Caption` of a `TcxGrid` column (table, banded, card, layout view), `TcxDBTreeList`, `TdxDBGrid`, `TdxDBTreeList`; `Title.Caption` of a `TDBGrid`; the third part of a `Selected` line of a `TwwDBGrid`. A view of FDGridProvider names its table in `DescribeKey` |
| the control itself | `Caption` of a data-aware check box or radio button |
| its layout item | `CaptionOptions.Text` of the `TdxLayoutItem` that holds the control |
| its label | the label with `FocusControl` = the control; else the nearest label left of it in the same row with nothing between; else the label right above it. One label serves one control |
| the unit | `tblPartsQTY.DisplayLabel := 'Pieces'` and `tblParts.FieldByName('QTY').DisplayLabel := 'Pieces'` with one literal; two different ones give nothing |
| a form that inherits | the `DisplayLabel` it states for a field the ancestor form declares |

The `&` of a shortcut and a colon or `=` at the end are removed. These captions are never taken: a text without letters
(`...`, `100`), one letter repeated (`ZZ`, used to mark a column nobody should see), a name the form designer gave
(`Label7`, `New Item`), the name of the component, and a unit behind an edit (`Hrs.`). The data source may be one of
another form or data module, of the form this one inherits from, of a class derived from `TDataSource`, or get its dataset
in the unit (`dsParts.DataSet := tblParts`).

How the caption is chosen:

1. A caption in the repository stays. It is changed only when it is empty or equal to the field name.
2. When a persistent field states a caption, the other places only add votes to it. They bring no caption of their own.
3. Else the caption with the most votes is stored. `Adj. hrs` and `Adj hrs` are one caption and vote together.
4. When two captions have equal votes, the one with more words of the field name wins, then the first in the alphabet.
   If only grids and labels state them, all are listed unchecked and none is stored: a person chooses.
5. A caption of a grid or label that shares no word with the field name, and that the forms also show for two other fields
   of the table or for one it fits better, is listed unchecked: such labels were copied with their edit ("Company" beside
   sixteen edits) and get their text at run time. So is a label that is part of a sentence or a unit (`over`, `Hrs.`).
    A caption of a control or a grid that is longer than the column (40 characters) is a warning, not a change.

A field without a row in the repository gets no row for a label alone. A `DisplayFormat` or `EditFormat` that more than
half of the fields state is stored when the repository has none (2.14); before, one different form was enough to
store nothing.

Limits: a dataset that a view model hands over at run time is not followed ([[repo-runtime-sources]] lists them); a label that is a `TcxLabel` without a stored
width is measured by the length of its text; labels of another panel than the edit are not matched.

**The table of a dataset** is `UpdateOptions.UpdateTableName`, else `TableName` (`Tools.DB` is `TOOLS`), else the one
table of its SELECT. A data field of a SELECT belongs to the column its select-list item names, or to the one its
`Origin` property names when that table is in the FROM (`"X.DB".COL`, `ALIAS."X.DB".COL`, `X.DB.COL`, a bare `COL`).
When the select list and the Origin name different columns, the field is reported as a `conflict` and gets no table:
nothing is picked. Everything else is reported as `UNRESOLVED` or `no table column` and gives no change: UNION, derived
tables, TFDMemTable without a table, computed items, fields that are only overridden in an inherited form (their caption is read, see above).
A link source, a lookup dataset and a grid's dataset of an inherited module are read from the ancestor's DFM,
see [Datasets of an inherited form or data module](repo-read-dfm-ancestor).

**Joins (1.54.1).** A SELECT over several tables is `JOIN T1 T2 ...`, not unresolved: every field gets its own table.

| Field | Its table |
|---|---|
| data | the select-list item (`O.Qty AS OQ` is `ORDERS.QTY`); a repeated column without alias is `NAME_1`, `NAME_2` in list order; an unqualified column or a `*` over several tables: the one FROM table whose schema facts have it, or the Origin |
| lookup | the one table of its KeyFields; `SOURCEKEY` is the key field's column there |
| calc / internal-calc | the one table of every table field its calc code reads, also through other calc fields (a cycle is no error); the condition of an `if` whose branches only assign other fields is not counted |
| event code (OnGetText, ...) | stored only when every field it reads is of the field's own table; otherwise BLOCKED |

A field without a table is listed as `  no table: <field>: <why>` (computed by the SQL, `ID is in 2 tables of the FROM`,
no schema facts, `the calc code reads 2 tables: A B`, `the calc code reads X, which has no table`, no calc code,
the key fields come from two tables). A summary line `joins: N datasets; C calc, L lookup, D data fields with a table;
W without` follows `calc bodies:`; `--json` has `join`, `noTable` per dataset and `totals.joins`. Memory tables filled
in code by field copies are not placed yet (bulk copies and links: below).

**Calc fields over several tables (1.55).** A join calc field whose code reads fields of several tables belongs to ONE
of them, the **child end**: the one table from which every other one it reads is reached going UP the relation graph
(`repo paths`: FKs onto a PK / UNIQUE, plus stored FORM / HAND relations). `ORDER_LINES` + `CUSTOMERS` -> `ORDER_LINES`. The other
tables become input aliases, named like the table (`CUSTOMERS`), and the body is stored with
`{{CUSTOMERS.DISCOUNT}}` for their fields. Each alias gets a `DL_FIELD_INPUTS` row of the default binding with the path the
form's own SQL uses: the equalities of its `ON` conditions and the `WHERE` equalities between two FROM tables (a condition
with a top-level `OR` gives none), matched column for column to the relations; else the stored binding, the IS_DEFAULT
relations, or the only path. The FK steps of a path get their `DL_RELATIONS` row (checked) when a binding first uses
them. A join on a parent key that matches no FK is **offered** as a FORM relation `CHILD_PARENT` (unchecked: choosing it
confirms it); a field whose input goes through an offer is unchecked too, so its alias is never undeclared.
Not placed, with the reason: `no table of A B reaches all the others`, `A B each reach all the others (a 1:1 pair)`, `X is
in the FROM 2 times`, `home A; 2 paths to B, none chosen (asked once)`. The summary line is `cross-table calc: P placed,
U unresolved; I inputs; relations: F FK used, O offered`; `--json` has `totals.crossTable`.

**Memory tables (1.55).** A dataset with no table and no SQL takes the source of a link: the kbmMemTable `AttachedTo`
property of the DFM, or a literal call in its unit: `T.AttachTable(S)`, `T.CloneCursor(S, ...)`, `T.CopyDataSet(S, ...)`,
`T.CopyData(S)`, `T.AppendData(S)`, `T.Data := S.Data` (receiver and source a name, `Self.X` or `module.X`; a comment in
the argument is skipped; arrays, locals and FindComponent are not followed). Links are followed transitively: `memB ->
ORDERS (via AttachedTo memA > AttachedTo tblOrders)`; a source that is a join makes the memory table that join. A cycle,
two different sources (`linked to 2 sources: ...`) or a source that is no dataset of the form or of a module beside it is
UNRESOLVED. After a COPY (CopyDataSet, CopyData, AppendData, `Data :=`) a data field the unit also writes keeps no table
(`no table: written in code after the copy (Unit.pas:51)`). The summary line is `links: N datasets got a source:
AttachedTo a, CopyDataSet c, ...; M unresolved`; `--json` has `via` per dataset and `totals.links`.

Measured 2026-11-26 on a large client application (182 DFMs, the schema facts of a production schema copy): unresolved datasets 245 -> 185; 99 calc
fields over several tables placed with a home and every binding, 11 not (4 with two paths and no form join, 1 with no
child end, 1 1:1 pair, 5 reading a field without a table); 94 inputs, 11 FK relations used, 9 FORM relations offered;
60 memory tables got a source (CopyDataSet 59, CloneCursor 1), 33 links did not (22 of them name a dataset of an inherited
data module's ancestor). On a second client application (119 DFMs): 99 -> 96 unresolved, no calc over several tables, 3
CopyDataSet links: its memory tables are filled through the pipe.

**Calc code.** One OnCalcFields handler computes many fields. The body of a field is the part of the handler it needs:
the statements that assign it, the local variables they read (declared inline) and every earlier statement with another
effect. Assignments to the other calculated fields are cut out, except one that also moves a dataset (`Locate`, `FindKey`, ...). `if C then Exit;` at the top level becomes
`if not (C) then begin ... end;`. A persistent field becomes
`{{FIELD}}`: the macro names the field COMPONENT and the code keeps its member, so `tblQTY.IsNull` is `{{QTY}}.IsNull` and
`tblTOTAL.Value := ...` is `{{TOTAL}}.Value := ...`. `DataSet.FieldByName('QTY').AsInteger` is `{{QTY}}.AsInteger`; `DataSet['QTY']` and
`FieldByName('QTY').Value` are Variants: `{{QTY}}.AsVariant`. The change is BLOCKED, with its text, for a field that is not a field of
the dataset's table or has no persistent field, the component of a CALCULATED field handed to other code (that code may
write it), `with`, any other `Exit`, compiler directives, nested routines, a literal `{{`, a local only a left-out
statement may set, a calculated field that changes after the code read it. Functions called in a left-out expression are not checked for other side effects. Code that names other components of the form is stored with a warning.

**Event code** is the whole handler, with the same macros; renamed parameters get the standard names (`Sender`, `Text`, `DisplayText`;
`Sender`, `ARecord`, `AText`; `Sender`, `ACanvas`, `AViewInfo`, `ADone`). A field's component as a whole (`Sender = tblQTY`) is allowed.
Code in a grid column event of a dataset on ANOTHER form keeps its `dmX.tblQTY` as written.

**Generated code is not read back.** The text of a [DLFR region](field-repository-handlers) came from the repository. A calc
field whose code is in a region of the handler, and an event handler that holds a region, give a warning and no change, hand
code beside the region included; the other fields of an OnCalcFields handler are read as usual.

**Grid columns.** One `DL_GRID_COLUMNS` row per form + grid view + column component: the table and field behind it and its
0-based `COLUMN_INDEX` (the order of the columns in the DFM, a stated `Index` applied as at load, for a banded view too; band positions are not stored). An unbound
(drawn) column has no table and no field. A column of a join, a computed SELECT item or an unknown data source keeps its
DataBinding.FieldName without a table. Card, layout and other views, inherited views and columns without a name are listed,
not stored. A stored column that is gone from a form that was read completely is an UNCHECKED delete; `--dataset` limits the read to
the views of that dataset and proposes no delete. The key is the form NAME: two projects that share a repository and have
two forms of one name share its rows.

**The events of a dataset (2.9).** `BeforePost`, `AfterPost`, `BeforeDelete`, `OnNewRecord`, `OnFilterRecord` and the other events
of the dataset itself are stored whole, one `DL_DATASET_EVENTS` row per table and event, with the fields the code touches. A
dataset without one table keeps them under `@form.dataset` with the reason. Other code for the same table in a second dataset is
listed, not stored over the first. `OnCalcFields` stays with its fields; only a handler that cannot be split is stored whole.
Below repository schema 14 a warning says so and everything else is read. [`repo sync-events`](repo-sync-events.md) offers them to
other forms.

**The events of a grid view (1.69.1).** The code of the events of a VIEW (one `OnCustomDrawCell` that draws every column) is stored whole, one
`DL_GRID_VIEW_EVENTS` row per form, view and event. Both verbs read it with the same routines, so `read-dfm` and
[`repo read-grid`](repo-read-grid.md) store the same rows; the events read, the names kept and what is only a warning are described there.

* Every view `read-grid` reads counts: table, banded and layout views and an FDGridProvider view, each in its own form (a view in a frame
  instance: read the DFM of the frame).
* An **inherited** view counts too. The events its DFM states are the descendant's own code. Its columns are still not stored, and its
  `TABLE_NAME` is empty, because the data source is in the ancestor's DFM.
* A stored event the view no longer assigns is an UNCHECKED delete. `--dataset` limits the read to the views of that dataset and proposes no delete.
* Below repository schema 11 a warning says so and everything else is read. Two DFMs with one form name: the events of the first are stored.

**Column editors (1.56).** The row also holds the column's in-place editor: `PROPERTIES_CLASS_NAME` is its
`PropertiesClassName`, `PROPERTIES` its `Properties.*` lines as the form has them (a collection, a string list and a
continued string whole; CRLF between lines, the indentation of the first line removed). A changed editor is one checked
update per value; a schema-4 repository gets a warning instead and stores the columns without it. Details:
[grid column editors](grid-column-editors).

**Hand-kept values.** A column the DFM does not state is kept. A value the DFM states differently is a checked change
(`old -> new`): the DFM wins when you apply, so read the dry run first. A body or lookup wiring of a field that stays a
data field is unchecked. An apply is one transaction.

**Conflicts.** Two datasets that state different values for one column give one UNCHECKED change per value; pick one
with `--select`. A calc field that shadows a real column and a value longer
than its column are BLOCKED; a data field the schema facts do not have is a new column, see below. A read never deletes a field: the persistent fields of a DFM are only that dataset's selection.
An Alignment the DFM does not state is the default of the field type: NULL in a new row (0 left, 1 right, 2 center).

## A new column that starts in the form (2.9)

A data field of a table whose columns the repository knows, and none of them has its name, is offered as a new column:

```
[1] add-column DL_FIELDS_INFO DEMO_ORDER|NOTE:  -> VARCHAR(40); from TStringField (uOrder.dfm tblOrderNOTE)
  (unchecked)
```

It is never checked, and `all` in a `--select` file leaves it out: name its id. It is a row of the repository then. `repo ddl` writes
it behind the last column of the table, `repo alter-table` shows and with `--apply` runs the `ALTER TABLE ... ADD`. The new column can
hold NULL and has no default. Two forms that need different types give two such changes: select one.

| Field class | Column |
|---|---|
| `TStringField`, `TWideStringField` | `VARCHAR(Size)`, `CHAR(Size)` with FixedChar; no Size in the form = 20 |
| `TSmallintField`, `TShortintField`, `TByteField` | `SMALLINT` |
| `TIntegerField`, `TWordField` | `INTEGER` |
| `TLargeintField`, `TLongWordField` | `BIGINT` |
| `TBooleanField` | `BOOLEAN` |
| `TSingleField` | `FLOAT` |
| `TFloatField`, `TExtendedField` | `DOUBLE PRECISION` |
| `TCurrencyField` | `NUMERIC(18,4)` |
| `TBCDField`, `TFMTBCDField` | `NUMERIC(Precision,Size)`; not stated: precision 18, scale 4 and 8 |
| `TDateField`, `TTimeField` | `DATE`, `TIME` |
| `TDateTimeField`, `TSQLTimeStampField` | `TIMESTAMP` |
| `TSQLTimeStampOffsetField` | `TIMESTAMP WITH TIME ZONE` |
| `TMemoField`, `TWideMemoField`, `TBlobField` with BlobType ftMemo or ftWideMemo | `BLOB SUB_TYPE 1` |
| `TBlobField`, `TGraphicField` | `BLOB SUB_TYPE 0` |
| `TBytesField`, `TVarBytesField` | `CHAR(Size)`, `VARCHAR(Size)`, both `CHARACTER SET OCTETS`; no Size = 16 |

Still BLOCKED, with the reason: another class (`TAutoIncField`, `TGuidField`, `TVariantField`), a size Firebird does not take, a
name that is no plain Firebird name, a dataset that takes its rows from another one, and a dataset whose SQL is not read. A
calculated or lookup field is never offered as a column.
With `--dataset`, `--json` also lists the persistent fields and the repository fields of the table: the [field selection in the IDE](field-repository-forms) reads them.

**A form that cannot be read (2.15).** It is named (`repo read-dfm: not read: <file>: <why>`; `--json`: `unreadable`), the other forms of the run are read and, with `--apply`, stored. The exit code is 1. The warning about different captions says who differs: `datasets disagree`, `grids disagree`, `labels disagree`, or `forms disagree` for a mix.
