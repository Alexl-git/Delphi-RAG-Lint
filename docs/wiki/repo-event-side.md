# Which side runs a stored field event (`repo event-side`)

The field repository stores event code: `OnValidate`, `OnGetText`, `OnSetText`, `OnChange`, the calculation of a field,
dataset and grid events. Some of it belongs in the client form only, some has to hold on the server too. Since 2.9 every
stored event has a side: `client`, `server` or `both`. Any event may run on the server: it can be an application server with
functions of its own, not only a place that passes data on.

```
drag-lint repo event-side --list --repo App.dlrepo
DEMO_ORDER.QTY.OnGetText = client (derived: display, grid and editor events run in the client)
DEMO_ORDER.QTY.OnValidate = both (derived: events that calculate or check run on both sides); warning: the code uses ShowMessage
DEMO_ORDER.TOTAL.OnCalcFields = both (derived: events that calculate or check run on both sides)
DEMO_ORDER.BeforePost = both (derived: dataset events run on both sides); fields: QTY, CODE
4 events: 1 client, 0 server, 3 both (0 set by hand); 1 with a warning
```

`--table <T>` keeps one table, `--json` prints one document with `events` and `counts`.

## The rule

1. Events of a field that calculate or check run on both sides: `OnValidate`, `OnChange` and a calculation body (listed as
   `OnCalcFields`).
2. Dataset events run on both sides, they can hold rules: `Before...` and `After...` of open, close, insert, edit, post, cancel,
   delete, scroll and refresh, `OnNewRecord`, `OnFilterRecord`, `OnUpdateRecord`. Such an event belongs to the table: the name
   has no field (`DEMO_ORDER.BeforePost`), and the line lists the fields the code touches. For a dataset without one table it is
   `@OrderForm.Query1.BeforePost`, with the reason. The error events (`OnPostError`, ...) run in the client.
3. Display events (`OnGetText`, `OnSetText`) and every grid, layout and editor event run in the client.
4. An event the rule does not know runs in the client.

The rule suggests; it refuses nothing. `server` alone is a choice only you can make.

## The warning

Code with the side `server` or `both` gets a warning when it uses a user interface name. The first such name is shown. The side
stays as it is: change the code (raise an exception instead of a message box), or set the event to `client`.

The names are in `rules\event-side-ui-names.json` beside the program: message boxes, `Screen`, `Application`, control and form
classes, `Tcx...`, `SetFocus`. Add your own there. A name counts when it stands alone or behind its unit
(`Vcl.Dialogs.ShowMessage`). It does not count in a string, a comment or a `{{FIELD}}` macro, as a member of something else
(`Log.ShowMessage`), or when the code declares it itself.

The stored code alone does not say that `edtQty` is an edit control of the form, or that your own routine `AskUser` opens a
dialog. Name the form the code comes from and the list finds both:

```
drag-lint repo event-side --list --dfm OrderForm.dfm --project Client.dproj --repo App.dlrepo
DEMO_ORDER.QTY.OnValidate = both (derived: events that calculate or check run on both sides); warning: the code uses AskUser, which uses ShowMessage
```

Routines of the form's unit are followed, with the index of `--project` also those of other units. [[repo-sync-events]] gives
the same warnings for its source form. A call through an object (`Tools.Ask`) is not followed. A name in a branch of
`{$IFDEF}` counts whatever the define is.

## Threads on the server

A server can run the same handler in several threads at once. Code for the server must keep no state between calls: no variable
of a unit, no counter in a shared object. Take what you need from the record and keep it in local variables. `repo update-orm
--field-events on --db <index>` names a variable of a unit in such code; `repo event-side` does not look for one.

The sides decide what the generated server units get: see "Stored field events in the units" in [[field-repository]].

An event marked `client` does not run when server code assigns the field. If the rule has to hold there, set it to `both`.

`repo sync-events --server-project` lists such code ([[repo-sync-events]]).

## Set a side by hand

Every event can be set to any side.

```
drag-lint repo event-side --set DEMO_ORDER.QTY.OnValidate=server --repo App.dlrepo
drag-lint repo event-side --set DEMO_ORDER.QTY.OnValidate=derived --repo App.dlrepo
```

`--set` writes at once and can be given more than once; either all of them are written or none. A side set by hand is shown
as `(set)` and the rule never overwrites it, also when the fields are read or generated again. `derived` goes back to the rule. In the name, the last two parts are the field and
the event, so a dataset home works too: `@frmDemo.memOrder.QTY.OnValidate`. For an event of the
dataset give table and event: `DEMO_ORDER.BeforePost=client`. For an event of a grid view give form, view and
event. When the same event of a field is stored for several layouts, all of them are set.

## The stored rows

The sides are rows of the table `DL_EVENT_SIDES` ([[field-repository-schema]], schema 13). `repo migrate --apply` creates the
table and stores the side of every event; the plan says `derive the side of N events`. The event code itself does not change.

A stored `derived` side can be older than the event. drag-lint never relies on it: every verb applies the rule again, and only
a side set by hand wins. The warning is never stored. The rows are there for other readers of the file. To bring them up to date:

```
drag-lint repo event-side --derive --repo App.dlrepo
drag-lint repo event-side --derive --apply --repo App.dlrepo
```

Without `--apply` it only prints the changes: `+` new, `~` another side or reason than the rule gives, `-` an event that has no code any more.

## Where else it shows

* `repo describe --table <T>` prints one `EVENT` line per event, with side, source, reason and warning. With `--json` give
  `--event-sides`: the document then has the list `event_sides`. Without the flag it keeps the shape other programs rely on.
* `repo info` prints the number of events per side (`eventSides` with `--json`).

If the list of names is missing or damaged, `repo event-side` stops with exit code 1. The other verbs show that as the warning of
every event marked `server` or `both`.

A repository below schema 13 can be listed. `--set` and `--derive --apply` stop with exit code 1 and name `repo migrate --apply`.
Exit code 2: a wrong command line, an unknown side, or an event that has no stored code.
