# Rules of your own: a query on the index

A rule of your own is one file with one `SELECT` on the index of the project. Its rows are findings of
`lint`, `lint-all`, `lint-project`, the MCP tool `lint` and the editor, like those of any other rule: a `dl:ok` marker reviews one, a baseline
hides the old ones, `--rule`, `--disable` and `--enable` name it, and `rules`, `explain`, JSON and SARIF show it.
No AI model is used anywhere.

## A first rule

Save this as `<project folder>\_D-RAG\rules\own-long-parameter-name.dlrule.json`:

```json
{
  "id": "own-long-parameter-name",
  "title": "A parameter name is longer than 30 characters",
  "severity": "hint",
  "message": "the parameter {symbol} has {size} characters",
  "sql": [
    "SELECT f.path AS file, s.start_line AS line, s.start_col AS col,",
    "       s.name AS symbol, length(s.name) AS size",
    "FROM symbols s JOIN files f ON f.id = s.file_id",
    "WHERE s.kind = 'param' AND length(s.name) > 30"
  ]
}
```

Try it, allow the rules of this folder, then lint:

```text
drag-lint rule-check own-long-parameter-name.dlrule.json --db <index.sqlite>
drag-lint rule-allow --db <index.sqlite>
drag-lint lint-all --db <index.sqlite> --rule own-long-parameter-name
```

`rule-check` prints the rows and the time, or says what is wrong. The tables and columns are in
[Index-DB-Schema](Index-DB-Schema) and in `drag-lint schema --db <index.sqlite>`. They can change with a new
version of drag-lint; write what the rule relies on into `needs`.

## Write it in a window

DL Console, tab **Own rules**; in the IDE `drag-lint > Rules > New Rule from a Query...` opens it on the active project.

1. The tree on the left shows the tables of the index and their columns. A double click puts the name into the query.
2. **Try** asks `rule-check`: the rows appear below, a double click opens the place. A wrong or refused query shows the reason.
3. **Save as rule** tries once more and writes `_D-RAG\rules\<id>.dlrule.json` when the rule works. It does not overwrite a rule
   it did not save itself in this window. The saved rule is allowed at once, because you wrote it; no other rule is.
   You can close the window right after the click: it finishes the saving first (since 2.19).

Rules of the project that are new or changed are named above the query, with a button to allow them. To change a rule that is
there already, edit its file.

## Rules that came with a project run only when you say so

The folder `_D-RAG\rules` can come with a project somebody else wrote. Its rules do not run on your machine until you allow
them. The yes counts for the files as they are: a rule that a pull adds or changes later (its file, or the `.sql` file it names)
does not run until you allow it too, and the rules you allowed before go on running.

```text
drag-lint rule-allow --db <index.sqlite> --dry-run     (names the rules and says which are not allowed; stores nothing)
drag-lint rule-allow --db <index.sqlite>               (allows all of them as they are now)
drag-lint rule-allow <folder>\<id>.dlrule.json         (allows only this one)
drag-lint rule-allow --db <index.sqlite> --revoke      (takes it back)
```

`--project <X.dproj>` or the folder itself do as well as `--db`. The answer is kept for your Windows user, in
`%LOCALAPPDATA%\drag-lint\own-rules-allowed`, and counts for this folder: a copy of the project in another folder is asked for again.
A yes given with 2.9 to 2.11 did not say for which files it was, so 2.12 asks once more. A build server needs the command
after each change of the rules, for each folder it checks out to; or pass the folder with `--rules-dir`, which counts as a yes for that run. The rules folder beside `drag-lint.exe` is yours and needs no yes.

While a rule waits for that yes a run says `index-rules-not-allowed` once and exits 2 where it would have exited 0.

## Alert on a new match

To hear only of new rows, keep the rows of today as a baseline:

```text
drag-lint lint-all --db <index.sqlite> --rule own-long-parameter-name --write-baseline own.baseline
drag-lint lint-all --db <index.sqlite> --rule own-long-parameter-name --baseline own.baseline
```

The second line exits 1 when there is a row the baseline does not know, and prints only that one; it exits 0 when there is none,
and 2 when the rule did not answer. Run it after the index is brought up to date, for example in the nightly build.

## The keys

| Key | Needed | Meaning |
|---|---|---|
| `id` | yes | starts with a letter; `a-z`, `0-9` and `-`, at most 64 characters; not the id of a rule of drag-lint. Start with `own-` |
| `title` | yes | what the rule reports, one line |
| `severity` | yes | `hint`, `info`, `warning` or `error` |
| `sql` | one of the two | the query, as one text or as a list of lines |
| `sql_file` | one of the two | the name of a `.sql` file in the folder of the rule, without a path |
| `message` | no | the text of a finding; `{column}` stands for a column of the row. Without it: the title |
| `category` | no | the group in `drag-lint rules`; without it `own` |
| `enabled` | no | `false`: the rule runs only when it is asked for (`--rule`, `--enable`, or `enabled` in the lint configuration). Without it: on |
| `timeout_ms` | no | the time limit of the query in ms of processor time (2.10; in the editor wall time), 10 to 10000; without it 5000 |
| `max_rows` | no | how many rows are reported, 1 to 10000; without it 1000 |
| `needs` | no | `{"tables": ["refs"], "schema": 30}`: with an index that lacks a table, or has a lower schema, the rule is not run and the run says so |
| `description`, `example` | no | notes for people |

An unknown key is an error, so that a typing mistake is not silently ignored.

The columns of the query:

| Column | Needed | Meaning |
|---|---|---|
| `file` | yes | the path as the table `files` has it |
| `line` | yes | the line, 1 or more |
| `col` | no | the column; without it 1 |
| `symbol` | no | the name the finding is about |
| `message` | no | the text of this finding; it goes before the `message` of the file |

## Where the rules are

1. `<project folder>\_D-RAG\rules\`, beside the index of the project. A rule here replaces one of the second folder with the same id.
2. The folder of `--rules-dir`, else the folder `rules` beside `drag-lint.exe`.

`lint` of a file and the MCP tool `lint` run the rules on the index only when an index holds the file.
`lint` of a file runs the whole query and reports the rows of that file; for a query over the whole project use `lint-all`.

## What a rule cannot do

SQLite itself keeps the query to reading, whatever its text looks like:

* one `SELECT` (or `WITH .. SELECT`), nothing else: no second statement, no `ATTACH`, no `PRAGMA`, no write, no `BEGIN`;
* only the tables of the index, and only the usual functions for text, numbers, dates, JSON, windows and full-text search. A
  function that reads or writes files or loads code is refused, as is any function not on the list;
* a value holds at most 1,000,000 characters;
* each query has a time limit, and all rules together have 60 seconds in `lint-all` and `lint-project`, 10 seconds in `lint` and in one answer of the MCP server, and 1.5 seconds for one answer in the editor.
  `instr` (two arguments only), `replace` and `trim` stop at the limit also in the middle of a long text. One `MATCH` on the full-text index is a single step and is not interrupted;
* the pattern of `LIKE` and `GLOB` holds at most 200 characters;
* a row must name a file of the index. Other rows are left out, and the run says how many.

## When a rule fails

A bad rule never stops the run: the other rules report, and one notice names the rule, its file and the reason, on stderr, in the
JSON array and in SARIF.

| What happened | Notice | Exit code of `lint` / `lint-all` / `lint-project` | Exit code of `rule-check` |
|---|---|---|---|
| the rule works | none | as always: 1 with findings, 0 without | 0 |
| the file breaks the format, or its id is taken | `index-rule-failed` | 2 instead of 0 | 1 |
| the query is refused (a write, two statements, a function or table that is not allowed) | `index-rule-failed` | 2 instead of 0 | 1 |
| the query is wrong (unknown table or column, no column `file` or `line`) | `index-rule-failed` | 2 instead of 0 | 1 |
| the time limit is reached | `index-rule-failed`, no findings of this rule | 2 instead of 0 | 1 |
| more rows than `max_rows`, or rows without a place | `index-rule-limited`, the other rows are findings | as always | 0 |
| the index lacks what the rule `needs` | `index-rule-limited` | as always | 2 |
| no rule file, or no index | | | 2 |
| the rules of the project are not allowed on this machine | `index-rules-not-allowed`, once | 2 instead of 0 | does not ask |

A broken rule with `"enabled": false` is silent until it is asked for. A `dl:ok` marker for a rule that did not answer in full is not called unused.

## The samples

Five samples come with drag-lint, all off. Copy one to `_D-RAG\rules`, change the names in its query, and set `enabled` to `true`.

Each has a wrong and a right version in the [examples](Rule-Examples).

| Id | Reports |
|---|---|
| `own-query-outside-datamodule` | a `TFDQuery` that lies on a form and not on a data module |
| `own-form-uses-data-layer` | a form unit that uses a unit from a folder `Data` |
| `own-routine-without-caller` | a routine in the interface section of a unit in a folder `Services` that nothing in the project uses |
| `own-sql-names-table` | SQL text that names a table of a list |
| `own-class-member-count` | a class with more than 60 members; since 2.18 a property counts once together with its getter, its setter and its field `F<name>`, and a property that is only published again does not count. A copy in `_D-RAG\rules` keeps its old query |

A new version of drag-lint never changes the copy in your project. Since 2.20 `lint`, `lint-project`, `lint-all` and `rule-check` say so when the query of a rule is an unchanged older
one of a sample: the notice `index-rule-old-copy` names your file, the version with the better query and the file to copy. The rule still runs, and the exit code stays. To take the new
one, copy the file over yours, set `enabled` again and allow it (`rule-allow`). To keep the old one without the notice, change something in the query, for example a comment. A query you changed is never mentioned.

See also: [sql](sql) for a single question, [run-notices](run-notices), [lint-all](lint-all).

## Your own words in comments and texts

This rule reports comments and string literals that hold one of your patterns. It is not shipped as a file: save it under the name
`own-text-pattern.dlrule.json` and put your patterns into the first line of the query.

```json
{
  "id": "own-text-pattern",
  "title": "A comment or a text holds a pattern of the list",
  "description": "Sample. Put your own patterns into the first line of the query: % stands for any text, _ for one character.",
  "severity": "hint",
  "enabled": false,
  "message": "this {symbol} holds a pattern of the list",
  "needs": { "tables": ["comment_facts", "string_literals", "files"] },
  "sql": [
    "WITH listed(pattern) AS (VALUES ('%do not ship%'), ('%http://localhost%')),",
    "places AS (SELECT file_id, line, col, 'comment' AS place, substr(text, 1, 4000) AS words FROM comment_facts",
    "  UNION ALL SELECT file_id, start_line, start_col, 'text', substr(text, 1, 4000) FROM string_literals WHERE kind NOT IN ('comment', 'doc'))",
    "SELECT f.path AS file, p.line AS line, p.col AS col, p.place AS symbol",
    "FROM places p JOIN files f ON f.id = p.file_id",
    "WHERE EXISTS (SELECT 1 FROM listed n WHERE p.words LIKE n.pattern)",
    "ORDER BY f.path, p.line"
  ]
}
```
