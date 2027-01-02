# Field events of one form in every form and server module (`repo sync-events`)

You wrote `OnValidate`, `OnGetText` and `OnCalcFields` for the fields of one form. The same fields are on five other forms and
in a data module of the server. Since 2.9 one command takes the event code of the first form into the field repository and
writes it to all the others. It shows the plan first; nothing is written without `--apply` or `--select`.

```
drag-lint repo sync-events --from OrderForm.dfm --to OrderList.dfm;OrderPick.dfm --to-server ServerDm.dfm --repo App.dlrepo
source OrderForm.dfm: 4 events: 2 client, 0 server, 2 both (0 set by hand)
target client OrderList.dfm
target client OrderPick.dfm
target server ServerDm.dfm
direction repo-to-dfm, 13 changes, 0 blocked, 0 unchecked
[1] insert DL_FIELDS_INFO DEMO_ORDER|QTY:  -> FIELD_KIND=1; ...; ONVALIDATE_BODY=if {{QTY}}.AsInteger < 0 then ...
  DEMO_ORDER.QTY.OnValidate = both (derived: events that calculate or check run on both sides)
...
[12] insert ServerDm.dfm Query1QTY OnValidate:  -> Query1QTYValidate
  DEMO_ORDER.QTY.OnValidate = both (derived: events that calculate or check run on both sides)
  needs change 1
# plan 588dc9c6e1cad6ea
dry run: nothing written (add --apply, or --select <file> with the # plan line and the ids, to write)
```

**From one query to another of the same form (2.13.1).** `--dataset` names the dataset the events are read from. Then the source
form can be a target too: its other datasets on the same table get the events, the named one stays as it is.

```
drag-lint repo sync-events --from OrderForm.dfm --dataset Query1 --to OrderForm.dfm --repo App.dlrepo
```

Without `--dataset` the source form among the targets is a usage error (exit 2), and so is a dataset the form does not have.

## From the repository into a form (2.16)

The code can be in the repository already, from another form or from an earlier run. Then no source form is needed:

```
drag-lint repo sync-events --from-repository --to OrderPick.dfm --dataset Query1 --project App.dproj
source repository: 4 events: 2 client, 0 server, 2 both (0 set by hand)
target client OrderPick.dfm
direction repo-to-dfm, 4 changes, 0 blocked, 0 unchecked
...
```

One run gives the form everything an event needs: the line in the DFM, the declaration, the method and its code. A second run has
no change and writes no byte. When the code in the repository changed, only that region is a change. A handler you wrote yourself is
named and stays.

* `--dataset` names the dataset of the form that gets the events; without it every dataset does.
* Events of the dataset itself (`BeforePost`, ...) are not written this way. Use `--from` for them.
* The form is a client form unless you name it with `--to-server`. A warning names the events that only the other side gets.
* Nobody knows which form the code came from. With `--project` and an index the names in the code are looked up: a control of another
  form, or a routine of a unit this form does not use, makes the change unchecked and is named. Without an index a warning says that
  the names are not checked. A form that inherits from another one is not checked either.

**In RAD Studio:** select the dataset and choose **drag-lint > Field Repository > Write Field Events into Dataset...**. The list shows
the changes, **OK** writes them and loads the form again. **Undo Field Events of This Form** in the same menu takes the last run back.
The form must be saved.

## Take a run back (2.16)

```
drag-lint repo sync-events --undo --to OrderPick.dfm --repo App.dlrepo
```

The form and its unit get the bytes they had before the last run that wrote them, with `--from` or `--from-repository`. When you changed
one of them since, nothing is written and the message names it. What went into the repository stays there. The file
`OrderPick.dfm.sync-events-undo.json` beside the form belongs to this; the backups stay. With several forms all are checked before the first
is written. In a copied or moved folder the files beside `--to` are taken back, and nothing is written in the first folder (2.20).

## What goes where

The side of an event decides ([[repo-event-side]]):

| target | gets the events with side |
|---|---|
| client (`--to`) | `client` and `both` |
| server (`--to-server`, or a unit of `--server-project`) | `server` and `both` |

Every event can go to the server, also a display event, when you set it so with
`repo event-side --set DEMO_ORDER.CODE.OnGetText=both`. A side can be set once the code is in the repository: run
`sync-events` for the repository rows first (`--select` with their ids), or `repo read-dfm`.

Only events the source form has are synced. Other events the repository holds for the same field stay where they are.

In a target drag-lint
* adds a handler where the field has none: the event line in the DFM, the declaration, and the method with the stored code in a
  generated region (`{$REGION 'DLFR ...'}`), as `repo write-dfm` does;
* adds `OnCalcFields` to a dataset that has none, with one block per calculated field;
* brings the generated region of a handler up to date when the code in the source changed, as `repo gen-handlers` does;
* offers the events of the dataset itself (`BeforePost`, `OnNewRecord`, ...), see below.

A second run after `--apply` has no changes, apart from the dataset events you did not choose.

