# schema-value-not-in-check, schema-computed-column-written, schema-required-set-null (2.14)

Three rules for values that the database refuses. They compare what the code, the SQL and the forms store with the facts of the
project's field repository (`.dlrepo`). All three are **off by default** and silent without a repository.

```
drag-lint lint-all --db <project.sqlite> --project <App.dproj> --rule schema-value-not-in-check,schema-computed-column-written,schema-required-set-null
drag-lint lint <unit.pas> --db <project.sqlite> --rule schema-required-set-null
```

They judge only what the source states: a table and a column that are certain, and a literal value. Accept one line with a `dl:ok`
marker, or a table or column with a `DL_EXCEPTIONS` row of the repository.

## schema-value-not-in-check

A text or a number that the column does not allow:

* `FieldByName('STATE').AsString := 'X'`, a parameter of an `INSERT` or `UPDATE`, or the literal in the statement itself, in the
  code and in the form;
* the `Items` of a combo box, or of a combo box column of a grid, that is bound to the column. This part needs `lint-all`.

What is allowed comes from the CHECK of the domain, the CHECK of the table and, for a number column, the list of values in the
repository. A CHECK counts when it is nothing but a list: `VALUE IN ('A', 'B')`, or `VALUE = 'A' OR VALUE = 'B'`, also with
`OR VALUE IS NULL`. Upper and lower case count.

Silent for: ranges and other CHECKs; an empty text given to a field or parameter; named constants; items that code adds; a
combo box that is read-only or has an `OnValidate` or `OnSetText` handler; codes of a text column in the list of values.

## schema-computed-column-written

An `INSERT`, an `UPDATE` or a field assignment that sets a `COMPUTED BY` column. For a parameter the statement is reported once.

Silent for `DEFAULT`, memory tables, and fields that the unit makes writable with `ReadOnly := False`: these are filled for display.

## schema-required-set-null

`Clear`, `:= Null` or a `NULL` in SQL for a NOT NULL column.

* A field is reported only when the same routine then posts the dataset, and between the two neither names the field again nor
  hands the dataset to another routine.
* A parameter is reported only when the routine then runs the statement.

Silent for a column that a trigger, a sequence or a generator fills, a numeric primary key and a computed column; for a field
also when the column has a default (FireDAC leaves the empty field out of the `INSERT`), or when a `BeforePost` handler of the
unit names it. An `INSERT` that leaves the column out is the business of [schema-required-not-set](v154-schema-rules).

## Measured

Private copies of three project indexes (1381 files) with a repository of 147 tables and 2637 columns, 2026-12-30: **no finding**
of any of the three rules. That database has no computed column and no CHECK with a list of values, and in the three projects a
field is cleared once. So there is no figure for right and wrong, and the rules stay off.

To see whether columns and values are read correctly, the same projects ran against an artificial repository in which no value is
allowed: 32 places were reported, all in SQL, and column and value were right in all 32. This says nothing about how often a
finding is a real fault.