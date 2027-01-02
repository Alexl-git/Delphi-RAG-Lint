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

The picture is drawn from the numbers in the form file: position, size, caption and font. Edit fields, grids and other controls are plain boxes, and colours, large images and data are
missing. Since 2.12 buttons and tabs show their picture, from `Glyph` or from an image list (`TImageList`) of the same form; an empty frame stands for a picture that is not in the file.
A text whose font or place is not known is left out. A finding whose control has no known place stands in the list with the reason.

Text and binary `.dfm` files give the same picture. Inherited forms and frames are shown with everything their ancestors give them.

## In RAD Studio

* `drag-lint > Form Check > This form` checks the form in front, also when its unit is on screen. A form with unsaved changes is saved first, after a question, because the check reads the file.
* `drag-lint > Form Check > All forms of the project` checks every form of the active project, as the files are on disk.

The page opens in the drag-lint Chart window and follows the light or dark theme. Click the line number of a finding: the form opens in the designer and the control is selected. A
form that RAD Studio shows as text, or that has no unit, opens as text at that line. The project needs an index; each command brings it up to date first.

What can be repaired shows [form-realign](form-realign): `drag-lint > Form Check > Realign preview`.

## What if

```text
drag-lint form-check --project App.dproj --font-change "Tahoma:8=Segoe UI:9" --html forms.html
drag-lint form-check --project App.dproj --scale 150 --text-growth 30 --html forms.html
```

Shows what another font, another screen scaling or longer texts would do, without writing anything. The pictures show the changed forms. Each finding is `new` (the change makes
it), `kept` (it is there already) or `unsure` (the control could not be judged before). Findings that go away are listed below the others.

Step by step, with the repair and the way back: [Check all forms before you change the font](check-forms-before-font-change).

* `--font-change "Old=New"` replaces the name everywhere; `"Old:8=New:9"` also changes the size of the places that have size 8.
* `--text-growth 30` makes each caption 30 % longer with its own characters.
* `--language de` shows the captions in German, as [import-texts](import-texts) keeps them beside the project, so it needs `--project`. Captions without a translation stay as they are;
  the notes say how many. Entries of lists and titles of grid columns that lie in a collection are not tried. An outdated translation is shown too.
* `--scale 150` gives the form the numbers it has on a screen with 150 %.

Only the forms of the project itself are looked at, with the rules that can compare a form with its change; the others are named in the notes. Controls that are docked or anchored
are not moved again after the change. A form the change does not touch is shown as it is, without its findings.

## The form after loading

```text
drag-lint form-check --project App.dproj --target-compiler 5 --html forms.html
drag-lint form-check --project App.dproj --target-compiler 5 --font-as "Segoe UI Variable Text=Segoe UI" --html forms.html
```

Since 2.15. Delphi 5 multiplies the controls of a form when it loads it and `TextHeight` does not fit the font. For a project of Delphi 5 or older, Form Check draws and judges the
form after this step and says by how much. The index knows the Delphi of a project; `--target-compiler` names another one. For Delphi 13 nothing changes: it does not use the value. What the versions
between them do was not measured; Form Check then shows the numbers of the file and says so. More: [Forms that Delphi multiplies when it loads them](visual-scaled-at-load).

`--font-as "Missing=Installed"` measures an installed font in the place of one that is not on this PC. Use it when the program brings its own font, or when Windows replaces it.

## In the DL Console

The page **Form Check** does the same with the mouse: pick the change, press **Check**, and choose a form in the list to see its picture and its findings. A double click on a
finding opens the form file. **Cancel** ends a long check.

Since 2.20 **Delphi version** says which Delphi loads the forms (`--target-compiler`); Check and the repair use it. **Fonts missing here, measured as** takes `Missing=Installed`, several with
`;` between them (`--font-as`); only Check uses it.

**Preview repair** shows what [form-realign](form-realign) would do for the chosen form, or for all of them when the row `All forms` is chosen. It writes nothing. **Write repair**
names each form file and asks; only these files are written, each with a backup beside it. If one of them was changed since the preview, nothing is written.

## Options

