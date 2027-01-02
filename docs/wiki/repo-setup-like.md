# Set up a dataset and its grid like another one (`repo setup-like`)

One form is finished: its dataset has captions, formats, checks, calculated fields and a grid with the columns in the right
order. The next form shows the same table with another `WHERE`. Since 2.14 one command sets up the second dataset and its grid
like the first one. It shows one plan; nothing is written without `--apply` or `--select`, and `--undo` takes the run back.

```
drag-lint repo setup-like --from OrderList.dfm --dataset qOrders --to OrderPick.dfm --to-dataset qPick
table  ORDERS
match  table ORDERS: qOrders as its form states, qPick as its form states
like   OrderList.dfm qOrders, grid tvOrders
set up OrderPick.dfm qPick, grid tvPick
direction repo-to-dfm, 21 changes, 0 blocked, 0 unchecked
[1] insert OrderPick.dfm qPickORDER_ID:  -> TIntegerField; DisplayLabel = 'Order no.'; FieldName = 'ORDER_ID'
...
[11] insert OrderPick.dfm tvPickQTY:  -> TcxGridDBColumn QTY
  note: caption 'Pieces', width 50
  needs change 3
...
[20] insert OrderPick.dfm qPick OnCalcFields:  -> qPickCalcFields
# plan 1902d7261716b74d
dry run: nothing written (add --apply, or --select <file> with the # plan line and the ids, to write)
```

Source and target can be on the same form. No repository is needed and none is changed.

`--list --to OrderList.dfm` names the datasets of a form and the grids that show them.

## What the match rests on

The line `match` says why the two datasets belong together. There are three cases:

| match | when | changes |
|---|---|---|
| the table, as the forms state | the SQL or the `TableName` of both datasets names one table | checked as usual |
| the table, as named with `--table` | a dataset names no table, such as a `TFDMemTable` that the program fills: you say which table its rows come from | checked as usual |
| field names only | neither dataset names a table | none is checked: choose with `--select` |

```
drag-lint repo setup-like --from PartList.dfm --dataset memParts --to PartPick.dfm --to-dataset memPick --table memParts=PARTS --table memPick=PARTS
match  table PARTS: memParts as named with --table, memPick as named with --table
```

Give `--table` once for each dataset that names no table. A table that the form states cannot be replaced. When only one of the two
datasets names a table, the run is refused and the message shows the `--table` that is missing: drag-lint does not guess, and it does not
follow code that fills a `TFDMemTable` at run time.

With field names only the line gives the count, `field names only: 39 of the 57 fields of memParts are in memPick, which has 122`, and names
fields of another class and other datasets that fit as well. Without `--to-dataset` the dataset of the target form with the most common
names is taken when it has at least half of them; when two fit equally well the run is refused and names both.

## What is taken over

| part | what the target gets |
|---|---|
| fields | the persistent fields of the source, in its order, with class, caption, formats, alignment, width, `Visible` and lookup |
| fields it has already | the values the source states; what only the target states stays, and a warning names it |
| grid columns | the columns of the source grid in its order, with caption, width and editor |
| code of fields | `OnValidate`, `OnGetText`, `OnChange`, ... under names of the target |
| calculated fields | `OnCalcFields`, each field computed before another one reads it |
| code of the grid | `OnCustomDrawCell` and the other column and view events drag-lint can read |
| order | columns the target has already are moved to the order of the source; fields only when you choose that change, because code can count them (`Fields[0]`) |

Component names follow the target: `qOrdersQTY` becomes `qPickQTY`, also inside the code. Since 2.19 the grid view and its columns
do so too: a column belongs to the one that shows the same field, so `tvOrdersQTY.Index` becomes `tvPickQTY.Index`. `Self.`, a cast to the
form class or the variable of the form may stand in front; `frmOrders.tvOrdersQTY` becomes `Self.tvPickQTY`. Strings, comments and local
variables are not touched. Each handler is a generated region
(`{$REGION 'DLFR ...'}`), as `repo write-dfm` and `repo sync-events` write it. A second run has nothing to do.

A dataset without persistent fields gets its first ones here. From then on it has only persistent fields at run time: a column of
its SQL that gets none is gone for code and controls. The plan warns about it.

Code with a `with` statement is taken over when the `with` opens the field of the event as a class of `Data.DB`
(`with Sender as TFloatField do`): the names inside are known then. Code with another `with` stays where it is, with a warning.

## Blocked and refused

A **blocked** change stands in the plan with its reason and is not written; the others are.

* The SQL of the target does not return the field. The calculated fields and grid columns that need it are blocked with it.
* A new column has an editor that no item of the form uses yet, such as `TcxSpinEditProperties`. The column is made without it; put the editor
  on one item in the designer first. Each setting of the editor is a change of its own, in this run and in the next one (2.20).
