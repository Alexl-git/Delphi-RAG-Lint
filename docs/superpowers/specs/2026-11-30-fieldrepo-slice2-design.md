# Field Repository slice 2 -- design addendum (1.61, lane FRAME2)

Status: lanes code on these defaults now (owner default Q161-3 A); the owner reviews this page and the result on the
1.61 owner page. Extends 2026-11-22-field-repository-v2-design.md (model v2), 2026-11-23-field-repository-v3-rulings.md
(R3 macros name the field COMPONENT) and 2026-11-26-dfmwrite2-design.md. Source of the requirements:
docs\INBOX-tabletools-dfm-fields-grids-calc-lookup.md R1, R2, R5 and the owner answers A2, A3, A4 of 2026-11-22.
Frozen interfaces and lane ownership: C:\TEMP\claude\lanes\v161\CONTRACTS-161.md (lane-local; this page is the
durable copy of the decisions).

## 1. What slice 2 adds

| Row | Requirement | Lane | Surface |
|---|---|---|---|
| R1 | non-Firebird dataset fields (calc, internal-calc, lookup, aggregate) with ALL their DFM properties | FR2-FIELDS | `repo read-dfm` / `repo write-dfm` (no new flag) |
| R2 | calc bodies generated into OnCalcFields: macros expanded, dependency order, VOLATILE region | FR2-CALC | NEW `repo gen-calc` |
| R5 | grid column event CODE per field, inserted into the form when a column needs it | FR2-EVENTS | NEW `repo gen-events` |
| PLAN-160 7.1 | banded and layout views in read-grid / write-grid | FR2-VIEWS | `repo read-grid` / `repo write-grid` |
| -- | menus and dialogs for the above | FR2-MENU | plugin Field Repository menu |

## 2. Repository schema 7

Version 7 adds one table and seven NULL-able columns; NULL always means "the DFM does not state it". A reader checks
`RepoSchemaVersion >= REPO_SCHEMA_VERSION_SLICE2` before it names one of them. `repo migrate` adds them generically
(no row step); a text backup is `#DLREPO 7`; an older backup restores into 7 with one more empty trailer.

* DL_FIELDS_INFO: `LOOKUP_DATASET` VARCHAR(128) (the LookupDataSet component as the DFM names it, `qryUnits` or
  `dmMain.qryUnits`; the 1.53 rule "resolved on apply, not stored" is superseded because R1 asks for it and a lookup
  dataset name is not derivable from the table name), `LOOKUP_CACHE` SMALLINT, `FIELD_PROPS` TEXT (every other stated
  property of a non-data field as `Name=Value` lines: Required, ReadOnly, Visible, an aggregate's GroupingLevel /
  IndexName / Active ...). The lookup wiring columns of 1.53 (SOURCEKEY / DESTTABLE / DESTKEY / DESTVALUE) and
  CALC_BODY (an aggregate's Expression) are unchanged.
* DL_GRID_COLUMNS: `CONTAINER_NAME` (band key `Band<n>` or layout group name), `ROW_INDEX`, `COL_INDEX` (banded
  Position.RowIndex / ColIndex; NULL outside a container), `LAYOUT` TEXT (other placement lines).
* DL_GRID_CONTAINERS (new): one row per band of a banded view or group of a layout view; key FORM_NAME, VIEW_NAME,
  CONTAINER_NAME; CONTAINER_KIND `band` / `group`, CONTAINER_INDEX, PARENT_NAME (NULL = root), CAPTION, WIDTH,
  PROPERTIES.

Why a table and not text on the view: bands nest (a band's Position.BandIndex names its parent) and layout groups
nest; columns point at them by name, and write-grid must create a missing band before the column that sits in it.

## 3. Calc code (R2, owner A2 + A3)

* Stored text: Pascal statements in CALC_BODY with `{{FIELD}}` macros (A2). The macros ARE the dependency
  annotations: dependencies of a field = every macro in its body except the assignment target (1.53
  `CalcDependencies`). No second annotation syntax.
* Order: topological over those dependencies; a field that reads another calc field comes after it; a cycle refuses
  the dataset and names it (`A -> B -> A`).
* Region: ONE volatile region per dataset, `{$REGION 'DLFR <Dataset>.OnCalcFields volatile'}` ...
  `{$ENDREGION 'DLFR <Dataset>.OnCalcFields'}`, no hash (A3: like ORM DB-RAD -- DL owns the region, rewrites it on
  every run, edits inside are lost; the file backup keeps them and the plan counts the replaced hand-edited lines).
  Code outside the region is the user's and survives, e.g. a later `FieldX.AsInteger := 0;`.
* `DLFR` is kept as the prefix so a 1.60 engine sees a region it does not own the hash of and REFUSES it (safe), instead
  of adding a second region. `repo gen-handlers` skips the OnCalcFields job of a handler that holds a volatile region.
* A handler that does not exist is reported, not created (1.54 rule, kept: creating methods in a form unit is
  FR2-EVENTS' job and must be proved by a form compile first).
* Lint "calc field read before it is calculated" ships only if it fits (PLAN-161 row 4).

## 4. Grid event code (R5, owner A4)

Survey (lane FRAME2, 2026-11-30, `drag-lint sql` over the 1.60 index Micronite2027.sqlite, CLIENT; the SERVER index
holds no cxGrid DFM objects): column events -- TcxGridDBColumn OnGetDisplayText 3, OnCustomDrawCell 1, OnGetDataText 1,
OnGetProperties 1; TcxGridDBBandedColumn OnGetCellHint 1. View events -- TcxGridDBTableView OnCustomDrawCell 10,
OnFocusedRecordChanged 5, OnMouseDown 5, nine more at 1-2 each. (PROBE2-FP did not run the R5 survey; this is the
FRAME2 substitute. The figures cover the DFMs the CLIENT project index holds.)

Decisions:
* OnGetDisplayText and OnCustomDrawCell first (they are 4 of 7 column events), stored as in 1.53: DBTable layout on the
  field row (GRID_DISPLAYTEXT_BODY / GRID_DRAWCELL_BODY), every other layout in DL_LAYOUT_EVENTS.
* The other column events (OnGetDataText, OnGetProperties, OnGetCellHint) go to DL_LAYOUT_EVENTS, also for the DBTable
  layout (FIELD_NAME <> ''); `repo check` stops treating such a row as an error. No new column per event.
* Variants (A4): none in 1.61 -- no field in the survey has two bodies for one event. One body per (table, field,
  layout, event). A VARIANT key column is schema 8 when real code shows the need.
* `repo gen-events` adds handlers for unassigned events only (add-only, as write-grid); an assigned event is reported.
  View-level events stay out of slice 2 (they are not per field).

## 5. Non-data fields (R1, R3)

`repo read-dfm` reads calc, internal-calc, lookup and aggregate persistent fields of every dataset kind it already reads
(FireDAC, BDE, memory tables) into the schema-7 cells; `repo write-dfm` writes them back as persistent fields (class
from FIELD_AS_TYPE, FieldKind from FIELD_KIND, lookup properties, FIELD_PROPS lines). On a schema-6 file the new cells
are skipped with one warning. The DFM -> repository menu item the owner asked for (R3, A1) is FR2-MENU's.

## 6. Out of slice 2

Writing to existing grid columns (Q161-4 default A: add only); view-level event code; event variants; the OTA path that
applies a plan to a form open in the IDE (lane TTOTA).
