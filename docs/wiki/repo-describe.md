# Describe one repository table: the per-field attributes

```
drag-lint repo describe --table <T> (--repo <file> | --project <project file>)
                        [--form <F> --view <V>] [--kinds <list>] [--field-marks] [--json [--event-sides]]
```

Prints what the field repository knows about every field of ONE table, in the shape a grid builder needs: kind, type,
size, caption, width, editor class, events. It only READS the repository. It is the reader contract of the FDGridProvider
(FR3): the provider calls it, so the form, grid and view you give it decide which attributes are the grid's own.

**Names.** Table, form, view and field names match case-insensitively (ASCII); the output carries the STORED spelling of
the table and the fields, and the argument as given for form and view.

**Order.** Fields are sorted by field name (byte order). The repository stores no column position; `order` is the 1-based
position in the returned (kind-filtered) list.

**Kinds.** `--kinds` is a comma list of `data calc lookup internal-calc aggregate unbound`; the default is
`data,calc,lookup,unbound` (internal-calc and aggregate fields are never offered unless named). An `unbound` field (a
column that has no database field, found by `read-grid`) is `offer: unchecked`: a tool adds it as an UNCHECKED new
column. Every other field is `offer: checked`.

**The overlay.** With `--form` and `--view`, the `DL_GRID_COLUMNS` rows of that form and view override the field's own
defaults: `CAPTION`, `WIDTH`, the editor class and its properties, and `COLUMN_NAME` / `COLUMN_INDEX` (stated only by the
overlay). A field with several rows takes the lowest `COLUMN_INDEX`, then `COLUMN_NAME`. A form and view with no grid row
for the table is not an error: the remark `no grid rows for form F view V on table T; field defaults used` is printed and
the fields keep their defaults.

**Attributes and sources.** Every attribute carries its source in `source` (same keys, same order):

| attribute | rule | source |
|---|---|---|
| CAPTION | overlay caption, else the field's display label; absent when both empty. A caption that equals the field name, trimmed and case-insensitive, has source `default` (a caption that only repeats the name is no better than the default) | field / grid / default |
| WIDTH | overlay width if > 0, else the field's display width x 7 | grid / field |
| VISIBLE | `1` / `0`, always | field |
| ALIGNMENT | only `0`, `1` or `2` | field |
| DISPLAY_FORMAT, EDIT_FORMAT | when stated | field |
| READONLY | `1` for calc, lookup, internal-calc, aggregate; else `0`; always | kind |
| PROPERTIES_CLASS, PROPERTIES | the overlay row, else the first grid row of the field with a class (form, view, column in byte order) | grid |
| COLUMN_NAME, COLUMN_INDEX | the overlay row only | grid |
| UNBOUND_KIND | unbound fields only (`graphic` when not stated) | field |
| EVENTS | event names of the stored bodies (OnGetText, OnSetText, OnValidate, OnChange, OnGetDisplayText, OnCustomDrawCell), then those the overlay names | field / grid / field+grid |

Schemas 2 to 8 are read; an attribute whose column does not exist in the repository's schema is simply absent (a schema-4
repository has no grid captions, no unbound kinds).

**JSON.** One compact line (LF-terminated, 7-bit ASCII, non-ASCII as `\uXXXX`):
`{"verb":"describe","repo":"<path>","schema":8,"table":"ORDERS","form":null,"view":null,"fields":[{"field":"CUSTOMER_ID","order":1,"kind":"data","offer":"checked","type":"Integer","size":0,"precision":0,"scale":0,"attrs":{...},"source":{...}}],"remarks":[]}`.
`type` is the FireDAC / TFieldType name (SmallInt, Integer, LargeInt, Single, Float, Date, Time, DateTime, TimeStampOffset,
WideString, Bytes, Memo, Blob, Boolean, FMTBcd; empty when unknown). `size` is the character length of a WideString and
the byte length of Bytes; `precision` comes from the field's domain; `scale` is the absolute scale. A field kind the tool
does not know is reported as `data` with the remark `unknown FIELD_KIND n for T.F`.

**Text.** Without `--json`: `TABLE <name> schema <n> repo <path>`, one `FIELD <name> kind=.. type=.. size=.. caption="..." width=.. offer=..` line per field, then `REMARK` lines. Since 2.9 a field with stored event code is followed by one `EVENT <field>.<event> side=.. source=.. reason="..."` line per event, with `warning="..."` when code for the server uses the user interface: which side runs it ([[repo-event-side]]). The JSON document has the same as the list `event_sides`, only when `--event-sides` is given. The events of the dataset itself follow after the fields, without
a field name and with `fields="..."`: `EVENT BeforePost side=both ... fields="QTY"`.

**Long label and sensitive data.** `--field-marks` (2.15) adds the attributes `LONG_LABEL` and `SENSITIVE` to a field that has them,
in the text form as `long_label="..." sensitive="..."` ([[repo-field-marks]]). Without the switch the output is unchanged.

**Exit codes.** 0 ok; 1 the repository is missing, unreadable or not a repository; 2 a usage error (no `--table`, `--form`
without `--view` or the reverse, an unknown `--kinds` word) or an unknown table (the message lists the nearest table
names). Errors go to stderr as `drag-lint repo describe: <message>`; with `--json` stdout also carries
`{"verb":"describe","error":"<message>","exit":N}`.
