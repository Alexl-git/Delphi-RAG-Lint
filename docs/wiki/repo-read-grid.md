# Read grid columns into the field repository

```
drag-lint repo read-grid --dfm <file.dfm> [--unit <file.pas>] [--from <view>]
                         (--repo <file> | --project <project file>)
                         [--apply | --select <id file>] [--dry-run] [--json]
```

Reads the columns of the grids of ONE form into the field repository. Without `--from` it reads every
`TcxGridDBTableView` and every plain `TDBGrid` of the form (IDE: **Field Repository > Read from All Grids on This
Form**); `--from <view>` reads that one view or grid (IDE: **Field Repository > Read from Grid or Layout**).
Banded, card and layout views are not read in 1.60 (a warning names them; `--from` on one is exit 1). A view inside a
frame instance is read from the frame's own DFM.

**FDGridProvider view (1.64).** A `TFDGPGridTableView` is read like a `TcxGridDBTableView` (its `TFDGPGridColumn`
children; stored with `VIEW_CLASS` `TcxGridDBTableView`, the class `repo write-grid` reads back for an FDGP view).
It has no design-time dataset, so its table is the `TABLE=` part of its `DescribeKey` (`TABLE=ORDERS|BLOBS=0|WHERE=`)
and a column is unbound only when it has no `DataBinding.FieldName` or the repository table lacks the field. Tests:
`tests\fieldrepo\GridReadTests.dpr` cases FG1-FG4 (fixture `tests\fixtures\fieldrepo\gridfdgp`).

Per column the repository keeps (table `DL_GRID_COLUMNS`, repository schema 6):

| Cell | TcxGridDBTableView column | TDBGrid column |
|---|---|---|
| COLUMN_NAME | the column's component name | `Columns[i]` (a TColumn has no name) |
| FIELD_NAME | `DataBinding.FieldName` | `FieldName` |
| CAPTION | `Caption` | `Title.Caption` |
| WIDTH | `Width` (0 / NULL = not stated) | `Width` |
| PROPERTIES_CLASS_NAME, PROPERTIES | `PropertiesClassName` and the `Properties.*` lines | none |
| EVENT_NAMES | `Event=Handler` per line: `OnGetDisplayText`, `OnCustomDrawCell`, `Properties.OnChange`, ... | none |
| VIEW_CLASS, COLUMN_INDEX, TABLE_NAME | the view class, the DFM order, the table of the view's dataset | same |

Of a column's events only the NAMES are read here; their code is read by `repo read-dfm`.

**The events of the view itself (1.69).** A view often has ONE `OnCustomDrawCell` that draws the cells of every column. Its
code is stored whole, as one `DL_GRID_VIEW_EVENTS` row per form, view and event. It is not split per column. Needs
repository schema 11 (`repo migrate --apply`; on an older one a warning says so and the columns are read as before).

* Read (1.70): every top-level view event a form of two large client/server app clients assigns (survey 2026-12-18),
  34 events: `OnCustomDrawCell`, `OnFocusedRecordChanged`, `OnMouseDown`, `OnCellDblClick`, `OnDragDrop`, `OnDragOver`,
  `OnStartDrag`, `OnGetDragDropText` (1.69) and `OnKeyDown`, `OnKeyUp`, `OnKeyPress`, `OnMouseUp`, `OnMouseMove`,
  `OnMouseEnter`, `OnDblClick`, `OnEndDrag`, `OnCellClick`, `OnSelectionChanged`, `OnFocusedItemChanged`,
  `OnColumnSizeChanged`, `OnColumnPosChanged`, `OnColumnHeaderClick`, `OnInitEdit`, `OnCanFocusRecord`, `OnCanSelectRecord`,
  `OnCustomDrawGroupCell`, `OnCustomDrawColumnHeader`, `OnEditValueChanged`, `OnEditChanged`, `OnEditing`,
  `OnFilterCustomization`, `OnGetStoredProperties`, `OnGetStoredPropertyValue`, `OnSetStoredPropertyValue`. `repo gen-events`
  writes each back with the parameters of its event type. Nested events of the view (a property path) are read too:
  `DataController.OnCompare`, `DataController.Filter.OnChanged`, `DataController.OnGroupingChanged`,
  `DataController.Summary.DefaultGroupSummaryItems.OnSummary`, `Styles.OnGetContentStyle`, `Styles.OnGetSelectionStyle`,
  `Styles.OnGetInactiveStyle`, `Styles.OnGetGroupStyle`, `Styles.OnGetItemStyle`, `Styles.OnGetRecordBorderStyle`,
  `Styles.OnGetRecordCaptionStyle`; `gen-events` names their handler as the IDE does (`tvOrdersDataControllerCompare`) and
  writes the dotted line (`DataController.OnCompare = tvOrdersDataControllerCompare`) into the view. Any other view event
  is named in a warning and not stored (a nested property that is no event is not read at all).
