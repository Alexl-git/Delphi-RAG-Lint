# import-texts

*A translated table comes back: every row is checked, the good ones are kept in one text file for each language.*

`import-texts` reads the table that [export-texts](export-texts) wrote and a translator filled. It shows what it would do and writes only with
`--apply`. It writes one file and never a source, a form or the repository. It needs no index and sends nothing anywhere.

```text
drag-lint import-texts --project <x.dproj|x.dpr|x.dpk> --language <code> (--from <table.csv> | --undo)
                       [--repo <repository>] [--output <file.csv>] [--clear-empty] [--remove-gone] [--apply]
```

| option | meaning |
|---|---|
| `--project` | the project the table was made from |
| `--language` | `de`, `pt-BR`: the column `translation_de`, and the name of the file |
| `--from` | the table |
| `--repo` | the field repository, when the table was made with it |
| `--output` | also write the refused rows and the warnings into a table: row, result, reason, key, text, translation |
| `--clear-empty` | an empty translation deletes the kept one; without it, it changes nothing |
| `--remove-gone` | delete translations whose text is no longer in the program |
| `--undo` | take the last import back (one step) |
| `--apply` | write; without it you see the plan |

## The way of a translation

```text
drag-lint export-texts --project App.dproj --language de --skip-marked --output texts.csv
   (the translator fills the column translation_de in Excel and saves as CSV UTF-8)
drag-lint import-texts --project App.dproj --language de --from texts.csv
drag-lint import-texts --project App.dproj --language de --from texts.csv --apply
   (the program changes)
drag-lint check-texts  --project App.dproj --language de
drag-lint export-texts --project App.dproj --language de --only-open --output open.csv
```

## What is refused

A refused row is named with its row number as Excel counts, the reason and the text. The other rows are taken. Exit code 1.

| the translation | why |
|---|---|
| `%d von %s` for `%s of %d` | the program would stop with an error. The answer says what to write: `%1:d von %0:s` |
| `nur %s` for `%s of %d` | a value is missing |
| `100% sicher %s` | a single `%` cuts the text: write `%%` |
| `50%steuer` for `Half of it` | `%s` would be a placeholder. A percentage is free where the text has one too: `5%-Schritte` for `5% steps` |
| `{1}` missing or once more | it stands for a part the program puts in |
| `&Si&chern` | a caption has one key; `&&` is the sign itself |
| `#NAME?`, `04-Mar`, `1.2E+19` | the spreadsheet made a formula, a date or a number of it: type an apostrophe in front |
| a `?` the text does not have, in a file that is not UTF-8 | a lost letter |
| two rows of one key with different words | nobody knows which one is meant |
| a key that is not in the program | the text is gone. When its words stand at exactly one other place, the translation goes there |
| something like a password | it is not repeated in the answer or the report. A word with digits that stands in the text, `(BLOBS=1?)`, may stand in the translation, also with an ending (`2FA-Code`) or with other letters between the same signs (`(Felder=1?)`); so may a number of the text with a word behind a hyphen (`8-stellig` for `8 digits`). A good translation that is refused all the same: write it in other words |

Only a warning: the `&` is missing, the translation is longer than the origin can hold, it has another number of lines or other blanks at the
ends, another width (`%.1f` for `%.2f`), the `%d` of a text like `50%discount` is not there, or the text probably is none for the user.

A whole file is refused (exit code 2, nothing is written) when it is a workbook, its letters are stored in a code page of Windows, a column is
missing, or fewer than half of its rows belong to this program.

## Old and offered translations

`export-texts --language de` adds three columns: `translation_de`, `state_de` and `was_de`.

| state | meaning |
|---|---|
| `new` | no translation yet |
| `ok` | the translation was made for this text |
| `outdated` | the text was changed; the old translation stands there, and `was_de` has the old text |
| `offered` | this text has none, but another translation may fit: the one of the changed text at the same place, or of the same words elsewhere |

An `outdated` or `offered` translation that comes back as it was is **not taken**. Change it, or write `ok` into the state when it fits.

A text without a name (an entry of a list, a text in a statement) has a new key when it is changed, so its old translation can only be offered.
A renamed component, class, routine, unit or field keeps its translation:

* when exactly one text went and one came with the same words, or
* when the words stand at many places (`Cancel`), and only one of the new ones has the old key but for one name.

A renamed unit is known by its texts: two or more of them stand in a new unit at the same places. Its other texts go along; one that was changed in the same step is offered its old
translation. When two new places can be meant, nothing is taken. A table that was exported before the rename can still be imported.

## The file

`_DL-REPO\App.de.po` beside the project. Commit it with the sources. `App.de.po.undo` beside it holds the content before the last import; do not
commit that one.

The file is **PO-like**: it looks like the files of the gettext tools, with several lines for each text, sorted by key, without dates and
numbers, so that a version control system can merge the work of two people. No real PO program has opened it so far. Try yours on a copy.

```text
#. TMainForm > btnSave: TButton
msgctxt "form:uMain/btnSave/Caption"
msgid "&Save"
msgstr "&Sichern"
```

A mark `#, fuzzy` that somebody sets makes the translation `outdated` until it is confirmed. Other comments stay.

## Exit codes

| code | meaning |
|---|---|
| 0 | every translation can be taken, or was |
| 1 | rows are refused, or the file of the language is damaged or cannot be written |
| 2 | wrong arguments, the table cannot be used, or a source file was not read to its end |
| 3 | unknown option |

## Limits

- The program does not show the translations: this is the work of a later step.
- Whether a translation fits into its control is not checked here; see [form-check](form-check) with `--text-growth`.
- Two people who import into one file on one PC at the same time: the second one is refused and runs the import again.
- A table that export-texts made from a folder, without a project, has no languages: the file needs a project to lie beside.

See also: [export-texts](export-texts), [check-texts](check-texts).
