# Fonts too small to read, and fonts that are not on this PC

Since 2.12. Four rules of the category `visual`, all **OFF**, without an autofix. They draw the letters of each font in the size the form or the code gives it and count the
pixels. No form is opened, and no library index is needed, so a Delphi 5 program works too.

```text
drag-lint lint-all --db App.sqlite --enable font-too-small-to-read,font-size-not-in-font,font-not-made-for-size
drag-lint form-check --project App.dproj --html forms.html
drag-lint font-report --project App.dproj --html --output fonts.html
```

Form Check runs all four by itself. A wrong and a right example of each rule: `drag-lint explain <id>`.

| Rule | Severity | Reports | One finding per |
|---|---|---|---|
| `font-too-small-to-read` | hint | the small letters are lower than those of Tahoma 8 | form, font and size; in code: per statement |
| `font-size-not-in-font` | hint | a bitmap font in a size it does not have | form, font and size |
| `font-not-made-for-size` | hint | a font for headings at the size of a text, one for small texts at a large size, a light font with strokes too thin for the size | form, font and size |
| `font-not-on-this-pc` | hint | a form or code names a font that is not installed here | font |

## The size in points does not tell it

Two fonts of 8 points are not equally large. The height of the small letters on a screen without scaling (96 dpi), in pixels:

| | 7 pt | 8 pt | 9 pt | 10 pt |
|---|---|---|---|---|
| Tahoma | 5 | **6** | 7 | 7 |
| Segoe UI | 5 | 6 | 6 | 7 |
| Calibri, Carlito | 4 | 5 | 6 | 6 |
| Courier New | 4 | 5 | 6 | 6 |
| Times New Roman | 5 | 5 | 6 | 6 |

The limit is 6 pixels. Microsoft names Tahoma 8, Segoe UI 9 and, for Windows 11, 12 pixels (9 points) as the size of a normal text, and all of them reach it. The sources and the
numbers of 87 fonts are in `docs/research/font-sizes-2026-12`. So `Calibri 8` is reported, with the size that is enough:

```text
Calibri 8 pt in 2 control(s) (NameLabel, CityLabel): its small letters are 5 pixels high at 96 dpi, those of Tahoma 8 are 6.
Calibri 9 pt gives 6. What then no longer fits: drag-lint form-check "Orders.dfm" --font-change "Calibri:8=Calibri:9".
```

A larger font needs more room. The command at the end shows which texts are cut off with it; see "What if" in [Form Check](form-check).

`dfm-font-too-small` looks at the points only (below 8). When both rules are on, only the measured one speaks.

**The same on every PC.** Sizes count at 96 dpi whatever the screen is, letters are drawn without smoothing, and a font that is not installed is taken from the table; the message
then says so. ClearType changes the edges of letters, not their height.

**Silent:** a copyright line, a version, a legal note; a sign font such as Wingdings, and a caption without a letter; a hidden control; a control whose font code sets (the statement in the
code is looked at instead); a caption in capitals that are as high as those of Tahoma 8; a canvas; a font that is neither here nor in the table.

**Constants in code (since 2.13).** `Label1.Font.Size := SMALL_SIZE` counts like a number, and so do `BASE_SIZE - 2` and `-(PIXEL_SIZE)`. The constant can stand in the unit
itself or in one that it uses, and may be built from other constants. The message says where the value comes from: `The size is BASE_SIZE - 2, with BASE_SIZE = 9 (uSizes.pas, line 10)`.
A name that is also a variable, a parameter, a field or a property of the unit, that is assigned to, or that two used units declare with different values is not known, and the rule stays silent.
**Sizes that code works out (since 2.16).** `Label1.Font.Size := Label1.Font.Size - 2` and `Label1.Font.Size := Font.Size - 2` start from the size in the form file, and `MulDiv(-12, 3, 4)` is
calculated: `The size is Label1.Font.Size - 2, with Label1.Font.Size = 9 (uMain.dfm, line 14)`. The size of the form file counts only when this statement is the one place that changes that font and the
fonts it comes from, and when the control is not handed to a routine. If the statement runs more than once, the size of the first time is judged. `Round`, a member and the size of a font in another form are not known.

A form that sets its own `Font.Size` in code is not judged by its form file, because the file no longer says which size its controls get.

## Bitmap fonts

`MS Sans Serif`, `MS Serif`, `Courier`, `System`, `Fixedsys` and `Small Fonts` hold pictures of their letters in a few sizes. `MS Sans Serif` has 8, 10, 12, 14, 18 and 24 points. In 9 points Windows
shows the letters of 8, so the setting changes nothing; in 16 points it enlarges smaller letters, and they get steps. Take one of the sizes, or a font with outlines (Tahoma,
Courier New).