* The code comes from `--unit`, by default the `.pas` beside the DFM. `EVENT_CODE` holds the statements between `begin` and
  `end` word for word, comments included, with the local variables and constants the code uses as inline declarations in
  front. There are no field macros: the code belongs to its form. A parameter the handler names in its own way gets the name of the
  event type.
* `FORM_NAMES` holds the names the code uses that the form or its unit declares (components, fields, methods, types,
  constants, routines).
* Not stored, with a warning: a handler the unit does not have, one with compiler directives or a nested routine, an empty one, and
  one that holds a `DLFR` region (DL generated it from the repository). A stored row of such an event is kept.
* Changes: insert, update per cell, and an UNCHECKED delete for a stored event the view no longer assigns.
* `repo check` reports `view-event-unknown`, `view-event-empty` (ERROR) and `view-event-orphan` (WARN: the repository holds
  no column of that view).

`repo gen-events` writes the stored events into a view that lacks them. Since 1.69.1 `repo read-dfm` stores the same rows by the same
rules.

**The events of a grid column (2.0).** Every column event a form of two large client/server app clients assigns
(survey 2026-12-18, 14 events) is read, stored and written back:

* `OnGetDisplayText`, `OnCustomDrawCell` (a table-view column keeps them in its field row, `GRID_DISPLAYTEXT_BODY` /
  `GRID_DRAWCELL_BODY`, as before), `OnGetDataText`, `OnGetProperties`, `OnGetCellHint`, `OnCustomDrawHeader`,
  `OnCustomDrawGroupSummaryCell`, and the in-place editor's `Properties.OnButtonClick`, `Properties.OnValidate`,
  `Properties.OnChange`, `Properties.OnEditValueChanged`, `Properties.OnCloseUp`, `Properties.OnPopup`,
  `Properties.OnInitPopup`.
* Stored in `DL_LAYOUT_EVENTS`, one row per table, field, layout and event: layout `DBTable` for a `TcxGridDBTableView`
  column (every event above but the two field-row ones), `DBBanded` for a banded column and `DBLayout` for a layout view
  item (every event above). The code is read as `repo read-dfm` reads a field event: the field components of the view's
  dataset become `{{FIELD}}` macros, so the code can go into another form.
* `repo read-dfm` and `repo read-grid` plan the same rows (read-grid takes them from the read-dfm read of the form; with
  `--from` only those of that view). Insert, or an update of `EVENT_CODE` when the code changed; a read never deletes a
  row (another form may assign the event). Two columns bound to one field with different code: the first is stored, the
  second is a warning.
* Not stored, with a warning: a column whose view has no table, a column with no field, a handler the unit lacks, an empty
  one. An event that is not in the list is not read.
* `repo gen-events` writes them back into a view that lacks them: the handler named as the IDE does
  (`tvOrdersNOTEPropertiesButtonClick` for `Properties.OnButtonClick`), the declaration with the parameters of its event
  type, the code in a `DLFR` region with the macros expanded, and the DFM line (`Properties.OnButtonClick =
  tvOrdersNOTEPropertiesButtonClick`).

