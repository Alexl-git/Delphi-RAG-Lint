# nullable-read-as-value: NULL read as 0, False or 1899-12-30 (OFF, 2.2)

A column the field repository says can be NULL, read through `AsInteger`, `AsLargeInt`, `AsFloat`, `AsCurrency`, `AsDateTime` or
`AsBoolean` into a value, with no `IsNull` check in the routine. FireDAC does not raise: a NULL reads as `0`, `False` or the
date `1899-12-30`, and that value is then saved, shown or compared as if it were data.

```
drag-lint lint-all --db <db> --enable nullable-read-as-value --rule nullable-read-as-value
C:\proj\Typed.pas:79:10  [warning] nullable-read-as-value: AMOUNTS.QTY is nullable (INTEGER): AsInteger reads NULL as 0, and this routine never asks IsNull (field repository)
C:\proj\Typed.pas:80:10  [warning] nullable-read-as-value: AMOUNTS.SEEN is nullable (TIMESTAMP): AsDateTime reads NULL as the date 1899-12-30, and this routine never asks IsNull (field repository)
```

OFF by default (warning): it needs a field repository (`repo import-fb` / `repo seed-fb`) and measures only where the dataset
states its table -- an SQL text or a `TableName` -- never by field name alone. Enable it with `--enable`.

## Where it looks

* `Q.FieldByName('QTY').AsInteger` where `Q` states its table: no DelphiLSP needed.
* `with Q, R do FieldByName('QTY').AsInteger` and `F := Q.FieldByName('QTY'); ... F.AsInteger` (also `var F := ...`): the index
  cannot say what a bare name in a `with` of several targets binds to, nor what a variable holds. These sites need a
  `typefacts` fact (`drag-lint typefacts --project <x.dproj> --db <db> --sites rules`): the DelphiLSP answer that the call is
  `TDataSet.FieldByName`, or that the variable is a `TField` class. The dataset behind a `with` call is the LAST target (Delphi
  looks the innermost target up first); the variable's field is the last assignment before the read in the same routine.
  No fact, or a stale fact: the rule stays silent at that site and the site is counted.

`schema-type-mismatch` and `schema-precision-loss` judge the same typed sites the same way (the message says
`receiver type from DelphiLSP`).

## What counts as checked

A routine that contains `FieldByName('COL').IsNull` (or `V.IsNull` for the variable that holds the field) is not reported for that
column. A NOT NULL column, a calculated field, a write, and an accessor that does not turn NULL into a value (`AsString`,
`AsVariant`) are silent. The target type of the read is not judged (a read into a `Variant` is reported too: use
`IsNull` or a `dl:ok` review).

## The coverage line

`lint-all` ends with one stderr line once a typed rule judged a unit:

```
typed rules: 17 facts, 1 stale, 2 sites without a fact
typed rules: no facts (DelphiLSP not run)
```

facts = valid facts a rule used; stale = a row exists but the site file, the declaration file, the `.delphilsp.json` settings or the
DelphiLSP executable changed since; sites without a fact = no row, or the question failed. A run with the second line did not judge any
typed site: that is not a clean result.