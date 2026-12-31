# Preview a change of a field

`drag-lint repo preview-change` answers one question before you change a field: what does it touch?

It is read-only. Nothing is written to the repository, the index, the sources or the database.

```text
drag-lint repo preview-change --project Shop.dproj --field ORDERS.TITLE --change type=VARCHAR(10)
```

## The changes you can ask about

| `--change` | Meaning |
|---|---|
| `caption=<text>` | another caption in the repository |
| `width=<number>` | another display width |
| `format=<text>` | another display format |
| `type=<SQL type>` | another type, or a domain of the repository |
| `not-null=yes`, `not-null=no` | the field becomes NOT NULL, or stops being so |
| `check=<condition>` | a new CHECK; with nothing after `=` the CHECK goes |
| `rename=<new name>` | another name |

One change per run.

## The answer

First one line with the worst verdict and its reason, then a table with a count per kind of place, then the places.

```text
preview of a change: ORDERS.TITLE  type VARCHAR(20) -> VARCHAR(10)
BREAKING: the new type holds less than the old one

                          breaking       check   not clear    harmless not touched
  fields in forms                1           -           -           -           -
  controls                       -           1           1           -           -
  SQL texts                      3           -           -           2           1
  rows in the way       not looked at
```

| Word | Meaning |
|---|---|
| breaking | it fails after the change, or the database refuses the change while it is there |
| check | it may be affected; a person has to look |
| not clear | the place names a field like this one, and nothing says whether it is this one |
| harmless | it uses the field and goes on working |
| not touched | it belongs to the table and does not use the field |

A dataset whose table no form and no SQL text tells is "not clear". It is never counted as harmless.

## Where the facts come from

| Part | Source |
|---|---|
| persistent fields, controls, grid columns, code, SQL texts, ORM units, data services | the index of the project |
| lookups, stored events, keys, indexes, CHECKs | the field repository |
| views, triggers, procedures, what Firebird does with the change, the rows in the way | the live database, with `--connection` |

A part without its source says "not looked at" instead of showing no places. `--project` finds the repository and the index; `--repo` and `--db` name them.

The database is read in read-only transactions. A new NOT NULL, a new CHECK and a shorter type are compared with the rows that are there, and the keys of the rows that do not fit are named (`--max-rows`).

## What it cannot see

The last part of the answer, "not seen", says it for your project:

- places that compute the name of the field at run time (`FieldByName` with a variable), with their number;
- places that take a field by its number;
- texts in the code that hold the word and are neither SQL nor a known access, for example a `Locate` or an index name;
- fields, columns and SQL texts that the program puts together at run time;
- other programs, reports and scripts that use the same database.

So an answer without a breaking place is no proof that nothing breaks. Read this part too.

## The page and the JSON

`--html --output <file>` writes one page without scripts from the web: the counts first, each a link to its places, and each place a link to its line. `--json` writes one object with the schema `repo-preview-change/1`. Both have every place; only the text answer is limited (`--max-places`, 20 per kind, 0 = all).

The exit code is 0 when the question was answered, whatever the verdict; 1 when something failed; 2 when the question was refused: bad arguments, no such field, or nothing changes.

## In RAD Studio

Choose **drag-lint > Field Repository > Preview a Change of a Field...**, enter the field as `TABLE.FIELD`, choose what changes and enter the new value. The connection string is optional and is not kept. **Show** opens the page in the drag-lint Chart window.