**Unbound columns.** A column with no field, or with a field its dataset does not have (the dataset's persistent
fields in the DFM; a dataset without persistent fields asks the repository's fields of the table), shows no data
field: a picture or a generated text. It becomes an *unbound entry* of the view's table, a `DL_FIELDS_INFO` row of
FIELD_KIND 10, kind `graphic` when the column has `OnCustomDrawCell`, else `text`. Its name is the field the column
names, else the column name without the view name in front (`tvOrdersSTATUS` in `tvOrders` -> `STATUS`). The entry is
reusable by every grid of that table (Write to Grid or Layout offers it). An entry that exists is never changed. A
view whose dataset has no repository table stores its columns but no entry (a warning says so).

**The caption of the field (2.14).** A field a column of the form shows and that has no caption in the repository gets the
one `repo read-dfm` finds for it in this form (`DL_FIELDS_INFO TABLE|FIELD DISPLAY_LABEL`), after the changes of the
views. A caption in the repository is never changed, and several captions with equal votes are listed unchecked.

**Which table.** The table of a dataset is found the way `repo read-dfm` finds it (`UpdateOptions.UpdateTableName`,
`TableName`, the `FROM` of the SQL, links to other datasets).

**Change set and writing.** The output is a change set, direction `dfm-to-repo`: an insert per new column (and per
new unbound entry), an update per changed cell, an UNCHECKED delete per stored column the view no longer has.
Nothing is written without `--apply` (every checked change) or `--select` (exactly the ids in the file); `--dry-run`
wins over both. Before the first write the repository is copied to `<repo>.before-read-grid-<yyyymmdd-hhnnss>`.
A second read of an unchanged form plans no change.

**The plan id.** The output has a `# plan <id>` line (`"plan"` in JSON). A `--select` file must hold that line, then
one id per line or `all`; no plan line, another plan, an unknown or blocked id is exit 2 and nothing is written.

**Schema.** The repository must be schema 6; an older one is exit 1 with "run repo migrate --apply".

Exit codes: 0 ok (a dry run and "no changes" included); 1 a missing repository or DFM, a DFM that cannot be read, a
`--from` view that is missing or not a TcxGridDBTableView / TDBGrid, a `--unit` that does not exist, schema below 6, a failed write; 2 usage (no
`--dfm`) or a bad `--select` file.

`--json` prints ONE object: `verb`, `mode` (`dry-run` / `apply` / `select`), `plan`, `form`, `dfm`, `views[]`
(`view`, `class`, `dataset`, `table`, `columns[]` with `column`, `index`, `field`, `caption`, `width`,
`propertiesClass`, `properties`, `events[] {event, handler}`, `unbound` = `""` / `graphic` / `text`), `viewEvents[]`
(`view`, `event`, `table`, `code`, `names`), `changeSet`
(as every repository change set), `applied`, `written`, `backups[]`, `warnings[]`.

Example:

```
drag-lint repo read-grid --dfm uOrders.dfm --repo fields.dlrepo
view tvOrders (TcxGridDBTableView) dataset memOrders -> ORDERS: 4 columns
  [0] tvOrdersQTY field QTY
  [1] tvOrdersNOTE field NOTE
  [2] tvOrdersSTATUS field STATUS (unbound text)
  [3] tvOrdersIMG field IMG (unbound graphic)
# plan 3f0c9a2b7d1e4c55
direction dfm-to-repo, 6 changes, 0 blocked, 0 unchecked
[1] insert DL_GRID_COLUMNS frmOrders|tvOrders|tvOrdersQTY: -> TABLE_NAME=ORDERS; FIELD_NAME=QTY; ...
...
dry run: nothing written (add --apply, or --select <file> with the # plan line and the ids, to write)
```

Related: [repo copy-grid](repo-copy-grid.md) (columns and events from one view to another view of the same form),
[Field Repository forms](field-repository-forms.md).

**A column without its persistent field (2.15).** When a dataset has persistent fields and a column names a field of the table that is not one of them, the column is skipped with a warning and the rest of the form is stored. A column stored earlier stays.
