# export-texts

*All texts of a program in one table, for a translation or for reading them.*

`export-texts` collects every text a program can show from three places: the forms, the field repository and the code. It writes one table
that Excel opens. It needs no index, changes nothing in the project and sends nothing anywhere.

```text
drag-lint export-texts (--project <x.dproj|x.dpr|x.dpk> | --root <folder>) [--repo <repository>]
                       [--output <file.csv>] [--separator comma|semicolon|tab] [--skip-marked]
```

| option | meaning |
|---|---|
| `--project` | the project: its own units and the `.dfm` beside each. A `.dpr` is enough (Delphi 5) |
| `--root` | instead: every Delphi file below a folder |
| `--repo` | also the texts of this field repository |
| `--output` | the file to write; without it the table goes to the console |
| `--separator` | `semicolon` when your Excel puts everything into one column, `tab` for other programs |
| `--skip-marked` | only the texts for the user |

## Example

```text
drag-lint export-texts --project App.dproj --repo App.dlrepo --output texts.csv
```

Open the file in Excel and filter the column `no_user_text` for empty cells: these are the texts for the translator. The last line of the
answer says how many there are and how many are marked.

## The columns

| column | content |
|---|---|
| `key` | names the text for good, see below |
| `kind` | `form`, `form-list`, `repo-field`, `repo-grid`, `repo-value`, `repo-message`, `resourcestring`, `const`, `literal` |
| `text` | the text as the user sees it: no quotes, no `#252` |
| `no_user_text` | empty for a text of the user; else why it probably is none |
| `place` | `TMainForm > Panel1 > Button1: TButton`, `ORDERS.QTY`, `TMainForm.SaveClick` |
| `file`, `line` | where it stands; the file relative to the project |
| `property` | the property, the column of the repository or the constant |
| `item` | the number in a list |
| `max_length` | the longest text the place can hold: 40 for the label of a field |
| `note` | what a translator should know: whose text it replaces, which forms show it too |
| `text_hash` | changes when the text changes |

A text that Excel would change when it opens the file (`=Price`, `007`, `3/4`) has one apostrophe in front. Take one away when you read the
file with a program.

## A key stays

The key does not change when somebody adds a control, moves a line or puts a new entry into a list. So the translation of an older table
still finds its text. When the text itself was changed, `text_hash` differs: the translation is outdated.

| text | key |
|---|---|
| a property | `form:uMain/Button1/Caption` |
| on a frame | `form:uMain/Frame1.Label1/Caption` |
| a column of a grid | `form:uMain/DBGrid1/Columns[FieldName=QTY].Title.Caption` |
| an entry of a list | `form:uMain/ComboBox1/Items.Strings#h1f0c...` |
| a label of the repository | `repo:field/ORDERS.QTY/DISPLAY_LABEL` |
| a resourcestring | `res:uTexts/SNoOrder` |
| a text in a statement | `code:uMain/TMainForm.SaveClick/#h77ab...` |

An entry of a list has no name, so its key holds the hash of its text: a changed entry gets a new key. The second of two equal entries has
`~2` at its end. A new name for a unit, a component or a field gives a new key.

## Inherited forms and frames

Each form lists what its own file writes. A button that `TOrdersForm` takes from `TBaseForm` is listed once, at `TBaseForm`, with the note
`also shown by TOrdersForm`. When `TOrdersForm` has its own caption for it, that is a second text with the note `replaces "&OK" of uBase`.

## What is no text for the user

These rows are marked, not left out, because the program can be wrong: names of fields and tables, fonts, SQL, formats, values a control
stores, settings, addresses, numbers, lines of a log, and the caption `Label1` that RAD Studio wrote. A property it does not know counts as a text unless
its value looks like a name. A password in a connection is written as `<masked>`.

## Limits

- Not read: `.fmx` forms, report files outside of the form file.
- The items of a `TTreeView` or `TListView` are stored in binary. They are not in the table; each such list is named, and the exit code is 2.
- A text put together with variables is one row with `{1}`, `{2}` for them; the note names them. What a loop builds, or a file or the database holds, is not there.
- Code in a branch this build does not compile (`{$IFDEF}`) is not read.
- Where a text of the code goes is followed by names. When that is not clear, it counts as a text and the note says `place on the screen not known`.

See also: [form-check](form-check) (`--text-growth` shows which texts no longer fit when they get longer), [font-report](font-report),
[Source code page](source-code-page).
