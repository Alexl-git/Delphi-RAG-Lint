# Form Check

Since 2.10. `form-check` looks at the forms of a project without starting them. It runs every rule of the category `visual` and shows each finding as a numbered frame in a
picture of the form.

```text
drag-lint form-check --project App.dproj --html forms.html
drag-lint form-check OrderForm.dfm --html order.html
```

The first command checks all forms, the second one a single form. Both only read. The project needs an index (`drag-lint index --project App.dproj`), and the index of the
component libraries tells what a control is; without it the check says less.

## The page

* Above, the forms with findings and how many each has.
* For each of them the picture and the list. Click a number in the list to go to its frame, click the frame to go back to the list.
* A form with a page control has one picture as it opens and one for each other page with a finding.
* A control outside its parent, or outside the form, is cut in the picture as on the screen; its frame is drawn whole.
* When you check one form, its picture and all its pages are shown, even without a finding.

The picture is drawn from the numbers in the form file: position, size, caption and font. Edit fields, grids and other controls are plain boxes, and colours, images and data are
missing. A text whose font or place is not known is left out. A finding whose control has no known place stands in the list with the reason.

Text and binary `.dfm` files give the same picture. Inherited forms and frames are shown with everything their ancestors give them.

## In RAD Studio

* `drag-lint > Form Check > This form` checks the form in front, also when its unit is on screen. A form with unsaved changes is saved first, after a question, because the check reads the file.
* `drag-lint > Form Check > All forms of the project` checks every form of the active project, as the files are on disk.

The page opens in the drag-lint Chart window and follows the light or dark theme. Click the line number of a finding: the form opens in the designer and the control is selected. A
form that RAD Studio shows as text, or that has no unit, opens as text at that line. The project needs an index; each command brings it up to date first.

What can be repaired shows [form-realign](form-realign): `drag-lint > Form Check > Realign preview`.

## Options

| Flag | Meaning |
|---|---|
| `<form>` | a form file, or its unit; the index that holds it is found by itself |
| `--project <file>` | all forms of the project |
| `--db <file>` | the same, with the index named directly |
| `--form <name>` | with `--project` or `--db`: only the form with this name or unit name |
| `--library-db <file>` | the index of the component libraries; `none` works without one |
| `--html <file>` | write the page |
| `--json` | the findings as JSON, schema `form-check/1`, with the rectangle of each control in pixels of the form |

Without `--html` and `--json` the findings are printed as text. The exit code is 0 with and without findings, 1 when the check could not run, 2 for a wrong call, a missing index
or an unknown form, 3 for an unknown flag.

## Which rules

All rules of the category `visual`, also those that are off in `lint-all`: `drag-lint rules --category visual` lists them, and the page names them at its end. The findings are the
ones of `lint-all` with the same rules, so your configuration and your reviews count. What the rules for cut texts measure: [Texts that do not fit their control](visual-cut).
