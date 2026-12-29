# SQL query, table and procedure rules: joins, keys, lists, hidden errors

Nine rules that read SQL in Pascal strings, in the form and in `.sql` files. They use the same texts as the
[SQL text rules](sql-text-rules) and need no database. Firebird is the main dialect.

| rule | default | severity | reports |
|---|---|---|---|
| `sql-join-without-condition` | ON | warning | `from PART A, LOT B where A.AGE > 1` |
| `sql-table-without-primary-key` | ON | hint | `create table T (A integer)` |
| `sql-hidden-exception` | ON | warning | `when any do begin end` |
| `sql-unused-variable` | ON | hint | `declare variable X integer;` and no other mention of `X` |
| `sql-foreign-key-missing` | OFF | hint | a column that refers to another table and has no `FOREIGN KEY` |
| `sql-date-primary-key` | OFF | hint | `create table T (AT_TIME timestamp primary key)` |
| `sql-cursor-not-closed` | OFF | hint | `open C;` with no `close C;` |
| `sql-list-in-column` | OFF | hint | `TAGS like '%,' \|\| :TAG \|\| ',%'`, a text column `TAG_IDS` |
| `sql-random-order` | OFF | hint | `order by rand()` |

```
drag-lint lint <script.sql>
drag-lint lint <unit.pas> --rule sql-join-without-condition
drag-lint lint-all --db <project.sqlite> --enable sql-foreign-key-missing,sql-date-primary-key
```

A part of the text that the program computes is unknown. What it touches is not reported. There is no automatic fix: each
one changes the result of a query or the tables of a database.

## sql-join-without-condition

Two tables in one `FROM` with nothing that joins them give every row of one with every row of the other. The rule follows the
conditions of `WHERE` and `ON` from table to table and reports a table that no chain reaches. `JOIN .. ON` is checked as well:
`PART P join LOT L on P.AGE > 5` joins nothing.

Silent: `CROSS JOIN`, which says it on purpose; `NATURAL JOIN` and `USING`; a condition with a column name that has no table in
front, because it could belong to either; a table that `=` with a value or `IN` cuts down to a few rows; a subquery, a `WITH`
query, a selectable procedure and `RDB$DATABASE` in the `FROM`; a query in a form or at the end of a text that the program may
still add a `WHERE` to.

## sql-table-without-primary-key

A row without a key cannot be updated or deleted alone, and can be stored twice. Keys are collected first from all scripts
together, because the tables are often created in one script and the keys added in another: `lint <script.sql>` reads the `.sql`
files in the same folder for that, `lint-all` all scripts of the project. `lint-all` also knows the keys in the project's field
repository. While another program holds one of the scripts, this rule and `sql-foreign-key-missing` say nothing (2.12): the key can
stand in the script that was not read. The run names that script.

Silent: a `UNIQUE` constraint or unique index; a temporary or external table; `CREATE TABLE IF NOT EXISTS`, which SQLite programs
use and where every row has a number of its own.

## sql-foreign-key-missing (OFF)

Without the constraint the database accepts a value that does not exist in the other table. A column is reported when its type
is the type of the other table's key, and either

* a column of the same name, ending in `ID`, has a `FOREIGN KEY` to that table in some other table, or
* it is named after the table: `PART_ID` for the key `ID` of `PART` or `PARTS`.

It goes by names and has met only two real columns so far, so it is OFF.

Silent: more than one table fits; scripts that use no `FOREIGN KEY` at all; a foreign key the field repository knows.

## sql-date-primary-key (OFF)

Two rows of the same moment collide, and the fractions of a second make a row hard to find again. The type of a domain counts.
Only a key of one column is reported. A `DATE` key is fine where one row per day is meant, so it is silent in a table named like
`HOLIDAYS`, `CALENDAR` or `.._DAYS`.

## sql-hidden-exception

`WHEN ANY DO` with an empty handler undoes the work of its block and says nothing. Also reported: a handler that only leaves the
block (`exit`, `suspend`, `leave`). Silent: a handler that raises, logs, or sets a variable; `WHEN SQLCODE ..` and other named
errors; a handler with a comment in it, which shows it is on purpose.

## sql-unused-variable

Nothing in the procedure names the variable. A column of the same name counts as a use, so a few unused ones are missed. A body
with a computed part or with procedures of its own is left alone.

## sql-cursor-not-closed (OFF)

A cursor that is opened by hand stays open to the end of the procedure, and a second `OPEN` fails. `FOR SELECT` closes its own.

## sql-list-in-column (OFF)

A column that holds `1,5,12` cannot have a foreign key, and a search in it reads every row. The rule reports the search for one
item between separators and a text column named `.._IDS`, `.._LIST` or `.._CSV`. The name alone can mislead, so it is OFF.

## sql-random-order (OFF)

`ORDER BY RAND()` gives each row a random value and sorts them all. It is harmless on a small table and the rule cannot see the
size, so it is OFF.

## Measured

2026-12-20, on copies of the project indexes and of 65 SQL scripts, nearly all for Firebird. Some scripts are older
copies of others, so the 67 tables are 16 different ones, the 17 columns two and the 9 variables one.

| corpus | hits | right |
|---|---|---|
| database client, database server, data loader | 0 | |
| drag-lint sources | 0 | |
| scripts: `sql-table-without-primary-key` | 67 | 67 |
| scripts: `sql-foreign-key-missing` | 17 | 17 |
| scripts: `sql-unused-variable` | 9 | 9 |
| scripts: the other six | 0 | |

The rules without real hits were also run on copies of the scripts with a defect put into each place:

| defect put in | places | reported |
|---|---|---|
| a join condition replaced by one that joins nothing | 12 | 12 |
| an empty `WHEN ANY DO` at the end of a body | 677 | 668 |
| an unused variable after each declared one | 18 | 18 |
| every primary key taken out | 325 tables | 314 |

Not tried on real code: `sql-cursor-not-closed`, `sql-date-primary-key`, `sql-list-in-column` and `sql-random-order`. No script
here uses a cursor by hand or a date as a key; these four are covered by test files only,
so they are OFF.
