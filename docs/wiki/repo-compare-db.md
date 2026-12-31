# Compare the structure of two Firebird databases

```
drag-lint repo compare-db --connection "<first database>" --other-connection "<second database>" [--skip <kind>[,...]] [--json]
```

Two databases should have the same structure: the one of the developer and the one of the customer, the one before an
update script and the one after it. `repo compare-db` reads both and lists what is not the same.

It only reads, in read-only transactions, and it needs no field repository. It writes **no script** that would make one
database like the other: what to do with a difference is your decision.

## What is compared

| Kind | Compared |
|---|---|
| `tables` | name, ordinary / external / temporary, order of the columns both have |
| `columns` | type with length, scale, character set and collation, or the domain; NOT NULL; own default; COMPUTED BY; identity |
| `domains` | type, NOT NULL, default, CHECK |
| `keys` | PRIMARY KEY, UNIQUE, FOREIGN KEY with ON UPDATE / ON DELETE, CHECK; the index a key was given by name |
| `indexes` | columns in their order, expression, UNIQUE, DESCENDING, INACTIVE |
| `sequences` | start and increment, not the present value |
| `views` | columns and SELECT |
| `procedures`, `functions`, `packages` | parameters with their types, source text, external engine and entry point |
| `triggers` | table, event, position, inactive, source text |
| `exceptions` | message |

Not compared: rows, rights and roles, comments, statistics, and the settings of the database (character set, page size).

## Exit codes

| Code | Meaning |
|---|---|
| 0 | every kind that was not skipped is the same |
| 1 | differences |
| 2 | could not compare: a database does not answer, both connections name the same one, neither has a table, or a procedure or trigger has no source text in the database |

2 wins over 1. A build script tests for 0 and nothing else. `--skip` leaves kinds out, and the last line names them.

## Example

```
repo compare-db: C:\data\dev.fdb and C:\data\customer.fdb
tables: clean, 14 tables compared
columns: 2 difference(s), 131 columns compared
  DIFF changed ORDERS.QTY: type: first INTEGER, second BIGINT
  DIFF only-in-first ORDERS.NOTE: VARCHAR(100) CHARACTER SET UTF8
keys: 1 difference(s), 22 keys compared
  DIFF changed ORDERS: CHECK (QTY > 0): name: first ORDERS.CK_QTY, second (made by the database)
procedures: 1 difference(s), 9 procedures compared
  DIFF changed P_SUM: source, line 12: first R_SUM = 1;, second R_SUM = 2;
...
result: DIFFERENCES
```

`first` is `--connection`, `second` is `--other-connection`. Passwords are never printed.

## When a database cannot be read

The message names the database and the reason in plain words; what Firebird said follows (2.16):

```
repo compare-db: C:\data\dev.fdb and srv:C:\data\customer.fdb
PROBLEM the first database cannot be read: C:\data\dev.fdb cannot be opened: there is no such file. Firebird: I/O error during ...
```

| Reason | What to do |
|---|---|
| there is no such file; the folder does not exist | correct `Database=` |
| the file is open in another program | a Firebird server has it: add `Server=localhost` |
| you have no right to read the file | ask for the right, or read through the server |
| the server does not answer | check `Server=`, `Port=` and that Firebird runs there |
| the server cannot open the file | with `Server=` the path is one of the server |
| the user name or the password is wrong | correct `User_Name=` and `Password=` |
| the file is no Firebird database, or of another version | read it with the Firebird that made it, version 4 or later |

The other commands with `--connection` (`import-fb`, `seed-fb`, `check-all`, `preview-change`, `db-backup`, `regen-plan`,
`regen-verify`, ...) say it with the same words.

## Good to know
* A key without a name gets one from Firebird (`INTEG_17`), another one in each database. Such keys are compared by what
  they say. When a key has a name on one side only, or another name, that is one difference `name`.
* A column that has a domain is compared by the name of the domain. A domain that differs is listed once, under
  `domains`, not again at each column.
* A table that is only in one database is one line. Its columns, keys, indexes and triggers are counted in a note.
* Of a source text the first line that differs is shown. Line ends and blanks at the end of a line do not count; other
  blanks, comments and upper / lower case do.
* A CHECK is compared as text: `QTY > 0` and `0 < QTY` are two texts.
* Each result set is read in a transaction of its own. Compare while nobody changes the structure.

## JSON

`--json` prints one object for every outcome: `schema` (`repo-compare-db/1`), `first`, `second`, `result` (`clean`,
`differences`, `not-checked`), `exit_code`, `problem`, and `parts[]` with `part`, `result` (also `skipped`), `compared`,
`compared_what`, `differences[]` (`code`: `only-in-first`, `only-in-second`, `changed`; `where`; `text`), `problems[]`
and `notes[]`.

Firebird 4 or later. To compare a database with the field repository use [repo check-all](repo-check-all).