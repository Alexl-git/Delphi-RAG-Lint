# Data-module rules -- datamodule-too-large, datamodule-component-unused, datamodule-ui-unit-in-uses, dataset-shared-by-unrelated-forms

Since 1.67 (data-module tooling, slice D2). Project-wide rules: they run in `lint-all` (and `lint --project`), not
in a one-file `lint`. All four are **ON by default** (owner ruling 2026-12-02); the thresholds were tuned on the
Loader2025 and ORM3 client indexes. They read the same model as `datamodule report` -- nothing is re-parsed.

A data module is a .dfm whose root class descends from `TDataModule`. Every finding sits in the data module's
unit: at the class declaration, at a component's field declaration or at a uses entry, so a `dl:ok` marker goes
on that line.

| Rule | Severity | Fires on | Line |
|---|---|---|---|
| `datamodule-too-large` | info | more than 25 datasets, or more than 300 components (persistent fields included), or named by more than 60 units in code | the class declaration |
| `datamodule-component-unused` | hint | a dataset, data source, connection, transaction or update object that no code reference names, no .dfm binds and no string literal spells | the component's field |
| `datamodule-ui-unit-in-uses` | warning | the unit lists a UI unit (Forms, Dialogs, StdCtrls, ExtCtrls, ComCtrls, Buttons, Grids, DBGrids, DBCtrls, Mask, Menus -- bare, `Vcl.` or `FMX.`) or a project unit whose .dfm is a form; one finding per module | the first such uses entry |
| `dataset-shared-by-unrelated-forms` | hint | a dataset 3 or more forms use (a .dfm binding `DataSet = dmMain.qryX`, or code naming `dmMain.qryX`) where no one of those forms opens another | the dataset's field |

## datamodule-too-large

```pascal
type
  TdmFolderCheck = class(TDataModule)   // 103 datasets, 1712 components -> datamodule-too-large
```

One module every screen depends on: a change to it rebuilds and retests everything that names it. Split it by the
forms that use its datasets together -- `datamodule report <module>` lists, per dataset, the forms that bind it and
the units that call it; `ask datamodule-map --target <module>` draws the same. Thresholds (config `thresholds`):
`datamodule-too-large` (datasets, default 25), `datamodule-too-large-components` (default 300),
`datamodule-too-large-consumers` (units naming the module in code, default 60).

## datamodule-component-unused

```pascal
  TdmSmall = class(TDataModule)
    qryUsed: TFDQuery;      // opened in code
    qryUnused: TFDQuery;    // nothing names it -> datamodule-component-unused
```

Used means: any code reference carries the name (a homonym elsewhere counts too, so the rule errs on the silent
side), any .dfm property names it (`DataSet = qryUsed`, `UpdateObject = updCust`, `DataSet = dmMain.qryUsed` from
another .dfm), or a string literal spells it (`FindComponent('qryUsed')`). `with dmMain do qryX.Open` names qryX, so
it is seen. Not seen: a name built at run time (`FindComponent('tby' + Table)`) or iteration over `Components[]` --
review those with a `dl:ok` on the field line. Hint severity: the owner's rule for a count above 100 on Loader2025.

## datamodule-ui-unit-in-uses

```pascal
unit DmSmall;
uses
  System.Classes, Data.DB, FireDAC.Comp.Client,
  Vcl.Dialogs;              // -> datamodule-ui-unit-in-uses: the data layer depends on the UI
```

`Controls`, `Graphics` and `ImgList` are not on the list, and a module that holds no data component at all (styles,
image lists, print dialogs -- a UI resource module such as ORM3's dmStyles) is not reported: UI is its job. One place, one finding: a form unit whose global variable `datamodule-form-global` already reports for this
module is left to that rule while it is on (`--disable datamodule-form-global` hands the place back).

## dataset-shared-by-unrelated-forms

```
FrmA.dfm  dsOrders.DataSet = dmMain.qryOrders
FrmB.dfm  dsOrders.DataSet = dmMain.qryOrders      -> qryOrders: 3 forms, none opens another
FrmC.pas  dmMain.qryOrders.Open
```

Forms that share one dataset share its cursor, its filter, its open / closed state: one form's `Filter := ...`
changes what the other shows. A form another of the same forms opens (its code names that form's global variable
or class -- a master opening its detail dialog) shares on purpose and is left out. Threshold (config `thresholds`):
`dataset-shared-by-unrelated-forms` (default 3).

## datamodule-form-global (1.42, ON since 1.52) -- reviewed in 1.67

The message now also counts the module's own .dfm properties that name a component of that form
(`Its .dfm also binds 301 component(s) of frmLoader2019_Main (qryX.Connection = frmLoader2019_Main.IBD, ...)`),
and the finding carries the form variable's declaration as its related location.

## Measured (1.67, DB copies)

| Rule | Loader2025 (75 data modules, 28.6k lines) | ORM3 client (2 data modules, 114.6k lines) | precision, 12-finding sample (seed 167) |
|---|---|---|---|
| datamodule-too-large | 1 (dmFolderCheck: 103 datasets, 1711 components) | 0 | 1/1 |
| datamodule-component-unused | 217 (7.6 per 1,000 lines; 134 carry the author's ZZZ marker) | 0 | 12/12 |
| datamodule-ui-unit-in-uses | 75 (Vcl.Forms; every module calls Application.ProcessMessages / HandleException) | 0 (dmStyles is a UI resource module) | 12/12 |
| dataset-shared-by-unrelated-forms | 0 (one form in the project) | 0 (its data modules hold no shared dataset) | fixture only |
| datamodule-form-global | 75 (unchanged; the message now names the .dfm bindings) | 0 | -- |

Cost: about 1 s on Loader2025 over the lint-all baseline; the four rules share one model of all modules.