# ask: lands-where

**Where does this field's value end up?** From an ORM property or a form control, across the process boundary to the database column, the server code that writes and reads it, and the triggers that touch it. One of the diagram questions of the `ask` verb -- see [Diagrams and Charts](Diagrams-and-Charts) for the model, the bundle and click-to-source.

## Asking it

Answered in-process by the engine (`drag-lint ask`) (see [Charts and the IDE](Charts-and-the-IDE)).

From RAD Studio: *drag-lint > Reports > Where this field lands in the database...* -- put the caret on the selection first (see [IDE Menu Reference](IDE-Menu-Reference#reports)).

```
drag-lint ask --question lands-where --target <selection> --db <client.sqlite> --server-db <server.sqlite> --sql-db <sql-index.sqlite>
```

From a terminal:

```
drag-lint ask lands-where --target <selection> --db <CLIENT index> --server-db <SERVER index> --sql-db <SQL-script index>
```

## One program, one index (2.11)

A program that talks to the database itself needs only its own index:

```
drag-lint ask lands-where --target frmOrders.edtStreet --db <index>
```

The answer then lists the places **in this program** that write and read the column: the SQL statements in the code and in the
form file, and the datasets whose changed rows go to the table by `Post` or `ApplyUpdates`. Statements that name the table
without the column are counted, not shown. Give `--sql-db` too and the column is checked against the SQL scripts and the
triggers are listed; without it the answer says `not checked`. The same is said for a table that no script declares.

## A server without TDataService classes (2.11)

With the three indexes the server part comes from the class `TDataService_<TABLE>_SERVER`. A server that has no such class is
read by its SQL texts instead, together with its client: the statements that write and read the column, with their routine and
line. The chart says so, and says what is missing: how a change gets from the client to these statements is not shown. For a
form control [`round-trip`](round-trip-data-flow) shows that way.

A server index with no SQL text and no server class at all gets a note before the result: `this index looks like no server program`.
Most likely `--server-db` names another program.

A dataset that `round-trip` can follow is followed here too, also with three indexes: one in a private field of the form, one
that is filled over the pipe, one whose table is named by a constant.

## You select

Any one of:

* an ORM class property -- `uCAUSFAIL.TmcCAUSFAIL.REASON`;
* the matching interface property -- `iCAUSFAIL.ImcCAUSFAIL.REASON`;
* a backing field -- `<Unit>.<Class>.f<FIELD>`;
* a form control -- `<Form>.<Control>`, which first resolves through the same chain as [`feeds-from`](ask-feeds-from).

## The chart shows

ORM property -> `TABLE.COLUMN` (anchored to its declaration in the SQL scripts, when they are given) -> the server DataService rows that WRITE and READ it (anchored: the `INSERT` / `UPDATE` column list, the `SELECT` alias, and `Obj.<PROP>` member accesses) -> the triggers whose bodies use `NEW.<COL>` / `OLD.<COL>`; plus the client form bindings whose data-source chain resolves to that table.

## Read it carefully

* **The property-to-column hop is a naming convention.** `Tmc<T>.PROP` = `T.PROP` is graded `[inferred]`, with the measured count printed: 1,991 of 1,997 table-class properties on a large client project follow it.
* **Column states.** A column is shown as one of: `column` (declared in the current scripts), `older-script-only`, `quoted` (a quoted identifier -- see the engine note below), `server-sql` (used by the server's SQL but not declared in any script), or `not a column`.
* **Positional binds.** A `Params[i]` bind is visible only through the `Obj.<PROP>` access that feeds it.
* **The schema is script-derived**, as for [`consumers`](ask-consumers): the `MS*.SQL` migration scripts, newest script wins -- not the live database.
* **Known engine gap:** the SQL-script index currently drops QUOTED column identifiers (e.g. `"ACTION"`, `"TABLE"` -- exactly the reserved-word columns), so such columns may show as `quoted` rather than `column` until the engine fix lands.

## It stands on

For a client with a server: three indexes read together -- the CLIENT project index, the SERVER project index and the SQL-script index -- joined on qualified name, file and line (the cross-database identity contract in the [index schema](https://github.com/Alexl-git/Delphi-RAG-Lint/blob/main/docs/INDEX-SCHEMA.md)), plus DFM bindings and member accesses.
