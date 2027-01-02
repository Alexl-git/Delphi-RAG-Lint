# Suggest formats and alignment from the domain (`repo suggest-by-domain`)

A field is declared with a database domain, for example `D_DURATION`. Other fields of the same domain already have a display
format, an edit format or an alignment, and this one has none. Since 2.18 one command suggests that value. It works like
[[repo-suggest-by-name]]: **nothing is chosen for you**, and a value a field already has is never changed.

```
drag-lint repo suggest-by-domain --repo Shop.dlrepo --field FDT1
1 values offered
[1] update DL_FIELDS_INFO MACHINES|FDT1 DISPLAY_FORMAT:  -> hh:nn
  offered: 33 of 36 values in domain D_DURATION agree, 36 of 51 fields have one: IPCHART, OPERAT, TOOLSTAT
12 fields: the values in the domain differ (less than 80 % agree)
# plan 5c0a4e...
dry run: nothing written (--select <file> with the # plan line and the ids you choose writes them)
```

## Offered or only shown

A value is **offered** when all three are true:

* at least two fields of the domain have the property,
* at least 80 % of those have this value,
* at least half of all fields of the domain have the property.

Otherwise the value is **only shown**. The command prints the offered values and, for the rest, one line per reason with the
number of fields. `--all` prints the values that are only shown too, with the counts and the tables; the ids and the `# plan`
line are the same with and without it. The third condition is there for general domains: when
4 of 530 integer fields have the format `#`, that says nothing about the other 526.

Views are no evidence. A domain the database made for one column (`RDB$...`) is left alone. A property somebody decided before
is left alone too, an empty value included. Captions, widths and entry rules do not come from a domain.

## Accept values and take them back

As for `repo suggest-by-name`: put the `# plan` line and the ids, or `all` for every offered value, into a file.

```
drag-lint repo suggest-by-domain --repo Shop.dlrepo --field FDT1 --select chosen.txt
drag-lint repo suggest-by-domain --undo --repo Shop.dlrepo
```

Give the same filters (`--table`, `--field`) as in the dry run. An accepted value is the field's own from then
on; nothing stays linked to the domain. `DL_FIELD_PROVENANCE` stores the source (`ORIGIN_KIND` = `domain`). Both `--select` and
`--undo` write a text backup beside the repository first. `--undo` takes back the runs of this command only, and a value changed
since then stays. Writing needs repository schema 10.

## In RAD Studio

Since 2.20: choose **drag-lint > Field Repository > Suggest Formats and Alignment by Domain...** and give the tables to fill. An
empty answer means every table; then only the offered values are listed. With tables the values that are only shown are listed too.
No box is checked at the start, and **Check all** takes the offered values only. **Apply** writes the checked values. To take them
back, use the command above.

Exit code 0: done, a dry run included. 1: the repository is missing or too old, or there is no run to take back. 2: a wrong command
line or selection.

Related: [[repo-suggest-by-name]], [[repo-write-dfm]], [[field-repository]].