* A handler in the target was written by hand, or a generated one was edited. It stays.
* A lookup names a dataset the target form does not have.
* The code of a grid event names a column without a counterpart, because no column of the target shows its field, or because several do
  and none has the same name: `the code uses tvOrdersQTY, which has no counterpart here: QTY is shown by colOne and colTwo`.
* The code of a grid event names another component, method or constant of the source form that the target does not have.

A change is **unchecked**, with the names in its note, when drag-lint cannot say that the code compiles in the target:
`not checked, declared in neither form: clInfoBk (Vcl.Graphics)`. So is code with a member
of a helper whose unit the target does not use: `Text[1].IsDigit` needs `System.Character`. A name is known when

* the unit of the target uses it already, or
* both forms have the same ancestor class and the target unit uses every unit the source unit uses, or
* an index shows that a unit the target uses declares it: the library index of the configuration or of `--library-db <file>`, and with
  `--project` the index of the project.

A new calculated field is unchecked when the `OnCalcFields` that computes it is blocked or unchecked: the field would stay empty. Its note
names that change, and what needs the field is unchecked too.

Add the missing unit to the target and run the command again, or choose the change with `--select`.

The command is **refused** (exit code 1, nothing written) when it is not clear what is meant:

* the two datasets are on different tables or on several tables, or only one of them names its table;
* neither names a table and they have no field name in common, or two datasets of the target form fit equally well;
* two grids show the dataset: name one with `--view` or `--to-view`, or leave the grid out with `--view none`;
* the grids are of different kinds;
* the target form or dataset is inherited, or the form file is binary;
* the source has no persistent fields.

## Choose changes

Write the `# plan` line and the ids to a file and give `--select <file>`. A change that `needs` another one is refused without it.
When a form or a unit changed since the dry run, the ids are refused.

## Text fields and the character set

FireDAC reads a `CHAR` or `VARCHAR` column as `TStringField` or `TWideStringField`, and which one it is depends on the character
set of the connection ([[repo-write-dfm]]). A form with the other class stops with `Type mismatch for field` when the dataset
opens. Since 2.16 the character set of the target connection is taken from

1. `--charset <name|none>`, else
2. the `CharacterSet` line of the `TFDConnection`, in the form or in a data module, also one in another folder.

```
drag-lint repo setup-like --from OrderList.dfm --dataset qOrders --to OrderPick.dfm --to-dataset qPick --repo app.dlrepo --charset UTF8
[6] insert OrderPick.dfm qPickNOTE:  -> TWideStringField; DisplayLabel = 'Remark'; Size = 60; FieldName = 'NOTE'
warning: qPickNOTE is a TWideStringField where the source has a TStringField: the connection has the character set UTF8
```

With a connection in `UTF8` or without a character set the one of the column counts too, and only a repository filled from the
database or its script knows it: give `--repo` or `--project`. When it is not known, the new field gets the class of the source and
a warning says so.

## In RAD Studio
Open the form to set up and choose **drag-lint > Field Repository > Set Up Dataset and Grid Like Another One...**. Choose the
finished dataset and its grid, on this form or with **Browse...** on another one, and the dataset to set up; a dataset you
selected in the designer is chosen already. **Table** beside each dataset shows the table its form states; where it is empty you can type
it. The list of changes starts with the match. **Show Plan...** lists the changes; only the checked ones are written, and the form is
loaded again. **Character set** is for a connection whose character set the forms do not state. **Undo Last Run** in the same dialog takes the last run on this form back. Both forms must be saved.

## Take it back

```
drag-lint repo setup-like --undo --to OrderPick.dfm
```

The form and its unit get the bytes they had before the last run. When one of them was changed since, nothing is written and the
message names it. The file `OrderPick.dfm.setup-like-undo.json` beside the form belongs to this; the backups stay. `--dry-run` makes all the checks and names the files.

In a copied or moved folder the files beside `--to` are taken back, and a line says where the undo file was written (2.20). The folder
needs the form, its unit, their backups and the undo file. Nothing is written in the first folder. When the undo file belongs to a form of
another name, or names a file outside of the first folder, the whole undo is refused.

## With a repository

`--repo <file>` or `--project <project file>` adds what a form does not say, for example the code of a generated handler and
facts of the table. Captions, formats and visibility always come from the source form.

## Limits

* Bands of a banded view and groups of a layout view are taken over with new columns; columns the target has already keep their
  places there. In a `TDBGrid` too.
* Properties of a column that drag-lint does not read (`Styles`, `Options`, `SortOrder`, ...) are named in a warning, not written.
* The files are read from disk: save the forms first.

Related: [[repo-write-dfm]], [[repo-sync-events]], [[field-repository-forms]].

Exit code 0: done, a dry run included. 1: refused, or a file could not be read or written. 2: a wrong command line or selection.
