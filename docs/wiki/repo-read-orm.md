# Read hand-edited ORM units back (`repo read-orm`)

`repo gen-orm` and `repo update-orm` write the units `i<T>.PAS` and `u<T>.PAS` from the field repository. `repo read-orm`
(2.9) goes the other way: it reads the properties the units declare and names what the repository does not know.

```
drag-lint repo read-orm --code-dir <folder> [--table <T>[,...]] (--repo <file> | --project <project file>)
                        [--size <TABLE.FIELD>=<n>[,<scale>] ...] [--select <id file>] [--dry-run] [--json]
```

A developer adds one property to `iDEMO_ORDER.PAS` and `uDEMO_ORDER.PAS` and takes one away:

```
drag-lint repo read-orm --code-dir ORM --repo App.dlrepo
direction orm-to-repo, 1 changes, 0 blocked, 1 unchecked
[1] add-column DL_FIELDS_INFO DEMO_ORDER|NOTE:  -> INTEGER; from property NOTE: Integer (uDEMO_ORDER.PAS:151)
  (unchecked)
removed: DEMO_ORDER.FLAG is not in iDEMO_ORDER.PAS; the column stays
removed: DEMO_ORDER.FLAG is not in uDEMO_ORDER.PAS; the column stays
dry run: nothing written (every change is unchecked: name its id in --select <file>)
```

## From the property to the database

1. Read the plan. Put the ids you want into a text file, one per line.
2. `repo read-orm ... --select ids.txt` writes them to the repository. `all` in that file takes changed types, never a new
   column: a new column is always named by its id.
3. `repo alter-table --table DEMO_ORDER --direction repo-to-db --connection "..."` shows the statement
   (`ALTER TABLE "DEMO_ORDER" ADD "NOTE" INTEGER`). It changes the database only with `--apply`. For a new database, `repo ddl` writes
   the column behind the last one of the table.
4. `repo update-orm --table DEMO_ORDER --overwrite-edited 2` writes the generated parts of the units for the new column. A property typed
   into generated region 2 makes that region hand-edited, so `update-orm` keeps it until `--overwrite-edited` names it. Look at the
   dry run first: other hand code in the region goes too.

A new column can hold NULL and has no default, no domain and no character set of its own. The unit does not say more. Set
such things in the repository or in the database.

## What is compared

The measure is what `gen-orm` would write for the table now, with the enumerations of the code folder and the domain bindings
saved in the repository. Units nobody edited give no difference. Only public and published properties count.

| In the unit | Result |
|---|---|
| a property the generator does not write | `add-column`, unchecked |
| a property with another type that needs another column type | `update ... FIELD_TYPE`, unchecked |
| another Delphi type on the same column type (`SmallInt` on a `SMALLINT` column) | named as `same column:`, no change |
| a property that is gone | named as `removed:`, never a delete |
| read only, `stored False`, or a calculated or lookup field of the repository | named as `not a column:` |
| an array property, a class property, `property X;` | left out |
| a property in an `{$IF}` block, or with two types in the two units | BLOCKED |
| another type on a column with a domain or an enumeration | BLOCKED: change the domain or the enumeration first |
| a type of the table below cannot be found | BLOCKED |

A table with neither unit in the folder is named as `no unit:`. Sub folders are not read.

## Column types

| Delphi type | Column |
|---|---|
| `SmallInt`, `ShortInt` | `SMALLINT` |
| `Integer`, `LongInt`, `Word` | `INTEGER` |
| `Int64`, `Cardinal`, `LongWord` | `BIGINT` |
| `Byte` | `CHAR(1) CHARACTER SET OCTETS` |
| `Boolean` | `BOOLEAN` |
| `Single` | `FLOAT` |
| `Double`, `Extended`, `Real` | `DOUBLE PRECISION` |
| `Currency` | `NUMERIC(18,4)` |
| `TBCD` | `NUMERIC(precision,scale)`, both from `--size` |
| `string`, `AnsiString`, `WideString`, `UnicodeString` | `VARCHAR(n)`, n from `--size` |
| `TDate`, `TTime` | `DATE`, `TIME` |
| `TDateTime`, `TSQLTimeStamp` | `TIMESTAMP` |
| `TSQLTimeStampOffset` | `TIMESTAMP WITH TIME ZONE` |
| `TStringList`, `TStrings` | `BLOB SUB_TYPE 1` |
| `TPicture`, `TBytes`, `TStream`, `TMemoryStream` | `BLOB SUB_TYPE 0`; `TBytes` with `--size`: `VARCHAR(n) CHARACTER SET OCTETS` |

The length of a string is not in a declaration. Such a property is BLOCKED and the line names the option:
`--size DEMO_ORDER.NOTE=40`, for a `TBCD` `--size DEMO_ORDER.AMOUNT=12,3`. Give the same option again with `--select`.

The generator picks the property type by the column, so after step 4 a `TDateTime` can become a `TSQLTimeStamp`. If you want
another type, bind the domain of the column ([[field-repository]]).

## Events stay as they are

`read-orm` reads properties only. It never reads, changes or deletes stored event code or the side of an event: a side set with
`repo event-side --set` is still there after the units were generated again and read back ([[repo-event-side]]).

## Exit codes

0 done. 1 the repository, the folder or a table is not there, a `--size` names no new or changed property, or reading or writing failed. 2
a usage error: no `--code-dir`, `--apply` without `--select`, or a `--select` line that names no change that can be written.

See also [[repo-read-dfm]] for a new column that starts in a form, and the directions in [[field-repository]].
