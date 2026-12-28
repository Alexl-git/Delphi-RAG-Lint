# Colours for light and dark

Since 2.10. Nine rules of the category `visual` about colours that do not follow Windows, a VCL style or a DevExpress skin. `dfm-colour-half-pair` and `dfm-text-low-contrast` are **ON**, the others are **OFF**. No autofix. Nothing is opened or painted: the
rules read the form files and the code.

```text
drag-lint lint-all --db App.sqlite --library-db library-Win32-D13.sqlite --enable dfm-colour-fixed,colour-fixed-in-code
```

A wrong and a right example of each rule: `drag-lint explain <id>`.

| Rule | Default | Reports | One finding per |
|---|---|---|---|
| `dfm-colour-half-pair` | **ON** | a fixed background without a fixed text colour, or the reverse | form |
| `dfm-text-low-contrast` | **ON** | text and background are too close | control |
| `dfm-colour-fixed` | OFF | black, white or a grey for which a system colour exists | form |
| `dfm-colour-pair-mixed` | OFF | two system colours of different pairs | form |
| `dfm-colour-ignored-by-style` | OFF | a colour the VCL style of the program never shows | form |
| `dfm-skin-differs` | OFF | a DevExpress control with another skin than the skin controller | form |
| `colour-fixed-in-code` | OFF | code gives a control a fixed colour | routine |
| `paint-colour-half-pair` | OFF | an owner-draw handler sets only one of the two colours | routine |
| `paint-colour-not-styled` | OFF | painting with `clWindow` in a program with a VCL style | routine |

The first six run in `lint-all` only. A place is reported by one rule: a control that one of the others names is left out by `dfm-colour-fixed`, and a number such as `$00A5FFA5` in a
paint routine belongs to `component-hardcoded-color` when that rule runs.

## Why half a pair is worse than none

An edit with a yellow background looks right in the light theme. The text colour comes from Windows, so nobody notices that it is missing. In a dark style the text turns white, the
background stays yellow, and the field cannot be read.

| | Light | Dark style |
|---|---|---|
| no colour set | black on white | white on dark |
| both set: yellow and black | black on yellow | black on yellow |
| only the background set | black on yellow | **white on yellow** |

```text
object NotePanel: TPanel             object NotePanel: TPanel
  Color = clYellow        wrong        Color = clYellow
  ParentBackground = False             Font.Color = clBlack        right
end                                    ParentBackground = False
                                       ParentFont = False
                                     end
```

Set both colours, or neither.

What a control takes from where differs. This is what the rules use, checked by drawing 49 kinds of controls with every `StyleElements` without a style and with two dark styles, and counting their pixels, and by reading the VCL and DevExpress sources:

* Without a VCL style `Color` and `Font.Color` are used as they stand, with exceptions the theme of Windows makes: a combo box with `csDropDownList`, a check box, a radio button and a `TButton` show neither. A label with `Transparent = True` does not show its `Color`. A string grid, draw grid or DB grid with `DrawingStyle = gdsThemed`, the default, does not show its `Color`, only its `Font.Color`. The `Color` of a DB grid column is shown.
* With a style both are ignored while `StyleElements` holds `seClient` and `seFont`, which is the default. A label with `Transparent = False` still shows its `Color`.
* Without `seClient` a panel, combo box, tree view, list view, DB grid or themed string grid shows its own `Color`, but the text keeps the colour of the style. An edit, memo, list box or group box then takes its text colour from `Font` too. A string grid with `gdsClassic` or `gdsGradient` shows neither.
* Without `seFont` the text keeps `Font.Color`, black by default, on the background of the style.
* A DevExpress control or a `TcxStyle` takes the text colour of the skin unless `TextColor` is set. `Font.Color` does not count. A skin draws the inside of a group box itself.
* A program has a VCL style when its project options name one, or when a unit of it calls `TStyleManager.TrySetStyle` or `SetStyle`.
* `clWindow` and the other system colours are those of Windows, not of the style. Painting code asks `StyleServices.GetSystemColor(clWindow)`.

## Colours that mean something

