# export-texts

*All texts of a program in one table, for a translation or for reading them.*

`export-texts` collects every text a program can show from three places: the forms, the field repository and the code. It writes one table
that Excel opens. It needs no index, changes nothing in the project and sends nothing anywhere.

```text
drag-lint export-texts (--project <x.dproj|x.dpr|x.dpk> | --root <folder>) [--repo <repository>]
                       [--output <file.csv>] [--separator comma|semicolon|tab] [--skip-marked]
                       [--language <code>] [--only-open]
```

| option | meaning |
|---|---|
| `--project` | the project: its own units and the `.dfm` beside each. A `.dpr` is enough (Delphi 5) |
| `--root` | instead: every Delphi file below a folder |
| `--repo` | also the texts of this field repository |
| `--output` | the file to write; without it the table goes to the console |
| `--separator` | `semicolon` when your Excel puts everything into one column, `tab` for other programs |
| `--skip-marked` | only the texts for the user |
| `--language` | `de`: add the columns `translation_de`, `state_de` and `was_de` with the kept translations; needs `--project` |
| `--only-open` | with `--language`: only what is new, outdated or offered |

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
| `item` | the number in a list, or among the texts of a routine; empty when the text has a name |
| `max_length` | the longest text the origin can hold: 40 for the label of a field. A guide for the translation |
| `note` | what a translator should know: whose text it replaces, which forms show it too, and what must stay as it is: `keep %s, %d`. `%%` is one percent sign and stays doubled. `50%discount` alone is a percentage before a word and has no such note |
| `text_hash` | changes when the text changes |

A text that Excel would change when it opens the file (`=Price`, `007`, `3/4`, `Sept 5`) has one apostrophe in front.

## Translate in Excel

1. Write the table with `--output`: on the console, letters outside of ASCII come as codes. Use `--project`: with `--root`, two units of one name share keys.
2. When everything stands in one column, write the table again with `--separator semicolon`.
3. `--language de` puts a column `translation_de` at the right end: fill it. Do not change `key` and `text_hash`. The order of rows
   and columns is free.
4. A translation that begins with an apostrophe: type two of them (`''s avonds`). Excel takes one away.
5. Save as *CSV UTF-8 (Comma delimited)*. *CSV (Comma delimited)* writes `?` for Cyrillic or Chinese letters.

6. [import-texts](import-texts) checks the table and keeps the translations; [check-texts](check-texts) says later which are out of date.

A program that reads the file takes one apostrophe away only when this command would have put it there: `'=Price` is `=Price`, but `'s avonds`
stays, because Excel has already removed the first one when somebody entered the cell again.

## A key stays

The key does not change when somebody adds a control, moves a line or puts a new entry into a list. So the translation of an older table
still finds its text. When a text with a name was changed, `text_hash` differs: the translation is outdated.

| text | key |
|---|---|
| a property | `form:uMain/Button1/Caption` |
| on a frame | `form:uMain/Frame1.Label1/Caption` |
| a column of a grid | `form:uMain/DBGrid1/Columns[FieldName=QTY].Title.Caption` |
| an entry of a list | `form:uMain/ComboBox1/Items.Strings#h1f0c...` |
| a label of the repository | `repo:field/ORDERS.QTY/DISPLAY_LABEL` |
| a resourcestring | `res:uTexts/SNoOrder` |
| a text in a statement | `code:uMain/TMainForm.SaveClick/#h77ab...` |

An entry of a list and a text in a statement have no name, so their key holds the hash of the text: a changed text gets a **new key**. Its old
translation can only be offered: the key up to `#` and `item` say which text stood there. The second of two equal texts has `~2` at its end.
A new name for a unit, a component or a field gives a new key.

## Inherited forms and frames

Each form lists what its own file writes. A button that `TOrdersForm` takes from `TBaseForm` is listed once, at `TBaseForm`, with the note
`also shown by TOrdersForm`. When `TOrdersForm` has its own caption for it, that is a second text with the note `replaces "&OK" of uBase`.

## What is no text for the user

These rows are marked, not left out, because the program can be wrong: names of fields and tables, fonts, SQL, formats, values a control
stores, settings, addresses, numbers, texts of another build, lines of a log, and the caption `Label1` that RAD Studio wrote. A property it does not know counts as a text unless
its value looks like a name.

## Passwords

A password is written as `<masked>`, in every column: one in a connection or an address, one behind a word like *password*, and what the
program gives to something with such a name. The way is followed over variables, constants, parameters and results, and over the fields, properties and methods of a
class or a record: `Settings.DbWord := 'herbstwind'` in one unit and `Conn.Password := Settings.DbWord` in another one. In the notes a text in quotes is `'...'`.

Where the way is not certain, the word is not masked but named: an object whose class the program does not know, an entry of a string list, the default value of a parameter,
a resourcestring. The same goes for a password under a name that says nothing (`C_START = 'sommer2024'`). The answer then ends with a list:

```text
export-texts: 14 text(s) of the table can be a password, although no name says so. Look at them before you give the table to somebody:
  uLogin.pas:41  it looks like a password
  uMain.dfm:518  it looks like a password
  uSetup.pas:77  12 texts of this file, this is the first: it can come to something that holds a password
```

The list says where the word stands and nothing else of it: not how it begins, how long it is or what it is made of. In the table itself the word stands as it is. More than four words of one file that are there because of their way, or more than four entries
of one list, share a line with their number. Of the words that only *can* come to a password, most are harmless: names of fields that go through the same string list. It knows passwords many programs begin with, a word and a number, digits or signs for
letters, and letters, digits and signs mixed. Words that differ in their number only (`room101`, `room102`) count as names. It can name a harmless word, and it does not
find a password that is a plain word or has several words: read the table before you give it to somebody.

## Limits

- Not read: report files outside of the form file.
- The items of a `TTreeView` or `TListView` are read from the binary value of the form. When it is damaged, or of a version that is not known, the list is named, and the exit code is 2.
- A text put together with variables is one row with `{1}`, `{2}` for them; the note names them. What a loop builds, or a file or the database holds, is not there.
- A text in a branch this build does not compile (`{$IFDEF}`) is in the table, marked `not in this build`. In a unit with many nested blocks some can be missing.
- Where a text of the code goes is followed by names. When two units have a constant, a variable or a routine of one name, the uses clauses say which one is meant; a class member is
  followed in its class. Names in units with an include file, and members of an object whose class is not known, can still be mixed. When the place is not clear, it counts as a text and the note says `place on the screen not known`.

See also: [import-texts](import-texts), [check-texts](check-texts), [form-check](form-check) (`--text-growth` shows which texts no longer fit when they get longer), [font-report](font-report),
[Source code page](source-code-page).
