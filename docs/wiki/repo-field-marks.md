# Long labels and sensitive fields (`repo long-label`, `repo sensitive`)

Since 2.15 a field of the field repository can have two more texts: a long caption, and a mark that says that its values are
sensitive. Both are optional. They need repository schema 15.

## The step to schema 15

```
drag-lint repo migrate --repo App.dlrepo            what would change; no byte is written
drag-lint repo migrate --apply --repo App.dlrepo    the step, after a text backup
drag-lint repo migrate --undo --apply --repo App.dlrepo    back to schema 14
```

The step is yours to make: no other command makes it. A drag-lint before 2.15 cannot open the file afterwards; it says so and
changes nothing. So update drag-lint on every PC that uses the file first. The rows of every table are counted before and after.
The way back loses the long labels and the marks and tells you how many; everything else stays. New repositories have schema 15.

## The long label

`DISPLAY_LABEL` is the short label, 40 characters at most. Forms and grids use it as before, and nothing changes for them. The
long label is for places with room, such as a hint, and holds up to 220 characters.

```
drag-lint repo long-label --set "CUSTOMER.NAME=Name of the customer as it is printed on every invoice" --repo App.dlrepo
drag-lint repo long-label --list --repo App.dlrepo
CUSTOMER.NAME = Name of the customer as it is printed on every invoice (short: Name)
1 fields with a long label
```

An empty text takes the label away: `--set CUSTOMER.NAME=`. No command writes the long label where it was not asked for, and a
field without one has none: the short label does not stand in for it.

**As the hint of a grid column.** `repo write-grid --header-hints` puts the long label into `HeaderHint`, so the header of a cxGrid
column shows the short text and the mouse the long one ([[repo-write-grid]]).

**In the generated classes (2.16).** `repo gen-orm --field-labels on` and `repo update-orm --field-labels on` write the labels into the
row classes, so a program can show them without the repository:

```pascal
    [FieldLabel('Name', 'Name of the customer as it is printed on every invoice')]
    property NAME                     : string read GetNAME write SetNAME;
```

Every column with a long label gets one, with the short label first. `FieldLabelOf(TCUSTOMER, 'NAME', Short, Long)` of the unit
`uMicFieldLabels` reads them; drag-lint writes this unit when it is missing and never changes it. It returns False for a property
without the attribute.

* `off` takes the attributes out. Without the option `update-orm` leaves every unit as it is: with labels or without.
* **The check that they still match.** When a label in the repository changed, a plain `repo update-orm` says so, and `repo check-all`
  counts it as a difference: `label NAME: 'Name', 'Name of the customer' -> 'Name', 'Name on the invoice'`. `update-orm --apply`
  brings the unit up to date.
* `--save --apply` makes `on` the setting `field_labels` of the repository; `off` clears it. A `gen-orm` for new tables then needs no
  option.
* A property whose type is an enum with values of its own (`(eaNew = 1, eaOld = 5)`) has no run-time type information in Delphi:
  `FieldLabelOf` returns False for it, although the attribute stands there.

## Sensitive fields

```
drag-lint repo sensitive --set CUSTOMER.NAME=personal --set CUSTOMER.CREDIT=financial --repo App.dlrepo
drag-lint repo sensitive --list --repo App.dlrepo
CUSTOMER.CREDIT = financial
CUSTOMER.NAME = personal
2 sensitive fields
```

| kind | for example |
|---|---|
| `personal` | names, addresses, birth dates |
| `health` | diagnoses, prescriptions |
| `financial` | prices, salaries, account numbers |
| `secret` | passwords, keys |
| `other` | anything else you want to watch |

`none` takes the mark away. You set every mark yourself; drag-lint does not guess from names.

What follows from a mark:

* **The list** says which fields are marked, of the whole repository or of one table (`--table <T>`).
* **Generated data services.** `repo gen-dataservice` and `repo update-orm` name each server unit whose `List` returns a sensitive
  field in every row, and each unit that writes one to the log, as the generated client units do with key fields. The lines start
  with the file name and `WARNING`. The generated code is the same with and without marks.
* **Your own code.** The lint rule [[schema-sensitive-field-exposed]] finds the value of a sensitive field that goes into a log, a
  text file, a list on the screen or JSON. It is off by default.

## Both commands

`--set <TABLE.FIELD>=<value>` can stand several times: all of them are written, or none when one is wrong. Table and field names
match in any case. `--list` takes `--table <T>` and `--json`. `--repo <file>` or `--project <project file>` names the repository.

`repo describe --field-marks` adds both texts to the attributes of a table ([[repo-describe]]).

**Exit codes.** 0 ok; 1 no repository, or `--set` on a repository before schema 15; 2 wrong usage, an unknown field or kind, a text
that is too long. With 1 and 2 nothing is written.