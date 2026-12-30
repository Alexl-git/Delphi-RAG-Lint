# One check for a build server

```
drag-lint repo check-all (--repo <file> | --project <project file>) [--connection "<Firebird connection string>"]
                         [--dfm <file.dfm>[;...] | --project-dfms --db <project index>]
                         [--code-dir <dir>] [--server-dir <dir>] [--client-dir <dir>] [--unit-file <registry unit>]
                         [--skip <part>[,...]] [--json]
```

A field repository, the database, the forms and the generated units say the same things about the same fields. When
somebody changes one of them and forgets the others, the program still compiles. `repo check-all` answers one question
for all four, so that a build can stop on the answer: **do they agree?**

It writes nothing: not the repository, not the database (read-only transaction), no form and no unit.

## Exit codes

| Code | Meaning |
|---|---|
| 0 | clean: every part that was asked for was compared and agrees |
| 1 | differences |
| 2 | could not check: at least one part could not be compared completely |

**2 wins over 1**, and "could not check" never looks like clean:

* a part without its input (no `--connection`, no form, no folder) is code 2 until `--skip` names the part;
* a part that compared nothing (an empty folder, a repository without that table) is code 2;
* a database that does not answer, a missing or damaged form, a unit with an edited region is code 2;
* all parts skipped is code 2.

A build script tests for 0 and nothing else. An option the program does not know ends with code 3 before any check.

## The four parts

| Part | Input | Compares | Difference |
|---|---|---|---|
| `repository` | `--repo` | the rules of `repo check` inside the repository | an ERROR or a WARN of `repo check`; a NOTE stays a note |
| `database` | `--connection` | tables, columns, types, domains, keys and indexes of the repository with the live database | a row that is only on one side, or a value that differs |
| `forms` | `--dfm`, or `--project-dfms --db` | the values of `repo reconcile` | a value that does not agree: `fill` (only the forms have it), `drift`, `conflict`, `tie`, `schemaDrift`; `formLocal` does not count |
| `units` | `--code-dir`, `--server-dir`, `--client-dir`, `--unit-file` | the generated regions with what the generators would write today, and the registry unit of `repo gen-const` | a region or unit that would change; one unit of a pair `iTABLE` / `uTABLE` that is missing |

A table without any generated unit is a note: nobody has to generate all of them.

## Example

```
drag-lint repo check-all --repo orders.dlrepo --connection "Server=db1;Database=orders;User_Name=ci;Password=..." ^
  --dfm "uOrders.dfm;uParts.dfm" --code-dir orm --unit-file src\uFieldRegistry.pas
if not %ERRORLEVEL%==0 exit /b 1
```

```
repo check-all: orders.dlrepo
repository: clean, 9 fields compared
database: 2 difference(s), 7 columns compared
  DIFF only-in-database DL_FIELDS_INFO ORDERS|NOTE: type=37 sub=0 len=80
  DIFF changed DL_FIELDS_INFO ORDERS|QTY: FIELD_TYPE: repository 8, database 16
forms: 1 difference(s), 16 values compared
  DIFF drift ORDERS|QTY|DISPLAY_LABEL: repository Quantity, forms Pieces (1)
units: clean, 3 units compared
  note no such generated unit, so nothing to compare: iPLAIN, uPLAIN
result: DIFFERENCES
```

The password is never printed. In PowerShell a list with a comma needs quotes: `--skip "forms,units"`.

## JSON

`--json` prints one object for every outcome, also when nothing could be read: `schema` (`repo-check-all/1`), `result`
(`clean`, `differences`, `not-checked`), `exit_code`, `repository`, `problem` (why nothing was read) and `parts[]` with `part`, `result` (also `skipped`), `compared`,
`compared_what`, `differences[]` (`code`, `where`, `text`), `problems[]` and `notes[]`.

## Limits

* The database part reads Firebird. A repository of another database: `--skip database`.
* `--project-dfms` takes the list of forms from the project index. Index the project first; a form that is not in the
  index is not compared.
* Regions are compared, not the hand-written code between them. The base units of `--base-units` are not compared.
* Server and client units (`uTABLE_SERVER`, `uTABLE_CLIENT`) are compared when `--server-dir` / `--client-dir` name
  their folder. When they lie in `--code-dir` and the option is missing, the part says so and ends with code 2.
* After `repo refresh-schema` the units part shows what must be generated again; run it before the generators.

See also: [Field repository](field-repository), [Reconcile field properties across forms](repo-reconcile),
[Per-table ALTER](repo-alter-table).