## A font that is not on this PC

Windows does not say that a font is missing. It draws another one, and the form looks almost right.

> Anna chooses the company font *Acme Sans* for a dialog. It is on her PC, everything fits.
> Ben opens the same form. He does not have *Acme Sans*, Windows shows Arial. A button text looks cut off, he widens the button and saves. A label with `AutoSize` now stores the width of
> Arial. At Anna's PC the dialog is wrong.

What each of them can do:

1. **Anna**, before she commits: `font-not-from-windows` (see [font rules](font-rules)) reports *Acme Sans* on her PC too, because it asks which fonts come with Windows, not which are installed. The
   message says that other developers and customers may not have it.
2. **Ben**, before he changes the form: `font-not-on-this-pc`, or Form Check, which says it in its first line. The message names the font Windows draws instead and, when the table has the font,
   the real height of its letters. He installs the font first.
3. **Both**: agree on a list. `allowed_fonts` in `drag-lint-lint.json` belongs in version control. With `font-not-from-windows` on, a font in the list is silent and any other is reported, the same on
   each PC and on the build server. `font-report` writes the list once:

```text
drag-lint font-report --project App.dproj --allowed-fonts drag-lint-lint.json
```

A settings file that is there is not changed; the text to add is shown. Take out of the list what is there by mistake.

`font-not-on-this-pc` depends on the PC, so leave it off on a build server and in a baseline. It knows the names Windows replaces (`MS Shell Dlg`, `Helv`), `Default` of the VCL, the old bitmap fonts,
names in another language, `@` names for vertical text and fonts installed for one user. Code that asks for a font before it uses it is silent. A font the program loads itself
(`AddFontResource`, `$R`) is reported with that remark: in the designer it is missing all the same. A name with an installed neighbour gets a hint: *Segoe UI Variable* does not exist
for a Delphi form, *Segoe UI Variable Text* does.

**In RAD Studio** you need no rule for this: when you open a form that names a font this PC does not have, drag-lint writes one line in the message view, for example
`drag-lint: uMain.dfm names fonts that are not on this PC: Nowhere Sans (drawn with Arial). Form Check shows the places.` The file is read in the background, so opening takes no longer.

drag-lint never copies a font and gives no advice to do it: the licence of the font decides.

## In the report

[font-report](font-report) shows the letters of each font and size of the program as Windows draws them, with Tahoma 8 below, the heights at 100, 125, 150 and 200 %, and the fonts your colleagues need.

## Measured on real forms

25 sets of form files: applications, component libraries with their demos, and the forms of RAD Studio, some of them from the time of Delphi 5. A copy of a form counts once.

| Rule | Different findings | Sources with a finding | Read | Right |
|---|---|---|---|---|
| `font-too-small-to-read` | 65 | 13 | 23 from 13 sources | 23; 14 of them are a log or a source text in Courier New 8 |
| `font-size-not-in-font` | 28 | 11 | 19 from 11 sources | 19; in 17 of them Windows draws the nearest size, so only the setting is wrong |
| `font-not-made-for-size` | 43 | 3 | 21 | 21; all name Segoe UI Variable Display, in three programs of one company, so this says little about other code |
| `font-not-on-this-pc` | 13 | 5 | 13 | 13; four are names no PC has: `Segoe UI Variable`, `LMS Shell Dlg 2`, a blank at the end |

Reading them found a mistake that is repaired: a form saved at 120 dpi was converted by pixels, so 8 points looked like 7.5.

They are off because the findings are right but not always worth a change, such as a log window in Courier New 8. No code of these sources gives a control of a form
file a size below the limit; the check of code is proved by tests only.

**Sizes from constants (2.13).** They are rare. GExperts, JVCL, JCL, Orpheus, Essentials, the sources of RAD Studio and those of DevExpress have 24 different statements that take a font
size from a constant. 20 were read and all values are right. None is too small, so the rule found nothing new in these sources; that it finds
them is proved by tests. In JVCL 135 of 318 sizes in code are only known at run time.

## Not covered

* FireMonkey forms, reports, and text drawn with `Canvas.Font`.
* A size that code works out while the program runs: `Font.Size - 2`, `MulDiv(...)`, a variable, a setting of the user.
* Weight and colour: a pale grey text can be hard to read at any size; see `dfm-text-low-contrast` in [letters, colours and fonts](visual-ideas).
* The line RAD Studio writes when you open a form (above) looks at the form file only: a font that comes from an ancestor form or from code is found by Form Check.