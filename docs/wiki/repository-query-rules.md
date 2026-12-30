# schema-join-not-on-key, schema-search-without-index, repo-handler-drift, repo-orm-unit-drift (2.14)

Four rules that compare a program with the field repository of the project (`.dlrepo`): how its queries fit the keys and indexes of
the database, and whether its forms and generated units still are what the repository holds. All four are **off by default** and
silent without a repository, and for a table the repository does not have.

```
drag-lint lint-all --db <project.sqlite> --project <App.dproj> --rule schema-join-not-on-key,schema-search-without-index,repo-handler-drift,repo-orm-unit-drift
drag-lint lint <unit.pas> --db <project.sqlite> --rule schema-join-not-on-key
```

Accept one line of code with a `dl:ok` marker. For a query in a form, a table or a handler, add a row to `DL_EXCEPTIONS`: the rule and
`TABLE_NAME`, for `repo-handler-drift` the rule and `DATASET_KEY` as `<unit>.<component>`.

## schema-join-not-on-key

Two tables that a foreign key links are joined on other columns, or on a part of a key of several columns. The message names the
columns of the join, the key and what is missing. Read are the SQL texts in the code and in the form; `JOIN ... ON` and a comparison
in `WHERE` count the same.

Silent when:

* no foreign key links the two tables;
* the query compares the key columns, also by way of a third table or of one value for both;
* it compares all columns of a primary or unique key of one of the two: then a row meets one row;
* both are details of one master and are joined on their column of that master;
* the program completes the text, a name in it is not known, or the tables stand in an `OR`.

## schema-search-without-index

No index starts with any of the columns that `WHERE` searches, so the database reads the whole table. The same for `ORDER BY` in a
query without `WHERE` that asks for the first rows only (`FIRST`, `ROWS`, `FETCH FIRST`).

The repository must hold indexes: `repo seed-fb` reads them. A repository without them says nothing.

Silent when one condition of the query has an index, when the only conditions are ones no index serves (`<>`, `LIKE '%x'`, a function
of the column), for `BOOLEAN` columns, and for a table with an index on an expression when a function is searched. The rule does not
know how many rows a table has: for a small one accept it.

## repo-handler-drift

The repository stores the code of a field event (`OnCalcFields`, `OnGetText`, `OnSetText`, `OnValidate`, `OnChange`) and the form has
another one. Three cases, each with its own message:

* a handler written by hand lacks an assignment of the stored code; the message names the fields;
* the generated region is older than the stored code: `repo gen-handlers` brings it up to date;
* somebody changed the generated region by hand.

In a handler written by hand only the assignments are compared, in any order and under any condition, and an assignment to the same field
elsewhere in the unit counts too. The repository keeps one code for each field and a form often one handler for all of them, so the texts
differ although they do the same. A condition that changed, and a check that only raises an error, are therefore not seen. A handler that
several events share is not compared. For the events of a
dataset (`BeforePost` and others) only a generated region is compared: what a person wrote there belongs to the form. Regions of grid
events are not compared. An event without a handler is the business of `repo-handler-orphan`.

## repo-orm-unit-drift

A generated unit `i<TABLE>.PAS` or `u<TABLE>.PAS` does not have the properties that the repository generates today: a column is
missing, has another type, or the unit has a property without a column. One finding for each unit names them all;
`repo update-orm` brings the unit up to date.

Compared are names and types, not the text: a unit of an older generator is not out of date for that. A type that also fits the column
is right. Units without generated regions are not looked at.

A large form with many stored handlers can take longer than the time a rule has for one file; the report then says that it is not
complete, and `--no-budget` finishes it.

## Measured

Private copies of the indexes of four projects, 2026-12-30, with the field repository of their database (139 and 140 tables, 290
and more foreign keys):

| Rule | Findings | Right |
|---|---|---|
| `schema-join-not-on-key` | 0 | - |
| `schema-search-without-index` | 1 | 1 |
| `repo-handler-drift` | 2 | 2 |
| `repo-orm-unit-drift` | 10 (6 different units) | 10 |

That is far fewer than 20 for a project, so the rules stay off. The database is well indexed and its queries join on the keys.

To see whether the queries are read correctly, the same projects ran against an artificial repository without indexes and with other
key columns, where every search and every join must be reported: 26 joins, all read correctly, and 51 of 736 searches read by hand, all
correct. This says nothing about how often a finding is a real fault.
