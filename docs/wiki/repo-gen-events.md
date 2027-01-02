# Generate grid column event handlers from the field repository

```
drag-lint repo gen-events --dfm <file.dfm> [--unit <file.pas>] --to <view> [--from <form.view>] [--table <TABLE>]
                          [--library-db <file>] (--repo <file> | --project <project file>) [--apply | --select <id file>] [--dry-run] [--json]
```

Puts the column event code the repository holds for a table into the form: for every column of the grid view `--to`
whose `DataBinding.FieldName` is a field with stored code, a NEW handler is written into the form unit and the event is
assigned in the DFM. Since 1.69 a handler it made before is brought up to date. `--to` names a `TcxGridDBTableView`, `TcxGridDBBandedTableView`, `TcxGridDBLayoutView` or (1.64)
an FDGridProvider `TFDGPGridTableView`. The table is `--table`, else the table of the view's dataset
(`UpdateOptions.UpdateTableName`, `UpdateTableName`, `TableName`; a `TFDGPGridTableView`: the `TABLE=` part of its
`DescribeKey`, as `repo write-grid` reads it).

**FDGridProvider view (1.64).** A `TFDGPGridTableView` is a table view (layout `DBTable`, the same stored code) whose
columns are `TFDGPGridColumn`. Its rows hold values, not `TField` objects, so the field macros are expanded in the
**provider dialect** of `repo write-grid` (same member table, Null-safe): `{{QTY}}` becomes
`TFDGPGridTableView(VIEW).FieldValue(RECORD, 'QTY')`, where VIEW / RECORD are `Sender` / `AViewInfo.GridRecord` in
`OnCustomDrawCell`, `Sender.GridView` / `Sender.GridView.ViewData.GetRecordByRecordIndex(ARecordIndex)` in
`OnGetDataText` (a record the view does not show gives `nil`, so `Null`), and `Sender.GridView` / `ARecord` in the
other events. A macro is checked against the table's `DL_FIELDS_INFO` field names (the view has no design-time
dataset). Blocked in addition: a written macro, a member the dialect lacks, a field the table lacks, and code that
calls `VarIsNull` / `VarToStr` in a unit whose interface uses clause lacks `System.Variants`. Tests:
unit cases FG*, the CLI on `tests\fixtures\fieldrepo\eventgen-fdgp`, the
written form compiled against the FDGridProvider sources, loaded, and its handlers run on a memtable.

**Which code.** The layout type follows the view: `DBTable`, `DBBanded` or `DBLayout`. A table view takes
`OnGetDisplayText` from `DL_FIELDS_INFO.GRID_DISPLAYTEXT_BODY`, `OnCustomDrawCell` from `GRID_DRAWCELL_BODY`, and
every other column event from the `DL_LAYOUT_EVENTS` rows of layout `DBTable` with a `FIELD_NAME`. A banded or layout
view takes every event from `DL_LAYOUT_EVENTS` rows of its own layout. Rows with an empty `FIELD_NAME` are left out.

**Events.** `OnGetDisplayText`, `OnCustomDrawCell`, `OnGetDataText`, `OnGetProperties`, `OnGetCellHint` (the column
events client forms use most). The handler gets the DevExpress parameter list of the event, so the stored code
uses its parameter names (`AText`, `ACanvas`, `AViewInfo`, `ADone`, `ARecordIndex`, `AProperties`, `AHintText`, ...).

**The handler** is a published method `<column><Event without On>`, e.g. `tvOrdersQTYGetDisplayText`, declared after
the component declarations and implemented before the final `end.`. Its body is the `DLFR <column>.<Event>`
region; field macros such as `{{QTY}}` become the field component of the view's dataset (`memOrdersQTY`).

**The region is volatile (1.69).** Its start marker reads `{$REGION 'DLFR <column>.<Event> volatile'}`, as the one of
`repo gen-calc`: DL owns it and rewrites it from the repository on every run that finds other code in it.

| The event of the column | What a run does |
|---|---|
| not assigned | `insert`: the new handler and the event in the DFM |
| assigned, the handler holds the region, the code is the stored one | `NOTE: ... already: its region is current` |
| assigned, the handler holds the region with other code | `update`: the region is rewritten; the DFM is not written |
| assigned, the handler has no region of this column and event | `NOTE: ... already: not replaced` -- your own handler is never touched |

* **Hand edits inside the region are lost.** A volatile region has no hash, so DL cannot tell a hand edit from an older
  stored body. Every `update` line of the dry run therefore says `hand edits in it are overwritten` and how many lines of
  the old text go. The backup keeps them.
* **Code outside the region stays**, byte for byte, before and after it. Put your own statements there.
* A hashed region of 1.61 to 1.68 becomes volatile on the next run (`converted: the hashed region is volatile now`). One that was
  edited by hand is BLOCKED, as `repo gen-calc` refuses it: put back what was generated or delete the region from the
  handler. Your code in it is never overwritten without that step.
