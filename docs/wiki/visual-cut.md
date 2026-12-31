# Texts that do not fit their control

Since 2.10. Two rules of the category `visual` ([all of them](visual-rules)), both **OFF** and without an autofix. They read the form files; no form is opened. Switch them on with `--enable <id>` or in the
configuration, or run them alone:

```text
drag-lint lint-all --db App.sqlite --library-db library-Win32-D13.sqlite --rule dfm-text-cut,dfm-caption-cut
```

A wrong and a right example of each rule: `drag-lint explain <id>`.

| Rule | Severity | Reports | Runs in |
|---|---|---|---|
| `dfm-text-cut` | hint | a label or static text is too small for its text; an edit field, a memo or a data field is lower than a line of its font | `lint-all` |
| `dfm-caption-cut` | hint | a button, check box, radio button or group box is too small for its caption, a column of a grid or a list is too narrow for its title | `lint-all` |

A finding says whether the size is fixed or comes from AutoSize, the size of the text and of the room, how many pixels or lines are lost, the font, and the cause:

```text
DeliveryLabel (TLabel, fixed size): the text 'Delivery address of the customer' is 156 px wide and has room for 60 px: 95 px of it are cut. Font: Tahoma 8. Cause: text length.
```

The cause is the font size when the text fits with the font of the parent, a control that is lower than a line of its font, or else the length of the text.

## How it is measured

* The font is the one the control gets while the program runs: its own, the one of its parents, of an ancestor form, or of a DevExpress style controller.
* A `TcxDefaultEditStyleController` gives its font to every DevExpress editor that has none of its own. It counts when it stores a whole font at 96 pixels per inch, all
  controllers of the project store the same one, and a program file creates its form with `CreateForm`.
* The text is measured and drawn in memory with the same Windows calls that the VCL uses. Only drawn pixels count, so a blank at the end or the empty part of a line is no loss. From
  two columns or two rows on, or half a line of several, the control is reported.
* The room is the control without the margin of its class. The margins were measured on drawn controls.
* Since 2.11 a TEdit, TMaskEdit, TDBEdit and TDBText are judged in height only: what the user or the data will put in is not known. An edit field that takes its height from its font
  (`AutoSize` with a border) is never too low.
* Since 2.11 a TMemo and TDBMemo need the height of one line, and 17 pixels more with a horizontal scroll bar.
* Since 2.11 the titles of a TListView (`ViewStyle = vsReport`), of a THeaderControl and of the columns of a TcxGrid are judged. A list title needs 12 pixels beside its text, else it ends in dots.
  A TcxGrid title needs 6; it is not judged when the columns fit themselves to the grid (`ColumnAutoWidth`) or the title may have several lines. Skins were not measured.
* Since 2.11 a TBitBtn or TSpeedButton with a picture is judged: picture, distance (`Spacing`) and text stand in the button as one block.
* Since 2.12 the texts that code gives a label are read: `Label1.Caption:= 'Ready'`, constants, `Format`, `IntToStr` and texts put together from them. What is not known in such a text
  counts as empty, a number as one digit. When the shortest form of one text does not fit, that is a finding with the line of the code. When every text fits, there is nothing to report.
* Since 2.12 a label whose caption is its own name (`Label24`) is judged like any other when no code of the project names it: the user sees that text.
* Since 2.12 a memo or a rich edit that can only be read and has no scroll bar is reported when its text has more lines than it shows and code does not change the lines.
* Since 2.12 a TStringGrid is reported when its rows are lower than a line of its font. Its cells are filled by code, so their width stays unknown.
* Since 2.14 the grids of the JEDI library are judged. A title of a TJvDBGrid, and since 2.16 of a TJvDBUltimGrid, needs a column that is 4 pixels wider than its text, otherwise the grid ends it with dots; nothing is said when the titles wrap (`WordWrap`),
  the columns fit themselves to the grid (`AutoSizeColumns`) or code draws the titles. A TJvStringGrid leaves a cell empty when its row is lower than a line of its font.
* Since 2.14 a TValueListEditor is judged: its rows, and the title of its first column when `TitleCaptions` names it and the column keeps its width. The width of the second column depends on the scroll bar; it is not judged.
* Since 2.12 a TSpeedButton with a picture from an image list of the same form is judged like one with a picture of its own.
* Since 2.11 a label of fixed size whose text is not known (code sets it, or the caption is a number, a time or a place holder) is judged in height too: a line of its font must fit. A stored number is measured with digits; for other texts the message says when only letters below the line (g, j, p) are cut.
* The title of a grid column starts 3 pixels behind the edge of the column, 1 without column lines, and ends at the next column. Only columns stored in the form file are judged.
* A single lost row or column of pixels is not reported. The option `smallest_cut` (default 2) changes that: `"params": {"dfm-text-cut": {"smallest_cut": 4}}` in the configuration.
* With WordWrap a TButton, a check box, a radio button and a TcxLabel break a word that is longer than the line. A TLabel, a TStaticText, a TBitBtn and a TcxButton do not:
  there the word is cut. Both were measured on 1620 drawn captions.