Red for an error and green for "paid" are not mistakes. A fixed colour is allowed when

* it is a text colour that can be read on white and on dark grey (`$202020`) with a contrast of at least 3 : 1, such as `clRed`; or
* both colours are fixed, can be read together, and the background is a real colour: black on a yellow note; or
* the name of the control says it: `ErrorLabel`, `pnlWarning`, `lblStatus`, `edtOverdue` and the like. This holds for `dfm-colour-fixed` and `colour-fixed-in-code`.

More words for the last point, for your own names or language:

```text
{ "params": { "dfm-colour-fixed": { "meaning_names": "fehler, warnung" } } }
```

A text that cannot be read is reported by `dfm-text-low-contrast` whatever its name is.

## Contrast

The contrast is the one of WCAG 2.1: 4.5 : 1 when the form fixes both colours of a text of normal size, 3 : 1 for large text and for colours of Windows. Left out: disabled controls, a panel whose caption is still its own name, a `TcxStyle` with the same colour twice, and one that serves only the background or the indicator of a grid.
More on what is behind a text: [letters, colours and fonts](visual-ideas).

## In code

`colour-fixed-in-code` looks at `Edit1.Color:= clWhite` and `Edit1.Font.Color:= clBlack` outside paint routines. Printing, bitmaps, charts, shapes and the selected text of a rich edit
are left out. `paint-colour-half-pair` looks at handlers such as `OnDrawItem` and `OnCustomDrawCell` that draw a text; a brush for a bar and a text on a clear brush are left out.

## Measured on real code

25 sets of code: applications, component libraries with their demos, and the samples and sources of RAD Studio. A copy of a file counts once. The findings were read against the form or the code; no program was run. "About" means that no exact list was kept.

| Rule | Findings | Sources with a finding | Read | Right as stated |
|---|---|---|---|---|
| `dfm-colour-half-pair` | 112 forms, 87 of them DevExpress demos | 11 | about 50 | all, after two kinds of false finding were found and taken out: group boxes under a skin, styles for backgrounds only |
| `dfm-text-low-contrast` | 205, of them 160 colour samples in DevExpress demos | 11 | all 205 | 183 (89 %); outside the DevExpress demos 42 of 45. 19 are styles that nothing uses, 3 are unclear. 24 of the 183 are white headings on the grey of Windows, 2.3 to 2.6 : 1: whoever accepts those counts 78 % |
| `dfm-colour-fixed` | 353 forms (829 before the rule asked for a fitting system colour); counted before reports were left out | 19 | about 45 | nearly all; the others were reports, now left out, and a drawing area |
| `dfm-colour-pair-mixed` | 45 forms | 6 | about 20 | all; the two text colours differ in high-contrast themes only |
| `dfm-colour-ignored-by-style` | 19 forms | 4 | 19 | 18; the other is a demo that registers style hooks which do paint the colour of the control, and the rule does not know such hooks. Fewer than 20, so OFF |
| `dfm-skin-differs` | 22 forms | 1 | 22 | 22; one program only, so OFF |
| `colour-fixed-in-code` | 212 routines, 128 of them in one program | 12 | about 70 | about 60; the others are highlighters, a lamp, a diagram, code of a style itself |
| `paint-colour-half-pair` | 10 routines | 7 | 10 | 8; two handlers draw no text in that colour |
| `paint-colour-not-styled` | 8 routines | 1 | 8 | 8, all in one unit; so OFF |

The table is from 2.10. Since 2.11 the rules leave out the colours of a button, a list combo and a themed grid, which nobody sees: on the same code 8 findings are gone, all 8 read, none of them was right.

`dfm-colour-fixed`, `dfm-colour-pair-mixed` and `colour-fixed-in-code` stay OFF although they are right. Their advice is a system colour, and that follows Windows: it helps users with a
high-contrast theme. A VCL style or a skin does not change system colours, so a program with a style gains nothing from it, and these rules are not switched on by one. Use them as a list of work.

## Repair

`drag-lint form-colours` changes the colours that are exactly those of Windows today, in forms and with `--code` in units, with a preview and an undo: [form-colours](form-colours).
