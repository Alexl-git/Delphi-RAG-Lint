# font-replace

Replaces one font by another in the forms and the code of a Delphi project.

[font-report](font-report) shows which fonts a project uses. When one of them has to go, `font-replace` finds every place
that sets it, shows them, and changes them when you say so. It reads text and binary `.dfm` files and needs no index. With an index of the project it also tells you which texts the new font would cut.

The whole way, from the first look to the repair: [Check all forms before you change the font](check-forms-before-font-change).

## Preview first

```
drag-lint font-replace --project App.dpr --from "Arial" --to "Segoe UI"
```

This writes nothing. Each place is shown with its file and line, the old and the new font, and what depends on it:

```
  C:\Work\Base.dfm:7
    BaseForm.Font: 'Arial' -> 'Segoe UI'
    id: Base.dfm|BaseForm.Font
    also takes the new font (2): Child.dfm ChildForm; Grand.dfm GrandForm
```

Add `--apply` to write:

```
drag-lint font-replace --project App.dpr --from "Arial" --to "Segoe UI" --apply
```

All files are written, or none. Each changed file gets a backup beside it, `<file>.before-write-dfm-<time>`, or in the folder that `--backup-dir` names. If another program
holds a file, or a file is read-only, it is named, nothing is written and the exit code is 2.

Save your files in RAD Studio before you apply: the command sees what is on the disk.

## Options