* A control in an ancestor form is reported there, once. A form that gives it a larger font reports the texts which are cut only by that font, on the line of the font.
  A frame has no font of its own: a text in it is reported in the first form with the frame, on the line of the frame.

The computer that runs drag-lint measures. A font that is not installed there is not judged, and another version of Windows can give other widths.

## When the rules are silent

What the form file does not tell stays unknown:

* code sets the size of the control or its font, names the control in a `with` statement, or hands it to another routine. When code sets the text and it cannot be read there, only the width stays unknown. Since 2.16 the size of a
  font is known when one statement of the form's own unit is all that changes the font (`Label1.Font.Size := 14`, constants, `Label1.Font.Size + 2`; see [font sizes](font-sizes)): the text is judged in that size,
  and a text that fits is judged in the size of the form file too;
* the text is only a place holder: the name of the control, a time of day, a binding in braces, no letter at all, words set apart by three or more blanks. Again only the width;
* the class was not measured. That holds for a descendant of a measured class too, because it can draw in its own way. Measured are TLabel, TStaticText, TButton, TBitBtn,
  TCheckBox, TRadioButton, TGroupBox, TRadioGroup, TcxLabel, TcxButton, TcxCheckBox and TcxGroupBox, since 2.11 also TSpeedButton, TEdit, TMaskEdit, TDBEdit, TDBText and TDBGrid,
  since 2.12 the group boxes and radio groups of Raize (TRzGroupBox, TRzRadioGroup, TRzDBRadioGroup). Their caption gets the room that `GroupStyle` leaves; `gsCustom`, a check box in the caption
  (`ShowCheckBox`), a `CaptionFont` of its own and a banner or underlined caption that is not at the left are not judged.
  Trees were not measured, and of the grids TwwDBGrid (InfoPower), TdxDBGrid, TdxDBTreeList and TdxTreeList (DevExpress before version 5) could not be measured here.
  Since 2.14 Form Check names each of them as not judged. A TStringGrid has no titles in the form file;
* a TcxButton with a picture, a TButton or TBitBtn whose picture comes from an image list or from its `Kind`, turned text, a label that ends its text with three dots;
* the project has a `TcxDefaultEditStyleController` that does not meet the conditions above, and the DevExpress control has no font of its own;
* the form file cannot be read, for example a template with two forms.

What looks cut in the form file but can be changed by code is named by [Form Check](form-check#possible-places) under *possible, look yourself*.

Without a library index the usual controls of the VCL are judged as with one; before 2.11 most labels were not. Classes of other libraries need the index.

[Form Check](form-check) counts the texts that it measured and names the reason for each one that it did not.

## Measured on real forms

25 sets of form files: applications, component libraries with their demos, and the forms of RAD Studio. A copy of a form counts once. Every control that the first version reported was
drawn at its size and once more in a larger one, and the pixels were compared.

| Rule | Different findings | Forms | Sources with a finding | Pixels lost when drawn |
|---|---|---|---|---|
| `dfm-text-cut` | 65 | 19 | 11 | 60 of the first 60; in 2 of them a single row, which is hard to see |
| `dfm-caption-cut` | 23 | 14 | 9 | 22 of the first 22 |

Since 2.11 the rule also reads edits, data fields and grid titles. On the same sets that gave 27 more findings, all data texts (`TDBText`) that are lower than a line of their font; the
15 that were read in the form files are right. No edit out of 4,673 and none of the 56 grid titles is too small in the font it was made with: these checks are of use after a change of
the font (`--font-change`).

Since 2.12 the text that code gives a label is read as well. Of 178 texts on real forms that were drawn and seen to be cut or covered, 97 were only *possible* before, because code
touches the label; now it is 32. The others became findings (21 more) or went away: the number that code writes fits the label, or the two controls are never shown together. The last
two reasons were checked in the source on samples only.

The first runs reported wrong places too, among them descendants that draw in their own way, texts with a binding, and a centred TcxLabel; the list above is what these forms taught.
The last two sets were read only after that: 7 findings, all 7 right. The drawing used the font that the rule had found, so it proves the measuring, not the choice of the font.