## Events of the dataset: BeforePost, OnNewRecord, OnFilterRecord ...

Much of the checking and calculating code of a form is in the events of the dataset. They belong to the table, not to a field:
the repository keeps the handler, its side and the fields it touches ([[field-repository-schema]], `DL_DATASET_EVENTS`). A
target dataset on the same table is offered the handler, but the change is never checked, in a new handler and in a generated
region alike: what one form does before a post is not always right for the next one. Choose with `--select`.

```
[14] insert SecondForm.dfm Query1 BeforePost:  -> Query1BeforePost
  (unchecked)
  DEMO_ORDER.BeforePost = both (derived: dataset events run on both sides); fields: QTY
```

* A handler you wrote yourself in the target stays, and the row is BLOCKED.
* Two datasets of the source form on one table with different code for the event: both are listed, none is checked. Choose one.
* A dataset without a table, or a query over several tables: the event is kept under the name of the dataset
  (`@OrderForm.Query1`) with the reason. A target gets it only when it is clear which dataset is meant: source and target have
  exactly one dataset that reads the same tables, or, without a table, one of the same name with the same fields. Else a warning
  says that the events stay in the repository.
* A field the code names by text (`Query1.FieldByName('REMARK')`) and that has no field component stays by name, on the
  `DataSet` parameter.
* An `OnCalcFields` handler that cannot be split into its fields, for example because it leaves with `Exit`, is kept and written
  whole. One that can be split goes field by field, as before.
* `OnUpdateRecord` is not kept: its parameters depend on the dataset class.

## What is never touched

* A handler you wrote yourself. It is listed as BLOCKED and stays as it is; an empty handler (`begin end`) takes the code.
* A generated region somebody edited, an event the unit assigns in code (`Query1QTY.OnValidate := ...`), the `OnCalcFields` of an
  inherited dataset (its ancestor may have one), a dataset without persistent fields. All are listed as BLOCKED with the reason.
* A handler whose event no longer belongs to that side: it stays, and a warning names it. Nothing is ever removed.
* Every other byte of the form. A binary DFM stays binary.

The other changes of the plan are still written. Per target all its files are written or none, each with a backup beside it
(`.before-write-dfm-<date>-<time>`). When one target cannot be written, the others are, and the exit code is 1.

A change is unchecked when the code names something only the source form has, for example a field of its class or a control: it
would not compile in the target. The plan names it. With `--project` it also names a routine of another unit that the target does not use. The uses clause
of the target is not changed.

## Warnings for server code

Code for the server is checked for user interface names ([[repo-event-side]]). `sync-events` knows the source form, so it also
finds
* a control of the form by its name: `the code uses the component edtQty (TEdit) of OrderForm`;
* a routine of your own that opens a dialog, directly or through other routines: `the code uses AskUser, which uses ShowMessage`.
  Routines of other units are followed with the index of the source project: `--project Client.dproj`. Only a unit that the
  calling unit names in its code counts.

`repo event-side --list --dfm OrderForm.dfm [--project Client.dproj]` gives the same warnings without a sync. A warning does not
stop a change. A call through an object (`Tools.Ask`) is not followed.

## Server code that skips the rule

With `--server-project Server.dproj` the run reads the index of that project (`_D-RAG\Server.sqlite` beside it) and lists every
place that sets a field whose `OnValidate` or `OnChange` is marked `client`:

```
rule does not run: Import.pas:120: Query1.FieldByName('QTY') sets DEMO_ORDER.QTY, OnValidate runs in the client only
```

It finds `FieldByName('X').As... :=`, a persistent field, and a property of an ORM class named after the table (`TDEMO_ORDER`,
`TmcDEMO_ORDER`). The table of a dataset is read from its form; when it is not known, for example a query passed as a
parameter, the line says so. Other events do not run when code sets a field, so they are not listed. This is a report: it
changes nothing and does not change the exit code. Set the event to `both`, or check the value in the server code.

## Many targets

```
# targets.txt; paths are relative to this file
server-project Server\Server.dproj
client Client\OrderList.dfm
client Client\OrderPick.dfm
server Server\ServerDm.dfm
```

`--targets targets.txt` can be used with `--to` and `--to-server`.

## Choose changes

Write the `# plan` line and the ids to a file and give `--select <file>`. When a form, a unit or the repository changed since the
dry run, the ids are refused (exit code 1). A change that `needs` another one is refused without it (exit code 2).

## Limits

* Events of grid views and layouts go into the repository only; `repo write-grid` writes them to a form.
* `repo write-dfm` and `repo gen-handlers` never add code of a dataset event to a form that has none.
* A dataset without a table (a memory table) belongs to its form: its field events go into the repository, not into other forms.
  A warning names it.
* A field of a join gets a new handler, but a handler that is there is not brought up to date.
* A unit with characters outside ASCII gets new handlers; the ones it has are not compared, and a warning says so.

Exit code 0: done, a dry run included. 1: no repository, a source that cannot be read, a plan that changed, or a target that was
not written. 2: a wrong command line or selection.