* The regions of field events (`OnGetText`, `OnValidate`, ...) of `repo gen-handlers` keep their hash.

**Blocked** (never applied): no unit, or a unit that does not declare the form class; an event with no known signature;
two stored bodies for one field and event (for example a `GRID_DISPLAYTEXT_BODY` and a `DL_LAYOUT_EVENTS` `DBTable`
row: there is one body per field and event, no variants); a handler name the unit already has; a type unit the interface uses clause lacks
(`cxGridCustomTableView`; `cxGraphics` for OnCustomDrawCell; `cxEdit` for OnGetProperties; `System.Types` /
`Winapi.Windows` and `Vcl.Controls` for OnGetCellHint); code whose macro names a field the dataset does not have.

**Unchecked** (2.20): code with a name that neither the unit nor a unit it uses declares. The note names it, with the units that
declare it. Asked are the library index of the configuration or of `--library-db <file>`, and with `--project` the index of the project;
without any index no name is judged. Code with a member of a helper whose unit the target does not use is unchecked too: `Text[1].IsDigit`
needs `System.Character`. `IsDigit`, `IsLetter` and the others of that helper are known without an index; any other member has to be in the
index, and no class, record or interface there may have a member of the same name. `--apply` leaves such a change out; add the unit, or choose the change with `--select`.

**The events of the view itself (1.69).** A view often has one `OnCustomDrawCell` that draws the cells of all its columns.
`repo read-grid` stores such handlers whole, per form and view (`DL_GRID_VIEW_EVENTS`, repository schema 11); gen-events
writes them back.

* `--to <view>` takes the events stored for this form and view. `--from <form.view>` takes those of another one, e.g.
  `--from frmOrders.tvOrders`. When this view has none stored and other views of the same table have, a remark names them.
* The handler is `<view><Event without On>`, its region `DLFR <view>.<Event> volatile`. The rules are those of the column
  events: new handler, update of the region, your own handler reported and never touched. A view event needs no table, so a view
  on a query works too.
* **The code must fit the form.** It names columns, fields and methods of the form it was read from. Every such name this form
  and its unit do not declare BLOCKS the change, and the reason lists them: `TfrmOther and its unit have no CellColor,
  tvOrdersNOTE: the code of frmOrders.tvOrders uses it`. Nothing is renamed or guessed.
* Names neither form declares cannot be checked: inherited members and names of other units. When the code comes from
  another form or view, the note of the change lists those this unit uses nowhere: `not checked, declared in neither form: ...`,
  and the change is UNCHECKED: `--apply` leaves it out, a `--select` file that names it writes it. Compile after such a write.
* A view the DFM inherits gets no new view handler (blocked): the ancestor form may assign the event itself, and a handler here would
  replace it at run time.

**An inherited form (1.69.1).** The DFM of a descendant form states only what it changes: an `inherited` column has no
`DataBinding.FieldName` and an `inherited` view no data source. gen-events reads what is missing from the DFMs of the ancestor forms, found as
[`repo read-dfm`](repo-read-dfm-ancestor.md) finds them. The ancestor files are never written.

| Column in the descendant's DFM | What a run does |
|---|---|
| `object` (added by the descendant) | as in any other form |
| `inherited`, the event is assigned here, the handler holds the region | `update`, as above |
| `inherited`, the event is assigned here, the handler has no region | `NOTE: ... already: not replaced` |
| `inherited`, the event is not assigned here | BLOCKED: `... is inherited and the ancestor form may assign OnGetDisplayText itself` |

The last case is blocked because the ancestor's handler does not show in this DFM, and a handler of the descendant replaces it at run time. Up to 1.69.0 gen-events
wrote one when the descendant stated the `FieldName` of the column. Generate in the ancestor's DFM and unit instead.
When no ancestor DFM with the field is found, a `NOTE` says that the events of the column are not checked.

**Writing.** The default is a dry run. `--apply` writes every checked change that is not blocked; `--select <file>` exactly
the ids its file names (one per line, or `all`, with the `# plan <id>` line of the dry run); `--dry-run` wins over
both. The new DFM is converted to binary by the Delphi reader before anything is written; the DFM and the unit each
get a backup `<file>.before-write-dfm-<timestamp>` beside them. Exit 0 ok, 1 form / view / repository (below schema
3) / write failure or no stored view events of `--from`, 2 usage.

**JSON** (`--json`): `verb`, `mode`, `plan`, `form`, `dfm`, `unit`, `view`, `class`, `layout`, `table`,
`handlers` (`id`, `column` -- the view for a view event --, `event`, `handler`, `op` = `insert` / `update`), `changeSet`, `notes` (where each body is stored; what an update overwrites), `remarks`,
`applied`, `written`, `backups`.

Not built: splitting a view event into column events, event variants (two bodies for one field and event), replacing your own handler.
`repo write-grid` does not call gen-events; run it after write-grid on the same view.