| Flag | Meaning |
|---|---|
| `--project <file>` | the project's own units and forms. A `.dpr` needs no `.dproj`, so Delphi 5 projects work |
| `--root <folder>` | every Delphi file below a folder |
| `--from "<font>"` | the font to replace, spelled as in your sources. May be given several times, see [several fonts](#several-fonts-in-one-run) |
| `--to "<font>"` | the new font, at most 31 characters (the limit of Windows) |
| `--size-map "8=9,10=10"` | also change sizes, in points |
| `--include-alike` | also replace other spellings, such as `ARIAL` for `Arial`. Without it they are only mentioned |
| `--select <file>` | change only the places named in the file |
| `--db <index>` | the index of the project for the [check of the forms](#does-every-text-still-fit). Without it the index of `--project` is used, when there is one |
| `--library-db <index>` | the library index for that check. Without it the one of the settings is used |
| `--fail-on-new-visual` | write nothing and exit 2 when a text that fits now would be cut or covered, or when that cannot be checked |
| `--apply` | write |
| `--backup-dir <folder>` | with `--apply`: keep the backups in this folder and not beside the files |
| `--json` | the plan as JSON, schema `font-replace/1` |
| `--preview-json` | the changed lines, schema `refactor-preview/1` |
| `--html` | the plan as a page with a box per place |
| `--output <file>` | write the text, JSON or page to a file |

## Several fonts in one run

Since 2.13. Old programs often have many fonts that should become one. Name each with its own `--from`:

```
drag-lint font-replace --project App.dpr --from "Arial" --from "MS Sans Serif" --from "Tahoma" --to "Segoe UI" --apply --backup-dir C:\Backup\Fonts
```

There is one plan, one selection and one backup per file, also when a form had all three fonts. `--size-map` and `--include-alike` count for each
of them.

The folder of `--backup-dir` is made when it is not there. A file keeps its folders below it: `Forms\Main.dfm` of the project becomes
`C:\Backup\Fonts\Forms\Main.dfm.bak`. A file outside the folder of the project is kept below `outside`, with its whole path. A backup never replaces an
older one: the next one is `Main.dfm.2.bak`.

## Sizes

Every place keeps the size it has. Two fonts of the same size can look larger or smaller, so you may want another size with
the new font. `--size-map "8=9"` gives 9 points to each place that sets the old font together with 8 points. A form that sets
only the font name, or only a size, keeps its size.

## Where a font is changed

A font is changed where its name is **written**, once:

* **In the form that sets it.** Inherited forms and forms that use a frame take the new font by themselves. They are listed under
  *also takes the new font*. Those that set a font of their own keep it, and are listed under *does not take it*.
* **In the code**: `Label1.Font.Name := 'Arial'`.
* **At the constant**, when the code uses one. If the constant is also used for something else, it is not changed unless you choose it.

`ParentFont`, and controls that change only the style, are explained in a note at the place.

## What it cannot decide

These are listed with the reason, and never changed:

* a name that is made while the program runs: `Label1.Font.Name := BestFont('Arial')`
* a font copied from another one: `Label1.Font := Edit1.Font`
* the name in any other text, such as a caption or a list of fonts

A font name that your program stores outside the sources (registry, INI file, report file) is not looked for. Comments are
left alone. FireMonkey forms are not read.

## Choosing places

Write the ids you want into a file, below the `# plan` line at the end of the preview:

```
# plan 3f9c0a51
Base.dfm|BaseForm.Font
Names.pas|const cTitleFont
```

```
drag-lint font-replace --project App.dpr --from "Arial" --to "Segoe UI" --select chosen.txt --apply
```

If a file or an option changed since that preview, nothing is written and the command asks for a new choice.

### In RAD Studio

1. Choose `drag-lint > Reports > Fonts of the project`, select a font and press **Replace this font...**.
2. Name the new font. Sizes stay unless you fill in the second field, for example `8=9`. Press **Show places**.
3. The next page shows every place with a box. Untick what you want to keep and press **Replace selected**.
4. A window shows the changed lines, file by file. Press **Apply**, then **Yes**. **No** writes nothing.

A file whose editor has unsaved changes is named and nothing is written: save it and press **Apply** again. After the change
RAD Studio reloads the open files that were changed, and the page shows the places that are left.

A form that is open in the designer must be closed first, changed or not, when it is changed by the replacement, when it inherits from a
changed form, or when a changed frame stands on it: saving it later could write the old font back. **Apply** then writes nothing and names
the forms: `close these forms first`. Close them and press **Apply** again. Other forms can stay open. The project index says which forms
belong together; if it is missing or older than the files, every open form is named.

### In the DL Console

In the [DL Console](dl-console), open the project, go to the **Charts** tab and pick **Project: Replace a font**. Type the old font
under **Font** and the new one under **to**, and press **Show**. Untick what you want to keep and press **Replace selected**. The
console shows the command and asks before it runs. Sizes stay unless you fill in **Sizes**, for example `8=9`. In the page of **Project: Fonts**,
**Replace this font...** brings you to the same place with the font filled in.

In a browser the page has **Show the selection** instead: it gives you the text for `--select`.

## Warnings

A warning is something Windows proves on the computer that runs the command:

* the new font does not have the character set of the place
* the new font has no glyph for a character in the text of the control
* the caption of a control is wider than the control with the new font, and was not before

If the new font is not installed there, a note says so and there are no warnings of this kind.

## Does every text still fit?

When the project has an index and there is a library index, each form that takes the new font is tried with it in memory. A label, button,
check box or group box whose text is cut then, and is not cut now, becomes a warning at the place that changes the font:

```
    WARNING: Main.dfm:14 LblCustomer (TLabel, fixed size): the text 'Customer number' is 121 px wide and has room for 90 px: ... [dfm-text-cut]
```

This includes controls that only follow the font of their form, and inherited forms and frames. What is cut already is not named. The line
`form check:` says how many texts there are, or why the check did not run.

`--fail-on-new-visual` turns the warnings into a stop:

```
drag-lint font-replace --project App.dproj --from "Tahoma" --to "Segoe UI" --fail-on-new-visual --apply
```

If one text would be cut or covered, nothing is written and the exit code is 2. It also stops when the forms cannot be checked, for example
without an index or when the new font is not installed. The preview stays the default: without `--apply` nothing is ever written.

Not checked: whether a label now reaches under another control, whether an aligned label pushes the controls below it down, texts
that code sets, and classes whose drawing was not measured.

**TextHeight.** Many forms store `TextHeight`. `font-replace` leaves it as it is. Delphi 13 reads the value and does not use it, so the
form keeps its size; this was measured. Delphi 5 and older multiply every control when they load the form and the value does not fit the new
font: for a project of such a Delphi each form with a wrong `TextHeight` gets a warning with the factor and the right value
([Forms that Delphi multiplies when it loads them](visual-scaled-at-load)). The versions between them were not measured, so look at one form first.

## What stays the same

Each file keeps its encoding, byte order mark and line ends. A UTF-16 unit is changed as well; a UTF-16 `.dfm`
that names the font stops the change with that reason: save the form as UTF-8 first. A binary `.dfm` stays binary: only the font value (and size) and the length
in its header change, so forms of old Delphi versions work too. A damaged form is named and left out.

## Take it back

Since 2.16 `drag-lint undo-change --in <file>` gives every file of the change its old bytes, see [undo-change](undo-change).

## Exit codes

0: shown, or applied. 1: writing failed; the files have their old content again. 2: wrong arguments, or the plan cannot be applied and
nothing was written, also because of `--fail-on-new-visual`; or the plan was shown or applied and a file was not read to its end: it is named.
3: unknown flag.
