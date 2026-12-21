# schema-precision-loss (2.2)

A warning on a field READ whose accessor cannot hold every value of the column: `AsInteger` on a BIGINT, `AsInteger` on a
NUMERIC(18,4), `AsFloat` on a DECFLOAT(34). None of these raises at run time. The value comes back wrong, and nothing says so.

```
drag-lint lint-all --db <project.sqlite> --rule schema-precision-loss
drag-lint lint <unit.pas> --db <project.sqlite> --rule schema-precision-loss
drag-lint lint-all --db <project.sqlite> --rule schema-precision-loss --repo <other.dlrepo>
```

The rule is **OFF by default**. Naming it with `--rule` runs it for one run; `"enabled": ["schema-precision-loss"]` in the lint
config turns it on for good. Accept one line with a `dl:ok` marker, or a column with a `DL_EXCEPTIONS` row of the repository
(rule id `schema-precision-loss` or `*`).

## What it reports

`Q.FieldByName('X').AsXxx` read where the SQL text of `Q` (or its `TableName`) names a table the field repository knows, and:

| column | accessor | what happens (Data.DB / FireDAC) |
|---|---|---|
| BIGINT, INT128 | `AsInteger`, `AsLongWord` | keeps the low 32 bits: 3000000005 reads -1294967291 |
| INT128 | `AsLargeInt` | a value past Int64 reads wrong |
| NUMERIC / DECIMAL with decimals, DECFLOAT | `AsInteger`, `AsLongWord`, `AsLargeInt` | rounds the fraction away: 12.75 reads 13 |
| NUMERIC(p,s) with p > 15, INT128, DECFLOAT(34) | `AsFloat` (`AsExtended`: p > 19) | a Double keeps 15 significant digits |
| INTEGER, BIGINT, INT128, NUMERIC(p,s) with p > 7, DECFLOAT | `AsSingle` | a Single keeps 7 significant digits |
| NUMERIC(p,s) with s > 4, DECFLOAT | `AsCurrency` | Currency keeps 4 decimals |

The message names the column, its exact type, the accessor and the effect:

```
Precision.pas:41:12  [warning] schema-precision-loss: AMOUNTS.PRICE is NUMERIC(18,4): AsInteger rounds the fraction away (12.75 reads 13) (field repository)
```

The effects in the table are pinned by a test against the RTL, not assumed: `TLargeintField.AsInteger` keeps the low 32 bits,
`TBCDField.AsInteger` / `AsLargeInt` round, and a `TFMTBCDField` past the range reads 0 (`AsInteger`) or `Low(Int64)`
(`AsLargeInt`).

## What it leaves alone

* Writes (`Q.FieldByName('ID').AsInteger := 5`): an Integer into a BIGINT widens.
* `AsFloat` on a BIGINT: only a value past 2^53 loses digits, and keys do not get there. `AsFloat` on a DECFLOAT(16): the two
  formats hold about the same number of digits.
* `AsInteger` on DOUBLE PRECISION: rounding a float is usually what the code means.
* A dataset that states no table: a memory table fed by a pipe, a query whose SQL is built at run time. The rule never
  matches a field by its NAME alone -- the same name can be BIGINT in one table and INTEGER in another.
* A NUMERIC whose precision the repository does not state: the fraction is still known (scale), the digit count is not.

## What it needs

* A project index and a field repository with schema facts, as the other [schema rules](v154-schema-rules).
* The repository is the project's `fieldRepository` (in `<project>\_D-RAG\drag-lint-project.json` or the manifest section),
  or the one named by `--repo <file>` on the `lint` / `lint-all` command line -- for a CLIENT and a SERVER project that share
  one repository in a third folder.
* A repository older than this engine still serves its facts; the run says so once on stderr:

```
drag-lint: schema rules: field repository App.dlrepo is schema 8, this engine writes 12 -- run repo migrate --apply --repo "..."
```

* DECFLOAT(16), DECFLOAT(34) and INT128 columns are stored by `repo seed-fb` / `repo refresh-schema` as their Firebird type
  codes (24, 25, 26); the rule's test seeds them from a DDL script (`--ddl`).

## Why OFF

Measured on two real projects (about 600 units each) against their shared repository of 2,600 columns: 0 findings, and 0
for `schema-type-mismatch` and `schema-unknown-column` too. Their field reads go through memory tables fed over a pipe,
which state no table, so none of the three rules can judge them yet. A rule with no measured findings cannot show it is
right 80 % of the time, so it stays OFF until a project with stated tables (or, later, recorded dataset origins) gives at
least 20 findings to check. Its own test fixture covers every row of the table above, with negative cases beside each.
From 2.2 LSPS3 the rule also judges a `FieldByName` in a `with` of several targets and a variable that holds a field, when a `typefacts` fact confirms the type (`typefacts --sites rules`); without a fact the site is silent and is counted in the `typed rules: ...` line that `lint-all` prints last. See `nullable-read-as-value`.
