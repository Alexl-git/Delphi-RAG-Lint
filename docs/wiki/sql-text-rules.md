# SQL text rules: NULL comparison, INSERT without columns, joined words, leading LIKE wildcard

Four rules that read the SQL itself, wherever it stands: in Pascal strings, in the form, in `.sql` files. They need no index
and no database. Firebird is the main dialect; nothing reported here means something else in another dialect.

| rule | default | severity | reports |
|---|---|---|---|
| `sql-null-comparison` | ON | warning | `where X = null`, `X <> null`, `null = X`, `X not in (1, null)` |
| `sql-insert-without-columns` | ON | hint | `insert into T values (..)`, `insert into T select ..` |
| `sql-joined-without-space` | ON | warning | `'select A from T' + 'where B = 1'` |
| `sql-like-leading-wildcard` | OFF | hint | `B like '%x'` |

```
drag-lint lint <unit.pas> --rule sql-null-comparison
drag-lint lint <script.sql>
drag-lint lint-all --db <project.sqlite> --enable sql-like-leading-wildcard
```

`lint <unit.pas>` reads the unit and the text `.dfm` beside it. `lint <script.sql>` runs these four rules on the script.
`lint-all` also reads the `.sql` files of the index and those in the folders of the project's sources. Approve one Pascal line
with a `dl:ok` marker; a form or a script has no place for one, so use a baseline there.

## Which texts are read

* String literals, literals joined with `+`, string constants of the same unit, multi-line literals.
* A text built step by step in one statement list: `S := '..'; S := S + '..'` and `SQL.Clear; SQL.Add('..'); SQL.Add('..')`.
* String and string-list properties of a text form (`SQL.Strings`, `InsertSQL.Strings`, `CommandText` and any other).
* A value the program computes is unknown. What touches it is not reported.

A text counts as SQL when it begins with a statement (`SELECT .. FROM`, `UPDATE .. SET`, `INSERT INTO`, ..) or with `WHERE`,
`AND`, `OR` or `HAVING` and holds a comparison. Prose is left alone.

## sql-null-comparison

A comparison with NULL is neither true nor false, so `where X = null` finds no row and `if (X <> null) then` never runs. A NULL
in a `NOT IN` list makes the whole condition unknown for every row that is not in the list. Write `IS NULL` / `IS NOT NULL`.

Silent: `X is not distinct from null`; `update T set X = null`; a PSQL assignment `X = null;`; the default of a variable or a
parameter (`A integer = null`, `A integer not null = 1`); `IN (1, null)` without `NOT`; NULL in a quoted text or a comment;
`NOT IN (select ..)`, because the rule does not know whether the column can be NULL.

There is no automatic fix: the condition was never true before, so correcting it changes which rows the program works on.

## sql-insert-without-columns

The values go in by the column order of the table. A column added in the middle moves them, and the statement fails or fills
the wrong columns. In a `.sql` file each table is reported once, at its first INSERT.

Silent: a table name the program computes; `DEFAULT VALUES`; a table that the same file creates, because its column order
stands beside the INSERT.

## sql-joined-without-space

`'select A from T' + 'where B = 1'` becomes `.. from Twhere B = 1`. The rule reports a join of two literals where a keyword runs
into the word beside it. Silent: a line break between the two (`sLineBreak`, `#13#10`, `SQL.Add`), a computed value on either
side, a join inside a quoted text, two halves of one longer name.

## sql-like-leading-wildcard (OFF)

A pattern that begins with `%` cannot use an index, so every row is read. That is often what the program needs (all files that
end in `.pas`), so the rule is OFF; turn it on to look for slow queries. `'%s%%'` is a `Format` place holder and is silent, and
so is `NOT LIKE`, which never uses an index.

## Measured

2026-12-20, on copies of the project indexes.

| corpus | NULL | INSERT | joined | LIKE |
|---|---|---|---|---|
| database client, database server, data loader | 0 | 0 | 0 | 0 |
| drag-lint sources | 0 | 0 | 0 | 37, all deliberate suffix searches |
| drag-lint tests | 0 | 2, both right | 0 | 235, not read |
| a folder of Firebird scripts (35 files) | 5, all wrong, fixed | 0 | 0 | 0 |

The five wrong ones were parameters declared `INTEGER NOT NULL = 1`; they are silent now. With so few real hits the rules were
also run on copies of real units with a defect put into each place:

| defect put in | places | reported | wrong reports |
|---|---|---|---|
| `= :PARAM` made `= NULL` in conditions | 132 | 132 | 0 |
| the blank before a keyword taken out of a join | 100 | 97 | 0 |
| the column list taken out of an INSERT | 76 | 21 | 0 |

The joins that were not reported follow a computed value or stand in a text that begins in the middle of a statement. The INSERTs
that were not reported go into tables that the same unit creates, or stand in a comment.
