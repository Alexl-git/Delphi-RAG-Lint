# Suggest captions and widths by column name (`repo suggest-by-name`)

A new table is in the field repository and its columns have no caption yet. Other tables often have a column of the same name
that has one. Since 2.14 one command suggests that value as a first one. The same name is no guarantee for the same meaning, so
**nothing is chosen for you**: you accept a value, or you do not.

```
drag-lint repo suggest-by-name --repo Shop.dlrepo --table RETURNS
3 values offered, 2 only shown
[1] update DL_FIELDS_INFO RETURNS|OPERID DISPLAY_LABEL:  -> Operator
  offered: 2 tables agree: ORDERS, PARTS
[2] update DL_FIELDS_INFO RETURNS|OPERID DISPLAY_WIDTH:  -> 12
  offered: 2 tables agree: ORDERS, PARTS
[3] update DL_FIELDS_INFO RETURNS|REASON DISPLAY_LABEL:  -> Why
  only shown: one of 2 different values; in ORDERS
[4] update DL_FIELDS_INFO RETURNS|REASON DISPLAY_LABEL:  -> Reason code
  only shown: one of 2 different values; in PARTS
...
# plan 1902d7261716b74d...
dry run: nothing written (--select <file> with the # plan line and the ids you choose writes them)
```

## Offered or only shown

| what the other tables say | result |
|---|---|
| at least two have the value on a column of the same name and type, and none differs | **offered** |
| only one table has a value | shown with the table |
| the tables differ | every value shown with its tables |
| only tables with another type have it | shown, marked "with another type" |

* The type is the Firebird type with sub type, scale and, for a text, its length.
* A caption that differs prevents the offer also when that column has another type. A width of another type does not.
* These say nothing and are left out: a caption that is only the column name (`OperID` for `OPERID`), a placeholder (`ZZ`,
  `Label12`, `N/A`), a width of 0, a view.
* Display formats and edit formats are never suggested: tables with the same column name rarely agree on them. The database domain does:
  [[repo-suggest-by-domain]].

A column gets suggestions when its caption is empty or exactly the column name, or its width is 0. A property somebody decided
before (`repo reconcile`, or a suggestion you accepted) is left alone.

## Accept values

Write the `# plan` line and the ids to a file:

```
# plan 1902d7261716b74d...
1
3
```

```
drag-lint repo suggest-by-name --repo Shop.dlrepo --table RETURNS --select chosen.txt
```

`all` instead of ids takes every **offered** value; one that is only shown needs its id. Two values for one column are refused.
Give the same filters as in the dry run; when the repository changed since then, the file is refused. `--apply` alone is refused,
because there is nothing chosen.

An accepted value is the column's own from then on. Nothing is inherited or shared: when another table gets a new caption later,
this column keeps its value. `DL_FIELD_PROVENANCE` stores where the value came from (`ORIGIN_KIND` = `name`, `ORIGIN` = the
tables), and `repo read-dfm` then treats it like a value from `repo reconcile`: a form that states another caption is listed, not
checked.

## Take it back

```
drag-lint repo suggest-by-name --undo --repo Shop.dlrepo
```

takes the last run back; given again, the run before it. A value somebody changed since then stays, and only the note about its
source goes. Both `--select` and `--undo` write a text backup beside the repository first.

## In RAD Studio

Choose **drag-lint > Field Repository > Suggest Captions and Widths by Column Name...** and give the tables to fill. An empty
answer means every table; then only the offered values are listed. No box is checked at the start. Of several values for one column
only one stays checked, and **Check all** takes the offered ones only. **Apply** writes the checked values. To take them back, use
the command above.

## After new columns came in

`repo refresh-schema --apply` prints one line when other tables agree on a value for a column it just added. It sets nothing.

## Limits

* Copies of a table (`ORDERS`, `ORDERS_OLD`) count as two tables: two copies that agree make an offer.
* Writing needs repository schema 10 (`repo migrate --apply`); the list works on older ones.

Related: [[repo-reconcile]], [[repo-read-dfm]], [[field-repository]], [[field-repository-schema]].

Exit code 0: done, a dry run included. 1: the repository is missing or too old, or there is no run to take back. 2: a wrong command
line or selection.