| Flag | Meaning |
|---|---|
| `<form>` | a form file, or its unit; the index that holds it is found by itself |
| `--project <file>` | all forms of the project |
| `--db <file>` | the same, with the index named directly |
| `--form <name>` | with `--project` or `--db`: only the form with this name or unit name |
| `--library-db <file>` | the index of the component libraries; `none` works without one |
| `--html <file>` | write the page |
| `--pages <folder>` | write a page for each form, also without findings |
| `--font-change`, `--scale`, `--text-growth`, `--language` | see "What if" |
| `--target-compiler`, `--font-as` | see "The form after loading" |
| `--json` | the findings as JSON, schema `form-check/1`, with the rectangle of each control in pixels of the form |

Without `--html` and `--json` the findings are printed as text. The exit code is 0 with and without findings, 1 when the check could not run, 2 for a wrong call, a missing index,
an unknown form, or a form that was not read to its end, 3 for an unknown flag.

## Forms that cannot be read

A form file is read as text in ANSI, UTF-8 or UTF-16, and as a binary form of every Delphi version from 5 on. A file that is empty, cut off or damaged is named with the
reason, in the text, on the page, in the JSON (`not_read`, `partly_read`) and on stderr, and the exit code is 2. The other forms are checked all the same. *Only partly read*
means that a part is missing: a line of the form is damaged, or the form inherits from a form (or carries a frame) that was not read to its end. Findings on such a form can be
missing or wrong.

Delphi itself cannot load a form in UTF-16. It is checked here, but no command writes it: save it as ANSI or UTF-8 first.

## A font that is not on this PC

When a form, or the change you try, names a font that is not installed here, the first line of the answer says so (`warning:` in the text, `missing_fonts` in the JSON). Windows then draws another font,
and sizes and cut-off texts of these controls are not reliable. Install the font before you change the form: [Fonts too small to read](font-sizes).

## Possible places

Since 2.11. Some places look wrong in the form file, but the program can change them before anyone sees them. They are no findings, and they are not counted as such. They have a list of
their own, so that you can look yourself:

```text
  possible, look yourself: line 40 [dfm-text-cut] Total (TLabel, fixed size): the text 'Sum of all orders' is 84 px wide and has room for 40 px: 44 px of it are cut. Not certain: code sets its text.
Form Check: 3 finding(s) in 2 form(s), 60 rule(s); 5 possible place(s) to look at yourself
```

The usual reasons:

* code shows or hides the control, sets its size or its text, or hands it to a routine. Since 2.12 the text and the condition are read where that is possible, and the place becomes
  a finding or goes away;
* the caption is a place holder that the program replaces;
* the font is not installed on this computer, so another one was measured;
* the control beside it has an unknown class, or draws without a window of its own, so it is not known what shows through.

On the page each form has them in a list to open, in the JSON they are in `possible`. `lint-all` does not report them, and form-realign does not repair them. With a what-if change
the list is left out.

## Controls that were not judged

No finding does not always mean that a control is in order. Some controls the rules would look at, but cannot judge: the class is not known, the size is not in the form file, the class draws in its
own way. Since 2.11 they are named with the reason, in the text (`not judged:`), on the page and in the JSON (`not_judged`), also for a form without findings:

```text
  not judged: NoFont: font No Such Font 77 is not installed on this machine
```

The text and the page name the first five controls of a reason, the JSON all of them. This covers the rules for cut texts, for overlaps and for controls outside their parent ([which ones](visual-outside#not-judged)). Kinds of
controls that no rule looks at are not listed.

A line with the totals says how much of the forms was looked at (in the JSON: `texts`, with all reasons):

```text
texts: 13 measured, 9 compared in height only (data, or a text the program sets), 12 not measured (5: code sets its size; 4: ...)
```

*Compared in height only* means: what will stand there is not known, but a line of the font must fit. *Not measured* is the number to look at before you trust a report without findings.

## Which rules

All rules of the category `visual`, also those that are off in `lint-all`: `drag-lint rules --category visual` lists them, and the page names them at its end. The findings are the
ones of `lint-all` with the same rules, so your configuration and your reviews count. What the rules for cut texts measure: [Texts that do not fit their control](visual-cut).
